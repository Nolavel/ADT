# =============================================================================
# playtest_bot_cli.gd — Headless playtest bot for CI & local soak testing.
#
# Usage:
#   godot --headless --script res://tools/ci/playtest_bot_cli.gd -- --mode=pr
#   godot --headless --script res://tools/ci/playtest_bot_cli.gd -- --mode=full
#   godot --headless --script res://tools/ci/playtest_bot_cli.gd -- --seconds=120
#
# Modes:
#   pr   — Fast (~20-40 s wall time) PR regression: boots world.tscn, verifies
#          city system liveness, real movement/sprint/jump/stance/overlay inputs,
#          inventory/equipment/weapon-stance coupling, IrisRecords economy,
#          Pause menu & GameSettings video presets, hunger/cold/weather strata,
#          DeathScreen + atomic SaveSystem .bak corruption recovery & revive,
#          CONFLICT-1 lock-on yaw, live subtitles clearing, and _packed_cache cap.
#   full — Full 10-minute (600 s) real-time soak test: walks a continuous loop,
#          periodically cycles stances/views/overlays, answers hunger & cold,
#          checks _packed_cache bounds, and runs periodic save checkpoints.
#
# NOTE: Standalone `--script` files must NOT statically type classes that
# reference autoloads (Player, InventorySheet, SaveSystem, etc.), or Godot's
# standalone compiler fails before autoloads register. Use untyped vars and
# duck-typed method calls.
# =============================================================================
extends SceneTree

const TEST_SAVE_SLOT: int = 99
const MIN_SAFE_Y: float = -60.0
const MAX_SAFE_Y: float = 5000.0
const BOOT_TIMEOUT_FRAMES: int = 1800

var _mode: String = "pr"
var _soak_seconds: float = 0.0
var _start_msec: int = 0
var _moved_distance: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false


func _initialize() -> void:
	_start_msec = Time.get_ticks_msec()
	_parse_args()
	var err: Error = change_scene_to_file("res://world/world.tscn")
	if err != OK:
		_fail("change_scene_to_file failed: %s" % error_string(err))
		return
	_run()


func _parse_args() -> void:
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--mode="):
			_mode = raw.substr(7).strip_edges().to_lower()
		elif raw.begins_with("--seconds="):
			_soak_seconds = maxf(float(raw.substr(10)), 0.0)
	if _soak_seconds <= 0.0:
		_soak_seconds = 600.0 if _mode == "full" else 0.0


func _run() -> void:
	print("[PlaytestBot] starting mode=%s soak_seconds=%.0f" % [_mode, _soak_seconds])

	# 1. Wait for world bootstrap (incident_registry + player + save_system + game_clock)
	var player: Node3D = null
	var clock: Node = null
	var save_sys: Node = null
	var booted: bool = false
	for _f: int in range(BOOT_TIMEOUT_FRAMES):
		await physics_frame
		if get_first_node_in_group(&"incident_registry") != null:
			player = get_first_node_in_group(&"player") as Node3D
			clock = get_first_node_in_group(&"game_clock")
			save_sys = get_first_node_in_group(&"save_system")
			if player != null and clock != null and save_sys != null:
				booted = true
				break

	if not booted:
		_fail("world bootstrap timed out (player=%s clock=%s save=%s)" % [
			str(player != null), str(clock != null), str(save_sys != null)
		])
		return

	# Let Ring 0 settle and the player land cleanly on the terrain.
	await _step_physics(60, player)
	if not _check_player_invariants(player, "post-boot"):
		return

	if not _check_world_systems_liveness():
		return

	_last_pos = player.global_position
	_has_last_pos = true

	# 2. Movement & locomotion smoke check via real input actions.
	await _hold_action(&"move_forward", 75, player)
	await _hold_two_actions(&"move_forward", &"sprint", 45, player)
	await _tap_action(&"jump", player)
	await _step_physics(25, player)
	await _hold_action(&"move_left", 35, player)
	await _hold_action(&"move_right", 35, player)

	if _moved_distance < 0.75:
		_fail("player barely moved under real input (moved=%.2fm)" % _moved_distance)
		return

	# 3. Stance, temple lamp, camera view & live-street UI overlays ([I], [M]).
	var map_pois: int = await _check_overlays_and_map(player)
	if map_pois < 0:
		return

	# 4. Inventory, Equipment & weapon-stance coupling invariants.
	var ps_node := root.get_node_or_null("/root/PlayerState")
	if ps_node == null:
		_fail("PlayerState autoload missing")
		return
	if not _check_inventory_and_equipment(player, ps_node):
		return

	# 5. IrisRecords economy & Pause/GameSettings presets round-trip.
	if not _check_iris_economy(player):
		return
	if not await _check_pause_and_settings(ps_node, player):
		return

	# 6. Needs cycle (FOOD + WARMTH) & altitude-driven weather strata.
	var needs: Node = player.get_node_or_null(^"NeedsComponent")
	if needs == null:
		_fail("NeedsComponent missing on player")
		return
	var food_before: float = float(needs.call(&"get_ratio", 0))
	var warmth_before: float = float(needs.call(&"get_ratio", 2))

	if _mode == "full" and _soak_seconds > 0.0:
		var ok: bool = await _run_realtime_soak(player, needs, save_sys, _soak_seconds)
		if not ok:
			return
	if _mode != "full" or _soak_seconds < 120.0:
		# Advance game clock in small steps so NeedsComponent processes hunger & Doggerland chill.
		for _step: int in range(16):
			clock.set(&"total_game_hours", float(clock.get(&"total_game_hours")) + 0.5)
			await _step_physics(4, player)
			if not _check_player_invariants(player, "needs-advance"):
				return

	var food_after_wait: float = float(needs.call(&"get_ratio", 0))
	var warmth_after_wait: float = float(needs.call(&"get_ratio", 2))
	var cap_when_needy: float = float(needs.call(&"get_capacity"))
	if food_after_wait >= food_before - 0.05:
		_fail("FOOD need did not decrease over time (before=%.2f after=%.2f)" % [food_before, food_after_wait])
		return
	if cap_when_needy >= 0.99:
		_fail("NeedsComponent stamina capacity did not drop when hungry/cold (cap=%.2f)" % cap_when_needy)
		return

	needs.call(&"eat", 14.0)
	needs.call(&"warm_up")
	await _step_physics(10, player)
	var food_recovered: float = float(needs.call(&"get_ratio", 0))
	var warmth_recovered: float = float(needs.call(&"get_ratio", 2))
	if food_recovered <= food_after_wait + 0.1 or warmth_recovered < 0.95:
		_fail("Needs recovery failed (food=%.2f->%.2f warmth=%.2f->%.2f)" % [
			food_after_wait, food_recovered, warmth_after_wait, warmth_recovered
		])
		return

	if not _check_weather_strata():
		return

	# 7. Atomic save + .bak rotation + DeathScreen lethal test + .bak recovery revive + inventory persistence.
	var pos_delta: float = await _check_save_backup_and_death_revive(player, clock, save_sys)
	if pos_delta < 0.0:
		return

	# 8. Tech-debt invariants: CONFLICT-1 lock-on transition yaw, live subtitles clear, _packed_cache bound.
	if not _check_tech_debt_invariants(player, ps_node):
		return

	# 9. Moving bare-handed punch regression: COMBAT walk + LMB keeps stepping and finishes cleanly.
	if not await _check_moving_punch(player, ps_node):
		return

	# 10. Newly landed canon systems: Pledges, IrisRecords loans, Pattern, Watchers, Nerves, Rooms, Tips, Respite, LooseThings.
	if not _check_canon_systems(player):
		return

	var elapsed_s: float = float(Time.get_ticks_msec() - _start_msec) / 1000.0
	print(
		"PLAYTEST_BOT=PASS mode=%s moved=%.1fm map_pois=%d inv_eq=ok iris=ok ui_cfg=ok weather=ok save_bak=ok death=ok debt=ok punch=ok canon=ok world_sys=ok food=%.2f->%.2f->%.2f warmth=%.2f->%.2f->%.2f cap=%.2f save_pos_err=%.2fm elapsed=%.1fs"
		% [
			_mode, _moved_distance, map_pois,
			food_before, food_after_wait, food_recovered,
			warmth_before, warmth_after_wait, warmth_recovered,
			cap_when_needy, pos_delta, elapsed_s,
		]
	)
	quit(0)


func _check_world_systems_liveness() -> bool:
	var required_groups: Array[StringName] = [
		&"game_clock",
		&"save_system",
		&"incident_registry",
		&"iris_records",
		&"lodging",
		&"weather_system",
	]
	for grp: StringName in required_groups:
		if get_first_node_in_group(grp) == null:
			_fail("Required world system group '%s' missing after boot" % String(grp))
			return false

	# Verify world.gd instantiated the full city/world systems block (transit, crowd, pattern, etc.).
	if current_scene == null:
		_fail("current_scene is null after boot")
		return false
	var script_names: Dictionary = {}
	for child: Node in current_scene.get_children():
		var scr: Script = child.get_script() as Script
		if scr != null:
			script_names[scr.resource_path.get_file().get_basename()] = child
	var required_systems: Array[String] = [
		"shaft_system",
		"tube_system",
		"hover_metro_system",
		"air_traffic",
		"crowd_system",
		"pattern",
		"on_air",
		"player_persistence_system",
	]
	for sys_base: String in required_systems:
		if not script_names.has(sys_base):
			_fail("Expected world system '%s' not mounted under world root" % sys_base)
			return false
	return true


func _check_overlays_and_map(player: Node3D) -> int:
	await _tap_action(&"toggle_stance", player)
	await _step_physics(15, player)
	await _tap_action(&"toggle_stance", player)
	await _step_physics(10, player)
	await _tap_action(&"toggle_votive_light", player)
	await _step_physics(10, player)
	await _tap_action(&"toggle_votive_light", player)
	await _step_physics(10, player)
	await _tap_action(&"toggle_view", player)
	await _step_physics(10, player)
	await _tap_action(&"toggle_view", player)
	await _step_physics(10, player)

	# Unified [X] IdentityDossier inside PlayerHUD (no duplicate VotiveNews StandingCard on calm [X]).
	await _tap_action(&"status", player)
	await _step_physics(8, player)
	var dossier: Node = root.find_child("IdentityDossier", true, false)
	if dossier == null:
		_fail("IdentityDossier not found under PlayerHUD")
		return -1
	if dossier is CanvasItem and not (dossier as CanvasItem).visible:
		_fail("IdentityDossier did not become visible on 'status' ([X]) action")
		return -1
	var name_lbl: Label = dossier.get_node_or_null("HBoxContainer/Label") as Label
	if name_lbl == null:
		# Find first Label inside dossier header row
		for child: Node in dossier.get_children():
			if child is HBoxContainer and child.get_child_count() > 0 and child.get_child(0) is Label:
				name_lbl = child.get_child(0) as Label
				break
	if name_lbl == null or name_lbl.text.strip_edges().is_empty():
		_fail("IdentityDossier header name is empty on [X]")
		return -1
	var on_air_node: Node = get_first_node_in_group(&"on_air")
	if on_air_node != null and on_air_node.has_method(&"is_telling") and bool(on_air_node.call(&"is_telling")):
		_fail("VotiveNews unexpectedly unfolded duplicate StandingCard on calm [X]")
		return -1

	var inv_sheet: Node = root.find_child("InventorySheet", true, false)
	if inv_sheet == null:
		_fail("InventorySheet not found in viewport root")
		return -1
	await _tap_action(&"inventory", player)
	await _step_physics(15, player)
	if inv_sheet.has_method(&"is_open") and not bool(inv_sheet.call(&"is_open")):
		_fail("InventorySheet failed to open on 'inventory' action")
		return -1
	await _tap_action(&"inventory", player)
	await _step_physics(15, player)
	if inv_sheet.has_method(&"is_open") and bool(inv_sheet.call(&"is_open")):
		_fail("InventorySheet failed to close on second 'inventory' action")
		return -1

	var map_atlas: Node = root.find_child("StrataMapAtlas", true, false)
	var map_pois: int = 0
	if map_atlas != null:
		await _tap_action(&"map", player)
		await _step_physics(15, player)
		if map_atlas.has_method(&"is_open") and not bool(map_atlas.call(&"is_open")):
			_fail("StrataMapAtlas failed to open on 'map' action")
			return -1
		if map_atlas.has_method(&"get_poi_count"):
			map_pois = int(map_atlas.call(&"get_poi_count"))
			if map_pois <= 0:
				_fail("StrataMapAtlas discovered 0 survival POIs")
				return -1
		if map_atlas.has_method(&"set_waypoint") and map_atlas.has_method(&"has_waypoint"):
			map_atlas.call(&"set_waypoint", Vector2(200.0, -300.0), 0, "TEST PIN")
			if not bool(map_atlas.call(&"has_waypoint")):
				_fail("StrataMapAtlas waypoint did not activate")
				return -1
		await _tap_action(&"map", player)
		await _step_physics(15, player)
		if map_atlas.has_method(&"is_open") and bool(map_atlas.call(&"is_open")):
			_fail("StrataMapAtlas failed to close on second 'map' action")
			return -1
		if map_atlas.has_method(&"clear_waypoint"):
			map_atlas.call(&"clear_waypoint")
			if bool(map_atlas.call(&"has_waypoint")):
				_fail("StrataMapAtlas waypoint did not clear")
				return -1
	return map_pois


func _check_inventory_and_equipment(player: Node3D, ps_node: Node) -> bool:
	var inv: Node = player.get_node_or_null(^"InventoryComponent")
	var eq: Node = player.get_node_or_null(^"EquipmentComponent")
	if inv == null or eq == null:
		_fail("InventoryComponent or EquipmentComponent missing on player")
		return false

	var catalog_cls := load("res://core/items/item_catalog.gd") as GDScript
	if catalog_cls == null:
		_fail("Could not load ItemCatalog script")
		return false
	var udon: Variant = catalog_cls.call(&"get_item", &"thermo_udon")
	var carbine: Variant = catalog_cls.call(&"get_item", &"carbine")
	if udon == null or carbine == null:
		_fail("ItemCatalog failed to resolve starter test items (thermo_udon / carbine)")
		return false

	# Inventory add / weight / count / take round-trip.
	var weight_before: float = float(inv.call(&"get_total_weight"))
	var count_before: int = int(inv.call(&"get_count", &"thermo_udon"))
	if not bool(inv.call(&"try_add", udon)):
		_fail("InventoryComponent.try_add(thermo_udon) returned false")
		return false
	if int(inv.call(&"get_count", &"thermo_udon")) != count_before + 1:
		_fail("InventoryComponent count did not increment after try_add")
		return false
	if float(inv.call(&"get_total_weight")) <= weight_before:
		_fail("InventoryComponent total weight did not increase after try_add")
		return false
	var taken: Variant = inv.call(&"take", &"thermo_udon")
	if taken == null or int(inv.call(&"get_count", &"thermo_udon")) != count_before:
		_fail("InventoryComponent.take(thermo_udon) did not restore count")
		return false

	# Equipment starter garments + stow/draw threatening firearm -> COMBAT auto-escalation -> PEACE auto-holster.
	if StringName(eq.call(&"get_equipped", &"torso")) != &"starter_jumpsuit" \
			or StringName(eq.call(&"get_equipped", &"feet")) != &"starter_boots":
		_fail("EquipmentComponent did not equip starter garments on boot")
		return false

	var prev_stance: int = int(ps_node.get(&"stance"))
	ps_node.call(&"set_stance", 0) # Stance.PEACE
	var eq_backup: Dictionary = eq.call(&"get_save_data")
	var stow_res: int = int(eq.call(&"stow_anywhere", &"carbine"))
	if stow_res != 0: # Refusal.NONE
		eq.call(&"load_save_data", eq_backup)
		ps_node.call(&"set_stance", prev_stance)
		_fail("EquipmentComponent.stow_anywhere(carbine) refused with code %d" % stow_res)
		return false

	var carbine_slot: StringName = &""
	for slot_id: StringName in [&"back_unique", &"back_pack", &"torso", &"legs", &"feet"]:
		if StringName(eq.call(&"get_equipped", slot_id)) == &"carbine":
			carbine_slot = slot_id
			break
	if carbine_slot == &"":
		eq.call(&"load_save_data", eq_backup)
		ps_node.call(&"set_stance", prev_stance)
		_fail("Could not locate stowed carbine slot on EquipmentComponent")
		return false

	var draw_res: int = int(eq.call(&"draw", carbine_slot))
	if draw_res != 0 or StringName(eq.call(&"get_drawn")) != &"carbine":
		eq.call(&"load_save_data", eq_backup)
		ps_node.call(&"set_stance", prev_stance)
		_fail("EquipmentComponent.draw(%s) failed (refusal=%d drawn=%s)" % [String(carbine_slot), draw_res, String(eq.call(&"get_drawn"))])
		return false
	if int(ps_node.get(&"stance")) != 1: # Stance.COMBAT
		eq.call(&"load_save_data", eq_backup)
		ps_node.call(&"set_stance", prev_stance)
		_fail("Drawing threatening carbine did not escalate PlayerState.stance to COMBAT")
		return false

	# Returning to PEACE must auto-holster the drawn firearm.
	ps_node.call(&"set_stance", 0) # Stance.PEACE
	if StringName(eq.call(&"get_drawn")) != &"":
		eq.call(&"load_save_data", eq_backup)
		ps_node.call(&"set_stance", prev_stance)
		_fail("Returning to PEACE did not auto-holster drawn carbine")
		return false

	eq.call(&"load_save_data", eq_backup)
	ps_node.call(&"set_stance", prev_stance)
	return true


func _check_iris_economy(player: Node3D) -> bool:
	var iris: Node = get_first_node_in_group(&"iris_records")
	if iris == null:
		_fail("IrisRecords missing from scene tree")
		return false
	var identity: StringName = player.call(&"get_actor_id")
	var orig_save: Dictionary = iris.call(&"get_save_data")
	var orig_credit: int = int(iris.call(&"get_credit", identity))

	if orig_credit >= 1:
		var ans_pass: int = int(iris.call(&"charge", identity, 1))
		if ans_pass != 0 or int(iris.call(&"get_credit", identity)) != orig_credit - 1:
			iris.call(&"load_save_data", orig_save)
			_fail("IrisRecords.charge(1) did not return PASS / deduct credit (ans=%d)" % ans_pass)
			return false

	var credit_now: int = int(iris.call(&"get_credit", identity))
	var ans_poor: int = int(iris.call(&"charge", identity, credit_now + 99999))
	if ans_poor == 0 or int(iris.call(&"get_credit", identity)) != credit_now:
		iris.call(&"load_save_data", orig_save)
		_fail("IrisRecords.charge(unaffordable) unexpectedly passed or altered credit (ans=%d)" % ans_poor)
		return false

	var owe_ans: int = int(iris.call(&"charge_or_owe", identity, credit_now + 25))
	if owe_ans == 0 or int(iris.call(&"get_owed", identity)) <= 0:
		iris.call(&"load_save_data", orig_save)
		_fail("IrisRecords.charge_or_owe() did not record unpaid debt")
		return false

	# Canon (core_loop.md §4): shutting an eye must NOT leak onto StrataMapAtlas before first door refusal.
	var map_atlas: Node = root.find_child("StrataMapAtlas", true, false)
	if map_atlas != null:
		var eye_id: StringName = iris.call(&"get_eye", identity)
		iris.call(&"shut", eye_id)
		map_atlas.call(&"_refresh_on_air_state")
		if bool(map_atlas.get(&"_eye_is_shut")):
			iris.call(&"load_save_data", orig_save)
			map_atlas.call(&"_refresh_on_air_state")
			_fail("StrataMapAtlas leaked unrefused shut eye (violates core_loop.md §4)")
			return false
		iris.call(&"refuses", identity)
		map_atlas.call(&"_refresh_on_air_state")
		if not bool(map_atlas.get(&"_eye_is_shut")):
			iris.call(&"load_save_data", orig_save)
			map_atlas.call(&"_refresh_on_air_state")
			_fail("StrataMapAtlas failed to show shut eye after player experienced refusal")
			return false

	iris.call(&"load_save_data", orig_save)
	if map_atlas != null:
		map_atlas.call(&"_refresh_on_air_state")
	if int(iris.call(&"get_credit", identity)) != orig_credit:
		_fail("IrisRecords.load_save_data() failed to restore credit")
		return false
	return true


func _check_pause_and_settings(ps_node: Node, player: Node3D) -> bool:
	# Pause menu opens -> pauses SceneTree -> closes -> unpauses cleanly.
	ps_node.call(&"open_menu")
	await process_frame
	if not paused or int(ps_node.get(&"mode")) != 2: # Mode.MENU
		ps_node.call(&"close_menu")
		_fail("PlayerState.open_menu() did not enter MENU / pause SceneTree")
		return false
	ps_node.call(&"close_menu")
	await _step_physics(4, player)
	if paused or int(ps_node.get(&"mode")) != 0: # Mode.ON_FOOT
		_fail("PlayerState.close_menu() did not restore ON_FOOT / unpause SceneTree")
		return false

	# GameSettings video preset round-trip (restore existing preferences immediately).
	var gs := load("res://core/ui/game_settings.gd") as GDScript
	if gs == null:
		_fail("Could not load GameSettings script")
		return false
	gs.call(&"ensure_loaded")
	var snap := {
		"render_scale": gs.get(&"render_scale"),
		"shadow_quality": gs.get(&"shadow_quality"),
		"shadows_enabled": gs.get(&"shadows_enabled"),
		"glow_enabled": gs.get(&"glow_enabled"),
		"mesh_detail": gs.get(&"mesh_detail"),
		"ssaa_enabled": gs.get(&"ssaa_enabled"),
		"fog_quality": gs.get(&"fog_quality"),
		"film_grain_enabled": gs.get(&"film_grain_enabled"),
		"fps_cap": gs.get(&"fps_cap"),
	}
	gs.call(&"apply_video_preset", 0) # VideoPreset.LOW_END
	var detected: int = int(gs.call(&"detect_video_preset"))
	var shadow_scale: float = float(gs.call(&"get_shadow_distance_scale"))
	for k: String in snap:
		gs.set(StringName(k), snap[k])
	gs.call(&"save")
	gs.call(&"notify_changed")

	if detected != 0 or shadow_scale > 0.001:
		_fail("GameSettings LOW_END preset round-trip failed (detected=%d shadow_scale=%.2f)" % [detected, shadow_scale])
		return false
	return true


func _check_weather_strata() -> bool:
	var weather_sys: Node = get_first_node_in_group(&"weather_system")
	if weather_sys == null:
		_fail("WeatherSystem missing from scene tree")
		return false
	weather_sys.call(&"set_weather_override", 0.90)
	var w_dog: Dictionary = weather_sys.call(&"get_weather_at", Vector3(0.0, 120.0, 0.0))
	var w_man: Dictionary = weather_sys.call(&"get_weather_at", Vector3(0.0, 1550.0, 0.0))
	var w_glr: Dictionary = weather_sys.call(&"get_weather_at", Vector3(0.0, 2750.0, 0.0))
	weather_sys.call(&"clear_weather_override")
	if float(w_dog.get("precipitation", 0.0)) < 0.65 or float(w_dog.get("chill_multiplier", 0.0)) <= 1.25:
		_fail("Doggerland blizzard did not activate precipitation/chill (%s)" % str(w_dog))
		return false
	if float(w_man.get("precipitation", 1.0)) >= float(w_dog.get("precipitation", 0.0)):
		_fail("Manifold precipitation should stay below Doggerland (%s)" % str(w_man))
		return false
	if float(w_glr.get("precipitation", 1.0)) > 0.001 or float(w_glr.get("fog_boost", 1.0)) > 0.001 \
			or float(w_glr.get("chill_multiplier", 1.0)) > 0.001 or not bool(w_glr.get("is_warm_glare", false)):
		_fail("Glare must stay strictly warm and clear with zero snow/chill (%s)" % str(w_glr))
		return false
	return true


func _check_save_backup_and_death_revive(player: Node3D, clock: Node, save_sys: Node) -> float:
	var save_cls: Variant = save_sys.get_script()
	var inv: Node = player.get_node_or_null(^"InventoryComponent")
	var health: Node = player.get_node_or_null(^"HealthComponent")
	var death_screen: Node = root.find_child("DeathScreen", true, false)
	var catalog_cls := load("res://core/items/item_catalog.gd") as GDScript
	if inv == null or health == null or death_screen == null or catalog_cls == null:
		_fail("Missing InventoryComponent, HealthComponent, DeathScreen, or ItemCatalog for save/death check")
		return -1.0

	# Put one identifiable item into inventory before snapshot #1 so we verify inventory persistence through .bak.
	var udon: Variant = catalog_cls.call(&"get_item", &"thermo_udon")
	var udon_baseline: int = int(inv.call(&"get_count", &"thermo_udon"))
	inv.call(&"try_add", udon)

	var prev_active_slot: int = int(save_cls.get(&"active_slot"))
	var saved_hour: float = float(clock.get(&"total_game_hours"))
	var saved_pos: Vector3 = player.global_position
	save_cls.call(&"delete_slot", TEST_SAVE_SLOT)

	var did_save: bool = bool(save_sys.call(&"save_to_slot", TEST_SAVE_SLOT))
	if not did_save:
		_cleanup_test_save()
		_fail("SaveSystem.save_to_slot(%d) returned false" % TEST_SAVE_SLOT)
		return -1.0
	var tmp_p: String = String(save_cls.call(&"temp_path", TEST_SAVE_SLOT))
	if FileAccess.file_exists(tmp_p):
		_cleanup_test_save()
		_fail("Atomic save left stray .tmp file behind")
		return -1.0
	var after_active_slot: int = int(save_cls.get(&"active_slot"))
	if after_active_slot != prev_active_slot:
		_cleanup_test_save()
		_fail("Isolated test slot %d mutated SaveSystem.active_slot (%d -> %d)" % [TEST_SAVE_SLOT, prev_active_slot, after_active_slot])
		return -1.0

	# Remove item, advance clock, and save a second time so snapshot #1 (with udon & saved_hour) rotates into .bak.
	inv.call(&"take", &"thermo_udon")
	clock.set(&"total_game_hours", saved_hour + 1.25)
	if not bool(save_sys.call(&"save_to_slot", TEST_SAVE_SLOT)):
		_cleanup_test_save()
		_fail("Second SaveSystem.save_to_slot(%d) returned false" % TEST_SAVE_SLOT)
		return -1.0
	var bak_p: String = String(save_cls.call(&"backup_path", TEST_SAVE_SLOT))
	if not FileAccess.file_exists(bak_p):
		_cleanup_test_save()
		_fail("Second save to slot %d did not rotate previous primary into .bak" % TEST_SAVE_SLOT)
		return -1.0

	# Corrupt primary .json and verify SaveSystem transparently reports backup recovery.
	var primary_p: String = String(save_cls.call(&"slot_path", TEST_SAVE_SLOT))
	var corrupt_file := FileAccess.open(primary_p, FileAccess.WRITE)
	if corrupt_file == null:
		_cleanup_test_save()
		_fail("Could not write simulated corrupt save for slot %d" % TEST_SAVE_SLOT)
		return -1.0
	corrupt_file.store_string("{truncated_corrupt_json")
	corrupt_file.close()

	var probe: Dictionary = save_cls.call(&"read_slot_payload", TEST_SAVE_SLOT)
	if not bool(probe.get("ok", false)) or not bool(probe.get("from_backup", false)) or not bool(probe.get("primary_corrupt", false)):
		_cleanup_test_save()
		_fail("read_slot_payload(%d) did not report backup recovery (%s)" % [TEST_SAVE_SLOT, str(probe)])
		return -1.0

	var summary: Dictionary = save_cls.call(&"summarize_slot_payload", probe.get("payload", {}))
	if String(summary.get("holder", "")).is_empty() or int(summary.get("day", 0)) < 1 or String(summary.get("stratum", "")).is_empty():
		_cleanup_test_save()
		_fail("summarize_slot_payload(%d) returned incomplete dossier metadata (%s)" % [TEST_SAVE_SLOT, str(summary)])
		return -1.0

	clock.set(&"total_game_hours", saved_hour + 4.5)
	await _hold_action(&"move_backward", 25, player)

	# Exercise HealthComponent lethal damage -> DeathScreen shows and refuses [Esc] dismissal.
	var dmg_taken: float = float(health.call(&"apply_damage", 30.0))
	if dmg_taken < 29.0:
		_cleanup_test_save()
		_fail("HealthComponent.apply_damage(30) did not reduce health (taken=%.2f)" % dmg_taken)
		return -1.0
	health.call(&"apply_damage", 999.0)
	await _step_physics(4, player)
	if not bool(player.call(&"is_dead")) or not bool(death_screen.call(&"is_showing")):
		health.call(&"reset")
		_cleanup_test_save()
		_fail("Lethal damage did not trigger player death & DeathScreen")
		return -1.0
	death_screen.call(&"close_overlay")
	if not bool(death_screen.call(&"is_showing")):
		health.call(&"reset")
		_cleanup_test_save()
		_fail("DeathScreen must refuse [Esc] close_overlay() while dead")
		return -1.0

	# Reload from corrupt primary -> recovers .bak -> revives player & dismisses DeathScreen (DeathScreen._on_last_save sequence).
	var did_load: bool = bool(save_sys.call(&"load_from_slot", TEST_SAVE_SLOT))
	if not did_load:
		health.call(&"reset")
		_cleanup_test_save()
		_fail("SaveSystem.load_from_slot(%d) failed to recover from .bak" % TEST_SAVE_SLOT)
		return -1.0
	if float(health.get(&"current_health")) <= 0.0:
		health.call(&"reset")
	death_screen.call(&"hide_death_screen")

	await _step_physics(15, player)
	var loaded_hour: float = float(clock.get(&"total_game_hours"))
	var udon_restored: int = int(inv.call(&"get_count", &"thermo_udon"))
	inv.call(&"take", &"thermo_udon")
	_cleanup_test_save()

	if bool(player.call(&"is_dead")) or bool(death_screen.call(&"is_showing")):
		_fail("Post-load revive failed (is_dead=%s death_screen=%s)" % [
			str(player.call(&"is_dead")), str(death_screen.call(&"is_showing"))
		])
		return -1.0
	if udon_restored != udon_baseline + 1:
		_fail("InventoryComponent did not restore saved item from .bak (expected=%d got=%d)" % [udon_baseline + 1, udon_restored])
		return -1.0
	if absf(loaded_hour - saved_hour) > 0.15:
		_fail("Backup-recovered clock mismatch (expected first save %.2f, loaded %.2f)" % [saved_hour, loaded_hour])
		return -1.0
	if not _check_player_invariants(player, "post-load"):
		return -1.0

	return player.global_position.distance_to(saved_pos)


func _check_tech_debt_invariants(player: Node3D, ps_node: Node) -> bool:
	var combat_cam_script := load("res://camera/tps_combat_camera_state.gd") as GDScript
	if combat_cam_script == null:
		_fail("Could not load TpsCombatCameraState for CONFLICT-1 check")
		return false
	var combat_cam: Variant = combat_cam_script.new()
	var prev_stance: int = int(ps_node.get(&"stance"))
	ps_node.call(&"set_stance", 1) # Stance.COMBAT
	var lock_dummy := Node3D.new()
	lock_dummy.add_to_group(&"lockable")
	current_scene.add_child(lock_dummy)
	var fwd: Vector3 = player.call(&"get_facing_direction") as Vector3
	var right_vec: Vector3 = Vector3(fwd.z, 0.0, -fwd.x).normalized()
	lock_dummy.global_position = player.global_position + (fwd * 5.0 + right_vec * 2.5)
	combat_cam.call(&"try_toggle_lock", player)
	var to_dummy: Vector3 = lock_dummy.global_position - player.global_position
	var start_yaw: float = wrapf(atan2(to_dummy.x, to_dummy.z) + PI + 0.9, -PI, PI)
	var mid_res: Dictionary = combat_cam.call(&"update", 0.14, player, start_yaw)
	var mid_apply: bool = bool(mid_res.get("apply_yaw", false))
	var mid_yaw: float = float(mid_res.get("yaw", start_yaw))
	var full_res: Dictionary = combat_cam.call(&"update", 0.40, player, mid_yaw)
	var locked_yaw: float = float(full_res.get("yaw", start_yaw))
	combat_cam.call(&"try_toggle_lock", player) # unlock -> TRANSITION -> EXPLORE
	var exit_res: Dictionary = combat_cam.call(&"update", 0.10, player, locked_yaw)
	lock_dummy.queue_free()
	ps_node.call(&"set_stance", prev_stance)
	if not mid_apply or absf(angle_difference(start_yaw, mid_yaw)) < 0.02 or absf(angle_difference(mid_yaw, locked_yaw)) < 0.02:
		_fail("CONFLICT-1 regression: TRANSITION->LOCKED must smoothstep yaw (apply=%s start=%.3f mid=%.3f locked=%.3f)" % [str(mid_apply), start_yaw, mid_yaw, locked_yaw])
		return false
	if bool(exit_res.get("apply_yaw", true)):
		_fail("CONFLICT-1 regression: TRANSITION->EXPLORE must release yaw to free-look")
		return false

	var sound_node := root.get_node_or_null("/root/SoundSystems")
	var subs_node: Node = current_scene.find_child("Subtitles", true, false)
	if sound_node != null and subs_node != null:
		var prev_subs: bool = bool(sound_node.get(&"has_subtitles"))
		sound_node.set(&"has_subtitles", true)
		var vl_script := load("res://core/sound/voice_line.gd") as GDScript
		if vl_script != null:
			var fake_line: Variant = vl_script.new()
			fake_line.set(&"speaker", "TEST")
			fake_line.set(&"text", "CHECK")
			subs_node.call(&"_on_line_begun", fake_line, 2.0)
			if subs_node.get_child_count() < 1:
				sound_node.set(&"has_subtitles", prev_subs)
				_fail("Subtitles failed to display caption when enabled")
				return false
			sound_node.set(&"has_subtitles", false)
			if subs_node.get_child_count() != 0:
				sound_node.set(&"has_subtitles", prev_subs)
				_fail("Subtitles failed to clear active captions immediately on toggle off")
				return false
		sound_node.set(&"has_subtitles", prev_subs)
		sound_node.call(&"save_settings_now")

	var stream_node := root.get_node_or_null("/root/StreamingSystems")
	if stream_node != null:
		var cache_sz: int = int(stream_node.call(&"get_packed_cache_size"))
		var max_cap: int = int(stream_node.get(&"MAX_PACKED_CACHE_SIZE"))
		if cache_sz > max_cap:
			_fail("StreamingSystems _packed_cache exceeded cap (%d > %d)" % [cache_sz, max_cap])
			return false
	return true


func _check_moving_punch(player: Node3D, ps_node: Node) -> bool:
	if ps_node == null:
		return true
	var eq: Node = player.get_node_or_null("EquipmentComponent")
	if eq != null and eq.has_method(&"holster"):
		eq.call(&"holster")
	ps_node.call(&"set_stance", 1) # COMBAT
	await _step_physics(6, player)

	Input.action_press(&"move_forward")
	await _step_physics(24, player)
	var pre_speed: float = float(player.call(&"get_current_speed"))
	if pre_speed <= 0.6:
		Input.action_release(&"move_forward")
		ps_node.call(&"set_stance", 0)
		_fail("Moving punch setup failed: player did not reach walking speed (speed=%.2f)" % pre_speed)
		return false

	var pos_at_punch: Vector3 = player.global_position
	var ev_down := InputEventAction.new()
	ev_down.action = &"mouse_left_button"
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	await _step_physics(2, player)
	var ev_up := InputEventAction.new()
	ev_up.action = &"mouse_left_button"
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

	if not bool(player.get(&"_is_punching")):
		Input.action_release(&"move_forward")
		ps_node.call(&"set_stance", 0)
		_fail("Bare-handed punch did not start while moving (speed=%.2f)" % pre_speed)
		return false
	if not bool(player.call(&"is_movement_enabled")):
		Input.action_release(&"move_forward")
		ps_node.call(&"set_stance", 0)
		_fail("Bare-handed moving punch unexpectedly locked movement_enabled")
		return false

	await _step_physics(26, player)
	var pos_mid_punch: Vector3 = player.global_position
	Input.action_release(&"move_forward")

	var moved_during_punch: float = Vector2(
		pos_mid_punch.x - pos_at_punch.x, pos_mid_punch.z - pos_at_punch.z
	).length()
	if moved_during_punch < 0.35:
		ps_node.call(&"set_stance", 0)
		_fail("Player froze instead of stepping during moving punch (moved=%.2fm)" % moved_during_punch)
		return false

	var settled: bool = false
	for _f: int in range(90):
		await _step_physics(1, player)
		if not bool(player.get(&"_is_punching")):
			settled = true
			break
	ps_node.call(&"set_stance", 0)
	if not settled:
		_fail("Moving punch stayed stuck in _is_punching=true")
		return false
	if not bool(player.call(&"is_movement_enabled")):
		_fail("movement_enabled ended false after moving punch")
		return false
	return true


func _check_field_gear(player: Node3D) -> bool:
	var hp := player.get_node(^"HealthComponent")
	var pack := player.get_node(^"InventoryComponent")
	var clothes := player.get_node(^"ClothesComponent")
	var weapon := player.get_node(^"WeaponComponent")
	var needs := player.get_node(^"NeedsComponent")
	var gear := player.get_node(^"EquipmentComponent")
	var original := {}
	for node in [hp, pack, clothes, weapon]:
		original[node] = node.call(&"get_save_data")
	var pistol_box := load("res://data/items/pistol_pack.tres")
	var seal := load("res://data/items/seal_kit.tres")
	var box := load("res://data/items/carbine_pack.tres")
	var jacket := load("res://data/items/work_jacket.tres")
	var hood := load("res://data/items/hoodie.tres")
	pack.call(&"load_save_data", {})
	weapon.call(&"load_save_data", {"reserves": {"carbine": 72, "pistol": 6}})
	var ok := bool(pack.call(&"try_add", box)) and bool(needs.call(&"use_from_pack", box, pack))
	ok = ok and int(weapon.call(&"get_reserve", &"carbine")) == 80
	ok = ok and bool(pack.call(&"try_add", box)) and not bool(needs.call(&"use_from_pack", box, pack))
	ok = ok and int(pack.call(&"get_count", &"carbine_pack")) == 1
	ok = ok and bool(pack.call(&"try_add", pistol_box)) and bool(needs.call(&"use_from_pack", pistol_box, pack))
	ok = ok and int(weapon.call(&"get_reserve", &"pistol")) == 12
	hp.call(&"add_condition", 1)
	hp.call(&"add_condition", 2)
	ok = ok and bool(pack.call(&"try_add", seal)) and bool(needs.call(&"use_from_pack", seal, pack))
	ok = ok and not bool(hp.call(&"has_condition", 1)) and bool(hp.call(&"has_condition", 2))
	clothes.call(&"load_save_data", {})
	ok = ok and bool(pack.call(&"try_add", jacket)) and bool(needs.call(&"use_from_pack", jacket, pack))
	ok = ok and clothes.get("role") == &"WorkJacket" and bool(needs.call(&"use_from_pack", hood, pack))
	ok = ok and clothes.get("role") == &"" and int(pack.call(&"get_count", &"work_jacket")) == 1
	ok = ok and int(gear.call(&"can_stow", &"torso", &"thigh_left", &"pistol")) != 0
	ok = ok and int(gear.call(&"can_stow", &"torso", &"chest_left", &"pistol")) == 0
	for node in original:
		node.call(&"load_save_data", original[node])
	var log_script: Script = load("res://core/world/eye_log/eye_log.gd")
	var ledger: Node = log_script.new()
	var desk: RefCounted = ledger.get("_brma")
	ok = ok and not bool(desk.call(&"link", &"", &"a", 0.0))
	ok = ok and not bool(desk.call(&"link", &"face", &"a", 1.0))
	ok = ok and not bool(desk.call(&"link", &"face", &"b", 1.0))
	ok = ok and not bool(desk.call(&"link", &"other", &"b", 2.0))
	var saved_cases: Dictionary = ledger.call(&"get_save_data")
	ledger.call(&"load_save_data", {})
	ok = ok and not bool(desk.call(&"link", &"face", &"b", 2.0))
	ledger.call(&"load_save_data", JSON.parse_string(JSON.stringify(saved_cases)))
	ok = ok and bool(desk.call(&"link", &"face", &"b", 2.0))
	ledger.free()
	if not ok:
		_fail("Field gear, jacket exchange or BRMA corroboration failed")
	return ok


func _check_canon_systems(player: Node3D) -> bool:
	if not _check_field_gear(player):
		return false
	var actor_id: StringName = player.call(&"get_actor_id") if player.has_method(&"get_actor_id") else &"player"

	# 1. PledgesComponent: pawn / worth / dossier notes / give_back round-trip.
	var pledges: Node = player.get_node_or_null("PledgesComponent")
	if pledges == null:
		_fail("PledgesComponent missing on player")
		return false
	if bool(pledges.call(&"is_gone", 1)) or absf(float(pledges.call(&"get_worth", 1)) - 1.0) > 0.01:
		_fail("PledgesComponent initial state unexpected for Part.BLOW")
		return false
	pledges.call(&"pawn", 1) # Part.BLOW (safe, no GreyWorld shader side effect)
	if not bool(pledges.call(&"is_gone", 1)) or float(pledges.call(&"get_worth", 1)) >= 0.99:
		pledges.call(&"give_back", 1)
		_fail("PledgesComponent.pawn(BLOW) did not mark part gone / reduce worth")
		return false
	var pledge_line: String = String(pledges.call(&"get_line"))
	if not pledge_line.contains("PAWNED") or not pledge_line.contains("BLOW"):
		pledges.call(&"give_back", 1)
		_fail("PledgesComponent.get_line() missing PAWNED/BLOW (got '%s')" % pledge_line)
		return false
	var on_air: Node = get_first_node_in_group(&"on_air")
	if on_air != null and on_air.has_method(&"get_player_standing"):
		var snap: Dictionary = on_air.call(&"get_player_standing") as Dictionary
		var notes: PackedStringArray = snap.get("notes", PackedStringArray()) as PackedStringArray
		if not "\n".join(notes).contains("PAWNED"):
			pledges.call(&"give_back", 1)
			_fail("OnAir.get_player_standing() notes did not surface active pledge")
			return false
	pledges.call(&"give_back", 1)
	if bool(pledges.call(&"is_gone", 1)) or not String(pledges.call(&"get_line")).is_empty():
		_fail("PledgesComponent.give_back(BLOW) failed to restore clean state")
		return false

	# 2. IrisRecords loans: lend / pay_in garnish / pay_back / snapshot restore.
	var iris: Node = get_first_node_in_group(&"iris_records")
	if iris == null:
		_fail("IrisRecords missing during canon systems check")
		return false
	var iris_snap: Dictionary = iris.call(&"get_save_data") as Dictionary
	var start_credit: int = int(iris.call(&"get_credit", actor_id))
	iris.call(&"lend", actor_id, 20, 30)
	if int(iris.call(&"get_lent", actor_id)) != 30 or int(iris.call(&"get_credit", actor_id)) != start_credit + 20:
		iris.call(&"load_save_data", iris_snap)
		_fail("IrisRecords.lend() did not credit eye and record debt")
		return false
	if float(iris.call(&"get_hours_to_pay", actor_id)) <= 0.0 or bool(iris.call(&"is_late", actor_id)):
		iris.call(&"load_save_data", iris_snap)
		_fail("IrisRecords loan due window invalid right after lend()")
		return false
	var kept: int = int(iris.call(&"pay_in", actor_id, 10))
	if kept >= 10 or int(iris.call(&"get_lent", actor_id)) >= 30:
		iris.call(&"load_save_data", iris_snap)
		_fail("IrisRecords.pay_in() did not garnish income toward active loan (kept=%d)" % kept)
		return false
	var lent_before_payback: int = int(iris.call(&"get_lent", actor_id))
	var lent_after_payback: int = int(iris.call(&"pay_back", actor_id))
	if lent_after_payback >= lent_before_payback:
		iris.call(&"load_save_data", iris_snap)
		_fail("IrisRecords.pay_back() did not reduce active debt (%d -> %d)" % [lent_before_payback, lent_after_payback])
		return false
	iris.call(&"load_save_data", iris_snap)

	# 3. Pattern: loudness escalation (QUIET -> HUSHED) + save/restore.
	var pattern: Node = get_first_node_in_group(&"pattern")
	if pattern == null:
		_fail("Pattern system missing from group 'pattern'")
		return false
	var pat_snap: Dictionary = pattern.call(&"get_save_data") as Dictionary
	for _k: int in range(6):
		pattern.call(&"stand_by")
	var loud: float = float(pattern.call(&"get_loudness"))
	var band: int = int(pattern.call(&"get_band"))
	pattern.call(&"load_save_data", pat_snap)
	if loud < 0.35 or band < 1:
		_fail("Pattern did not escalate to HUSHED after stand_by() calls (loud=%.2f band=%d)" % [loud, band])
		return false
	if float(pattern.call(&"get_loudness")) > 0.01:
		_fail("Pattern.load_save_data() failed to restore quiet baseline")
		return false

	# 4. Watchers: mounted and populated with camera spots across strata.
	var watchers: Node = null
	for child: Node in current_scene.get_children():
		var scr: Script = child.get_script() as Script
		if scr != null and scr.resource_path.get_file().get_basename() == "watchers":
			watchers = child
			break
	if watchers == null:
		_fail("Watchers system not mounted under world root")
		return false
	var spots: Array = watchers.call(&"get_spots") as Array
	if spots.is_empty():
		_fail("Watchers populated 0 surveillance spots")
		return false

	# 5. NervesComponent: finite tension & blow worth contract.
	var nerves: Node = player.get_node_or_null("NervesComponent")
	if nerves == null:
		_fail("NervesComponent missing on player")
		return false
	var tension: float = float(nerves.get(&"tension"))
	var blow_worth: float = float(nerves.call(&"get_worth_of_a_blow"))
	if not is_finite(tension) or tension < 0.0 or tension > 1.0 or blow_worth <= 0.0:
		_fail("NervesComponent invalid state (tension=%.2f blow_worth=%.2f)" % [tension, blow_worth])
		return false
	nerves.call(&"note_a_blow")

	# 6. Rooms: doors indexed and save payload valid.
	var rooms: Node = get_first_node_in_group(&"rooms")
	if rooms == null:
		_fail("Rooms system missing from group 'rooms'")
		return false
	var doors: Array = rooms.get(&"_doors") as Array
	if doors == null or doors.size() < 500:
		_fail("Rooms indexed too few doors (%d)" % (doors.size() if doors != null else 0))
		return false
	if not (rooms.call(&"get_save_data") is Dictionary):
		_fail("Rooms.get_save_data() did not return a Dictionary")
		return false

	# 7. Tips: mounted, goal/lines/save contracts valid.
	var tips: Node = get_first_node_in_group(&"tips")
	if tips == null:
		_fail("Tips system missing from group 'tips'")
		return false
	if not (tips.call(&"get_goal") is Vector3) or not (tips.call(&"get_save_data") is Dictionary):
		_fail("Tips contract check failed")
		return false

	# 8. Respite: cooldown gate blocks concurrent random events and restores cleanly
	#    (accounts for PR #226's HAS_JUST_COME initial grace window on world entry).
	var respite: Node = get_first_node_in_group(&"respite")
	if respite == null:
		_fail("Respite system missing from group 'respite'")
		return false
	var resp_snap: Dictionary = respite.call(&"get_save_data") as Dictionary
	var resp_was_on: bool = bool(respite.call(&"is_on"))
	respite.call(&"load_save_data", {"left": 0.0})
	var resp_cleared: bool = not bool(respite.call(&"is_on"))
	respite.call(&"give", 12.0)
	var resp_on: bool = bool(respite.call(&"is_on"))
	var resp_blocked: bool = not bool(respite.call(&"take_turn"))
	respite.call(&"load_save_data", resp_snap)
	var resp_restored: bool = (bool(respite.call(&"is_on")) == resp_was_on)
	if not resp_cleared or not resp_on or not resp_blocked or not resp_restored:
		_fail("Respite gate/restore check failed (cleared=%s on=%s blocked=%s restored=%s)" % [
			str(resp_cleared), str(resp_on), str(resp_blocked), str(resp_restored)
		])
		return false

	# 9. LooseThings: mounted and serializes loose world items cleanly.
	var loose: Node = current_scene.get_node_or_null("LooseThings")
	if loose == null:
		_fail("LooseThings system not mounted under world root")
		return false
	var loose_data: Variant = loose.call(&"get_save_data")
	if not (loose_data is Dictionary) or not (loose_data as Dictionary).has("things"):
		_fail("LooseThings.get_save_data() missing 'things' payload")
		return false

	# 10. GrainEffect physiological vignette: sleep exhaustion contracts radius,
	#     cold activates frost channel, and nerves beat pulses grain.
	var grain: Node = get_first_node_in_group(&"grain_effect")
	var needs_node: Node = player.get_node_or_null("NeedsComponent")
	if grain == null or needs_node == null:
		_fail("GrainEffect or NeedsComponent missing for physiological vignette check")
		return false
	var needs_snap: Dictionary = needs_node.call(&"get_save_data") as Dictionary
	grain.set(&"_fade_in_progress", 1.0)
	needs_node.call(&"load_save_data", {"food": 4.0, "sleep": 10.0, "warmth": 0.0})
	grain.set(&"_throb_seconds", 0.0)
	grain.set(&"_hit_pulse", 0.0)
	grain.call(&"force_refresh_physiology", true)
	var rest_state: Dictionary = grain.call(&"get_physiology_state") as Dictionary

	needs_node.call(&"load_save_data", {"food": 4.0, "sleep": 34.0, "warmth": 0.0})
	grain.call(&"force_refresh_physiology", true)
	var tired_state: Dictionary = grain.call(&"get_physiology_state") as Dictionary

	needs_node.call(&"load_save_data", {"food": 4.0, "sleep": 10.0, "warmth": 5.0})
	grain.call(&"force_refresh_physiology", true)
	var cold_state: Dictionary = grain.call(&"get_physiology_state") as Dictionary

	grain.call(&"beat", 0.9)
	grain.call(&"force_refresh_physiology", true)
	var beat_state: Dictionary = grain.call(&"get_physiology_state") as Dictionary

	needs_node.call(&"load_save_data", needs_snap)
	grain.set(&"_throb_seconds", 0.0)
	grain.call(&"force_refresh_physiology", true)

	if float(tired_state.get("fatigue", 0.0)) < 0.75 \
			or float(tired_state.get("effective_radius", 1.0)) >= float(rest_state.get("effective_radius", 0.0)) - 0.15 \
			or float(tired_state.get("effective_darkness", 0.0)) <= float(rest_state.get("effective_darkness", 1.0)) + 0.15:
		_fail("GrainEffect sleep exhaustion did not contract vignette (rest=%s tired=%s)" % [
			str(rest_state), str(tired_state)
		])
		return false
	if float(cold_state.get("cold", 0.0)) < 0.75:
		_fail("GrainEffect hypothermia cold channel did not activate (cold=%s)" % str(cold_state))
		return false
	if float(beat_state.get("pulse", 0.0)) < 0.25:
		_fail("GrainEffect heartbeat beat() did not pulse grain (beat=%s)" % str(beat_state))
		return false

	return true


func _run_realtime_soak(player: Node3D, needs: Node, save_sys: Node, duration_sec: float) -> bool:
	var soak_start: int = Time.get_ticks_msec()
	var cycle: int = 0
	var actions: Array[StringName] = [&"move_forward", &"move_right", &"move_backward", &"move_left"]
	var stream_node := root.get_node_or_null("/root/StreamingSystems")
	while float(Time.get_ticks_msec() - soak_start) / 1000.0 < duration_sec:
		var act: StringName = actions[cycle % actions.size()]
		await _hold_action(act, 90, player)
		await _step_physics(60, player)
		if not _check_player_invariants(player, "soak-%d" % cycle):
			return false
		# Periodically exercise camera framing, stance, overlays, cache bounds, and checkpoint saves.
		if cycle % 4 == 1:
			await _tap_action(&"toggle_view", player)
			await _step_physics(10, player)
			await _tap_action(&"toggle_view", player)
		elif cycle % 4 == 2:
			await _tap_action(&"map", player)
			await _step_physics(10, player)
			await _tap_action(&"map", player)
		elif cycle % 4 == 3:
			await _tap_action(&"inventory", player)
			await _step_physics(10, player)
			await _tap_action(&"inventory", player)
		if stream_node != null:
			var cache_sz: int = int(stream_node.call(&"get_packed_cache_size"))
			var max_cap: int = int(stream_node.get(&"MAX_PACKED_CACHE_SIZE"))
			if cache_sz > max_cap:
				_fail("soak-%d: StreamingSystems _packed_cache exceeded cap (%d > %d)" % [cycle, cache_sz, max_cap])
				return false
		if cycle > 0 and cycle % 10 == 0 and save_sys != null:
			if not bool(save_sys.call(&"save_to_slot", TEST_SAVE_SLOT)):
				_cleanup_test_save()
				_fail("soak-%d: periodic SaveSystem.save_to_slot(%d) failed" % [cycle, TEST_SAVE_SLOT])
				return false
			_cleanup_test_save()
		# Keep the player alive across a 10-minute walk while still letting hunger/cold speak up.
		if float(needs.call(&"get_ratio", 0)) < 0.25:
			needs.call(&"eat", 8.0)
		if float(needs.call(&"get_ratio", 2)) < 0.25:
			needs.call(&"warm_up")
		cycle += 1
	return true


func _hold_action(action: StringName, frames: int, player: Node3D) -> void:
	Input.action_press(action)
	await _step_physics(frames, player)
	Input.action_release(action)


func _hold_two_actions(a: StringName, b: StringName, frames: int, player: Node3D) -> void:
	Input.action_press(a)
	Input.action_press(b)
	await _step_physics(frames, player)
	Input.action_release(b)
	Input.action_release(a)


func _tap_action(action: StringName, player: Node3D) -> void:
	var ev_down := InputEventAction.new()
	ev_down.action = action
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	await _step_physics(3, player)
	var ev_up := InputEventAction.new()
	ev_up.action = action
	ev_up.pressed = false
	Input.parse_input_event(ev_up)


func _step_physics(frames: int, player: Node3D) -> void:
	for _i: int in range(frames):
		await physics_frame
		if player != null and is_instance_valid(player):
			var pos: Vector3 = player.global_position
			if _has_last_pos and pos.is_finite():
				var step_d: float = pos.distance_to(_last_pos)
				if step_d < 20.0:
					_moved_distance += step_d
			_last_pos = pos
			_has_last_pos = true


func _check_player_invariants(player: Node3D, stage: String) -> bool:
	if player == null or not is_instance_valid(player):
		_fail("%s: player node became invalid" % stage)
		return false
	var p: Vector3 = player.global_position
	if not p.is_finite():
		_fail("%s: player position is non-finite (%s)" % [stage, str(p)])
		return false
	if p.y < MIN_SAFE_Y or p.y > MAX_SAFE_Y:
		_fail("%s: player Y out of bounds (%.2f)" % [stage, p.y])
		return false
	return true


func _cleanup_test_save() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		var path: String = "user://saves/slot_%d.json%s" % [TEST_SAVE_SLOT, suffix]
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _fail(reason: String) -> void:
	push_error("[PlaytestBot] FAIL: %s" % reason)
	print("PLAYTEST_BOT=FAIL reason=%s" % reason)
	quit(1)

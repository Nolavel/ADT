# =============================================================================
# playtest_bot_cli.gd — Headless playtest bot for CI & local soak testing.
#
# Usage:
#   godot --headless --script res://tools/ci/playtest_bot_cli.gd -- --mode=pr
#   godot --headless --script res://tools/ci/playtest_bot_cli.gd -- --mode=full
#   godot --headless --script res://tools/ci/playtest_bot_cli.gd -- --seconds=120
#
# Modes:
#   pr   — Fast (~25-60 s wall time) PR regression: boots world.tscn, drives
#          real movement/sprint/jump/stance/overlay inputs, advances game clock
#          in physics steps until hunger & cold thresholds fire, eats and warms
#          up, verifies SaveSystem round-trip on slot 99, and checks world/body
#          invariants throughout.
#   full — Full 10-minute (600 s) real-time soak test: walks a continuous loop,
#          cycles stances/overlays, answers hunger & cold when they fire, and
#          verifies save/load stability over the entire 10-minute session.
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

	var inv_sheet: Node = root.find_child("InventorySheet", true, false)
	if inv_sheet == null:
		_fail("InventorySheet not found in viewport root")
		return
	await _tap_action(&"inventory", player)
	await _step_physics(15, player)
	if inv_sheet.has_method(&"is_open") and not bool(inv_sheet.call(&"is_open")):
		_fail("InventorySheet failed to open on 'inventory' action")
		return
	await _tap_action(&"inventory", player)
	await _step_physics(15, player)
	if inv_sheet.has_method(&"is_open") and bool(inv_sheet.call(&"is_open")):
		_fail("InventorySheet failed to close on second 'inventory' action")
		return

	var map_atlas: Node = root.find_child("StrataMapAtlas", true, false)
	var map_pois: int = 0
	if map_atlas != null:
		await _tap_action(&"map", player)
		await _step_physics(15, player)
		if map_atlas.has_method(&"is_open") and not bool(map_atlas.call(&"is_open")):
			_fail("StrataMapAtlas failed to open on 'map' action")
			return
		if map_atlas.has_method(&"get_poi_count"):
			map_pois = int(map_atlas.call(&"get_poi_count"))
			if map_pois <= 0:
				_fail("StrataMapAtlas discovered 0 survival POIs")
				return
		if map_atlas.has_method(&"set_waypoint") and map_atlas.has_method(&"has_waypoint"):
			map_atlas.call(&"set_waypoint", Vector2(200.0, -300.0), 0, "TEST PIN")
			if not bool(map_atlas.call(&"has_waypoint")):
				_fail("StrataMapAtlas waypoint did not activate")
				return
		await _tap_action(&"map", player)
		await _step_physics(15, player)
		if map_atlas.has_method(&"is_open") and bool(map_atlas.call(&"is_open")):
			_fail("StrataMapAtlas failed to close on second 'map' action")
			return
		if map_atlas.has_method(&"clear_waypoint"):
			map_atlas.call(&"clear_waypoint")
			if bool(map_atlas.call(&"has_waypoint")):
				_fail("StrataMapAtlas waypoint did not clear")
				return

	# 4. Needs cycle (FOOD + WARMTH) — verify thresholds drop stamina capacity and recovery restores it.
	var needs: Node = player.get_node_or_null(^"NeedsComponent")
	if needs == null:
		_fail("NeedsComponent missing on player")
		return
	var food_before: float = float(needs.call(&"get_ratio", 0))
	var warmth_before: float = float(needs.call(&"get_ratio", 2))

	if _mode == "full" and _soak_seconds > 0.0:
		var ok: bool = await _run_realtime_soak(player, needs, _soak_seconds)
		if not ok:
			return
	else:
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

	# Close needs (eat + warm up) and confirm recovery.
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

	# 4b. Altitude-driven weather invariants: Doggerland snow/blizzard > Manifold draught > Glare strictly warm & clear.
	var weather_sys: Node = get_first_node_in_group(&"weather_system")
	if weather_sys == null:
		_fail("WeatherSystem missing from scene tree")
		return
	weather_sys.call(&"set_weather_override", 0.90)
	var w_dog: Dictionary = weather_sys.call(&"get_weather_at", Vector3(0.0, 120.0, 0.0))
	var w_man: Dictionary = weather_sys.call(&"get_weather_at", Vector3(0.0, 1550.0, 0.0))
	var w_glr: Dictionary = weather_sys.call(&"get_weather_at", Vector3(0.0, 2750.0, 0.0))
	weather_sys.call(&"clear_weather_override")
	if float(w_dog.get("precipitation", 0.0)) < 0.65 or float(w_dog.get("chill_multiplier", 0.0)) <= 1.25:
		_fail("Doggerland blizzard did not activate precipitation/chill (%s)" % str(w_dog))
		return
	if float(w_man.get("precipitation", 1.0)) >= float(w_dog.get("precipitation", 0.0)):
		_fail("Manifold precipitation should stay below Doggerland (%s)" % str(w_man))
		return
	if float(w_glr.get("precipitation", 1.0)) > 0.001 or float(w_glr.get("fog_boost", 1.0)) > 0.001 \
			or float(w_glr.get("chill_multiplier", 1.0)) > 0.001 or not bool(w_glr.get("is_warm_glare", false)):
		_fail("Glare must stay strictly warm and clear with zero snow/chill (%s)" % str(w_glr))
		return

	# 5. Atomic save / .bak rotation / corruption recovery round-trip on isolated slot 99.
	var save_cls: Variant = save_sys.get_script()
	var prev_active_slot: int = int(save_cls.get(&"active_slot"))
	var saved_hour: float = float(clock.get(&"total_game_hours"))
	var saved_pos: Vector3 = player.global_position
	save_cls.call(&"delete_slot", TEST_SAVE_SLOT)

	var did_save: bool = bool(save_sys.call(&"save_to_slot", TEST_SAVE_SLOT))
	if not did_save:
		_cleanup_test_save()
		_fail("SaveSystem.save_to_slot(%d) returned false" % TEST_SAVE_SLOT)
		return
	var tmp_p: String = String(save_cls.call(&"temp_path", TEST_SAVE_SLOT))
	if FileAccess.file_exists(tmp_p):
		_cleanup_test_save()
		_fail("Atomic save left stray .tmp file behind")
		return
	var after_active_slot: int = int(save_cls.get(&"active_slot"))
	if after_active_slot != prev_active_slot:
		_cleanup_test_save()
		_fail("Isolated test slot %d mutated SaveSystem.active_slot (%d -> %d)" % [TEST_SAVE_SLOT, prev_active_slot, after_active_slot])
		return

	# Advance clock and save a second time so the first snapshot rotates into .bak.
	clock.set(&"total_game_hours", saved_hour + 1.25)
	if not bool(save_sys.call(&"save_to_slot", TEST_SAVE_SLOT)):
		_cleanup_test_save()
		_fail("Second SaveSystem.save_to_slot(%d) returned false" % TEST_SAVE_SLOT)
		return
	var bak_p: String = String(save_cls.call(&"backup_path", TEST_SAVE_SLOT))
	if not FileAccess.file_exists(bak_p):
		_cleanup_test_save()
		_fail("Second save to slot %d did not rotate previous primary into .bak" % TEST_SAVE_SLOT)
		return

	# Corrupt primary .json and verify SaveSystem transparently recovers from .bak.
	var primary_p: String = String(save_cls.call(&"slot_path", TEST_SAVE_SLOT))
	var corrupt_file := FileAccess.open(primary_p, FileAccess.WRITE)
	if corrupt_file == null:
		_cleanup_test_save()
		_fail("Could not write simulated corrupt save for slot %d" % TEST_SAVE_SLOT)
		return
	corrupt_file.store_string("{truncated_corrupt_json")
	corrupt_file.close()

	var probe: Dictionary = save_cls.call(&"read_slot_payload", TEST_SAVE_SLOT)
	if not bool(probe.get("ok", false)) or not bool(probe.get("from_backup", false)) or not bool(probe.get("primary_corrupt", false)):
		_cleanup_test_save()
		_fail("read_slot_payload(%d) did not report backup recovery (%s)" % [TEST_SAVE_SLOT, str(probe)])
		return

	clock.set(&"total_game_hours", saved_hour + 4.5)
	await _hold_action(&"move_backward", 25, player)

	var did_load: bool = bool(save_sys.call(&"load_from_slot", TEST_SAVE_SLOT))
	if not did_load:
		_cleanup_test_save()
		_fail("SaveSystem.load_from_slot(%d) failed to recover from .bak" % TEST_SAVE_SLOT)
		return

	await _step_physics(15, player)
	var loaded_hour: float = float(clock.get(&"total_game_hours"))
	_cleanup_test_save()

	if absf(loaded_hour - saved_hour) > 0.15:
		_fail("Backup-recovered clock mismatch (expected first save %.2f, loaded %.2f)" % [saved_hour, loaded_hour])
		return
	if not _check_player_invariants(player, "post-load"):
		return

	# 6. Tech-debt invariants: CONFLICT-1 lock-on transition yaw, live subtitles clear, _packed_cache bound.
	var ps_node := root.get_node_or_null("/root/PlayerState")
	var combat_cam_script := load("res://camera/tps_combat_camera_state.gd") as GDScript
	if ps_node == null or combat_cam_script == null:
		_fail("Could not load PlayerState or TpsCombatCameraState for CONFLICT-1 check")
		return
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
		return
	if bool(exit_res.get("apply_yaw", true)):
		_fail("CONFLICT-1 regression: TRANSITION->EXPLORE must release yaw to free-look")
		return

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
				return
			sound_node.set(&"has_subtitles", false)
			if subs_node.get_child_count() != 0:
				sound_node.set(&"has_subtitles", prev_subs)
				_fail("Subtitles failed to clear active captions immediately on toggle off")
				return
		sound_node.set(&"has_subtitles", prev_subs)
		sound_node.call(&"save_settings_now")

	var stream_node := root.get_node_or_null("/root/StreamingSystems")
	if stream_node != null:
		var cache_sz: int = int(stream_node.call(&"get_packed_cache_size"))
		var max_cap: int = int(stream_node.get(&"MAX_PACKED_CACHE_SIZE"))
		if cache_sz > max_cap:
			_fail("StreamingSystems _packed_cache exceeded cap (%d > %d)" % [cache_sz, max_cap])
			return

	var pos_delta: float = player.global_position.distance_to(saved_pos)
	var elapsed_s: float = float(Time.get_ticks_msec() - _start_msec) / 1000.0
	print(
		"PLAYTEST_BOT=PASS mode=%s moved=%.1fm map_pois=%d weather=ok save_bak=ok debt=ok food=%.2f->%.2f->%.2f warmth=%.2f->%.2f->%.2f cap=%.2f save_pos_err=%.2fm elapsed=%.1fs"
		% [
			_mode, _moved_distance, map_pois,
			food_before, food_after_wait, food_recovered,
			warmth_before, warmth_after_wait, warmth_recovered,
			cap_when_needy, pos_delta, elapsed_s,
		]
	)
	quit(0)


func _run_realtime_soak(player: Node3D, needs: Node, duration_sec: float) -> bool:
	var soak_start: int = Time.get_ticks_msec()
	var cycle: int = 0
	var actions: Array[StringName] = [&"move_forward", &"move_right", &"move_backward", &"move_left"]
	while float(Time.get_ticks_msec() - soak_start) / 1000.0 < duration_sec:
		var act: StringName = actions[cycle % actions.size()]
		await _hold_action(act, 90, player)
		await _step_physics(60, player)
		if not _check_player_invariants(player, "soak-%d" % cycle):
			return false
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

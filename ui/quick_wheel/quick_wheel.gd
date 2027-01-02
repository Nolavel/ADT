# =============================================================================
# quick_wheel.gd — Elastic Two-Tier Radial Gear & Provisions Wheel (Hold [Tab]).
#
# Tactile radial selector inspired by elastic fisheye wheel ergonomics, crafted
# strictly in ADT's Blackrock torn India-ink + warm aged paper + brushed brass
# language (docs/visual_language.md §10):
#
#   - Quick tap [Tab] (< HOLD_OPEN_TIME): handled by player.gd for instant
#     draw/holster cycle (zero slowdown for quick combat draws).
#   - Hold [Tab] (>= HOLD_OPEN_TIME): opens this wheel over the live street
#     with gentle 0.25× slow-motion (unscaled real-time UI spring physics) and
#     unfurls the hero's temple Votive via InputSystems.register_ui_overlay().
#   - Tier 1 (Inner Ring): hovering any sector elastically widens its arc (~2×)
#     and pops its outer rim outward while neighbors smoothly compress around
#     the watchmaker compass ring. Center hub shows live factual stats.
#   - Tier 2 ("Keep going" Outer Ring): pulling further out past the inner ring
#     blooms curved sub-action pills outside the active sector (e.g. DRAW /
#     RELOAD / HOLSTER for Carbine, or actual packed snacks/drinks for RATIONS
#     and DRINKS). Releasing [Tab] commits the highlighted choice in one motion.
#   - Pressing [Esc] cancels without committing and immediately restores 1.0×.
# =============================================================================
class_name QuickWheel
extends Control

## Hold duration on [Tab] (real unscaled seconds) before the wheel unfurls.
## Kept in sync with player.gd's quick-tap threshold.
const HOLD_OPEN_TIME: float = 0.17
const SLOWMO_SCALE: float = 0.25
const SLOWMO_ENTER_TIME: float = 0.10

# --- ADT Blackrock + Warm Paper + Brushed Brass Palette ---
const COL_SOOT_FILL := Color(0.055, 0.047, 0.040, 0.88)
const COL_SOOT_DEEP := Color(0.028, 0.023, 0.019, 0.96)
const COL_SOOT_PILL := Color(0.070, 0.060, 0.050, 0.92)
const COL_SOOT_PILL_ACTIVE := Color(0.030, 0.024, 0.019, 0.98)
const COL_PAPER := Color(0.94, 0.89, 0.78, 0.96)
const COL_PAPER_SOFT := Color(0.94, 0.89, 0.78, 0.68)
const COL_PAPER_MUTED := Color(0.78, 0.73, 0.63, 0.56)
const COL_PAPER_RIM := Color(0.94, 0.89, 0.78, 0.25)
const COL_INK_TEXT := Color(0.045, 0.038, 0.032, 0.98)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)
const COL_EMBER := Color(0.93, 0.61, 0.24, 1.0)
const COL_BRICK := Color(0.86, 0.28, 0.20, 0.96)

# --- Geometry constants (base 720p pixels, scaled cleanly to viewport) ---
const BASE_HUB_R: float = 66.0
const BASE_RING_IN: float = 76.0
const BASE_RING_OUT_IDLE: float = 132.0
const BASE_RING_OUT_ACTIVE: float = 146.0
const BASE_TIER2_ENTER: float = 142.0
const BASE_TIER2_EXIT: float = 130.0
const BASE_SUB_IN: float = 156.0
const BASE_SUB_OUT: float = 202.0
const BASE_TICK_R: float = 150.0
const BASE_MAX_POINTER_R: float = 228.0
const GAP_RAD: float = 0.064
const SUB_GAP_RAD: float = 0.055
const TICK_COUNT: int = 48

# --- Spring constants (real unscaled seconds, clamped by SpringPoint.MAX_STEP) ---
const WEIGHT_STIFFNESS: float = 240.0
const WEIGHT_DAMPING: float = 24.0
const HOVER_STIFFNESS: float = 260.0
const HOVER_DAMPING: float = 25.0
const OPEN_STIFFNESS: float = 280.0
const OPEN_DAMPING: float = 24.0

@onready var _ink_backdrop: ColorRect = $InkBackdrop
@onready var _wheel_draw: Control = $WheelDraw

var _player: Node3D = null
var _equipment: EquipmentComponent = null
var _inventory: InventoryComponent = null
var _weapon: WeaponComponent = null
var _needs: NeedsComponent = null
var _health: HealthComponent = null
var _iris_records: IrisRecords = null

var _is_open: bool = false
var _slowmo_active: bool = false
var _slowmo_t: float = 0.0
var _last_tick_usec: int = 0
var _ink_mat: ShaderMaterial = null

## Sector model rebuilt on open:
## { id, title, icon, hub_main, hub_sub, is_equipped, is_empty,
##   commit_action: Callable, sub_actions: Array[Dictionary] }
var _sectors: Array[Dictionary] = []

## Spring-animated visual state per sector
var _weights: PackedFloat32Array = PackedFloat32Array()
var _weight_vels: PackedFloat32Array = PackedFloat32Array()
var _hover_ts: PackedFloat32Array = PackedFloat32Array()
var _hover_vels: PackedFloat32Array = PackedFloat32Array()
var _arc_starts: PackedFloat32Array = PackedFloat32Array()
var _arc_ends: PackedFloat32Array = PackedFloat32Array()
var _arc_mids: PackedFloat32Array = PackedFloat32Array()

var _wheel_phase: float = 0.0
var _wheel_phase_vel: float = 0.0
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _tier2_t: float = 0.0
var _tier2_vel: float = 0.0
var _tier2_parent_idx: int = -1

var _hovered_sector: int = -1
var _in_tier2: bool = false
var _hovered_sub: int = -1

var _pointer_offset: Vector2 = Vector2.ZERO
var _debug_pointer_override: bool = false
var _suppress_hold_until_release: bool = false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _ink_backdrop != null and _ink_backdrop.material is ShaderMaterial:
		_ink_mat = _ink_backdrop.material as ShaderMaterial
		_ink_mat.set_shader_parameter(&"progress", 0.0)
	if _wheel_draw != null:
		_wheel_draw.draw.connect(_draw_wheel)

	InputSystems.draw_holster_held.connect(_on_draw_holster_held)
	InputSystems.draw_holster_released.connect(_on_draw_holster_released)
	InputSystems.inventory_pressed.connect(_on_other_overlay_requested)
	InputSystems.map_pressed.connect(_on_other_overlay_requested)
	PlayerState.mode_changed.connect(_on_player_mode_changed)


func _exit_tree() -> void:
	_restore_time_scale()
	InputSystems.unregister_ui_overlay(self)


func on_world_ready(context: WorldContext) -> void:
	if context == null or context.player == null:
		return
	_player = context.player
	_equipment = _player.get_node_or_null(^"EquipmentComponent") as EquipmentComponent
	_inventory = _player.get_node_or_null(^"InventoryComponent") as InventoryComponent
	_weapon = _player.get_node_or_null(^"WeaponComponent") as WeaponComponent
	_needs = _player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	_health = _player.get_node_or_null(^"HealthComponent") as HealthComponent
	if is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	if _health != null:
		_health.died.connect(close_overlay)


func _input(event: InputEvent) -> void:
	if not _is_open or _debug_pointer_override:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var center: Vector2 = size * 0.5
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			_pointer_offset = mm.position - center
		else:
			_pointer_offset += mm.relative
		var s: float = _ui_scale()
		var max_r: float = BASE_MAX_POINTER_R * s
		if _pointer_offset.length() > max_r:
			_pointer_offset = _pointer_offset.normalized() * max_r
		_update_selection_from_pointer(true)


func _process(_delta: float) -> void:
	if not visible and not _is_open:
		return
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = 0.016
	if _last_tick_usec > 0:
		real_dt = clampf(float(now_usec - _last_tick_usec) * 1e-6, 0.0001, SpringPoint.MAX_STEP)
	_last_tick_usec = now_usec

	_step_slowmo(real_dt)
	if _is_open and not _debug_pointer_override:
		var stick: Vector2 = InputSystems.get_right_stick_vector()
		if stick.length() > 0.22:
			var max_r: float = BASE_MAX_POINTER_R * _ui_scale()
			_pointer_offset = stick * max_r
			_update_selection_from_pointer(true)
	_step_springs(real_dt)
	_update_backdrop_shader()
	if _wheel_draw != null:
		_wheel_draw.queue_redraw()

	if not _is_open and _open_t <= 0.01:
		visible = false
		_open_t = 0.0
		_open_vel = 0.0


# =============================================================================
# OPEN / CLOSE / COMMIT LIFECYCLE
# =============================================================================

func _on_draw_holster_held(duration: float) -> void:
	if _suppress_hold_until_release or _is_open:
		return
	if duration < HOLD_OPEN_TIME:
		return
	if not _can_open():
		return
	open_wheel()


func _on_draw_holster_released(_duration: float) -> void:
	_suppress_hold_until_release = false
	if _is_open:
		commit_and_close()


func _on_other_overlay_requested() -> void:
	if _is_open:
		close_overlay()


func _on_player_mode_changed(_old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	if new_mode != PlayerState.Mode.ON_FOOT and _is_open:
		close_overlay()


func _can_open() -> bool:
	if _player == null or _equipment == null:
		return false
	if PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return false
	if _health != null and _health.current_health <= 0.0:
		return false
	if InputSystems.has_ui_overlay():
		return false
	return true


func open_wheel() -> void:
	if _is_open:
		return
	_rebuild_sectors()
	if _sectors.is_empty():
		return
	_is_open = true
	visible = true
	_last_tick_usec = Time.get_ticks_usec()
	_pointer_offset = Vector2.ZERO
	_debug_pointer_override = false
	_hovered_sector = -1
	_in_tier2 = false
	_hovered_sub = -1
	_tier2_parent_idx = -1
	_tier2_t = 0.0
	_tier2_vel = 0.0
	_wheel_phase = 0.0
	_wheel_phase_vel = 0.0

	_init_sector_springs()
	_activate_slowmo()
	InputSystems.register_ui_overlay(self)
	if is_inside_tree() and get_viewport() != null and size.length_squared() > 1.0:
		get_viewport().warp_mouse(size * 0.5)
	SoundSystems.play(&"menu_tick")
	if _wheel_draw != null:
		_wheel_draw.queue_redraw()


## Cancels without executing any action (called by Escape / death / mode change).
func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	_suppress_hold_until_release = true
	_restore_time_scale()
	InputSystems.unregister_ui_overlay(self)
	SoundSystems.play(&"menu_tick")


## Commits the highlighted Tier-2 sub-action or Tier-1 sector, then closes.
func commit_and_close() -> void:
	if not _is_open:
		return
	var action: Callable = Callable()
	if _in_tier2 and _hovered_sector >= 0 and _hovered_sector < _sectors.size():
		var subs: Array = _sectors[_hovered_sector].get("sub_actions", [])
		if _hovered_sub >= 0 and _hovered_sub < subs.size():
			action = subs[_hovered_sub].get("action", Callable())
	elif _hovered_sector >= 0 and _hovered_sector < _sectors.size():
		action = _sectors[_hovered_sector].get("commit_action", Callable())

	_is_open = false
	_restore_time_scale()
	InputSystems.unregister_ui_overlay(self)

	if action.is_valid():
		SoundSystems.play(&"menu_tick")
		action.call()
	else:
		SoundSystems.play(&"menu_tick")


func is_open() -> bool:
	return _is_open


## Programmatic helper for deterministic preview captures & automated tests.
func set_debug_pointer_offset(offset: Vector2) -> void:
	_debug_pointer_override = true
	_pointer_offset = offset
	_update_selection_from_pointer(false)


## Scale-aware version taking an angle (radians) and 720p-base radius.
func set_debug_pointer_normalized(angle_rad: float, radius_720: float) -> void:
	set_debug_pointer_offset(Vector2(cos(angle_rad), sin(angle_rad)) * (radius_720 * _ui_scale()))


## Advances spring visuals deterministically without waiting on wall clock.
func step_visuals_for_preview(seconds: float) -> void:
	var remaining: float = maxf(seconds, 0.0)
	var step: float = 1.0 / 60.0
	while remaining > 0.0:
		var dt: float = minf(step, remaining)
		_step_springs(dt)
		remaining -= dt
	_update_backdrop_shader()
	if _wheel_draw != null:
		_wheel_draw.queue_redraw()


func _activate_slowmo() -> void:
	_slowmo_active = true
	_slowmo_t = 0.0


func _step_slowmo(real_dt: float) -> void:
	if not _slowmo_active:
		return
	if not _is_open:
		_restore_time_scale()
		return
	_slowmo_t = minf(_slowmo_t + real_dt / maxf(SLOWMO_ENTER_TIME, 0.01), 1.0)
	var eased: float = 1.0 - pow(1.0 - _slowmo_t, 3.0)
	Engine.time_scale = lerpf(1.0, SLOWMO_SCALE, eased)


func _restore_time_scale() -> void:
	_slowmo_active = false
	_slowmo_t = 0.0
	Engine.time_scale = 1.0


# =============================================================================
# DYNAMIC SECTOR BUILDER (LIVE PLAYER GEAR, PROVISIONS, STANCE, CREDITS)
# =============================================================================

func _rebuild_sectors() -> void:
	_sectors.clear()
	if _equipment == null:
		return

	# 1. HANDS (12 o'clock) — Holster / Clear Hands + Peace/Combat stance
	var drawn_id: StringName = _equipment.get_drawn()
	var drawn_from: StringName = _equipment.get_drawn_from()
	var stance_name: String = "COMBAT" if PlayerState.stance == PlayerState.Stance.COMBAT else "PEACE"
	var hands_main: String = "HOLSTER" if drawn_id != &"" else stance_name
	var hands_sub: String = "CLEAR HANDS · PEACE" if drawn_id != &"" else "EMPTY HANDS"
	var hands_subs: Array[Dictionary] = [
		{
			"label": "HOLSTER",
			"hub_main": "HOLSTER",
			"hub_sub": "CLEAR HANDS · PEACE",
			"action": func() -> void:
				if _equipment != null:
					_equipment.holster()
				PlayerState.set_stance(PlayerState.Stance.PEACE),
		},
		{
			"label": "PEACE",
			"hub_main": "PEACE",
			"hub_sub": "LOWER HANDS & GEAR",
			"action": func() -> void:
				PlayerState.set_stance(PlayerState.Stance.PEACE),
		},
		{
			"label": "COMBAT",
			"hub_main": "COMBAT",
			"hub_sub": "RAISE FISTS · READY",
			"action": func() -> void:
				PlayerState.set_stance(PlayerState.Stance.COMBAT),
		},
		{
			"label": "LIGHT",
			"hub_main": "LIGHT",
			"hub_sub": "VOTIVE TEMPLE BEAM [B]",
			"action": func() -> void:
				InputSystems.votive_light_toggled.emit(),
		},
	]
	_sectors.append({
		"id": &"hands",
		"title": "HANDS",
		"icon": &"hands",
		"hub_main": hands_main,
		"hub_sub": hands_sub,
		"is_equipped": drawn_id == &"",
		"is_empty": false,
		"commit_action": func() -> void:
			if _equipment != null and _equipment.get_drawn() != &"":
				_equipment.holster()
				PlayerState.set_stance(PlayerState.Stance.PEACE)
			else:
				var next_s := PlayerState.Stance.PEACE if PlayerState.stance == PlayerState.Stance.COMBAT else PlayerState.Stance.COMBAT
				PlayerState.set_stance(next_s),
		"sub_actions": hands_subs,
	})

	# 2. DRAWABLE GEAR ON BODY & IN POCKETS (including currently drawn item in its home slot)
	var gear_entries: Array[Dictionary] = _collect_drawable_gear(drawn_id, drawn_from)
	for entry: Dictionary in gear_entries:
		_sectors.append(_build_gear_sector(entry))

	# 3. RATIONS (solid food in pack — EAT)
	var food_stacks: Array[Dictionary] = _collect_consumables(true)
	_sectors.append(_build_provision_sector(&"rations", "RATIONS", &"rations", food_stacks, "FOOD"))

	# 4. DRINKS (liquids & stim chews in pack — DRINK / CHEW)
	var drink_stacks: Array[Dictionary] = _collect_consumables(false)
	_sectors.append(_build_provision_sector(&"drinks", "DRINKS", &"drinks", drink_stacks, "DRINK"))

	# 5. STANCE & CAMERA SHOULDER
	var stance_subs: Array[Dictionary] = [
		{
			"label": "PEACE",
			"hub_main": "PEACE",
			"hub_sub": "CALM POSTURE",
			"action": func() -> void: PlayerState.set_stance(PlayerState.Stance.PEACE),
		},
		{
			"label": "COMBAT",
			"hub_main": "COMBAT",
			"hub_sub": "READY POSTURE",
			"action": func() -> void: PlayerState.set_stance(PlayerState.Stance.COMBAT),
		},
		{
			"label": "SHOULDER",
			"hub_main": "FLIP",
			"hub_sub": "SWITCH CAMERA SHOULDER",
			"action": func() -> void: InputSystems.trigger_switch_shoulder(),
		},
	]
	_sectors.append({
		"id": &"stance",
		"title": "STANCE",
		"icon": &"stance",
		"hub_main": stance_name,
		"hub_sub": "POSTURE · SHOULDER",
		"is_equipped": PlayerState.stance == PlayerState.Stance.COMBAT,
		"is_empty": false,
		"commit_action": func() -> void:
			var next_s := PlayerState.Stance.PEACE if PlayerState.stance == PlayerState.Stance.COMBAT else PlayerState.Stance.COMBAT
			PlayerState.set_stance(next_s),
		"sub_actions": stance_subs,
	})

	# 6. TOKENS & QUICK OVERLAYS (EYE balance + coupons)
	if _iris_records == null and is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var eye_credit: int = 0
	if _iris_records != null and _player != null and _player.has_method(&"get_actor_id"):
		eye_credit = _iris_records.get_credit(_player.call(&"get_actor_id"))
	var coupons: int = _inventory.get_count(FareGates.COUPON) if _inventory != null else 0
	var credit_subs: Array[Dictionary] = [
		{
			"label": "PACK",
			"hub_main": "PACK",
			"hub_sub": "OPEN INVENTORY SHEET [I]",
			"action": func() -> void: InputSystems.inventory_pressed.emit(),
		},
		{
			"label": "ATLAS",
			"hub_main": "ATLAS",
			"hub_sub": "OPEN STRATA MAP [M]",
			"action": func() -> void: InputSystems.map_pressed.emit(),
		},
	]
	_sectors.append({
		"id": &"credits",
		"title": "IRIS ID",
		"icon": &"credits",
		"hub_main": "%d" % eye_credit,
		"hub_sub": "TOKENS ON YOUR EYE · %d COUPONS" % coupons,
		"is_equipped": false,
		"is_empty": false,
		"commit_action": func() -> void: InputSystems.inventory_pressed.emit(),
		"sub_actions": credit_subs,
	})


func _collect_drawable_gear(drawn_id: StringName, drawn_from: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var seen_paths: Dictionary = {}

	# Include currently drawn item first (or in its home slot order)
	if drawn_id != &"":
		var d_item := ItemCatalog.get_item(drawn_id)
		if d_item != null and d_item.can_use_in_hands:
			entries.append({
				"item_id": drawn_id,
				"item": d_item,
				"slot_path": drawn_from,
				"is_drawn": true,
			})
			seen_paths[drawn_from] = true

	# Body slots (e.g. back -> carbine)
	if _equipment.layout != null:
		for body_slot in _equipment.layout.body_slots:
			if body_slot == null or not body_slot.accepts_non_garment:
				continue
			if seen_paths.has(body_slot.id):
				continue
			var iid: StringName = _equipment.get_equipped(body_slot.id)
			if iid == &"":
				continue
			var item := ItemCatalog.get_item(iid)
			if item != null and item.can_use_in_hands:
				entries.append({
					"item_id": iid,
					"item": item,
					"slot_path": body_slot.id,
					"is_drawn": false,
				})
				seen_paths[body_slot.id] = true

	# Garment pockets
	for pocket: Dictionary in _equipment.get_available_pockets():
		var iid: StringName = pocket.get("item_id", &"")
		if iid == &"":
			continue
		var path: StringName = _equipment.pocket_path(pocket.get("body_slot", &""), pocket.get("pocket", &""))
		if seen_paths.has(path):
			continue
		var item := ItemCatalog.get_item(iid)
		if item != null and item.can_use_in_hands:
			entries.append({
				"item_id": iid,
				"item": item,
				"slot_path": path,
				"is_drawn": false,
			})
			seen_paths[path] = true

	# Cap gear sectors at 3 so total wheel stays <= 8 clean sectors
	if entries.size() > 3:
		entries.resize(3)
	return entries


func _build_gear_sector(entry: Dictionary) -> Dictionary:
	var item_id: StringName = entry["item_id"]
	var item: ItemResource = entry["item"]
	var slot_path: StringName = entry["slot_path"]
	var is_drawn: bool = entry["is_drawn"]
	var title: String = _short_title(item.display_name, String(item_id))

	var is_firearm: bool = item.magazine_size > 0
	var icon_kind: StringName = &"carbine" if is_firearm else &"tool"
	var hub_main: String = "IN HANDS" if is_drawn else "STOWED"
	var hub_sub: String = title
	var is_low_ammo: bool = false

	var rounds: int = 0
	var cap: int = item.magazine_size
	var reserve: int = 0
	if is_firearm and _weapon != null:
		rounds = _weapon.get_rounds(item_id)
		reserve = _weapon.get_reserve(item_id)
		hub_main = "%d / %d" % [rounds, cap]
		hub_sub = "%s · %d RES" % [title, reserve]
		is_low_ammo = (rounds == 0)

	var subs: Array[Dictionary] = []
	subs.append({
		"label": "READY" if is_drawn else "DRAW",
		"hub_main": "IN HANDS" if is_drawn else "DRAW",
		"hub_sub": "%s · %s" % [title, "ALREADY DRAWN" if is_drawn else "EQUIP INTO HANDS"],
		"action": func() -> void: _equip_slot(slot_path, is_drawn),
	})

	if is_firearm:
		var reload_sub: String = "MAG FULL (%d/%d)" % [rounds, cap] if rounds >= cap else ("NO RESERVE" if reserve <= 0 else "REFILL %d/%d · %d RES" % [rounds, cap, reserve])
		subs.append({
			"label": "RELOAD",
			"hub_main": "RELOAD",
			"hub_sub": reload_sub,
			"action": func() -> void:
				_equip_slot(slot_path, is_drawn)
				InputSystems.weapon_reload_pressed.emit(),
		})

	subs.append({
		"label": "HOLSTER",
		"hub_main": "HOLSTER",
		"hub_sub": "STOW %s TO BODY" % title,
		"action": func() -> void:
			if _equipment != null and _equipment.get_drawn() != &"":
				_equipment.holster(),
	})

	return {
		"id": item_id,
		"title": title,
		"icon": icon_kind,
		"hub_main": hub_main,
		"hub_sub": hub_sub,
		"is_equipped": is_drawn,
		"is_empty": is_low_ammo,
		"commit_action": func() -> void: _equip_slot(slot_path, is_drawn),
		"sub_actions": subs,
	}


func _collect_consumables(solid_food: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _inventory == null:
		return result
	for st: Dictionary in _inventory.get_stacks():
		var item: ItemResource = st.get("item") as ItemResource
		var cnt: int = int(st.get("count", 0))
		if item == null or cnt <= 0 or item.consume_verb not in ["EAT", "CHEW", "DRINK"]:
			continue
		var is_food: bool = item.consume_verb.to_upper() == "EAT"
		if is_food == solid_food:
			result.append({"item": item, "count": cnt})
	return result


func _build_provision_sector(
		sector_id: StringName,
		title: String,
		icon_kind: StringName,
		stacks: Array[Dictionary],
		kind_word: String
) -> Dictionary:
	var total_count: int = 0
	for st: Dictionary in stacks:
		total_count += int(st["count"])

	if total_count == 0:
		return {
			"id": sector_id,
			"title": title,
			"icon": icon_kind,
			"hub_main": "0",
			"hub_sub": "NO %s IN PACK" % title,
			"is_equipped": false,
			"is_empty": true,
			"commit_action": Callable(),
			"sub_actions": [],
		}

	var subs: Array[Dictionary] = []
	var max_pills: int = mini(stacks.size(), 4)
	for i: int in range(max_pills):
		var item: ItemResource = stacks[i]["item"]
		var cnt: int = int(stacks[i]["count"])
		var short_lbl: String = _snack_pill_label(item)
		var effect_main: String = _snack_effect_headline(item)
		var item_ref: ItemResource = item
		subs.append({
			"label": "%s ×%d" % [short_lbl, cnt] if cnt > 1 else short_lbl,
			"hub_main": effect_main,
			"hub_sub": "%s · %s" % [item.display_name.to_upper(), item.consume_verb.to_upper()],
			"action": func() -> void: _consume_item(item_ref),
		})

	var first_item: ItemResource = stacks[0]["item"]
	return {
		"id": sector_id,
		"title": title,
		"icon": icon_kind,
		"hub_main": "×%d" % total_count,
		"hub_sub": "%s · PULL OUT" % kind_word if stacks.size() > 1 else "%s · %s" % [first_item.display_name.to_upper(), first_item.consume_verb.to_upper()],
		"is_equipped": false,
		"is_empty": false,
		"commit_action": func() -> void: _consume_item(first_item),
		"sub_actions": subs,
	}


func _equip_slot(slot_path: StringName, already_drawn: bool) -> void:
	if _equipment == null:
		return
	if already_drawn:
		return
	if _equipment.get_drawn() != &"":
		_equipment.holster()
	if slot_path != &"":
		_equipment.draw(slot_path)


func _consume_item(item: ItemResource) -> void:
	if _inventory == null or _player == null or item == null:
		return
	var taken: ItemResource = _inventory.take(item.id)
	if taken == null:
		return
	if _needs != null:
		_needs.consume_item(taken, _player)


func _short_title(display_name: String, fallback_id: String) -> String:
	var raw: String = display_name.strip_edges() if not display_name.is_empty() else fallback_id.replace("_", " ")
	raw = raw.to_upper()
	if raw.length() <= 11:
		return raw
	return raw.substr(0, 10) + "…"


func _snack_pill_label(item: ItemResource) -> String:
	match item.id:
		&"thermo_udon":
			return "UDON"
		&"kelp_crumb":
			return "KELP"
		&"abyssal_tuna":
			return "TUNA"
		&"vermilion_syrup":
			return "SYRUP"
		&"volt_sludge":
			return "VOLT"
		&"spark_chew":
			return "CHEW"
		_:
			var words: PackedStringArray = item.display_name.to_upper().split(" ", false)
			return words[0] if not words.is_empty() else String(item.id).to_upper()


func _snack_effect_headline(item: ItemResource) -> String:
	if item.food_restore_hours > 0.0:
		return "+%dH FOOD" % int(roundf(item.food_restore_hours))
	if item.rest_restore_hours > 0.0:
		return "+%dH REST" % int(roundf(item.rest_restore_hours))
	if item.stamina_restore > 0.0:
		return "+%d STAM" % int(roundf(item.stamina_restore))
	if item.health_restore > 0.0:
		return "+%d HP" % int(roundf(item.health_restore))
	return item.consume_verb.to_upper()


# =============================================================================
# POINTER HIT-TESTING & SPRING PHYSICS
# =============================================================================

func _init_sector_springs() -> void:
	var n: int = _sectors.size()
	_weights.resize(n)
	_weight_vels.resize(n)
	_hover_ts.resize(n)
	_hover_vels.resize(n)
	_arc_starts.resize(n)
	_arc_ends.resize(n)
	_arc_mids.resize(n)
	for i: int in range(n):
		_weights[i] = 1.0
		_weight_vels[i] = 0.0
		_hover_ts[i] = 0.0
		_hover_vels[i] = 0.0
	_recompute_arcs()


func _update_selection_from_pointer(play_sound: bool) -> void:
	var n: int = _sectors.size()
	if n == 0:
		return
	var s: float = _ui_scale()
	var dist: float = _pointer_offset.length()
	var hub_deadzone: float = BASE_HUB_R * s * 0.88
	var prev_sector: int = _hovered_sector
	var prev_tier2: bool = _in_tier2
	var prev_sub: int = _hovered_sub

	if dist < hub_deadzone:
		_hovered_sector = -1
		_in_tier2 = false
		_hovered_sub = -1
	else:
		var ang: float = atan2(_pointer_offset.y, _pointer_offset.x)
		var enter_r: float = BASE_TIER2_ENTER * s
		var exit_r: float = BASE_TIER2_EXIT * s

		# While already in Tier 2, keep parent sector locked if cursor stays within
		# the outer sub-action arc corridor so sweeping across outer pills never
		# accidentally switches the parent sector.
		var locked_parent: bool = false
		if _in_tier2 and _hovered_sector >= 0 and _hovered_sector < n and dist >= exit_r:
			var subs: Array = _sectors[_hovered_sector].get("sub_actions", [])
			if not subs.is_empty():
				var parent_mid: float = _arc_mids[_hovered_sector]
				var sub_total: float = _sub_arc_total_span(subs.size())
				var rel: float = absf(_angle_diff(ang, parent_mid))
				if rel <= sub_total * 0.5 + 0.24:
					locked_parent = true

		if not locked_parent:
			_hovered_sector = _find_sector_for_angle(ang)

		var active_subs: Array = _sectors[_hovered_sector].get("sub_actions", []) if _hovered_sector >= 0 else []
		if active_subs.is_empty():
			_in_tier2 = false
			_hovered_sub = -1
		else:
			if not _in_tier2 and dist >= enter_r:
				_in_tier2 = true
				_tier2_parent_idx = _hovered_sector
			elif _in_tier2 and dist < exit_r:
				_in_tier2 = false
				_hovered_sub = -1

			if _in_tier2:
				_tier2_parent_idx = _hovered_sector
				_hovered_sub = _find_sub_for_angle(ang, _hovered_sector, active_subs.size())

	if play_sound:
		if _hovered_sector != prev_sector or _in_tier2 != prev_tier2 or _hovered_sub != prev_sub:
			SoundSystems.play(&"menu_tick")


func _find_sector_for_angle(ang: float) -> int:
	var n: int = _sectors.size()
	var best_idx: int = 0
	var best_err: float = INF
	for i: int in range(n):
		var err: float = absf(_angle_diff(ang, _arc_mids[i]))
		if err < best_err:
			best_err = err
			best_idx = i
	return best_idx


func _sub_arc_total_span(sub_count: int) -> float:
	if sub_count <= 1:
		return 0.42
	if sub_count == 2:
		return 0.92
	if sub_count == 3:
		return 1.32
	return 1.66


func _find_sub_for_angle(ang: float, sector_idx: int, sub_count: int) -> int:
	if sub_count <= 0 or sector_idx < 0 or sector_idx >= _arc_mids.size():
		return -1
	var mid: float = _arc_mids[sector_idx]
	var total_span: float = _sub_arc_total_span(sub_count)
	var start_a: float = mid - total_span * 0.5
	var rel: float = _angle_diff(ang, start_a)
	var t: float = clampf(rel / maxf(total_span, 0.001), 0.0, 0.9999)
	return int(floor(t * float(sub_count)))


func _step_springs(dt: float) -> void:
	var n: int = _sectors.size()
	if n == 0:
		return

	# Open / close scale spring
	var open_target: float = 1.0 if _is_open else 0.0
	var open_acc: float = (open_target - _open_t) * OPEN_STIFFNESS - _open_vel * OPEN_DAMPING
	_open_vel += open_acc * dt
	_open_t = clampf(_open_t + _open_vel * dt, 0.0, 1.12)

	# Tier-2 outer bloom spring
	var tier2_target: float = 1.0 if (_is_open and _in_tier2) else 0.0
	var t2_acc: float = (tier2_target - _tier2_t) * HOVER_STIFFNESS - _tier2_vel * HOVER_DAMPING
	_tier2_vel += t2_acc * dt
	_tier2_t = clampf(_tier2_t + _tier2_vel * dt, 0.0, 1.08)

	# Per-sector fisheye weight & hover pop-out springs
	for i: int in range(n):
		var target_w: float = 1.0
		var target_h: float = 0.0
		if _hovered_sector >= 0:
			var ring_dist: int = mini(absi(i - _hovered_sector), n - absi(i - _hovered_sector))
			if ring_dist == 0:
				target_w = 2.35
				target_h = 1.0
			elif ring_dist == 1:
				target_w = 1.08
				target_h = 0.0
			else:
				target_w = 0.70
				target_h = 0.0

		var aw: float = (target_w - _weights[i]) * WEIGHT_STIFFNESS - _weight_vels[i] * WEIGHT_DAMPING
		_weight_vels[i] += aw * dt
		_weights[i] = maxf(_weights[i] + _weight_vels[i] * dt, 0.25)

		var ah: float = (target_h - _hover_ts[i]) * HOVER_STIFFNESS - _hover_vels[i] * HOVER_DAMPING
		_hover_vels[i] += ah * dt
		_hover_ts[i] = clampf(_hover_ts[i] + _hover_vels[i] * dt, 0.0, 1.08)

	# Anchor hovered sector smoothly at its nominal rest midpoint so expanding
	# never causes the sector to drift away from the user's cursor.
	var phase_target: float = _compute_target_phase()
	var phase_err: float = _angle_diff(phase_target, _wheel_phase)
	var phase_acc: float = phase_err * WEIGHT_STIFFNESS - _wheel_phase_vel * WEIGHT_DAMPING
	_wheel_phase_vel += phase_acc * dt
	_wheel_phase += _wheel_phase_vel * dt

	_recompute_arcs()


func _compute_target_phase() -> float:
	var n: int = _sectors.size()
	if n == 0:
		return 0.0
	var total_w: float = 0.0
	for i: int in range(n):
		total_w += _weights[i]
	var usable: float = TAU - float(n) * GAP_RAD
	var anchor_idx: int = _hovered_sector if _hovered_sector >= 0 else 0
	var base_mid: float = -PI * 0.5 + float(anchor_idx) * (TAU / float(n))

	var cur: float = 0.0
	for i: int in range(n):
		var span: float = usable * (_weights[i] / total_w)
		var raw_mid: float = cur + span * 0.5
		if i == anchor_idx:
			return _angle_diff(base_mid, raw_mid)
		cur += span + GAP_RAD
	return 0.0


func _recompute_arcs() -> void:
	var n: int = _sectors.size()
	if n == 0:
		return
	var total_w: float = 0.0
	for i: int in range(n):
		total_w += _weights[i]
	var usable: float = TAU - float(n) * GAP_RAD
	var cur: float = _wheel_phase
	for i: int in range(n):
		var span: float = usable * (_weights[i] / total_w)
		_arc_starts[i] = cur
		_arc_ends[i] = cur + span
		_arc_mids[i] = cur + span * 0.5
		cur += span + GAP_RAD


func _update_backdrop_shader() -> void:
	if _ink_mat == null:
		return
	_ink_mat.set_shader_parameter(&"progress", clampf(_open_t, 0.0, 1.0))


func _ui_scale() -> float:
	var h: float = size.y if size.y > 1.0 else 720.0
	return clampf(h / 720.0, 0.85, 1.35)


# =============================================================================
# PROCEDURAL BLACKROCK VECTOR RENDERER
# =============================================================================

func _draw_wheel() -> void:
	if _wheel_draw == null or _sectors.is_empty() or _open_t <= 0.005:
		return
	var c: Control = _wheel_draw
	var center: Vector2 = c.size * 0.5
	var s: float = _ui_scale()
	var sc: float = lerpf(0.76, 1.0, clampf(_open_t, 0.0, 1.0))
	var alpha: float = clampf(_open_t * 1.15, 0.0, 1.0)

	# 1. Watchmaker precision compass ticks (48 ticks, expanding smoothly for Tier 2)
	_draw_watchmaker_ticks(c, center, s * sc, alpha)

	# 2. Tier-1 Elastic Fisheye Annular Sectors
	var n: int = _sectors.size()
	for i: int in range(n):
		_draw_sector(c, center, i, s * sc, alpha)

	# 3. Tier-2 Outer Curved Sub-Action Pills ("Keep going to see its actions")
	if _tier2_t > 0.02 and _tier2_parent_idx >= 0 and _tier2_parent_idx < n:
		_draw_tier2_pills(c, center, _tier2_parent_idx, s * sc, alpha)

	# 4. Center Hub Medallion + Live Readout + Directional Brass Needle
	_draw_center_hub(c, center, s * sc, alpha)

	# 5. Subtle radial pull hairline & pointer diamond
	_draw_pointer_feedback(c, center, s * sc, alpha)

	# 6. Bottom breadcrumb caption
	_draw_breadcrumb(c, center, s, alpha)


func _draw_watchmaker_ticks(c: Control, center: Vector2, s: float, alpha: float) -> void:
	var has_ptr: bool = _pointer_offset.length() >= BASE_HUB_R * s * 0.55
	var ptr_ang: float = atan2(_pointer_offset.y, _pointer_offset.x)
	var parent_mid: float = 0.0
	var parent_sub_half: float = 0.0
	var has_tier2_push: bool = _tier2_t > 0.01 and _tier2_parent_idx >= 0 and _tier2_parent_idx < _arc_mids.size()
	if has_tier2_push:
		parent_mid = _arc_mids[_tier2_parent_idx]
		var subs: Array = _sectors[_tier2_parent_idx].get("sub_actions", [])
		parent_sub_half = _sub_arc_total_span(subs.size()) * 0.5 + 0.14

	for i: int in range(TICK_COUNT):
		var a: float = -PI * 0.5 + float(i) * (TAU / float(TICK_COUNT))
		var is_major: bool = (i % 4) == 0

		# Gently push ticks outward around active Tier-2 outer pills
		var push_r: float = 0.0
		if has_tier2_push:
			var d_parent: float = absf(_angle_diff(a, parent_mid))
			if d_parent < parent_sub_half + 0.20:
				var push_factor: float = 1.0 - smoothstep(parent_sub_half - 0.05, parent_sub_half + 0.20, d_parent)
				push_r = (BASE_SUB_OUT - BASE_TICK_R + 12.0) * s * push_factor * clampf(_tier2_t, 0.0, 1.0)

		# Also bump ticks slightly where the hovered Tier-1 sector pops outward
		var pop_r: float = 0.0
		if _hovered_sector >= 0 and _hovered_sector < _arc_mids.size():
			var d_hov: float = absf(_angle_diff(a, _arc_mids[_hovered_sector]))
			var hov_half: float = (_arc_ends[_hovered_sector] - _arc_starts[_hovered_sector]) * 0.5
			if d_hov < hov_half + 0.15:
				var pop_f: float = 1.0 - smoothstep(hov_half - 0.05, hov_half + 0.15, d_hov)
				pop_r = 10.0 * s * pop_f * clampf(_hover_ts[_hovered_sector], 0.0, 1.0)

		var highlight: float = 0.0
		if has_ptr:
			var d_ptr: float = absf(_angle_diff(a, ptr_ang))
			highlight = clampf(1.0 - d_ptr / 0.42, 0.0, 1.0)

		var r0: float = BASE_TICK_R * s + maxf(pop_r, push_r)
		var tick_len: float = (9.5 if is_major else 5.5) * s + highlight * 5.0 * s
		var r1: float = r0 + tick_len
		var dir: Vector2 = Vector2(cos(a), sin(a))

		var col: Color = COL_PAPER.lerp(COL_BRASS_BRIGHT, highlight)
		col.a = lerpf(0.28 if is_major else 0.15, 0.94, highlight) * alpha
		var width: float = (1.6 if is_major else 1.1) + highlight * 0.9
		c.draw_line(center + dir * r0, center + dir * r1, col, width, true)


func _draw_sector(c: Control, center: Vector2, idx: int, s: float, alpha: float) -> void:
	var sec: Dictionary = _sectors[idx]
	var a0: float = _arc_starts[idx]
	var a1: float = _arc_ends[idx]
	var mid: float = _arc_mids[idx]
	var ht: float = clampf(_hover_ts[idx], 0.0, 1.0)
	var is_parent_in_t2: bool = (_in_tier2 and idx == _hovered_sector)

	var r_in: float = BASE_RING_IN * s
	var r_out: float = lerpf(BASE_RING_OUT_IDLE, BASE_RING_OUT_ACTIVE, ht) * s
	var corner_r: float = 11.5 * s
	var poly: PackedVector2Array = _build_rounded_annular_polygon(center, r_in, r_out, a0, a1, corner_r)
	if poly.size() < 3:
		return

	# Color transition:
	# - Idle: translucent soot ink + subtle warm paper hairline
	# - Tier 1 Active: flips cleanly to warm aged paper + brass border + soot ink glyph
	# - Parent while Tier 2 is active: deep warm soot with crisp brass frame so outer glow pill owns the spotlight
	var fill_col: Color
	var border_col: Color
	var border_w: float
	var content_col: Color

	if is_parent_in_t2:
		fill_col = Color(0.032, 0.026, 0.021, 0.95)
		border_col = COL_BRASS
		border_w = 2.0
		content_col = COL_PAPER
	else:
		fill_col = COL_SOOT_FILL.lerp(COL_PAPER, ht)
		border_col = COL_PAPER_RIM.lerp(COL_BRASS, ht)
		border_w = lerpf(1.2, 2.2, ht)
		content_col = COL_PAPER.lerp(COL_INK_TEXT, ht)

	if sec.get("is_empty", false) and ht < 0.2:
		content_col.a *= 0.45
		fill_col.a *= 0.85

	fill_col.a *= alpha
	border_col.a *= alpha
	content_col.a *= alpha

	c.draw_colored_polygon(poly, fill_col)
	var outline: PackedVector2Array = poly.duplicate()
	outline.append(poly[0])
	c.draw_polyline(outline, border_col, border_w, true)

	# Drawn / active indicator pip at inner rim
	if sec.get("is_equipped", false):
		var pip_pos: Vector2 = center + Vector2(cos(mid), sin(mid)) * (r_in + 8.5 * s)
		var pip_col: Color = (COL_INK_TEXT if (ht > 0.55 and not is_parent_in_t2) else COL_BRASS_BRIGHT)
		pip_col.a *= alpha
		c.draw_circle(pip_pos, 3.2 * s, pip_col)

	# Icon + arc-aligned label on expansion
	var r_mid: float = (r_in + r_out) * 0.5
	var icon_kind: StringName = sec.get("icon", &"tool")
	var label_t: float = clampf((ht - 0.22) / 0.78, 0.0, 1.0)

	if label_t <= 0.02:
		var icon_pos: Vector2 = center + Vector2(cos(mid), sin(mid)) * r_mid
		_draw_sector_icon(c, icon_pos, icon_kind, 11.5 * s, content_col)
	else:
		# Arrange icon + uppercase title cleanly along the tangent of the expanded arc
		var flip_bottom: bool = sin(mid) > 0.15
		var tan_angle: float = mid + PI * 0.5
		if flip_bottom:
			tan_angle -= PI
		var tan_dir: Vector2 = Vector2(cos(tan_angle), sin(tan_angle))
		var title: String = sec.get("title", "")
		var font: Font = UiTheme.font_display() if _is_pure_alpha_space(title) else UiTheme.font_mono()
		var fsize: int = int(roundf(15.5 * s))
		var text_w: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize).x if font != null else 56.0
		var icon_w: float = 22.0 * s
		var gap_w: float = 8.0 * s
		var total_w: float = icon_w + gap_w + text_w

		var arc_center: Vector2 = center + Vector2(cos(mid), sin(mid)) * r_mid
		var icon_pos: Vector2 = arc_center - tan_dir * (total_w * 0.5 - icon_w * 0.5) * label_t
		_draw_sector_icon(c, icon_pos, icon_kind, 12.0 * s, content_col)

		if font != null:
			var text_col: Color = content_col
			text_col.a *= label_t
			var text_center: Vector2 = arc_center + tan_dir * (total_w * 0.5 - text_w * 0.5)
			var ascent: float = font.get_ascent(fsize)
			var descent: float = font.get_descent(fsize)
			var y_off: float = (ascent - descent) * 0.5
			c.draw_set_transform(text_center, tan_angle, Vector2.ONE)
			c.draw_string(font, Vector2(-text_w * 0.5, y_off), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, text_col)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_tier2_pills(c: Control, center: Vector2, parent_idx: int, s: float, alpha: float) -> void:
	var subs: Array = _sectors[parent_idx].get("sub_actions", [])
	var m: int = subs.size()
	if m == 0:
		return
	var bloom: float = clampf(_tier2_t, 0.0, 1.0)
	var mid: float = _arc_mids[parent_idx]
	var total_span: float = _sub_arc_total_span(m) * lerpf(0.74, 1.0, bloom)
	var pill_span: float = (total_span - float(m - 1) * SUB_GAP_RAD) / float(m)
	var start_a: float = mid - total_span * 0.5

	var r_in: float = lerpf(BASE_RING_OUT_ACTIVE - 4.0, BASE_SUB_IN, bloom) * s
	var r_out: float = lerpf(BASE_RING_OUT_ACTIVE + 10.0, BASE_SUB_OUT, bloom) * s
	var corner_r: float = 10.0 * s

	for j: int in range(m):
		var sub: Dictionary = subs[j]
		var pa0: float = start_a + float(j) * (pill_span + SUB_GAP_RAD)
		var pa1: float = pa0 + pill_span
		var pmid: float = (pa0 + pa1) * 0.5
		var is_active: bool = (_in_tier2 and j == _hovered_sub)
		var pr_in: float = r_in + (2.0 * s if is_active else 0.0)
		var pr_out: float = r_out + (5.0 * s if is_active else 0.0)

		var poly: PackedVector2Array = _build_rounded_annular_polygon(center, pr_in, pr_out, pa0, pa1, corner_r)
		if poly.size() < 3:
			continue
		var outline: PackedVector2Array = poly.duplicate()
		outline.append(poly[0])

		# Active Tier-2 pill warm amber-brass ember halo glow (signature feel of Screenshot 3!)
		if is_active:
			for pass_i: int in range(4):
				var grow_w: float = (14.5 - float(pass_i) * 3.1) * s
				var halo_col: Color = COL_EMBER.lerp(COL_BRASS_BRIGHT, float(pass_i) / 3.0)
				halo_col.a = (0.14 + float(pass_i) * 0.085) * bloom * alpha
				c.draw_polyline(outline, halo_col, grow_w, true)

		var fill_col: Color = COL_SOOT_PILL_ACTIVE if is_active else COL_SOOT_PILL
		fill_col.a *= bloom * alpha
		c.draw_colored_polygon(poly, fill_col)

		var rim_col: Color = COL_BRASS_BRIGHT if is_active else Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.42)
		rim_col.a *= bloom * alpha
		c.draw_polyline(outline, rim_col, 2.3 if is_active else 1.2, true)

		# Pill text cleanly tangent-aligned and right-side-up
		var lbl: String = sub.get("label", "")
		var font: Font = UiTheme.font_display() if _is_pure_alpha_space(lbl) else UiTheme.font_body_bold()
		if font != null:
			var fsize: int = int(roundf((14.5 if is_active else 12.2) * s))
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize).x
			var flip_bottom: bool = sin(pmid) > 0.15
			var tan_angle: float = pmid + PI * 0.5
			if flip_bottom:
				tan_angle -= PI
			var r_text: float = (pr_in + pr_out) * 0.5
			var text_pos: Vector2 = center + Vector2(cos(pmid), sin(pmid)) * r_text
			var y_off: float = (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
			var tcol: Color = COL_PAPER if is_active else COL_PAPER_SOFT
			tcol.a *= bloom * alpha
			c.draw_set_transform(text_pos, tan_angle, Vector2.ONE)
			c.draw_string(font, Vector2(-tw * 0.5, y_off), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, tcol)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_center_hub(c: Control, center: Vector2, s: float, alpha: float) -> void:
	var hub_r: float = BASE_HUB_R * s

	# Soft soot shadow halo under hub
	var shadow_col := Color(0.0, 0.0, 0.0, 0.45 * alpha)
	c.draw_circle(center, hub_r + 5.0 * s, shadow_col)

	# Deep ink hub fill
	var fill := COL_SOOT_DEEP
	fill.a *= alpha
	c.draw_circle(center, hub_r, fill)

	# Thin inner paper ring + crisp outer brass ring
	var inner_ring := Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.16 * alpha)
	c.draw_arc(center, hub_r - 5.5 * s, 0.0, TAU, 56, inner_ring, 1.0, true)

	var outer_ring: Color = COL_BRASS if _hovered_sector >= 0 else Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.42)
	outer_ring.a *= alpha
	c.draw_arc(center, hub_r, 0.0, TAU, 64, outer_ring, 1.9 if _hovered_sector >= 0 else 1.3, true)

	# Directional brass pointer triangle riding the hub rim
	if _pointer_offset.length() >= hub_r * 0.35:
		var dir: Vector2 = _pointer_offset.normalized()
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var tip: Vector2 = center + dir * (hub_r + 6.5 * s)
		var base_l: Vector2 = center + dir * (hub_r - 1.5 * s) + perp * (4.5 * s)
		var base_r: Vector2 = center + dir * (hub_r - 1.5 * s) - perp * (4.5 * s)
		var tri_col: Color = COL_BRASS_BRIGHT
		tri_col.a *= alpha
		c.draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), tri_col)

	# Determine live hub copy
	var main_txt: String = "GEAR"
	var sub_txt: String = "SLIDE TO SELECT"
	var extra_txt: String = ""
	var main_col: Color = COL_PAPER

	if _in_tier2 and _hovered_sector >= 0 and _hovered_sector < _sectors.size():
		var subs: Array = _sectors[_hovered_sector].get("sub_actions", [])
		if _hovered_sub >= 0 and _hovered_sub < subs.size():
			main_txt = subs[_hovered_sub].get("hub_main", "")
			sub_txt = subs[_hovered_sub].get("hub_sub", "")
			main_col = COL_BRASS_BRIGHT
	elif _hovered_sector >= 0 and _hovered_sector < _sectors.size():
		var sec: Dictionary = _sectors[_hovered_sector]
		main_txt = sec.get("hub_main", "")
		sub_txt = sec.get("hub_sub", "")
		if sec.get("is_empty", false):
			main_col = COL_BRICK
		var subs: Array = sec.get("sub_actions", [])
		if not subs.is_empty():
			extra_txt = "PULL OUT >>"

	# Draw headline (BlackRock for pure A-Z; AveriaBold for numerals / + x so every glyph renders)
	var use_display: bool = _is_pure_alpha_space(main_txt) and main_txt.length() <= 8
	var main_font: Font = UiTheme.font_display() if use_display else UiTheme.font_body_bold()
	if main_font == null:
		main_font = UiTheme.font_mono()
	var main_size: int = int(roundf((27.0 if main_txt.length() <= 6 else 20.0) * s))
	if main_font != null:
		var mw: float = main_font.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, main_size).x
		var max_w: float = hub_r * 1.68
		while mw > max_w and main_size > 12:
			main_size -= 1
			mw = main_font.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, main_size).x
		var mc: Color = main_col
		mc.a *= alpha
		c.draw_string(main_font, Vector2(center.x - mw * 0.5, center.y - 2.0 * s), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, main_size, mc)

	# Draw factual subtitle (wrapped neatly if needed)
	var sub_font: Font = UiTheme.font_mono()
	if sub_font != null:
		var sub_size: int = int(roundf(10.5 * s))
		var sw: float = sub_font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sub_size).x
		var max_sub_w: float = hub_r * 1.72
		var sc_col: Color = COL_BRASS if _hovered_sector >= 0 else COL_PAPER_MUTED
		sc_col.a *= alpha
		if sw <= max_sub_w:
			c.draw_string(sub_font, Vector2(center.x - sw * 0.5, center.y + 16.0 * s), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sub_size, sc_col)
		else:
			var parts: PackedStringArray = sub_txt.split(" · ", false)
			if parts.size() >= 2:
				var w0: float = sub_font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, sub_size).x
				var w1: float = sub_font.get_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, sub_size).x
				c.draw_string(sub_font, Vector2(center.x - w0 * 0.5, center.y + 14.0 * s), parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, sub_size, sc_col)
				c.draw_string(sub_font, Vector2(center.x - w1 * 0.5, center.y + 27.0 * s), parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, sub_size, Color(COL_PAPER_SOFT.r, COL_PAPER_SOFT.g, COL_PAPER_SOFT.b, 0.78 * alpha))
			else:
				c.draw_string(sub_font, Vector2(center.x - max_sub_w * 0.5, center.y + 16.0 * s), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, max_sub_w, sub_size, sc_col)

		if not extra_txt.is_empty():
			var ew: float = sub_font.get_string_size(extra_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(roundf(9.0 * s))).x
			var ec := Color(COL_PAPER_MUTED.r, COL_PAPER_MUTED.g, COL_PAPER_MUTED.b, 0.72 * alpha)
			c.draw_string(sub_font, Vector2(center.x - ew * 0.5, center.y + 42.0 * s), extra_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(roundf(9.0 * s)), ec)


func _draw_pointer_feedback(c: Control, center: Vector2, s: float, alpha: float) -> void:
	var dist: float = _pointer_offset.length()
	if dist < 12.0 * s:
		return
	var dir: Vector2 = _pointer_offset / dist
	var p_tip: Vector2 = center + _pointer_offset
	var p_start: Vector2 = center + dir * minf(BASE_HUB_R * s + 7.0 * s, dist)
	if dist > BASE_HUB_R * s + 10.0 * s:
		var line_col := Color(COL_BRASS_BRIGHT.r, COL_BRASS_BRIGHT.g, COL_BRASS_BRIGHT.b, 0.24 * alpha)
		c.draw_line(p_start, p_tip, line_col, 1.1, true)

	# Crisp subtle watchmaker reticle ring at pointer tip (hollow so text stays unobstructed)
	var r: float = 5.5 * s
	var ring_col: Color = COL_BRASS_BRIGHT
	ring_col.a *= 0.62 * alpha
	c.draw_arc(p_tip, r, 0.0, TAU, 20, ring_col, 1.3, true)


func _draw_breadcrumb(c: Control, center: Vector2, s: float, alpha: float) -> void:
	var font: Font = UiTheme.font_mono()
	if font == null:
		return
	var text: String = "HOLD [TAB]  ·  SLIDE TO GEAR  ·  PULL FURTHER FOR ACTIONS  ·  [ESC] CANCEL"
	if _in_tier2 and _hovered_sector >= 0 and _hovered_sector < _sectors.size():
		var sec_title: String = _sectors[_hovered_sector].get("title", "")
		var subs: Array = _sectors[_hovered_sector].get("sub_actions", [])
		if _hovered_sub >= 0 and _hovered_sub < subs.size():
			var sub_lbl: String = subs[_hovered_sub].get("label", "")
			text = "%s  ·  %s  ·  RELEASE [TAB]" % [sec_title, sub_lbl]
	elif _hovered_sector >= 0 and _hovered_sector < _sectors.size():
		var sec: Dictionary = _sectors[_hovered_sector]
		var subs: Array = sec.get("sub_actions", [])
		if subs.is_empty():
			text = "%s  ·  %s" % [sec.get("title", ""), sec.get("hub_sub", "")]
		else:
			text = "%s  ·  RELEASE [TAB]  OR  PULL OUT FOR ACTIONS" % sec.get("title", "")

	var fsize: int = int(roundf(12.5 * s))
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize).x
	var y: float = center.y + 236.0 * s
	var shadow := Color(0.02, 0.015, 0.01, 0.85 * alpha)
	var col := Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.86 * alpha)
	c.draw_string(font, Vector2(center.x - tw * 0.5 + 1.0, y + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, shadow)
	c.draw_string(font, Vector2(center.x - tw * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, col)


# =============================================================================
# GEOMETRY & PROCEDURAL ICON HELPERS
# =============================================================================

## Builds a crisp rounded-corner annular sector polygon (matching the curved
## pill wedges of the reference without harsh sharp corners).
func _build_rounded_annular_polygon(
		center: Vector2,
		r_in: float,
		r_out: float,
		a0: float,
		a1: float,
		corner_r: float
) -> PackedVector2Array:
	var span: float = a1 - a0
	if span <= 0.02 or r_out <= r_in + 2.0:
		return PackedVector2Array()

	var cr: float = minf(corner_r, (r_out - r_in) * 0.44)
	var da_out: float = minf(cr / maxf(r_out - cr, 1.0), span * 0.36)
	var da_in: float = minf(cr / maxf(r_in + cr, 1.0), span * 0.36)

	var pts := PackedVector2Array()
	var corner_steps: int = 5

	# Outer arc from a0 + da_out to a1 - da_out
	var outer_steps: int = maxi(6, int(ceil((span - 2.0 * da_out) * 28.0)))
	for i: int in range(outer_steps + 1):
		var a: float = lerpf(a0 + da_out, a1 - da_out, float(i) / float(outer_steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r_out)

	# Top-right outer corner fillet (a1, r_out) -> radial edge a1
	var c_or: Vector2 = center + Vector2(cos(a1 - da_out), sin(a1 - da_out)) * (r_out - cr)
	for i: int in range(1, corner_steps + 1):
		var a: float = lerpf(a1 - da_out, a1 + PI * 0.5, float(i) / float(corner_steps))
		pts.append(c_or + Vector2(cos(a), sin(a)) * cr)

	# Bottom-right inner corner fillet (a1, r_in)
	var c_ir: Vector2 = center + Vector2(cos(a1 - da_in), sin(a1 - da_in)) * (r_in + cr)
	for i: int in range(corner_steps + 1):
		var a: float = lerpf(a1 + PI * 0.5, a1 - da_in + PI, float(i) / float(corner_steps))
		pts.append(c_ir + Vector2(cos(a), sin(a)) * cr)

	# Inner arc backwards from a1 - da_in to a0 + da_in
	var inner_steps: int = maxi(6, int(ceil((span - 2.0 * da_in) * 22.0)))
	for i: int in range(1, inner_steps + 1):
		var a: float = lerpf(a1 - da_in, a0 + da_in, float(i) / float(inner_steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r_in)

	# Bottom-left inner corner fillet (a0, r_in)
	var c_il: Vector2 = center + Vector2(cos(a0 + da_in), sin(a0 + da_in)) * (r_in + cr)
	for i: int in range(1, corner_steps + 1):
		var a: float = lerpf(a0 + da_in + PI, a0 + PI * 1.5, float(i) / float(corner_steps))
		pts.append(c_il + Vector2(cos(a), sin(a)) * cr)

	# Top-left outer corner fillet (a0, r_out)
	var c_ol: Vector2 = center + Vector2(cos(a0 + da_out), sin(a0 + da_out)) * (r_out - cr)
	for i: int in range(corner_steps):
		var a: float = lerpf(a0 + PI * 1.5, a0 + da_out + TAU, float(i) / float(corner_steps))
		pts.append(c_ol + Vector2(cos(a), sin(a)) * cr)

	return pts


## Draws clean procedural vector line-art icons (zero blurry raster scaling).
func _draw_sector_icon(c: Control, pos: Vector2, kind: StringName, sz: float, col: Color) -> void:
	var w: float = maxf(sz * 0.17, 1.6)
	match kind:
		&"hands":
			# Minimalist open hand / palm silhouette
			c.draw_line(pos + Vector2(-sz * 0.45, sz * 0.55), pos + Vector2(sz * 0.45, sz * 0.55), col, w, true)
			c.draw_line(pos + Vector2(-sz * 0.45, sz * 0.55), pos + Vector2(-sz * 0.55, -sz * 0.05), col, w, true)
			c.draw_line(pos + Vector2(sz * 0.45, sz * 0.55), pos + Vector2(sz * 0.50, -sz * 0.15), col, w, true)
			for fx: float in [-0.30, -0.05, 0.20, 0.44]:
				var top_y: float = -sz * (0.68 if absf(fx) < 0.22 else 0.50)
				c.draw_line(pos + Vector2(sz * fx, sz * 0.05), pos + Vector2(sz * fx, top_y), col, w, true)
		&"carbine":
			# Sleek angled tactical carbine profile
			c.draw_line(pos + Vector2(-sz * 0.85, sz * 0.30), pos + Vector2(sz * 0.88, -sz * 0.26), col, w * 1.35, true)
			c.draw_line(pos + Vector2(-sz * 0.85, sz * 0.30), pos + Vector2(-sz * 0.72, sz * 0.62), col, w * 1.2, true)
			c.draw_line(pos + Vector2(sz * 0.05, sz * 0.04), pos + Vector2(sz * 0.18, sz * 0.52), col, w * 1.15, true)
			c.draw_line(pos + Vector2(-sz * 0.22, -sz * 0.04), pos + Vector2(sz * 0.15, -sz * 0.16), col, w * 0.9, true)
			c.draw_line(pos + Vector2(-sz * 0.32, sz * 0.16), pos + Vector2(-sz * 0.40, sz * 0.52), col, w, true)
		&"rations":
			# Steaming noodle bowl + chopsticks (Thermo-Udon nod)
			c.draw_arc(pos + Vector2(0.0, sz * 0.08), sz * 0.62, 0.08, PI - 0.08, 16, col, w * 1.15, true)
			c.draw_line(pos + Vector2(-sz * 0.66, sz * 0.08), pos + Vector2(sz * 0.66, sz * 0.08), col, w, true)
			c.draw_line(pos + Vector2(-sz * 0.28, sz * 0.70), pos + Vector2(sz * 0.28, sz * 0.70), col, w, true)
			# Chopsticks angled across top
			c.draw_line(pos + Vector2(-sz * 0.38, -sz * 0.15), pos + Vector2(sz * 0.68, -sz * 0.58), col, w * 0.9, true)
			c.draw_line(pos + Vector2(-sz * 0.22, -sz * 0.10), pos + Vector2(sz * 0.72, -sz * 0.34), col, w * 0.9, true)
		&"drinks":
			# Slim cyber-canister / flask
			var rect := Rect2(pos + Vector2(-sz * 0.36, -sz * 0.42), Vector2(sz * 0.72, sz * 1.06))
			c.draw_rect(rect, col, false, w)
			c.draw_line(pos + Vector2(-sz * 0.22, -sz * 0.62), pos + Vector2(sz * 0.22, -sz * 0.62), col, w * 1.1, true)
			c.draw_line(pos + Vector2(-sz * 0.22, -sz * 0.62), pos + Vector2(-sz * 0.36, -sz * 0.42), col, w, true)
			c.draw_line(pos + Vector2(sz * 0.22, -sz * 0.62), pos + Vector2(sz * 0.36, -sz * 0.42), col, w, true)
			c.draw_line(pos + Vector2(-sz * 0.20, sz * 0.08), pos + Vector2(sz * 0.20, sz * 0.08), col, w * 0.9, true)
		&"stance":
			# Tactical stance chevron + diamond reticle
			var d: float = sz * 0.58
			c.draw_polyline(PackedVector2Array([
				pos + Vector2(0.0, -d),
				pos + Vector2(d, 0.0),
				pos + Vector2(0.0, d),
				pos + Vector2(-d, 0.0),
				pos + Vector2(0.0, -d),
			]), col, w, true)
			c.draw_circle(pos, sz * 0.16, col)
		&"credits":
			# Stylized Iris Eye symbol (IrisRecords)
			var pts_top := PackedVector2Array()
			var pts_bot := PackedVector2Array()
			for k: int in range(9):
				var t: float = float(k) / 8.0
				var x: float = lerpf(-sz * 0.72, sz * 0.72, t)
				var y: float = sin(t * PI) * sz * 0.46
				pts_top.append(pos + Vector2(x, -y))
				pts_bot.append(pos + Vector2(x, y))
			c.draw_polyline(pts_top, col, w, true)
			c.draw_polyline(pts_bot, col, w, true)
			c.draw_arc(pos, sz * 0.24, 0.0, TAU, 16, col, w, true)
			c.draw_circle(pos, sz * 0.09, col)
		_:
			# Generic pocket tool / blade glyph
			c.draw_line(pos + Vector2(-sz * 0.55, sz * 0.55), pos + Vector2(sz * 0.55, -sz * 0.55), col, w * 1.25, true)
			c.draw_arc(pos + Vector2(-sz * 0.40, sz * 0.40), sz * 0.24, 0.0, TAU, 12, col, w, true)


static func _angle_diff(target: float, current: float) -> float:
	var d: float = fmod(target - current + PI, TAU)
	if d < 0.0:
		d += TAU
	return d - PI


static func _is_pure_alpha_space(text: String) -> bool:
	if text.is_empty():
		return false
	for i: int in range(text.length()):
		var ch: int = text.unicode_at(i)
		var is_upper: bool = ch >= 65 and ch <= 90
		var is_space: bool = ch == 32
		if not is_upper and not is_space:
			return false
	return true

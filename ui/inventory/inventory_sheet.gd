# =============================================================================
# inventory_sheet.gd — Hybrid 3D Diegetic Inventory & Temple Votive Ledger ([I]).
#
# Replaces flat 2D spreadsheet tables with a 30th-century diegetic split:
# 1. Digital & Biometric Ledger (upper-right): curved translucent 3D glass
#    hologram projected directly out of the hero's right-temple Votive capsule
#    via a soft additive optical fan — EYE credits, pack weight/items, HEALTH /
#    FOOD / REST / WARMTH telemetry, and current stratum.
# 2. Physical 3D Gear & Pack Array (mid-right): real 3D models (held_mesh for
#    firearms/tools, authentic Doggerland 3D miniatures for provisions & coupons)
#    suspended in world space with hairline brass ticks and zero text walls.
#    Hovering or navigating lifts the 3D object forward into a warm brass
#    corner bracket and displays ONE crisp 3D callout card beneath the rail
#    with contextual [LMB] primary action and [R]/[RMB] physical DROP.
#
# Zero idle cost (0.00 ms) while closed: 3D stage hidden, SubViewports disabled,
# _process(false). Owns zero Input.mouse_mode calls (InputSystems overlay API).
# =============================================================================
class_name InventorySheet
extends Control

const GLASS_SHADER: Shader = preload("res://vfx/shaders/diegetic_votive_glass.gdshader")
const FAN_SHADER: Shader = preload("res://vfx/shaders/diegetic_votive_fan.gdshader")
const ITEM_MESHES = preload("res://ui/inventory/diegetic_item_meshes.gd")

const COL_PAPER := Color(0.96, 0.91, 0.81, 1.0)
const COL_PAPER_SOFT := Color(0.88, 0.83, 0.74, 0.88)
const COL_BRASS := Color(0.92, 0.76, 0.44, 1.0)
const COL_BRASS_BRIGHT := Color(1.0, 0.88, 0.60, 1.0)
const COL_ICE := Color(0.62, 0.91, 0.99, 1.0)
const COL_WARM := Color(0.98, 0.66, 0.30, 1.0)
const COL_BRICK := Color(0.92, 0.34, 0.25, 1.0)

const MAX_DISPLAY_ITEMS: int = 9
const HOVER_HIT_RADIUS_PX: float = 82.0
const UNFURL_TIME: float = 0.24
const COLLAPSE_TIME: float = 0.16

var _player: Node3D = null
var _world_parent: Node3D = null
var _equipment: EquipmentComponent = null
var _inventory: InventoryComponent = null
var _health: HealthComponent = null
var _needs: NeedsComponent = null
var _iris_records: IrisRecords = null
var _votive: VotiveProjector = null

var _cargo: OrdinataCargo
var _unloading := false
var _page := 0
var _pages := 1
var _transfer_busy := false
var _is_open: bool = false
var _deploy: float = 0.0
var _deploy_tween: Tween = null
var _time_open: float = 0.0

# 3D Diegetic Stage nodes (lazily created on first open)
var _stage: Node3D = null
var _holo_mesh: MeshInstance3D = null
var _holo_mat: ShaderMaterial = null
var _holo_vp: SubViewport = null
var _fan_mesh: MeshInstance3D = null
var _fan_mat: ShaderMaterial = null
var _lens_glint: MeshInstance3D = null
var _rack_root: Node3D = null
var _items_root: Node3D = null
var _bracket: Node3D = null
var _rail_mesh: MeshInstance3D = null
var _empty_label: Label3D = null
var _callout_mesh: MeshInstance3D = null
var _callout_mat: ShaderMaterial = null
var _callout_vp: SubViewport = null
var _key_light: OmniLight3D = null

# Entry dictionaries: {kind, item, item_id, slot_path, count, is_drawn, node, base_pos, base_rot, hover_t}
var _entries: Array[Dictionary] = []
var _focused_idx: int = -1
var _last_callout_idx: int = -2
var _hidden_hud_nodes: Array[CanvasItem] = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	set_process_unhandled_input(false)

	InputSystems.inventory_pressed.connect(_on_inventory_pressed)
	InputSystems.map_pressed.connect(_on_other_overlay_requested)
	PlayerState.mode_changed.connect(_on_player_mode_changed)


func _exit_tree() -> void:
	_restore_ambient_hud()
	InputSystems.unregister_ui_overlay(self)
	if _deploy_tween != null and _deploy_tween.is_valid():
		_deploy_tween.kill()
	if is_instance_valid(_stage):
		_stage.queue_free()


func on_world_ready(context: WorldContext) -> void:
	if context == null or context.player == null:
		return
	_player = context.player
	var traffic := context.get_system(AirTraffic) as AirTraffic
	if traffic != null:
		for well in traffic.luggage():
			well.requested.connect(_open_cargo)
	_world_parent = context.stream_container if context.stream_container != null else (_player.get_parent() as Node3D)
	_equipment = _player.get_node_or_null(^"EquipmentComponent") as EquipmentComponent
	_inventory = _player.get_node_or_null(^"InventoryComponent") as InventoryComponent
	_health = _player.get_node_or_null(^"HealthComponent") as HealthComponent
	_needs = _player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	var rig := _player.get_node_or_null(^"Rig")
	if rig != null and "votive" in rig:
		_votive = rig.votive as VotiveProjector
	if is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords

	if _equipment != null:
		_equipment.slot_changed.connect(_on_state_changed_2)
		_equipment.drawn_changed.connect(_on_state_changed_1)
	if _inventory != null:
		_inventory.item_added.connect(_on_pack_changed)
		_inventory.item_removed.connect(_on_pack_changed)
	if _health != null:
		_health.died.connect(close_overlay)
	if _needs != null:
		_needs.ate.connect(_on_needs_changed)
		_needs.band_changed.connect(_on_needs_band_changed)


func is_open() -> bool:
	return _is_open


func _open_cargo(well: OrdinataCargo) -> void:
	if _is_open or _inventory == null or not well.accessible or InputSystems.has_ui_overlay():
		return
	_cargo = well
	_unloading = _inventory.get_stacks().is_empty() and not well.get_stacks().is_empty()
	_page = 0
	_focused_idx = 0
	open_overlay()
	if not _is_open:
		_cargo = null


func _switch_side() -> void:
	_unloading = not _unloading
	_page = 0
	_focused_idx = 0
	SoundSystems.play(&"menu_tick")
	_rebuild_all()


func open_overlay() -> void:
	if _is_open or _player == null:
		return
	_is_open = true
	visible = true
	_time_open = 0.0
	_ensure_stage()
	if _stage == null:
		_is_open = false
		visible = false
		return

	# The hold has two loads and no biometric strip. Give them the whole glass.
	var exchange := _cargo != null
	_holo_mesh.scale = Vector3.ONE * (1.45 if exchange else 1.0)
	_callout_mesh.scale = Vector3.ONE * (1.55 if exchange else 1.0)
	_holo_mat.set_shader_parameter(&"glass_alpha", 0.93 if exchange else 0.66)
	_holo_mat.set_shader_parameter(&"glass_tint",
			Color("160f09") if exchange else Color(0.05, 0.13, 0.18))
	_holo_mat.set_shader_parameter(&"rim_tint",
			COL_BRASS if exchange else Color(0.48, 0.86, 0.96))
	InputSystems.register_ui_overlay(self)
	# Replace the hero's small decorative face-votive with our interactive 3D ledger
	if _votive != null:
		_votive.set_screen_deployed(false, true)
	_hide_ambient_hud()

	SoundSystems.play(&"menu_tick")
	_stage.visible = true
	_rebuild_all()
	_sync_3d_transforms(0.0, true)

	set_process(true)
	set_process_unhandled_input(true)

	if _deploy_tween != null and _deploy_tween.is_valid():
		_deploy_tween.kill()
	_set_deploy(0.0)
	_deploy_tween = create_tween()
	_deploy_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_deploy_tween.tween_method(_set_deploy, 0.0, 1.0, UNFURL_TIME)


func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	_cargo = null
	_pages = 1
	_page = 0
	set_process_unhandled_input(false)
	_restore_ambient_hud()
	InputSystems.unregister_ui_overlay(self)
	SoundSystems.play(&"menu_tick")

	if _deploy_tween != null and _deploy_tween.is_valid():
		_deploy_tween.kill()
	_deploy_tween = create_tween()
	_deploy_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_deploy_tween.tween_method(_set_deploy, _deploy, 0.0, COLLAPSE_TIME)
	_deploy_tween.tween_callback(func() -> void:
		if not _is_open:
			visible = false
			set_process(false)
			if is_instance_valid(_stage):
				_stage.visible = false
			if is_instance_valid(_holo_vp):
				_holo_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if is_instance_valid(_callout_vp):
				_callout_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	)


## Deterministic focus helper for regression tests & automated captures.
func set_debug_focus(index: int) -> void:
	if _entries.is_empty():
		_focused_idx = -1
		_refresh_callout()
		return
	_focused_idx = clampi(index, 0, _entries.size() - 1)
	for i: int in range(_entries.size()):
		_entries[i]["hover_t"] = 1.0 if i == _focused_idx else 0.0
	_refresh_callout()
	_sync_3d_transforms(0.0, true)


## Returns the current count of 3D displayed inventory entries (for tests).
func get_entry_count() -> int:
	return _entries.size()


func _on_inventory_pressed() -> void:
	if PlayerState.mode == PlayerState.Mode.MENU:
		return
	if _health != null and _health.current_health <= 0.0:
		return
	if _is_open:
		close_overlay()
	else:
		open_overlay()


func _on_other_overlay_requested() -> void:
	if _is_open:
		close_overlay()


func _on_player_mode_changed(_old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	if new_mode == PlayerState.Mode.MENU and _is_open:
		close_overlay()


func _on_state_changed_1(_a: Variant) -> void:
	if _is_open:
		_rebuild_all()


func _on_state_changed_2(_a: Variant, _b: Variant) -> void:
	if _is_open:
		_rebuild_all()


func _on_pack_changed(_item: ItemResource, _count_total: int) -> void:
	if _is_open and not _transfer_busy:
		_rebuild_all()


func _on_needs_changed() -> void:
	if _is_open:
		_refresh_votive_ledger()


func _on_needs_band_changed(_need: NeedsComponent.Need, _band: NeedsComponent.Band) -> void:
	if _is_open:
		_refresh_votive_ledger()


func _process(delta: float) -> void:
	if _cargo != null and (not is_instance_valid(_cargo) or not _cargo.accessible):
		close_overlay()
		return
	if not is_instance_valid(_stage) or not _stage.visible:
		return
	_time_open += delta
	_sync_3d_transforms(delta, false)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if _cargo != null and event.is_pressed() and not event.is_echo():
		if (event is InputEventKey and event.keycode == KEY_R) \
				or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT) \
				or (event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_X, JOY_BUTTON_Y]):
			_switch_side()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		_update_mouse_hover((event as InputEventMouseMotion).position)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_update_mouse_hover(mb.position)
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if _focused_idx >= 0 and _focused_idx < _entries.size():
					_trigger_primary(_focused_idx)
					get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				if _focused_idx >= 0 and _focused_idx < _entries.size():
					_trigger_drop(_focused_idx)
					get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_ESCAPE:
				close_overlay()
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A:
				_step_focus(-1)
				get_viewport().set_input_as_handled()
			KEY_RIGHT, KEY_D:
				_step_focus(1)
				get_viewport().set_input_as_handled()
			KEY_UP, KEY_W:
				_step_focus(-3)
				get_viewport().set_input_as_handled()
			KEY_DOWN, KEY_S:
				_step_focus(3)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if _focused_idx >= 0 and _focused_idx < _entries.size():
					_trigger_primary(_focused_idx)
				get_viewport().set_input_as_handled()
			KEY_R:
				if _focused_idx >= 0 and _focused_idx < _entries.size():
					_trigger_drop(_focused_idx)
				get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_BACK:
				close_overlay()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_LEFT:
				_step_focus(-1)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_RIGHT:
				_step_focus(1)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_UP:
				_step_focus(-3)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN:
				_step_focus(3)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_A:
				if _focused_idx >= 0 and _focused_idx < _entries.size():
					_trigger_primary(_focused_idx)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_X, JOY_BUTTON_Y:
				if _focused_idx >= 0 and _focused_idx < _entries.size():
					_trigger_drop(_focused_idx)
				get_viewport().set_input_as_handled()


func _step_focus(delta_idx: int) -> void:
	if _entries.is_empty():
		return
	if _pages > 1 and (_focused_idx + delta_idx < 0 or _focused_idx + delta_idx >= _entries.size()):
		_page = posmod(_page + signi(delta_idx), _pages)
		_focused_idx = -1
		_rebuild_all()
		_focused_idx = 0 if delta_idx > 0 else _entries.size() - 1
	elif _focused_idx < 0:
		_focused_idx = 0
	else:
		_focused_idx = posmod(_focused_idx + delta_idx, _entries.size())
	SoundSystems.play(&"menu_tick")
	_refresh_callout()


func _update_mouse_hover(screen_pos: Vector2) -> void:
	if _entries.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var best_idx: int = -1
	var best_dist: float = HOVER_HIT_RADIUS_PX
	for i: int in range(_entries.size()):
		var holder := _entries[i].get("node") as Node3D
		if not is_instance_valid(holder):
			continue
		var wp: Vector3 = holder.global_position
		if cam.is_position_behind(wp):
			continue
		var sp: Vector2 = cam.unproject_position(wp)
		var d: float = sp.distance_to(screen_pos)
		if d < best_dist:
			best_dist = d
			best_idx = i
	if best_idx >= 0 and best_idx != _focused_idx:
		_focused_idx = best_idx
		_refresh_callout()


# =============================================================================
# GAMEPLAY ACTIONS (DRAW / HOLSTER / CONSUME / PHYSICAL DROP)
# =============================================================================

func _trigger_primary(idx: int) -> void:
	if idx < 0 or idx >= _entries.size():
		return
	var entry: Dictionary = _entries[idx]
	var kind: String = String(entry.get("kind", ""))
	if _cargo != null:
		_transfer_busy = true
		if _cargo.transfer(_inventory, entry.item, _unloading):
			SoundSystems.play(&"menu_tick")
		_transfer_busy = false
		_rebuild_all()
		return
	if kind == "drawn":
		if _equipment != null:
			SoundSystems.play(&"menu_tick")
			_equipment.holster()
	elif kind == "equip":
		var slot_path: StringName = entry.get("slot_path", &"")
		if _equipment != null and slot_path != &"":
			SoundSystems.play(&"menu_tick")
			if _equipment.get_drawn() != &"":
				_equipment.holster()
			_equipment.draw(slot_path)
	elif kind == "pack":
		var item: ItemResource = entry.get("item") as ItemResource
		if item != null and not item.consume_verb.is_empty():
			_consume_pack_item(item)


func _trigger_drop(idx: int) -> void:
	if _cargo != null or idx < 0 or idx >= _entries.size():
		return
	var entry: Dictionary = _entries[idx]
	if String(entry.get("kind", "")) != "pack":
		return
	var item: ItemResource = entry.get("item") as ItemResource
	if item != null:
		_drop_pack_item(item)


func _consume_pack_item(item: ItemResource) -> void:
	if _inventory == null or _player == null or item == null:
		return
	if _needs != null and _needs.use_from_pack(item, _inventory):
		SoundSystems.play(&"menu_tick")
	_rebuild_all()


func _drop_pack_item(item: ItemResource) -> void:
	if _inventory == null or _player == null or item == null:
		return
	var taken: ItemResource = _inventory.take(item.id)
	if taken == null:
		return
	SoundSystems.play(&"menu_tick")
	var drop_parent: Node = _player.get_parent() if _player.get_parent() != null else _player
	InteractableObject.spawn_dropped(taken, _player.global_position, _player.global_transform.basis.z, drop_parent)
	_rebuild_all()


# =============================================================================
# 3D STAGE CONSTRUCTION (LAZY, ZERO OVERHEAD UNTIL FIRST [I])
# =============================================================================

func _ensure_stage() -> void:
	if is_instance_valid(_stage):
		return
	if _world_parent == null or not is_instance_valid(_world_parent):
		return

	_stage = Node3D.new()
	_stage.name = "DiegeticInventoryStage"
	_stage.visible = false
	_world_parent.add_child(_stage)

	# 1. Votive Holographic Ledger SubViewport (1152x608, crisp non-mipmapped font)
	_holo_vp = SubViewport.new()
	_holo_vp.name = "VotiveLedgerViewport"
	_holo_vp.size = Vector2i(1152, 608)
	_holo_vp.transparent_bg = true
	_holo_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_holo_vp.msaa_2d = Viewport.MSAA_4X
	_stage.add_child(_holo_vp)

	_holo_mat = ShaderMaterial.new()
	_holo_mat.shader = GLASS_SHADER
	_holo_mat.set_shader_parameter(&"ui_tex", _holo_vp.get_texture())
	_holo_mat.set_shader_parameter(&"glass_tint", Color(0.05, 0.13, 0.18, 1.0))
	_holo_mat.set_shader_parameter(&"rim_tint", Color(0.48, 0.86, 0.96, 1.0))
	_holo_mat.set_shader_parameter(&"glass_alpha", 0.66)
	_holo_mat.set_shader_parameter(&"deploy", 0.0)

	_holo_mesh = MeshInstance3D.new()
	_holo_mesh.name = "VotiveLedgerGlass"
	_holo_mesh.mesh = _make_curved_plane(0.84, 0.44, 10, 0.032)
	_holo_mesh.material_override = _holo_mat
	_holo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_holo_mesh)

	# Optical projection fan from hero's real right-temple capsule to the glass
	_fan_mat = ShaderMaterial.new()
	_fan_mat.shader = FAN_SHADER
	_fan_mat.set_shader_parameter(&"intensity", 0.22)
	_fan_mat.set_shader_parameter(&"deploy", 0.0)

	_fan_mesh = MeshInstance3D.new()
	_fan_mesh.name = "VotiveOpticalFan"
	_fan_mesh.material_override = _fan_mat
	_fan_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_fan_mesh)

	_lens_glint = MeshInstance3D.new()
	_lens_glint.name = "TempleLensGlint"
	var sp := SphereMesh.new()
	sp.radius = 0.008
	sp.height = 0.016
	_lens_glint.mesh = sp
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.76, 0.96, 1.0)
	gmat.emission_enabled = true
	gmat.emission = Color(0.54, 0.90, 1.0)
	gmat.emission_energy_multiplier = 3.2
	_lens_glint.material_override = gmat
	_lens_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_lens_glint)

	# 2. Physical 3D Pack Arc + Subtle Local Warm Key Light (shadowless)
	_rack_root = Node3D.new()
	_rack_root.name = "PhysicalPackArc"
	_stage.add_child(_rack_root)

	_key_light = OmniLight3D.new()
	_key_light.name = "ShowcaseRimLight"
	_key_light.position = Vector3(0.42, 0.55, 0.72)
	_key_light.light_color = Color(1.0, 0.91, 0.78)
	_key_light.light_energy = 1.25
	_key_light.omni_range = 3.0
	_key_light.shadow_enabled = false
	_rack_root.add_child(_key_light)

	_items_root = Node3D.new()
	_items_root.name = "Items"
	_rack_root.add_child(_items_root)

	_rail_mesh = MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.94, 0.003, 0.004)
	_rail_mesh.mesh = rb
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.92, 0.76, 0.44, 0.58)
	_rail_mesh.material_override = rmat
	_rail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rail_mesh.position = Vector3(0.0, -0.175, 0.0)
	_rack_root.add_child(_rail_mesh)

	_empty_label = Label3D.new()
	_empty_label.text = "PACK EMPTY"
	_empty_label.font = UiTheme.font_mono()
	_empty_label.font_size = 34
	_empty_label.pixel_size = 0.0012
	_empty_label.modulate = COL_PAPER_SOFT
	_empty_label.outline_size = 6
	_empty_label.outline_modulate = Color(0.02, 0.02, 0.02, 0.92)
	_empty_label.shaded = false
	_empty_label.visible = false
	_rack_root.add_child(_empty_label)

	_bracket = _make_3d_corner_bracket(0.22, 0.18)
	_bracket.visible = false
	_rack_root.add_child(_bracket)

	# 3. Single Compact 3D Callout Card positioned cleanly below the baseline rail
	# (NO crossing tether rod intersecting lower-row items!)
	_callout_vp = SubViewport.new()
	_callout_vp.name = "ItemCalloutViewport"
	_callout_vp.size = Vector2i(800, 310)
	_callout_vp.transparent_bg = true
	_callout_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_callout_vp.msaa_2d = Viewport.MSAA_4X
	_stage.add_child(_callout_vp)

	_callout_mat = ShaderMaterial.new()
	_callout_mat.shader = GLASS_SHADER
	_callout_mat.set_shader_parameter(&"ui_tex", _callout_vp.get_texture())
	_callout_mat.set_shader_parameter(&"glass_tint", Color(0.035, 0.038, 0.046, 1.0))
	_callout_mat.set_shader_parameter(&"rim_tint", Color(0.96, 0.80, 0.46, 1.0))
	_callout_mat.set_shader_parameter(&"glass_alpha", 0.84)
	_callout_mat.set_shader_parameter(&"deploy", 0.0)

	_callout_mesh = MeshInstance3D.new()
	_callout_mesh.name = "FocusedItemCallout"
	_callout_mesh.mesh = _make_curved_plane(0.58, 0.225, 6, 0.010)
	_callout_mesh.material_override = _callout_mat
	_callout_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_callout_mesh.position = Vector3(0.0, -0.305, 0.11)
	_callout_mesh.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
	_rack_root.add_child(_callout_mesh)


# =============================================================================
# DATA COLLECTION & 3D ARRAY REBUILD
# =============================================================================

func _rebuild_all() -> void:
	_rebuild_physical_items()
	_refresh_votive_ledger()
	_refresh_callout()


func _rebuild_physical_items() -> void:
	if not is_instance_valid(_items_root):
		return
	var prev_key: String = ""
	if _focused_idx >= 0 and _focused_idx < _entries.size():
		prev_key = "%s:%s" % [String(_entries[_focused_idx].get("kind", "")), String(_entries[_focused_idx].get("item_id", &""))]

	for child: Node in _items_root.get_children():
		child.queue_free()
	_entries.clear()

	# Only loose inventory stacks can move. Equipment owns its slots and ammunition.
	if _cargo == null and _equipment != null:
		var drawn_id: StringName = _equipment.get_drawn()
		if drawn_id != &"":
			var ditem: ItemResource = ItemCatalog.get_item(drawn_id)
			_entries.append({
				"kind": "drawn",
				"item": ditem,
				"item_id": drawn_id,
				"slot_path": &"hands",
				"count": 1,
				"is_drawn": true,
			})

		# 2. Holstered / pocketed drawable gear (weapons / tools)
		if _equipment.layout != null:
			for slot_def in _equipment.layout.body_slots:
				if slot_def == null:
					continue
				var sid: StringName = slot_def.id
				var iid: StringName = _equipment.get_equipped(sid)
				if iid == &"":
					continue
				var item: ItemResource = ItemCatalog.get_item(iid)
				if item != null and item.can_use_in_hands:
					_entries.append({
						"kind": "equip",
						"item": item,
						"item_id": iid,
						"slot_path": sid,
						"count": 1,
						"is_drawn": false,
					})

		for p: Dictionary in _equipment.get_available_pockets():
			var iid: StringName = p.get("item_id", &"")
			if iid == &"":
				continue
			var item: ItemResource = ItemCatalog.get_item(iid)
			if item != null and item.can_use_in_hands:
				var body_slot: StringName = p.get("body_slot", &"")
				var pocket_id: StringName = p.get("pocket", &"")
				_entries.append({
					"kind": "equip",
					"item": item,
					"item_id": iid,
					"slot_path": _equipment.pocket_path(body_slot, pocket_id),
					"count": 1,
					"is_drawn": false,
				})

	# 3. Physical pack stacks (rations, drinks, coupons, loose items)
	var source := _cargo if _cargo != null and _unloading else _inventory
	_empty_label.text = "HOLD EMPTY" if source == _cargo and _cargo != null else "PACK EMPTY"
	if source != null:
		var stacks := source.get_stacks()
		if _cargo != null:
			_pages = maxi(1, ceili(float(stacks.size()) / MAX_DISPLAY_ITEMS))
			_page = mini(_page, _pages - 1)
			stacks = stacks.slice(_page * MAX_DISPLAY_ITEMS, (_page + 1) * MAX_DISPLAY_ITEMS)
		for st: Dictionary in stacks:
			if _entries.size() >= MAX_DISPLAY_ITEMS:
				break
			var item: ItemResource = st.get("item") as ItemResource
			var cnt: int = int(st.get("count", 0))
			if item == null or cnt <= 0:
				continue
			_entries.append({
				"kind": "pack",
				"item": item,
				"item_id": item.id,
				"slot_path": &"",
				"count": cnt,
				"is_drawn": false,
			})

	# Instantiate 3D physical models in a shallow 3-column curved arc
	var count: int = _entries.size()
	_empty_label.visible = (count == 0)
	var cols: int = mini(3, maxi(count, 1))
	var rows: int = ceili(float(maxi(count, 1)) / 3.0)
	var row_spacing: float = 0.205
	var col_spacing: float = 0.33

	var new_focus: int = -1
	for i: int in range(count):
		var entry: Dictionary = _entries[i]
		var col: int = i % 3
		var row: int = i / 3
		var row_count: int = mini(3, count - row * 3)
		var x: float = (float(col) - float(row_count - 1) * 0.5) * col_spacing
		var y: float = (float(rows - 1) * 0.5 - float(row)) * row_spacing + 0.015
		var z: float = absf(x) * 0.09 # gentle concave arc facing camera

		var holder := Node3D.new()
		holder.name = "Item3D_%d" % i
		holder.position = Vector3(x, y, z)
		var item: ItemResource = entry.get("item") as ItemResource
		var is_gun: bool = item != null and item.ranged_damage > 0.0
		var base_rot := Vector3(5.0, 16.0, 5.0) if is_gun else Vector3(8.0, -20.0 + float(col) * 16.0, 0.0)
		holder.rotation_degrees = base_rot
		holder.add_child(ITEM_MESHES.build_mesh_node(item))
		_items_root.add_child(holder)

		# Hairline brass tick directly underneath each physical 3D object
		var tick := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.11, 0.004, 0.005)
		tick.mesh = tb
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.albedo_color = COL_BRASS_BRIGHT if bool(entry.get("is_drawn", false)) else Color(0.92, 0.76, 0.44, 0.52)
		tick.material_override = tm
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tick.position = Vector3(x, y - 0.088, z)
		_items_root.add_child(tick)

		# Minimal quantity / drawn pip (no names, no clutter!)
		var cnt: int = int(entry.get("count", 1))
		var pip_txt: String = "HANDS" if bool(entry.get("is_drawn", false)) else ("x%d" % cnt if cnt > 1 else "")
		if not pip_txt.is_empty():
			var pip := Label3D.new()
			pip.text = pip_txt
			pip.font = UiTheme.font_body_bold()
			pip.font_size = 28
			pip.pixel_size = 0.0011
			pip.modulate = COL_BRASS_BRIGHT if bool(entry.get("is_drawn", false)) else COL_PAPER
			pip.outline_size = 7
			pip.outline_modulate = Color(0.02, 0.02, 0.02, 0.94)
			pip.shaded = false
			pip.position = Vector3(x + 0.075, y - 0.068, z + 0.04)
			_items_root.add_child(pip)

		entry["node"] = holder
		entry["base_pos"] = Vector3(x, y, z)
		entry["base_rot"] = base_rot
		entry["is_gun"] = is_gun
		entry["hover_t"] = 0.0

		var key := "%s:%s" % [String(entry.get("kind", "")), String(entry.get("item_id", &""))]
		if key == prev_key:
			new_focus = i

	if count == 0:
		_focused_idx = -1
	elif new_focus >= 0:
		_focused_idx = new_focus
	else:
		_focused_idx = clampi(_focused_idx, 0, count - 1) if _focused_idx >= 0 else 0
	_last_callout_idx = -2

	# Adjust baseline rail & callout vertical clearance neatly for 1, 2, or 3 rows
	var bottom_y: float = -float(rows) * row_spacing * 0.5 - 0.055
	_rail_mesh.position = Vector3(0.0, bottom_y, 0.0)
	_callout_mesh.position = Vector3(0.0, bottom_y - (0.19 if _cargo != null else 0.105), 0.11)


# =============================================================================
# VOTIVE 3D HOLOGRAM LEDGER & FOCUSED ITEM CALLOUT (CRISP HIGH-DPI TEXT)
# =============================================================================

func _refresh_votive_ledger() -> void:
	if not is_instance_valid(_holo_vp):
		return
	for c: Node in _holo_vp.get_children():
		c.queue_free()

	if _iris_records == null and is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var eye_credit: int = 0
	if _iris_records != null and _player != null and _player.has_method(&"get_actor_id"):
		eye_credit = _iris_records.get_credit(_player.call(&"get_actor_id"))

	var weight: float = _inventory.get_total_weight() if _inventory != null else 0.0
	var max_w: float = _inventory.max_carry_weight if _inventory != null else 30.0
	var w_ratio: float = clampf(weight / maxf(max_w, 0.1), 0.0, 1.0)
	var free_pockets: int = 0
	if _equipment != null:
		for p: Dictionary in _equipment.get_available_pockets():
			if p.get("item_id", &"") == &"":
				free_pockets += 1
	var stratum_name: String = WorldSystems.get_stratum_name(WorldSystems.current_stratum).to_upper()

	var hp_ratio: float = 1.0
	if _health != null and _health.max_health > 0.0:
		hp_ratio = clampf(_health.current_health / _health.max_health, 0.0, 1.0)
	var food_ratio: float = _needs.get_ratio(NeedsComponent.Need.FOOD) if _needs != null else 1.0
	var rest_ratio: float = _needs.get_ratio(NeedsComponent.Need.SLEEP) if _needs != null else 1.0
	var warmth_ratio: float = _needs.get_ratio(NeedsComponent.Need.WARMTH) if _needs != null else 1.0

	var root := Control.new()
	root.size = Vector2(1152, 608)
	_holo_vp.add_child(root)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override(&"margin_left", 52)
	pad.add_theme_constant_override(&"margin_right", 52)
	pad.add_theme_constant_override(&"margin_top", 34)
	pad.add_theme_constant_override(&"margin_bottom", 30)
	root.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 15)
	pad.add_child(vbox)

	if _cargo != null:
		_cargo_ledger(vbox)
		_holo_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		return

	# Header
	var top := HBoxContainer.new()
	vbox.add_child(top)
	top.add_child(_mk_lbl((_iris_records.get_holder(_player.call(&"get_actor_id")) if _iris_records != null and _player != null else ""), UiTheme.font_body_bold(), 30, COL_ICE, true))
	top.add_child(_mk_lbl(stratum_name, UiTheme.font_body_bold(), 29, COL_BRASS_BRIGHT, false))

	vbox.add_child(_mk_rule(Color(0.58, 0.88, 0.96, 0.55)))

	# Primary stats: EYE credit + Pack load
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override(&"separation", 36)
	vbox.add_child(stats)

	var eye_box := VBoxContainer.new()
	eye_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eye_box.add_theme_constant_override(&"separation", 2)
	stats.add_child(eye_box)
	eye_box.add_child(_mk_lbl("TOKENS", UiTheme.font_body_bold(), 25, COL_PAPER_SOFT))
	var eye_row := HBoxContainer.new()
	eye_row.add_theme_constant_override(&"separation", 12)
	eye_box.add_child(eye_row)
	eye_row.add_child(_mk_lbl("%d" % eye_credit, UiTheme.font_body_bold(), 76, COL_PAPER))
	var eye_u := _mk_lbl("EYE", UiTheme.font_body_bold(), 32, COL_BRASS_BRIGHT)
	eye_u.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	eye_row.add_child(eye_u)

	var load_box := VBoxContainer.new()
	load_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_box.add_theme_constant_override(&"separation", 4)
	stats.add_child(load_box)
	load_box.add_child(_mk_lbl("PACK LOAD", UiTheme.font_body_bold(), 25, COL_PAPER_SOFT))
	load_box.add_child(_mk_lbl("%.1f / %.0f KG" % [weight, max_w], UiTheme.font_body_bold(), 48, COL_BRICK if w_ratio >= 0.85 else COL_PAPER))
	load_box.add_child(_mk_lbl("%d ITEMS  ·  %d FREE POCKETS" % [_entries.size(), free_pockets], UiTheme.font_body_bold(), 25, COL_ICE))

	vbox.add_child(_mk_rule(Color(0.92, 0.76, 0.44, 0.45)))

	# Biometric telemetry bars — 4 gauges (HEALTH / FOOD / REST / WARMTH), bold for 720p clarity
	var bio := VBoxContainer.new()
	bio.add_theme_constant_override(&"separation", 11)
	vbox.add_child(bio)
	bio.add_child(_mk_gauge("HEALTH", hp_ratio, "%d%%" % int(round(hp_ratio * 100.0)), COL_BRICK if hp_ratio < 0.35 else COL_PAPER))
	bio.add_child(_mk_gauge("FOOD", food_ratio, _need_band_text(NeedsComponent.Need.FOOD), COL_BRICK if food_ratio < 0.35 else COL_BRASS_BRIGHT))
	bio.add_child(_mk_gauge("REST", rest_ratio, _need_band_text(NeedsComponent.Need.SLEEP), COL_BRICK if rest_ratio < 0.35 else COL_ICE))
	bio.add_child(_mk_gauge("WARMTH", warmth_ratio, _need_band_text(NeedsComponent.Need.WARMTH), COL_BRICK if warmth_ratio < 0.35 else COL_WARM))

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(sp)

	var foot := HBoxContainer.new()
	vbox.add_child(foot)
	foot.add_child(_mk_lbl("[M] STRATA ATLAS", UiTheme.font_body_bold(), 26, COL_BRASS_BRIGHT, true))
	foot.add_child(_mk_lbl("[I] / [ESC] CLOSE", UiTheme.font_body_bold(), 26, COL_PAPER_SOFT, false))

	_holo_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _cargo_ledger(box: VBoxContainer) -> void:
	var heading := "LUGGAGE" if _unloading else "PACK"
	var font := UiTheme.font_body_bold()
	box.add_child(_mk_lbl("ORDINATA   /   %s    %d / %d" % [heading, _page + 1, _pages],
			font, 55, COL_BRASS_BRIGHT))
	box.add_child(_mk_rule(COL_BRASS))
	for store: InventoryComponent in [_inventory, _cargo]:
		var title := "PACK" if store == _inventory else "LUGGAGE"
		var color := COL_BRASS_BRIGHT if heading == title else COL_PAPER_SOFT
		var row := HBoxContainer.new()
		row.add_child(_mk_lbl(title, font, 56, color, true))
		row.add_child(_mk_lbl("%.1f / %.0f KG" % [store.get_total_weight(),
				store.max_carry_weight], font, 56, color))
		box.add_child(row)
	box.add_child(_mk_rule(COL_BRASS))
	box.add_child(_mk_lbl("[R]  VIEW PACK" if _unloading else "[R]  VIEW LUGGAGE",
			font, 52, COL_PAPER))
	box.add_child(_mk_lbl("[A / D]  SELECT     [ENTER]  MOVE     [ESC]  CLOSE",
			font, 38, COL_PAPER_SOFT))


func _refresh_callout() -> void:
	if not is_instance_valid(_callout_vp) or not is_instance_valid(_callout_mesh):
		return
	if _focused_idx < 0 or _focused_idx >= _entries.size():
		_callout_mesh.visible = false
		_bracket.visible = false
		_last_callout_idx = -1
		return

	_callout_mesh.visible = true
	_bracket.visible = true
	if _focused_idx == _last_callout_idx:
		return
	_last_callout_idx = _focused_idx

	for c: Node in _callout_vp.get_children():
		c.queue_free()

	var entry: Dictionary = _entries[_focused_idx]
	var item: ItemResource = entry.get("item") as ItemResource
	var item_id: StringName = entry.get("item_id", &"")
	var kind: String = String(entry.get("kind", ""))
	var cnt: int = int(entry.get("count", 1))

	var title_txt: String = item.display_name.to_upper() if (item != null and not item.display_name.is_empty()) else String(item_id).replace("_", " ").to_upper()
	var qty_txt: String = ""
	var stat_txt: String = ""
	var sub_txt: String = ""
	var act1_txt: String = ""
	var act2_txt: String = ""

	if _cargo != null:
		var destination := _inventory if _unloading else _cargo
		qty_txt = "x%d" % cnt
		stat_txt = "%.2f KG" % item.weight
		sub_txt = "LUGGAGE  >  PACK" if _unloading else "PACK  >  LUGGAGE"
		if destination.can_add(item):
			act1_txt = "[LMB] TAKE" if _unloading else "[LMB] STOW"
		else:
			act2_txt = "PACK FULL" if _unloading else "LUGGAGE FULL"
	elif kind == "drawn":
		qty_txt = "IN HANDS"
		stat_txt = _weapon_stat_line(item)
		sub_txt = "DRAWN · READY TO USE"
		act1_txt = "[LMB] HOLSTER"
	elif kind == "equip":
		qty_txt = "HOLSTERED"
		stat_txt = _weapon_stat_line(item)
		sub_txt = "STOWED IN %s" % String(entry.get("slot_path", &"")).replace("_", " ").replace("/", " ").to_upper()
		act1_txt = "[LMB] DRAW"
	else:
		qty_txt = "x%d" % cnt
		stat_txt = _pack_stat_line(item)
		sub_txt = item.vending_tagline.to_upper() if (item != null and not item.vending_tagline.is_empty()) else "CARRIED IN PACK"
		if item != null and not item.consume_verb.is_empty():
			var reason := _needs.use_refusal(item) if _needs != null else ""
			act1_txt = "[LMB] %s" % item.consume_verb.to_upper() if reason.is_empty() else reason
		act2_txt = "[R] DROP"

	var root := Control.new()
	root.size = Vector2(800, 310)
	_callout_vp.add_child(root)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override(&"margin_left", 38)
	pad.add_theme_constant_override(&"margin_right", 38)
	pad.add_theme_constant_override(&"margin_top", 26)
	pad.add_theme_constant_override(&"margin_bottom", 24)
	root.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 11)
	pad.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	hdr.add_child(_mk_lbl(title_txt, UiTheme.font_body_bold(), 46, COL_PAPER, true))
	hdr.add_child(_mk_lbl(qty_txt, UiTheme.font_body_bold(), 34, COL_BRASS_BRIGHT, false))

	if _cargo != null:
		var font := UiTheme.font_body_bold()
		vb.add_child(_mk_rule(COL_BRASS))
		vb.add_child(_mk_lbl(sub_txt, font, 36, COL_PAPER_SOFT))
		var action := act1_txt if not act1_txt.is_empty() else act2_txt
		vb.add_child(_mk_lbl("%s     /     %s" % [action, stat_txt], font, 39, COL_BRASS_BRIGHT))
		_callout_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	if not stat_txt.is_empty():
		vb.add_child(_mk_lbl(stat_txt, UiTheme.font_body_bold(), 28, COL_ICE))
	if not sub_txt.is_empty():
		vb.add_child(_mk_lbl(sub_txt, UiTheme.font_body_bold(), 22, COL_PAPER_SOFT))

	vb.add_child(_mk_rule(Color(0.94, 0.78, 0.46, 0.55)))

	var acts := HBoxContainer.new()
	acts.add_theme_constant_override(&"separation", 24)
	vb.add_child(acts)
	if not act1_txt.is_empty():
		acts.add_child(_mk_pill(act1_txt, COL_BRASS_BRIGHT, Color(0.06, 0.05, 0.03, 1.0)))
	if not act2_txt.is_empty():
		acts.add_child(_mk_pill(act2_txt, Color(0.32, 0.12, 0.10, 0.96), COL_PAPER))

	_callout_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# =============================================================================
# REAL-TIME 3D CAMERA-ANCHORED PLACEMENT & OPTICAL TEMPLE FAN
# =============================================================================

func _sync_3d_transforms(delta: float, snap: bool) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(_stage):
		return

	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = -cam.global_basis.z
	var cam_right: Vector3 = cam.global_basis.x
	var cam_up: Vector3 = cam.global_basis.y

	# 1. Position 3D Votive Holographic Ledger in upper-right quadrant (never blocking hero on left!)
	var holo_pos: Vector3 = cam_pos + cam_fwd * 1.56 + cam_right * 0.66 + cam_up * 0.30
	if _cargo != null:
		holo_pos += cam_up * 0.31 + cam_right * 0.27
	_holo_mesh.global_position = holo_pos
	var holo_face: Vector3 = (cam_pos - holo_pos).normalized()
	_holo_mesh.look_at(holo_pos - (holo_face * 0.92 + cam_right * 0.14).normalized(), cam_up)

	# 2. Connect optical projection fan from the hero's REAL right-temple capsule to the curved glass
	var temple_pos: Vector3 = _get_temple_world_pos()
	var show_fan: bool = not cam.is_position_behind(temple_pos) and temple_pos.distance_to(holo_pos) < 3.2
	_fan_mesh.visible = show_fan
	_lens_glint.visible = show_fan
	if show_fan:
		_lens_glint.global_position = temple_pos
		_update_fan_mesh(temple_pos)

	# 3. Position Physical 3D Pack Arc cleanly in mid-right below the Votive glass
	var rack_pos: Vector3 = cam_pos + cam_fwd * 1.50 + cam_right * 0.66 - cam_up * 0.12
	_rack_root.global_position = rack_pos
	var rack_face: Vector3 = (cam_pos - rack_pos).normalized()
	_rack_root.look_at(rack_pos - (rack_face * 0.94 + cam_right * 0.10).normalized(), cam_up)

	# 4. Animate focused 3D item lift, gentle inspection sway & warm brass corner bracket
	var blend: float = 1.0 if snap else clampf(delta * 14.0, 0.0, 1.0)
	for i: int in range(_entries.size()):
		var entry: Dictionary = _entries[i]
		var holder := entry.get("node") as Node3D
		if not is_instance_valid(holder):
			continue
		var target_h: float = 1.0 if i == _focused_idx else 0.0
		var cur_h: float = lerpf(float(entry.get("hover_t", 0.0)), target_h, blend)
		entry["hover_t"] = cur_h

		var bp: Vector3 = entry.get("base_pos", Vector3.ZERO)
		var br: Vector3 = entry.get("base_rot", Vector3.ZERO)
		var lift := Vector3(0.0, 0.022 * cur_h, 0.135 * cur_h)
		holder.position = bp + lift
		var sway_y: float = sin(_time_open * 1.6) * 8.0 * cur_h
		holder.rotation_degrees = br + Vector3(3.0 * cur_h, sway_y, 0.0)

		if i == _focused_idx and is_instance_valid(_bracket):
			_bracket.position = holder.position + Vector3(0.0, 0.0, 0.02)
			var is_gun: bool = bool(entry.get("is_gun", false))
			_bracket.scale = Vector3(1.58, 1.02, 1.0) if is_gun else Vector3(0.96, 0.96, 1.0)


func _get_temple_world_pos() -> Vector3:
	if _votive != null and is_instance_valid(_votive):
		return _votive.to_global(_votive.temple_local_offset - _votive.bone_local_offset)
	if _player != null and is_instance_valid(_player):
		return _player.global_position + Vector3(0.08, 1.62, 0.0)
	return Vector3.ZERO


func _update_fan_mesh(origin_world: Vector3) -> void:
	var hw: float = 0.84 * 0.46
	var hh: float = 0.44 * 0.43
	var p_tl: Vector3 = _holo_mesh.to_global(Vector3(-hw, hh, -0.005))
	var p_bl: Vector3 = _holo_mesh.to_global(Vector3(-hw, -hh, -0.005))
	var p_tr: Vector3 = _holo_mesh.to_global(Vector3(hw * 0.55, hh * 0.85, -0.015))
	var p_br: Vector3 = _holo_mesh.to_global(Vector3(hw * 0.55, -hh * 0.85, -0.015))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sh: Array in [[p_tl, p_bl], [p_tr, p_br], [p_tl, p_tr], [p_bl, p_br]]:
		st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(origin_world)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(sh[0] as Vector3)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(sh[1] as Vector3)
	_fan_mesh.mesh = st.commit()


func _set_deploy(v: float) -> void:
	_deploy = clampf(v, 0.0, 1.0)
	if _holo_mat != null:
		_holo_mat.set_shader_parameter(&"deploy", _deploy)
	if _fan_mat != null:
		_fan_mat.set_shader_parameter(&"deploy", _deploy)
	if _callout_mat != null:
		_callout_mat.set_shader_parameter(&"deploy", _deploy)
	if is_instance_valid(_rack_root):
		var s: float = lerpf(0.86, 1.0, _deploy)
		_rack_root.scale = Vector3(s, s, s)


# =============================================================================
# AMBIENT HUD QUIETING & SMALL HELPERS
# =============================================================================

func _hide_ambient_hud() -> void:
	_hidden_hud_nodes.clear()
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for n: Node in parent_node.get_children():
		if n == self or not (n is CanvasItem):
			continue
		if String(n.name) in ["GrainEffect", "DamageVignette"]:
			continue
		var ci := n as CanvasItem
		if ci.visible:
			ci.visible = false
			_hidden_hud_nodes.append(ci)


func _restore_ambient_hud() -> void:
	for ci: CanvasItem in _hidden_hud_nodes:
		if is_instance_valid(ci):
			ci.visible = true
	_hidden_hud_nodes.clear()


func _need_band_text(need: NeedsComponent.Need) -> String:
	if _needs == null:
		return "WARM" if need == NeedsComponent.Need.WARMTH else "FINE"
	var band: NeedsComponent.Band = _needs.get_band(need)
	if need == NeedsComponent.Need.WARMTH:
		match band:
			NeedsComponent.Band.FAILING:
				return "COLD"
			NeedsComponent.Band.WANTING:
				return "CHILL"
			_:
				return "WARM"
	match band:
		NeedsComponent.Band.FAILING:
			return "LOW"
		NeedsComponent.Band.WANTING:
			return "WANT"
		_:
			return "FINE"


func _weapon_stat_line(item: ItemResource) -> String:
	if item == null:
		return ""
	var parts: PackedStringArray = []
	if item.ranged_damage > 0.0:
		parts.append("%d DMG" % int(round(item.ranged_damage)))
	if item.magazine_size > 0:
		parts.append("%d / %d" % [item.magazine_size, item.reserve_capacity])
	if item.weight >= 0.05:
		parts.append("%.1f KG" % item.weight)
	return "  ·  ".join(parts)


func _pack_stat_line(item: ItemResource) -> String:
	if item == null:
		return ""
	var parts: PackedStringArray = []
	if item.food_restore_hours > 0.0:
		parts.append("+%dH FOOD" % int(round(item.food_restore_hours)))
	if item.rest_restore_hours > 0.0:
		parts.append("+%dH REST" % int(round(item.rest_restore_hours)))
	if item.stamina_restore > 0.0:
		parts.append("+%d STAM" % int(round(item.stamina_restore)))
	if item.health_restore > 0.0:
		parts.append("+%d HP" % int(round(item.health_restore)))
	if item.weight >= 0.05:
		parts.append("%.1f KG" % item.weight)
	return "  ·  ".join(parts)


func _make_curved_plane(w: float, h: float, segs: int, curve_depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_h: float = h * 0.5
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var x0: float = (u0 - 0.5) * w
		var x1: float = (u1 - 0.5) * w
		var n0: float = (u0 - 0.5) * 2.0
		var n1: float = (u1 - 0.5) * 2.0
		var z0: float = -curve_depth * (1.0 - n0 * n0)
		var z1: float = -curve_depth * (1.0 - n1 * n1)

		var tl := Vector3(x0, half_h, z0)
		var tr := Vector3(x1, half_h, z1)
		var br := Vector3(x1, -half_h, z1)
		var bl := Vector3(x0, -half_h, z0)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(tl)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(tr)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(br)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(tl)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(br)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(bl)
	st.generate_normals()
	return st.commit()


func _make_3d_corner_bracket(w: float, h: float) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COL_BRASS_BRIGHT
	mat.emission_enabled = true
	mat.emission = COL_BRASS
	mat.emission_energy_multiplier = 2.0

	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var arm: float = 0.036
	var t: float = 0.0055
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var hbar := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(arm, t, t)
			hbar.mesh = hb
			hbar.material_override = mat
			hbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hbar.position = Vector3(sx * (hw - arm * 0.5), sy * hh, 0.0)
			root.add_child(hbar)

			var vbar := MeshInstance3D.new()
			var vb := BoxMesh.new()
			vb.size = Vector3(t, arm, t)
			vbar.mesh = vb
			vbar.material_override = mat
			vbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vbar.position = Vector3(sx * hw, sy * (hh - arm * 0.5), 0.0)
			root.add_child(vbar)
	return root


func _mk_lbl(txt: String, font: Font, sz: int, col: Color, expand: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	if font != null:
		l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _mk_rule(col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 2.0)
	r.color = col
	return r


func _mk_gauge(name_txt: String, ratio: float, val_txt: String, fill_col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	var lbl := _mk_lbl(name_txt, UiTheme.font_body_bold(), 28, COL_PAPER_SOFT)
	lbl.custom_minimum_size = Vector2(150, 0)
	row.add_child(lbl)

	var track := Control.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.custom_minimum_size = Vector2(280, 22)
	row.add_child(track)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_top = 6
	bg.offset_bottom = -6
	bg.color = Color(0.96, 0.91, 0.81, 0.22)
	track.add_child(bg)

	var fill := ColorRect.new()
	fill.anchor_left = 0.0
	fill.anchor_right = clampf(ratio, 0.0, 1.0)
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.offset_top = 5
	fill.offset_bottom = -5
	fill.color = fill_col
	track.add_child(fill)

	var val := _mk_lbl(val_txt, UiTheme.font_body_bold(), 27, COL_PAPER)
	val.custom_minimum_size = Vector2(96, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	return row


func _mk_pill(txt: String, bg_col: Color, fg_col: Color) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	p.add_theme_stylebox_override(&"panel", sb)
	p.add_child(_mk_lbl(txt, UiTheme.font_body_bold(), 28, fg_col))
	return p

# =============================================================================
# main_menu_stand.gd — Another Digital Thriller Main Menu + Revolver Showcase.
#
# Uses pure comic-noir shader backdrop (main_menu_noir.gdshader), BlackRock
# title typography on a soft ink wash, frameless 3-slot save selector (I–III)
# with live stratum/day/time/backup status and two-click erase, and connects
# all 6 RevolverMenu chambers to world launch, Settings overlay, credits
# readout, and clean exit.
# =============================================================================
extends Control

const FADE_TIME: float = 0.28
const QUIT_DELAY: float = 0.7
const ERASE_ARM_SECONDS: float = 3.5
const WORLD_SCENE_PATH: String = "res://world/world.tscn"

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.98)
const COL_PAPER_SOFT := Color(0.86, 0.81, 0.71, 0.86)
const COL_PAPER_DIM := Color(0.84, 0.79, 0.69, 0.44)
const COL_PAPER_HINT := Color(0.84, 0.79, 0.69, 0.72)
const COL_BRASS := Color(0.86, 0.72, 0.42, 0.92)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)
const COL_BRICK := Color(0.88, 0.30, 0.22, 0.96)
const COL_BRICK_SOFT := Color(0.86, 0.56, 0.48, 0.78)

@export var settings_scene: PackedScene

@onready var _noir_canvas: ColorRect = $NoirCanvas
@onready var _title_block: Control = $TitleBlock
@onready var _revolver: RevolverMenu = $RevolverMenu
@onready var _kicker: Label = $TitleBlock/VBox/Kicker
@onready var _title: Label = $TitleBlock/VBox/Title
@onready var _slot_strip: HBoxContainer = $TitleBlock/VBox/SlotStrip
@onready var _slot_prefix: Label = $TitleBlock/VBox/SlotStrip/SlotPrefix
@onready var _slot_buttons: Array[Button] = [
	$TitleBlock/VBox/SlotStrip/SlotBtn0,
	$TitleBlock/VBox/SlotStrip/SlotBtn1,
	$TitleBlock/VBox/SlotStrip/SlotBtn2,
]
@onready var _erase_btn: Button = $TitleBlock/VBox/SlotStrip/EraseBtn
@onready var _dossier_card: SaveDossierCard = $TitleBlock/VBox/SaveDossierCard
@onready var _status_line: Label = $TitleBlock/VBox/StatusLine
@onready var _footer: Label = $FooterHints

var _closing: bool = false
var _settings: Control = null
var _title_home_pos: Vector2 = Vector2.ZERO
var _parallax: Vector2 = Vector2.ZERO
var _selected_slot: int = 0
var _erase_armed: bool = false
var _erase_timer: float = 0.0
var _slot_cache: Array[Dictionary] = []
var _thumb_cache: Array[Texture2D] = []
var _tab_hovered: Array[bool] = [false, false, false]
var _tab_plates: Array[Control] = []


func _ready() -> void:
	_apply_theme()
	_wire_slot_buttons()
	if SaveSystem.has_any_save():
		_selected_slot = SaveSystem.get_most_recent_slot()
	else:
		_selected_slot = clampi(SaveSystem.active_slot, 0, SaveSystem.SLOT_COUNT - 1)
	SaveSystem.active_slot = _selected_slot
	refresh_slots()
	_sync_shader_size()
	_title_home_pos = _title_block.position
	resized.connect(_on_resized)
	_revolver.slot_focused.connect(_on_slot_focused)
	_revolver.slot_fired.connect(_on_slot_fired)
	_dossier_card.activated.connect(_on_dossier_activated)


func _on_resized() -> void:
	_sync_shader_size()
	_title_home_pos = Vector2(84.0, size.y * 0.5 - _title_block.size.y * 0.5)


func _process(delta: float) -> void:
	if _erase_armed:
		_erase_timer -= delta
		if _erase_timer <= 0.0:
			_disarm_erase()

	var target_norm := Vector2.ZERO
	if _revolver.visible and size.x > 1.0 and size.y > 1.0:
		var m: Vector2 = get_local_mouse_position()
		target_norm = Vector2(
			clampf((m.x / size.x) * 2.0 - 1.0, -1.0, 1.0),
			clampf((m.y / size.y) * 2.0 - 1.0, -1.0, 1.0)
		)
	_parallax = _parallax.lerp(target_norm, minf(1.0, delta * 5.0))
	_title_block.position = _title_home_pos + _parallax * Vector2(5.0, 3.5)
	if _noir_canvas != null and _noir_canvas.material is ShaderMaterial:
		(_noir_canvas.material as ShaderMaterial).set_shader_parameter(&"parallax_offset", -_parallax * 0.022)


func _unhandled_key_input(event: InputEvent) -> void:
	if not _revolver.visible or _closing:
		return
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		match key_ev.keycode:
			KEY_1, KEY_KP_1:
				select_slot(0)
				get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				select_slot(1)
				get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				select_slot(2)
				get_viewport().set_input_as_handled()


func _apply_theme() -> void:
	UiTheme.apply_label_style(_kicker, UiTheme.font_mono(), 13, COL_BRASS)
	UiTheme.apply_label_style(_title, UiTheme.font_display(), 72, COL_PAPER)
	UiTheme.apply_label_style(_slot_prefix, UiTheme.font_mono(), 13, COL_PAPER_DIM)
	UiTheme.apply_label_style(_status_line, UiTheme.font_mono(), 12, COL_PAPER_SOFT)
	UiTheme.apply_label_style(_footer, UiTheme.font_mono(), 13, COL_PAPER_HINT)

	var mono: Font = UiTheme.font_mono()
	for btn: Button in _slot_buttons:
		if mono != null:
			btn.add_theme_font_override(&"font", mono)
		btn.add_theme_font_size_override(&"font_size", 13)
		btn.add_theme_color_override(&"font_hover_color", COL_BRASS_BRIGHT)
		btn.add_theme_color_override(&"font_pressed_color", COL_BRASS_BRIGHT)
	if mono != null:
		_erase_btn.add_theme_font_override(&"font", mono)
	_erase_btn.add_theme_font_size_override(&"font_size", 12)
	_erase_btn.add_theme_color_override(&"font_color", COL_BRICK_SOFT)
	_erase_btn.add_theme_color_override(&"font_hover_color", COL_BRICK)
	_erase_btn.add_theme_color_override(&"font_pressed_color", COL_BRICK)


func _wire_slot_buttons() -> void:
	_tab_plates.clear()
	for i: int in range(_slot_buttons.size()):
		var slot_idx: int = i
		var btn: Button = _slot_buttons[i]
		var plate := Control.new()
		plate.name = "TabPlate"
		plate.show_behind_parent = true
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.set_anchors_preset(Control.PRESET_FULL_RECT)
		plate.draw.connect(_draw_tab_plate.bind(plate, slot_idx))
		btn.add_child(plate)
		_tab_plates.append(plate)
		btn.pressed.connect(func() -> void:
			SoundSystems.play(&"menu_tick")
			select_slot(slot_idx)
		)
		btn.mouse_entered.connect(func() -> void:
			_tab_hovered[slot_idx] = true
			SoundSystems.play(&"menu_tick")
			plate.queue_redraw()
		)
		btn.mouse_exited.connect(func() -> void:
			_tab_hovered[slot_idx] = false
			plate.queue_redraw()
		)
	_erase_btn.pressed.connect(_on_erase_pressed)
	_erase_btn.mouse_entered.connect(func() -> void: SoundSystems.play(&"menu_tick"))


func _draw_tab_plate(plate: Control, idx: int) -> void:
	var r := Rect2(Vector2.ZERO, plate.size)
	var is_active: bool = (idx == _selected_slot)
	var is_hovered: bool = idx < _tab_hovered.size() and _tab_hovered[idx]
	var info: Dictionary = _slot_cache[idx] if idx < _slot_cache.size() else {}
	var is_corrupt: bool = bool(info.get("exists", false)) and not bool(info.get("ok", false))
	var accent: Color = COL_BRICK if is_corrupt else (COL_BRASS_BRIGHT if is_active else COL_BRASS)
	if is_active or is_hovered:
		plate.draw_rect(r, Color(accent.r, accent.g, accent.b, 0.15 if is_active else 0.09), true)
		plate.draw_line(Vector2(0.0, 0.0), Vector2(6.0, 0.0), accent, 1.3)
		plate.draw_line(Vector2(r.size.x - 6.0, 0.0), Vector2(r.size.x, 0.0), accent, 1.3)
	else:
		plate.draw_rect(r, Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.045), true)
		plate.draw_rect(Rect2(0.0, r.size.y - 1.0, r.size.x, 1.0), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.14), true)


func _sync_shader_size() -> void:
	if _noir_canvas != null and _noir_canvas.material is ShaderMaterial:
		(_noir_canvas.material as ShaderMaterial).set_shader_parameter(&"rect_size", size)


func select_slot(slot: int) -> void:
	var clamped: int = clampi(slot, 0, SaveSystem.SLOT_COUNT - 1)
	if clamped != _selected_slot:
		_selected_slot = clamped
		SaveSystem.active_slot = _selected_slot
		_disarm_erase()
	_status_line.visible = false
	_update_slot_visuals()


func refresh_slots() -> void:
	_slot_cache.clear()
	_thumb_cache.clear()
	for i: int in range(SaveSystem.SLOT_COUNT):
		var info: Dictionary = SaveSystem.read_slot_payload(i)
		_slot_cache.append(info)
		if bool(info.get("ok", false)):
			_thumb_cache.append(SaveSystem.load_slot_thumbnail(i, bool(info.get("from_backup", false))))
		else:
			_thumb_cache.append(null)
	_update_slot_visuals()


func _update_slot_visuals() -> void:
	for i: int in range(_slot_buttons.size()):
		var btn: Button = _slot_buttons[i]
		var info: Dictionary = _slot_cache[i] if i < _slot_cache.size() else {}
		var is_active: bool = (i == _selected_slot)
		var has_valid: bool = bool(info.get("ok", false))
		var is_corrupt_only: bool = bool(info.get("exists", false)) and not has_valid

		var numeral: String = SaveSystem.slot_label(i)
		if has_valid:
			btn.text = "%s •" % numeral
		elif is_corrupt_only:
			btn.text = "%s !" % numeral
		else:
			btn.text = numeral

		if is_active:
			btn.add_theme_color_override(&"font_color", COL_BRICK if is_corrupt_only else COL_BRASS_BRIGHT)
		elif has_valid:
			btn.add_theme_color_override(&"font_color", COL_PAPER_SOFT)
		elif is_corrupt_only:
			btn.add_theme_color_override(&"font_color", COL_BRICK_SOFT)
		else:
			btn.add_theme_color_override(&"font_color", COL_PAPER_DIM)

		var underline := btn.get_node_or_null(^"Underline") as ColorRect
		if underline != null:
			underline.visible = is_active
			underline.color = COL_BRICK if is_corrupt_only else COL_BRASS_BRIGHT
		if i < _tab_plates.size():
			_tab_plates[i].queue_redraw()

	var active_info: Dictionary = _slot_cache[_selected_slot] if _selected_slot < _slot_cache.size() else {}
	var active_thumb: Texture2D = _thumb_cache[_selected_slot] if _selected_slot < _thumb_cache.size() else null
	var has_data: bool = bool(active_info.get("exists", false))
	_erase_btn.visible = has_data and _revolver.visible
	if not has_data:
		_disarm_erase()

	_dossier_card.set_slot_state(_selected_slot, active_info, active_thumb)


func _on_dossier_activated() -> void:
	if not _revolver.visible or _closing:
		return
	var active_info: Dictionary = _slot_cache[_selected_slot] if _selected_slot < _slot_cache.size() else {}
	if bool(active_info.get("ok", false)):
		_revolver.invoke_slot(0)


func _on_erase_pressed() -> void:
	if not _revolver.visible:
		return
	if not _erase_armed:
		_erase_armed = true
		_erase_timer = ERASE_ARM_SECONDS
		_erase_btn.text = "·  CONFIRM"
		_erase_btn.add_theme_color_override(&"font_color", COL_BRICK)
		return
	SaveSystem.delete_slot(_selected_slot)
	_disarm_erase()
	refresh_slots()


func _disarm_erase() -> void:
	_erase_armed = false
	_erase_timer = 0.0
	_erase_btn.text = "·  ERASE"
	_erase_btn.add_theme_color_override(&"font_color", COL_BRICK_SOFT)


func _on_slot_focused(_index: int, _slot_id: StringName) -> void:
	pass


func _on_slot_fired(_index: int, slot_id: StringName) -> void:
	SaveSystem.active_slot = _selected_slot
	match slot_id:
		&"continue":
			SaveSystem.continues = SaveSystem.has_slot(_selected_slot)
			get_tree().change_scene_to_file(WORLD_SCENE_PATH)
		&"load_game":
			if SaveSystem.has_slot(_selected_slot):
				SaveSystem.continues = true
				get_tree().change_scene_to_file(WORLD_SCENE_PATH)
			else:
				_status_line.visible = true
				_status_line.add_theme_color_override(&"font_color", COL_BRASS)
				_status_line.text = "RUN %s IS EMPTY  ·  PICK ANOTHER OR NEW RUN" % SaveSystem.slot_label(_selected_slot)
		&"new_game":
			SaveSystem.continues = false
			get_tree().change_scene_to_file(WORLD_SCENE_PATH)
		&"settings":
			_open_settings()
		&"credits":
			_status_line.visible = true
			_status_line.add_theme_color_override(&"font_color", COL_PAPER_SOFT)
			_status_line.text = "ANOTHER DIGITAL THRILLER  ·  NOLAVEL  ·  GODOT 4.8 FORWARD+"
		&"quit":
			_close()


func _open_settings() -> void:
	if settings_scene == null:
		return
	if _settings == null:
		_settings = settings_scene.instantiate() as Control
		add_child(_settings)
		_settings.connect(&"back_requested", _close_settings)
	_disarm_erase()
	_revolver.visible = false
	_footer.visible = false
	_slot_strip.visible = false
	_dossier_card.visible = false
	_status_line.visible = false
	await _settings.call(&"fade_in")


func _close_settings() -> void:
	if _settings != null:
		await _settings.call(&"fade_out")
	_revolver.visible = true
	_footer.visible = true
	_slot_strip.visible = true
	_dossier_card.visible = true
	_update_slot_visuals()


func _close() -> void:
	if _closing:
		return
	_closing = true

	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	await get_tree().create_timer(QUIT_DELAY, true).timeout
	get_tree().quit()

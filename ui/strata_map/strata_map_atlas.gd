# =============================================================================
# strata_map_atlas.gd — Live-Street 10-km Strata Map Atlas ([M]).
#
# Follows docs/visual_language.md §10:
# - No fullscreen dark curtain, no pause freeze: wide double-wash torn India-ink
#   atlas centered over the live 3D street so the city keeps moving around it.
# - Three borderless BlackRock stratum tabs (DOGGERLAND / MANIFOLD / GLARE),
#   right-hand 0–4000 m vertical altitude rail, real WayMap/TubeSystem/
#   HoverMetroSystem/ShaftSystem data, live trains, wheel zoom, drag pan,
#   [1-3] stratum shortcuts, and [Space] center on player.
# - Uses InputSystems.register_ui_overlay() so InputSystems remains the sole
#   owner of Input.mouse_mode and [Esc] closes the atlas without opening Pause.
# =============================================================================
class_name StrataMapAtlas
extends Control

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.94)
const COL_PAPER_MUTED := Color(0.84, 0.79, 0.69, 0.56)
const COL_HINT := Color(0.86, 0.81, 0.71, 0.78)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)

@export var ink_in_time: float = 0.24
@export var text_in_time: float = 0.16
@export var text_out_time: float = 0.10
@export var ink_out_time: float = 0.18

@onready var _ink_top: ColorRect = $Sheet/InkBlotTop
@onready var _ink_bottom: ColorRect = $Sheet/InkBlotBottom
@onready var _content: VBoxContainer = $Sheet/Content
@onready var _title_lbl: Label = $Sheet/Content/Header/Title
@onready var _tab_dogger: Button = $Sheet/Content/Header/Tabs/TabDoggerland
@onready var _tab_manifold: Button = $Sheet/Content/Header/Tabs/TabManifold
@onready var _tab_glare: Button = $Sheet/Content/Header/Tabs/TabGlare
@onready var _meta_lbl: Label = $Sheet/Content/Header/MetaLabel
@onready var _canvas: StrataMapCanvas = $Sheet/Content/Body/MapCanvas
@onready var _profile_rail: StrataProfileRail = $Sheet/Content/Body/ProfileRail
@onready var _legend_row: HBoxContainer = $Sheet/Content/LegendRow
@onready var _hint_lbl: Label = $Sheet/Content/HintLabel

var _player: Node3D = null
var _camera: Camera3D = null
var _health: HealthComponent = null
var _clock: GameClockSystem = null
var _metro: HoverMetroSystem = null
var _is_open: bool = false
var _selected_stratum: int = 0
var _ink_mats: Array[ShaderMaterial] = []
var _tab_buttons: Array[Button] = []
var _fade_tween: Tween = null


func _ready() -> void:
	visible = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collect_ink_mats()
	_tab_buttons = [_tab_dogger, _tab_manifold, _tab_glare]
	_apply_typography()
	_build_legend()
	_wire_tabs()
	_set_ink_progress(0.0)
	_content.modulate.a = 0.0

	InputSystems.map_pressed.connect(_on_map_pressed)
	InputSystems.inventory_pressed.connect(_on_other_overlay_requested)
	PlayerState.mode_changed.connect(_on_player_mode_changed)


func _exit_tree() -> void:
	InputSystems.unregister_ui_overlay(self)
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()


func on_world_ready(context: WorldContext) -> void:
	if context == null:
		return
	_player = context.player
	_camera = context.camera
	if _player != null:
		_health = _player.get_node_or_null(^"HealthComponent") as HealthComponent
		if _health != null:
			_health.died.connect(close_overlay)
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_metro = context.get_system(HoverMetroSystem) as HoverMetroSystem
	if _metro != null and _canvas != null:
		_canvas.configure(_metro.get_lines())


func _collect_ink_mats() -> void:
	_ink_mats.clear()
	for rect: ColorRect in [_ink_top, _ink_bottom]:
		if rect != null and rect.material is ShaderMaterial:
			_ink_mats.append(rect.material as ShaderMaterial)


func _apply_typography() -> void:
	UiTheme.apply_label_style(_title_lbl, UiTheme.font_display(), 26, COL_PAPER)
	UiTheme.apply_label_style(_meta_lbl, UiTheme.font_body_bold(), 14, COL_BRASS)
	UiTheme.apply_label_style(_hint_lbl, UiTheme.font_mono(), 12, COL_HINT)
	for btn: Button in _tab_buttons:
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var disp: Font = UiTheme.font_display()
		if disp != null:
			btn.add_theme_font_override(&"font", disp)
		btn.add_theme_font_size_override(&"font_size", 17)


func _build_legend() -> void:
	if _legend_row == null:
		return
	for ch: Node in _legend_row.get_children():
		ch.queue_free()
	var items: Array[Dictionary] = [
		{"col": StrataMapCanvas.COL_M1, "size": Vector2(14, 3), "text": "M1 ICE RING"},
		{"col": StrataMapCanvas.COL_M2, "size": Vector2(14, 3), "text": "M2 AXIS"},
		{"col": StrataMapCanvas.COL_M3, "size": Vector2(14, 3), "text": "M3 SKY"},
		{"col": Color(0.76, 0.80, 0.72, 0.90), "size": Vector2(12, 2), "text": "TUBES"},
		{"col": StrataMapCanvas.COL_SHAFT, "size": Vector2(8, 8), "text": "LIFT SHAFT"},
		{"col": StrataMapCanvas.COL_BRASS_BRIGHT, "size": Vector2(7, 7), "text": "YOU"},
	]
	for it: Dictionary in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 6)
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = it["size"]
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = it["col"]
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.text = String(it["text"])
		UiTheme.apply_label_style(lbl, UiTheme.font_mono(), 12, COL_PAPER)
		pair.add_child(swatch)
		pair.add_child(lbl)
		_legend_row.add_child(pair)


func _wire_tabs() -> void:
	for i: int in range(_tab_buttons.size()):
		var lvl: int = i
		_tab_buttons[i].pressed.connect(func() -> void:
			SoundSystems.play(&"menu_tick")
			select_stratum(lvl, true)
		)
	if _profile_rail != null:
		_profile_rail.stratum_selected.connect(func(lvl: int) -> void:
			SoundSystems.play(&"menu_tick")
			select_stratum(lvl, true)
		)


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and not k.echo:
			if k.keycode == KEY_1:
				SoundSystems.play(&"menu_tick")
				select_stratum(0, true)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_2:
				SoundSystems.play(&"menu_tick")
				select_stratum(1, true)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_3:
				SoundSystems.play(&"menu_tick")
				select_stratum(2, true)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_SPACE:
				SoundSystems.play(&"menu_tick")
				select_stratum(_compute_player_stratum(), false)
				_canvas.center_on_player()
				get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _is_open:
		return
	_sync_live_state()
	if _canvas != null:
		_canvas.queue_redraw()


func _on_map_pressed() -> void:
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


func open_overlay() -> void:
	if _is_open:
		return
	if _metro != null and _canvas != null and _canvas.metro_lines.is_empty():
		_canvas.configure(_metro.get_lines())
	_is_open = true
	visible = true
	set_process(true)
	InputSystems.register_ui_overlay(self)
	SoundSystems.play(&"menu_tick")

	var cur_stratum: int = _compute_player_stratum()
	_sync_live_state()
	select_stratum(cur_stratum, true)

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_set_ink_progress(0.0)
	_content.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_tween.tween_method(_set_ink_progress, 0.0, 1.0, ink_in_time)
	_fade_tween.tween_property(_content, "modulate:a", 1.0, text_in_time)


func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	set_process(false)
	InputSystems.unregister_ui_overlay(self)
	SoundSystems.play(&"menu_tick")

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_property(_content, "modulate:a", 0.0, text_out_time)
	_fade_tween.tween_method(_set_ink_progress, 1.0, 0.0, ink_out_time)
	_fade_tween.tween_callback(func() -> void:
		if not _is_open:
			visible = false
	)


func is_open() -> bool:
	return _is_open


func select_stratum(level: int, refit_view: bool = true) -> void:
	_selected_stratum = clampi(level, 0, 2)
	_style_tabs()
	if _canvas != null:
		if refit_view:
			_canvas.fit_view_for_stratum(_selected_stratum)
		else:
			_canvas.set_stratum(_selected_stratum)
	_sync_live_state()


func get_map_canvas() -> StrataMapCanvas:
	return _canvas


func _style_tabs() -> void:
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var active: bool = (i == _selected_stratum)
		btn.add_theme_color_override(&"font_color", COL_BRASS_BRIGHT if active else COL_PAPER_MUTED)
		btn.add_theme_color_override(&"font_hover_color", COL_BRASS_BRIGHT if active else COL_PAPER)
		btn.add_theme_color_override(&"font_pressed_color", COL_BRASS)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		sb.border_width_bottom = 2 if active else 0
		sb.border_color = COL_BRASS
		sb.content_margin_bottom = 4.0
		sb.content_margin_left = 4.0
		sb.content_margin_right = 4.0
		for st: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			btn.add_theme_stylebox_override(st, sb)


func _compute_player_stratum() -> int:
	var y: float = _player.global_position.y if _player != null else 0.0
	if y >= 2500.0:
		return 2
	if y >= 1000.0:
		return 1
	return 0


func _sync_live_state() -> void:
	var p_pos: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	var fwd := Vector2(0.0, -1.0)
	if _camera != null and is_instance_valid(_camera):
		var cf: Vector3 = -_camera.global_transform.basis.z
		if Vector2(cf.x, cf.z).length_squared() > 0.0001:
			fwd = Vector2(cf.x, cf.z).normalized()
	elif _player != null:
		var pf: Vector3 = -_player.global_transform.basis.z
		if Vector2(pf.x, pf.z).length_squared() > 0.0001:
			fwd = Vector2(pf.x, pf.z).normalized()

	var p_stratum: int = _compute_player_stratum()
	if _canvas != null:
		_canvas.player_pos = p_pos
		_canvas.player_forward_xz = fwd
		_canvas.player_stratum = p_stratum
	if _profile_rail != null:
		_profile_rail.set_state(_selected_stratum, p_pos.y)

	var time_str: String = "00:00"
	if _clock != null:
		var hr: float = _clock.get_hour_of_day()
		var hh: int = int(floor(hr)) % 24
		var mm: int = int(floor((hr - floor(hr)) * 60.0)) % 60
		time_str = "%02d:%02d" % [hh, mm]
	_meta_lbl.text = "%s  ·  +%d M" % [time_str, int(round(p_pos.y))]


func _set_ink_progress(p: float) -> void:
	var v: float = clampf(p, 0.0, 1.0)
	for mat: ShaderMaterial in _ink_mats:
		mat.set_shader_parameter(&"progress", v)

# =============================================================================
# menu_controller.gd — Pure Torn-Ink Pause Menu over Live 3D Street.
#
# Respects camera_follow.gd's pause pullback and grain_effect.gd's inward grain
# vignette: NO dark curtain, NO rectangular boxes, NO cyan, NO mixed map/gear
# tabs. Four organic India-ink blot targets frame the player in the open centre,
# driven by DragHandleController (physical TOSS flick OR direct click flying the
# ThreeDotsMorph puck to the chosen word) plus [Esc] to resume.
# =============================================================================
extends Control

const BONE := Color(0.94, 0.89, 0.78, 1.0)
const BRASS := Color(0.86, 0.72, 0.42, 1.0)
const BRICK_TEXT := Color(0.94, 0.76, 0.70, 1.0)

const BLOT_IN_TIME: float = 0.28
const BLOT_OUT_TIME: float = 0.20

@onready var continue_button: DragTargetButton = $btn_continue
@onready var quit_button: DragTargetButton = $btn_out
@onready var settings_button: DragTargetButton = $btn_settings
@onready var last_save: DragTargetButton = $btn_last_save
@onready var drag_handle: Button = $btn_drag_handle
@onready var _notice_label: Label = $NoticeLabel

var _drag := DragHandleController.new()

@export var settings_scene: PackedScene

var _settings: Control = null
var _in_settings: bool = false
var _fade_tween: Tween = null
var _blots: Array[ColorRect] = []


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	_collect_blots()
	_apply_ink_typography()

	PlayerState.mode_changed.connect(_on_player_state_mode_changed)
	_drag.process_mode = Node.PROCESS_MODE_ALWAYS

	var morph: MorphIcon = MorphIcon.find_in(drag_handle)
	_drag.setup(drag_handle, [continue_button, quit_button, settings_button, last_save], morph, true)
	_drag.target_interacted.connect(_on_target_interacted)
	add_child(_drag)


func _collect_blots() -> void:
	_blots.clear()
	for node: Control in [continue_button, last_save, settings_button, quit_button, drag_handle]:
		var blot := node.get_node_or_null(^"InkBlot") as ColorRect
		if blot != null:
			_blots.append(blot)


func _apply_ink_typography() -> void:
	var display_font: Font = UiTheme.font_display()
	for btn: DragTargetButton in [continue_button, last_save, settings_button, quit_button]:
		if display_font != null:
			btn.add_theme_font_override(&"font", display_font)
		btn.add_theme_font_size_override(&"font_size", 30 if btn == continue_button else 26)
		var base_col: Color = BRICK_TEXT if btn == quit_button else BONE
		var hover_col: Color = btn.nearest_color
		btn.add_theme_color_override(&"font_color", base_col)
		btn.add_theme_color_override(&"font_hover_color", hover_col)
		btn.add_theme_color_override(&"font_pressed_color", btn.active_color)
		btn.add_theme_color_override(&"font_focus_color", hover_col)
		btn.add_theme_color_override(&"font_outline_color", Color(0.02, 0.015, 0.01, 0.92))
		btn.add_theme_constant_override(&"outline_size", 4)

	UiTheme.apply_label_style(_notice_label, UiTheme.font_mono(), 14, BRASS)
	_notice_label.add_theme_color_override(&"font_outline_color", Color(0.02, 0.015, 0.01, 0.92))
	_notice_label.add_theme_constant_override(&"outline_size", 5)


func _on_target_interacted(target: DragTargetButton) -> void:
	match target:
		continue_button:
			_on_continue_pressed()
		quit_button:
			_on_quit_pressed()
		settings_button:
			_open_settings()
		last_save:
			_on_last_save_pressed()


func _on_player_state_mode_changed(_old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	if new_mode == PlayerState.Mode.MENU:
		_fade_in()
	elif _in_settings:
		if _settings != null:
			await _settings.call(&"fade_out")
		_in_settings = false
		_drag.set_locked(false)
		visible = false
	elif visible:
		_fade_out()


func _on_continue_pressed() -> void:
	PlayerState.close_menu()


func _on_last_save_pressed() -> void:
	var save_sys := get_tree().get_first_node_in_group(SaveSystem.GROUP_SAVE_SYSTEM) as SaveSystem
	if save_sys == null:
		_show_notice("SAVESYSTEM UNAVAILABLE")
		_drag.reset_handle(false)
		return
	if save_sys.load_from_slot():
		PlayerState.close_menu()
	else:
		_show_notice("NO SAVE IN SLOT %s — SLEEP IN A ROOM OR PRESS [K]" % SaveSystem.slot_label(SaveSystem.active_slot))
		_drag.reset_handle(false)


func _on_quit_pressed() -> void:
	_drag.set_locked(true)
	quit_button.text = "LEAVING..."
	await _fade_out()
	await get_tree().create_timer(0.55, true).timeout
	get_tree().quit()


func _show_notice(msg: String) -> void:
	_notice_label.text = msg
	_notice_label.visible = true
	_notice_label.modulate.a = 1.0


func _set_all_blots_progress(p: float) -> void:
	for blot: ColorRect in _blots:
		var mat := blot.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"progress", clampf(p, 0.0, 1.0))


func _reseed_blots() -> void:
	for i: int in _blots.size():
		var mat := _blots[i].material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"entrance_seed", randf_range(0.0, 100.0) + float(i) * 17.0)


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _fade_in() -> void:
	_kill_fade_tween()
	_notice_label.visible = false
	quit_button.text = "LEAVE CITY"
	visible = true
	_drag.refresh_home()
	_drag.reset_handle(true)
	_drag.set_locked(false)
	_reseed_blots()
	_set_all_blots_progress(0.0)
	modulate.a = 0.0

	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_method(_set_all_blots_progress, 0.0, 1.0, BLOT_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_property(self, "modulate:a", 1.0, BLOT_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _fade_out() -> void:
	_kill_fade_tween()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_method(_set_all_blots_progress, 1.0, 0.0, BLOT_OUT_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_property(self, "modulate:a", 0.0, BLOT_OUT_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await _fade_tween.finished
	visible = false


func _open_settings() -> void:
	if _in_settings:
		return
	if settings_scene == null:
		push_error("menu_controller: settings_scene not assigned")
		return

	_in_settings = true
	_drag.set_locked(true)

	if _settings == null:
		_settings = settings_scene.instantiate() as Control
		_settings.process_mode = Node.PROCESS_MODE_ALWAYS
		get_parent().add_child(_settings)
		_settings.connect(&"back_requested", _close_settings)

	await _fade_out()
	await _settings.call(&"fade_in")


func _close_settings() -> void:
	if not _in_settings:
		return
	if _settings != null:
		await _settings.call(&"fade_out")
	await _fade_in()
	_in_settings = false
	_drag.set_locked(false)

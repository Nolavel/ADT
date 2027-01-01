# =============================================================================
# death_screen.gd — Torn India-Ink Death Screen (Step 4C).
#
# Follows docs/visual_language.md §10 and Stan's locked A4 design:
# - Heavy torn India-ink wash creeps inward from all four viewport edges with a
#   subtle dried-brick inner hem (death_ink_wash.gdshader).
# - One monumental BlackRock word ("FLATLINE") over a soft soot wash + thin
#   dried-brick hairline rule.
# - Dual-input Toss bar below ("LAST SAVE · ••• · LEAVE CITY") reusing native
#   DragHandleController + DragTargetButton + ThreeDotsMorph (direct click OR
#   puck flick, warm paper/brass on LAST SAVE, brick-red on LEAVE CITY).
# - Registers in InputSystems overlay stack so cursor becomes visible cleanly
#   and [Esc] is eaten instead of opening Pause behind death.
# =============================================================================
class_name DeathScreen
extends Control

const PAPER := Color(0.94, 0.89, 0.78, 0.96)
const BRASS := Color(0.86, 0.72, 0.42, 1.0)
const BRASS_BRIGHT := Color(0.98, 0.88, 0.62, 1.0)
const BRICK_HOVER := Color(0.86, 0.28, 0.20, 1.0)
const INK_OUTLINE := Color(0.02, 0.015, 0.01, 0.94)

const WASH_IN_TIME: float = 0.82
const UI_IN_TIME: float = 0.34
const OUT_TIME: float = 0.26

@onready var _wash: ColorRect = $DeathWash
@onready var _word_wrap: Control = $WordWrap
@onready var _word_blot: ColorRect = $WordWrap/InkBlot
@onready var _word_lbl: Label = $WordWrap/WordLabel
@onready var _btn_last_save: DragTargetButton = $btn_last_save
@onready var _btn_leave: DragTargetButton = $btn_leave
@onready var _btn_drag_handle: Button = $btn_drag_handle
@onready var _morph: ThreeDotsMorph = $btn_drag_handle/Morph
@onready var _notice_lbl: Label = $NoticeLabel

var _wash_mat: ShaderMaterial = null
var _blots: Array[ColorRect] = []
var _drag: DragHandleController = null
var _health: HealthComponent = null
var _save_sys: SaveSystem = null
var _is_dead: bool = false
var _tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if _wash != null and _wash.material is ShaderMaterial:
		_wash_mat = _wash.material as ShaderMaterial

	_blots = [
		_word_blot,
		_btn_last_save.get_node(^"InkBlot") as ColorRect,
		_btn_leave.get_node(^"InkBlot") as ColorRect,
		_btn_drag_handle.get_node(^"InkBlot") as ColorRect,
	]

	_apply_typography()
	_setup_toss()
	_set_wash_progress(0.0)
	_set_blots_progress(0.0)
	_set_ui_alpha(0.0)


func _exit_tree() -> void:
	InputSystems.unregister_ui_overlay(self)
	if _tween != null and _tween.is_valid():
		_tween.kill()


func on_world_ready(context: WorldContext) -> void:
	if context == null:
		return
	_save_sys = context.get_system(SaveSystem) as SaveSystem
	if context.player != null:
		_health = context.player.get_node_or_null(^"HealthComponent") as HealthComponent
		if _health != null:
			_health.died.connect(_on_player_died)
			_health.health_changed.connect(_on_player_health_changed)


func _apply_typography() -> void:
	UiTheme.apply_label_style(_word_lbl, UiTheme.font_display(), 66, PAPER)
	_word_lbl.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
	_word_lbl.add_theme_constant_override(&"outline_size", 6)

	var disp: Font = UiTheme.font_display()
	for btn: DragTargetButton in [_btn_last_save, _btn_leave]:
		if disp != null:
			btn.add_theme_font_override(&"font", disp)
		btn.add_theme_font_size_override(&"font_size", 24)
		btn.add_theme_color_override(&"font_color", PAPER)
		var hover_col: Color = BRICK_HOVER if btn == _btn_leave else BRASS_BRIGHT
		btn.add_theme_color_override(&"font_hover_color", hover_col)
		btn.add_theme_color_override(&"font_pressed_color", hover_col)
		btn.add_theme_color_override(&"font_focus_color", hover_col)
		btn.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
		btn.add_theme_constant_override(&"outline_size", 4)

	UiTheme.apply_label_style(_notice_lbl, UiTheme.font_mono(), 13, BRASS)
	_notice_lbl.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
	_notice_lbl.add_theme_constant_override(&"outline_size", 4)
	_notice_lbl.visible = false


func _setup_toss() -> void:
	_drag = DragHandleController.new()
	_drag.name = "DeathTossController"
	_drag.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_drag)
	var targets: Array[DragTargetButton] = [_btn_last_save, _btn_leave]
	_drag.setup(_btn_drag_handle, targets, _morph, true)
	_drag.target_interacted.connect(_on_target_interacted)


## Intentionally refuses [Esc] dismissal while dead while eating the key so
## Pause never opens behind the death wash.
func close_overlay() -> void:
	pass


func _on_player_died() -> void:
	show_death_screen()


func _on_player_health_changed(current: float, _maximum: float) -> void:
	if _is_dead and current > 0.0:
		hide_death_screen()


func show_death_screen() -> void:
	if _is_dead:
		return
	_is_dead = true
	visible = true
	_notice_lbl.visible = false
	_btn_leave.text = "LEAVE CITY"

	InputSystems.register_ui_overlay(self)
	if _drag != null:
		_drag.refresh_home()
		_drag.reset_handle(true)
		_drag.set_locked(false)

	if _wash_mat != null:
		_wash_mat.set_shader_parameter(&"wash_seed", randf_range(5.0, 95.0))
	for i: int in range(_blots.size()):
		var mat := _blots[i].material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"entrance_seed", randf_range(0.0, 90.0) + float(i) * 19.0)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_set_wash_progress(0.0)
	_set_blots_progress(0.0)
	_set_ui_alpha(0.0)

	_tween = create_tween()
	_tween.tween_method(_set_wash_progress, 0.0, 1.0, WASH_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_method(_set_blots_progress, 0.0, 1.0, UI_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.parallel().tween_method(_set_ui_alpha, 0.0, 1.0, UI_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func hide_death_screen() -> void:
	if not _is_dead:
		return
	_is_dead = false
	InputSystems.unregister_ui_overlay(self)
	if _drag != null:
		_drag.set_locked(true)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_method(_set_ui_alpha, 1.0, 0.0, OUT_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.tween_method(_set_blots_progress, 1.0, 0.0, OUT_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.tween_method(_set_wash_progress, 1.0, 0.0, OUT_TIME * 1.2) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.chain().tween_callback(func() -> void:
		if not _is_dead:
			visible = false
	)


func is_showing() -> bool:
	return _is_dead


func _on_target_interacted(target: DragTargetButton) -> void:
	if target == _btn_last_save:
		_on_last_save()
	elif target == _btn_leave:
		_on_leave_city()


func _on_last_save() -> void:
	var save_sys: SaveSystem = _save_sys
	if save_sys == null and is_inside_tree():
		save_sys = get_tree().get_first_node_in_group(SaveSystem.GROUP_SAVE_SYSTEM) as SaveSystem
	if save_sys == null:
		_show_notice("SAVESYSTEM UNAVAILABLE")
		_drag.reset_handle(false)
		return
	if save_sys.load_from_slot():
		if _health != null and _health.current_health <= 0.0:
			_health.reset()
		hide_death_screen()
	else:
		_show_notice("NO SAVE IN SLOT %s  ·  SLEEP IN A ROOM OR PRESS [K]" % SaveSystem.slot_label(SaveSystem.active_slot))
		_drag.reset_handle(false)


func _on_leave_city() -> void:
	_drag.set_locked(true)
	_btn_leave.text = "LEAVING..."
	hide_death_screen()
	await get_tree().create_timer(0.45, true).timeout
	get_tree().quit()


func _show_notice(msg: String) -> void:
	_notice_lbl.text = msg
	_notice_lbl.visible = true
	_notice_lbl.modulate.a = 1.0


func _set_wash_progress(p: float) -> void:
	if _wash_mat != null:
		_wash_mat.set_shader_parameter(&"progress", clampf(p, 0.0, 1.0))


func _set_blots_progress(p: float) -> void:
	var v: float = clampf(p, 0.0, 1.0)
	for blot: ColorRect in _blots:
		if blot != null and blot.material is ShaderMaterial:
			(blot.material as ShaderMaterial).set_shader_parameter(&"progress", v)


func _set_ui_alpha(a: float) -> void:
	var v: float = clampf(a, 0.0, 1.0)
	_word_wrap.modulate.a = v
	_btn_last_save.modulate.a = v
	_btn_leave.modulate.a = v
	_btn_drag_handle.modulate.a = v
	_notice_lbl.modulate.a = v

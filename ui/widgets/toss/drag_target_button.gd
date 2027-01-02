# =============================================================================
# drag_target_button.gd
# ## RU: Кнопка-цель drag-handle паттерна. Состояние выставляет контроллер.
#        Визуал состояний рисуется в _draw(): пунктир (1) → уголки (2) → рамка (3).
#        Сам рисунок живёт в target_contour.gd — там же, откуда его берёт
#        барабан главного меню.
# ## ENG: Drag-handle target button. State is driven by the controller.
#         State visuals are drawn in _draw(): dashes (1) → corners (2) → frame (3).
#         The drawing itself lives in target_contour.gd, shared with the
#         main-menu revolver drum.
#
# ВНИМАНИЕ: этот класс владеет position / scale / modulate кнопки
# (_home_position, lean_toward, reset_position, _apply_state). Не наследуй от
# него кнопку, чья раскладка считается снаружи — будет два владельца на одни
# свойства. Именно поэтому RevolverSlotButton наследуется от Button, а не отсюда.
# =============================================================================
extends Button
class_name DragTargetButton

enum DragState { IDLE, AWAITING, NEAREST, ACTIVE }

@export_group("Colors")
@export var idle_color: Color     = Color(0.94, 0.89, 0.78, 0.94)
@export var awaiting_color: Color = Color(0.94, 0.89, 0.78, 0.62)
@export var nearest_color: Color  = Color(0.86, 0.72, 0.42, 0.98)
@export var active_color: Color   = Color(0.97, 0.87, 0.62, 1.00)

@export_group("Shape")
@export var nearest_scale: float = 1.05
@export var active_scale: float  = 1.10
@export var lean_distance: float = 12.0   ## RU: сдвиг к хэндлу / ENG: lean toward handle
@export var border_width: float  = 2.0
@export var dash_length: float   = 8.0
@export var dash_gap: float      = 6.0
@export var corner_length: float = 18.0
@export var frame_padding: float = 8.0

var drag_state: int = DragState.IDLE

var _tween: Tween
var _home_position: Vector2
var _dash_offset: float = 0.0
var _pulse: float = 0.0
## RU: 0 = уголки далеко, 1 = уголки прижаты / ENG: 0 = corners far, 1 = tight
var _corner_tightness: float = 0.0
var _direct_click_enabled: bool = false
var _impact_flash: float = 0.0
var _hovered: bool = false
var _hover_mix: float = 0.0
var _sheen_t: float = 1.4
var _plate_layer: Control = null


func _ready() -> void:
	disabled = not _direct_click_enabled
	mouse_filter = Control.MOUSE_FILTER_STOP if _direct_click_enabled else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size * 0.5
	_home_position = position
	_plate_layer = Control.new()
	_plate_layer.name = "AaaPlateLayer"
	_plate_layer.show_behind_parent = true
	_plate_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plate_layer.draw.connect(_draw_plate_layer)
	add_child(_plate_layer)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	resized.connect(func() -> void:
		pivot_offset = size * 0.5
		if drag_state == DragState.IDLE:
			_home_position = position
	)
	_apply_state(true)


func enable_direct_click() -> void:
	_direct_click_enabled = true
	disabled = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func refresh_home_position() -> void:
	_home_position = position


func _on_mouse_entered() -> void:
	_hovered = true
	_sheen_t = 0.0
	if not disabled:
		SoundSystems.play(&"menu_tick")
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false


func _process(delta: float) -> void:
	var target_hover: float = 1.0 if (_hovered or drag_state == DragState.NEAREST or drag_state == DragState.ACTIVE) else 0.0
	var hover_changed: bool = absf(_hover_mix - target_hover) > 0.005
	if hover_changed:
		_hover_mix = lerpf(_hover_mix, target_hover, minf(1.0, delta * 14.0))
	if _sheen_t <= 1.15:
		_sheen_t += delta * 2.1
		hover_changed = true
	if drag_state == DragState.IDLE and _impact_flash <= 0.005 and not hover_changed and _hover_mix <= 0.005:
		return
	if _impact_flash > 0.0:
		_impact_flash = maxf(_impact_flash - delta * 9.5, 0.0)
	_dash_offset = fmod(_dash_offset + delta * 26.0, dash_length + dash_gap)
	_pulse = (sin(Time.get_ticks_msec() * 0.004) + 1.0) * 0.5
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


## Tactile impact kick + bright brass flash when the Toss puck lands.
func play_impact_kick(impulse_dir: Vector2) -> void:
	var dir: Vector2 = impulse_dir.normalized() if impulse_dir.length() > 0.01 else Vector2.RIGHT
	_impact_flash = 1.0
	_sheen_t = 0.0
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position", _home_position + dir * 5.5, 0.04)
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "position", _home_position, 0.09)

# -----------------------------------------------------------------------------
# ## RU: Публичный API для контроллера / ENG: Public API for the controller
# -----------------------------------------------------------------------------

func set_drag_state(new_state: int) -> void:
	if new_state == drag_state:
		return
	drag_state = new_state
	if new_state == DragState.NEAREST or new_state == DragState.ACTIVE:
		_sheen_t = 0.0
	_apply_state(false)
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


## RU: направление на хэндл в глобальных координатах (для наклона)
## ENG: direction toward the handle in global space (used for lean)
func lean_toward(handle_global_center: Vector2) -> void:
	if drag_state != DragState.NEAREST and drag_state != DragState.ACTIVE:
		return
	var dir: Vector2 = (handle_global_center - get_global_rect().get_center()).normalized()
	position = position.lerp(_home_position + dir * lean_distance, 0.25)


func reset_position() -> void:
	position = _home_position

# -----------------------------------------------------------------------------

func _state_color() -> Color:
	match drag_state:
		DragState.AWAITING: return awaiting_color
		DragState.NEAREST:  return nearest_color
		DragState.ACTIVE:   return active_color
		_:                  return idle_color


func _apply_state(instant: bool) -> void:
	var target_scale: float = 1.0
	var target_tight: float = 0.0
	match drag_state:
		DragState.NEAREST:
			target_scale = nearest_scale
			target_tight = 0.5
		DragState.ACTIVE:
			target_scale = active_scale
			target_tight = 1.0
		DragState.IDLE:
			position = _home_position

	if instant:
		self_modulate = _state_color()
		scale = Vector2.ONE * target_scale
		_corner_tightness = target_tight
		return

	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.tween_property(self, "self_modulate", _state_color(), 0.12)
	_tween.tween_property(self, "scale", Vector2.ONE * target_scale, 0.12)
	_tween.tween_property(self, "_corner_tightness", target_tight, 0.15)

	## RU: короткий импульс при захвате / ENG: quick pop on lock-on
	if drag_state == DragState.ACTIVE:
		var pop: Tween = create_tween()
		pop.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		pop.tween_property(self, "scale", Vector2.ONE * (active_scale + 0.06), 0.06)
		pop.tween_property(self, "scale", Vector2.ONE * active_scale, 0.10)

# -----------------------------------------------------------------------------
# ## RU: Отрисовка / ENG: Drawing
# -----------------------------------------------------------------------------

func _draw_plate_layer() -> void:
	if _plate_layer == null:
		return
	var show_energy: float = _hover_mix
	if drag_state == DragState.AWAITING:
		show_energy = maxf(show_energy, 0.18)
	if show_energy <= 0.02:
		return
	var r := Rect2(Vector2(-frame_padding, -4.0), size + Vector2(frame_padding * 2.0, 8.0))
	var accent: Color = nearest_color.lerp(active_color, show_energy)
	TargetContour.draw_aaa_plate(_plate_layer, r, accent, show_energy, _sheen_t, 0.84 * clampf(show_energy * 1.4, 0.0, 1.0))


func _draw() -> void:
	if drag_state == DragState.IDLE and _impact_flash <= 0.005 and _hover_mix <= 0.02:
		return

	if drag_state == DragState.IDLE and _hover_mix > 0.02:
		var base_r := Rect2(Vector2(-frame_padding, -4.0), size + Vector2(frame_padding * 2.0, 8.0))
		var cr: Rect2 = base_r.grow(lerpf(6.5, 3.2, _hover_mix))
		var hcol := Color(nearest_color.r, nearest_color.g, nearest_color.b, _hover_mix * 0.94)
		TargetContour.draw_corners(self, cr, hcol, border_width + 0.3, corner_length * 0.8)

	var pad: float = lerpf(frame_padding + 10.0, frame_padding, _corner_tightness)
	var r := Rect2(Vector2(-pad, -pad), size + Vector2(pad, pad) * 2.0)
	var col: Color = _state_color()

	match drag_state:
		DragState.AWAITING:
			col.a *= lerpf(0.45, 0.95, _pulse)
			TargetContour.draw_dashed_rect(self, r, col, border_width, dash_length, dash_gap, _dash_offset)
		DragState.NEAREST:
			var l: float = lerpf(corner_length, corner_length * 1.6, _corner_tightness)
			TargetContour.draw_corners(self, r, col, border_width + 1.0, l)
		DragState.ACTIVE:
			TargetContour.draw_frame(self, r, col, border_width + 1.0)

	if _impact_flash > 0.005:
		var expand: float = (1.0 - _impact_flash) * 10.0
		var burst_r := Rect2(
			Vector2(-(frame_padding + expand), -(frame_padding + expand)),
			size + Vector2(frame_padding + expand, frame_padding + expand) * 2.0
		)
		var flash_col := Color(active_color.r, active_color.g, active_color.b, _impact_flash * 0.92)
		TargetContour.draw_frame(self, burst_r, flash_col, border_width + 1.4)

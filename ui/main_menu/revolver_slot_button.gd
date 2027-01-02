# =============================================================================
# revolver_slot_button.gd
# ## RU: Кнопка-камора барабана. Хранит идентификатор пункта, необязательную
#        привязку к действию ввода и рисует контур своего состояния.
# ## ENG: Revolver chamber button. Holds the item id, an optional input-action
#         binding, and draws its own state contour.
#
# ГРАНИЦА ОТВЕТСТВЕННОСТИ — важно:
#   этот скрипт   — только _draw() и цвет/размер текста;
#   RevolverSlot  — position, scale, modulate, pivot_offset, disabled, focus.
# Здесь НЕ трогаем ни одно из тех свойств. Из-за этой границы камора и не
# наследуется от DragTargetButton: тот владеет position/scale/modulate сам.
#
# Palette matches PlayerHUD, Pause, and Settings (bone / brass / brick, zero cyan).
# =============================================================================
extends Button
class_name RevolverSlotButton

enum ChamberState {
	IDLE,    ## RU: не на фронте — контура нет
	READY,   ## RU: на фронте, ждёт курок — пунктир
	ARMED,   ## RU: курок взведён и полетит сюда — уголки
	STRUCK,  ## RU: попадание — сплошная рамка
}

@export var slot_id: StringName = &""
@export var shortcut_action: StringName = &""

@export_group("Text: idle")
@export var idle_font_size: int = 21
@export var idle_color: Color = Color(0.88, 0.83, 0.73, 0.78)

@export_group("Text: front")
@export var front_font_size: int = 36
@export var front_color: Color = Color(0.94, 0.89, 0.78, 0.98)

@export_group("Contour")
@export var ready_color: Color = Color(0.86, 0.72, 0.42, 0.64)
@export var armed_color: Color = Color(0.97, 0.87, 0.62, 1.00)
@export var struck_color: Color = Color(0.97, 0.87, 0.62, 1.00)
@export var border_width: float = 2.0
@export var dash_length: float = 8.0
@export var dash_gap: float = 6.0
@export var corner_length: float = 18.0
@export var frame_padding: float = 12.0

var chamber_state: int = ChamberState.IDLE

var _dash_offset: float = 0.0
var _pulse: float = 0.0
var _strike_flash: float = 0.0
var _hovered: bool = false
var _energized: bool = false
var _hover_mix: float = 0.0
var _sheen_t: float = 1.4
var _plate_layer: Control = null


func _ready() -> void:
	if slot_id.is_empty():
		push_warning("RevolverSlotButton '%s': slot_id не задан — пункт не будет опознан обработчиком." % name)
	_plate_layer = Control.new()
	_plate_layer.name = "AaaPlateLayer"
	_plate_layer.show_behind_parent = true
	_plate_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plate_layer.draw.connect(_draw_plate_layer)
	add_child(_plate_layer)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	set_process(false)


func _process(delta: float) -> void:
	_dash_offset = fmod(_dash_offset + delta * 24.0, dash_length + dash_gap)
	_pulse = (sin(Time.get_ticks_msec() * 0.004) + 1.0) * 0.5
	var target_hover: float = 1.0 if (_hovered or _energized or chamber_state == ChamberState.ARMED or chamber_state == ChamberState.STRUCK) else 0.0
	_hover_mix = lerpf(_hover_mix, target_hover, minf(1.0, delta * 14.0))
	if _sheen_t <= 1.15:
		_sheen_t += delta * 2.1
	if _strike_flash > 0.0:
		_strike_flash = maxf(_strike_flash - delta * 8.5, 0.0)
	var settling: bool = absf(_hover_mix - target_hover) > 0.008 or _sheen_t <= 1.15
	if chamber_state == ChamberState.IDLE and _strike_flash <= 0.005 and not settling and target_hover <= 0.005:
		_hover_mix = 0.0
		set_process(false)
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


func play_strike_flash() -> void:
	_strike_flash = 1.0
	_sheen_t = 0.0
	set_process(true)
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


func set_energized(value: bool) -> void:
	if _energized == value:
		return
	_energized = value
	if value:
		_sheen_t = 0.0
	set_process(true)
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


func set_chamber_state(new_state: int) -> void:
	if new_state == chamber_state:
		return
	chamber_state = new_state
	if new_state == ChamberState.READY or new_state == ChamberState.ARMED:
		_sheen_t = 0.0
	set_process(true)
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


func _on_mouse_entered() -> void:
	_hovered = true
	_sheen_t = 0.0
	if not disabled:
		SoundSystems.play(&"menu_tick")
	set_process(true)
	if _plate_layer != null:
		_plate_layer.queue_redraw()
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	set_process(true)


func _contour_color() -> Color:
	match chamber_state:
		ChamberState.READY:  return ready_color.lerp(armed_color, _hover_mix)
		ChamberState.ARMED:  return armed_color
		ChamberState.STRUCK: return struck_color
		_:                   return ready_color


func _plate_rect() -> Rect2:
	var pad_x: float = frame_padding + 10.0 if chamber_state != ChamberState.IDLE else 10.0
	var pad_y: float = frame_padding - 2.0 if chamber_state != ChamberState.IDLE else 5.0
	return Rect2(Vector2(-pad_x, -pad_y), size + Vector2(pad_x * 2.0, pad_y * 2.0))


func _draw_plate_layer() -> void:
	if _plate_layer == null:
		return
	if chamber_state == ChamberState.IDLE:
		if _hover_mix <= 0.02:
			return
		var side_r: Rect2 = _plate_rect()
		var side_col := Color(ready_color.r, ready_color.g, ready_color.b, _hover_mix)
		TargetContour.draw_aaa_plate(_plate_layer, side_r, side_col, _hover_mix * 0.72, _sheen_t, 0.74 * _hover_mix)
		return

	var r: Rect2 = _plate_rect()
	var accent: Color = _contour_color()
	var energy: float = clampf(0.24 + _hover_mix * 0.76, 0.0, 1.0)
	TargetContour.draw_aaa_plate(_plate_layer, r, accent, energy, _sheen_t, 0.90)


func _draw() -> void:
	if chamber_state == ChamberState.IDLE and _strike_flash <= 0.005:
		return

	var base_r: Rect2 = _plate_rect()
	var col: Color = _contour_color()

	match chamber_state:
		ChamberState.READY:
			var reticle_pad: float = lerpf(7.0, 3.8, _hover_mix)
			var cr: Rect2 = base_r.grow(reticle_pad)
			var bw: float = lerpf(border_width - 0.1, border_width + 0.5, _hover_mix)
			col.a = clampf(lerpf(0.72, 1.0, maxf(_hover_mix, _pulse * 0.45)), 0.0, 1.0)
			TargetContour.draw_corners(self, cr, col, bw, corner_length * 0.85)
		ChamberState.ARMED:
			var cr: Rect2 = base_r.grow(3.0)
			TargetContour.draw_corners(self, cr, col, border_width + 1.0, corner_length)
		ChamberState.STRUCK:
			TargetContour.draw_frame(self, base_r.grow(2.0), col, border_width + 1.0)

	if _strike_flash > 0.005:
		var expand: float = (1.0 - _strike_flash) * 14.0
		var burst: Rect2 = base_r.grow(expand + 3.0)
		var fcol := Color(struck_color.r, struck_color.g, struck_color.b, _strike_flash * 0.95)
		TargetContour.draw_frame(self, burst, fcol, border_width + 1.6)

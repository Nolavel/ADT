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


func _ready() -> void:
	if slot_id.is_empty():
		push_warning("RevolverSlotButton '%s': slot_id не задан — пункт не будет опознан обработчиком." % name)
	set_process(false)


func _process(delta: float) -> void:
	_dash_offset = fmod(_dash_offset + delta * 24.0, dash_length + dash_gap)
	_pulse = (sin(Time.get_ticks_msec() * 0.004) + 1.0) * 0.5
	if _strike_flash > 0.0:
		_strike_flash = maxf(_strike_flash - delta * 8.5, 0.0)
	if chamber_state == ChamberState.IDLE and _strike_flash <= 0.005:
		set_process(false)
	queue_redraw()


func play_strike_flash() -> void:
	_strike_flash = 1.0
	set_process(true)
	queue_redraw()


func set_chamber_state(new_state: int) -> void:
	if new_state == chamber_state:
		return
	chamber_state = new_state
	set_process(chamber_state != ChamberState.IDLE or _strike_flash > 0.005)
	queue_redraw()


func _contour_color() -> Color:
	match chamber_state:
		ChamberState.READY:  return ready_color
		ChamberState.ARMED:  return armed_color
		ChamberState.STRUCK: return struck_color
		_:                   return Color(0, 0, 0, 0)


func _draw() -> void:
	if chamber_state == ChamberState.IDLE and _strike_flash <= 0.005:
		return

	var r := Rect2(
		Vector2(-frame_padding, -frame_padding),
		size + Vector2(frame_padding, frame_padding) * 2.0
	)
	var col: Color = _contour_color()

	match chamber_state:
		ChamberState.READY:
			col.a *= lerpf(0.45, 0.92, _pulse)
			TargetContour.draw_dashed_rect(self, r, col, border_width, dash_length, dash_gap, _dash_offset)
		ChamberState.ARMED:
			TargetContour.draw_corners(self, r, col, border_width + 1.0, corner_length)
		ChamberState.STRUCK:
			TargetContour.draw_frame(self, r, col, border_width + 1.0)

	if _strike_flash > 0.005:
		var expand: float = (1.0 - _strike_flash) * 12.0
		var burst := Rect2(
			Vector2(-(frame_padding + expand), -(frame_padding + expand)),
			size + Vector2(frame_padding + expand, frame_padding + expand) * 2.0
		)
		var fcol := Color(struck_color.r, struck_color.g, struck_color.b, _strike_flash * 0.95)
		TargetContour.draw_frame(self, burst, fcol, border_width + 1.6)

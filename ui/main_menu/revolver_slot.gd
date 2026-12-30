# =============================================================================
# revolver_slot.gd
# ## RU: Поведение одной каморы барабана. RefCounted, узлом не является —
#        владеет им RevolverMenu.
# ## ENG: Behaviour of a single revolver chamber. RefCounted, not a node —
#         owned by RevolverMenu.
#
# Updates torn-ink child blot (`InkBlot`) cleanly on focus transitions and
# keeps visible chambers clickable (front fires hammer, side chambers turn).
# =============================================================================
extends RefCounted
class_name RevolverSlot

const FADE_ARC_DEG: float = 136.0
const SCALE_ARC_DEG: float = 95.0
const MIN_SCALE: float = 0.78
const MAX_SCALE: float = 1.00

const COLOR_ITEMS: PackedStringArray = [
	"font_color",
	"font_hover_color",
	"font_pressed_color",
	"font_focus_color",
	"font_disabled_color",
]

var button: RevolverSlotButton
var base_angle_deg: float

var _focused: bool = false


func _init(p_button: RevolverSlotButton, p_base_angle_deg: float) -> void:
	button = p_button
	base_angle_deg = p_base_angle_deg
	_apply_state(false)


func delta_to_front(rotation_deg: float) -> float:
	return absf(wrapf(base_angle_deg + rotation_deg, -180.0, 180.0))


func apply(center: Vector2, rotation_deg: float, radius: float) -> void:
	var current: float = base_angle_deg + rotation_deg
	var rad: float = deg_to_rad(current)
	var delta: float = absf(wrapf(current, -180.0, 180.0))

	var visibility: float = clampf(1.0 - delta / FADE_ARC_DEG, 0.0, 1.0)
	var s: float = MIN_SCALE + (MAX_SCALE - MIN_SCALE) * clampf(1.0 - delta / SCALE_ARC_DEG, 0.0, 1.0)

	var half: Vector2 = button.size * 0.5
	button.pivot_offset = half
	button.position = center + Vector2(-cos(rad), -sin(rad)) * radius - half
	button.scale = Vector2(s, s)
	button.modulate.a = visibility
	button.visible = visibility > 0.001
	button.z_index = int(1000.0 - delta)

	var clickable: bool = visibility > 0.25
	button.disabled = not clickable
	button.mouse_filter = Control.MOUSE_FILTER_PASS if clickable else Control.MOUSE_FILTER_IGNORE


func set_focused(value: bool) -> void:
	if _focused == value:
		return
	_apply_state(value)


func is_focused() -> bool:
	return _focused


func _apply_state(value: bool) -> void:
	_focused = value

	var font_choice: Font = UiTheme.font_display() if value else UiTheme.font_mono()
	if font_choice != null:
		button.add_theme_font_override(&"font", font_choice)
	button.add_theme_font_size_override(
		"font_size", button.front_font_size if value else button.idle_font_size
	)
	var c: Color = button.front_color if value else button.idle_color
	var hover_c: Color = button.armed_color if value else Color(0.94, 0.89, 0.78, 0.88)
	for item in COLOR_ITEMS:
		button.add_theme_color_override(item, hover_c if item == "font_hover_color" else c)

	button.focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.reset_size()

	var blot := button.get_node_or_null("InkBlot") as ColorRect
	if blot != null and blot.material is ShaderMaterial:
		var mat := blot.material as ShaderMaterial
		mat.set_shader_parameter(&"progress", 1.0 if value else 0.72)
		blot.modulate.a = 1.0 if value else 0.58

	button.set_chamber_state(
		RevolverSlotButton.ChamberState.READY if value else RevolverSlotButton.ChamberState.IDLE
	)

	if value and button.is_inside_tree():
		button.grab_focus()

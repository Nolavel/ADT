# =============================================================================
# ui_theme.gd — UiTheme: shared Noir Comic + Tactical palette, fonts & styles.
#
# Static helper class (no autoload, no node). Unifies HUD, Pause Hub,
# Settings, and Main Menu around docs/visual_language.md and the BlackRock /
# SpecialElite / Stencil / Averia font pairing.
#
# NOTE (assets/fonts/BlackRock/blackrock_font.md): BlackRock-Regular.ttf
# contains uppercase Latin (A-Z) ONLY — no digits, no '&', no Cyrillic.
# Use font_display() strictly for A-Z headers; use font_numeral() /
# font_mono() / font_body() for numbers, mixed UI copy, and localisation.
# =============================================================================
class_name UiTheme
extends RefCounted

const FONT_DISPLAY_PATH := "res://assets/fonts/BlackRock/BlackRock-Regular.ttf"
const FONT_MONO_PATH := "res://assets/fonts/Special_Elite/SpecialElite-Regular.ttf"
const FONT_NUMERAL_PATH := "res://assets/fonts/CGF_Locust_Resistance/cgf-locust-resistance.regular.ttf"
const FONT_BODY_PATH := "res://assets/fonts/Averia_Libre,IM_Fell_English_SC,Special_Elite/Averia_Libre/AveriaLibre-Regular.ttf"
const FONT_BODY_BOLD_PATH := "res://assets/fonts/Averia_Libre,IM_Fell_English_SC,Special_Elite/Averia_Libre/AveriaLibre-Bold.ttf"

const INK_BG := Color(0.039, 0.051, 0.067, 0.88)
const INK_PANEL := Color(0.043, 0.055, 0.071, 0.94)
const INK_ROW := Color(1.0, 1.0, 1.0, 0.025)
const INK_EDGE := Color(0.910, 0.929, 0.949, 0.24)
const INK_EDGE_SOFT := Color(0.910, 0.929, 0.949, 0.14)

const AMBER := Color(0.929, 0.675, 0.271, 1.0)
const AMBER_DIM := Color(0.929, 0.675, 0.271, 0.14)
const CRIMSON := Color(0.682, 0.102, 0.078, 1.0)
const CRIMSON_SOFT := Color(0.941, 0.541, 0.518, 1.0)
const CYAN := Color(0.494, 0.890, 0.949, 1.0)

const TEXT_PRIMARY := Color(0.949, 0.957, 0.969, 1.0)
const TEXT_CREAM := Color(0.902, 0.863, 0.776, 1.0)
const TEXT_MUTED := Color(0.910, 0.929, 0.949, 0.56)

static var _fonts_loaded: bool = false
static var _display_font: Font = null
static var _mono_font: Font = null
static var _numeral_font: Font = null
static var _body_font: Font = null
static var _body_bold_font: Font = null


static func _ensure_fonts() -> void:
	if _fonts_loaded:
		return
	_fonts_loaded = true
	_display_font = load(FONT_DISPLAY_PATH) as Font
	_mono_font = load(FONT_MONO_PATH) as Font
	_numeral_font = load(FONT_NUMERAL_PATH) as Font
	_body_font = load(FONT_BODY_PATH) as Font
	_body_bold_font = load(FONT_BODY_BOLD_PATH) as Font


static func font_display() -> Font:
	_ensure_fonts()
	return _display_font


static func font_mono() -> Font:
	_ensure_fonts()
	return _mono_font


static func font_numeral() -> Font:
	_ensure_fonts()
	return _numeral_font


static func font_body() -> Font:
	_ensure_fonts()
	return _body_font


static func font_body_bold() -> Font:
	_ensure_fonts()
	return _body_bold_font


static func make_panel_style(
		bg_color: Color = INK_PANEL,
		border_color: Color = INK_EDGE,
		border_width: int = 2,
		pad_x: int = 16,
		pad_y: int = 14
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.content_margin_left = float(pad_x)
	box.content_margin_right = float(pad_x)
	box.content_margin_top = float(pad_y)
	box.content_margin_bottom = float(pad_y)
	return box


static func make_left_spine_style(
		bg_color: Color = INK_BG,
		spine_color: Color = AMBER,
		spine_width: int = 3,
		border_color: Color = INK_EDGE
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(1)
	box.border_width_left = spine_width
	if spine_width > 0:
		box.border_color = border_color
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	if spine_color != border_color and spine_width >= 2:
		# StyleBoxFlat has one border_color; caller may layer a spine ColorRect for distinct hue.
		pass
	return box


static func style_button(
		btn: Button,
		accent: Color = AMBER,
		font: Font = null,
		font_size: int = 14,
		bg: Color = INK_PANEL
) -> void:
	if btn == null:
		return
	var chosen_font: Font = font if font != null else font_mono()
	if chosen_font != null:
		btn.add_theme_font_override(&"font", chosen_font)
	btn.add_theme_font_size_override(&"font_size", font_size)

	var normal := make_panel_style(bg, Color(TEXT_PRIMARY.r, TEXT_PRIMARY.g, TEXT_PRIMARY.b, 0.35), 1, 14, 8)
	var hover := make_panel_style(Color(accent.r, accent.g, accent.b, 0.14), accent, 2, 14, 8)
	var pressed := make_panel_style(Color(accent.r, accent.g, accent.b, 0.28), accent, 2, 14, 8)
	var focus := make_panel_style(Color(accent.r, accent.g, accent.b, 0.10), CYAN, 2, 14, 8)
	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", focus)
	btn.add_theme_color_override(&"font_color", TEXT_PRIMARY)
	btn.add_theme_color_override(&"font_hover_color", accent)
	btn.add_theme_color_override(&"font_pressed_color", accent)
	btn.add_theme_color_override(&"font_focus_color", CYAN)


static func apply_label_style(
		label: Label,
		font: Font,
		size: int,
		color: Color = TEXT_PRIMARY
) -> void:
	if label == null:
		return
	if font != null:
		label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)

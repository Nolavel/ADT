# =============================================================================
# volume_rows.gd — VolumeRows: how loud the player wants it, a line for each part.
#
# The parts and what they are worth are SoundSystems' business, and it is the one that
# keeps them. A line only says where it stands. Shares exact paper/brass palette
# and column grid with setting.gd so every tab reads as one hand-inked sheet.
# =============================================================================
extends VBoxContainer
class_name VolumeRows

signal hint_requested(hint_text: String)

const TITLES: Dictionary[SoundSystems.Part, String] = {
	SoundSystems.Part.ALL: "EVERYTHING",
	SoundSystems.Part.CITY: "THE CITY",
	SoundSystems.Part.OWN: "CLOSE BY",
}
const HINTS: Dictionary[SoundSystems.Part, String] = {
	SoundSystems.Part.ALL: "Master gain across the whole mix — saved immediately.",
	SoundSystems.Part.CITY: "Distant traffic, strata wind, rails, and crowd murmur.",
	SoundSystems.Part.OWN: "Footsteps, holster steel, shots, and close voices.",
}
const LABEL_WIDTH: float = 168.0
const SLIDER_WIDTH: float = 250.0
const VALUE_WIDTH: float = 56.0
const LINE: Color = Color(0.78, 0.73, 0.63, 0.28)
const FULL: Color = Color(0.86, 0.72, 0.42, 1.0)
const BRIGHT: Color = Color(0.97, 0.87, 0.62, 1.0)
const TEXT: Color = Color(0.94, 0.89, 0.78, 0.92)
const MUTED: Color = Color(0.78, 0.73, 0.63, 0.56)


var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _btn_written: Button = null
var _btn_said: Button = null


func _ready() -> void:
	add_theme_constant_override(&"separation", 24)
	for part: SoundSystems.Part in TITLES:
		_add_row(part)
	_add_subtitles()


func refresh_from_settings() -> void:
	for part: SoundSystems.Part in _sliders:
		var slider: HSlider = _sliders[part] as HSlider
		var number: Label = _value_labels[part] as Label
		var value: float = SoundSystems.get_volume(part)
		if slider != null:
			slider.set_value_no_signal(value)
		if number != null:
			number.text = "%d%%" % roundi(value * 100.0)
	_refresh_subtitles_choice(SoundSystems.has_subtitles)


func _add_row(part: SoundSystems.Part) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	var title := _make_label(TITLES[part], LABEL_WIDTH, HORIZONTAL_ALIGNMENT_RIGHT, TEXT, UiTheme.font_mono(), 15)
	var number := _make_label("", VALUE_WIDTH, HORIZONTAL_ALIGNMENT_LEFT, FULL, UiTheme.font_body_bold(), 16)
	var slider := make_ink_slider(0.0, 1.0, 0.05, SoundSystems.get_volume(part), SLIDER_WIDTH)
	_sliders[part] = slider
	_value_labels[part] = number
	var show_it := func(value: float) -> void: number.text = "%d%%" % roundi(value * 100.0)
	show_it.call(slider.value)
	var hint_text: String = HINTS[part]
	slider.value_changed.connect(func(value: float) -> void:
		SoundSystems.set_volume(part, value)
		SoundSystems.play(&"menu_tick")
		show_it.call(value)
		hint_requested.emit(hint_text))
	slider.mouse_entered.connect(func() -> void: hint_requested.emit(hint_text))
	row.mouse_entered.connect(func() -> void: hint_requested.emit(hint_text))
	for piece: Control in [title, slider, number]:
		row.add_child(piece)
	add_child(row)


func _add_subtitles() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	var hint_text := "Floating voice captions in the street — toggles live."
	var choice_box := HBoxContainer.new()
	choice_box.add_theme_constant_override(&"separation", 20)
	choice_box.custom_minimum_size.x = SLIDER_WIDTH + VALUE_WIDTH + 20.0

	_btn_written = make_flat_choice("WRITTEN")
	_btn_said = make_flat_choice("ONLY SAID")
	_refresh_subtitles_choice(SoundSystems.has_subtitles)

	_btn_written.pressed.connect(func() -> void:
		SoundSystems.has_subtitles = true
		SoundSystems.play(&"menu_tick")
		_refresh_subtitles_choice(true)
		hint_requested.emit(hint_text))
	_btn_said.pressed.connect(func() -> void:
		SoundSystems.has_subtitles = false
		SoundSystems.play(&"menu_tick")
		_refresh_subtitles_choice(false)
		hint_requested.emit(hint_text))
	for ctrl: Control in [row, _btn_written, _btn_said]:
		ctrl.mouse_entered.connect(func() -> void: hint_requested.emit(hint_text))

	choice_box.add_child(_btn_written)
	choice_box.add_child(_btn_said)
	row.add_child(_make_label("VOICES", LABEL_WIDTH, HORIZONTAL_ALIGNMENT_RIGHT, TEXT, UiTheme.font_mono(), 15))
	row.add_child(choice_box)
	add_child(row)


func _refresh_subtitles_choice(is_on: bool) -> void:
	if _btn_written != null:
		style_flat_choice(_btn_written, is_on)
	if _btn_said != null:
		style_flat_choice(_btn_said, not is_on)


static func make_ink_slider(min_v: float, max_v: float, step_v: float, value_v: float, width: float = SLIDER_WIDTH) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = value_v
	slider.custom_minimum_size = Vector2(width, 26.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.add_theme_stylebox_override(&"slider", _make_line(LINE))
	slider.add_theme_stylebox_override(&"grabber_area", _make_line(FULL))
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _make_line(BRIGHT))
	slider.add_theme_icon_override(&"grabber", _make_grabber(FULL))
	slider.add_theme_icon_override(&"grabber_highlight", _make_grabber(BRIGHT))
	return slider


static func make_flat_choice(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.flat = false
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mono: Font = UiTheme.font_mono()
	if mono != null:
		btn.add_theme_font_override(&"font", mono)
	btn.add_theme_font_size_override(&"font_size", 14)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			SoundSystems.play(&"menu_tick"))
	return btn


static func style_flat_choice(btn: Button, active: bool) -> void:
	btn.flat = false
	var normal_col: Color = BRIGHT if active else Color(0.84, 0.79, 0.69, 0.68)
	var hover_col: Color = BRIGHT if active else TEXT
	btn.add_theme_color_override(&"font_color", normal_col)
	btn.add_theme_color_override(&"font_hover_color", hover_col)
	btn.add_theme_color_override(&"font_pressed_color", BRIGHT)
	btn.add_theme_color_override(&"font_focus_color", normal_col)

	var sb_normal := StyleBoxFlat.new()
	sb_normal.bg_color = Color(0.86, 0.72, 0.42, 0.15) if active else Color(0.94, 0.89, 0.78, 0.035)
	sb_normal.border_width_left = 2 if active else 0
	sb_normal.border_width_bottom = 2 if active else 1
	sb_normal.border_color = BRIGHT if active else Color(0.94, 0.89, 0.78, 0.12)
	sb_normal.content_margin_left = 8.0
	sb_normal.content_margin_right = 8.0
	sb_normal.content_margin_top = 3.0
	sb_normal.content_margin_bottom = 4.0

	var sb_hover := StyleBoxFlat.new()
	sb_hover.bg_color = Color(0.86, 0.72, 0.42, 0.24) if active else Color(0.86, 0.72, 0.42, 0.12)
	sb_hover.border_width_left = 2
	sb_hover.border_width_bottom = 2
	sb_hover.border_color = BRIGHT if active else FULL
	sb_hover.content_margin_left = 8.0
	sb_hover.content_margin_right = 8.0
	sb_hover.content_margin_top = 3.0
	sb_hover.content_margin_bottom = 4.0

	var sb_pressed := StyleBoxFlat.new()
	sb_pressed.bg_color = Color(0.97, 0.87, 0.62, 0.28)
	sb_pressed.border_width_left = 3
	sb_pressed.border_width_bottom = 2
	sb_pressed.border_color = BRIGHT
	sb_pressed.content_margin_left = 8.0
	sb_pressed.content_margin_right = 8.0
	sb_pressed.content_margin_top = 3.0
	sb_pressed.content_margin_bottom = 4.0

	btn.add_theme_stylebox_override(&"normal", sb_normal)
	btn.add_theme_stylebox_override(&"hover", sb_hover)
	btn.add_theme_stylebox_override(&"pressed", sb_pressed)
	btn.add_theme_stylebox_override(&"focus", sb_normal)


static func _make_label(text: String, width: float, side: HorizontalAlignment, color: Color, font: Font, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.horizontal_alignment = side
	UiTheme.apply_label_style(label, font, size, color)
	return label


static func _make_line(color: Color) -> StyleBoxFlat:
	var line := StyleBoxFlat.new()
	line.bg_color = color
	line.content_margin_top = 1.5
	line.content_margin_bottom = 1.5
	return line


static func _make_grabber(color: Color) -> ImageTexture:
	var image := Image.create_empty(5, 18, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)

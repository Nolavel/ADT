# =============================================================================
# volume_rows.gd — VolumeRows: how loud the player wants it, a line for each part.
#
# The parts and what they are worth are SoundSystems' business, and it is the one that
# keeps them. A line only says where it stands.
# =============================================================================
extends VBoxContainer
class_name VolumeRows

const TITLES: Dictionary[SoundSystems.Part, String] = {
	SoundSystems.Part.ALL: "EVERYTHING",
	SoundSystems.Part.CITY: "THE CITY",
	SoundSystems.Part.OWN: "CLOSE BY",
}
const LINE: Color = Color("4a545e")
const FULL: Color = Color("edac45")
const TEXT: Color = Color("c7baa1")


func _ready() -> void:
	for part: SoundSystems.Part in TITLES:
		_add_row(part)
	_add_subtitles()


func _add_row(part: SoundSystems.Part) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 22)
	var title := _make_label(TITLES[part], 150.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var number := _make_label("", 44.0, HORIZONTAL_ALIGNMENT_LEFT)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(300.0, 28.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.add_theme_stylebox_override(&"slider", _make_line(LINE))
	slider.add_theme_stylebox_override(&"grabber_area", _make_line(FULL))
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _make_line(FULL))
	for icon: StringName in [&"grabber", &"grabber_highlight"]:
		slider.add_theme_icon_override(icon, _make_grabber(FULL if icon == &"grabber" else TEXT))
	var show_it := func(value: float) -> void: number.text = "%d" % roundi(value * 100.0)
	slider.value = SoundSystems.get_volume(part)
	show_it.call(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
			SoundSystems.set_volume(part, value)
			SoundSystems.play(&"menu_tick")
			show_it.call(value))
	for piece: Control in [title, slider, number]:
		row.add_child(piece)
	add_child(row)


func _add_subtitles() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 22)
	var switch := Button.new()
	switch.flat = true
	switch.toggle_mode = true
	switch.alignment = HORIZONTAL_ALIGNMENT_LEFT
	switch.custom_minimum_size.x = 300.0
	switch.button_pressed = SoundSystems.has_subtitles
	var mono: Font = UiTheme.font_mono()
	if mono != null:
		switch.add_theme_font_override(&"font", mono)
	switch.add_theme_font_size_override(&"font_size", 13)
	var show_it := func(is_on: bool) -> void:
		switch.text = "WRITTEN" if is_on else "ONLY SAID"
		for state: StringName in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
			switch.add_theme_color_override(state, FULL if is_on else TEXT)
	show_it.call(switch.button_pressed)
	switch.toggled.connect(func(is_on: bool) -> void:
			SoundSystems.has_subtitles = is_on
			SoundSystems.play(&"menu_tick")
			show_it.call(is_on))
	row.add_child(_make_label("VOICES", 150.0, HORIZONTAL_ALIGNMENT_RIGHT))
	row.add_child(switch)
	add_child(row)


func _make_label(text: String, width: float, side: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.horizontal_alignment = side
	UiTheme.apply_label_style(label, UiTheme.font_mono(), 12, TEXT)
	return label


func _make_line(color: Color) -> StyleBoxFlat:
	var line := StyleBoxFlat.new()
	line.bg_color = color
	line.content_margin_top = 1.5
	line.content_margin_bottom = 1.5
	return line


func _make_grabber(color: Color) -> ImageTexture:
	var image := Image.create_empty(6, 20, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)

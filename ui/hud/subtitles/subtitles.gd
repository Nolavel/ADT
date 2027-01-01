# =============================================================================
# subtitles.gd — Subtitles: what is being said, written, with whose words they are.
#
# SoundSystems tells when somebody near enough to be made out begins a line. Two of them
# stand at once, the newer one lower. The settings can do without them.
# =============================================================================
extends VBoxContainer
class_name Subtitles

const MOST: int = 2
## A line stays so much longer than it sounds, seconds.
const LINGERS: float = 0.9
const FADE: float = 0.35
const NAME: Color = Color("edac45")
const TEXT: Color = Color("e6dcc6")
const FONT_SIZE: int = 25


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 8)
	SoundSystems.line_begun.connect(_on_line_begun)
	SoundSystems.subtitles_changed.connect(_on_subtitles_changed)


func _on_subtitles_changed(enabled: bool) -> void:
	if enabled:
		return
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func _on_line_begun(line: VoiceLine, seconds: float) -> void:
	if not SoundSystems.has_subtitles:
		return
	while get_child_count() >= MOST:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var row := RichTextLabel.new()
	row.bbcode_enabled = true
	row.fit_content = true
	row.scroll_active = false
	row.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var body_font: Font = UiTheme.font_body_bold()
	if body_font != null:
		row.add_theme_font_override(&"normal_font", body_font)
	row.add_theme_font_size_override(&"normal_font_size", 21)
	row.add_theme_color_override(&"default_color", TEXT)
	row.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.90))
	row.add_theme_constant_override(&"outline_size", 8)
	row.text = "[color=#%s]%s[/color]   %s" % [NAME.to_html(false), line.speaker, line.text]
	add_child(row)
	var end := row.create_tween()
	end.tween_interval(seconds + LINGERS)
	end.tween_property(row, "modulate:a", 0.0, FADE)
	end.tween_callback(row.queue_free)

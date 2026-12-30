# =============================================================================
# arrival.gd — Arrival: what one sees until the city stands.
#
# The name of the game and a line that grows. Behind it the 3D picture is switched off:
# blocks are put up one in a frame (StreamingSystems), and a frame nobody sees need not cost
# what the whole city costs. Once those round the player stand it is switched on again, drawn
# twice while the curtain still hangs, since the first pictures take longest, and then it goes.
#
# Not for tools that run the game by a script, nor when it is filmed or has no window: they
# want the city, not the curtain.
# =============================================================================
extends CanvasLayer
class_name Arrival

const INK: Color = Color(0.039, 0.051, 0.067)
const TITLE: String = "VERTICAL TRESPASS"
const LINE_WIDTH: float = 420.0
const FADE: float = 0.6
## Pictures drawn behind the curtain before it goes.
const UNSEEN: int = 2
## Whatever goes wrong with a block, nobody waits longer than this, seconds.
const LONGEST: float = 40.0

var _sheet: ColorRect
var _line: ColorRect
var _most: int = 0
var _drawn: int = -1
var _since: int = 0


static func is_wanted(tree: SceneTree) -> bool:
	return DisplayServer.get_name() != "headless" and tree.get_script() == null and not OS.has_feature("movie")


func _ready() -> void:
	name = "Arrival"
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_since = Time.get_ticks_msec()
	get_viewport().disable_3d = true
	_sheet = ColorRect.new()
	_sheet.color = INK
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 18)
	middle.add_child(column)
	var title := Label.new()
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label_style(title, UiTheme.font_display(), 64, UiTheme.TEXT_CREAM)
	column.add_child(title)
	var groove := ColorRect.new()
	groove.color = UiTheme.AMBER_DIM
	groove.custom_minimum_size = Vector2(LINE_WIDTH, 2.0)
	groove.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(groove)
	_line = ColorRect.new()
	_line.color = UiTheme.AMBER
	_line.size = Vector2(0.0, 2.0)
	groove.add_child(_line)


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _process(delta: float) -> void:
	if _drawn >= 0:
		_drawn += 1
		if _drawn == UNSEEN + 1:
			_leave()
		return
	var waiting: int = StreamingSystems.get_waiting()
	if waiting > _most:
		_most = waiting
	## A little of it for all that has been done before the first block.
	var part := 0.15 if waiting < 0 or _most == 0 else lerpf(0.15, 1.0, 1.0 - float(waiting) / _most)
	_line.size.x = lerpf(_line.size.x, LINE_WIDTH * part, minf(8.0 * delta, 1.0))
	if waiting == 0 or Time.get_ticks_msec() - _since > LONGEST * 1000.0:
		_line.size.x = LINE_WIDTH
		get_viewport().disable_3d = false
		_drawn = 0


func _leave() -> void:
	print("[Arrival] The city stands %.1f s after the start" % (Time.get_ticks_msec() / 1000.0))
	var tween := create_tween()
	tween.tween_property(_sheet, ^"modulate:a", 0.0, FADE)
	tween.tween_callback(queue_free)

# =============================================================================
# needs_readout.gd — NeedsReadout: hunger and sleep, when they matter.
#
# Two small gauges under the health. They come up for a while when the body speaks up or
# when asked for (the status key), and stay for as long as it is giving way. The rest of
# the time they are not there (docs/core_loop.md §3).
#
# PlayerHUD binds it.
# =============================================================================
extends HBoxContainer
class_name NeedsReadout

const SHOWN_FOR: float = 6.0
const FADE: float = 0.5
const BAR: PackedScene = preload("res://ui/hud/status_bar/status_bar_widget.tscn")
## By NeedsComponent.Need and Band.
const WORDS: Array[Array] = [["FOOD", "HUNGRY", "STARVING"], ["SLEEP", "TIRED", "WORN OUT"]]
const QUIET: Color = Color(0.62, 0.62, 0.62, 0.95)
const LOUD: Array[Color] = [QUIET, Color(0.85, 0.72, 0.15, 0.95), Color(0.75, 0.13, 0.13, 0.95)]

var _needs: NeedsComponent = null
var _bars: Array[StatusBarWidget] = []
var _left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 10)
	visible = false
	for need in WORDS.size():
		var bar := BAR.instantiate() as StatusBarWidget
		bar.segment_width = 40.0
		bar.segment_height = 7.0
		bar.segment_gap = 3.0
		bar.frame_padding = 3.0
		bar.frame_line_width = 1.5
		bar.ecg_enabled = false
		bar.nominal_color = Color(0.62, 0.66, 0.68, 0.9)
		add_child(bar)
		_bars.append(bar)


func bind(player: Node3D) -> void:
	_needs = player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	if _needs == null:
		return
	_needs.band_changed.connect(func(_need: NeedsComponent.Need, _band: NeedsComponent.Band) -> void: open())
	_needs.ate.connect(open)
	InputSystems.status_pressed.connect(open)


func open() -> void:
	_left = SHOWN_FOR
	visible = true


func _process(delta: float) -> void:
	if _needs == null:
		return
	var is_failing := false
	for need in _bars.size():
		is_failing = is_failing or _needs.get_band(need) == NeedsComponent.Band.FAILING
	if is_failing:
		_left = maxf(_left, FADE)
		visible = true
	if not visible:
		return
	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	visible = _left > 0.0
	for need in _bars.size():
		var band := _needs.get_band(need)
		_bars[need].label_color = LOUD[band]
		_bars[need].set_ratio(_needs.get_ratio(need))
		_bars[need].set_labels(PackedStringArray([WORDS[need][band]]))

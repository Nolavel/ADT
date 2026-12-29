# =============================================================================
# ammo_indicator.gd — AmmoIndicator.
#
# The magazine, on the HUD, directly under the health row: how many rounds
# are in it, how many it holds, and how many are left behind it. Drawn as
# pips plus the numbers, because a magazine is a small discrete count and
# both readings are useful at different distances — the pips answer "am I
# nearly out" without being read, the numbers answer "how many exactly".
#
# The reserve is a number only, never pips: eighty pips is not a thing anyone
# reads, and the reserve is the figure you check between fights rather than
# during one.
#
# Not a StatusBarWidget instance, for the reason StanceIndicator already
# records for itself: that widget is a ratio gauge with thirds, a drain
# animation and threshold colours, all built for a continuous value like
# health. A ratio here would round 1-of-8 and 0-of-8 to nearly the same bar,
# and those are the two states that matter most.
#
# UNLIKE StanceIndicator this is NOT self-contained. Stance is on PlayerState,
# an autoload the widget can just read; the magazine is on WeaponComponent, a
# child of the player, so PlayerHUD resolves it and wires this in
# on_world_ready() — that node is the documented place where a component and
# a widget meet.
#
# Hidden whenever no magazine weapon is in the hands. Empty hands show
# nothing rather than a stale count from the last weapon held.
#
# Dependencies: none directly — PlayerHUD calls set_ammo()/clear().
# =============================================================================
class_name AmmoIndicator
extends Control

@export_group("Layout")
@export var badge_height: float = 27.0
@export var pip_width: float = 5.0
@export var pip_height: float = 14.0
@export var pip_spacing: float = 3.0
## Gap between the last pip and the "3 / 8" text.
@export var text_gap: float = 10.0

@export_group("Colours")
## A round still in the magazine.
@export var loaded_color: Color = Color(0.929, 0.675, 0.271, 0.95)
## A round already spent — drawn rather than omitted, so the row's width
## does not change as it empties and the eye has a total to compare against.
@export var spent_color: Color = Color(0.91, 0.93, 0.95, 0.16)
## The whole row once the magazine is empty. Reuses StatusBarWidget's own
## critical colour so "red" means the same thing everywhere in this HUD —
## the same reasoning StanceIndicator records for COMBAT.
@export var empty_color: Color = Color(0.68, 0.10, 0.08, 0.95)
@export var text_color: Color = Color(0.95, 0.96, 0.97, 0.98)
## The reserve figure, dimmer than the magazine's — it is the secondary
## reading, and giving both the same weight makes neither stand out.
@export var reserve_color: Color = Color(0.91, 0.93, 0.95, 0.56)
@export var font_size: int = 15
## Colour the row flashes when a reload is refused.
@export var refusal_color: Color = Color(0.90, 0.32, 0.18, 1.0)
## How long that flash takes to fade, seconds.
@export var refusal_flash_time: float = 0.45
## Colour of a pip that is being filled but is not loaded yet. Between spent
## and loaded on purpose: it says "on its way", which is neither.
@export var loading_color: Color = Color(0.55, 0.50, 0.28, 0.85)

var _rounds: int = 0
var _capacity: int = 0
var _reserve: int = 0
## 1 at the moment of a refused reload, easing to 0. Tints every pip.
var _refusal_flash: float = 0.0
var _refusal_tween: Tween = null
## 0..1 while a reload is running, negative when none is. See begin_reload().
var _loading: float = -1.0
var _loading_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_apply_minimum_size()


## Show a weapon's magazine. A capacity of zero is treated as "nothing to
## show" rather than an error: it is the same answer for a torch, for empty
## hands, and for a firearm that does not feed from a magazine.
func set_ammo(rounds: int, capacity: int, reserve: int) -> void:
	## The real number has arrived; the promise is spent.
	_clear_loading()
	if capacity <= 0:
		clear()
		return
	_rounds = clampi(rounds, 0, capacity)
	_capacity = capacity
	_reserve = maxi(reserve, 0)
	_apply_minimum_size()
	visible = true
	queue_redraw()


## A refused reload, made visible. Pressing R with a full magazine or an empty
## reserve used to do nothing at all and say nothing — no gesture, no sound,
## no message — which is indistinguishable from the key being broken. That is
## exactly how it was reported ("the weapon does not reload"), and the
## measurement said the reload path itself was fine.
##
## The refusal is drawn where the answer already is, rather than as a new
## widget: the row that shows the rounds flashes, so the eye lands on the
## number that explains the refusal.
## A reload has started and will finish in `fill_time` seconds: light the
## empty pips left to right over exactly that long, so the last one arrives as
## the rounds do.
##
## WHY THIS EXISTS. The refill lands 1.2 s into a 1.875 s gesture and nothing
## on screen moved before it — measured 2026-09-02, after "it only works if
## you press again during the animation". The press did work, every time; it
## just had no answer for a second, so the player pressed again and gave the
## second press the credit. This is that answer, and it is honest rather than
## flattering: the pips fill in a THIRD colour, not the loaded one, so a
## magazine that is filling never looks like a magazine that is full.
func begin_reload(fill_time: float) -> void:
	if _loading_tween != null and _loading_tween.is_valid():
		_loading_tween.kill()
	_loading = 0.0
	_loading_tween = create_tween()
	_loading_tween.tween_method(_set_loading, 0.0, 1.0, maxf(fill_time, 0.01))
	## Parks itself if the rounds never arrive — an interrupted reload leaves
	## the row honest instead of half-lit forever.
	_loading_tween.tween_callback(_clear_loading)
	queue_redraw()


func _set_loading(value: float) -> void:
	_loading = value
	queue_redraw()


func _clear_loading() -> void:
	if _loading_tween != null and _loading_tween.is_valid():
		_loading_tween.kill()
	_loading_tween = null
	_loading = -1.0
	queue_redraw()


func flash_refusal() -> void:
	_refusal_flash = 1.0
	if _refusal_tween != null and _refusal_tween.is_valid():
		_refusal_tween.kill()
	_refusal_tween = create_tween()
	_refusal_tween.tween_method(_set_refusal_flash, 1.0, 0.0, refusal_flash_time)


func _set_refusal_flash(value: float) -> void:
	_refusal_flash = value
	queue_redraw()


func clear() -> void:
	_clear_loading()
	_rounds = 0
	_capacity = 0
	_reserve = 0
	visible = false
	queue_redraw()


## Width follows the capacity — an eight-round magazine and a thirty-round
## one are not the same size on screen, and a VBoxContainer needs to be told
## so rather than discovering it in _draw().
func _apply_minimum_size() -> void:
	var pips_width: float = 0.0
	if _capacity > 0:
		pips_width = _capacity * pip_width + maxf(_capacity - 1, 0) * pip_spacing
	var text_width: float = 0.0
	var font: Font = UiTheme.font_body_bold()
	if font == null:
		font = get_theme_default_font()
	if font != null:
		text_width = font.get_string_size(
			_label_text() + _reserve_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
		).x
	custom_minimum_size = Vector2(pips_width + text_gap + text_width, badge_height)


func _label_text() -> String:
	return "%d / %d" % [_rounds, _capacity]


## Empty string for a weapon with no reserve at all — the separator would
## otherwise dangle after the magazine and read as a missing number.
func _reserve_text() -> String:
	if _reserve <= 0 and _capacity > 0 and _rounds >= _capacity:
		## Full magazine, nothing behind it: worth saying, since that is the
		## last magazine in the game for this weapon.
		return "  ·  0"
	if _reserve <= 0:
		return ""
	return "  ·  %d" % _reserve


func _draw() -> void:
	if _capacity <= 0:
		return

	var is_empty := _rounds <= 0
	var top := (badge_height - pip_height) * 0.5
	var x := 0.0
	## How far the fill animation has reached, counted from the first EMPTY
	## pip so the sweep starts where the magazine actually stops rather than
	## at the left edge.
	var to_fill: int = _capacity - _rounds
	var filling_upto: int = _rounds
	if _loading >= 0.0 and to_fill > 0:
		filling_upto = _rounds + int(ceil(_loading * to_fill))

	for i in _capacity:
		var filled := i < _rounds
		var fill := loaded_color if filled else spent_color
		if not filled and i < filling_upto:
			fill = loading_color
		if is_empty:
			## Every pip red, not just an absence of yellow ones: an empty
			## magazine is a state to notice, and "nothing lit" reads the
			## same as the widget having failed to update.
			fill = empty_color
		if _refusal_flash > 0.0:
			fill = fill.lerp(refusal_color, _refusal_flash)
		draw_rect(Rect2(Vector2(x, top), Vector2(pip_width, pip_height)), fill, true)
		x += pip_width + pip_spacing

	var font: Font = UiTheme.font_body_bold()
	if font == null:
		font = get_theme_default_font()
	if font == null:
		return
	var baseline := (badge_height + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	var text_x := x - pip_spacing + text_gap
	var magazine_text := _label_text()
	draw_string(
		font,
		Vector2(text_x, baseline),
		magazine_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		empty_color if is_empty else text_color
	)

	var reserve_text := _reserve_text()
	if reserve_text == "":
		return
	## Drawn as a second string rather than one concatenated label so the two
	## numbers can carry different colours — the reserve is the quieter of
	## the two until it reaches zero, and then it is the loudest thing here.
	text_x += font.get_string_size(
		magazine_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
	).x
	draw_string(
		font,
		Vector2(text_x, baseline),
		reserve_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		empty_color if _reserve <= 0 else reserve_color
	)

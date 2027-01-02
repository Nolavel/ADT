# =============================================================================
# purse_readout.gd — PurseReadout: what one has, when it matters.
#
# The tokens on the eye and the coupons in the pocket, for a few seconds after either
# changed or when asked for (the status key). It never stands there for good: the body
# speaks up at a threshold, not all the time (docs/core_loop.md §3). What the city
# holds against one is not on it, that one learns at the gate.
#
# PlayerHUD binds it.
# =============================================================================
extends Control
class_name PurseReadout

const SHOWN_FOR: float = 5.0
const FADE: float = 0.5
const HEIGHT: float = 22.0
const FONT_SIZE: int = 13
const PLATE: Color = Color(0.0, 0.0, 0.0, 0.0)
const BONE: Color = Color(0.94, 0.89, 0.78, 0.94)
const ALERT: Color = Color(0.96, 0.36, 0.28, 1.0)
const EYE_CALM: Color = Color(0.75, 0.86, 0.82, 0.92)

var _player: Node3D = null
var _records: IrisRecords = null
var _inventory: InventoryComponent = null
var _left: float = 0.0
## What came or went since it was last put away.
var _credit_by: int = 0
var _coupons_by: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(260.0, HEIGHT)
	visible = false


func bind(player: Node3D) -> void:
	_player = player
	_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	_inventory = player.get_node_or_null(^"InventoryComponent") as InventoryComponent
	if _records != null:
		_records.credit_changed.connect(func(identity: StringName, _credit: int, by: int) -> void:
			if identity == _player.get_actor_id():
				_credit_by += by
				open())
		_records.refused.connect(func(identity: StringName) -> void:
			if identity == _player.get_actor_id():
				open())
		_records.eyes_changed.connect(func(identity: StringName) -> void:
			if identity == _player.get_actor_id():
				open())
	if _inventory != null:
		_inventory.item_added.connect(_on_item.bind(1))
		_inventory.item_removed.connect(_on_item.bind(-1))
	InputSystems.status_pressed.connect(open)


func open() -> void:
	_left = SHOWN_FOR
	visible = true
	queue_redraw()


func _on_item(item: ItemResource, _total: int, by: int) -> void:
	if item.id == FareGates.COUPON:
		_coupons_by += by
		open()


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	if _left <= 0.0:
		visible = false
		_credit_by = 0
		_coupons_by = 0


func _draw() -> void:
	if _records == null or _player == null:
		return
	var who: StringName = _player.get_actor_id()
	var middle := HEIGHT * 0.5
	var credit := _records.get_credit(who)
	var is_shut := _records.knows_it_is_shut(who)
	var coupons := _inventory.get_count(FareGates.COUPON) if _inventory != null else 0
	var eye_col := ALERT if is_shut else EYE_CALM
	## An eye (crossed out if shut), and a slip of card with a line of print on it.
	var lids := PackedVector2Array()
	for i in 17:
		var turn := TAU * i / 16.0
		lids.append(Vector2(11.0 + cos(turn) * 9.5, middle + sin(turn) * 4.8 * absf(sin(turn))))
	draw_polyline(lids, eye_col, 1.5, true)
	draw_circle(Vector2(11.0, middle), 2.4, eye_col)
	if is_shut:
		draw_line(Vector2(3.0, middle + 5.0), Vector2(19.0, middle - 5.0), eye_col, 1.6, true)
	var x := _write_eye(28.0, credit, _credit_by, is_shut)
	draw_rect(Rect2(x + 16.0, middle - 5.0, 16.0, 10.0), IrisAccess.BRASS, false, 1.5)
	draw_line(Vector2(x + 19.5, middle - 1.0), Vector2(x + 28.5, middle - 1.0), IrisAccess.BRASS, 1.5)
	_write(x + 38.0, coupons, _coupons_by, BONE)


func _font() -> Font:
	var mono := UiTheme.font_mono()
	return mono if mono != null else get_theme_default_font()


func _write_eye(x: float, count: int, by: int, is_shut: bool) -> float:
	if not is_shut:
		return _write(x, count, by, BONE)
	var font := _font()
	var baseline := HEIGHT * 0.5 + FONT_SIZE * 0.36
	var text := "%d FROZEN" % count
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, ALERT)
	return x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x


## A number and how it changed. Returns where the writing ends.
func _write(x: float, count: int, by: int, color: Color) -> float:
	var font := _font()
	var baseline := HEIGHT * 0.5 + FONT_SIZE * 0.36
	var text := str(count)
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)
	x += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	if by == 0:
		return x
	text = "  %+d" % by
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE,
			IrisAccess.GOOD if by > 0 else IrisAccess.BAD)
	return x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x

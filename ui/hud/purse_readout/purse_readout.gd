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

const SHOWN_FOR: float = 4.5
const FADE: float = 0.5
const HEIGHT: float = 24.0
const FONT_SIZE: int = 15
const PLATE: Color = Color(0.0, 0.0, 0.0, 0.0)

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
	_records.credit_changed.connect(func(identity: StringName, _credit: int, by: int) -> void:
		if identity == _player.get_actor_id():
			_credit_by += by
			open())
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
	if _records == null:
		return
	var middle := HEIGHT * 0.5
	var credit := _records.get_credit(_player.get_actor_id())
	var coupons := _inventory.get_count(FareGates.COUPON)
	var wide := 84.0 + _measure(credit, _credit_by) + _measure(coupons, _coupons_by)
	draw_rect(Rect2(0.0, 0.0, wide, HEIGHT), PLATE)
	## An eye, and a slip of card with a line of print on it.
	var lids := PackedVector2Array()
	for i in 17:
		var turn := TAU * i / 16.0
		lids.append(Vector2(13.0 + cos(turn) * 11.0, middle + sin(turn) * 5.5 * absf(sin(turn))))
	draw_polyline(lids, IrisAccess.EYE, 1.6, true)
	draw_circle(Vector2(13.0, middle), 2.8, IrisAccess.EYE)
	var x := _write(32.0, credit, _credit_by)
	draw_rect(Rect2(x + 17.0, middle - 6.0, 19.0, 12.0), IrisAccess.BRASS, false, 1.8)
	draw_line(Vector2(x + 21.0, middle - 1.5), Vector2(x + 32.0, middle - 1.5), IrisAccess.BRASS, 1.8)
	_write(x + 42.0, coupons, _coupons_by)


func _measure(count: int, by: int) -> float:
	var text := str(count) + ("  %+d" % by if by != 0 else "")
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x


## A number and how it changed. Returns where the writing ends.
func _write(x: float, count: int, by: int) -> float:
	var font := get_theme_default_font()
	var baseline := HEIGHT * 0.5 + FONT_SIZE * 0.36
	var text := str(count)
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color(0.92, 0.92, 0.92))
	x += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	if by == 0:
		return x
	text = "  %+d" % by
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE,
			IrisAccess.GOOD if by > 0 else IrisAccess.BAD)
	return x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x

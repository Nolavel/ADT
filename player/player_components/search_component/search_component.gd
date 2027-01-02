# =============================================================================
# search_component.gd — SearchComponent: going through the pockets of whoever lies there.
#
# Beside somebody who is down, F is held until their pocket is empty. They are back on
# their feet a few seconds after a fall unless they are dead, so one has to be quick.
# Nobody hears it, but whoever sees it has seen a theft (Incident.Kind.THEFT).
#
# Coupons go into the inventory like any other thing. The credit on their eye stays
# where it is: it is not in the pocket (docs/architecture/money.md).
# =============================================================================
extends Node
class_name SearchComponent

const COUPON: ItemResource = preload("res://data/items/coupon.tres")
const HOLD: float = 0.9
const REACH: float = 1.7
const LOOK_TICKS: int = 6

var _player: CharacterBody3D
var _body: NPCBase = null
var _spot := HoldSpot.new()


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_spot.name = "Pocket"
	_spot.reach = REACH
	_spot.hold_time = HOLD
	_spot.align_face_only = true
	_spot.align_radius = 0.72
	_spot.is_wanted = func() -> bool: return _can_be_searched(_body)
	_spot.begun.connect(func(player: CharacterBody3D) -> void: player.play_pickup_gesture(_spot.global_position))
	_spot.used.connect(_on_searched)
	add_child(_spot)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % LOOK_TICKS != 0:
		return
	if not _can_be_searched(_body) or _get_distance(_body) > REACH:
		_body = _find_somebody()
	if _body != null:
		_spot.global_position = _body.global_position
	(_player.get_node(^"ClothesComponent") as ClothesComponent).set_body(_body if _body != null else _find_somebody(true))


## `or_searched`: whoever lies there, with nothing in their pocket any more.
func _find_somebody(or_searched: bool = false) -> NPCBase:
	var best: NPCBase = null
	var nearest := REACH
	for node in get_tree().get_nodes_in_group(Carriage.PASSENGERS):
		var body := node as NPCBase
		if (_can_be_searched(body) or or_searched and is_instance_valid(body) and body.is_knocked_down()) and _get_distance(body) < nearest:
			nearest = _get_distance(body)
			best = body
	return best


func _can_be_searched(body: NPCBase) -> bool:
	return is_instance_valid(body) and body.is_knocked_down() and (body.has_unsearched_pocket() or _get_buyer().has_it(body))


func _get_buyer() -> PledgeBuyer:
	return (_player.get_node(^"PledgesComponent") as PledgesComponent).buyer


func _get_distance(body: NPCBase) -> float:
	return body.global_position.distance_to(_player.global_position)


func _on_searched(player: CharacterBody3D) -> void:
	if not _can_be_searched(_body):
		return
	var is_his := _get_buyer().has_it(_body)
	var inventory := player.get_node(^"InventoryComponent") as InventoryComponent
	var found := _body.empty_pocket() if _body.has_unsearched_pocket() else 0
	for i in found:
		inventory.try_add(COUPON)
	found += (get_tree().get_first_node_in_group(Tips.GROUP) as Tips).go_through(_body, found)
	if is_his:
		_get_buyer().take_back()
	player.finish_search(_body.global_position, found + int(is_his))

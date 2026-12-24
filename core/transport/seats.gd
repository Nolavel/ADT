# =============================================================================
# seats.gd — Seats: places to sit, and who sits on them.
#
# One node for a whole room of them: the benches of a car, of a platform, the
# seat of a driver. It moves with what it is a child of, and whoever sits moves
# with it (Sitting).
# =============================================================================
extends Node3D
class_name Seats

const GROUP: StringName = &"seats"
signal taken(place: int, body: CharacterBody3D)
signal left(place: int, body: CharacterBody3D)

## Origin on the seat itself, -Z is where one looks.
var places: Array[Transform3D] = []
## Height of a seat over the floor.
var height: float = 0.46
## Whoever sits here has something to drive with. One gets in from any side.
var has_controls: bool = false
## Where one stands before sitting down and after getting up, from the seat.
var beside: Vector3 = Vector3(0.0, 0.0, -0.55)
var reach: float = 0.75

var _sitters: Dictionary[int, int] = {}
var _bounds: AABB


func _init(at: Array[Transform3D] = []) -> void:
	name = "Seats"
	places = at


func _ready() -> void:
	add_to_group(GROUP)
	if not places.is_empty():
		_bounds = AABB(places[0].origin, Vector3.ZERO)
		for at in places:
			_bounds = _bounds.expand(at.origin)


func get_place(place: int) -> Transform3D:
	return global_transform * places[place]


## Where one stands before sitting down and after getting up, at floor level.
func get_front(place: int) -> Vector3:
	var at := places[place]
	return global_transform * (at * beside - Vector3.UP * height)


## Too far away to look at every seat.
func is_far_from(point: Vector3) -> bool:
	return places.is_empty() or _bounds.grow(2.5).has_point(
			global_transform.affine_inverse() * point) == false


func is_free(place: int) -> bool:
	return get_sitter(place) == null


func get_sitter(place: int) -> CharacterBody3D:
	var id: int = _sitters.get(place, 0)
	return instance_from_id(id) as CharacterBody3D if id != 0 and is_instance_id_valid(id) else null


## The free seat one stands in front of and looks at, or -1.
func find(point: Vector3, look: Vector3) -> int:
	var best := -1
	var nearest := reach
	for place in places.size():
		var front := get_place(place).origin - Vector3.UP * height if has_controls else get_front(place)
		if absf(front.y - point.y) > 0.7:
			continue
		var distance := Vector2(front.x - point.x, front.z - point.z).length()
		if distance >= nearest:
			continue
		var to_seat := get_place(place).origin - point
		to_seat.y = 0.0
		if (has_controls or to_seat.normalized().dot(look) > 0.35) and is_free(place):
			nearest = distance
			best = place
	return best


func take(place: int, body: CharacterBody3D) -> bool:
	if not is_free(place):
		return false
	_sitters[place] = body.get_instance_id()
	taken.emit(place, body)
	return true


func leave(place: int, body: CharacterBody3D) -> void:
	if get_sitter(place) == body:
		_sitters.erase(place)
		left.emit(place, body)

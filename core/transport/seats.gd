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
## Where else one can get out when something stands beside it. INF for nowhere.
var other_side: Vector3 = Vector3.INF
var reach: float = 0.75
## Nobody gets up while whatever drives them says so: too fast, or in the air.
var is_locked: bool = false
## What the prompt says before one of them. Empty: a seat like any other.
var caption: String = ""
## People lean with the seat: in a car, not on a bench.
var leans: bool = false
## The view from outside for whoever has the controls: how far behind and above.
var outside: Vector2 = Vector2(9.0, 2.2)
## Positive for a driver who starts outside, with this vertical FOV in degrees.
var chase_fov: float = 0.0
## Local eye point in a fitted cockpit. Ordinary seats keep the level camera.
var cockpit_eyes: Vector3 = Vector3.INF
## 0 to 1 of what it can do, for the view.
var pace: float = 0.0
## Where whoever drives has their hands, left and right, from the seat. Empty on a bench.
var hands: PackedVector3Array = PackedVector3Array()

## Who holds a place, by instance id: a body, or somebody of the crowd who has none
## at the moment (Citizen).
var _holders: Dictionary[int, int] = {}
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


## Both hands on a wheel or a yoke: its middle and its tilt, from what the seats are part
## of, and how far from the middle the hands are. Radians: how far it is `turned` to the
## left, and how far above the middle they hold it.
func hold_wheel(wheel: Transform3D, radius: float, turned: float = 0.0, rests: float = 0.3) -> void:
	var at := places[0].affine_inverse() * transform.affine_inverse() * wheel
	hands.resize(2)
	for i in 2:
		var angle := (PI - rests if i == 0 else rests) + turned
		hands[i] = at * (Vector3(cos(angle), sin(angle), 0.0) * radius)


func get_place(place: int) -> Transform3D:
	return global_transform * places[place]


## Where one stands before sitting down and after getting up, at floor level.
func get_front(place: int) -> Vector3:
	var at := places[place]
	return global_transform * (at * beside - Vector3.UP * height)


## A powered exit can hold the occupant here and call stand() once the path opens.
func prepare_to_leave() -> bool:
	return true


## Where to get up to: beside the seat, or on its other side when a wall is there.
func get_way_out(place: int, body: CharacterBody3D) -> Vector3:
	var front := get_front(place)
	if other_side == Vector3.INF or _has_room(front, body):
		return front
	var other := global_transform * (places[place] * other_side - Vector3.UP * height)
	return other if _has_room(other, body) else front


func _has_room(foot: Vector3, body: CharacterBody3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.3
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 1.15)
	query.collision_mask = CollisionLayers.WALL
	query.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Too far away to look at every seat.
func is_far_from(point: Vector3) -> bool:
	return places.is_empty() or _bounds.grow(reach + 1.0).has_point(
			global_transform.affine_inverse() * point) == false


func is_free(place: int) -> bool:
	return not is_instance_id_valid(_holders.get(place, 0))


## The body on a seat, or null.
func get_sitter(place: int) -> CharacterBody3D:
	var id: int = _holders.get(place, 0)
	return instance_from_id(id) as CharacterBody3D if is_instance_id_valid(id) else null


## Keeps a place for somebody without a body. False when it is taken.
func hold(place: int, who: Object) -> bool:
	if not is_free(place):
		return false
	_holders[place] = who.get_instance_id()
	return true


func is_held_by(place: int, who: Object) -> bool:
	return _holders.get(place, 0) == who.get_instance_id()


func let_go(place: int, who: Object) -> void:
	if is_held_by(place, who):
		_holders.erase(place)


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
	if not hold(place, body):
		return false
	taken.emit(place, body)
	return true


func leave(place: int, body: CharacterBody3D) -> void:
	if get_sitter(place) == body:
		let_go(place, body)
		left.emit(place, body)

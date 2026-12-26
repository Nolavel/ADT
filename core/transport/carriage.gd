# =============================================================================
# carriage.gd — Carriage: a room people walk about in while it moves.
#
# A metro car, a bus and a lift are this one thing. Whoever drives it calls
# move_to() once every physics tick, BEFORE the passengers take their own step
# (process_physics_priority below zero). Standing still is move_to() to the
# same place.
#
# WHY NOT A MOVING PLATFORM. The engine tells the body on a platform how fast
# the platform went, one tick later. At 60 m/s a tick is a metre and the
# passenger is in the rear wall. Here passengers are moved together with the
# room, by where in it they stand, and their own move_and_slide() knows nothing
# about the journey. It is a StaticBody3D because the physics server puts that
# in its new place at once; an AnimatableBody3D gets there after the tick.
#
# WALKING IN IS BOARDING, walking out is leaving. No trigger, no key: whoever is
# inside the room belongs to it. Bodies opt in with the group PASSENGERS.
#
# ON THE WAY ONLY THE ROOM IS SOLID. With the doors shut a passenger collides with
# walls alone. Not with the ground: the terrain is a surface, and a train in a
# tunnel passes through it. Not with other people: the physics server knows where
# they were a tick ago, which at 40 m/s is somebody standing in front of you.
#
# The camera rides along by step_of() and get_drawn_transform(), see
# camera_follow.gd.
# =============================================================================
extends StaticBody3D
class_name Carriage

signal boarded(body: CharacterBody3D)
signal left(body: CharacterBody3D)

## People who can ride. Not "every actor": a drone is one too.
const PASSENGERS: StringName = &"passengers"
## Priority in the physics tick of whoever moves a carriage.
const BEFORE_PASSENGERS: int = -100
## A passenger who moved less than this in the room did not move: rounding at
## 4 km from the origin is half a millimetre, and it would add up.
const STILL: float = 0.003
## How far outside the room a passenger may get before being let go, metres.
## Somebody pushed into a wall is still on board.
const SLACK: float = 0.6

## The space inside, from the middle of the floor. -Z is the front.
@export var room: AABB = AABB(Vector3(-2.0, 0.0, -8.0), Vector3(4.0, 2.6, 16.0))
## A room smaller than the arm of the camera keeps it in, its door open or not.
@export var keeps_camera: bool = false

## Nobody gets in or out while this is false.
var is_open: bool = true:
	set(value):
		if is_open == value:
			return
		is_open = value
		for id: int in _aboard:
			_set_grounded(instance_from_id(id) as CharacterBody3D, value)

## Where everyone on board stands, by instance id: a body may be freed any time.
var _aboard: Dictionary[int, Vector3] = {}
var _drawn_from: Transform3D
var _drawn_tick: int = -1

static var _ridden: Dictionary[int, Carriage] = {}


func _ready() -> void:
	collision_layer = CollisionLayers.WALL
	collision_mask = 0
	_drawn_from = global_transform


func _exit_tree() -> void:
	for id: int in _aboard.keys():
		_let_go(id)


## The carriage a body is in, or null.
static func carrying(body: Node3D) -> Carriage:
	return _ridden.get(body.get_instance_id()) if body != null else null


## Benches passengers of the crowd may sit on: not the seat at the controls.
func get_benches() -> Array[Seats]:
	return []


## Where they stand when they do not sit, on the floor of the room, clear of the doors
## and of the way along it.
func get_standing_places() -> PackedVector3Array:
	return PackedVector3Array()


## The way along the room, that far from its middle.
func get_aisle(z: float) -> Vector3:
	return Vector3(0.0, 0.0, z)


## Somebody who has been on board all along gets a body in here, doors shut or not.
func admit(body: CharacterBody3D) -> void:
	var was_in := carrying(body)
	if was_in == self:
		return
	if was_in != null:
		was_in._let_go(body.get_instance_id())
	_aboard[body.get_instance_id()] = global_transform.affine_inverse() * body.global_position
	_ridden[body.get_instance_id()] = self
	_set_grounded(body, is_open)
	boarded.emit(body)


## The body goes back to where bodies wait, the person stays on board.
func release(body: CharacterBody3D) -> void:
	if carrying(body) == self:
		_let_go(body.get_instance_id())


## From a place in the room to its wall on that way, metres. A door is a wall here.
func get_way_out(from: Vector3, way: Vector3) -> float:
	var into := global_transform.affine_inverse()
	var at := into * from
	var along := into.basis * way
	var least := INF
	for axis in 3:
		if absf(along[axis]) > 0.001:
			var wall := room.end[axis] if along[axis] > 0.0 else room.position[axis]
			least = minf(least, maxf((wall - at[axis]) / along[axis], 0.0))
	return least


## Takes the room and everyone in it to a new place.
func move_to(to: Transform3D) -> void:
	_look_who_is_in()
	var from := global_transform
	_drawn_from = from
	_drawn_tick = Engine.get_physics_frames()
	if to == from:
		return
	global_transform = to
	## Otherwise the server hears of it when the frame is over.
	force_update_transform()
	var turn := _turn(from, to)
	for id: int in _aboard:
		var body := instance_from_id(id) as CharacterBody3D
		body.global_position = to * _aboard[id]
		body.rotation.y += turn
		body.velocity = body.velocity.rotated(Vector3.UP, turn)


## Puts it somewhere else without a journey: nobody is taken along and nothing is
## drawn in between.
func place_at(to: Transform3D) -> void:
	for id: int in _aboard.keys():
		_let_go(id)
	global_transform = to
	force_update_transform()
	_drawn_from = to
	reset_physics_interpolation()


## Where something the room carried would be after this tick. For whoever keeps a
## place of their own in it, like the camera.
func carry(place: Transform3D) -> Transform3D:
	return global_transform * (_get_last().affine_inverse() * place)


## How far this tick turned the room about the vertical, radians.
func get_turn() -> float:
	return _turn(_get_last(), global_transform)


## The renderer draws the room between its last two ticks. The same for a place in
## it that was worked out in the tick.
func to_drawn(place: Transform3D) -> Transform3D:
	var drawn := _get_last().interpolate_with(
			global_transform, Engine.get_physics_interpolation_fraction())
	return drawn * (global_transform.affine_inverse() * place)


func get_passengers() -> Array[CharacterBody3D]:
	var bodies: Array[CharacterBody3D] = []
	for id: int in _aboard:
		var body := instance_from_id(id) as CharacterBody3D
		if body != null:
			bodies.append(body)
	return bodies


func is_empty() -> bool:
	return _aboard.is_empty()


func has_point(point: Vector3, margin: float = 0.0) -> bool:
	return room.grow(margin).has_point(global_transform.affine_inverse() * point)


func _look_who_is_in() -> void:
	var into := global_transform.affine_inverse()
	for id: int in _aboard.keys():
		var body := instance_from_id(id) as CharacterBody3D if is_instance_id_valid(id) else null
		if body == null:
			_let_go(id)
			continue
		var at := into * body.global_position
		if is_open and not _is_inside(at) or not room.grow(SLACK).has_point(at):
			_let_go(id)
		elif at.distance_to(_aboard[id]) > STILL:
			_aboard[id] = at

	if not is_open:
		return
	for node in get_tree().get_nodes_in_group(PASSENGERS):
		var body := node as CharacterBody3D
		if body == null or _ridden.has(body.get_instance_id()):
			continue
		var at := into * body.global_position
		if _is_inside(at):
			_aboard[body.get_instance_id()] = at
			_ridden[body.get_instance_id()] = self
			boarded.emit(body)


## Where it was one tick ago: where it is, when this tick has not moved it.
func _get_last() -> Transform3D:
	return _drawn_from if _drawn_tick == Engine.get_physics_frames() else global_transform


## Feet may be a little below the floor: on a slope, or landing.
func _is_inside(at: Vector3) -> bool:
	return room.has_point(at + Vector3.UP * 0.2)


func _let_go(id: int) -> void:
	_aboard.erase(id)
	_ridden.erase(id)
	var body := instance_from_id(id) as CharacterBody3D if is_instance_id_valid(id) else null
	if body != null:
		_set_grounded(body, true)
		left.emit(body)


func _set_grounded(body: CharacterBody3D, is_grounded: bool) -> void:
	if body == null:
		return
	body.collision_mask = CollisionLayers.ON_FOOT if is_grounded else CollisionLayers.WALL


func _turn(from: Transform3D, to: Transform3D) -> float:
	return angle_difference(from.basis.get_euler().y, to.basis.get_euler().y)

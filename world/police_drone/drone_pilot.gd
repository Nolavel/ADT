# =============================================================================
# drone_pilot.gd — DronePilot: gets a DroneBase from here to there, round the towers.
#
# It feels its way with the drone's own body: that ball, swept along where it wants to go.
# If something is there it turns as far as it has to, and to the same side until the straight
# way is free again. So it follows a wall to its corner and does not dither in front of it.
# Rising ground is no wall, DroneBase climbs with it.
#
# It has no map. The towers are blocks and it finds its way round them, but in a dead end
# deeper than it feels it goes back and forth. So every trip has its time, and then it is
# given up.
# =============================================================================
extends RefCounted
class_name DronePilot

## How far it feels, metres, and how often, seconds.
const AHEAD: float = 18.0
const FEELS_EVERY: float = 0.2
## Off the straight way, degrees.
const TURNS: Array[float] = [15.0, 30.0, 45.0, 60.0, 75.0, 90.0, 110.0, 135.0, 160.0]
## The up of a normal. More than this is ground.
const GROUND: float = 0.35
## With less than this to go on one side it tries the other, metres.
const TIGHT: float = 3.0
## A trip may take so many times as long as the straight way does, and some seconds more.
const PATIENCE: float = 2.5
const GRACE: float = 6.0
## So many times it thinks of another place when there is a tower on it.
const TRIES: int = 6

var _drone: DroneBase = null
var _goal: Vector3 = Vector3.INF
var _time_left: float = 0.0
var _until_feel: float = 0.0
var _way: Vector3 = Vector3.ZERO
## Where it goes round something: 1 to its left, -1 to its right. 0 on the straight way.
var _side: float = 0.0


func _init(drone: DroneBase) -> void:
	_drone = drone


## Every tick, at that many metres a second. True once it is that near, or has given up.
func fly_to(goal: Vector3, speed: float, near: float, delta: float) -> bool:
	var to := goal - _drone.global_position
	to.y = 0.0
	if goal != _goal:
		_goal = goal
		_time_left = to.length() / speed * PATIENCE + GRACE
		_until_feel = 0.0
		_side = 0.0
	_time_left -= delta
	if to.length() < near or _time_left <= 0.0:
		_goal = Vector3.INF
		_drone.set_move_intent(Vector3.ZERO, 0.0)
		return true
	_until_feel -= delta
	if _until_feel <= 0.0:
		_until_feel = FEELS_EVERY
		_way = _find_way(to)
	_drone.set_move_intent(_way, clampf(speed / _drone.max_speed, 0.0, 1.0))
	var ahead := _drone.global_position + _way * minf(to.length(), AHEAD)
	_drone.set_look_target(Vector3(ahead.x, goal.y, ahead.z))
	return false


## Somewhere in a square round a middle, half as wide as that and turned by `yaw`, where
## nothing stands at the height the drone flies now.
func pick_place(middle: Vector3, half: float, yaw: float) -> Vector3:
	var there := PhysicsPointQueryParameters3D.new()
	there.collision_mask = CollisionLayers.FLOOR | CollisionLayers.WALL
	var place := middle
	for i in TRIES:
		var off := Vector3(randf_range(-half, half), 0.0, randf_range(-half, half))
		place = middle + off.rotated(Vector3.UP, yaw)
		there.position = Vector3(place.x, _drone.global_position.y, place.z)
		if _drone.get_world_3d().direct_space_state.intersect_point(there, 1).is_empty():
			break
	return place


func _find_way(to: Vector3) -> Vector3:
	var straight := to.normalized()
	if _get_room(straight * minf(to.length(), AHEAD)) == INF:
		_side = 0.0
		return straight
	var sides: Array[float] = [1.0, -1.0]
	if _side != 0.0:
		sides = [_side]
	var best := straight
	var most := 0.0
	for turn in TURNS:
		for side in sides:
			var way := straight.rotated(Vector3.UP, deg_to_rad(turn) * side)
			var room := _get_room(way * AHEAD)
			if room > most:
				most = room
				best = way
				_side = side
			if room == INF:
				return way
	if most < TIGHT:
		_side = -_side
	return best


## How far it gets that way, metres. INF for all of it.
func _get_room(way: Vector3) -> float:
	var hit := KinematicCollision3D.new()
	if not _drone.test_move(_drone.global_transform, way, hit) or hit.get_normal().y > GROUND:
		return INF
	return hit.get_travel().length()

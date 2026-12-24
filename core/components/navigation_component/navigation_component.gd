# =============================================================================
# navigation_component.gd — the path one body is walking. Shared by the player
# and every NPC.
#
# Two ways to use it, and a body uses one of them:
#   player  set_target_position() once, then player.gd walks the points itself
#           and reports each with advance_path(). use_navigation is OFF there:
#           its only path is InteractComponent's 2.5 m approach, and a straight
#           line is what that approach means.
#   NPC     steer_to(target) every physics frame. It answers with a direction
#           and does everything else — searching, following, noticing that the
#           target moved.
#
# The navmesh belongs to WorldNavigationSystem and exists only around the
# player. Away from it the path is one straight line to the target; is_direct()
# says so, because a caller then has to look out for walls on its own.
#
# HEIGHT IS IGNORED WHILE WALKING. The navmesh is up to a few metres off the
# terrain vertically (see that system's bake numbers), so "reached" and
# "direction" are measured flat, and a point is looked up straight down through
# the navmesh before the nearest one is taken.
# =============================================================================
extends Node
class_name NavigationComponent

## steer_to() searches again once its target has moved this far; closer than
## that it only shifts the end of the path. Not above WorldNavigationSystem's
## AGENT_RADIUS: the shift may use up the clearance to a wall, never enter it.
const REPATH_DISTANCE: float = 1.0
## A body farther than this from the navmesh is not on its way back to it, it is
## outside the ring. The middle of the widest building is 28 m from the outside.
const MAX_DISTANCE_TO_NAVMESH: float = 32.0
## How far above and below a point to look for the navmesh under it.
const SNAP_HEIGHT: float = 50.0

# --- Navigation Settings ---
@export var use_navigation: bool = true  # Включить/выключить навигацию
@export var waypoint_threshold: float = 0.15  # Расстояние для достижения точки

# --- Navigation Data ---
var navigation_path: PackedVector3Array = []
var current_path_index: int = 0

var _is_direct: bool = true
## The path gets to its target. A path that does not — a straight line, or one
## that ran out of navmesh on the way — is a makeshift: the ring is still being
## baked, or has moved, and the same search may do better once it has changed.
var _is_complete: bool = false
## Map iteration the path was searched on.
var _path_iteration: int = 0
var _steer_target: Vector3 = Vector3.ZERO
## Physics frame of the last steer_to(). A gap means the body has been doing
## something else, and the old path starts somewhere it no longer is.
var _steer_frame: int = -1

# --- Parent Reference ---
var parent_body: Node3D

# --- Signals ---
signal path_updated
signal destination_reached
signal waypoint_reached(index: int)

# --- Initialization ---
func _ready() -> void:
	parent_body = get_parent() as Node3D
	
	if not parent_body:
		push_error("NavigationComponent must be child of Node3D!")

# --- Public API ---
func set_target_position(target_pos: Vector3) -> void:
	if not parent_body:
		return
	
	navigation_path = _find_path(target_pos)
	current_path_index = 0
	emit_signal("path_updated")


## Horizontal direction to walk in this frame to get to target, or ZERO when
## there is nowhere closer to go: it is reached, or the rest of the way is
## inside a building. Meant to be called every physics frame, with a target that
## may move.
func steer_to(target: Vector3) -> Vector3:
	if not parent_body:
		return Vector3.ZERO

	var frame := Engine.get_physics_frames()
	var is_resuming := frame - _steer_frame > 1
	_steer_frame = frame
	var drift := _flat(target - _steer_target)
	if is_resuming or drift.length() > REPATH_DISTANCE or _is_worth_searching_again():
		_steer_target = target
		drift = Vector3.ZERO
		set_target_position(target)

	var last := navigation_path.size() - 1
	while true:
		var point := navigation_path[current_path_index]
		if current_path_index == last:
			point += drift
		var to_point := _flat(point - parent_body.global_position)
		if to_point.length() > waypoint_threshold:
			return to_point.normalized()
		if current_path_index == last:
			break
		current_path_index += 1
	return Vector3.ZERO


## True while the path is a bare straight line, blind to walls.
func is_direct() -> bool:
	return _is_direct


## Whether there is a navmesh here to walk on.
func has_navmesh() -> bool:
	## Iteration 0 is a map that has never been built. Any query on it is an
	## ERROR line in the log, not an empty answer.
	if not use_navigation or NavigationServer3D.map_get_iteration_id(_map()) == 0:
		return false
	var here := parent_body.global_position
	return _flat(snap_to_navmesh(here) - here).length() <= MAX_DISTANCE_TO_NAVMESH


## The point of the navmesh straight above or below, or the nearest one when
## there is none: inside a building, on a cliff, outside the ring. Only
## meaningful while has_navmesh().
func snap_to_navmesh(point: Vector3) -> Vector3:
	var reach := Vector3.UP * SNAP_HEIGHT
	var under := NavigationServer3D.map_get_closest_point_to_segment(
		_map(), point + reach, point - reach, true
	)
	## ZERO is how the server says "the segment crossed nothing".
	if under != Vector3.ZERO:
		return under
	return NavigationServer3D.map_get_closest_point(_map(), point)


func clear_path() -> void:
	navigation_path.clear()
	current_path_index = 0

func has_active_path() -> bool:
	return current_path_index < navigation_path.size()

func get_next_point() -> Vector3:
	if not has_active_path():
		return Vector3.ZERO
	return navigation_path[current_path_index]

func advance_path() -> void:
	if not has_active_path():
		return
	
	emit_signal("waypoint_reached", current_path_index)
	current_path_index += 1
	
	if not has_active_path():
		emit_signal("destination_reached")

func get_remaining_distance() -> float:
	if not has_active_path() or not parent_body:
		return 0.0
	
	var total_distance = 0.0
	var current_pos = parent_body.global_position
	
	for i in range(current_path_index, navigation_path.size()):
		total_distance += current_pos.distance_to(navigation_path[i])
		current_pos = navigation_path[i]
	
	return total_distance

func get_path_progress() -> float:
	if navigation_path.size() <= 1:
		return 1.0
	
	return float(current_path_index) / float(navigation_path.size() - 1)

## Final point of the current path, or ZERO when there is no path.
func get_final_target() -> Vector3:
	if navigation_path.is_empty():
		return Vector3.ZERO
	return navigation_path[navigation_path.size() - 1]

# --- Debug Helpers ---
func get_full_path() -> PackedVector3Array:
	return navigation_path

func get_current_waypoint_index() -> int:
	return current_path_index

func is_last_waypoint() -> bool:
	return current_path_index >= navigation_path.size() - 1


func _find_path(target_pos: Vector3) -> PackedVector3Array:
	_is_direct = true
	_is_complete = false
	_path_iteration = NavigationServer3D.map_get_iteration_id(_map())
	if has_navmesh():
		var path := NavigationServer3D.map_get_path(
			_map(), snap_to_navmesh(parent_body.global_position), snap_to_navmesh(target_pos), true
		)
		if not path.is_empty():
			_is_direct = false
			_is_complete = _flat(path[-1] - target_pos).length() <= REPATH_DISTANCE
			return path
	return PackedVector3Array([target_pos])


func _is_worth_searching_again() -> bool:
	return use_navigation and not _is_complete \
			and _path_iteration != NavigationServer3D.map_get_iteration_id(_map())


func _map() -> RID:
	return parent_body.get_world_3d().navigation_map


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)

# =============================================================================
# ai_hover_controller.gd — AIHoverController
#
# Autonomous driver for any HoverBase node. Feeds the exact same
# HoverBase.set_move_intent(move, vertical) contract that InputHoverController
# uses, without touching velocity directly and without calling set_controlled(true)
# (which enables the player debug print inside HoverBase).
#
# Supports:
#   - Waypoint patrol loops with optional station dwell.
#   - Temporary dispatch override (used by BRPD air patrol cruisers reacting
#     to IncidentRegistry.incident_reported).
#   - Distance-based sleep outside `active_radius` to keep iGPU frame times
#     within the ~55 FPS target across the 10 x 10 km world.
# =============================================================================
class_name AIHoverController
extends Node

signal reached_the_scene()
signal left_the_scene()

@export var hover_path: NodePath = ^".."
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var arrival_radius: float = 18.0
@export var vertical_arrival_radius: float = 6.0
@export var cruise_speed_ratio: float = 0.7
@export var dwell_duration: float = 2.0
@export var active_radius: float = 1600.0
@export var is_loop: bool = true

var _hover: HoverBase = null
var _anchor_ref: Node3D = null
var _wp_index: int = 0
var _wp_dir: int = 1
var _dwell_timer: float = 0.0

## Empty while on patrol.
var _dispatch_route: PackedVector3Array = PackedVector3Array()
var _dispatch_leg: int = 0
## +1 on the way to the scene, -1 on the way back.
var _dispatch_step: int = 1
## Seconds left to spend at the scene.
var _dispatch_timer: float = 0.0
var _is_there: bool = false


func _ready() -> void:
	_hover = get_node_or_null(hover_path) as HoverBase
	if _hover == null:
		push_error("[AIHoverController] HoverBase not found at path: %s" % hover_path)
		set_physics_process(false)


## Supplies the player node used for distance-based sleep checks.
func set_anchor_reference(anchor: Node3D) -> void:
	_anchor_ref = anchor


## Leaves the patrol, flies the route to its last point, stays there for
## `duration` seconds and flies the same way back. The way matters: a hover steers
## straight at the next point and stops dead against a tower in between.
func set_dispatch_route(route: PackedVector3Array, duration: float) -> void:
	_dispatch_route = route
	_dispatch_leg = 0
	_dispatch_step = 1
	_is_there = false
	_dispatch_timer = maxf(duration, 1.0)
	_dwell_timer = 0.0


func clear_dispatch() -> void:
	_dispatch_route.clear()


func is_dispatched() -> bool:
	return not _dispatch_route.is_empty()


## On the way to the scene or at it. On the way back there is nothing to wail about.
func is_answering() -> bool:
	return is_dispatched() and _dispatch_step > 0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_hover):
		return

	# Sleep cheaply outside active_radius from the current player anchor.
	if not is_dispatched() and _is_outside_active_radius():
		_hover.set_move_intent(Vector2.ZERO, 0.0)
		return

	if is_dispatched():
		_fly_dispatch(delta)
		return

	if waypoints.is_empty():
		_hover.set_move_intent(Vector2.ZERO, 0.0)
		return

	if _dwell_timer > 0.0:
		_dwell_timer -= delta
		_hover.set_move_intent(Vector2.ZERO, 0.0)
		return

	var target: Vector3 = waypoints[_wp_index]
	var arrived: bool = _steer_toward(target, cruise_speed_ratio)
	if arrived:
		_dwell_timer = dwell_duration
		_advance_waypoint()


func _fly_dispatch(delta: float) -> void:
	if not _steer_toward(_dispatch_route[_dispatch_leg], minf(1.0, cruise_speed_ratio * 1.25)):
		return
	var is_at_scene: bool = _dispatch_leg == _dispatch_route.size() - 1
	if _dispatch_step > 0 and is_at_scene:
		if not _is_there:
			_is_there = true
			reached_the_scene.emit()
		_dispatch_timer -= delta
		if _dispatch_timer <= 0.0:
			_dispatch_step = -1
			left_the_scene.emit()
	elif _dispatch_step < 0 and _dispatch_leg == 0:
		clear_dispatch()
	else:
		_dispatch_leg += _dispatch_step


func _steer_toward(target: Vector3, speed_ratio: float) -> bool:
	var to_target: Vector3 = target - _hover.global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var flat_dist: float = flat.length()
	var vert_diff: float = to_target.y

	var move_intent: Vector2 = Vector2.ZERO
	if flat_dist > arrival_radius:
		var world_dir: Vector3 = flat / flat_dist
		var forward: Vector3 = -_hover.global_transform.basis.z
		var right: Vector3 = _hover.global_transform.basis.x
		var slow_scale: float = clampf(flat_dist / (arrival_radius * 2.5), 0.35, 1.0)
		var mag: float = clampf(speed_ratio * slow_scale, 0.0, 1.0)
		move_intent = Vector2(world_dir.dot(right), world_dir.dot(forward)) * mag

	var vert_intent: float = 0.0
	if absf(vert_diff) > vertical_arrival_radius:
		vert_intent = clampf(vert_diff / 40.0, -1.0, 1.0) * minf(1.0, speed_ratio)

	_hover.set_move_intent(move_intent, vert_intent)
	return flat_dist <= arrival_radius and absf(vert_diff) <= vertical_arrival_radius


func _advance_waypoint() -> void:
	if waypoints.size() <= 1:
		return
	if is_loop:
		_wp_index = (_wp_index + 1) % waypoints.size()
	else:
		_wp_index += _wp_dir
		if _wp_index >= waypoints.size():
			_wp_index = maxi(0, waypoints.size() - 2)
			_wp_dir = -1
		elif _wp_index < 0:
			_wp_index = mini(1, waypoints.size() - 1)
			_wp_dir = 1


func _is_outside_active_radius() -> bool:
	var anchor: Node3D = _anchor_ref
	if is_instance_valid(PlayerState.current_hover):
		anchor = PlayerState.current_hover
	if not is_instance_valid(anchor):
		return false
	return anchor.global_position.distance_squared_to(_hover.global_position) > active_radius * active_radius

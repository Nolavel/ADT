# =============================================================================
# step_climber.gd — StepClimber: move_and_slide() for somebody with legs.
#
# A capsule stops dead at a kerb. Whoever has one of these goes up it: when the
# way is blocked, the body tries the same step from higher up and comes down on
# whatever is there (up, ahead, down — the step of Quake and of every walker
# since). Costs nothing until the body runs into something.
#
# THE HEIGHT IS THE NAVMESH'S. WorldNavigationSystem leads people over anything
# up to AGENT_MAX_CLIMB, so the bodies must manage it. What should not be walked
# upon, a bench, has to be solid higher than that.
# =============================================================================
extends RefCounted
class_name StepClimber

const MAX_STEP: float = 0.5
const LOW_STEP: float = 0.26
## A step ahead is looked for at least this far, metres.
const LEAST_AHEAD: float = 0.04
## Beyond the edge the capsule touches: is there a floor to stand on, or only the
## top of a railing?
const TREAD: float = 0.12
const LEAST_GAIN: float = 0.004
## Down a stair the floor falls away by more in a tick than Godot looks for by itself (0.1 m), and whoever ran
## flew from its head to its foot. It is looked for as far as the steepest floor falls at that speed.
const LEAST_SNAP: float = 0.1
const SNAP_BY_WAY: float = 1.15

var _body: CharacterBody3D
## Going over an edge takes the round foot of a capsule several ticks, and it
## counts as standing on nothing meanwhile.
var _climbed_at: int = -10
var _landing := KinematicCollision3D.new()


func _init(body: CharacterBody3D) -> void:
	_body = body


func move_and_slide() -> void:
	var was_standing := _body.is_on_floor() or Engine.get_physics_frames() - _climbed_at <= 2
	var wanted := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
	var rising := _body.velocity.y
	_body.floor_snap_length = clampf(wanted.length() * _body.get_physics_process_delta_time() * SNAP_BY_WAY, LEAST_SNAP, MAX_STEP)
	_body.move_and_slide()
	if was_standing and _body.is_on_wall() and rising <= 0.0 and wanted.length_squared() > 0.01:
		_climb(wanted)


## First as high as people step. If something hangs over the step, a door frame, then
## only as high as most steps are.
func _climb(wanted: Vector3) -> void:
	var way := wanted.normalized()
	var ahead := way * maxf(wanted.length() * _body.get_physics_process_delta_time(), LEAST_AHEAD)
	for rise: float in [MAX_STEP, LOW_STEP]:
		if _climb_by(rise, way, ahead):
			_body.velocity = Vector3(wanted.x, 0.0, wanted.z)
			_climbed_at = Engine.get_physics_frames()
			return


func _climb_by(rise: float, way: Vector3, ahead: Vector3) -> bool:
	var from := _body.global_transform
	if _body.test_move(from, Vector3.UP * rise, _landing):
		rise = _landing.get_travel().y
	var raised := from.translated(Vector3.UP * rise)
	if _body.test_move(raised, ahead):
		return false
	raised = raised.translated(ahead)
	if not _body.test_move(raised, Vector3.DOWN * rise, _landing):
		return false
	var landed := raised.origin + _landing.get_travel()
	if landed.y - from.origin.y < LEAST_GAIN or not _is_floor_at(_landing.get_position() + way * TREAD):
		return false
	_body.global_position = landed
	return true


func _is_floor_at(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * MAX_STEP, point + Vector3.DOWN * 0.1, _body.collision_mask, [_body.get_rid()])
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and Vector3(hit["normal"]).angle_to(Vector3.UP) <= _body.floor_max_angle

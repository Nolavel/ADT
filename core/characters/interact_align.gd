# =============================================================================
# interact_align.gd — InteractAlign: GTA-style walk-up + facing alignment before
# an interaction animation runs.
#
# Attached lazily to a CharacterBody3D via InteractAlign.of(body), mirroring
# Sitting.of(body). Zero autoloads, zero per-frame cost when idle (`set_physics_process(false)`).
#
# Two-stage natural motion:
#   1. WALK-UP (dist_xz > SETTLE_RADIUS): drives the player's real navigation walk
#      (`walk_speed`, StridePose, real footsteps) toward the ground-snapped anchor
#      while turning the head (`set_head_look_point`) toward the prop.
#   2. MICRO-SETTLE & TURN (dist_xz <= SETTLE_RADIUS): smoothly settles the last
#      ~20 cm via collision-safe velocity and blends yaw cleanly (`atan2(dx, dz)`,
#      this project's +Z-forward convention) to face the prop, then fires `on_arrived`.
#
# Zero-delay fast path: if already at the spot facing the prop (<= 0.14 m and
# <= 14 deg), invokes `on_arrived` immediately on the same frame.
# Instant player override: touching WASD, jumping, sitting, dying, or opening a
# UI overlay cancels alignment immediately so control is never stolen.
# =============================================================================
extends Node
class_name InteractAlign

const PRIORITY: int = 10

const FAST_PATH_DIST: float = 0.14
const FAST_PATH_ANGLE_DEG: float = 14.0

const SETTLE_RADIUS: float = 0.26
const ARRIVE_POS_EPS: float = 0.075
const ARRIVE_ANGLE_DEG: float = 8.0
const TURN_SPEED: float = 12.0
const SETTLE_MAX_SPEED: float = 1.55
const SETTLE_MIN_SPEED: float = 0.45

const MAX_APPROACH_TIME: float = 2.4
const MAX_SETTLE_TIME: float = 0.45
const STUCK_WINDOW: float = 0.42
const STUCK_MIN_PROGRESS: float = 0.025
## If blocked just outside the ideal anchor but still within arm's reach, fire anyway.
const BLOCKED_FALLBACK_DIST: float = 0.55

enum _Phase { IDLE, WALKING, SETTLING }

var _body: CharacterBody3D = null
var _phase: _Phase = _Phase.IDLE
var _stand_pos: Vector3 = Vector3.ZERO
var _face_point: Vector3 = Vector3.ZERO
var _face_yaw: float = 0.0
var _on_arrived: Callable = Callable()
var _on_cancelled: Callable = Callable()
var _elapsed: float = 0.0
var _settle_elapsed: float = 0.0
var _stuck_elapsed: float = 0.0
var _last_dist: float = INF
var _head_look_active: bool = false


static func of(body: CharacterBody3D) -> InteractAlign:
	if body == null:
		return null
	var align := body.get_node_or_null(^"InteractAlign") as InteractAlign
	if align == null:
		align = InteractAlign.new()
		align.name = "InteractAlign"
		body.add_child(align)
	return align


func _ready() -> void:
	process_physics_priority = PRIORITY
	_body = get_parent() as CharacterBody3D
	set_physics_process(false)


func _exit_tree() -> void:
	cancel(false)


func is_aligning() -> bool:
	return _phase != _Phase.IDLE


## Smoothly walks the character to `stand_pos` (ground-snapped) and rotates them
## to face `face_point` (or explicit `override_yaw` when not NAN), then calls `on_arrived`.
func approach_and_do(
		stand_pos: Vector3,
		face_point: Vector3,
		on_arrived: Callable,
		on_cancelled: Callable = Callable(),
		override_yaw: float = NAN
	) -> void:
	if not is_instance_valid(_body) or not on_arrived.is_valid():
		return
	if _body.has_method(&"is_movement_enabled") and not bool(_body.call(&"is_movement_enabled")):
		return

	# Cancel any previous alignment silently before starting a fresh one
	if _phase != _Phase.IDLE:
		cancel(false)

	var snapped: Vector3 = _snap_to_ground(stand_pos, _body.global_position.y)
	var yaw: float = override_yaw
	if is_nan(yaw):
		var to_face := Vector3(face_point.x - snapped.x, 0.0, face_point.z - snapped.z)
		if to_face.length_squared() > 0.0004:
			yaw = atan2(to_face.x, to_face.z)
		else:
			yaw = _body.rotation.y

	var dist: float = _flat_dist(_body.global_position, snapped)
	var ang_err: float = absf(angle_difference(_body.rotation.y, yaw))

	# Zero-delay fast path if already standing cleanly on the spot facing the prop
	if dist <= FAST_PATH_DIST and ang_err <= deg_to_rad(FAST_PATH_ANGLE_DEG):
		on_arrived.call()
		return

	_stand_pos = snapped
	_face_point = face_point
	_face_yaw = yaw
	_on_arrived = on_arrived
	_on_cancelled = on_cancelled
	_elapsed = 0.0
	_settle_elapsed = 0.0
	_stuck_elapsed = 0.0
	_last_dist = dist

	if _body.has_method(&"set_head_look_point"):
		_body.call(&"set_head_look_point", _face_point)
		_head_look_active = true

	if dist > SETTLE_RADIUS:
		_enter_walking()
	else:
		_enter_settling()

	set_physics_process(true)


func cancel(notify: bool = true) -> void:
	if _phase == _Phase.IDLE:
		return
	var cb: Callable = _on_cancelled
	_reset_state()
	if is_instance_valid(_body) and _body.has_method(&"stop_moving"):
		_body.call(&"stop_moving", true)
	if notify and cb.is_valid():
		cb.call()


func _physics_process(delta: float) -> void:
	if _phase == _Phase.IDLE:
		set_physics_process(false)
		return
	if not is_instance_valid(_body):
		_reset_state()
		return

	# Instant player override: WASD, jump, UI overlay, seat/death/movement lock
	if _should_abort():
		cancel(true)
		return

	_elapsed += delta
	if _head_look_active and _body.has_method(&"set_head_look_point"):
		_body.call(&"set_head_look_point", _face_point)

	var dist: float = _flat_dist(_body.global_position, _stand_pos)

	if _phase == _Phase.WALKING:
		if dist <= SETTLE_RADIUS:
			_enter_settling()
		else:
			if _last_dist - dist < STUCK_MIN_PROGRESS:
				_stuck_elapsed += delta
			else:
				_stuck_elapsed = 0.0
				_last_dist = dist

			if _stuck_elapsed >= STUCK_WINDOW or _elapsed >= MAX_APPROACH_TIME:
				if dist <= BLOCKED_FALLBACK_DIST:
					_enter_settling()
				else:
					cancel(true)
					return

	if _phase == _Phase.SETTLING:
		_tick_settling(delta)


func _enter_walking() -> void:
	_phase = _Phase.WALKING
	if _body.has_method(&"set_movement_speed"):
		var walk_spd: float = float(_body.get(&"walk_speed")) if _body.get(&"walk_speed") != null else 2.2
		_body.call(&"set_movement_speed", walk_spd)
	if _body.has_method(&"move_to_position"):
		_body.call(&"move_to_position", _stand_pos)


func _enter_settling() -> void:
	_phase = _Phase.SETTLING
	_settle_elapsed = 0.0
	if _body.has_method(&"stop_moving"):
		_body.call(&"stop_moving", false)


func _tick_settling(delta: float) -> void:
	_settle_elapsed += delta

	var to_goal := Vector3(_stand_pos.x - _body.global_position.x, 0.0, _stand_pos.z - _body.global_position.z)
	var dist: float = to_goal.length()
	var ang_err: float = absf(angle_difference(_body.rotation.y, _face_yaw))

	# Smoothly rotate body toward facing yaw (+Z forward convention)
	_body.rotation.y = lerp_angle(_body.rotation.y, _face_yaw, minf(1.0, TURN_SPEED * delta))

	# Collision-safe micro-step for the final <= 26 cm so player.gd decel never fights us
	if dist > ARRIVE_POS_EPS * 0.65:
		var spd: float = clampf(dist * 6.5, SETTLE_MIN_SPEED, SETTLE_MAX_SPEED)
		var step_d: float = minf(dist, spd * delta)
		var motion: Vector3 = (to_goal / dist) * step_d
		_body.move_and_collide(motion)

	var post_dist: float = _flat_dist(_body.global_position, _stand_pos)
	var post_ang: float = absf(angle_difference(_body.rotation.y, _face_yaw))
	if (post_dist <= ARRIVE_POS_EPS and post_ang <= deg_to_rad(ARRIVE_ANGLE_DEG)) or _settle_elapsed >= MAX_SETTLE_TIME:
		_body.rotation.y = _face_yaw
		_body.velocity.x = 0.0
		_body.velocity.z = 0.0
		var cb: Callable = _on_arrived
		_reset_state()
		if cb.is_valid():
			cb.call()


func _should_abort() -> bool:
	if PlayerState.mode != PlayerState.Mode.ON_FOOT or InputSystems.has_ui_overlay():
		return true
	if _body.has_method(&"is_movement_enabled") and not bool(_body.call(&"is_movement_enabled")):
		return true
	if _body.has_method(&"get_wanted_direction"):
		var wanted: Vector3 = _body.call(&"get_wanted_direction")
		if wanted.length_squared() > 0.01:
			return true
	if Input.is_action_pressed("jump"):
		return true
	return false


func _reset_state() -> void:
	_phase = _Phase.IDLE
	_on_arrived = Callable()
	_on_cancelled = Callable()
	_elapsed = 0.0
	_settle_elapsed = 0.0
	_stuck_elapsed = 0.0
	_last_dist = INF
	if _head_look_active and is_instance_valid(_body) and _body.has_method(&"clear_head_look_point"):
		_body.call(&"clear_head_look_point")
	_head_look_active = false
	set_physics_process(false)


func _snap_to_ground(point: Vector3, fallback_y: float) -> Vector3:
	if not is_instance_valid(_body) or _body.get_world_3d() == null:
		return Vector3(point.x, fallback_y, point.z)
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(point.x, fallback_y + 1.8, point.z),
		Vector3(point.x, fallback_y - 3.5, point.z),
		CollisionLayers.GROUND
	)
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return Vector3(point.x, (hit["position"] as Vector3).y, point.z)
	return Vector3(point.x, fallback_y, point.z)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

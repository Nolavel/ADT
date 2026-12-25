# =============================================================================
# road_drive.gd — RoadDrive: how something heavy that floats is driven along the
# ground. For a car and a bus alike, whoever sits at the wheel.
#
# Steering works like that of a car: it turns the nose, more slowly at speed, and
# not at all when standing. The body hangs at ride_height over the ground under its
# four corners and leans with it.
#
# Give it a CharacterBody3D in MOTION_MODE_FLOATING and call tick() instead of
# move_and_slide().
# =============================================================================
extends RefCounted
class_name RoadDrive

const STEER_RATE: float = 3.2
## Rolling out with nothing pressed, m/s².
const ROLLING: float = 1.2
## The corners look for the ground from this far above the body to that far below.
const FEEL_UP: float = 0.9
const FEEL_DOWN: float = 5.0
const LEAN_RATE: float = 7.0
## Slower than this running into somebody only nudges, m/s.
const HURTS: float = 3.5
## This far behind or before the body somebody it knocked over is in its way again.
const CLEAR: float = 1.5
## Cosine to the wall from which on it is a collision and not a scrape.
const HEAD_ON: float = 0.80

## Somebody was run into, at a speed that hurts.
signal ran_over(body: CharacterBody3D, at_speed: float)

var body: CharacterBody3D
## Half of the width and of the length.
var half: Vector2 = Vector2(1.0, 2.3)
var ride_height: float = 0.34
var top_speed: float = 24.0
var reverse_speed: float = 6.0
var acceleration: float = 6.0
var braking: float = 11.0
var turning_radius: float = 6.5
## What holds it in a bend, m/s² to the side.
var grip: float = 8.0
## Along the nose, negative in reverse.
var speed: float = 0.0
## Metres from the body to the ground under it, INF when there is none.
var ground_below: float = INF

var _steer: float = 0.0
var _up: Vector3 = Vector3.UP
var _excluded: Array[RID] = []
## For something people walk in and out of: its walls do not feel them, or somebody in
## the door would push it off the road. They are looked for before the bumper instead.
var has_people_inside: bool = false
## Knocked over and passed over. Not typed: some of them may be freed meanwhile.
var _under: Array = []


func _init(driven: CharacterBody3D, not_ground: Array[RID] = []) -> void:
	body = driven
	_excluded = not_ground
	_excluded.append(driven.get_rid())


## `throttle` and `turn` from -1 to 1, right and forward positive.
func tick(throttle: float, turn: float, delta: float) -> void:
	_steer = move_toward(_steer, turn, STEER_RATE * delta)
	_push(throttle, delta)
	var yaw := _steer * speed / turning_radius
	var most := grip / maxf(absf(speed), 1.0)
	turn_body(clampf(yaw, -most, most) * delta)

	var forward := get_forward()
	var under := _feel_ground()
	var fall := body.velocity.y - 20.0 * delta
	if ground_below < INF:
		fall = clampf((ride_height - ground_below) * 9.0, -14.0, 9.0)
	body.velocity = forward * speed + Vector3.UP * fall
	body.move_and_slide()
	meet_what_is_in_the_way()
	lean(under, delta)


## About the vertical, radians to the right.
func turn_body(angle: float) -> void:
	body.global_basis = body.global_basis.rotated(Vector3.UP, -angle).orthonormalized()


func get_forward() -> Vector3:
	var forward := -body.global_basis.z
	forward.y = 0.0
	return forward.normalized()


## Eases the body towards standing square on `up`.
func lean(up: Vector3, delta: float) -> void:
	## Not slerp(): between two directions that all but agree it finds no axis to turn about.
	_up = _up.lerp(up, Smoothing.damp_factor(LEAN_RATE, delta)).normalized()
	## Uphill or downhill, but not aside: projected onto the slope the nose would
	## creep round a little every tick.
	var forward := get_forward()
	forward.y = -(forward.x * _up.x + forward.z * _up.z) / _up.y
	body.global_basis = Basis.looking_at(forward.normalized(), _up)


## The ground under the four corners: its normal, and how far below it is.
func feel_ground() -> Vector3:
	return _feel_ground()


func _push(throttle: float, delta: float) -> void:
	if is_zero_approx(throttle):
		speed = move_toward(speed, 0.0, ROLLING * delta)
	elif throttle * speed < 0.0:
		speed = move_toward(speed, 0.0, braking * absf(throttle) * delta)
	elif throttle > 0.0:
		speed = move_toward(speed, top_speed * throttle, acceleration * (1.0 - 0.6 * speed / top_speed) * delta)
	else:
		speed = move_toward(speed, reverse_speed * throttle, acceleration * 0.6 * delta)


func _feel_ground() -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var right := body.global_basis.x
	var ahead := -body.global_basis.z
	var points: Array[Vector3] = []
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var corner := body.global_position + right * x * half.x * 0.85 + ahead * z * half.y * 0.85
			var ray := PhysicsRayQueryParameters3D.create(
					corner + Vector3.UP * FEEL_UP, corner + Vector3.DOWN * FEEL_DOWN,
					CollisionLayers.FLOOR | CollisionLayers.WALL, _excluded)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				points.append(hit["position"])
	if points.size() < 4:
		ground_below = INF if points.is_empty() else body.global_position.y - points[0].y
		return Vector3.UP
	var middle := (points[0] + points[1] + points[2] + points[3]) * 0.25
	ground_below = body.global_position.y - middle.y
	var up := (points[3] - points[0]).cross(points[1] - points[2]).normalized()
	return up if up.y > 0.0 else -up


## After every move: people are knocked over, walls take the speed.
func meet_what_is_in_the_way() -> void:
	_forget_whoever_is_clear()
	var forward := get_forward()
	if has_people_inside and absf(speed) > 0.1:
		for somebody in _find_people_before(forward * signf(speed)):
			_run_into(somebody)
	for i in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		var somebody := hit.get_collider() as CharacterBody3D
		if somebody != null and somebody.is_in_group(Carriage.PASSENGERS):
			_run_into(somebody)
		elif hit.get_normal().y < 0.6:
			_scrape(forward * signf(speed), hit.get_normal())


func _run_into(somebody: CharacterBody3D) -> void:
	if _under.has(somebody):
		return
	if absf(speed) > HURTS:
		body.add_collision_exception_with(somebody)
		_under.append(somebody)
		ran_over.emit(somebody, absf(speed))
		speed *= 0.8
	else:
		speed = 0.0


func _find_people_before(way: Vector3) -> Array[CharacterBody3D]:
	var bumper := BoxShape3D.new()
	bumper.size = Vector3(half.x * 1.8, 1.2, 0.7)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = bumper
	query.transform = Transform3D(
			body.global_basis.orthonormalized(), body.global_position + way * (half.y + 0.2) + Vector3.UP * 0.9)
	query.collision_mask = CollisionLayers.CHARACTERS
	query.exclude = _excluded
	var people: Array[CharacterBody3D] = []
	for hit in body.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var somebody := hit["collider"] as CharacterBody3D
		if somebody != null and somebody.is_in_group(Carriage.PASSENGERS) and Carriage.carrying(somebody) == null:
			people.append(somebody)
	return people


func _forget_whoever_is_clear() -> void:
	for i in range(_under.size() - 1, -1, -1):
		if not is_instance_valid(_under[i]):
			_under.remove_at(i)
			continue
		var somebody := _under[i] as CharacterBody3D
		if somebody.global_position.distance_to(body.global_position) > half.length() + CLEAR:
			body.remove_collision_exception_with(somebody)
			_under.remove_at(i)


## Head on a wall stops it. At an angle it scrapes along, slower, and the nose is
## turned the way the wall runs.
func _scrape(way: Vector3, normal: Vector3) -> void:
	var into := -Vector3(normal.x, 0.0, normal.z).normalized().dot(way)
	if into <= 0.0:
		return
	if into > HEAD_ON:
		speed *= -0.15
		return
	var delta := body.get_physics_process_delta_time()
	speed *= 1.0 - into * 2.2 * delta
	turn_body(-signf(way.cross(normal).y) * into * 2.4 * delta * signf(speed))

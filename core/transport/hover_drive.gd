# =============================================================================
# hover_drive.gd — HoverDrive: how something heavy that floats is flown by hand. For a
# car and a bus alike, whoever sits at the controls.
#
# NEAR A FLOOR it hangs at ride_height over what is under its four corners, leans with
# it, and is steered like something that rolls: more slowly at speed, not at all when
# standing. IN THE AIR it keeps the height it was left at, turns on the spot if need be
# and banks. Climbing takes it off; brought down again it settles by itself.
#
# WEIGHT, in the air: the nose goes round first and the body slides after it (air_grip),
# the slower it is the quicker it turns, quicker still on the brakes, and it leans as far
# as the bend it is in asks for. Left alone these are off, and it goes where it points.
#
# Give it a CharacterBody3D in MOTION_MODE_FLOATING and call steer() instead of
# move_and_slide().
# =============================================================================
extends RefCounted
class_name HoverDrive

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
## Below this over a floor and not climbing it is not flying any more.
const TOUCH_DOWN: float = 1.6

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

## In the air: metres and radians a second, and how far it leans into a bend and into
## its own thrust.
var is_flying: bool = false
var air_speed: float = 40.0
var air_acceleration: float = 14.0
var air_braking: float = 18.0
var air_turn: float = 1.5
var climb_speed: float = 14.0
var bank: float = 0.32
var nose: float = 0.10
## How much of the brakes there is when nobody touches anything.
var air_coast: float = 0.35
## Radians a second at a standstill, 0: the same as at speed.
var air_turn_slow: float = 0.0
## How quickly a turn is taken up, radians a second squared.
var air_turn_ease: float = INF
## What the brakes make of a turn.
var brake_turn: float = 1.0
## How fast a slide to the side is caught, 1/s. INF: there is none. That share of it is speed again.
var air_grip: float = INF
var catches: float = 0.0
## The bend that takes all of `bank`, m/s² to the side.
var bank_at: float = 24.0
var lean_rate: float = LEAN_RATE
## Nothing climbs higher than that, world Y.
var ceiling: float = WorldSystems.GAMEPLAY_HEIGHT
## Along the nose, negative in reverse.
var speed: float = 0.0
## Metres from the body to the ground under it, INF when there is none.
var ground_below: float = INF

var _steer: float = 0.0
## Radians a second to the right, and metres a second it slides that way.
var _yaw_rate: float = 0.0
var _side: float = 0.0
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


## Inputs from -1 to 1. Optional horizontal airspeed setpoint in m/s, zero for manual.
func steer(throttle: float, turn: float, climb: float, delta: float, hold := 0.0) -> void:
	is_flying = is_flying or climb > 0.0
	if is_flying:
		_fly(throttle, turn, climb if body.global_position.y < ceiling else minf(climb, 0.0), delta, hold)
	else:
		_glide(throttle, turn, delta)


func _fly(throttle: float, turn: float, climb: float, delta: float, hold: float) -> void:
	var pace := Vector2(speed, _side).length() if hold > 0.0 else 0.0
	_turn_in_the_air(throttle, turn, delta)
	var forward := get_forward()
	var right := forward.cross(Vector3.UP)
	if hold > 0.0:
		# Preserve the slide, but do not let the turn's lateral recovery add speed
		# on top of the governor. The vertical channel remains independent.
		var rate := air_braking * air_coast if pace > hold else air_acceleration
		pace = move_toward(pace, hold, rate * delta)
		_side = clampf(_side, -pace, pace)
		speed = sqrt(maxf(0.0, pace * pace - _side * _side))
	elif is_zero_approx(throttle):
		speed = move_toward(speed, 0.0, air_braking * air_coast * delta)
	else:
		var rate := air_acceleration if throttle * speed >= 0.0 else air_braking
		speed = move_toward(speed, throttle * (air_speed if throttle > 0.0 else minf(air_speed, 10.0)), rate * absf(throttle) * delta)
	var rise := move_toward(body.velocity.y, climb * climb_speed, climb_speed * 2.5 * delta)
	body.velocity = forward * speed + right * _side + Vector3.UP * rise
	body.move_and_slide()
	meet_what_is_in_the_way()

	_feel_ground()
	lean((Vector3.UP + right * _get_bank(turn) + forward * nose * throttle).normalized(), delta)
	if climb <= 0.0 and ground_below < TOUCH_DOWN:
		is_flying = false
		speed = minf(speed, top_speed)
		_side = 0.0
		_yaw_rate = 0.0


## The nose goes round, and the body keeps its way until the air catches it.
func _turn_in_the_air(throttle: float, turn: float, delta: float) -> void:
	var slow := air_turn if is_zero_approx(air_turn_slow) else air_turn_slow
	var wanted := turn * lerpf(slow, air_turn, smoothstep(0.0, 0.6, absf(speed) / air_speed))
	if throttle * speed < 0.0:
		wanted *= brake_turn
	_yaw_rate = move_toward(_yaw_rate, wanted, air_turn_ease * delta) if is_finite(air_turn_ease) else wanted
	var angle := _yaw_rate * delta
	turn_body(angle)
	if not is_finite(air_grip):
		return
	var ahead := speed * cos(angle) + _side * sin(angle)
	var aside := _side * cos(angle) - speed * sin(angle)
	var caught := aside * (1.0 - exp(-air_grip * delta))
	_side = aside - caught
	speed = ahead + absf(caught) * catches * signf(ahead)
	var most := maxf(air_speed, absf(ahead))
	speed = clampf(speed, -most, most)


## How far it leans to the right, as a part of straight up.
func _get_bank(turn: float) -> float:
	if not is_finite(air_grip):
		return turn * bank * clampf(speed / air_speed * 2.0, 0.25, 1.0)
	## Slowly, or on the spot, it leans a little all the same: one is to see what it is about to do.
	var asked := clampf(_yaw_rate * speed / bank_at, -1.0, 1.0)
	var shown := turn * 0.22
	return tan((asked if absf(asked) > absf(shown) else shown) * bank)


## Close over a floor.
func _glide(throttle: float, turn: float, delta: float) -> void:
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
	## Over the edge of a deck: it does not fall, it flies.
	is_flying = ground_below > TOUCH_DOWN * 1.5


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
	_up = _up.lerp(up, Smoothing.damp_factor(lean_rate, delta)).normalized()
	## Uphill or downhill, but not aside: projected onto the slope the nose would
	## creep round a little every tick.
	var forward := get_forward()
	forward.y = -(forward.x * _up.x + forward.z * _up.z) / _up.y
	body.global_basis = Basis.looking_at(forward.normalized(), _up)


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
	var wall := Vector3(normal.x, 0.0, normal.z).normalized()
	if get_forward().cross(Vector3.UP).dot(wall) * _side < 0.0:
		_side *= 0.3
	var into := -wall.dot(way)
	if into <= 0.0:
		return
	if into > HEAD_ON:
		speed *= -0.15
		return
	var delta := body.get_physics_process_delta_time()
	speed *= 1.0 - into * 2.2 * delta
	turn_body(-signf(way.cross(normal).y) * into * 2.4 * delta * signf(speed))

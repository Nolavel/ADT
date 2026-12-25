# =============================================================================
# hover_car.gd — HoverCar: a car one gets into, on the road or above it.
#
# ON THE ROAD it hugs the ground and steers like a car (RoadDrive). Space takes it
# off, and it stays in the air at the height it was left at, turning on the spot
# if need be; brought down again it settles onto the road by itself.
#
# Getting in is sitting down at the wheel, seen from outside like everybody else.
# One gets out near the ground and nearly standing. Left alone it comes down.
#
# Nobody owns one: it reads whoever takes the wheel, and the meter runs. When the eye is
# empty it rolls to a stop, or comes down and does.
# =============================================================================
extends HoverBase
class_name HoverCar

const RIDE_HEIGHT: float = 0.34
## Below this over the ground and not climbing it is on the road.
const ROAD_HEIGHT: float = 1.6
const AIR_ACCELERATION: float = 14.0
const AIR_BRAKING: float = 18.0
const AIR_TURN: float = 1.5
const BANK: float = 0.32
const NOSE: float = 0.10
## Slower than this, and this near the ground, one can get out.
const GET_OUT_SPEED: float = 1.5
const GET_OUT_HEIGHT: float = 1.2
const SETTLE_SPEED: float = 5.0
const DETAIL_RANGE: float = 320.0
const HALF: Vector2 = Vector2(1.0, 2.35)
const SEAT: float = 0.30

@export var livery: Color = Color("b98a1e")
@export var is_taxi: bool = false

var driver_seat: Seats
var _drive: RoadDrive
var _reader := IrisAccess.new()
var _is_paid_for: bool = false
var _metres: float = 0.0

## The one the player has at the moment: getting in again costs nothing.
static var _rented: HoverCar = null

var _is_flying: bool = false
var _driver: CharacterBody3D = null
var _beam: SpotLight3D
## Nobody is in it and it stands: nothing to work out until somebody gets in.
var _is_settled: bool = false


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_physics_priority = Carriage.BEFORE_PASSENGERS
	collision_layer = CollisionLayers.WALL
	collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR | CollisionLayers.CHARACTERS
	add_to_group(StreetTraffic.ROAD_OBSTACLES)
	_drive = RoadDrive.new(self)
	_drive.half = HALF
	_drive.ride_height = RIDE_HEIGHT
	_drive.ran_over.connect(_on_ran_over)

	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF.x * 2.0, 1.15, HALF.y * 2.0)
	collider.shape = box
	collider.position.y = 0.72
	add_child(collider)

	var body := CarShapes.get_open_car(is_taxi).furnish(self)
	body.set_instance_shader_parameter(&"livery", livery)
	body.visibility_range_end = DETAIL_RANGE * 3.0
	_add_seats()
	_beam = SpotLight3D.new()
	_beam.transform = Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.0, 0.7, -HALF.y))
	_beam.light_color = CarShapes.HEAD
	_beam.light_energy = 6.0
	_beam.spot_range = 32.0
	_beam.spot_angle = 34.0
	_beam.visible = false
	add_child(_beam)
	_reader.label = IrisAccess.make_sign("", 0.0034, 30.0)
	_reader.label.position = Vector3(0.0, 1.95, 0.4)
	_reader.label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_reader.add_child(_reader.label)
	add_child(_reader)


func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var turn := 0.0
	var climb := 0.0
	if _driver != null and _is_paid_for and PlayerState.mode == PlayerState.Mode.HOVER:
		_run_the_meter(delta)
		## The axis counts screen-wise: forward is negative.
		throttle = -InputSystems.get_move_axis().y
		turn = InputSystems.get_move_axis().x
		climb = clampf(InputSystems.get_hover_vertical_axis() + _border_vertical_bias, -1.0, 1.0)
	else:
		if _driver != null:
			## The meter has cut it off: it still steers, and brakes by itself.
			turn = InputSystems.get_move_axis().x
			throttle = -0.5 * clampf(_drive.speed, -1.0, 1.0)
		if _is_flying:
			climb = -0.35
	if climb > 0.0:
		_is_flying = true
	if _is_flying:
		_fly(throttle, turn, climb, delta)
	elif _driver != null or absf(_drive.speed) > 0.01 or not _is_settled:
		_drive.tick(throttle, turn, delta)
		_is_settled = _driver == null and absf(velocity.y) < 0.02 and is_zero_approx(_drive.speed)
	driver_seat.is_locked = absf(_drive.speed) > GET_OUT_SPEED or _drive.ground_below > GET_OUT_HEIGHT
	driver_seat.pace = clampf(absf(_drive.speed) / max_speed, 0.0, 1.0)


func _fly(throttle: float, turn: float, climb: float, delta: float) -> void:
	_drive.turn_body(turn * AIR_TURN * delta)
	var forward := _drive.get_forward()
	if _border_bias_strength > 0.0 and throttle > 0.0:
		_drive.turn_body(forward.signed_angle_to(_border_bias_dir, Vector3.DOWN) * _border_bias_strength * delta)
	var rate := AIR_ACCELERATION if throttle * _drive.speed >= 0.0 else AIR_BRAKING
	if is_zero_approx(throttle):
		_drive.speed = move_toward(_drive.speed, 0.0, AIR_BRAKING * 0.35 * delta)
	else:
		_drive.speed = move_toward(_drive.speed, throttle * (max_speed if throttle > 0.0 else 10.0), rate * absf(throttle) * delta)
	var rise := move_toward(velocity.y, climb * vertical_speed, vertical_speed * 2.5 * delta)
	velocity = forward * _drive.speed + Vector3.UP * rise
	move_and_slide()
	_drive.meet_what_is_in_the_way()

	_drive.feel_ground()
	var pace := _drive.speed / max_speed
	var right := forward.cross(Vector3.UP)
	_drive.lean((Vector3.UP + right * turn * BANK * clampf(pace * 2.0, 0.25, 1.0)
			+ forward * NOSE * throttle).normalized(), delta)
	if climb <= 0.0 and _drive.ground_below < ROAD_HEIGHT:
		_is_flying = false
		_is_settled = false
		_drive.speed = minf(_drive.speed, _drive.top_speed)


func _add_seats() -> void:
	driver_seat = _add_seat("DriverSeat", Vector3(-0.42, 0.06 + SEAT, 0.12), true)
	driver_seat.outside = Vector2(6.8, 1.45)
	driver_seat.taken.connect(_on_driver_changed)
	driver_seat.left.connect(func(_place: int, _body: CharacterBody3D) -> void: _on_driver_changed(0, null))
	_add_seat("PassengerSeat", Vector3(0.42, 0.06 + SEAT, 0.12), false)
	_add_seat("RearLeft", Vector3(-0.42, 0.10 + SEAT, 1.05), false)
	_add_seat("RearRight", Vector3(0.42, 0.10 + SEAT, 1.05), false)


## One gets in from the side the seat is on, off the ground.
func _add_seat(title: String, at: Vector3, has_controls: bool) -> Seats:
	var seat := Seats.new([Transform3D(Basis.IDENTITY, at)])
	seat.name = title
	seat.height = SEAT
	seat.leans = true
	seat.has_controls = has_controls
	## To the wheel one gets from either side, and out on whichever has room.
	seat.reach = 2.6 if has_controls else 0.8
	seat.beside = Vector3(signf(at.x) * 1.55 - at.x, SEAT - at.y - RIDE_HEIGHT, 0.0)
	seat.other_side = Vector3(-signf(at.x) * 1.55 - at.x, SEAT - at.y - RIDE_HEIGHT, 0.0)
	add_child(seat)
	seat.taken.connect(func(_place: int, body: CharacterBody3D) -> void: add_collision_exception_with(body))
	seat.left.connect(func(_place: int, body: CharacterBody3D) -> void: remove_collision_exception_with(body))
	return seat


func _run_the_meter(delta: float) -> void:
	_metres += absf(_drive.speed) * delta
	if _metres < IrisRecords.FARES.car_metres:
		return
	_metres = 0.0
	_reader.price = 1
	_is_paid_for = _reader.read(_driver) == IrisRecords.Answer.PASS


func _on_driver_changed(_place: int, body: CharacterBody3D) -> void:
	_driver = body if body != null and body.is_in_group(&"player") else null
	if _driver != null and (_rented != self or not _is_paid_for):
		_reader.price = IrisRecords.FARES.car
		_is_paid_for = _reader.read(_driver) == IrisRecords.Answer.PASS
		_metres = 0.0
		_rented = self
	_beam.visible = _driver != null
	if _driver != null:
		PlayerState.current_hover = self
		PlayerState.set_mode(PlayerState.Mode.HOVER)
	elif PlayerState.current_hover == self:
		PlayerState.current_hover = null
		PlayerState.set_mode(PlayerState.Mode.ON_FOOT)


func _on_ran_over(body: CharacterBody3D, at_speed: float) -> void:
	if _driver != null:
		_driver.report_run_over(body, at_speed)

# =============================================================================
# hover_car.gd — HoverCar: a car one gets into. It has no wheels, none has.
#
# Standing it hangs a hand over its pad. Space takes it off, and it stays in the air at
# the height it was left at, turning on the spot if need be; brought down again it
# settles by itself (HoverDrive).
#
# Getting in is sitting down at the controls, seen from outside like everybody else.
# One gets out near a floor and nearly standing. Left alone it comes down.
#
# Nobody owns one: it reads whoever takes the controls, and the meter runs. When the eye
# is empty it slows to a stop, or comes down and does.
# =============================================================================
extends HoverBase
class_name HoverCar

const RIDE_HEIGHT: float = 0.42
## Slower than this, and this near the ground, one can get out.
const GET_OUT_SPEED: float = 1.5
const GET_OUT_HEIGHT: float = 1.2
const DETAIL_RANGE: float = 320.0
const HALF: Vector2 = Vector2(1.0, 2.35)
## Between the engines, one gets in and out beside them.
const SEAT: float = 0.30

@export var livery: Color = Color("b98a1e")
@export var is_taxi: bool = false

var driver_seat: Seats
var _drive: HoverDrive
var _reader := IrisAccess.new()
var _is_paid_for: bool = false
var _metres: float = 0.0

## The one the player has at the moment: getting in again costs nothing.
static var _rented: HoverCar = null

var _driver: CharacterBody3D = null
var _beam: SpotLight3D
var _door_left: MeshInstance3D = null
var _door_right: MeshInstance3D = null
var _yoke: MeshInstance3D = null
var _door_left_open: float = 0.0
var _door_right_open: float = 0.0
## Negative = auto (proximity/seated), 0.0..1.0 = forced open amount.
var _door_override: float = -1.0
var _yoke_roll: float = 0.0
## Nobody is in it and it stands: nothing to work out until somebody gets in.
var _is_settled: bool = false


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_physics_priority = Carriage.BEFORE_PASSENGERS
	collision_layer = CollisionLayers.WALL
	collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR | CollisionLayers.CHARACTERS
	_drive = HoverDrive.new(self)
	_drive.half = HALF
	_drive.ride_height = RIDE_HEIGHT
	_drive.top_speed = 12.0
	_drive.air_speed = max_speed
	_drive.climb_speed = vertical_speed
	_drive.ran_over.connect(_on_ran_over)

	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF.x * 2.0, 1.15, HALF.y * 2.0)
	collider.shape = box
	collider.position.y = 0.72
	add_child(collider)
	for part: Array in [[HoverShapes.JET, HoverShapes.JET_AT], [HoverShapes.WING, HoverShapes.WING_AT]]:
		var shape := BoxShape3D.new()
		shape.size = part[0]
		for side: float in [-1.0, 1.0]:
			var beside := CollisionShape3D.new()
			beside.shape = shape
			beside.position = (part[1] as Vector3) * Vector3(side, 1.0, 1.0)
			add_child(beside)

	var body := HoverShapes.get_open_car(is_taxi).furnish(self)
	body.set_instance_shader_parameter(&"livery", livery)
	body.visibility_range_end = DETAIL_RANGE * 3.0
	_door_left = HoverShapes.get_open_door(-1.0, is_taxi).furnish(self)
	_door_left.name = "GullwingDoorLeft"
	_door_left.position = Vector3(-HoverShapes.DOOR_HINGE.x, HoverShapes.DOOR_HINGE.y, HoverShapes.DOOR_HINGE.z)
	_door_left.set_instance_shader_parameter(&"livery", livery)
	_door_left.visibility_range_end = DETAIL_RANGE
	_door_right = HoverShapes.get_open_door(1.0, is_taxi).furnish(self)
	_door_right.name = "GullwingDoorRight"
	_door_right.position = HoverShapes.DOOR_HINGE
	_door_right.set_instance_shader_parameter(&"livery", livery)
	_door_right.visibility_range_end = DETAIL_RANGE
	var yoke_mount := Node3D.new()
	yoke_mount.name = "SteeringYokeMount"
	yoke_mount.transform = Transform3D(Basis(Vector3.RIGHT, HoverShapes.YOKE_TILT), HoverShapes.YOKE_AT)
	add_child(yoke_mount)
	_yoke = HoverShapes.get_yoke().furnish(yoke_mount)
	_yoke.name = "SteeringYoke"
	_yoke.visibility_range_end = 55.0
	_add_seats()
	_beam = SpotLight3D.new()
	_beam.transform = Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.0, 0.7, -HALF.y - 0.15))
	_beam.light_color = HoverShapes.HEAD
	_beam.light_energy = 6.0
	_beam.spot_range = 32.0
	_beam.spot_angle = 34.0
	_beam.visible = false
	add_child(_beam)
	_reader.label = IrisAccess.make_sign("", 0.0034, 30.0)
	_reader.label.position = Vector3(0.0, 2.02, 0.35)
	_reader.label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_reader.add_child(_reader.label)
	add_child(_reader)


## Force upward gullwing doors open/closed (0..1), or pass -1 for automatic proximity mode.
func set_doors_open_override(amount: float) -> void:
	_door_override = clampf(amount, -1.0, 1.0)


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
		if _drive.is_flying:
			climb = -0.35
	if _border_bias_strength > 0.0 and throttle > 0.0 and _drive.is_flying:
		_drive.turn_body(_drive.get_forward().signed_angle_to(_border_bias_dir, Vector3.DOWN) * _border_bias_strength * delta)
	if _driver != null or _drive.is_flying or absf(_drive.speed) > 0.01 or not _is_settled:
		_drive.steer(throttle, turn, climb, delta)
		_is_settled = _driver == null and not _drive.is_flying and absf(velocity.y) < 0.02 and is_zero_approx(_drive.speed)
		_show_to_others(not _is_settled)
	_update_doors_and_yoke(turn, delta)
	driver_seat.is_locked = absf(_drive.speed) > GET_OUT_SPEED or _drive.ground_below > GET_OUT_HEIGHT
	driver_seat.pace = clampf(absf(_drive.speed) / max_speed, 0.0, 1.0)


func _update_doors_and_yoke(turn: float, delta: float) -> void:
	var target_l: float = 0.0
	var target_r: float = 0.0
	if _door_override >= 0.0:
		target_l = _door_override
		target_r = _door_override
	elif _driver == null and absf(_drive.speed) <= GET_OUT_SPEED and _drive.ground_below <= GET_OUT_HEIGHT:
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player != null:
			var local_p: Vector3 = to_local(player.global_position)
			if local_p.length() < 4.2 and absf(local_p.y) < 2.2:
				if local_p.x <= 0.4:
					target_l = 1.0
				if local_p.x >= -0.4:
					target_r = 1.0
	var rate: float = 1.0 - exp(-5.0 * delta)
	_door_left_open = lerpf(_door_left_open, target_l, rate)
	_door_right_open = lerpf(_door_right_open, target_r, rate)
	if _door_left != null:
		_door_left.rotation.z = -_door_left_open * HoverShapes.DOOR_MAX_ANGLE
	if _door_right != null:
		_door_right.rotation.z = _door_right_open * HoverShapes.DOOR_MAX_ANGLE
	if _yoke != null:
		_yoke_roll = lerpf(_yoke_roll, -turn * 0.62, 1.0 - exp(-10.0 * delta))
		_yoke.rotation.z = _yoke_roll


## Whoever keeps to a lane looks out for it while it is not parked.
func _show_to_others(is_about: bool) -> void:
	if is_about and not is_in_group(AirTraffic.AIR_OBSTACLES):
		add_to_group(AirTraffic.AIR_OBSTACLES)
	elif not is_about and is_in_group(AirTraffic.AIR_OBSTACLES):
		remove_from_group(AirTraffic.AIR_OBSTACLES)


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
	## Between the wing and the jet, whichever row it is.
	var door := minf(0.4 - at.z, 0.0)
	seat.beside = Vector3(signf(at.x) * 1.55 - at.x, SEAT - at.y - RIDE_HEIGHT, door)
	seat.other_side = Vector3(-signf(at.x) * 1.55 - at.x, SEAT - at.y - RIDE_HEIGHT, door)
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

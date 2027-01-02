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
#
# Whoever runs for their life leaves it with the doors up and the meter paid (leave_open()).
# =============================================================================
extends HoverBase
class_name HoverCar

const GROUP: StringName = &"hover_cars"
const RIDE_HEIGHT: float = 0.42
## Slower than this, and this near the ground, one can get out.
const GET_OUT_SPEED: float = 1.5
const GET_OUT_HEIGHT: float = 1.2
const COACH := preload("res://assets/vehicles/blackrock.glb")
const FINISH := preload("res://vfx/shaders/coachwork.gdshader")
const NEAR := 32.0
const MID := 110.0
const FAR := 960.0
const BAND := 2.0
static var _paint: ShaderMaterial
var _near: Node3D
var _cruise: MeshInstance3D
var _horizon: MeshInstance3D
var _sign: MeshInstance3D
var _level := -1
const HALF: Vector2 = Vector2(1.0, 2.35)
## Between the engines, one gets in and out beside them.
const SEAT: float = 0.30

@export var livery: Color = Color("b98a1e")
@export var is_taxi: bool = false
## It stands in a workshop: nobody had paid for that.
var is_in_for_repair: bool = false

var driver_seat: Seats
var _drive: HoverDrive
var _reader := IrisAccess.new()
var _is_paid_for: bool = false
## Metres on the eye of whoever has run from it, and for how long its doors stay up, seconds.
const PAID_BY_ANOTHER: float = 900.0
var _open_for: float = 0.0
var _metres: float = 0.0

## The one the player has at the moment: getting in again costs nothing.
static var _rented: HoverCar = null

var _driver: CharacterBody3D = null
var _doors: Array[MeshInstance3D] = []
var _lift := Vector4.ZERO
var _yoke: MeshInstance3D
var _pedestrian: Node3D
var _beam: SpotLight3D
## There from the first time somebody flies it.
var _trail: HoverTrail = null
## Nobody is in it and it stands: nothing to work out until somebody gets in.
var _is_settled: bool = false


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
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
	_drive.air_acceleration = 17.0
	_drive.air_braking = 30.0
	_drive.air_turn = 2.1
	_drive.air_turn_slow = 3.0
	_drive.air_turn_ease = 16.0
	_drive.brake_turn = 1.4
	_drive.air_grip = 4.2
	_drive.catches = 0.85
	_drive.bank = 0.80
	_drive.nose = 0.17
	_drive.lean_rate = 7.0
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

	var model := COACH.instantiate()
	add_child(model)
	_near = Node3D.new()
	model.add_child(_near)
	_cruise = model.get_node("Cruise")
	_horizon = model.get_node("Horizon")
	_sign = model.get_node("CabSign")
	_yoke = model.get_node("Controls")
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = FINISH
	for i in 4:
		_doors.append(model.get_node("Leaf%d" % i))
	for part in model.get_children():
		if part is MeshInstance3D:
			var mesh := part as MeshInstance3D
			if mesh != _cruise and mesh != _horizon and mesh != _sign:
				mesh.reparent(_near, false)
			mesh.set_surface_override_material(0, _paint)
			mesh.set_instance_shader_parameter(&"livery", livery)
			mesh.set_instance_shader_parameter(&"checks", is_taxi and (mesh in _doors or mesh == _cruise))
			mesh.set_instance_shader_parameter(&"cruise", mesh == _cruise)
	_set_level(0)
	_process(0.0)
	_add_seats()
	_beam = SpotLight3D.new()
	_beam.transform = Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.0, 0.7, -HALF.y))
	_beam.light_color = HoverShapes.HEAD
	_beam.light_energy = 6.0
	_beam.spot_range = 32.0
	_beam.spot_angle = 34.0
	_beam.visible = false
	add_child(_beam)
	_reader.scanner_offset = Vector3(0.0, 1.82, 0.4)
	_reader.label = IrisAccess.make_sign("", 0.0034, 30.0)
	_reader.label.position = Vector3(0.0, 1.95, 0.4)
	_reader.label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_reader.add_child(_reader.label)
	add_child(_reader)


## One decision for the whole car. Keep all hinges alive across LOD changes.
func _process(delta: float) -> void:
	if _trail != null:
		_trail.follow(get_global_transform_interpolated(), velocity.length() if _driver != null and _drive.is_flying else 0.0, delta)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var d := global_position.distance_squared_to(camera.global_position)
	var close := NEAR + (BAND if _level == 0 else -BAND)
	var medium := MID + (BAND if _level <= 1 else -BAND)
	if d < close * close:
		_set_level(0)
	elif d < medium * medium:
		_set_level(1)
	elif d < FAR * FAR:
		_set_level(2)
	else:
		_set_level(3)


func _set_level(level: int) -> void:
	if level == _level:
		return
	_level = level
	_near.visible = level == 0
	_cruise.visible = level == 1
	_horizon.visible = level == 2
	_sign.visible = is_taxi and level < 2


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
	driver_seat.is_locked = absf(_drive.speed) > GET_OUT_SPEED or _drive.ground_below > GET_OUT_HEIGHT
	_update_doors(delta)
	if turn != 0.0 or not is_zero_approx(_yoke.rotation.z):
		_yoke.rotation.z = move_toward(_yoke.rotation.z, -turn * 0.55, 3.5 * delta)
	if _driver != null:
		driver_seat.hold_wheel(_yoke.transform, HoverShapes.YOKE_GRIP.length(), 0.0, HoverShapes.YOKE_GRIP.angle())
	driver_seat.pace = clampf(absf(_drive.speed) / max_speed, 0.0, 1.0)


## Only the approached rail lifts. The seat still owns boarding and the exit check.
func _update_doors(delta: float) -> void:
	if not is_instance_valid(_pedestrian):
		_pedestrian = get_tree().get_first_node_in_group("player") as Node3D
	if _open_for > 0.0:
		_open_for -= delta
		if _driver == null:
			_beam.visible = _open_for > 0.0
			for i in 4:
				_lift[i] = move_toward(_lift[i], 1.0 if i < 2 else 0.0, delta * 2.2)
				_doors[i].rotation.z = (-1.0 if i % 2 == 0 else 1.0) * 1.94 * smoothstep(0.0, 1.0, _lift[i])
			return
	var at := Vector2.ZERO
	if _pedestrian != null and global_position.distance_squared_to(_pedestrian.global_position) < 10.0:
		at = _get_doorway()
	if at.x == 0.0 and _lift == Vector4.ZERO:
		return
	for i in 4:
		var rail := -1.0 if i % 2 == 0 else 1.0
		var near_row := at.y > 0.20 if i >= 2 else at.y < 0.33
		_lift[i] = move_toward(_lift[i], 1.0 if at.x == rail and near_row else 0.0, delta * 2.2)
		_doors[i].rotation.z = rail * 1.94 * smoothstep(0.0, 1.0, _lift[i])


## Before which door somebody stands: -1 on the left, 1 on the right, 0 nowhere, and how far
## back along that side. It is the door of their seat until they are through it, in or out.
func _get_doorway() -> Vector2:
	var sitting := Sitting.of(_pedestrian as CharacterBody3D)
	if sitting.is_on_the_way() and sitting.seats.get_parent() == self:
		var from := sitting.seats.transform * sitting.get_beside()
		return Vector2(signf(from.x), sitting.seats.places[0].origin.z)
	if PlayerState.mode != PlayerState.Mode.ON_FOOT or sitting.is_sitting() or driver_seat.is_locked \
			or _drive.is_flying or absf(_drive.speed) >= 0.15:
		return Vector2.ZERO
	var at := to_local(_pedestrian.global_position)
	if absf(at.x) > 0.9 and absf(at.x) < 2.65 and at.z > -1.12 and at.z < 1.39 and absf(at.y) < 1.1:
		return Vector2(signf(at.x), at.z)
	return Vector2.ZERO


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


## Stands there, nobody in it, and could be on its way.
func can_be_left() -> bool:
	return not is_in_for_repair and _driver == null and _is_settled and not _drive.is_flying and _open_for <= 0.0


## Somebody had paid for it, and has run. Its lamps are on, its front doors up.
func leave_open(seconds: float) -> void:
	_open_for = seconds
	_reader.say("PAID", IrisAccess.GOOD, seconds)


func _run_the_meter(delta: float) -> void:
	_metres += absf(_drive.speed) * delta
	if _metres < IrisRecords.FARES.car_metres:
		return
	_metres = 0.0
	_reader.price = 1
	_is_paid_for = _reader.read(_driver) == IrisRecords.Answer.PASS


func _on_driver_changed(_place: int, body: CharacterBody3D) -> void:
	_driver = body if body != null and body.is_in_group(&"player") else null
	if _driver != null and _open_for > 0.0:
		_open_for = 0.0
		_is_paid_for = true
		_metres = -PAID_BY_ANOTHER
		_rented = self
		_reader.say("PAID", IrisAccess.GOOD)
		_driver.take_without_paying(global_position)
	elif _driver != null and (_rented != self or not _is_paid_for):
		_reader.price = IrisRecords.FARES.car
		_is_paid_for = _reader.read(_driver) == IrisRecords.Answer.PASS
		_metres = 0.0
		_rented = self
	_beam.visible = _driver != null
	if _driver != null:
		if _trail == null:
			_trail = HoverTrail.new()
			for side: float in [-1.0, 1.0]:
				_trail.engines.append(HoverShapes.JET_AT * Vector3(side, 1.0, 1.0) + Vector3(0.0, 0.0, HoverShapes.JET.z * 0.5))
			add_child(_trail)
		PlayerState.current_hover = self
		PlayerState.set_mode(PlayerState.Mode.HOVER)
	elif PlayerState.current_hover == self:
		PlayerState.current_hover = null
		PlayerState.set_mode(PlayerState.Mode.ON_FOOT)


func _on_ran_over(body: CharacterBody3D, at_speed: float) -> void:
	if _driver != null:
		_driver.report_run_over(body, at_speed)

extends HoverBase

# PO-24. This coupe belongs to the F6 world only. The city still owns all input,
# seating, character motion, camera and streaming. The shoe points are measured
# from the GLB. Four hits on a level deck and a free exit are separate conditions.
const Rig := preload("res://tools/ordinata/ordinata_rig.gd")
const CLEARANCE := 0.30
const EXIT := Vector3(-2.08, -CLEARANCE, 0.06)
const SEAT := Vector3(-0.365, 0.2595, 0.082)
const SHOE_X := 0.574
const SOLE := Vector3(0.204, 0.06, 0.344)
const STATIONS := [-1.414, 1.38]

var visitor: CharacterBody3D
var driver_seat: PilotSeat
var _drive: HoverDrive
var _rig: Rig
var _pilot: CharacterBody3D
var _stowed := 0.0
var _trail: HoverTrail
var _soles: Array[CollisionShape3D] = []
var _exit_probe := CapsuleShape3D.new()


# Only offer the yoke through the left door. Leave enough time for the catch
# to release and the tread to level before the standard sitting animation.
class PilotSeat extends Seats:
	var accessible := false
	var leaving := false
	var door_ready := false

	func find(point: Vector3, look: Vector3) -> int:
		var at := to_local(point)
		if not accessible or at.x >= -0.9 or absf(at.z) > 0.74:
			return -1
		return super.find(point, look)

	func prepare_to_leave() -> bool:
		leaving = true
		return door_ready


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_physics_priority = Carriage.BEFORE_PASSENGERS
	collision_layer = CollisionLayers.WALL
	collision_mask = CollisionLayers.ON_FOOT
	_drive = HoverDrive.new(self)
	_drive.ride_height = CLEARANCE
	_drive.half = Vector2(1.02, 2.28)
	_drive.top_speed = 12.0
	_drive.air_speed = max_speed
	_drive.climb_speed = vertical_speed
	# The coupe uses the city's inertial turns with a shallower bank for the low canopy.
	_drive.air_acceleration = 17.0
	_drive.air_braking = 30.0
	_drive.air_turn = 2.1
	_drive.air_turn_slow = 3.0
	_drive.air_turn_ease = 16.0
	_drive.brake_turn = 1.4
	_drive.air_grip = 4.2
	_drive.catches = 0.85
	_drive.bank = 0.67
	_drive.nose = 0.12
	_drive.ran_over.connect(_on_ran_over)
	_exit_probe.height = 1.84
	_exit_probe.radius = 0.36
	_rig = Rig.new($Model)
	_box(Vector3(0, 0.50, 0), Vector3(1.96, 1.01, 4.55))
	_box(Vector3(0, 1.05, 0.10), Vector3(1.34, 0.57, 1.94))
	for x: float in [-1.0, 1.0]:
		for z: float in STATIONS:
			var track := 1.095 if z < 0.0 else 1.116
			_box(Vector3(x * track, 0.375, z), Vector3(0.75, 0.64, 0.81))
			_soles.append(_box(Vector3(x * SHOE_X, -CLEARANCE + SOLE.y * 0.5, z), SOLE))
	driver_seat = PilotSeat.new([Transform3D(Basis.IDENTITY, SEAT)])
	driver_seat.name = "DriverSeat"
	driver_seat.height = 0.32
	driver_seat.has_controls = true
	driver_seat.leans = true
	driver_seat.reach = 2.52
	driver_seat.beside = EXIT - SEAT + Vector3.UP * driver_seat.height
	driver_seat.outside = Vector2(5.75, 1.42)
	driver_seat.chase_fov = 54.0
	driver_seat.cockpit_eyes = Vector3(0.0, 0.862, -0.113)
	driver_seat.taken.connect(_on_taken)
	driver_seat.left.connect(_on_left)
	add_child(driver_seat)


func _process(delta: float) -> void:
	if _trail != null:
		var speed := velocity.length() if _pilot != null and _drive.is_flying else 0.0
		_trail.follow(get_global_transform_interpolated(), speed, delta)


func _physics_process(delta: float) -> void:
	if visitor == null:
		return
	var driving := _pilot != null
	if not driving and _stowed == 0.0 and global_position.distance_squared_to(
			visitor.global_position) > 3600.0:
		return
	var at := to_local(visitor.global_position)
	var door := 0.0
	var seated := driving and not Sitting.of(_pilot).is_on_the_way()
	if driving:
		if not seated or driver_seat.leaving:
			door = -1.0
	elif _stowed == 0.0 and PlayerState.mode == PlayerState.Mode.ON_FOOT:
		if absf(at.x) < 2.75 and absf(at.z) < 1.12 and absf(at.y) < 1.3:
			door = signf(at.x)
	_rig.doors(door, delta)
	driver_seat.accessible = not driving and _rig.open_left()
	driver_seat.door_ready = _rig.open_left()
	var demand := Vector3.ZERO
	var enabled := seated and not driver_seat.leaving and _rig.sealed()
	if enabled and PlayerState.mode == PlayerState.Mode.HOVER:
		var axis := InputSystems.get_move_axis()
		# Screen forward is negative Y. Demand is right, climb, forward.
		demand = Vector3(axis.x, clampf(InputSystems.get_hover_vertical_axis()
				+ _border_vertical_bias, -1.0, 1.0), -axis.y)
	elif not driving and _drive.is_flying:
		demand.y = -0.35
	_advance(demand, delta)
	_rig.vector_thrust(_stowed, demand, _drive.is_flying, delta)
	_rig.controls(driver_seat, seated and not driver_seat.leaving, demand.x, demand.y, delta)
	if driving or Engine.get_physics_frames() % 30 == 0:
		_rig.instruments(global_transform, velocity.length())
	driver_seat.pace = clampf(absf(_drive.speed) / max_speed, 0.0, 1.0)
	driver_seat.is_locked = not seated or _stowed > 0.0 or not _safe_exit()
	if driver_seat.leaving and seated:
		if driver_seat.is_locked:
			driver_seat.leaving = false
		elif driver_seat.door_ready:
			Sitting.of(_pilot).stand()


func _advance(demand: Vector3, delta: float) -> void:
	# Do not drag the feet on takeoff, or deploy them over a gap in the deck.
	var launch := demand.z != 0.0 or demand.y > 0.0
	if _stowed == 0.0 and not launch:
		return
	var deck := INF
	if not launch and not _drive.is_flying and is_zero_approx(_drive.speed) \
			and absf(velocity.y) < 0.015:
		deck = _support_plane()
	var settle := is_finite(deck)
	if settle and _stowed == 1.0:
		# The last few millimetres of HoverDrive's spring otherwise freeze at
		# different heights depending on the impact speed and the physics rate.
		global_basis = Basis.looking_at(_drive.get_forward())
		global_position.y = deck + CLEARANCE
	_stowed = move_toward(_stowed, 0.0 if settle else 1.0, delta / 0.36)
	for sole in _soles:
		sole.position.y = -CLEARANCE + SOLE.y * 0.5 + Rig.STOW * _stowed
	if _stowed == 1.0:
		if not is_in_group(AirTraffic.AIR_OBSTACLES):
			add_to_group(AirTraffic.AIR_OBSTACLES)
		if _border_bias_strength > 0.0 and demand.z > 0.0 and _drive.is_flying:
			var angle := _drive.get_forward().signed_angle_to(_border_bias_dir, Vector3.DOWN)
			_drive.turn_body(angle * _border_bias_strength * delta)
		_drive.steer(demand.z, demand.x, demand.y, delta)
	elif _stowed == 0.0:
		velocity = Vector3.ZERO
		if is_in_group(AirTraffic.AIR_OBSTACLES):
			remove_from_group(AirTraffic.AIR_OBSTACLES)


## The feet are rigidly linked. Do not rest on a single hit at a deck edge.
func supported() -> bool:
	return is_finite(_support_plane())


func _support_plane() -> float:
	var height := 0.0
	var lowest := INF
	var highest := -INF
	for sole in _soles:
		var centre := Vector3(sole.position.x, -CLEARANCE, sole.position.z)
		# Use the enclosing rectangle so a chamfer cannot hang off the edge.
		for x: float in [-SOLE.x * 0.5, SOLE.x * 0.5]:
			for z: float in [-SOLE.z * 0.5, SOLE.z * 0.5]:
				var floor_y := _deck_height(centre + Vector3(x, 0.0, z), 0.006)
				if not is_finite(floor_y):
					return INF
				lowest = minf(lowest, floor_y)
				highest = maxf(highest, floor_y)
				if highest - lowest > 0.002:
					return INF
				height += floor_y
	return height / 16.0


func _deck_height(point: Vector3, tolerance: float) -> float:
	var at := to_global(point)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.15,
			at + Vector3.DOWN * 0.15, CollisionLayers.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.position.y - at.y) > tolerance or hit.normal.y < 0.9999:
		return INF
	return hit.position.y


func _safe_exit() -> bool:
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = _exit_probe
	room.collision_mask = CollisionLayers.ON_FOOT
	room.exclude = [get_rid(), _pilot.get_rid()]
	for x: float in [-1.4, -1.74, EXIT.x]:
		var foot := Vector3(x, EXIT.y, EXIT.z)
		if not is_finite(_deck_height(foot, 0.045)):
			return false
		room.transform = Transform3D(Basis.IDENTITY, to_global(foot) + Vector3.UP * 0.96)
		if not get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty():
			return false
	return true


func _on_taken(_place: int, body: CharacterBody3D) -> void:
	add_collision_exception_with(body)
	if body == visitor:
		_pilot = body
		if _trail == null:
			_trail = HoverTrail.new()
			for side in ["L", "R"]:
				var rear: Node3D = $Model.get_node("DuctR" + side)
				_trail.engines.append(rear.position + Vector3(0, -0.06, 0.30))
			add_child(_trail)
		PlayerState.current_hover = self
		PlayerState.set_mode(PlayerState.Mode.HOVER)


func _on_left(_place: int, body: CharacterBody3D) -> void:
	remove_collision_exception_with(body)
	driver_seat.leaving = false
	if _pilot == body:
		_pilot = null
		if PlayerState.current_hover == self:
			PlayerState.current_hover = null
			if PlayerState.mode == PlayerState.Mode.HOVER:
				PlayerState.set_mode(PlayerState.Mode.ON_FOOT)


func _on_ran_over(body: CharacterBody3D, speed: float) -> void:
	if _pilot != null:
		_pilot.report_run_over(body, speed)


func _box(at: Vector3, extent: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = extent
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	add_child(collision)
	return collision

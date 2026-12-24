# =============================================================================
# street_traffic.gd — StreetTraffic
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for what drives in the streets:
# buses with their stops, and everybody else. How many is up to the StreetLine.
#
# WHERE A VEHICLE IS costs a formula (RoadUser), so all of them drive all the time,
# far from the player with one long step for eight short ones.
# WHAT ONE SEES is one MultiMesh per kind. WHAT ONE BUMPS INTO, or walks into, is
# lent near the player: a box for a car, a whole StreetBus for a bus.
#
# People in the road are standing vehicles to the traffic: it brakes for them.
# =============================================================================
class_name StreetTraffic
extends Node3D

const RHYTHM: CityRhythm = preload("res://data/city_rhythm.tres")
## Cars join and leave the traffic no nearer to the player than this, and where there
## is that much room in the lane.
const GARAGE_RANGE: float = 260.0
const GARAGE_GAP: float = 26.0
## Cars nearer than this to the player are solid, and buses can be walked into.
const CAR_RANGE: float = 60.0
const BUS_RANGE: float = 170.0
const RETURN_MARGIN: float = 30.0
## Drawn in every frame up to here, beyond it in one of so many.
const FAR: float = 450.0
const FAR_FRAMES: int = 6
## Metres along a street within which everybody drives tick by tick, as long as the
## street is nearer to the player than that itself.
const NEAR_ON_STREET: float = 700.0
## Who is near enough to be drawn or walked into is worked out this often, ticks.
const NEAR_TICKS: int = 10
const BOARD_TIME: float = 1.0
## Drivers look for people in the road this often, ticks.
const LOOK_TICKS: int = 6
const LOOK_RANGE: float = 90.0
## Somebody this close to the middle of a lane is in its way, metres.
const IN_THE_WAY: float = 1.9
const BUS_SPEED: float = 11.5
## Whatever may stand in the road that is not a person (HoverCar).
const ROAD_OBSTACLES: StringName = &"road_obstacles"
const OBSTACLE_HALF_LENGTH: float = 2.0
## A bus left by its driver goes on by itself when it stands no farther than this
## from a lane and no more askew.
const NEAR_LANE: float = 3.6
const ASKEW: float = 0.9
const AFTER_DRIVER: float = 4.0
## A bus driven by hand serves a stop from this near, metres.
const AT_THE_STOP: float = 5.0
## Kinds after those of CarShapes.
const BUS_KIND: int = 3

var _lanes: Array[TrafficLane] = []
var _users: Array[RoadUser] = []
var _shells: Array[MultiMesh] = []
var _spare_buses: Array[StreetBus] = []
var _spare_boxes: Array[StaticBody3D] = []
## Buses out of their lane, with somebody at the wheel or left standing: BusUser to
## RoadDrive, and to the seconds without a driver.
var _driven: Dictionary = {}
var _alone: Dictionary = {}
var _streets: StreetSystem
var _player: CharacterBody3D = null
## Users within FAR of the player, and per street where the player is along it, or
## how little of it is near: 0 when the whole street is far.
var _near_users: Array[RoadUser] = []
var _eye: Dictionary[StreetLine, float] = {}
var _reach: Dictionary[StreetLine, float] = {}
## People in the road who have no body to be seen by, see CrowdSystem.
var walkers: PackedVector3Array = PackedVector3Array()
var _board_wait: float = 0.0
var _clock: GameClockSystem
## Cars nobody drives at this hour, with the lane they belong to.
var _garage: Array[RoadUser] = []


func _ready() -> void:
	name = "StreetTraffic"
	process_physics_priority = Carriage.BEFORE_PASSENGERS


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_streets = context.get_system(StreetSystem) as StreetSystem
	for street in StreetMap.STREETS:
		if street.road_half <= 0.0:
			continue
		for way: int in [1, -1]:
			var lane := TrafficLane.new(street, way)
			_lanes.append(lane)
			_fill(lane)
		_park_cars(street)
	_build_shells()
	_look_who_is_near()
	for lane in _lanes:
		while _put_away_a_car(lane, 0.0):
			pass
	print("[StreetTraffic] Ready: %d lanes, %d vehicles" % [_lanes.size(), _users.size()])


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % LOOK_TICKS == 0:
		_look_who_is_in_the_road()
	if Engine.get_physics_frames() % NEAR_TICKS == 0:
		_look_who_is_near()
	for lane in _lanes:
		lane.tick(delta, lane.get_at(_eye[lane.street]), _reach[lane.street])
	for user: BusUser in _driven.keys():
		_drive_bus(user, delta)
	for user in _near_users:
		if not _driven.has(user):
			_lend_or_return(user)
	_board_wait -= delta
	if _board_wait <= 0.0:
		_board_wait = BOARD_TIME
		_write_boards()
		for lane in _lanes:
			if not _put_away_a_car(lane, GARAGE_RANGE):
				_take_out_a_car(lane)


func _process(_delta: float) -> void:
	if _shells.is_empty():
		return
	var left := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	for user in _near_users:
		_draw(user, user.speed * left)
	## The rest, a part of them in every frame.
	for i in range(Engine.get_process_frames() % FAR_FRAMES, _users.size(), FAR_FRAMES):
		_draw(_users[i], 0.0)


func _draw(user: RoadUser, behind: float) -> void:
	if user.body is StreetBus or user.is_in_garage:
		return
	var place := user.place(behind)
	if user.kind == BUS_KIND:
		place.origin += place.basis.y * StreetBus.FLOOR_UP
	_shells[user.kind].set_instance_transform(user.instance, place)


func _look_who_is_near() -> void:
	var here := _player.global_position
	for street in StreetMap.STREETS:
		_eye[street] = street.find(here)
		_reach[street] = NEAR_ON_STREET if _is_near(street.get_point(_eye[street]), NEAR_ON_STREET) else 0.0
	_near_users.clear()
	for lane in _lanes:
		if _reach[lane.street] <= 0.0:
			continue
		var eye := lane.get_at(_eye[lane.street])
		for user in lane.users:
			if minf(lane.get_distance(eye, user.at), lane.get_distance(user.at, eye)) < FAR:
				_near_users.append(user)
	## Whatever has a body is somebody's business wherever it has got to.
	for user in _users:
		if user.body != null and not _near_users.has(user):
			_near_users.append(user)


## Whether one gets to the other side there before anything comes: nobody is nearer
## than they go in `seconds`.
func is_clear(street: StreetLine, along: float, seconds: float) -> bool:
	for lane in _lanes:
		if lane.street != street:
			continue
		var at := lane.get_at(along)
		for user in lane.users:
			var ahead := lane.get_distance(user.at, at)
			if ahead < user.length * 0.5 + 3.0 + user.speed * seconds \
					or lane.length - ahead < user.length * 0.5 + 1.5:
				return false
	return true


## Buses somebody can walk into at the moment.
func get_open_buses() -> Array[BusUser]:
	var buses: Array[BusUser] = []
	for user in _users:
		if user.body is StreetBus:
			buses.append(user as BusUser)
	return buses


## The bus that stands open at a stop, or null: a driver may have brought it there as
## well as the timetable.
func get_bus_at(shelter: BusShelter) -> BusUser:
	for user in get_open_buses():
		var bus := user.body as StreetBus
		if not _driven.has(user):
			if user.phase == BusUser.Phase.OPEN and user.get_stop()["shelter"] == shelter:
				return user
			continue
		var at := shelter.global_transform.affine_inverse() * bus.global_transform
		if bus.is_open and at.basis.z.z > 0.85 and absf(at.origin.z) < AT_THE_STOP \
				and at.origin.x < 0.0 and at.origin.x > -AT_THE_STOP - 1.0:
			return user
	return null


# -- By the hour ----------------------------------------------------------

func _get_wanted_cars(lane: TrafficLane) -> int:
	return roundi(lane.street.cars * RHYTHM.traffic.sample(_clock.get_hour_of_day()))


## One car too many at this hour goes home, where nobody sees it.
func _put_away_a_car(lane: TrafficLane, out_of_sight: float) -> bool:
	var cars := lane.users.filter(func(user: RoadUser) -> bool: return not user is BusUser)
	if cars.size() <= _get_wanted_cars(lane):
		return false
	for car: RoadUser in cars:
		if car.body == null and not _is_near(car.place().origin, out_of_sight):
			lane.users.erase(car)
			_garage.append(car)
			car.is_in_garage = true
			_shells[car.kind].set_instance_transform(car.instance, Figures.NOWHERE)
			return true
	return false


func _take_out_a_car(lane: TrafficLane) -> void:
	var cars := lane.users.filter(func(user: RoadUser) -> bool: return not user is BusUser)
	if cars.size() >= _get_wanted_cars(lane):
		return
	for car in _garage:
		if car.lane != lane:
			continue
		var at := randf() * lane.length
		if _is_near(lane.place(at).origin, GARAGE_RANGE) or lane.users.any(func(user: RoadUser) -> bool:
				var gap := lane.get_distance(user.at, at)
				return minf(gap, lane.length - gap) < GARAGE_GAP):
			return
		_garage.erase(car)
		car.is_in_garage = false
		car.at = at
		car.speed = car.wanted_speed * 0.7
		lane.add(car)
		return


func _is_near(point: Vector3, distance: float) -> bool:
	return point.distance_squared_to(_player.global_position) < distance * distance


# -- Who drives -----------------------------------------------------------

func _fill(lane: TrafficLane) -> void:
	var count := lane.street.buses + lane.street.cars
	var random := RandomNumberGenerator.new()
	random.seed = 77 + lane.way
	for i in count:
		var user: RoadUser
		var is_bus := i % ceili(float(count) / lane.street.buses) == 0
		if is_bus:
			user = _make_bus(lane)
		else:
			user = RoadUser.new()
			user.kind = [CarShapes.Kind.SEDAN, CarShapes.Kind.SEDAN, CarShapes.Kind.VAN, CarShapes.Kind.TRUCK][
					random.rand_weighted(PackedFloat32Array([4.0, 2.0, 2.0, 1.2]))]
			user.length = CarShapes.SIZES[user.kind].z
			user.wanted_speed = random.randf_range(11.0, 15.5) * (0.85 if user.kind == CarShapes.Kind.TRUCK else 1.0)
			user.acceleration = 1.1 if user.kind == CarShapes.Kind.TRUCK else random.randf_range(1.5, 2.3)
			user.shift = random.randf_range(-0.25, 0.25)
			user.livery = CarShapes.LIVERIES[random.randi() % CarShapes.LIVERIES.size()]
		user.wanted_speed *= lane.street.pace
		lane.add(user)
		var at := lane.length * (i + 0.3 + 0.0 if is_bus else i + random.randf_range(0.15, 0.7)) / count
		if user is BusUser:
			(user as BusUser).start(at)
		user.at = at
		user.speed = user.wanted_speed * 0.8
		_users.append(user)
	lane.sort()


func _make_bus(lane: TrafficLane) -> BusUser:
	var bus := BusUser.new()
	bus.kind = BUS_KIND
	bus.length = StreetBus.LENGTH
	bus.wanted_speed = BUS_SPEED
	bus.acceleration = 1.2
	bus.braking = 1.6
	bus.stops = _get_stops(lane)
	return bus


func _get_stops(lane: TrafficLane) -> Array[Dictionary]:
	var stops: Array[Dictionary] = []
	var shelters := _streets.get_shelters(lane.street)
	for i in lane.street.stops.size():
		stops.append({
			"at": lane.get_at(lane.street.stops[i]),
			"shelter": shelters[i * 2 + (0 if lane.way > 0 else 1)],
		})
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return stops


## On the strip of level ground beyond the walkway, wherever there is one.
func _park_cars(street: StreetLine) -> void:
	var ground := GroundHeight.new(get_tree())
	var random := RandomNumberGenerator.new()
	random.seed = 4107
	var parked := 0
	var along := 25.0
	while along < street.get_length() and parked < street.parked:
		var side := 1.0 if random.randf() < 0.5 else -1.0
		if street.parked_side != 0:
			side = float(street.parked_side)
		var place := street.place(along, side * (street.get_half_width() + 2.3))
		var is_near_stop := Array(street.stops).any(func(stop: float) -> bool: return absf(stop - along) < 22.0)
		var is_level := [-3.0, 0.0, 3.0].all(func(ahead: float) -> bool:
			return [-1.2, 1.2].all(func(aside: float) -> bool:
				var point := place * Vector3(aside, 0.0, ahead)
				var drop := point.y - ground.at(Vector2(point.x, point.z))
				return drop > 0.0 and drop < 0.95))
		if is_level and not is_near_stop:
			var car := HoverCar.new()
			car.name = "%s_Parked%d" % [street.title.to_pascal_case(), parked]
			car.livery = CarShapes.LIVERIES[random.randi() % CarShapes.LIVERIES.size()]
			if random.randf() < 0.5:
				place.basis = place.basis.rotated(place.basis.y, PI)
			car.transform = Transform3D(Basis(Vector3.UP, place.basis.get_euler().y),
					place.origin + Vector3.UP * 0.4)
			add_child(car)
			parked += 1
			along += street.get_length() / street.parked * random.randf_range(0.4, 1.0)
		along += 9.0


# -- Somebody else at the wheel -------------------------------------------

func _find_user(bus: StreetBus) -> BusUser:
	for user in _users:
		if user.body == bus:
			return user as BusUser
	return null


## The bus leaves its lane and goes where it is driven.
func _on_bus_taken(bus: StreetBus, body: CharacterBody3D) -> void:
	var user := _find_user(bus)
	if user == null or not body.is_in_group(&"player"):
		return
	if not _driven.has(user):
		user.lane.users.erase(user)
		var chassis := CharacterBody3D.new()
		chassis.name = "Chassis"
		chassis.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		chassis.collision_layer = 0
		chassis.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(StreetBus.HALF_WIDTH * 2.0, 1.9, StreetBus.LENGTH)
		collider.shape = box
		collider.position.y = 1.4
		chassis.add_child(collider)
		add_child(chassis)
		chassis.global_transform = bus.global_transform
		chassis.add_collision_exception_with(bus)
		var drive := RoadDrive.new(chassis, [bus.get_rid()])
		drive.half = Vector2(StreetBus.HALF_WIDTH, StreetBus.HALF_LENGTH)
		drive.has_people_inside = true
		drive.ride_height = StreetBus.FLOOR_UP
		drive.top_speed = 18.0
		drive.reverse_speed = 4.0
		drive.acceleration = 2.8
		drive.braking = 6.5
		drive.turning_radius = 9.0
		drive.grip = 4.2
		drive.speed = user.speed
		drive.ran_over.connect(func(victim: CharacterBody3D, at_speed: float) -> void:
			if bus.driver_seat.get_sitter(0) == _player:
				_player.report_run_over(victim, at_speed))
		_driven[user] = drive
	_alone.erase(user)


func _drive_bus(user: BusUser, delta: float) -> void:
	var drive := _driven[user] as RoadDrive
	var bus := user.body as StreetBus
	var is_player_driving := bus.driver_seat.get_sitter(0) == _player
	var throttle := 0.0
	var turn := 0.0
	if is_player_driving:
		throttle = -InputSystems.get_move_axis().y
		turn = InputSystems.get_move_axis().x
		if InputSystems.is_jump_just_pressed() and absf(drive.speed) < 0.6:
			user.wants_doors = not user.wants_doors
		if absf(drive.speed) > 1.0:
			user.wants_doors = false
	elif not is_zero_approx(drive.speed):
		throttle = -signf(drive.speed)
	drive.tick(0.0 if user.doors > 0.0 else throttle, turn, delta)
	user.speed = drive.speed
	bus.move_to(drive.body.global_transform)
	user.move_doors(delta, bus.is_doorway_taken())
	bus.set_doors(user.doors)
	bus.driver_seat.pace = absf(drive.speed) / drive.top_speed
	if Engine.get_physics_frames() % 6 == 0:
		bus.set_desk("%d KM/H" % roundi(absf(drive.speed) * 3.6))
	if not is_player_driving:
		_let_bus_go(user, drive, bus, delta)


## Without a driver it goes on by itself if a lane is at hand. Otherwise it stands
## there until nobody sees how it gets back.
func _let_bus_go(user: BusUser, drive: RoadDrive, bus: StreetBus, delta: float) -> void:
	var alone: float = _alone.get(user, 0.0) + delta
	_alone[user] = alone
	bus.set_desk("")
	if alone < AFTER_DRIVER or not is_zero_approx(drive.speed):
		return
	var here := bus.global_transform
	here.origin -= here.basis.y * StreetBus.FLOOR_UP
	for lane in _lanes:
		var place := lane.place(lane.get_at(lane.street.find(here.origin)))
		var is_near := place.origin.distance_to(here.origin) < NEAR_LANE
		if is_near and place.basis.z.angle_to(here.basis.z) < ASKEW:
			user.join(lane, here)
			user.stops = _get_stops(lane)
			user.start(user.at)
			_forget_drive(user)
			return
	if bus.global_position.distance_to(_player.global_position) > BUS_RANGE + RETURN_MARGIN and bus.is_empty():
		user.lane.add(user)
		user.start(fposmod(user.lane.get_at(user.lane.street.find(_player.global_position)) + user.lane.length * 0.5, user.lane.length))
		user.lane.sort()
		_forget_drive(user)


func _forget_drive(user: BusUser) -> void:
	(_driven[user] as RoadDrive).body.queue_free()
	_driven.erase(user)
	_alone.erase(user)


# -- What one sees --------------------------------------------------------

func _build_shells() -> void:
	var counts := PackedInt32Array([0, 0, 0, 0])
	for user in _users:
		user.instance = counts[user.kind]
		counts[user.kind] += 1
	for kind in counts.size():
		var shape := _build_bus_shell() if kind == BUS_KIND else CarShapes.get_shape(kind)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = shape.get_mesh()
		multimesh.instance_count = counts[kind]
		_shells.append(multimesh)
		var instance := MultiMeshInstance3D.new()
		instance.name = "Kind%d" % kind
		instance.multimesh = multimesh
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(instance)
	for user in _users:
		var livery := user.livery.srgb_to_linear()
		livery.a = 1.0
		_shells[user.kind].set_instance_custom_data(user.instance, livery)
		_shells[user.kind].set_instance_transform(user.instance, user.place())


## A bus from afar.
func _build_bus_shell() -> MassBuilder:
	var shell := MassBuilder.new()
	shell.box(Vector3(2.9, 1.15, StreetBus.LENGTH), Vector3(0.0, 0.3, 0.0), StreetBus.OCHRE)
	shell.lamp(Vector3(2.86, 1.25, StreetBus.LENGTH - 0.1), Vector3(0.0, 1.5, 0.0), StreetBus.WARM.darkened(0.35), 1.2)
	shell.box(Vector3(2.9, 0.6, StreetBus.LENGTH), Vector3(0.0, 2.42, 0.0), StreetBus.OCHRE.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		shell.lamp(Vector3(0.5, 0.2, 0.06), Vector3(side * 1.02, 0.35, -StreetBus.HALF_LENGTH - 0.05), StreetBus.HEAD, 6.0)
		shell.lamp(Vector3(0.24, 0.42, 0.06), Vector3(side * 1.26, 0.55, StreetBus.HALF_LENGTH + 0.03), StreetBus.TAIL, 4.0)
		for z: float in [-3.4, 3.4]:
			shell.lamp(Vector3(0.5, 0.03, 1.9), Vector3(side * 0.95, -0.31, z), StreetBus.ICE, 2.6)
	return shell


# -- What one bumps into --------------------------------------------------

func _lend_or_return(user: RoadUser) -> void:
	var place := user.place()
	var distance := place.origin.distance_to(_player.global_position)
	var is_bus := user.kind == BUS_KIND
	var near := BUS_RANGE if is_bus else CAR_RANGE
	if user.body == null and distance < near:
		user.body = _get_bus() if is_bus else _get_box(user)
		if is_bus:
			place.origin += place.basis.y * StreetBus.FLOOR_UP
			(user.body as StreetBus).place_at(place)
			(user.body as StreetBus).set_line(user.lane.street.bus_line)
			_shells[BUS_KIND].set_instance_transform(user.instance,
					Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -500.0, 0.0)))
	elif user.body != null and distance > near + RETURN_MARGIN \
			and not (is_bus and not (user.body as StreetBus).is_empty()):
		user.body.process_mode = Node.PROCESS_MODE_DISABLED
		user.body.visible = false
		if is_bus:
			_spare_buses.append(user.body as StreetBus)
		else:
			_spare_boxes.append(user.body as StaticBody3D)
		user.body = null
	if user.body == null:
		return
	if not is_bus:
		user.body.global_transform = place
		return
	place.origin += place.basis.y * StreetBus.FLOOR_UP
	var bus := user.body as StreetBus
	bus.move_to(place)
	bus.set_doors((user as BusUser).doors)


func _get_bus() -> StreetBus:
	var bus: StreetBus = _spare_buses.pop_back() if not _spare_buses.is_empty() else null
	if bus == null:
		bus = StreetBus.create()
		bus.driver_seat.taken.connect(func(_place: int, body: CharacterBody3D) -> void: _on_bus_taken(bus, body))
		add_child(bus)
	bus.process_mode = Node.PROCESS_MODE_INHERIT
	bus.visible = true
	return bus


## A car is drawn by its MultiMesh. This is what makes it solid.
func _get_box(user: RoadUser) -> StaticBody3D:
	var box: StaticBody3D = _spare_boxes.pop_back() if not _spare_boxes.is_empty() else null
	if box == null:
		box = StaticBody3D.new()
		box.collision_layer = CollisionLayers.WALL
		box.collision_mask = 0
		box.add_child(CollisionShape3D.new())
		add_child(box)
	var shape := BoxShape3D.new()
	shape.size = CarShapes.SIZES[user.kind]
	var collider := box.get_child(0) as CollisionShape3D
	collider.shape = shape
	collider.position.y = shape.size.y * 0.5 + 0.15
	box.process_mode = Node.PROCESS_MODE_INHERIT
	return box


# -- People in the road ---------------------------------------------------

func _look_who_is_in_the_road() -> void:
	for lane in _lanes:
		lane.obstacles.clear()
	if _player == null:
		return
	for node in get_tree().get_nodes_in_group(Carriage.PASSENGERS):
		var body := node as CharacterBody3D
		if body.global_position.distance_to(_player.global_position) > LOOK_RANGE \
				or Carriage.carrying(body) != null \
				or body is NPCBase and (body as NPCBase).is_kept_off_the_road:
			continue
		var street: StreetLine = null
		var along := 0.0
		var on_street := Vector3.ZERO
		for lane in _lanes:
			if lane.street != street:
				street = lane.street
				along = street.find(body.global_position)
				on_street = street.place(along).affine_inverse() * body.global_position
			if absf(on_street.y) < 1.5 and absf(on_street.x - lane.way * lane.aside) < IN_THE_WAY:
				lane.obstacles.append(lane.get_at(along))
	for at in walkers:
		for lane in _lanes:
			var along := lane.street.find(at)
			var aside := (lane.street.place(along).affine_inverse() * at).x
			if absf(aside - lane.way * lane.aside) < IN_THE_WAY:
				lane.obstacles.append(lane.get_at(along))
	for node in get_tree().get_nodes_in_group(ROAD_OBSTACLES):
		_add_vehicle(node as Node3D, OBSTACLE_HALF_LENGTH, 1.0)
	for user: BusUser in _driven:
		_add_vehicle(user.body, StreetBus.HALF_LENGTH - 0.5, StreetBus.HALF_WIDTH)


## Somebody's car or a driven bus in a lane: its nose, its middle and its tail.
func _add_vehicle(vehicle: Node3D, half_length: float, half_width: float) -> void:
	for lane in _lanes:
		var along := lane.street.find(vehicle.global_position)
		if lane.street.get_point(along).distance_to(vehicle.global_position) > 14.0:
			continue
		for ahead: float in [-half_length, 0.0, half_length]:
			var point := vehicle.global_transform * Vector3(0.0, 0.0, ahead)
			var on_street := lane.street.place(along).affine_inverse() * point
			if absf(on_street.y) < 2.0 and absf(on_street.x - lane.way * lane.aside) < half_width + 1.0:
				lane.obstacles.append(lane.get_at(along - on_street.z))


# -- What the boards say --------------------------------------------------

func _write_boards() -> void:
	for lane in _lanes:
		var buses: Array[BusUser] = []
		for user in lane.users:
			if user is BusUser:
				buses.append(user)
		if buses.is_empty():
			continue
		for i in buses[0].stops.size():
			var wait := INF
			for bus in buses:
				wait = minf(wait, bus.get_time_to(i))
			var next: Dictionary = buses[0].stops[(i + 1) % buses[0].stops.size()]
			(buses[0].stops[i]["shelter"] as BusShelter).set_board("%s   %s\n%s" % [
				lane.street.bus_line.get_slice(" ", 0),
				"NOW" if wait < 1.0 else ("%d SEC" % (roundi(wait / 10.0) * 10) if wait < 55.0 else "%d MIN" % roundi(wait / 60.0)),
				(next["shelter"] as BusShelter).title,
			])
		for bus in buses:
			if bus.body != null:
				(bus.body as StreetBus).set_panel((bus.get_stop()["shelter"] as BusShelter).title)

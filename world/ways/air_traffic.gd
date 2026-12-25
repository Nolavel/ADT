# =============================================================================
# air_traffic.gd — AirTraffic
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for what flies between the towers:
# buses with their docks, and everybody else. How many is up to the Airway.
#
# WHERE A HOVER IS costs a formula (Flyer), so all of them fly all the time, far from
# the player with one long step for eight short ones.
# WHAT ONE SEES is one MultiMesh per kind. WHAT ONE BUMPS INTO, or walks into, is
# lent near the player: a box for a car, a whole HoverBus for a bus.
# =============================================================================
class_name AirTraffic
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
## Along its lane, metres: nobody hears a bus from farther (data/sound_bank.tres).
const EARSHOT: float = 150.0
## Cars nearer than this are drawn in full. The shadow of one farther off, high up,
## may still fall before one's feet.
const CLOSE: float = 150.0
const MOST_CLOSE: int = 32
const FAR_SHADER: Shader = preload("res://vfx/shaders/hover_from_afar.gdshader")
## Metres along an airway within which everybody flies tick by tick, as long as the
## airway is nearer to the player than that itself.
const NEAR_ALONG: float = 700.0
## Who is near enough to be drawn or walked into is worked out this often, ticks.
const NEAR_TICKS: int = 10
const BOARD_TIME: float = 1.0
## Drivers look for whoever does not keep to a lane this often, ticks.
const LOOK_TICKS: int = 6
const BUS_SPEED: float = 11.5
## A hover somebody flies by hand (HoverCar).
const AIR_OBSTACLES: StringName = &"air_obstacles"
const OBSTACLE_HALF_LENGTH: float = 2.0
## A bus left by its driver goes back to its lane by itself after that many seconds,
## from no farther than this and if there is nothing on the way.
const AFTER_DRIVER: float = 4.0
const WAY_BACK: float = 160.0
## A bus flown by hand serves a dock from this near, metres.
const AT_THE_DOCK: float = 1.6
## One pad in so many has a car on it, and so far from each other they stand beside a
## path.
const PADS_TAKEN: float = 0.8
const PARKED_EVERY: float = 120.0
## Kinds after those of HoverShapes.
const BUS_KIND: int = 3

var _lanes: Array[AirLane] = []
var _users: Array[Flyer] = []
## All cars and all buses from afar. Of the cars those that are close are in one of
## `_close` instead, by kind, so many of each.
var _cars: MultiMesh = null
var _buses: MultiMesh = null
var _close: Array[MultiMesh] = []
var _close_count := PackedInt32Array([0, 0, 0])
var _spare_buses: Array[HoverBus] = []
var _spare_boxes: Array[StaticBody3D] = []
## Buses out of their lane, with somebody at the wheel or left standing: BusFlyer to
## HoverDrive, and to the seconds without a driver.
var _driven: Dictionary = {}
var _alone: Dictionary = {}
var _ways: WaySystem
var _player: CharacterBody3D = null
## Users within FAR of the player, and per airway where the player is along it, or
## how little of it is near: 0 when all of it is far.
var _near_users: Array[Flyer] = []
var _eye: Dictionary[Airway, float] = {}
var _reach: Dictionary[Airway, float] = {}
var _board_wait: float = 0.0
var _clock: GameClockSystem
## Cars nobody drives at this hour, with the lane they belong to.
var _garage: Array[Flyer] = []


func _ready() -> void:
	add_to_group(Heard.GROUP)
	name = "AirTraffic"
	process_physics_priority = Carriage.BEFORE_PASSENGERS


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_ways = context.get_system(WaySystem) as WaySystem
	for airway in WayMap.AIRWAYS:
		for way in airway.lanes:
			var lane := AirLane.new(airway, way)
			_lanes.append(lane)
			_fill(lane)
	_park_cars()
	_build_shells()
	_look_who_is_near()
	for lane in _lanes:
		while _put_away_a_car(lane, 0.0):
			pass
	print("[AirTraffic] Ready: %d lanes, %d vehicles" % [_lanes.size(), _users.size()])


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % LOOK_TICKS == 0:
		_look_who_is_in_the_way()
	if Engine.get_physics_frames() % NEAR_TICKS == 0:
		_look_who_is_near()
	for lane in _lanes:
		lane.tick(delta, lane.get_at(_eye[lane.airway]), _reach[lane.airway])
	for user: BusFlyer in _driven.keys():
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
	if _cars == null:
		return
	var left := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	_close_count.fill(0)
	for user in _near_users:
		_draw(user, user.speed * left)
	for kind in _close.size():
		_close[kind].visible_instance_count = _close_count[kind]
	## The rest, a part of them in every frame.
	for i in range(Engine.get_process_frames() % FAR_FRAMES, _users.size(), FAR_FRAMES):
		if not _users[i].is_near:
			_draw(_users[i], 0.0)


func _draw(user: Flyer, behind: float) -> void:
	if user.body is HoverBus or user.is_in_garage:
		return
	var place := user.place(behind)
	if user.kind == BUS_KIND:
		_buses.set_instance_transform(user.instance, place)
		return
	var count := _close_count[user.kind]
	var is_close := user.is_near and count < MOST_CLOSE and _is_near(place.origin, CLOSE)
	if is_close:
		_close[user.kind].set_instance_transform(count, place)
		_close[user.kind].set_instance_custom_data(count, _get_paint(user))
		_close_count[user.kind] += 1
	if not is_close:
		_cars.set_instance_transform(user.instance, place.scaled_local(HoverShapes.FROM_AFAR[user.kind]))
	elif not user.is_close:
		_cars.set_instance_transform(user.instance, Figures.NOWHERE)
	user.is_close = is_close


func _get_paint(user: Flyer) -> Color:
	return Color(user.livery.srgb_to_linear(), 1.0)


func _look_who_is_near() -> void:
	var here := _player.global_position
	for airway in WayMap.AIRWAYS:
		_eye[airway] = airway.find(here)
		_reach[airway] = NEAR_ALONG if _is_near(airway.get_point(_eye[airway]), NEAR_ALONG) else 0.0
	for user in _near_users:
		user.is_near = false
	_near_users.clear()
	for lane in _lanes:
		if _reach[lane.airway] <= 0.0:
			continue
		var eye := lane.get_at(_eye[lane.airway])
		for user in lane.users:
			if minf(lane.get_distance(eye, user.at), lane.get_distance(user.at, eye)) < FAR:
				_near_users.append(user)
	## Whatever has a body is somebody's business wherever it has got to.
	for user in _users:
		if user.body != null and not _near_users.has(user):
			_near_users.append(user)
	for user in _near_users:
		user.is_near = true


## Whoever flies within earshot. The faster, the higher and the louder.
func tell(heard: Heard) -> void:
	for user in _near_users:
		if user.is_in_garage:
			continue
		var eye := user.lane.get_at(_eye[user.lane.airway])
		if minf(user.lane.get_distance(eye, user.at), user.lane.get_distance(user.at, eye)) > EARSHOT:
			continue
		var place := user.body.global_transform if _driven.has(user) and user.body != null else user.place()
		var pace := user.speed / maxf(user.wanted_speed, 1.0)
		heard.hum(user.get_instance_id(), &"bus" if user.kind == BUS_KIND else &"car",
				place.origin, place.basis.z.normalized() * -user.speed,
				lerpf(0.4, 1.0, minf(pace, 1.0)), lerpf(0.78, 1.12, pace) + 0.02 * (user.instance % 7 - 3))


## Buses somebody can walk into at the moment.
func get_open_buses() -> Array[BusFlyer]:
	var buses: Array[BusFlyer] = []
	for user in _users:
		if user.body is HoverBus:
			buses.append(user as BusFlyer)
	return buses


## The bus that stands open at a dock, or null: a driver may have brought it there as
## well as the timetable.
func get_bus_at(dock: Dock) -> BusFlyer:
	for user in get_open_buses():
		if not _driven.has(user):
			if user.phase == BusFlyer.Phase.OPEN and user.get_stop()["dock"] == dock:
				return user
		elif (user.body as HoverBus).is_open and _is_at_dock(user.body, dock):
			return user
	return null


func _is_at_dock(bus: Node3D, dock: Dock) -> bool:
	var at := dock.global_transform.affine_inverse() * bus.global_transform
	return at.basis.z.z > 0.97 and absf(at.origin.z) < AT_THE_DOCK and absf(at.origin.y) < 0.8 \
			and absf(at.origin.x + Dock.FROM_BUS) < AT_THE_DOCK


# -- By the hour ----------------------------------------------------------

func _get_wanted_cars(lane: AirLane) -> int:
	return roundi(lane.airway.cars * RHYTHM.traffic.sample(_clock.get_hour_of_day()))


## One car too many at this hour goes home, where nobody sees it.
func _put_away_a_car(lane: AirLane, out_of_sight: float) -> bool:
	var cars := lane.users.filter(func(user: Flyer) -> bool: return not user is BusFlyer)
	if cars.size() <= _get_wanted_cars(lane):
		return false
	for car: Flyer in cars:
		if car.body == null and not _is_near(car.place().origin, out_of_sight):
			lane.users.erase(car)
			_garage.append(car)
			car.is_in_garage = true
			car.is_close = false
			_cars.set_instance_transform(car.instance, Figures.NOWHERE)
			return true
	return false


func _take_out_a_car(lane: AirLane) -> void:
	var cars := lane.users.filter(func(user: Flyer) -> bool: return not user is BusFlyer)
	if cars.size() >= _get_wanted_cars(lane):
		return
	for car in _garage:
		if car.lane != lane:
			continue
		var at := randf() * lane.length
		if _is_near(lane.place(at).origin, GARAGE_RANGE) or lane.users.any(func(user: Flyer) -> bool:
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

func _fill(lane: AirLane) -> void:
	var count := lane.airway.buses + lane.airway.cars
	var random := RandomNumberGenerator.new()
	random.seed = 77 + lane.way
	for i in count:
		var user: Flyer
		var is_bus := lane.airway.buses > 0 and i % ceili(float(count) / lane.airway.buses) == 0
		if is_bus:
			user = _make_bus(lane)
		else:
			user = Flyer.new()
			user.kind = [HoverShapes.Kind.SEDAN, HoverShapes.Kind.SEDAN, HoverShapes.Kind.VAN, HoverShapes.Kind.TRUCK][
					random.rand_weighted(PackedFloat32Array([4.0, 2.0, 2.0, 1.2]))]
			user.length = HoverShapes.SIZES[user.kind].z
			user.wanted_speed = random.randf_range(11.0, 15.5) * (0.85 if user.kind == HoverShapes.Kind.TRUCK else 1.0)
			user.acceleration = 1.1 if user.kind == HoverShapes.Kind.TRUCK else random.randf_range(1.5, 2.3)
			user.shift = random.randf_range(-0.5, 0.5)
			user.drop = random.randf_range(-0.9, 0.9)
			user.livery = HoverShapes.LIVERIES[random.randi() % HoverShapes.LIVERIES.size()]
		user.wanted_speed *= lane.airway.pace
		lane.add(user)
		var at := lane.length * (i + 0.3 + 0.0 if is_bus else i + random.randf_range(0.15, 0.7)) / count
		if user is BusFlyer:
			(user as BusFlyer).start(at)
		user.at = at
		user.speed = user.wanted_speed * 0.8
		_users.append(user)
	lane.sort()


func _make_bus(lane: AirLane) -> BusFlyer:
	var bus := BusFlyer.new()
	bus.kind = BUS_KIND
	bus.length = HoverBus.LENGTH
	bus.wanted_speed = BUS_SPEED
	bus.acceleration = 1.2
	bus.braking = 1.6
	bus.leaning = 0.2
	bus.stops = _get_stops(lane)
	return bus


func _get_stops(lane: AirLane) -> Array[Dictionary]:
	var stops: Array[Dictionary] = []
	var airway := lane.airway
	var docks := _ways.get_docks(airway)
	for i in docks.size():
		if airway.dock_lanes[i] == lane.way:
			stops.append({
				"at": lane.get_at(airway.dock_at[i]), "dock": docks[i],
				"shift": airway.dock_shift[i], "drop": airway.dock_drop[i],
			})
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return stops


## On the pads of the decks, and on level ground beside the path of the caldera.
func _park_cars() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 4107
	for plates in WayMap.levels:
		for i in plates.places.size():
			if plates.kinds[i] == DeckPlates.Kind.PAD and random.randf() < PADS_TAKEN:
				_park_car(plates.places[i], random)
	var ground := GroundHeight.new(get_tree())
	for way in WayMap.WAYS:
		if way.kind != WayLine.Kind.PATH:
			continue
		var along := 25.0
		while along < way.get_length():
			var side := 1.0 if random.randf() < 0.5 else -1.0
			var place := way.place(along, side * (way.half_width + 2.6))
			var under := ground.under(Vector2(place.origin.x, place.origin.z), 2.6)
			if under.y - under.x < 1.1 and _is_far_from_docks(place.origin):
				place.origin.y = under.y
				_park_car(place, random)
				along += PARKED_EVERY * random.randf_range(0.4, 1.0)
			along += 9.0


## Nor from where somebody eats.
func _is_far_from_docks(point: Vector3) -> bool:
	for airway in WayMap.AIRWAYS:
		for i in airway.dock_at.size():
			var berth := airway.place_berth(i).origin
			if Vector2(berth.x - point.x, berth.z - point.z).length() < 20.0:
				return false
	return WayMap.levels[0].stalls.all(func(stall: Transform3D) -> bool: return stall.origin.distance_to(point) > 9.0)


func _park_car(place: Transform3D, random: RandomNumberGenerator) -> void:
	var car := HoverCar.new()
	car.name = "Parked%d" % get_child_count()
	car.livery = HoverShapes.LIVERIES[random.randi() % HoverShapes.LIVERIES.size()]
	car.transform = Transform3D(Basis(Vector3.UP, place.basis.get_euler().y + (PI if random.randf() < 0.5 else 0.0)),
			place.origin + Vector3.UP * 0.4)
	add_child(car)


# -- Somebody else at the wheel -------------------------------------------

func _find_user(bus: HoverBus) -> BusFlyer:
	for user in _users:
		if user.body == bus:
			return user as BusFlyer
	return null


## The bus leaves its lane and goes where it is flown.
func _on_bus_taken(bus: HoverBus, body: CharacterBody3D) -> void:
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
		box.size = Vector3(HoverBus.HALF_WIDTH * 2.0, 1.9, HoverBus.LENGTH)
		collider.shape = box
		collider.position.y = 1.4
		chassis.add_child(collider)
		add_child(chassis)
		chassis.global_transform = bus.global_transform
		chassis.add_collision_exception_with(bus)
		var drive := HoverDrive.new(chassis, [bus.get_rid()])
		drive.half = Vector2(HoverBus.HALF_WIDTH, HoverBus.HALF_LENGTH)
		drive.has_people_inside = true
		drive.ride_height = HoverBus.FLOOR_UP
		drive.top_speed = 9.0
		drive.reverse_speed = 4.0
		drive.acceleration = 2.8
		drive.braking = 6.5
		drive.turning_radius = 9.0
		drive.grip = 4.2
		drive.air_speed = 24.0
		drive.air_acceleration = 4.0
		drive.air_braking = 7.0
		drive.air_turn = 0.75
		drive.climb_speed = 7.0
		drive.bank = 0.12
		drive.nose = 0.03
		drive.speed = user.speed
		drive.is_flying = true
		drive.ran_over.connect(func(victim: CharacterBody3D, at_speed: float) -> void:
			if bus.driver_seat.get_sitter(0) == _player:
				_player.report_run_over(victim, at_speed))
		_driven[user] = drive
	_alone.erase(user)


func _drive_bus(user: BusFlyer, delta: float) -> void:
	var drive := _driven[user] as HoverDrive
	var bus := user.body as HoverBus
	var is_player_driving := bus.driver_seat.get_sitter(0) == _player
	var throttle := 0.0
	var turn := 0.0
	var climb := 0.0
	if is_player_driving:
		throttle = -InputSystems.get_move_axis().y
		turn = InputSystems.get_move_axis().x
		climb = InputSystems.get_hover_vertical_axis()
	elif not is_zero_approx(drive.speed):
		throttle = -clampf(drive.speed, -1.0, 1.0)
	var is_off := absf(throttle) > 0.05 and is_player_driving or climb > 0.05
	## Nobody has to open anything: they do where there is a floor to step out on.
	user.wants_doors = not is_off and absf(drive.speed) < 0.25 and absf(drive.body.velocity.y) < 0.2 \
			and float(_alone.get(user, 0.0)) < AFTER_DRIVER and bus.has_floor_outside()
	var is_held := user.doors > 0.0
	drive.steer(0.0 if is_held else throttle, 0.0 if is_held else turn, 0.0 if is_held else climb, delta)
	user.speed = drive.speed
	bus.move_to(drive.body.global_transform)
	user.move_doors(delta, bus.is_doorway_taken())
	bus.set_doors(user.doors)
	bus.driver_seat.pace = absf(drive.speed) / drive.air_speed
	bus.driver_seat.hold_wheel(HoverBus.WHEEL, HoverBus.WHEEL_RADIUS, turn)
	if Engine.get_physics_frames() % 6 == 0:
		bus.set_desk("%d KM/H   %d M" % [roundi(absf(drive.speed) * 3.6), roundi(bus.global_position.y - WorldSystems.SEA_LEVEL)])
	if not is_player_driving:
		_let_bus_go(user, drive, bus, delta)


## Without a driver it goes back to its lane by itself. Where something is in the way
## it stays until nobody sees how it gets back.
func _let_bus_go(user: BusFlyer, drive: HoverDrive, bus: HoverBus, delta: float) -> void:
	var alone: float = _alone.get(user, 0.0) + delta
	_alone[user] = alone
	bus.set_desk("")
	if alone < AFTER_DRIVER or not is_zero_approx(drive.speed) or user.doors > 0.0 \
			or Engine.get_physics_frames() % 30 != 0:
		return
	var lane := _find_way_back(user, bus)
	if lane != null:
		user.stops = _get_stops(lane)
		user.set_out(lane, bus.global_transform)
		_forget_drive(user)
	elif bus.global_position.distance_to(_player.global_position) > BUS_RANGE + RETURN_MARGIN and bus.is_empty():
		user.lane.add(user)
		user.start(fposmod(user.lane.get_at(user.lane.airway.find(_player.global_position)) + user.lane.length * 0.5, user.lane.length))
		user.lane.sort()
		_forget_drive(user)


## A lane buses use, near enough, and nothing between here and it: up first, then over.
func _find_way_back(user: BusFlyer, bus: HoverBus) -> AirLane:
	var here := bus.global_position
	var ball := SphereShape3D.new()
	ball.radius = 2.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
	query.exclude = [bus.get_rid(), (_driven[user] as HoverDrive).body.get_rid()]
	for lane in _lanes:
		if lane.airway.buses == 0:
			continue
		var at := lane.get_at(lane.airway.find(here))
		var over := lane.place(at).origin
		if over.distance_to(here) > WAY_BACK:
			continue
		var above := Vector3(here.x, over.y, here.z)
		var is_free := true
		for leg: Array in [[here + Vector3.UP * 3.4, above], [above, lane.place(at + 40.0).origin]]:
			query.transform = Transform3D(Basis.IDENTITY, leg[0])
			query.motion = leg[1] - leg[0]
			is_free = is_free and get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0
		if is_free:
			return lane
	return null


func _forget_drive(user: BusFlyer) -> void:
	(_driven[user] as HoverDrive).body.queue_free()
	_driven.erase(user)
	_alone.erase(user)


# -- What one sees --------------------------------------------------------

func _build_shells() -> void:
	var cars := 0
	var buses := 0
	for user in _users:
		if user.kind == BUS_KIND:
			user.instance = buses
			buses += 1
		else:
			user.instance = cars
			cars += 1
	var paint := ShaderMaterial.new()
	paint.shader = FAR_SHADER
	_cars = _add_shells("Cars", HoverShapes.get_far_mesh(), cars, paint)
	_buses = _add_shells("Buses", _build_bus_shell().get_mesh(), buses)
	for kind: int in HoverShapes.Kind.values():
		_close.append(_add_shells("Close%d" % kind, HoverShapes.get_shape(kind).get_mesh(), MOST_CLOSE))
		_close[kind].visible_instance_count = 0
	for user in _users:
		if user.kind != BUS_KIND:
			_cars.set_instance_custom_data(user.instance, _get_paint(user))
		_draw(user, 0.0)


func _add_shells(title: String, mesh: Mesh, count: int, material: Material = null) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = multimesh
	instance.material_override = material
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.custom_aabb = AABB(Vector3(-6000.0, 0.0, -6000.0), Vector3(12000.0, 4500.0, 12000.0))
	add_child(instance)
	return multimesh


## A bus from afar.
func _build_bus_shell() -> MassBuilder:
	var shell := MassBuilder.new()
	shell.box(Vector3(2.9, 1.15, HoverBus.LENGTH), Vector3(0.0, 0.3, 0.0), HoverBus.OCHRE)
	shell.lamp(Vector3(2.86, 1.25, HoverBus.LENGTH - 0.1), Vector3(0.0, 1.5, 0.0), HoverBus.WARM.darkened(0.35), 1.2)
	shell.box(Vector3(2.9, 0.6, HoverBus.LENGTH), Vector3(0.0, 2.42, 0.0), HoverBus.OCHRE.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		shell.lamp(Vector3(0.5, 0.2, 0.06), Vector3(side * 1.02, 0.35, -HoverBus.HALF_LENGTH - 0.05), HoverBus.HEAD, 6.0)
		shell.lamp(Vector3(0.24, 0.42, 0.06), Vector3(side * 1.26, 0.55, HoverBus.HALF_LENGTH + 0.03), HoverBus.TAIL, 4.0)
		for z: float in [-3.4, 3.4]:
			shell.lamp(Vector3(0.5, 0.03, 1.9), Vector3(side * 0.95, -0.31, z), HoverBus.ICE, 2.6)
		HoverShapes.add_engine(shell, Vector3(side * 1.04, 3.22, 3.0), 0.42, 3.4, HoverBus.OCHRE)
		HoverShapes.add_engine(shell, Vector3(side * 1.0, 3.02, -3.3), 0.27, 1.9, HoverBus.OCHRE)
	return shell


# -- What one bumps into --------------------------------------------------

func _lend_or_return(user: Flyer) -> void:
	var place := user.place()
	var distance := place.origin.distance_to(_player.global_position)
	var is_bus := user.kind == BUS_KIND
	var near := BUS_RANGE if is_bus else CAR_RANGE
	if user.body == null and distance < near:
		user.body = _get_bus() if is_bus else _get_box(user)
		if is_bus:
			(user.body as HoverBus).place_at(place)
			(user.body as HoverBus).set_line(user.lane.airway.bus_line)
			_buses.set_instance_transform(user.instance,
					Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -500.0, 0.0)))
	elif user.body != null and distance > near + RETURN_MARGIN \
			and not (is_bus and not (user.body as HoverBus).is_empty()):
		user.body.process_mode = Node.PROCESS_MODE_DISABLED
		user.body.visible = false
		if is_bus:
			if (user as BusFlyer).is_docked():
				((user as BusFlyer).get_stop()["dock"] as Dock).set_open(0.0)
			_spare_buses.append(user.body as HoverBus)
		else:
			_spare_boxes.append(user.body as StaticBody3D)
		user.body = null
	if user.body == null:
		return
	if not is_bus:
		user.body.global_transform = place
		return
	var bus := user.body as HoverBus
	var flyer := user as BusFlyer
	bus.move_to(place)
	bus.set_doors(flyer.doors)
	if flyer.phase != BusFlyer.Phase.FLYING:
		(flyer.get_stop()["dock"] as Dock).set_open(flyer.doors)


func _get_bus() -> HoverBus:
	var bus: HoverBus = _spare_buses.pop_back() if not _spare_buses.is_empty() else null
	if bus == null:
		bus = HoverBus.create()
		bus.driver_seat.taken.connect(func(_place: int, body: CharacterBody3D) -> void: _on_bus_taken(bus, body))
		add_child(bus)
	bus.process_mode = Node.PROCESS_MODE_INHERIT
	bus.visible = true
	return bus


## A car is drawn by its MultiMesh. This is what makes it solid.
func _get_box(user: Flyer) -> StaticBody3D:
	var box: StaticBody3D = _spare_boxes.pop_back() if not _spare_boxes.is_empty() else null
	if box == null:
		box = StaticBody3D.new()
		box.collision_layer = CollisionLayers.WALL
		box.collision_mask = 0
		box.add_child(CollisionShape3D.new())
		add_child(box)
	var shape := BoxShape3D.new()
	shape.size = HoverShapes.SIZES[user.kind]
	var collider := box.get_child(0) as CollisionShape3D
	collider.shape = shape
	collider.position.y = shape.size.y * 0.5
	box.process_mode = Node.PROCESS_MODE_INHERIT
	return box


# -- Who does not keep to a lane ------------------------------------------

func _look_who_is_in_the_way() -> void:
	for lane in _lanes:
		lane.obstacles.clear()
	if _player == null:
		return
	for node in get_tree().get_nodes_in_group(AIR_OBSTACLES):
		_add_obstacle(node as Node3D, OBSTACLE_HALF_LENGTH, 1.5)
	for user: BusFlyer in _driven:
		_add_obstacle(user.body, HoverBus.HALF_LENGTH - 0.5, HoverBus.HALF_WIDTH)
		for airway in WayMap.AIRWAYS:
			for dock in _ways.get_docks(airway):
				if _is_at_dock(user.body, dock):
					dock.set_open(user.doors)


## Somebody's car or a driven bus in a lane: its nose, its middle and its tail.
func _add_obstacle(hover: Node3D, half_length: float, half_width: float) -> void:
	for lane in _lanes:
		if _reach[lane.airway] <= 0.0 or absf(lane.airway.points[0].y - hover.global_position.y) > 4.0:
			continue
		var along := lane.airway.find(hover.global_position)
		if lane.airway.get_point(along).distance_to(hover.global_position) > 14.0:
			continue
		for ahead: float in [-half_length, 0.0, half_length]:
			var point := hover.global_transform * Vector3(0.0, 0.0, ahead)
			var on_airway := lane.airway.place(along).affine_inverse() * point
			if absf(on_airway.y) < 3.0 and absf(on_airway.x - lane.way * lane.aside) < half_width + 1.0:
				lane.obstacles.append(lane.get_at(along - on_airway.z))


# -- What the boards say --------------------------------------------------

func _write_boards() -> void:
	for lane in _lanes:
		var buses: Array[BusFlyer] = []
		for user in lane.users:
			if user is BusFlyer:
				buses.append(user)
		if buses.is_empty():
			continue
		for i in buses[0].stops.size():
			var wait := INF
			for bus in buses:
				wait = minf(wait, bus.get_time_to(i))
			var next: Dictionary = buses[0].stops[(i + 1) % buses[0].stops.size()]
			(buses[0].stops[i]["dock"] as Dock).set_board("%s   %s\n%s" % [
				lane.airway.bus_line.get_slice(" ", 0),
				"NOW" if wait < 1.0 else ("%d SEC" % (roundi(wait / 10.0) * 10) if wait < 55.0 else "%d MIN" % roundi(wait / 60.0)),
				(next["dock"] as Dock).title,
			])
		for bus in buses:
			if bus.body != null:
				(bus.body as HoverBus).set_panel((bus.get_stop()["dock"] as Dock).title)

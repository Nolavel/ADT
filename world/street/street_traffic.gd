# =============================================================================
# street_traffic.gd — StreetTraffic
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for what drives on the caldera
# ring: line B1 with its stops, and everybody else.
#
# WHERE A VEHICLE IS costs a formula (RoadUser), so all of them drive all the time.
# WHAT ONE SEES is one MultiMesh per kind. WHAT ONE BUMPS INTO, or walks into, is
# lent near the player: a box for a car, a whole StreetBus for a bus.
#
# People in the road are standing vehicles to the traffic: it brakes for them.
# =============================================================================
class_name StreetTraffic
extends Node3D

const BUSES_PER_LANE: int = 2
const CARS_PER_LANE: int = 15
## Cars nearer than this to the player are solid, and buses can be walked into.
const CAR_RANGE: float = 60.0
const BUS_RANGE: float = 170.0
const RETURN_MARGIN: float = 30.0
const FAR: float = 450.0
const FAR_FRAMES: int = 3
const BOARD_TIME: float = 1.0
## Drivers look for people in the road this often, ticks.
const LOOK_TICKS: int = 6
const LOOK_RANGE: float = 90.0
## Somebody this close to the middle of a lane is in its way, metres.
const IN_THE_WAY: float = 1.9
const BUS_SPEED: float = 11.5
## Kinds after those of CarShapes.
const BUS_KIND: int = 3

var _lanes: Array[TrafficLane] = []
var _users: Array[RoadUser] = []
var _shells: Array[MultiMesh] = []
## Per user: which instance of the MultiMesh of its kind it is.
var _instances: PackedInt32Array = PackedInt32Array()
var _spare_buses: Array[StreetBus] = []
var _spare_boxes: Array[StaticBody3D] = []
var _player: CharacterBody3D = null
var _board_wait: float = 0.0


func _ready() -> void:
	name = "StreetTraffic"
	process_physics_priority = Carriage.BEFORE_PASSENGERS


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	var streets := context.get_system(StreetSystem) as StreetSystem
	for street in StreetMap.STREETS:
		if street.road_half <= 0.0:
			continue
		for way: int in [1, -1]:
			var lane := TrafficLane.new(street, way)
			_lanes.append(lane)
			_fill(lane, streets.get_shelters())
	_build_shells()
	print("[StreetTraffic] Ready: %d lanes, %d vehicles" % [_lanes.size(), _users.size()])


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % LOOK_TICKS == 0:
		_look_who_is_in_the_road()
	for lane in _lanes:
		lane.tick(delta)
	for user in _users:
		_lend_or_return(user)
	_board_wait -= delta
	if _board_wait <= 0.0:
		_board_wait = BOARD_TIME
		_write_boards()


func _process(_delta: float) -> void:
	if _shells.is_empty():
		return
	var left := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var eye := _player.global_position
	var frame := Engine.get_process_frames()
	for i in _users.size():
		var user := _users[i]
		if user.body is StreetBus:
			continue
		var place := user.place(user.speed * left)
		if place.origin.distance_squared_to(eye) > FAR * FAR and (frame + i) % FAR_FRAMES != 0:
			continue
		if user.kind == BUS_KIND:
			place.origin += place.basis.y * StreetBus.FLOOR_UP
		_shells[user.kind].set_instance_transform(_instances[i], place)


# -- Who drives -----------------------------------------------------------

func _fill(lane: TrafficLane, shelters: Array[BusShelter]) -> void:
	var count := BUSES_PER_LANE + CARS_PER_LANE
	var random := RandomNumberGenerator.new()
	random.seed = 77 + lane.way
	for i in count:
		var user: RoadUser
		var is_bus := i % ceili(float(count) / BUSES_PER_LANE) == 0
		if is_bus:
			user = _make_bus(lane, shelters)
		else:
			user = RoadUser.new()
			user.kind = [CarShapes.Kind.SEDAN, CarShapes.Kind.SEDAN, CarShapes.Kind.VAN, CarShapes.Kind.TRUCK][
					random.rand_weighted(PackedFloat32Array([4.0, 2.0, 2.0, 1.2]))]
			user.length = CarShapes.SIZES[user.kind].z
			user.wanted_speed = random.randf_range(11.0, 15.5) * (0.85 if user.kind == CarShapes.Kind.TRUCK else 1.0)
			user.acceleration = 1.1 if user.kind == CarShapes.Kind.TRUCK else random.randf_range(1.5, 2.3)
			user.shift = random.randf_range(-0.25, 0.25)
			user.livery = CarShapes.LIVERIES[random.randi() % CarShapes.LIVERIES.size()]
		lane.add(user)
		var at := lane.length * (i + 0.3 + 0.0 if is_bus else i + random.randf_range(0.15, 0.7)) / count
		if user is BusUser:
			(user as BusUser).start(at)
		user.at = at
		user.speed = user.wanted_speed * 0.8
		_users.append(user)
	lane.sort()


func _make_bus(lane: TrafficLane, shelters: Array[BusShelter]) -> BusUser:
	var bus := BusUser.new()
	bus.kind = BUS_KIND
	bus.length = StreetBus.LENGTH
	bus.wanted_speed = BUS_SPEED
	bus.acceleration = 1.2
	bus.braking = 1.6
	for i in lane.street.stops.size():
		bus.stops.append({
			"at": lane.get_at(lane.street.stops[i]),
			"shelter": shelters[i * 2 + (0 if lane.way > 0 else 1)],
		})
	bus.stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return bus


# -- What one sees --------------------------------------------------------

func _build_shells() -> void:
	var counts := PackedInt32Array([0, 0, 0, 0])
	for user in _users:
		_instances.append(counts[user.kind])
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
	for i in _users.size():
		var livery := _users[i].livery.srgb_to_linear()
		livery.a = 1.0
		_shells[_users[i].kind].set_instance_custom_data(_instances[i], livery)
		_shells[_users[i].kind].set_instance_transform(_instances[i], _users[i].place())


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
			_shells[BUS_KIND].set_instance_transform(_instances[_users.find(user)],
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
				or Carriage.carrying(body) != null:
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
			(buses[0].stops[i]["shelter"] as BusShelter).set_board("B1   %s\n%s" % [
				"NOW" if wait < 1.0 else ("%d SEC" % (roundi(wait / 10.0) * 10) if wait < 55.0 else "%d MIN" % roundi(wait / 60.0)),
				(next["shelter"] as BusShelter).title,
			])
		for bus in buses:
			if bus.body != null:
				(bus.body as StreetBus).set_panel((bus.get_stop()["shelter"] as BusShelter).title)

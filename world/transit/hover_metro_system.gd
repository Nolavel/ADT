# =============================================================================
# hover_metro_system.gd — HoverMetroSystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for Blackrock's metro: three
# lines one can walk into, ride, and drive.
#
#   M1 Ice Ring      Y 92, r 1650: a train every two minutes each way round,
#                    a stop at every finger, lifts down to the decks.
#   M2 Axis Express  Y 121: from the Caldera, next to where the game starts,
#                    through the rim in a tunnel and out along finger 5 to the
#                    skyline on the sea.
#   M3 Sky Ring      Y 1578, r 1650: above the clouds, straight over the ring line,
#                    where no tower stands. Its three stations have a lift down to the
#                    transfer bridges of the pneumatic tube, the way up from the ice.
#
# WHERE A TRAIN IS (MetroTrain) costs next to nothing, so all of them run all the
# time and keep their timetable. WHAT ONE CAN WALK INTO is lent: the cars
# (MetroCar) go to the trains near the player, everybody else is a shell: the outline of the
# same cars, all of them in two MultiMeshes.
#
# The geometry of a line is MetroAxis and MetroRun, its platforms MetroStation.
# Why it is done this way: docs/living_city_plan.md.
# =============================================================================
class_name HoverMetroSystem
extends Node3D

const SUMMIT_XZ: Vector2 = Vector2(-2.426, 37.574)
const SPOKE_COUNT: int = 6
const AXIS_FINGER: int = 5
const BOULEVARD_RADIUS: float = 1650.0

## A train closer than this to the player gets real cars, and gives them back
## when it is farther than that.
const LEND_RANGE: float = 380.0
## Nobody hears a train from farther, metres (data/sound_bank.tres).
const EARSHOT: float = 380.0
const RETURN_RANGE: float = 460.0
## Farther than this a shell is put in its place every few frames only.
const NEAR_SHELL: float = 1500.0
const FAR_SHELL_FRAMES: int = 4
## Between two supports of a line. A platform stands on two, that far from its middle.
const SUPPORT_STEP: float = 115.0
const UNDER_PLATFORM: float = 24.0
## Under the floor of a train and of a platform.
const BEAM_TOP: float = -0.98
## The hoop round a track, over the floor of the train: its middle, inside and outside.
const HOOP_MIDDLE: float = 1.15
const HOOP_IN: float = 3.85
const HOOP_OUT: float = 4.35
const YOKE: float = HOOP_MIDDLE - HOOP_OUT - 0.3
const BOARD_TIME: float = 1.0

const FINGER_NAMES: Array[String] = [
	"EAST ICE", "SOUTH-EAST", "SOUTH-WEST", "OPEN BAY", "NORTH-WEST", "AXIS GATE",
]
const CONCRETE: Color = Color("5a6067")
const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const GUIDE: Color = Color("8ce5df")
const WARM: Color = Color("ffe2b8")

## { id, title, color, axis, runs, trains, stations, gantries, and how many trains the lines
## before it have: first }
var _lines: Array[Dictionary] = []
## Every car from afar, train by train: the two with a cab, and the two between them.
var _cabs: MultiMesh
var _middles: MultiMesh
var _player: Node3D = null
var _ground: GroundHeight
## Sets of four cars nobody is using, by line id.
var _spare: Dictionary[String, Array] = {}
## Which hoop the car with the player in it goes through next.
var _last_hoop: int = -1
var _announcer: MetroAnnouncer
var _board_wait: float = 0.0
## The last stop the player was paid for as a driver.
var _paid_stop: Dictionary = {}


func _ready() -> void:
	set_meta(Underfoot.META, Underfoot.STONE)
	add_to_group(Heard.GROUP)
	name = "HoverMetroSystem"
	process_physics_priority = Carriage.BEFORE_PASSENGERS
	_ground = GroundHeight.new(get_tree())
	_define_ice_ring()
	_define_axis_express()
	_define_sky_ring()
	var count := 0
	for line in _lines:
		_build_supports(line)
		line["first"] = count
		count += line["trains"].size()
	_build_shells(count)
	print("[HoverMetroSystem] Ready: %d lines, %d trains" % [_lines.size(), count])
	_announcer = MetroAnnouncer.new(_lines)
	add_child(_announcer)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_announcer.start(_player)


func _physics_process(delta: float) -> void:
	_board_wait -= delta
	for line in _lines:
		for train: MetroTrain in line["trains"]:
			_lend_or_return(line, train)
			if train.driver != null:
				_read_controls(train)
			var was_running := train.phase == MetroTrain.Phase.RUNNING
			train.tick(delta)
			if was_running and train.phase == MetroTrain.Phase.OPENING:
				SoundSystems.play_at(StringName("line_" + String(line["id"]).to_lower()),
						(train.get_stop()["station"] as MetroStation).global_position + Vector3.UP * 3.0)
			if not train.cars.is_empty():
				_pass_hoops(line, train)
			if train.phase != MetroTrain.Phase.RUNNING:
				var station: MetroStation = train.get_stop()["station"]
				station.set_doors(train.get_platform_side(), train.doors)
		if _board_wait <= 0.0:
			_write_boards(line)
			for train: MetroTrain in line["trains"]:
				_write_panels(line, train)
	if _board_wait <= 0.0:
		_board_wait = BOARD_TIME


func _process(_delta: float) -> void:
	var left := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var frame := Engine.get_process_frames()
	for line in _lines:
		var trains: Array[MetroTrain] = line["trains"]
		for t in trains.size():
			var train := trains[t]
			if train.cars.is_empty() \
					and ((frame + t) % FAR_SHELL_FRAMES == 0 or _get_distance(train) < NEAR_SHELL):
				_draw_shells(line, t, train.speed * left)


## Every station with the lift that leads down from it, null where there is none.
func get_stations() -> Dictionary[MetroStation, Lift]:
	var stations: Dictionary[MetroStation, Lift] = {}
	for line in _lines:
		for station: MetroStation in line["stations"]:
			stations[station] = get_node_or_null(NodePath("Lift_" + station.name)) as Lift
	return stations


## Every line definition ({id, title, color, axis, runs, trains, stations}).
func get_lines() -> Array[Dictionary]:
	return _lines


## Every way trains take.
func get_runs() -> Array[MetroRun]:
	var runs: Array[MetroRun] = []
	for line in _lines:
		runs.append_array(line["runs"])
	return runs


## For the lift of a sky station: the way across to the tube, then its two stops, all
## seen from the lift. Empty for any other.
func get_sky_gates(lift: Lift) -> PackedVector3Array:
	if not lift.has_node(^"SkyLanding"):
		return PackedVector3Array()
	var over := Vector3(-TO_THE_BRIDGE - ShaftSystem.BRIDGE_WIDTH * 0.5, 0.0, LANDING_AT)
	var half := ShaftSystem.SHAFT_ASIDE_M * 0.5
	return PackedVector3Array([over, over + Vector3(0.0, 0.0, half), over - Vector3(0.0, 0.0, half)])


## Trains one can walk into at the moment.
func get_open_trains() -> Array[MetroTrain]:
	var trains: Array[MetroTrain] = []
	for line in _lines:
		for train: MetroTrain in line["trains"]:
			if not train.cars.is_empty():
				trains.append(train)
	return trains


# -- Lines ----------------------------------------------------------------

func _define_ice_ring() -> void:
	var axis := MetroAxis.ring(SUMMIT_XZ, BOULEVARD_RADIUS, 92.0)
	var line := _add_line("M1", "ICE RING", Color("ec9e29"), axis)
	for way: bool in [false, true]:
		line["runs"].append(MetroRun.new(axis, way, MetroStation.GAUGE, 48.0))
	for finger: int in SPOKE_COUNT:
		var station := _add_station(line, FINGER_NAMES[finger], axis.length * finger / SPOKE_COUNT)
		station.fare = IrisRecords.FARES.metro
		station.takes_tokens = true
		if finger == AXIS_FINGER:
			station.shaft_at = AXIS_ASIDE
	_open_stations(line)
	for station: MetroStation in line["stations"]:
		_add_lift(station, station.transform.origin.y - WorldSystems.DECK_LEVEL)
	_add_trains(line, 4)


## Metres the axis express lies to the right of its finger once it is out on the
## ice: the tube runs along the middle there and its stations stand under it.
const AXIS_ASIDE: float = 7.5


func _define_axis_express() -> void:
	var finger := Vector2.from_angle(TAU * AXIS_FINGER / SPOKE_COUNT)
	var right := Vector2(-finger.y, finger.x)
	var axis := MetroAxis.new(Vector2(237.0, -203.0), -PI * 0.5, 121.0)
	axis.straight(94.0)
	axis.arc(300.0, PI / 6.0)
	var bend_end := (axis.get_end() - SUMMIT_XZ).dot(finger)
	## The tube comes down between the two tracks at r 1315. Only below it is
	## there room to go aside.
	axis.straight(1335.0 - bend_end)
	axis.shift(AXIS_ASIDE, 200.0)
	axis.straight(4350.0 + MetroRun.END - (axis.get_end() - SUMMIT_XZ).dot(finger))

	var line := _add_line("M2", "AXIS EXPRESS", Color("e2622f"), axis)
	var out := MetroRun.new(axis, false, MetroStation.GAUGE, 62.0)
	var back := MetroRun.new(axis, true, MetroStation.GAUGE, 62.0)
	out.next = back
	back.next = out
	line["runs"].append_array([out, back])

	var caldera := _add_station(line, "CALDERA", MetroRun.END)
	caldera.way_out = 2.6
	## Its lift comes down in the middle of the ice ring's platform.
	var gate := _add_station(line, "AXIS GATE", axis.find(SUMMIT_XZ + right * AXIS_ASIDE
			+ finger * (BOULEVARD_RADIUS + MetroStation.HALF_LENGTH + Lift.HALF + 0.3)))
	var names: Array[String] = ["TANGE", "BRANCH ROW", "MIDWAY", "OUTER ICE", "SEA END"]
	for i in names.size():
		var radius := minf(BOULEVARD_RADIUS + 560.0 * (i + 1), 4350.0)
		_add_station(line, names[i], axis.find(SUMMIT_XZ + finger * radius + right * AXIS_ASIDE))
	for station: MetroStation in line["stations"]:
		## One comes to the gate from the platform of the ice ring and has paid there.
		station.fare = IrisRecords.FARES.metro if station != gate else 0
		station.takes_tokens = true
	_open_stations(line)
	caldera.add_stairs(_ground)
	for station: MetroStation in line["stations"]:
		if station == gate:
			_add_lift(station, station.position.y - 92.0)
		elif station != caldera:
			_add_lift(station, station.position.y - WorldSystems.DECK_LEVEL)

	line["gantries"] = Vector2(axis.find(SUMMIT_XZ + finger * 1290.0), axis.find(SUMMIT_XZ + finger * 1445.0))
	_build_tunnel(line)
	_add_trains(line, 3)


func _define_sky_ring() -> void:
	var bridge_y := ShaftSystem.MANIFOLD_RING_Y - ShaftSystem.LINE_OVER_DECK
	var axis := MetroAxis.ring(SUMMIT_XZ, BOULEVARD_RADIUS, bridge_y + SKY_LIFT)
	var line := _add_line("M3", "MANIFOLD", Color("3dc7e0"), axis)
	for way: bool in [false, true]:
		line["runs"].append(MetroRun.new(axis, way, MetroStation.GAUGE, 58.0))
	for finger in ShaftSystem.TRANSFER_FINGERS:
		_add_station(line, "SKY %s" % FINGER_NAMES[finger],
				axis.length * finger / SPOKE_COUNT + SKY_STATION_AHEAD).fare = IrisRecords.FARES.sky
	_open_stations(line)
	for station: MetroStation in line["stations"]:
		_add_lift(station, SKY_LIFT)
		_build_sky_landing(get_node("Lift_" + station.name) as Lift)
	_add_lifters(line)
	_add_trains(line, 4)


## How far the platforms of the sky ring hang over the bridges of the tube.
const SKY_LIFT: float = 30.0
## The lift stands at the end of the platform. That much farther round the ring the
## platform lets it come down right beside the middle of a bridge.
const SKY_STATION_AHEAD: float = 33.5
## From the axis of the ring line to the near edge of the bridge.
const TO_THE_BRIDGE: float = 11.9
const LANDING_AT: float = -3.6


## A deck before the lift and a way across to the bridge of the tube, seen from the
## lift: its door is at -Z, the tube at -X. At +X the square begins (DeckPlanner).
func _build_sky_landing(lift: Lift) -> void:
	const HALF: float = 2.2
	const WAY: float = 1.5
	const SLAB_UNDER: float = 0.4
	var to := MassBuilder.new()
	var long := TO_THE_BRIDGE - HALF
	var middle := Vector3(-HALF - long * 0.5, 0.0, LANDING_AT)
	to.block(Vector3(HALF * 2.0, SLAB_UNDER, HALF * 2.0), Vector3(0.0, -SLAB_UNDER * 0.5, LANDING_AT), STEEL)
	to.block(Vector3(long + 0.1, SLAB_UNDER, WAY * 2.0), middle + Vector3.DOWN * SLAB_UNDER * 0.5, STEEL)
	to.box(Vector3(long, 0.02, 0.12), middle + Vector3(0.0, 0.005, 0.0), GUIDE)
	for side: float in [-1.0, 1.0]:
		var edge := middle + Vector3(0.0, 0.0, side * (WAY - 0.06))
		to.block(Vector3(long, 0.1, 0.1), edge + Vector3.UP * 1.05, WARM.darkened(0.3))
		to.pane(Vector3(long, 0.9, 0.03), edge + Vector3.UP * 0.55)
		to.solid(Vector3(long, 1.15, 0.12), edge + Vector3.UP * 0.57)
		to.lamp(Vector3(long, 0.05, 0.05), edge + Vector3.UP * 0.06, GUIDE, 3.0)
		## Beside the way across, and the far edges of the landing.
		var beside := Vector3(-HALF + 0.06, 0.0, LANDING_AT + side * (HALF + WAY) * 0.5)
		to.block(Vector3(0.12, 1.1, HALF - WAY), beside + Vector3.UP * 0.55, STEEL)
	to.block(Vector3(HALF * 2.0, 1.1, 0.12), Vector3(0.0, 0.55, LANDING_AT - HALF + 0.06), STEEL)
	var body := StaticBody3D.new()
	body.name = "SkyLanding"
	body.collision_layer = CollisionLayers.WALL | CollisionLayers.FLOOR
	body.collision_mask = 0
	lift.add_child(body)
	to.furnish(body, body)
	var way_up := Label3D.new()
	way_up.text = "M3  MANIFOLD\nLIFT"
	way_up.font_size = 72
	way_up.outline_size = 0
	way_up.pixel_size = 0.006
	way_up.modulate = GUIDE
	way_up.double_sided = false
	way_up.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	way_up.visibility_range_end = 120.0
	way_up.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-HALF - 0.1, 2.9, LANDING_AT))
	lift.add_child(way_up)


func _add_line(id: String, title: String, color: Color, axis: MetroAxis) -> Dictionary:
	var runs: Array[MetroRun] = []
	var trains: Array[MetroTrain] = []
	var stations: Array[MetroStation] = []
	_lines.append({
		"id": id, "title": title, "color": color, "axis": axis,
		"runs": runs, "trains": trains, "stations": stations, "gantries": Vector2.ZERO,
	})
	_spare[id] = []
	return _lines[-1]


func _add_station(line: Dictionary, title: String, along: float) -> MetroStation:
	var station := MetroStation.new()
	station.name = "%s_%s" % [line["id"], title.to_pascal_case()]
	station.title = title
	station.line_title = "%s  %s" % [line["id"], line["title"]]
	station.color = line["color"]
	station.axis = line["axis"]
	station.along = along
	line["stations"].append(station)
	return station


## Once everything about them is settled: they are built when they enter the tree.
func _open_stations(line: Dictionary) -> void:
	for station: MetroStation in line["stations"]:
		add_child(station)
		for run: MetroRun in line["runs"]:
			run.add_stop(station.along, station)


func _add_lift(station: MetroStation, down: float) -> void:
	var lift := Lift.new(down)
	lift.name = "Lift_" + station.name
	## A finger above the ground, or two floors flicker in one plane.
	lift.transform = station.transform * Transform3D(Basis.IDENTITY,
			Vector3(0.0, 0.02 - down, MetroStation.HALF_LENGTH + Lift.HALF + 0.3))
	lift.rise = down - 0.02
	add_child(lift)


## Spread evenly over all the runs, none of them standing in another.
func _add_trains(line: Dictionary, per_run: int) -> void:
	for run: MetroRun in line["runs"]:
		for i in per_run:
			line["trains"].append(MetroTrain.new(run, run.get_length() * (i + 0.35) / per_run))


# -- Cars for the trains near the player ----------------------------------

## A train is as long as a street, and is heard from the nearest of it.
func tell(heard: Heard) -> void:
	for line in _lines:
		for train: MetroTrain in line["trains"]:
			if _get_distance(train) > EARSHOT:
				continue
			var head := train.place_car(0).origin
			var tail := train.place_car(MetroTrain.CARS - 1).origin
			var at := Geometry3D.get_closest_point_to_segment(heard.ear, head, tail)
			## Alongside of it nothing comes nearer and nothing goes away.
			var is_alongside := not at.is_equal_approx(head) and not at.is_equal_approx(tail)
			var way := train.place_car(0).origin - train.place_car(0, 1.0).origin
			var pace := train.speed / train.run.top_speed
			heard.hum(train.get_instance_id(), &"metro", at + Vector3.UP * 1.5,
					Vector3.ZERO if is_alongside else way.normalized() * train.speed,
					lerpf(0.2, 1.0, sqrt(clampf(pace, 0.0, 1.0))), lerpf(0.6, 1.15, pace))


## There are no rails to knock under the player. What they hear is each hoop go by.
func _pass_hoops(line: Dictionary, train: MetroTrain) -> void:
	var car := train.cars.find(Carriage.carrying(_player) as MetroCar)
	if car < 0:
		return
	var from_middle := (0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING
	var at := train.at + (-from_middle if train.is_turned else from_middle)
	var along := fposmod(train.run.axis.length - at if train.run.is_backwards else at, train.run.axis.length)
	var hoop := (line["hoops"] as PackedFloat32Array).bsearch(along)
	if hoop != _last_hoop and train.speed > 2.0:
		SoundSystems.play(&"ring", lerpf(7.0, 0.0, minf(train.speed / train.run.top_speed, 1.0)))
	_last_hoop = hoop


func _get_distance(train: MetroTrain) -> float:
	if _player == null:
		return INF
	var middle := train.run.axis.get_point(
			train.run.axis.length - train.at if train.run.is_backwards else train.at)
	return Vector3(middle.x, train.run.axis.height, middle.y).distance_to(_player.global_position)


func _lend_or_return(line: Dictionary, train: MetroTrain) -> void:
	var distance := _get_distance(train)
	if train.cars.is_empty() and distance < LEND_RANGE:
		var cars: Array[MetroCar] = []
		cars.assign(_spare[line["id"]].pop_back() if not _spare[line["id"]].is_empty() else _make_cars(line))
		train.cars = cars
		for i in MetroTrain.CARS:
			cars[i].place_at(train.place_car(i))
			cars[i].visible = true
			cars[i].process_mode = Node.PROCESS_MODE_INHERIT
		_hide_shells(line, line["trains"].find(train))
	elif not train.cars.is_empty() and distance > RETURN_RANGE \
			and train.cars.all(func(car: MetroCar) -> bool: return car.is_empty()):
		for car in train.cars:
			car.visible = false
			car.process_mode = Node.PROCESS_MODE_DISABLED
		_spare[line["id"]].append(train.cars)
		train.cars = []


## The last car is the first one, turned round.
func _make_cars(line: Dictionary) -> Array[MetroCar]:
	var cars: Array[MetroCar] = []
	for i in MetroTrain.CARS:
		var car := MetroCar.create(line["color"], i == 0 or i == MetroTrain.CARS - 1)
		car.name = "%s_Car%d" % [line["id"], i]
		if car.driver_seat != null:
			car.driver_seat.taken.connect(func(_place: int, body: CharacterBody3D) -> void:
				_change_driver(car, body))
			car.driver_seat.left.connect(func(_place: int, _body: CharacterBody3D) -> void:
				_change_driver(car, null))
		add_child(car)
		cars.append(car)
	return cars


## A train as one sees it from afar, that much behind where it is.
func _draw_shells(line: Dictionary, t: int, behind: float) -> void:
	var train: MetroTrain = line["trains"][t]
	var livery := (line["color"] as Color).srgb_to_linear()
	for car in MetroTrain.CARS:
		var shells := _get_shells(car)
		var i := _get_shell(line, t, car)
		## White lamps or red ones (coachwork.gdshader).
		livery.a = 1.0 if train.is_leading(car) else 0.5
		shells.set_instance_transform(i, train.place_car(car, behind))
		shells.set_instance_custom_data(i, livery)


func _hide_shells(line: Dictionary, t: int) -> void:
	for car in MetroTrain.CARS:
		_get_shells(car).set_instance_transform(_get_shell(line, t, car),
				Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -500.0, 0.0)))


func _get_shells(car: int) -> MultiMesh:
	return _cabs if car == 0 or car == MetroTrain.CARS - 1 else _middles


func _get_shell(line: Dictionary, t: int, car: int) -> int:
	return (int(line["first"]) + t) * 2 + (1 if car * 2 >= MetroTrain.CARS else 0)


# -- Driving --------------------------------------------------------------

## The seat in the cab of whichever end leads now has the controls.
func _change_driver(car: MetroCar, body: CharacterBody3D) -> void:
	for line in _lines:
		for train: MetroTrain in line["trains"]:
			var i := train.cars.find(car)
			if i >= 0 and (body == null or train.is_leading(i) and body.is_in_group(&"player")):
				train.driver = body
				_paid_stop = train.get_stop() if train.phase != MetroTrain.Phase.RUNNING else {}
				car.set_desk("")


## W and S are the lever, the jump key is the doors.
func _read_controls(train: MetroTrain) -> void:
	train.lever = -InputSystems.get_move_axis().y
	if InputSystems.is_jump_just_pressed():
		train.toggle_doors()
	if train.phase == MetroTrain.Phase.OPEN and _paid_stop != train.get_stop():
		_paid_stop = train.get_stop()
		(get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords).pay_in(
				train.driver.get_actor_id(), IrisRecords.FARES.train_driver)
	if Engine.get_physics_frames() % 6 != 0:
		return
	var distance := train.get_distance_to_stop()
	var car := train.cars[MetroTrain.CARS - 1 if train.is_turned else 0]
	car.set_desk("%d KM/H   MAX %d\n%s   %s" % [
		roundi(train.speed * 3.6), roundi(train.get_allowed_speed() * 3.6),
		(train.get_stop()["station"] as MetroStation).title,
		"%d M" % roundi(distance) if absf(distance) >= 10.0 else "%.1f M" % distance,
	])


# -- What the boards say --------------------------------------------------

func _write_panels(line: Dictionary, train: MetroTrain) -> void:
	if train.cars.is_empty():
		return
	var title := (train.get_stop()["station"] as MetroStation).title
	## Round a ring a train goes nowhere in particular.
	var goal: String = line["title"] if train.run.next == null \
			else (train.run.stops[-1]["station"] as MetroStation).title
	for car in train.cars:
		car.set_panels("NEXT   " + title if train.phase == MetroTrain.Phase.RUNNING else title)
		car.set_front("%s   %s" % [line["id"], goal])


func _write_boards(line: Dictionary) -> void:
	for run: MetroRun in line["runs"]:
		for i in run.stops.size():
			if run.next != null and i == run.stops.size() - 1:
				continue   # nobody leaves from there this way: see the other run
			var station: MetroStation = run.stops[i]["station"]
			var side := -1 if bool(run.stops[i]["is_platform_right"]) != run.is_backwards else 1
			var wait := _get_wait(run, i)
			var goal: MetroStation = run.stops[(i + 1) % run.stops.size()]["station"] \
					if run.next == null else run.stops[-1]["station"]
			station.set_board(side, "%s   %s" % [goal.title, _say(wait)])
			_announcer.hear_of(line, station, goal, wait)


func _say(seconds: float) -> String:
	if seconds < 1.0:
		return "NOW"
	return "%d SEC" % (roundi(seconds / 10.0) * 10) if seconds < 55.0 else "%d MIN" % roundi(seconds / 60.0)


## Seconds until the next train opens its doors at a stop of a run.
func _get_wait(run: MetroRun, stop: int) -> float:
	var best := INF
	for train in run.trains:
		best = minf(best, train.get_time_to(stop))
	if run.next != null and stop == 0:
		for train in run.next.trains:
			best = minf(best, train.get_time_to(run.next.stops.size() - 1))
	return best


# -- What carries the trains ----------------------------------------------

## A train flies. What keeps it in its track stands at intervals: a hoop round either
## track, both on one column, and between two of them there is nothing. Under a platform
## the column carries that, and above the clouds, where nothing can stand, the hoops
## fly as well.
func _build_supports(line: Dictionary) -> void:
	var axis: MetroAxis = line["axis"]
	var is_high := axis.height > WorldSystems.STRATUM_DOGGERLAND_TOP
	var gantries: Vector2 = line["gantries"]
	var hoops: Array[Transform3D] = []
	var hoops_along := PackedFloat32Array()
	var yokes: Array[Transform3D] = []
	var arms: Array[Transform3D] = []
	var columns: Array[Transform3D] = []
	for wanted in _get_support_places(line):
		## A platform lies on an arm. So does the way over from one track to the other
		## before a terminal, where a hoop would stand across it.
		var is_on_arm := _is_at_a_platform(line, wanted)
		var along := wanted
		if not is_high:
			along = WayMap.keep_off(func(at: float) -> Vector3: return axis.place(at).origin, wanted, 1.8)
		if (line["runs"] as Array[MetroRun]).any(func(run: MetroRun) -> bool: return run.is_crossing(along)):
			is_on_arm = true
		if _is_in_tunnel(line, along) or is_high and is_on_arm:
			continue
		var is_gate := along > gantries.x and along < gantries.y
		if is_on_arm:
			arms.append(axis.place(along))
		else:
			for side: float in [-1.0, 1.0]:
				hoops.append(axis.place(along, side * MetroStation.GAUGE, HOOP_MIDDLE))
				hoops_along.append(fposmod(along, axis.length))
			if not is_gate:
				yokes.append(axis.place(along))
		if is_high:
			continue
		var top_at := BEAM_TOP - 1.9 if is_on_arm else (HOOP_MIDDLE - HOOP_OUT if is_gate else YOKE - 0.5)
		for aside: float in ([-MetroStation.GAUGE, MetroStation.GAUGE] if is_gate and not is_on_arm else [0.0]):
			var top := axis.place(along, aside, top_at)
			var down := top.origin.y - _ground.under(Vector2(top.origin.x, top.origin.z), 1.5).x + 1.5
			columns.append(top * Transform3D(Basis.from_scale(Vector3(1.0, down, 1.0)), Vector3.ZERO))

	var hoop := MassBuilder.new()
	_build_hoop(hoop, line["color"])
	Copies.add(self, "%s_Hoops" % line["id"], hoop.get_mesh(), hoops)
	hoops_along.sort()
	line["hoops"] = hoops_along
	_make_solid_as("%s_HoopBodies" % line["id"], hoop.get_mesh().create_trimesh_shape(), hoops)
	var yoke := MassBuilder.new()
	yoke.box(Vector3(MetroStation.GAUGE * 2.0 + 1.6, 0.8, 1.5), Vector3(0.0, YOKE, 0.0), STEEL if is_high else CONCRETE)
	if is_high:
		for side: float in [-1.0, 1.0]:
			HoverShapes.add_engine(yoke, Vector3(side * MetroStation.GAUGE * 0.45, YOKE - 0.9, 0.0), 0.7, 3.2, STEEL)
	else:
		yoke.box(Vector3(3.6, 1.2, 2.0), Vector3(0.0, YOKE - 0.4, 0.0), CONCRETE.darkened(0.1))
	Copies.add(self, "%s_Yokes" % line["id"], yoke.get_mesh(), yokes)
	if is_high:
		return
	var arm := MassBuilder.new()
	arm.box(Vector3(MetroStation.GAUGE * 2.0 + 2.2, 1.1, 2.4), Vector3(0.0, BEAM_TOP - 1.35, 0.0), CONCRETE)
	Copies.add(self, "%s_Arms" % line["id"], arm.get_mesh(), arms)
	var column := MassBuilder.new()
	column.box(Vector3(2.2, 1.0, 1.8), Vector3(0.0, -0.5, 0.0), CONCRETE)
	Copies.add(self, "%s_Columns" % line["id"], column.get_mesh(), columns)
	_make_solid("%s_ColumnBodies" % line["id"], Vector3(2.2, 1.0, 1.8), columns)


## Eight-sided round the track, what holds the train on the inside.
func _build_hoop(to: MassBuilder, color: Color) -> void:
	const DEEP: float = 1.5
	const THICK: float = HOOP_OUT - HOOP_IN
	var middle := (HOOP_IN + HOOP_OUT) * 0.5
	for i in 8:
		var turn := Basis(Vector3.BACK, TAU * i / 8.0)
		var long := tan(PI / 8.0) * 2.0
		to.box(Vector3(long * HOOP_OUT, THICK, DEEP), turn * Vector3(0.0, middle, 0.0), STEEL, turn)
		to.lamp(Vector3(long * HOOP_IN * 0.7, 0.06, DEEP * 0.45), turn * Vector3(0.0, HOOP_IN - 0.02, 0.0), GUIDE, 5.0, turn)
		if i % 2 == 0:
			to.box(Vector3(1.5, THICK + 0.3, DEEP + 0.5), turn * Vector3(0.0, middle + 0.05, 0.0), DARK, turn)
			for face: float in [-1.0, 1.0]:
				to.lamp(Vector3(0.9, 0.16, 0.05), turn * Vector3(0.0, middle + 0.05, face * (DEEP * 0.5 + 0.26)), color, 4.0, turn)


## Two under every platform and the rest evenly between them.
func _get_support_places(line: Dictionary) -> PackedFloat32Array:
	var axis: MetroAxis = line["axis"]
	var stations: Array[MetroStation] = line["stations"]
	var places := PackedFloat32Array()
	for i in stations.size():
		places.append(stations[i].along - UNDER_PLATFORM)
		places.append(stations[i].along + UNDER_PLATFORM)
		if i == stations.size() - 1 and not axis.is_ring:
			break
		var from := stations[i].along + UNDER_PLATFORM
		var to := (stations[i + 1].along if i + 1 < stations.size() else axis.length + stations[0].along) - UNDER_PLATFORM
		var count := ceili((to - from) / SUPPORT_STEP)
		for k in range(1, count):
			places.append(lerpf(from, to, float(k) / count))
	return places


func _is_at_a_platform(line: Dictionary, along: float) -> bool:
	return (line["stations"] as Array[MetroStation]).any(func(station: MetroStation) -> bool:
			return is_equal_approx(absf(station.along - along), UNDER_PLATFORM))


## Platforms above the clouds are carried by engines of their own.
func _add_lifters(line: Dictionary) -> void:
	var places: Array[Transform3D] = []
	for station: MetroStation in line["stations"]:
		for along: float in [-30.0, 0.0, 30.0]:
			places.append(station.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, BEAM_TOP - 2.6, along)))
	Copies.add(self, "%s_Lifters" % line["id"], HoverShapes.get_lifter().get_mesh(), places)


# -- The tunnel through the rim -------------------------------------------

const BORE_HALF_WIDTH: float = 3.3
const BORE_TOP: float = 4.4
const BORE_FLOOR: float = -2.2
## Over the two bores of the trains a flat one for the tubes (TubeSystem): half as wide and
## half as high as it is, and its middle over the rails.
const TUBES_HALF: Vector2 = Vector2(2.75, 1.5)
const TUBES_OVER: float = BORE_TOP + 0.4 + TUBES_HALF.y


func _is_in_tunnel(line: Dictionary, along: float) -> bool:
	var tunnel: Vector2 = line.get("tunnel", Vector2(INF, INF))
	return along > tunnel.x and along < tunnel.y


## From where the rim rises over the rails to where it falls below them again. The
## terrain is a surface: what of it hangs in the bores is not drawn
## (aogashima_terrain.gdshader), and people on a train do not collide with it.
func _build_tunnel(line: Dictionary) -> void:
	var axis: MetroAxis = line["axis"]
	var from := INF
	var to := -INF
	for along in range(150, 1100, 2):
		for aside: float in [-9.0, 0.0, 9.0]:
			var place := axis.place(along, aside)
			if _ground.at(Vector2(place.origin.x, place.origin.z)) > axis.height + BORE_FLOOR:
				from = minf(from, along)
				to = maxf(to, along)
	line["tunnel"] = Vector2(from, to)

	var lining := MassBuilder.new()
	var origin := axis.place(from)
	var count := ceili((to - from) / 12.0)
	var long := (to - from) / count
	for i in count:
		var middle := from + (i + 0.5) * long
		for side: float in [-1.0, 1.0]:
			lining.frame = origin.affine_inverse() * axis.place(middle, side * MetroStation.GAUGE)
			_build_bore(lining, long + 0.02)
		lining.frame = origin.affine_inverse() * axis.place(middle)
		_build_tubes_bore(lining, long + 0.02)
	for end: float in [from, to]:
		lining.frame = origin.affine_inverse() * axis.place(end)
		_build_portal(lining)
	var tunnel := lining.furnish(self)
	tunnel.name = "Tunnel"
	tunnel.transform = origin
	## No light of the sky in there.
	var dark := ReflectionProbe.new()
	dark.name = "TunnelDark"
	dark.transform = axis.place((from + to) * 0.5)
	dark.size = Vector3((MetroStation.GAUGE + BORE_HALF_WIDTH) * 2.0 + 1.0, 20.0, to - from - 4.0)
	dark.interior = true
	dark.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	dark.intensity = 0.0
	dark.blend_distance = 6.0
	add_child(dark)

	var visual := GroundHeight.find_terrain(get_tree()).get_parent().get_parent() \
			.get_node_or_null("TerrainVisual") as MeshInstance3D
	var material := visual.material_override as ShaderMaterial if visual != null else null
	if material == null:
		push_warning("[HoverMetroSystem] no terrain material: the rim will show inside the tunnel")
		return
	var top := TUBES_OVER + TUBES_HALF.y
	var middle_up := (top + BORE_FLOOR) * 0.5
	material.set_shader_parameter("tunnel_from", axis.place(from - 6.0, 0.0, middle_up).origin)
	material.set_shader_parameter("tunnel_to", axis.place(to + 6.0, 0.0, middle_up).origin)
	material.set_shader_parameter("tunnel_half", Vector2(
			MetroStation.GAUGE + BORE_HALF_WIDTH, (top - BORE_FLOOR) * 0.5))


## Both ends of the bore for the tubes, the middle of it, out along the line. For whoever
## plans them.
func get_tubes_bore() -> Array[Transform3D]:
	for line in _lines:
		if line.has("tunnel"):
			var axis: MetroAxis = line["axis"]
			return [axis.place(line["tunnel"].x, 0.0, TUBES_OVER), axis.place(line["tunnel"].y, 0.0, TUBES_OVER)]
	return []


## A ring of the lining with its lamps: at 40 m/s they beat past the windows.
func _build_bore(to: MassBuilder, long: float) -> void:
	var height := BORE_TOP - BORE_FLOOR
	var middle := (BORE_TOP + BORE_FLOOR) * 0.5
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.4, height, long), Vector3(side * (BORE_HALF_WIDTH + 0.2), middle, 0.0), CONCRETE.darkened(0.35))
		to.box(Vector3(0.12, 0.5, long), Vector3(side * (BORE_HALF_WIDTH - 0.04), 0.2, 0.0), STEEL)
		to.box(Vector3(0.3, height, 0.7), Vector3(side * (BORE_HALF_WIDTH - 0.06), middle, long * 0.5), CONCRETE)
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.1, 0.16, 1.6), Vector3(side * (BORE_HALF_WIDTH - 0.06), 2.6, 0.0), WARM, 7.0)
	to.box(Vector3(BORE_HALF_WIDTH * 2.0 + 0.8, 0.4, long), Vector3(0.0, BORE_TOP + 0.2, 0.0), CONCRETE.darkened(0.35))
	to.box(Vector3(BORE_HALF_WIDTH * 2.0 + 0.8, 0.4, long), Vector3(0.0, BORE_FLOOR - 0.2, 0.0), DARK)


## As wide outside as both bores below: the hill is cut away over all of it.
func _build_tubes_bore(to: MassBuilder, long: float) -> void:
	var out := MetroStation.GAUGE + BORE_HALF_WIDTH + 0.4
	var high := TUBES_HALF.y * 2.0
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(out - TUBES_HALF.x, high, long), Vector3(side * (out + TUBES_HALF.x) * 0.5, TUBES_OVER, 0.0),
				CONCRETE.darkened(0.4))
		to.box(Vector3(0.24, high, 0.5), Vector3(side * (TUBES_HALF.x - 0.1), TUBES_OVER, long * 0.5), STEEL)
		to.lamp(Vector3(0.12, 0.12, long * 0.45), Vector3(side * (TUBES_HALF.x - 0.08), TUBES_OVER - 1.3, 0.0), GUIDE, 3.0)
	to.box(Vector3(out * 2.0, 0.4, long), Vector3(0.0, TUBES_OVER + TUBES_HALF.y + 0.2, 0.0), CONCRETE.darkened(0.4))
	## Its floor are the roofs of the two below, and this between them.
	to.box(Vector3((MetroStation.GAUGE - BORE_HALF_WIDTH) * 2.0, 0.4, long), Vector3(0.0, BORE_TOP + 0.19, 0.0), DARK)
	to.lamp(Vector3(TUBES_HALF.x * 2.0, 0.1, 0.16), Vector3(0.0, TUBES_OVER + TUBES_HALF.y - 0.06, long * 0.5 - 0.4), WARM, 6.0)


func _build_portal(to: MassBuilder) -> void:
	var out := MetroStation.GAUGE + BORE_HALF_WIDTH
	var between := MetroStation.GAUGE - BORE_HALF_WIDTH
	to.box(Vector3(between * 2.0, 10.5, 4.0), Vector3(0.0, BORE_TOP - 5.25, 0.0), CONCRETE)
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(5.0, 15.0, 4.0), Vector3(side * (out + 2.5), BORE_TOP - 4.5, 0.0), CONCRETE)
		to.box(Vector3(1.0, 17.0, 5.0), Vector3(side * (out + 0.9), BORE_TOP - 4.5, 0.0), STEEL)
	var high := TUBES_HALF.y * 2.0 + 0.4
	var wing := out + 5.0 - TUBES_HALF.x
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(wing, high, 4.0), Vector3(side * (TUBES_HALF.x + wing * 0.5), BORE_TOP + high * 0.5, 0.0), CONCRETE)
		to.box(Vector3(0.5, high, 5.0), Vector3(side * (TUBES_HALF.x + 0.25), BORE_TOP + high * 0.5, 0.0), STEEL)
	to.box(Vector3(out * 2.0 + 10.0, 1.8, 4.0), Vector3(0.0, BORE_TOP + high + 0.9, 0.0), CONCRETE)
	to.box(Vector3(TUBES_HALF.x * 2.0 + 1.4, 0.6, 5.0), Vector3(0.0, BORE_TOP + high + 0.3, 0.0), STEEL)
	to.box(Vector3(out * 2.0 + 2.8, 0.4, 5.0), Vector3(0.0, BORE_TOP + 0.2, 0.0), STEEL)
	for z: float in [-2.53, 2.53]:
		to.lamp(Vector3(out * 2.0, 0.18, 0.08), Vector3(0.0, BORE_TOP + 0.1, z), GUIDE, 5.0)


# -- Everything that is drawn many times ----------------------------------

func _build_shells(trains: int) -> void:
	var finish := HoverFleet.make_outline_finish(MetroCar.BARS_AT)
	_cabs = HoverFleet.add_copies(self, "Cabs_Trains", MetroCar.get_part(&"CabFar"), trains * 2, finish,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_middles = HoverFleet.add_copies(self, "Middles_Trains", MetroCar.get_part(&"MiddleFar"), trains * 2, finish,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	for line in _lines:
		for t in line["trains"].size():
			_draw_shells(line, t, 0.0)


## `places` stand on their heads: from the top of a column down, as long as their scale.
func _make_solid(node_name: String, size: Vector3, places: Array[Transform3D]) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	for place in places:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var down := place.basis.y.length()
		shape.size = Vector3(size.x, down, size.z)
		collider.shape = shape
		collider.transform = Transform3D(place.basis.orthonormalized(), place * Vector3(0.0, -0.5, 0.0))
		body.add_child(collider)
	add_child(body)


func _make_solid_as(node_name: String, shape: Shape3D, places: Array[Transform3D]) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	for place in places:
		var owner_id := body.create_shape_owner(body)
		body.shape_owner_set_transform(owner_id, place)
		body.shape_owner_add_shape(owner_id, shape)
	add_child(body)

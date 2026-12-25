# =============================================================================
# metro_car.gd — MetroCar: a Carriage dressed as a car of the metro.
#
# Doors on both sides, because a train leaves a terminal the way it came. The
# cars at the two ends have a cab at -Z; the last one simply stands the other way
# round in the train.
#
# Meshes and shapes are built once per colour and shared.
# =============================================================================
extends Carriage
class_name MetroCar

const HALF_WIDTH: float = 2.3
const HALF_LENGTH: float = 9.2
const WALL: float = 0.12
const CEILING: float = 2.66
const DOORS: Array[float] = [-6.0, 0.0, 6.0]
const DOOR_WIDTH: float = 1.7
const DOOR_HEIGHT: float = 2.1
## The cab: where its rear wall stands and where the windscreen ends.
const CAB_WALL: float = -7.45
const CAB_END: float = -10.5
const DRIVER_SEAT: Vector3 = Vector3(0.0, 0.0, -8.75)
## The levers on both sides of it, from the seat.
const LEVER: Vector3 = Vector3(0.37, 0.31, -0.36)
const SEAT_HEIGHT: float = 0.46
const SEAT_PITCH: float = 0.56
## Beyond this nobody sees in.
const INSIDE_RANGE: float = 420.0

const HULL: Color = Color("4a545e")
const DARK: Color = Color("202d35")
const IRON: Color = Color("384856")
const TEAL: Color = Color("386064")
const CHALK: Color = Color("a89f8c")
const RUST: Color = Color("a44531")
const PAINT: Color = Color("edac45")
const WARM: Color = Color("ffe2b8")
const ICE: Color = Color("8ce5df")
const HEAD: Color = Color("fff2d0")
const TAIL: Color = Color("ff3a30")

var has_cab: bool = false
var benches: Seats
var speaker: Speaker
## Null without a cab.
var driver_seat: Seats = null

var _leaves: Dictionary[int, Array] = {-1: [], 1: []}
var _shutters: Dictionary[int, Array] = {-1: [], 1: []}
## What the panels at both ends of the car say, and the one on the driver's desk.
var _panels: Array[Label3D] = []
var _desk: Label3D = null
var _head_lamps: MeshInstance3D = null
var _tail_lamps: MeshInstance3D = null
var _open: Dictionary[int, float] = {-1: 0.0, 1: 0.0}

static var _built: Dictionary[String, MassBuilder] = {}


static func create(color: Color, with_cab: bool) -> MetroCar:
	var car := MetroCar.new()
	car.has_cab = with_cab
	var front := CAB_END if with_cab else -HALF_LENGTH
	car.room = AABB(
			Vector3(-HALF_WIDTH, 0.0, front),
			Vector3(HALF_WIDTH * 2.0, CEILING, HALF_LENGTH - front))
	car.is_open = false
	car.benches = Seats.new(_get_seats(with_cab))
	car.benches.height = SEAT_HEIGHT
	car.add_child(car.benches)
	car.speaker = Speaker.new(&"pa_train", Vector3(0.0, CEILING - 0.15, 0.0))
	car.add_child(car.speaker)
	_get_part("body %s %s" % [color.to_html(), with_cab], _build_body.bind(color, with_cab)) \
			.furnish(car, car).visibility_range_end = INSIDE_RANGE * 1.2
	for side: int in [-1, 1]:
		for way: int in [-1, 1]:
			var leaf := _get_part("leaf %s %d %d" % [color.to_html(), side, way],
					_build_leaves.bind(side, way, color)).furnish(car)
			leaf.visibility_range_end = INSIDE_RANGE
			car._leaves[side].append(leaf)
		for shutter in _get_part("shutter %d" % side, _build_shutters.bind(side)).add_solids(car):
			car._shutters[side].append(shutter)
	for z: float in [-4.6, 4.6]:
		car.add_child(_make_light(Vector3(0.0, CEILING - 0.3, z)))
	for way: float in [-1.0, 1.0]:
		var z := (CAB_WALL + 0.1 if way > 0.0 else HALF_LENGTH - 0.22) if with_cab else -way * (HALF_LENGTH - 0.22)
		car._panels.append(_make_label(Vector3(0.0, 2.42, z), 0.0 if way > 0.0 else PI, 0.0034, 26.0))
	for panel in car._panels:
		car.add_child(panel)
	if with_cab:
		car.driver_seat = Seats.new([Transform3D(Basis.IDENTITY, DRIVER_SEAT + Vector3.UP * SEAT_HEIGHT)])
		car.driver_seat.name = "DriverSeat"
		car.driver_seat.has_controls = true
		car.driver_seat.beside = Vector3(0.85, 0.0, 0.3)
		car.driver_seat.reach = 1.2
		car.driver_seat.hands = PackedVector3Array([LEVER * Vector3(-1.0, 1.0, 1.0), LEVER])
		car.add_child(car.driver_seat)
		car._desk = _make_label(Vector3(0.0, 1.01, -10.16), 0.0, 0.0014, 5.0)
		car.add_child(car._desk)
		var legend := _make_label(Vector3(0.0, 0.812, -9.72), 0.0, 0.0007, 3.0)
		legend.text = "W  POWER      S  BRAKE      SPACE  DOORS      F  LEAVE"
		legend.rotate_object_local(Vector3.RIGHT, -PI * 0.5 + 0.2)
		legend.modulate = CHALK
		car.add_child(legend)
		car._head_lamps = _get_part("head", _build_lamps.bind(HEAD, 6.0)).furnish(car)
		car._tail_lamps = _get_part("tail", _build_lamps.bind(TAIL, 4.0)).furnish(car)
		car.set_leading(true)
	return car


func get_benches() -> Array[Seats]:
	return [benches]


## At the poles beside the doors.
func get_standing_places() -> PackedVector3Array:
	var places := PackedVector3Array()
	for door in DOORS:
		for side: float in [-1.0, 1.0]:
			for way: float in [-1.0, 1.0]:
				places.append(Vector3(side * 0.95, 0.0, door + way * 1.15))
	return places


## Opens the doors of one side to a part of their width, 0 to 1, and shuts the other.
func set_doors(side: int, open: float) -> void:
	for each: int in [-1, 1]:
		var part := smoothstep(0.0, 1.0, open) if each == side else 0.0
		if is_equal_approx(part, _open[each]):
			continue
		if _open[each] == 0.0 or _open[each] == 1.0:
			SoundSystems.play_at(&"doors_open" if part > 0.0 and _open[each] == 0.0 else &"doors_close",
					global_transform * Vector3(each * HALF_WIDTH, 1.2, 0.0))
		_open[each] = part
		_leaves[each][0].position.z = -part * DOOR_WIDTH * 0.5
		_leaves[each][1].position.z = part * DOOR_WIDTH * 0.5
		for shutter: CollisionShape3D in _shutters[each]:
			shutter.disabled = part > 0.7
	is_open = _open[side] > 0.7


func set_leading(is_leading: bool) -> void:
	if has_cab:
		_head_lamps.visible = is_leading
		_tail_lamps.visible = not is_leading


func set_panels(text: String) -> void:
	for panel in _panels:
		if panel.text != text:
			panel.text = text


func set_desk(text: String) -> void:
	if _desk != null and _desk.text != text:
		_desk.text = text


## Somebody stands where a door of this side is about to shut.
func is_doorway_taken(side: int) -> bool:
	var into := global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(PASSENGERS):
		var at := into * (node as Node3D).global_position
		if absf(at.x - side * HALF_WIDTH) < 0.55 and at.y > -0.5 and at.y < 2.0 \
				and DOORS.any(func(door: float) -> bool:
					return absf(at.z - door) < DOOR_WIDTH * 0.5 + 0.2):
			return true
	return false


static func _make_label(at: Vector3, yaw: float, pixel: float, seen_from: float) -> Label3D:
	var label := Label3D.new()
	label.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = PAINT
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = seen_from
	return label


## The strips in the ceiling only shine; this is what falls on people.
static func _make_light(at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = WARM
	light.light_energy = 1.3
	light.omni_range = 7.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28.0
	light.distance_fade_length = 10.0
	return light


static func _get_part(key: String, build: Callable) -> MassBuilder:
	if not _built.has(key):
		var builder := MassBuilder.new()
		build.call(builder)
		_built[key] = builder
	return _built[key]


## Along a side: what lies between the doors, from and to.
static func _get_spans(with_cab: bool) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var from := CAB_WALL if with_cab else -HALF_LENGTH
	for door in DOORS:
		spans.append(Vector2(from, door - DOOR_WIDTH * 0.5))
		from = door + DOOR_WIDTH * 0.5
	spans.append(Vector2(from, HALF_LENGTH))
	return spans


## Benches stand where a span is long enough for them.
static func _get_benches(with_cab: bool) -> Array[Vector2]:
	var benches: Array[Vector2] = []
	for span in _get_spans(with_cab):
		var length := floorf((span.y - span.x - 0.4) / SEAT_PITCH) * SEAT_PITCH
		if length > SEAT_PITCH * 1.5:
			var middle := (span.x + span.y) * 0.5
			benches.append(Vector2(middle - length * 0.5, middle + length * 0.5))
	return benches


static func _get_seats(with_cab: bool) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for side: int in [-1, 1]:
		for bench in _get_benches(with_cab):
			for i in roundi((bench.y - bench.x) / SEAT_PITCH):
				places.append(Transform3D(
						Basis(Vector3.UP, PI * 0.5 * side),
						Vector3(side * 1.86, SEAT_HEIGHT, bench.x + (i + 0.5) * SEAT_PITCH)))
	return places


static func _build_body(to: MassBuilder, color: Color, with_cab: bool) -> void:
	var length := HALF_LENGTH * 2.0
	# Underneath: frame, tanks and the strips it floats on.
	to.block(Vector3(4.4, 0.16, length), Vector3(0.0, -0.08, 0.0), DARK)
	to.box(Vector3(3.5, 0.62, length - 1.4), Vector3(0.0, -0.46, 0.0), IRON)
	to.box(Vector3(4.2, 0.3, 4.6), Vector3(0.0, -0.4, 3.2), DARK)
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.42, 0.1, length - 3.0), Vector3(side * 1.25, -0.82, 0.0), ICE, 2.2)
	# The floor and a worn way along the middle.
	to.box(Vector3(4.3, 0.02, length - 0.3), Vector3(0.0, 0.0, 0.0), DARK.lightened(0.10))
	to.box(Vector3(1.5, 0.024, length - 0.5), Vector3(0.0, 0.002, 0.0), DARK.lightened(0.22))

	for side: int in [-1, 1]:
		_build_side(to, side, color, with_cab)

	# Roof: a flat lid with bent edges, and what breathes on top of it.
	to.prism(PackedVector2Array([
		Vector2(-HALF_WIDTH, 2.7), Vector2(-1.72, 3.18), Vector2(1.72, 3.18), Vector2(HALF_WIDTH, 2.7),
	]), -HALF_LENGTH, HALF_LENGTH, HULL.darkened(0.15))
	to.solid(Vector3(HALF_WIDTH * 2.0, 0.3, length), Vector3(0.0, 2.85, 0.0))
	for z: float in [-4.6, 3.8]:
		to.box(Vector3(2.2, 0.34, 3.4), Vector3(0.0, 3.3, z), IRON)
		to.box(Vector3(1.6, 0.06, 2.6), Vector3(0.0, 3.5, z), DARK)
	to.lamp(Vector3(4.36, 0.03, length - 0.2), Vector3(0.0, CEILING + 0.02, 0.0), CHALK, 0.35)
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.2, 0.05, length - 1.6), Vector3(side * 0.95, CEILING - 0.02, 0.0), WARM, 3.2)
	to.box(Vector3(0.9, 0.09, length - 1.0), Vector3(0.0, CEILING - 0.03, 0.0), IRON)

	_build_end(to, HALF_LENGTH, 1.0)
	if with_cab:
		_build_cab(to, color)
	else:
		_build_end(to, -HALF_LENGTH, -1.0)

	# Poles to hold on to: one in every entrance, a pair at every bench.
	for door in DOORS:
		to.box(Vector3(0.05, CEILING, 0.05), Vector3(0.0, CEILING * 0.5, door), PAINT)


static func _build_side(to: MassBuilder, side: int, color: Color, with_cab: bool) -> void:
	var x := side * (HALF_WIDTH - WALL * 0.5)
	for span in _get_spans(with_cab):
		var long := span.y - span.x
		var z := (span.x + span.y) * 0.5
		to.box(Vector3(WALL * 0.6, 1.25, long), Vector3(side * (HALF_WIDTH - 0.036), 0.28, z), HULL)
		to.box(Vector3(WALL * 0.4, 0.9, long), Vector3(side * (HALF_WIDTH - 0.096), 0.45, z), TEAL)
		to.lamp(Vector3(0.05, 0.22, long), Vector3(side * (HALF_WIDTH + 0.01), 0.68, z), color, 0.5)
		to.box(Vector3(WALL, 0.62, long), Vector3(x, 2.39, z), HULL)
		# Lit from below by nothing but itself, or the windows are black from outside.
		to.lamp(Vector3(0.03, 0.56, long), Vector3(side * (HALF_WIDTH - WALL - 0.01), 2.38, z), CHALK, 0.45)
		to.pane(Vector3(0.02, 1.2, long), Vector3(x, 1.49, z))
		var posts := maxi(roundi(long / 2.2), 1)
		for i in posts + 1:
			var at := lerpf(span.x + 0.07, span.y - 0.07, float(i) / posts)
			to.box(Vector3(WALL + 0.02, 1.24, 0.14), Vector3(x, 1.49, at), HULL)
		to.solid(Vector3(0.24, CEILING + 0.2, long), Vector3(side * (HALF_WIDTH - 0.1), CEILING * 0.5, z))
	for door in DOORS:
		to.box(Vector3(WALL, 0.6, DOOR_WIDTH), Vector3(x, 2.4, door), HULL)
		to.lamp(Vector3(0.03, 0.1, DOOR_WIDTH - 0.3), Vector3(side * (HALF_WIDTH - WALL - 0.02), 2.2, door), color, 2.4)
		to.solid(Vector3(0.24, 0.6, DOOR_WIDTH), Vector3(side * (HALF_WIDTH - 0.1), 2.4, door))
		to.box(Vector3(0.32, 0.026, DOOR_WIDTH), Vector3(side * (HALF_WIDTH - 0.17), 0.003, door), PAINT)

	for bench in _get_benches(with_cab):
		var long := bench.y - bench.x
		var z := (bench.x + bench.y) * 0.5
		to.box(Vector3(0.52, 0.07, long), Vector3(side * 1.89, SEAT_HEIGHT - 0.035, z), RUST)
		to.box(Vector3(0.07, 0.5, long), Vector3(side * 2.13, 0.74, z), RUST)
		to.box(Vector3(0.36, 0.36, long - 0.1), Vector3(side * 1.98, 0.21, z), DARK)
		to.solid(Vector3(0.5, MetroStation.BENCH_SOLID, long), Vector3(side * 1.92, MetroStation.BENCH_SOLID * 0.5, z))
		for i in range(1, roundi(long / SEAT_PITCH)):
			to.box(Vector3(0.5, 0.012, 0.025), Vector3(side * 1.89, SEAT_HEIGHT + 0.004, bench.x + i * SEAT_PITCH), DARK)
		for end: float in [bench.x - 0.06, bench.y + 0.06]:
			to.box(Vector3(0.05, CEILING, 0.05), Vector3(side * 1.62, CEILING * 0.5, end), PAINT)
			to.pane(Vector3(0.5, 0.95, 0.02), Vector3(side * 1.89, 0.98, end))


## The end of a car: a wall with a locked door in it and a window in that.
static func _build_end(to: MassBuilder, z: float, way: float) -> void:
	var at := z - way * WALL * 0.5
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(1.75, CEILING, WALL), Vector3(side * 1.36, CEILING * 0.5, at), HULL)
		to.box(Vector3(1.7, 1.5, 0.03), Vector3(side * 1.36, 0.8, at - way * 0.07), TEAL)
	to.box(Vector3(1.0, 1.0, WALL * 0.7), Vector3(0.0, 0.5, at), IRON)
	to.box(Vector3(1.0, 0.56, WALL * 0.7), Vector3(0.0, 2.4, at), IRON)
	to.pane(Vector3(1.0, 1.15, 0.02), Vector3(0.0, 1.56, at))
	to.solid(Vector3(HALF_WIDTH * 2.0, CEILING, 0.24), Vector3(0.0, CEILING * 0.5, at))
	to.box(Vector3(1.6, 2.3, 0.62), Vector3(0.0, 1.1, z + way * 0.28), DARK)


## A room for one, with the whole city in the windscreen.
static func _build_cab(to: MassBuilder, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		to.block(Vector3(1.6, CEILING, WALL), Vector3(side * 1.4, CEILING * 0.5, CAB_WALL), TEAL)
		# Sides of the cab, narrowing to the nose.
		to.box(Vector3(WALL, 1.5, 3.1), Vector3(side * 2.2, 0.2, -9.0), HULL)
		to.pane(Vector3(0.02, 1.2, 2.3), Vector3(side * 2.2, 1.5, -8.6))
		to.box(Vector3(WALL, 1.3, 0.2), Vector3(side * 2.2, 1.5, -9.75), HULL)
		to.solid(Vector3(0.24, CEILING, 3.3), Vector3(side * 2.2, CEILING * 0.5, -9.0))
		to.lamp(Vector3(0.05, 0.22, 3.0), Vector3(side * 2.27, 0.68, -9.0), color, 0.5)
	to.box(Vector3(1.2, 0.56, WALL), Vector3(0.0, 2.38, CAB_WALL), TEAL)
	to.solid(Vector3(1.2, 0.5, WALL), Vector3(0.0, 2.41, CAB_WALL))
	to.block(Vector3(4.4, 0.16, 2.0), Vector3(0.0, -0.08, -10.1), DARK)
	to.box(Vector3(4.4, 0.5, 1.9), Vector3(0.0, 2.93, -10.0), HULL.darkened(0.15))
	to.solid(Vector3(4.6, 0.3, 2.2), Vector3(0.0, 2.85, -10.2))
	# The nose: a low bow and a windscreen leaning back over it.
	to.box(Vector3(4.4, 1.5, 0.9), Vector3(0.0, 0.1, -10.75), HULL, Basis(Vector3.RIGHT, 0.12))
	to.box(Vector3(3.6, 0.5, 0.5), Vector3(0.0, -0.45, -11.1), DARK)
	to.lamp(Vector3(4.2, 0.16, 0.06), Vector3(0.0, 0.74, -11.16), color, 0.8)
	var lean := Basis(Vector3.RIGHT, 0.36)
	to.pane(Vector3(4.3, 1.95, 0.02), Vector3(0.0, 1.76, -10.72), lean)
	for x: float in [-2.12, 2.12]:
		to.box(Vector3(0.12, 1.98, 0.1), Vector3(x, 1.76, -10.72), HULL, lean)
	to.solid(Vector3(4.6, CEILING, 0.3), Vector3(0.0, CEILING * 0.5, -10.72))
	# The desk with its lights.
	to.block(Vector3(3.4, 0.72, 0.6), Vector3(0.0, 0.36, -10.1), IRON)
	to.box(Vector3(3.5, 0.06, 0.85), Vector3(0.0, 0.78, -9.98), DARK, Basis(Vector3.RIGHT, 0.2))
	for i in 7:
		var x := (i - 3) * 0.36 - 0.1
		to.lamp(Vector3(0.24 if i % 3 != 1 else 0.1, 0.02, 0.1), Vector3(x, 0.845, -10.08), ICE if i % 3 == 0 else PAINT, 0.7, Basis(Vector3.RIGHT, 0.2))
		to.box(Vector3(0.2, 0.03, 0.12), Vector3(x, 0.82, -9.84), IRON, Basis(Vector3.RIGHT, 0.2))
	to.box(Vector3(1.5, 0.3, 0.05), Vector3(0.0, 1.0, -10.2), DARK, Basis(Vector3.RIGHT, -0.2))
	# The driver's seat.
	to.box(Vector3(0.56, 0.1, 0.52), DRIVER_SEAT + Vector3(0.0, SEAT_HEIGHT - 0.05, 0.0), RUST)
	to.box(Vector3(0.52, 0.75, 0.1), DRIVER_SEAT + Vector3(0.0, 0.88, 0.3), RUST)
	to.box(Vector3(0.2, 0.4, 0.2), DRIVER_SEAT + Vector3(0.0, 0.2, 0.0), DARK)
	for side: float in [-1.0, 1.0]:
		var lever := DRIVER_SEAT + LEVER * Vector3(side, 1.0, 1.0) + Vector3.UP * SEAT_HEIGHT
		to.box(Vector3(0.13, lever.y - 0.1, 0.34), Vector3(lever.x, (lever.y - 0.1) * 0.5, lever.z), IRON)
		to.box(Vector3(0.03, 0.14, 0.03), lever + Vector3.DOWN * 0.05, DARK)
		to.box(Vector3(0.1, 0.035, 0.035), lever, PAINT)


## One wing of every door of a side: `way` is where it slides, -1 to the front.
static func _build_leaves(to: MassBuilder, side: int, way: int, color: Color) -> void:
	for door in DOORS:
		var at := Vector3(side * (HALF_WIDTH + 0.045), 0.0, door + way * DOOR_WIDTH * 0.25)
		var wide := DOOR_WIDTH * 0.5 - 0.015
		to.box(Vector3(0.05, 0.92, wide), at + Vector3.UP * 0.46, HULL.lightened(0.08))
		to.box(Vector3(0.05, 0.3, wide), at + Vector3.UP * 1.96, HULL.lightened(0.08))
		to.lamp(Vector3(0.056, 0.22, wide), at + Vector3.UP * 0.68, color, 0.5)
		for edge: float in [-1.0, 1.0]:
			to.box(Vector3(0.05, 1.0, 0.1), at + Vector3(0.0, 1.4, edge * (wide * 0.5 - 0.05)), HULL.lightened(0.08))
		to.pane(Vector3(0.02, 0.92, wide - 0.2), at + Vector3.UP * 1.4)


static func _build_shutters(to: MassBuilder, side: int) -> void:
	for door in DOORS:
		to.solid(Vector3(0.24, DOOR_HEIGHT, DOOR_WIDTH), Vector3(side * (HALF_WIDTH - 0.1), DOOR_HEIGHT * 0.5, door))


static func _build_lamps(to: MassBuilder, color: Color, energy: float) -> void:
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.95, 0.24, 0.08), Vector3(side * 1.45, 0.28, -11.19), color, energy)

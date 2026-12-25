# =============================================================================
# hover_bus.gd — HoverBus: a Carriage dressed as the flying bus of the city.
#
# Two doors on the right, a seat at the controls, places for twenty. Four engines carry
# it: two pods on the roof behind, two under the nose. Somebody flies it along its lane
# (BusFlyer), or whoever sits down in front does (AirTraffic).
#
# The origin is the middle of the floor, -Z the front.
# =============================================================================
extends Carriage
class_name HoverBus

const HALF_WIDTH: float = 1.45
const HALF_LENGTH: float = 5.3
const LENGTH: float = HALF_LENGTH * 2.0
const CEILING: float = 2.3
## The floor over whatever it stands on.
const FLOOR_UP: float = 0.46
const DOORS: Array[float] = [-3.7, 0.95]
const DOOR_WIDTH: float = 1.3
const DOOR_HEIGHT: float = 2.05
const SEAT_HEIGHT: float = 0.46
const ROW: float = 0.8
const DRIVER: Vector3 = Vector3(-0.78, 0.0, -4.1)
const WHEEL: Transform3D = Transform3D(Basis(Vector3.RIGHT, -1.05), Vector3(-0.78, 0.97, -4.62))
const WHEEL_RADIUS: float = 0.18
## On the pole behind the rear door.
const TOKEN_BOX: Vector3 = Vector3(HALF_WIDTH - 0.5, 1.05, 0.95 + DOOR_WIDTH * 0.5 + 0.1)
const DETAIL_RANGE: float = 260.0
## Seconds.
const AFTER_THE_DOORS: float = 1.5

const DARK: Color = Color("202d35")
const IRON: Color = Color("384856")
const TEAL: Color = Color("386064")
const CHALK: Color = Color("a89f8c")
const RUST: Color = Color("a44531")
const MARK: Color = Color("edac45")
const OCHRE: Color = Color("b97a24")
const WARM: Color = Color("ffe2b8")
const ICE: Color = Color("8ce5df")
const HEAD: Color = Color("fff2d0")
const TAIL: Color = Color("ff3a30")

## Every kind of seat has its own place to stand beside it.
var benches: Array[Seats] = []
var driver_seat: Seats
var _wheel: float = 0.0
var fares: FareBox

var _wings: Array[MeshInstance3D] = []
var _shutters: Array[CollisionShape3D] = []
var _open: float = -1.0
var _panel: Label3D
var _speaker: Speaker
var _front: Label3D
var _desk: Label3D

static var _built: Dictionary[String, MassBuilder] = {}


static func create() -> HoverBus:
	var bus := HoverBus.new()
	bus.room = AABB(
			Vector3(-HALF_WIDTH, 0.0, -HALF_LENGTH), Vector3(HALF_WIDTH * 2.0, CEILING, HALF_LENGTH * 2.0))
	_get_part("body", _build_body).furnish(bus, bus).visibility_range_end = DETAIL_RANGE
	for way: int in [-1, 1]:
		var wing := _get_part("wing %d" % way, _build_wings.bind(way)).furnish(bus)
		wing.visibility_range_end = DETAIL_RANGE
		bus._wings.append(wing)
	bus._shutters = _get_part("shutters", _build_shutters).add_solids(bus)
	bus._speaker = Speaker.new(&"pa_train", Vector3(0.0, CEILING - 0.15, 0.0))
	bus.add_child(bus._speaker)
	bus._add_seats()
	for z: float in [-2.6, 2.4]:
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, CEILING - 0.3, z)
		light.light_color = WARM
		light.light_energy = 1.0
		light.omni_range = 5.5
		light.distance_fade_enabled = true
		light.distance_fade_begin = 30.0
		light.distance_fade_length = 10.0
		bus.add_child(light)
	bus._panel = _make_label(Vector3(0.0, 2.12, -4.72), 0.0, 0.0022, 14.0)
	bus.add_child(bus._panel)
	bus._desk = _make_label(Vector3(-0.78, 1.0, -4.93), 0.0, 0.0010, 4.0)
	bus.add_child(bus._desk)
	bus._front = _make_label(Vector3(0.0, 2.5, -HALF_LENGTH - 0.03), PI, 0.0034, 90.0)
	bus.add_child(bus._front)
	bus.fares = FareBox.new(bus)
	bus.add_child(bus.fares)
	bus.set_doors(0.0)
	return bus


func get_benches() -> Array[Seats]:
	return benches


## In the nook before the rear door and at the end of the aisle. Anywhere else one is
## in the way of a door.
func get_standing_places() -> PackedVector3Array:
	return PackedVector3Array([Vector3(0.95, 0.0, -0.05), Vector3(0.24, 0.0, 4.6)])


func get_aisle(z: float) -> Vector3:
	return Vector3(0.24, 0.0, z)


## 0 shut, 1 open.
func set_doors(open: float) -> void:
	var part := smoothstep(0.0, 1.0, open)
	if is_equal_approx(part, _open):
		return
	if _open == 0.0 or _open == 1.0:
		var is_opening := _open == 0.0
		SoundSystems.play_at(&"doors_open" if is_opening else &"doors_close",
				global_transform * Vector3(HALF_WIDTH, 1.2, DOORS[1]), 3.0)
		if is_opening:
			SoundSystems.play_at(&"bus_stop", global_transform * Vector3(HALF_WIDTH, 2.2, 0.0))
	_open = part
	_wings[0].position.z = -part * DOOR_WIDTH * 0.5
	_wings[1].position.z = part * DOOR_WIDTH * 0.5
	for shutter in _shutters:
		shutter.disabled = part > 0.7
	is_open = part > 0.7


func set_line(text: String) -> void:
	_front.text = text


## The next dock, written and, to a player on board, said.
func set_panel(text: String) -> void:
	if _panel.text == text:
		return
	if _panel.text != "" and SoundSystems.cabin == self:
		_speaker.say([StringName("dock_" + VoiceLine.slug(text))], AFTER_THE_DOORS)
	_panel.text = text


func set_desk(text: String) -> void:
	if _desk.text != text:
		_desk.text = text


func is_doorway_taken() -> bool:
	var into := global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(PASSENGERS):
		var at := into * (node as Node3D).global_position
		if absf(at.x - HALF_WIDTH) < 0.6 and at.y > -0.7 and at.y < 2.0 \
				and DOORS.any(func(door: float) -> bool:
					return absf(at.z - door) < DOOR_WIDTH * 0.5 + 0.2):
			return true
	return false


## Whether whoever steps out of either door has something to step on.
func has_floor_outside() -> bool:
	var space := get_world_3d().direct_space_state
	return DOORS.all(func(door: float) -> bool:
			var out := global_transform * Vector3(HALF_WIDTH + 0.6, 0.0, door)
			var ray := PhysicsRayQueryParameters3D.create(out + Vector3.UP * 0.6, out + Vector3.DOWN * 0.9, CollisionLayers.FLOOR)
			return not space.intersect_ray(ray).is_empty())


func _add_seats() -> void:
	var rows: Dictionary[float, PackedFloat32Array] = {
		-1.12: _get_left_rows(), -0.62: _get_left_rows(), 1.12: _get_right_rows(),
	}
	for x: float in rows:
		var places: Array[Transform3D] = []
		for z in rows[x]:
			places.append(Transform3D(Basis.IDENTITY, Vector3(x, SEAT_HEIGHT, z)))
		var seats := Seats.new(places)
		seats.height = SEAT_HEIGHT
		seats.beside = Vector3(0.24 - x, 0.0, -0.1)
		seats.name = "Seats%d" % benches.size()
		add_child(seats)
		benches.append(seats)
	driver_seat = Seats.new([Transform3D(Basis.IDENTITY, DRIVER + Vector3.UP * SEAT_HEIGHT)])
	driver_seat.name = "DriverSeat"
	driver_seat.has_controls = true
	driver_seat.beside = Vector3(0.85, 0.0, 0.0)
	driver_seat.reach = 1.1
	driver_seat.outside = Vector2(13.0, 3.4)
	turn_wheel(0.0, 0.0)
	add_child(driver_seat)


## What the driver does with it, -1 to 1: it goes round and their hands with it.
func turn_wheel(turn: float, delta: float) -> void:
	_wheel = move_toward(_wheel, -turn * 0.9, 3.5 * delta)
	driver_seat.hold_wheel(WHEEL, WHEEL_RADIUS, _wheel)


static func _get_left_rows() -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	for i in 9:
		rows.append(-2.35 + i * ROW)
	return rows


## Between the doors, and behind the second one.
static func _get_right_rows() -> PackedFloat32Array:
	return PackedFloat32Array([-2.35, -1.55, -0.75, 2.45, 3.25, 4.05])


static func _get_part(key: String, build: Callable) -> MassBuilder:
	if not _built.has(key):
		var builder := MassBuilder.new()
		build.call(builder)
		_built[key] = builder
	return _built[key]


static func _make_label(at: Vector3, yaw: float, pixel: float, seen_from: float) -> Label3D:
	var label := Label3D.new()
	label.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = MARK
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = seen_from
	return label


# -- What it is built of --------------------------------------------------

static func _build_body(to: MassBuilder) -> void:
	# Underneath: a dark tray, and light where it presses on the air.
	to.block(Vector3(2.8, 0.16, LENGTH - 0.1), Vector3(0.0, -0.08, 0.0), DARK)
	to.box(Vector3(2.5, 0.012, LENGTH - 0.3), Vector3(0.0, 0.0, 0.0), IRON)
	to.box(Vector3(1.1, 0.016, LENGTH - 0.6), Vector3(0.24, 0.0, 0.0), IRON.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.4, 3.4]:
			to.box(Vector3(0.7, 0.2, 2.2), Vector3(side * 0.95, -0.2, z), DARK)
			to.lamp(Vector3(0.5, 0.03, 1.9), Vector3(side * 0.95, -0.31, z), ICE, 2.6)
	_add_engines(to)

	_build_side(to, -1.0, [Vector2(-HALF_LENGTH, HALF_LENGTH)])
	var spans: Array[Vector2] = []
	var from := -HALF_LENGTH
	for door in DOORS:
		spans.append(Vector2(from, door - DOOR_WIDTH * 0.5))
		from = door + DOOR_WIDTH * 0.5
		to.box(Vector3(0.1, 0.55, DOOR_WIDTH), Vector3(HALF_WIDTH - 0.05, 2.33, door), OCHRE)
		to.solid(Vector3(0.16, 0.5, DOOR_WIDTH), Vector3(HALF_WIDTH - 0.08, 2.3, door))
		to.lamp(Vector3(0.03, 0.06, DOOR_WIDTH - 0.2), Vector3(HALF_WIDTH - 0.13, 2.08, door), WARM, 2.0)
		to.box(Vector3(0.24, 0.02, DOOR_WIDTH), Vector3(HALF_WIDTH - 0.14, 0.004, door), MARK)
		to.box(Vector3(0.05, 2.2, 0.05), Vector3(HALF_WIDTH - 0.5, 1.1, door + DOOR_WIDTH * 0.5 + 0.1), MARK)
		to.box(Vector3(0.02, 0.24, DOOR_WIDTH - 0.1), Vector3(HALF_WIDTH + 0.0, 2.36, door), DARK)
	var eye := Vector3(HALF_WIDTH - 0.5, 1.3, DOORS[0] + DOOR_WIDTH * 0.5 + 0.1)
	to.box(Vector3(0.16, 0.22, 0.12), eye, DARK)
	to.lamp(Vector3(0.09, 0.09, 0.02), eye + Vector3(0.0, 0.02, -0.065), ICE, 3.0)
	to.box(Vector3(0.2, 0.32, 0.16), TOKEN_BOX, MARK.darkened(0.45))
	to.box(Vector3(0.02, 0.1, 0.02), TOKEN_BOX + Vector3(0.0, 0.06, -0.085), DARK)
	to.lamp(Vector3(0.12, 0.02, 0.02), TOKEN_BOX + Vector3(0.0, 0.13, -0.085), MARK, 3.0)
	spans.append(Vector2(from, HALF_LENGTH))
	_build_side(to, 1.0, spans)

	# The roof, bent at the edges, with what breathes on it.
	to.prism(PackedVector2Array([
		Vector2(-HALF_WIDTH, 2.58), Vector2(-1.1, 2.84), Vector2(1.1, 2.84), Vector2(HALF_WIDTH, 2.58),
	]), -HALF_LENGTH, HALF_LENGTH, OCHRE.darkened(0.25))
	to.solid(Vector3(HALF_WIDTH * 2.0, 0.3, LENGTH), Vector3(0.0, 2.55, 0.0))
	to.box(Vector3(0.8, 0.26, 2.6), Vector3(0.0, 2.95, 2.4), IRON)
	to.box(Vector3(1.0, 0.2, 1.2), Vector3(0.0, 2.92, -2.6), DARK)
	to.lamp(Vector3(2.7, 0.03, LENGTH - 0.2), Vector3(0.0, CEILING + 0.03, 0.0), CHALK, 0.3)
	for x: float in [-0.75, 0.95]:
		to.lamp(Vector3(0.14, 0.04, LENGTH - 2.2), Vector3(x, CEILING - 0.01, 0.4), WARM, 2.6)

	_build_ends(to)
	_build_furniture(to)


## Two pods behind on the roof, two smaller ones on its shoulders in front, and a fin
## between them. The sides stay free for the doors and the dock.
static func _add_engines(to: MassBuilder) -> void:
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.5, 0.36, 1.4), Vector3(side * 0.98, 2.9, 3.0), DARK)
		HoverShapes.add_engine(to, Vector3(side * 1.04, 3.22, 3.0), 0.42, 3.4, OCHRE)
		to.box(Vector3(0.34, 0.24, 0.8), Vector3(side * 0.95, 2.82, -3.3), DARK)
		HoverShapes.add_engine(to, Vector3(side * 1.0, 3.02, -3.3), 0.27, 1.9, OCHRE)
	to.box(Vector3(0.09, 0.8, 1.5), Vector3(0.0, 3.3, 4.2), OCHRE.darkened(0.2), Basis(Vector3.RIGHT, -0.35))
	to.lamp(Vector3(0.1, 0.1, 0.2), Vector3(0.0, 3.72, 4.75), TAIL, 5.0)
	to.solid(Vector3(2.9, 1.0, 3.4), Vector3(0.0, 3.2, 3.0))


static func _build_side(to: MassBuilder, side: float, spans: Array[Vector2]) -> void:
	for span in spans:
		var long := span.y - span.x
		var z := (span.x + span.y) * 0.5
		var x := side * (HALF_WIDTH - 0.05)
		to.box(Vector3(0.1, 1.15, long), Vector3(x, 0.3, z), OCHRE)
		to.box(Vector3(0.03, 0.8, long), Vector3(side * (HALF_WIDTH - 0.115), 0.45, z), TEAL)
		to.box(Vector3(0.13, 0.16, long), Vector3(x, 0.2, z), DARK)
		to.box(Vector3(0.1, 0.48, long), Vector3(x, 2.36, z), OCHRE)
		to.pane(Vector3(0.02, 1.26, long), Vector3(x, 1.5, z))
		var posts := maxi(roundi(long / 1.6), 1)
		for i in posts + 1:
			to.box(Vector3(0.11, 1.26, 0.09), Vector3(x, 1.5, lerpf(span.x + 0.045, span.y - 0.045, float(i) / posts)), DARK)
		to.solid(Vector3(0.18, CEILING + 0.2, long), Vector3(side * (HALF_WIDTH - 0.07), CEILING * 0.5, z))


static func _build_ends(to: MassBuilder) -> void:
	# The nose: a low bow, a tall windscreen, the line over it.
	var lean := Basis(Vector3.RIGHT, 0.13)
	to.box(Vector3(2.88, 1.1, 0.3), Vector3(0.0, 0.28, -HALF_LENGTH - 0.02), OCHRE)
	to.box(Vector3(2.6, 0.3, 0.3), Vector3(0.0, -0.12, -HALF_LENGTH - 0.12), DARK)
	to.pane(Vector3(2.7, 1.5, 0.02), Vector3(0.0, 1.55, -HALF_LENGTH + 0.02), lean)
	for x: float in [-1.36, 1.36]:
		to.box(Vector3(0.12, 1.6, 0.14), Vector3(x, 1.55, -HALF_LENGTH + 0.02), DARK, lean)
	to.box(Vector3(2.88, 0.44, 0.24), Vector3(0.0, 2.48, -HALF_LENGTH + 0.12), DARK)
	to.solid(Vector3(2.9, CEILING + 0.2, 0.2), Vector3(0.0, CEILING * 0.5, -HALF_LENGTH + 0.02))
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.5, 0.2, 0.06), Vector3(side * 1.02, 0.35, -HALF_LENGTH - 0.18), HEAD, 6.0)
		to.lamp(Vector3(0.24, 0.42, 0.06), Vector3(side * 1.26, 0.55, HALF_LENGTH + 0.03), TAIL, 4.0)
	to.box(Vector3(2.88, 1.15, 0.12), Vector3(0.0, 0.3, HALF_LENGTH - 0.04), OCHRE)
	to.box(Vector3(2.88, 0.5, 0.12), Vector3(0.0, 2.36, HALF_LENGTH - 0.04), OCHRE)
	to.pane(Vector3(2.7, 1.25, 0.02), Vector3(0.0, 1.5, HALF_LENGTH - 0.04))
	for x: float in [-1.36, 0.0, 1.36]:
		to.box(Vector3(0.1, 1.26, 0.12), Vector3(x, 1.5, HALF_LENGTH - 0.04), DARK)
	to.solid(Vector3(2.9, CEILING + 0.2, 0.2), Vector3(0.0, CEILING * 0.5, HALF_LENGTH - 0.06))


static func _build_furniture(to: MassBuilder) -> void:
	# Seats look ahead. The double ones on the left are one solid row.
	for z in _get_left_rows():
		_build_seat(to, -0.87, 0.98, z)
	to.solid(Vector3(1.06, StepClimber.MAX_STEP + 0.12, ROW * 9.0), Vector3(-0.87, 0.31, -2.35 + ROW * 4.0 - 0.05))
	for z in _get_right_rows():
		_build_seat(to, 1.1, 0.5, z)
	to.solid(Vector3(0.56, StepClimber.MAX_STEP + 0.12, ROW * 3.0), Vector3(1.12, 0.31, -1.6))
	to.solid(Vector3(0.56, StepClimber.MAX_STEP + 0.12, ROW * 3.0), Vector3(1.12, 0.31, 3.2))
	for z: float in [-1.95, 0.45, 2.85]:
		to.box(Vector3(0.05, CEILING, 0.05), Vector3(-0.34, CEILING * 0.5, z), MARK)
	for x: float in [-0.2, 0.62]:
		to.box(Vector3(0.04, 0.04, 6.6), Vector3(x, 1.98, 0.9), MARK)

	# Where the driver sits: a desk, a wheel, a wall behind the back.
	to.box(Vector3(1.4, 0.75, 0.5), Vector3(-0.72, 0.38, -5.0), IRON)
	to.box(Vector3(1.45, 0.07, 0.62), Vector3(-0.72, 0.79, -4.95), DARK, Basis(Vector3.RIGHT, 0.25))
	to.box(Vector3(0.46, 0.2, 0.04), Vector3(-0.78, 0.98, -4.97), DARK, Basis(Vector3.RIGHT, -0.15))
	for i in 5:
		to.lamp(Vector3(0.11, 0.02, 0.06), Vector3(-1.3 + i * 0.13, 0.85, -4.9), ICE if i % 2 == 0 else MARK, 0.7, Basis(Vector3.RIGHT, 0.25))
	to.box(Vector3(0.05, 0.05, 0.42), Vector3(-0.78, 0.92, -4.72), DARK, Basis(Vector3.RIGHT, 0.5))
	for turn in 8:
		var angle := TAU * turn / 8.0
		to.box(Vector3(0.155, 0.03, 0.03),
				WHEEL * (Vector3(cos(angle), sin(angle), 0.0) * WHEEL_RADIUS),
				DARK.lightened(0.12), WHEEL.basis * Basis(Vector3.BACK, angle + PI * 0.5))
	to.solid(Vector3(1.45, 1.1, 0.7), Vector3(-0.72, 0.55, -4.95))
	to.box(Vector3(0.54, 0.09, 0.5), DRIVER + Vector3(0.0, SEAT_HEIGHT - 0.045, 0.0), RUST)
	to.box(Vector3(0.5, 0.75, 0.09), DRIVER + Vector3(0.0, 0.86, 0.28), RUST)
	to.box(Vector3(0.2, 0.4, 0.2), DRIVER + Vector3(0.0, 0.2, 0.0), DARK)
	to.box(Vector3(1.15, 1.1, 0.05), Vector3(-0.86, 0.55, -3.3), TEAL)
	to.pane(Vector3(1.15, 1.0, 0.02), Vector3(-0.86, 1.62, -3.3))
	to.solid(Vector3(1.15, 2.1, 0.08), Vector3(-0.86, 1.05, -3.3))
	to.box(Vector3(0.05, CEILING, 0.05), Vector3(-0.27, CEILING * 0.5, -3.3), MARK)


static func _build_seat(to: MassBuilder, x: float, wide: float, z: float) -> void:
	to.box(Vector3(wide, 0.08, 0.44), Vector3(x, SEAT_HEIGHT - 0.04, z), RUST)
	to.box(Vector3(wide, 0.62, 0.07), Vector3(x, 0.76, z + 0.25), RUST, Basis(Vector3.RIGHT, 0.12))
	to.box(Vector3(wide * 0.7, 0.4, 0.08), Vector3(x, 0.2, z + 0.12), DARK)
	to.box(Vector3(wide, 0.04, 0.05), Vector3(x, 1.08, z + 0.29), MARK)


## One wing of both doors: `way` is where it slides, -1 to the front.
static func _build_wings(to: MassBuilder, way: int) -> void:
	for door in DOORS:
		var at := Vector3(HALF_WIDTH + 0.035, 0.0, door + way * DOOR_WIDTH * 0.25)
		var wide := DOOR_WIDTH * 0.5 - 0.012
		to.box(Vector3(0.045, 0.5, wide), at + Vector3.UP * 0.22, OCHRE.lightened(0.08))
		to.box(Vector3(0.045, 0.12, wide), at + Vector3.UP * 2.0, OCHRE.lightened(0.08))
		for edge: float in [-1.0, 1.0]:
			to.box(Vector3(0.045, 1.6, 0.06), at + Vector3(0.0, 1.25, edge * (wide * 0.5 - 0.03)), DARK)
		to.pane(Vector3(0.02, 1.5, wide - 0.12), at + Vector3.UP * 1.22)


static func _build_shutters(to: MassBuilder) -> void:
	for door in DOORS:
		to.solid(Vector3(0.18, DOOR_HEIGHT, DOOR_WIDTH), Vector3(HALF_WIDTH - 0.07, DOOR_HEIGHT * 0.5, door))

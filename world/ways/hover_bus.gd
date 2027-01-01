# =============================================================================
# hover_bus.gd — HoverBus: a Carriage dressed as the flying bus of the city.
#
# Two doors on the right, a seat at the controls, places for twenty. Two engines on its
# shoulders and the pads below carry it. Somebody flies it along its lane (BusFlyer), or
# whoever sits down in front does (AirTraffic).
#
# What one sees comes from Blender (tools/coachwork/bus.py). What one bumps into, sits on
# and holds is here in numbers, and the model follows them.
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
const COUPON_BOX: Vector3 = Vector3(HALF_WIDTH - 0.5, 1.05, 0.95 + DOOR_WIDTH * 0.5 + 0.1)
const DETAIL_RANGE: float = 260.0
## Seconds.
const AFTER_THE_DOORS: float = 1.5

const MARK: Color = Color("edac45")
const OCHRE: Color = Color("b97a24")
const PEARL: Color = Color("c9d2cf")
const BLUE: Color = Color("2f5f8c")
const WARM: Color = Color("ffe2b8")

## One body in several dresses: the bus of the city, and the carriages round the island with glass over their front,
## pale one way and blue the other.
const MODELS: Dictionary[Airway.Coach, PackedScene] = {
	Airway.Coach.CITY: preload("res://assets/vehicles/bus.glb"), Airway.Coach.BELT: preload("res://assets/vehicles/belt.glb"),
	Airway.Coach.BELT_BACK: preload("res://assets/vehicles/belt.glb"),
}
const LIVERIES: Dictionary[Airway.Coach, Color] = {
	Airway.Coach.CITY: OCHRE, Airway.Coach.BELT: PEARL, Airway.Coach.BELT_BACK: BLUE,
}
## Between the linings of its sides, its floor and its ceiling.
const INSIDE: AABB = AABB(Vector3(-1.335, 0.0, -5.0), Vector3(2.67, CEILING, 10.1))
## How high the bars of light are, at the nose and at the stern (HoverFleet).
const BARS_AT: Vector2 = Vector2(0.505, 0.565)

var coach: Airway.Coach = Airway.Coach.CITY
## Every kind of seat has its own place to stand beside it.
var benches: Array[Seats] = []
var driver_seat: Seats
var _turned: float = 0.0
var fares: FareBox

## The leaves of both doors that slide ahead, and those that slide back.
var _leaves: Array[Node3D] = []
var _wheel: Node3D
var _shutters: Array[CollisionShape3D] = []
var _open: float = -1.0
var _panel: Label3D
var _speaker: Speaker
var _front: Label3D
var _desk: Label3D

static var _built: Dictionary[String, MassBuilder] = {}


static func create(of_coach: Airway.Coach = Airway.Coach.CITY) -> HoverBus:
	var bus := HoverBus.new()
	bus.coach = of_coach
	bus.room = AABB(
			Vector3(-HALF_WIDTH, 0.0, -HALF_LENGTH), Vector3(HALF_WIDTH * 2.0, CEILING, HALF_LENGTH * 2.0))
	bus._add_model()
	_get_part("solids", _build_solids).add_solids(bus)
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
	bus._front = _make_label(Vector3(0.0, 2.345, -5.18), PI, 0.0034, 90.0)
	bus.add_child(bus._front)
	bus.fares = FareBox.new(bus)
	bus.add_child(bus.fares)
	bus.set_doors(0.0)
	return bus


## All of it closed, for where one is a few pixels long (AirTraffic).
static func get_outline() -> Mesh:
	var model := MODELS[Airway.Coach.CITY].instantiate()
	var mesh := (model.get_node(^"Far") as MeshInstance3D).mesh
	model.free()
	return mesh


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
	_leaves[0].position.z = -part * DOOR_WIDTH * 0.5
	_leaves[1].position.z = part * DOOR_WIDTH * 0.5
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


func _add_model() -> void:
	var model := MODELS[coach].instantiate()
	model.name = "Model"
	model.get_node(^"Far").free()
	add_child(model)
	for part: MeshInstance3D in model.get_children():
		HoverFleet.dress(part, LIVERIES[coach], AirTraffic.BUS_RANGE, INSIDE)
		part.visibility_range_end = DETAIL_RANGE
	_leaves = [model.get_node(^"Fore"), model.get_node(^"Aft")]
	_wheel = model.get_node(^"Wheel")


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
	_turned = move_toward(_turned, -turn * 0.9, 3.5 * delta)
	_wheel.transform = WHEEL * Transform3D(Basis(Vector3.BACK, _turned), Vector3.ZERO)
	driver_seat.hold_wheel(WHEEL, WHEEL_RADIUS, _turned)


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


# -- What one bumps into --------------------------------------------------

static func _build_solids(to: MassBuilder) -> void:
	to.solid(Vector3(2.8, 0.16, LENGTH - 0.1), Vector3(0.0, -0.08, 0.0))
	# The sides, open at the doors.
	_build_side(to, -1.0, -HALF_LENGTH, HALF_LENGTH)
	var from := -HALF_LENGTH
	for door in DOORS:
		_build_side(to, 1.0, from, door - DOOR_WIDTH * 0.5)
		from = door + DOOR_WIDTH * 0.5
		to.solid(Vector3(0.16, 0.5, DOOR_WIDTH), Vector3(HALF_WIDTH - 0.08, 2.3, door))
	_build_side(to, 1.0, from, HALF_LENGTH)
	to.solid(Vector3(2.9, CEILING + 0.2, 0.2), Vector3(0.0, CEILING * 0.5, -HALF_LENGTH + 0.02))
	to.solid(Vector3(2.9, CEILING + 0.2, 0.2), Vector3(0.0, CEILING * 0.5, HALF_LENGTH - 0.06))
	# The roof and the engines on it.
	to.solid(Vector3(HALF_WIDTH * 2.0, 0.3, LENGTH), Vector3(0.0, 2.55, 0.0))
	to.solid(Vector3(2.7, 0.66, 3.4), Vector3(0.0, 3.03, 3.17))
	# Seats: higher than a step, or one walks up on them.
	to.solid(Vector3(1.06, StepClimber.MAX_STEP + 0.12, ROW * 9.0), Vector3(-0.87, 0.31, -2.35 + ROW * 4.0 - 0.05))
	to.solid(Vector3(0.56, StepClimber.MAX_STEP + 0.12, ROW * 3.0), Vector3(1.12, 0.31, -1.6))
	to.solid(Vector3(0.56, StepClimber.MAX_STEP + 0.12, ROW * 3.0), Vector3(1.12, 0.31, 3.2))
	# The desk, and the wall behind the driver.
	to.solid(Vector3(1.45, 1.1, 0.7), Vector3(-0.72, 0.55, -4.95))
	to.solid(Vector3(1.15, 2.1, 0.08), Vector3(-0.86, 1.05, -3.3))


static func _build_side(to: MassBuilder, side: float, from: float, end: float) -> void:
	to.solid(Vector3(0.18, CEILING + 0.2, end - from),
			Vector3(side * (HALF_WIDTH - 0.07), CEILING * 0.5, (from + end) * 0.5))


static func _build_shutters(to: MassBuilder) -> void:
	for door in DOORS:
		to.solid(Vector3(0.18, DOOR_HEIGHT, DOOR_WIDTH), Vector3(HALF_WIDTH - 0.07, DOOR_HEIGHT * 0.5, door))

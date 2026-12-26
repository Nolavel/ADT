# =============================================================================
# metro_car.gd — MetroCar: a Carriage dressed as a car of the metro.
#
# Doors on both sides, because a train leaves a terminal the way it came. The
# cars at the two ends have a cab at -Z; the last one simply stands the other way
# round in the train.
#
# What one sees comes from Blender (tools/coachwork/metro.py). What one bumps into, sits on
# and holds is here in numbers, and the model follows them.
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
## The levers on both sides of it, from the seat: the doors on its left, on its right the
## power and the brake.
const LEVER: Vector3 = Vector3(0.37, 0.31, -0.36)
## From its hinge to where one holds it, metres, and how far it goes either way, radians.
const LEVER_LENGTH: float = 0.47
const LEVER_TURN: float = 0.2
const SEAT_HEIGHT: float = 0.46
const SEAT_PITCH: float = 0.56
## Up to here a car has its lines and a room one sees into. Its outline takes over until all
## of the train is one (HoverMetroSystem.RETURN_RANGE).
const DETAIL_RANGE: float = 110.0
const OUTLINE_RANGE: float = 520.0
## The same for every part, so that they come and go together.
const AROUND: AABB = AABB(Vector3(-2.4, -0.9, -11.4), Vector3(4.8, 4.4, 22.8))

const CHALK: Color = Color("a89f8c")
const PAINT: Color = Color("edac45")
const WARM: Color = Color("ffe2b8")

const MODEL: PackedScene = preload("res://assets/vehicles/metro.glb")
## How high the bars of light at both ends of a train are (HoverFleet).
const BARS_AT: Vector2 = Vector2(0.42, 0.42)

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
## Over the windscreen: the line, and where the train goes.
var _front: Label3D = null
var _levers: Array[MeshInstance3D] = []
## What shines at the end of a train, from near and from afar.
var _faces: Array[MeshInstance3D] = []
var _is_leading: bool = true
var _open: Dictionary[int, float] = {-1: 0.0, 1: 0.0}

static var _solids: Dictionary[String, MassBuilder] = {}
static var _meshes: Dictionary[StringName, Mesh] = {}
static var _outline: ShaderMaterial = null
static var _shade: StandardMaterial3D = null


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
	car._add_model(color)
	_get_solids("car %s" % with_cab, _build_solids.bind(with_cab)).add_solids(car)
	for side: int in [-1, 1]:
		car._shutters[side].assign(_get_solids("shutter %d" % side, _build_shutters.bind(side)).add_solids(car))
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
		car.driver_seat.hands.resize(2)
		car.add_child(car.driver_seat)
		car.set_levers(0.0, 0.0, 1.0)
		car._desk = _make_label(Vector3(0.0, 1.01, -10.16), 0.0, 0.0014, 5.0)
		car.add_child(car._desk)
		var legend := _make_label(Vector3(0.0, 0.812, -9.72), 0.0, 0.0007, 3.0)
		legend.text = "W  POWER      S  BRAKE      SPACE  DOORS      F  LEAVE"
		legend.rotate_object_local(Vector3.RIGHT, -PI * 0.5 + 0.2)
		legend.modulate = CHALK
		car.add_child(legend)
		car._front = _make_label(Vector3(0.0, 2.6, -10.285), PI, 0.003, 90.0)
		car.add_child(car._front)
	return car


## A part of the model by its name there: "CabFar" and "MiddleFar" are the outlines of a car
## with a cab and of one without.
static func get_part(part: StringName) -> Mesh:
	if _meshes.is_empty():
		var model := MODEL.instantiate()
		for each: MeshInstance3D in model.get_children():
			_meshes[each.name] = each.mesh
		model.free()
	return _meshes[part]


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


## White lamps ahead, red ones behind.
func set_leading(is_leading: bool) -> void:
	if is_leading == _is_leading:
		return
	_is_leading = is_leading
	for face in _faces:
		face.set_instance_shader_parameter(&"is_last", not is_leading)


## The way the train is driven: the power from -1 to 1, the doors from 0 to 1. The hands of
## whoever drives go with them.
func set_levers(power: float, doors: float, delta: float) -> void:
	for i in 2:
		var goal := lerpf(LEVER_TURN, -LEVER_TURN, doors) if i == 0 else -power * LEVER_TURN
		var lever := _levers[i]
		lever.rotation.x = move_toward(lever.rotation.x, goal, LEVER_TURN * 8.0 * delta)
		driver_seat.hands[i] = driver_seat.places[0].affine_inverse() \
				* (lever.transform * (Vector3.UP * LEVER_LENGTH))


func set_front(text: String) -> void:
	if _front != null and _front.text != text:
		_front.text = text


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


func _add_model(color: Color) -> void:
	var kind := "Cab" if has_cab else "Middle"
	var body := _add_part(kind, color)
	for side: int in [-1, 1]:
		for way: int in [-1, 1]:
			## Half a turn makes a leaf of the left side out of one of the right.
			var leaf := _add_part("Fore" if way * side < 0 else "Aft", color)
			leaf.rotation.y = 0.0 if side > 0 else PI
			_leaves[side].append(leaf)
	if _outline == null:
		_outline = HoverFleet.make_outline_finish(BARS_AT)
		_shade = StandardMaterial3D.new()
		_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var outline := _add_part(kind + "Far", color)
	outline.material_override = _outline
	outline.visibility_range_begin = DETAIL_RANGE
	outline.visibility_range_end = OUTLINE_RANGE
	## Whichever of them one sees: walls with holes for the sun, 2 % of what has all the lines.
	var shade := _add_part(kind + "Shade", color)
	shade.material_override = _shade
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visibility_range_end = OUTLINE_RANGE
	if not has_cab:
		return
	_faces = [body, outline]
	for side: float in [-1.0, 1.0]:
		var lever := _add_part("Lever", color)
		lever.position = DRIVER_SEAT + LEVER * Vector3(side, 1.0, 1.0) + Vector3.UP * (SEAT_HEIGHT - LEVER_LENGTH)
		_levers.append(lever)


func _add_part(part: String, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = part
	instance.mesh = get_part(part)
	## Behind the wall of a cab nobody has the light on.
	var from := CAB_WALL if has_cab else -HALF_LENGTH + 0.1
	HoverFleet.dress(instance, color, DETAIL_RANGE,
			AABB(Vector3(-2.12, 0.0, from), Vector3(4.24, CEILING, HALF_LENGTH - 0.1 - from)))
	instance.custom_aabb = AROUND
	instance.visibility_range_end = DETAIL_RANGE
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance, true)
	return instance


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


static func _get_solids(key: String, build: Callable) -> MassBuilder:
	if not _solids.has(key):
		var builder := MassBuilder.new()
		build.call(builder)
		_solids[key] = builder
	return _solids[key]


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


# -- What one bumps into --------------------------------------------------

static func _build_solids(to: MassBuilder, with_cab: bool) -> void:
	const LONG: float = HALF_LENGTH * 2.0
	to.solid(Vector3(4.4, 0.16, LONG), Vector3(0.0, -0.08, 0.0))
	to.solid(Vector3(HALF_WIDTH * 2.0, 0.3, LONG), Vector3(0.0, 2.85, 0.0))
	for side: float in [-1.0, 1.0]:
		for span in _get_spans(with_cab):
			to.solid(Vector3(0.24, CEILING + 0.2, span.y - span.x),
					Vector3(side * (HALF_WIDTH - 0.1), CEILING * 0.5, (span.x + span.y) * 0.5))
		for door in DOORS:
			to.solid(Vector3(0.24, 0.6, DOOR_WIDTH), Vector3(side * (HALF_WIDTH - 0.1), 2.4, door))
		for bench in _get_benches(with_cab):
			to.solid(Vector3(0.5, MetroStation.BENCH_SOLID, bench.y - bench.x),
					Vector3(side * 1.92, MetroStation.BENCH_SOLID * 0.5, (bench.x + bench.y) * 0.5))
	for way: float in ([1.0] if with_cab else [-1.0, 1.0]):
		to.solid(Vector3(HALF_WIDTH * 2.0, CEILING, 0.24),
				Vector3(0.0, CEILING * 0.5, way * (HALF_LENGTH - WALL * 0.5)))
	if not with_cab:
		return
	for side: float in [-1.0, 1.0]:
		to.solid(Vector3(1.6, CEILING, WALL), Vector3(side * 1.4, CEILING * 0.5, CAB_WALL))
		to.solid(Vector3(0.24, CEILING, 3.3), Vector3(side * 2.2, CEILING * 0.5, -9.0))
	to.solid(Vector3(1.2, 0.5, WALL), Vector3(0.0, 2.41, CAB_WALL))
	to.solid(Vector3(4.4, 0.16, 2.0), Vector3(0.0, -0.08, -10.1))
	to.solid(Vector3(4.6, 0.3, 2.2), Vector3(0.0, 2.85, -10.2))
	# The windscreen, and the desk under it.
	to.solid(Vector3(4.6, CEILING, 0.3), Vector3(0.0, CEILING * 0.5, -10.72))
	to.solid(Vector3(3.4, 0.72, 0.6), Vector3(0.0, 0.36, -10.1))


static func _build_shutters(to: MassBuilder, side: int) -> void:
	for door in DOORS:
		to.solid(Vector3(0.24, DOOR_HEIGHT, DOOR_WIDTH), Vector3(side * (HALF_WIDTH - 0.1), DOOR_HEIGHT * 0.5, door))

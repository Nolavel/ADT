# =============================================================================
# dock.gd — Dock: a roof, a bench and a board where a bus comes down.
#
# The origin is on the floor under the back wall. -Z is the way the buses go, they
# stand at -X, FROM_BUS from here. High over the ice gates close the gap in the railing
# until one stands there; in the caldera the dock has a floor of its own, level, with
# ramps down to the ground.
# =============================================================================
extends Node3D
class_name Dock

const LENGTH: float = 4.6
const DEPTH: float = 1.3
const HEIGHT: float = 2.55
const DETAIL_RANGE: float = 260.0
## To the middle of the bus.
const FROM_BUS: float = HoverBus.HALF_WIDTH + 2.95
## From its floor up to that of the bus.
const STEP: float = 0.06
const EDGE: float = -FROM_BUS + HoverBus.HALF_WIDTH + 0.07
const GATE: Vector3 = Vector3(0.07, 1.0, 1.9)
## The floor of a dock on the ground: to the front, to the back, to either side.
const FLOOR: Vector3 = Vector3(FROM_BUS - HoverBus.HALF_WIDTH - 0.05, 0.4, 6.4)
const RAMP: Vector2 = Vector2(5.2, 2.4)

const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const RUST: Color = Color("a44531")
const MARK: Color = Color("edac45")
const CONCRETE: Color = Color("5a6067")
const WARM: Color = Color("ffe2b8")

var title: String = ""
var bench: Seats
var is_on_ground: bool = false
## The way in, if it is not straight on from ahead of the bus.
var way_in: PackedVector3Array = PackedVector3Array()

var _board: Label3D
var _gates: Node3D = null
var _gate_shapes: Array[CollisionShape3D] = []
var _open: float = -1.0

static var _built: MassBuilder = null
static var _built_floor: MassBuilder = null
static var _built_gates: MassBuilder = null


func _ready() -> void:
	if _built == null:
		_built = MassBuilder.new()
		_build(_built)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CollisionLayers.WALL
	body.add_to_group(&"wall")
	body.collision_mask = 0
	add_child(body)
	_built.furnish(self, body).visibility_range_end = DETAIL_RANGE

	if is_on_ground:
		_add_floor()
	else:
		_add_gates()

	var places: Array[Transform3D] = []
	for i in 3:
		places.append(Transform3D(
				Basis(Vector3.UP, PI * 0.5), Vector3(-0.32, 0.46, (i - 1) * 0.6 + 0.5)))
	bench = Seats.new(places)
	add_child(bench)

	var name_label := _add_label(title, Vector3(-DEPTH - 0.06, HEIGHT + 0.05, 0.0), 0.0042, WARM)
	name_label.rotation.y = -PI * 0.5
	_board = _add_label("", Vector3(-0.09, 1.72, -1.25), 0.0021, MARK)
	_board.rotation.y = -PI * 0.5

	AirScreens.offer(self, Vector3(-DEPTH * 0.5, HEIGHT + 0.95, 0.0), 1.15, -PI * 0.5)
	var light := OmniLight3D.new()
	light.position = Vector3(-0.8, HEIGHT - 0.35, 0.0)
	light.light_color = WARM
	light.light_energy = 1.1
	light.omni_range = 6.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 12.0
	add_child(light)


## The way in from beside the dock, ahead of where the bus stands. On the ground: over
## the ramp.
func get_approach() -> PackedVector3Array:
	const FRONT: float = -1.55
	if not way_in.is_empty():
		return way_in.duplicate()
	if not is_on_ground:
		return PackedVector3Array([global_transform * Vector3(FRONT, 0.0, -8.0)])
	return PackedVector3Array([
		global_transform * Vector3(FRONT, -RAMP.y, -FLOOR.z - RAMP.x - 0.4),
		global_transform * Vector3(FRONT, 0.0, -FLOOR.z + 0.2),
	])


## How far open the doors of the bus are that stands here, 0 when there is none.
func set_open(part: float) -> void:
	if _gates == null or is_equal_approx(part, _open):
		return
	_open = part
	_gates.position.y = -part * (GATE.y + 0.1)
	for shape in _gate_shapes:
		shape.disabled = part > 0.4


func set_board(text: String) -> void:
	if _board.text != text:
		_board.text = text


func _add_gates() -> void:
	if _built_gates == null:
		_built_gates = MassBuilder.new()
		for door in HoverBus.DOORS:
			var at := Vector3(EDGE, GATE.y * 0.5, door)
			_built_gates.block(GATE, at, STEEL)
			_built_gates.box(Vector3(0.1, 0.09, GATE.z), at + Vector3.UP * GATE.y * 0.5, MARK)
			for i in 4:
				_built_gates.box(Vector3(0.085, 0.5, 0.16), at + Vector3(0.0, 0.0, (i - 1.5) * 0.46), MARK.darkened(0.15), Basis(Vector3.RIGHT, 0.6))
			_built_gates.lamp(Vector3(0.09, 0.05, GATE.z), at + Vector3.DOWN * (GATE.y * 0.5 - 0.06), MARK, 3.0)
	var body := StaticBody3D.new()
	body.name = "Gates"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	add_child(body)
	_gates = Node3D.new()
	_gates.name = "Panels"
	add_child(_gates)
	_built_gates.furnish(_gates).visibility_range_end = DETAIL_RANGE
	_gate_shapes = _built_gates.add_solids(body)
	set_open(0.0)


## Level, whatever the ground does, and one can walk up to it from three sides.
func _add_floor() -> void:
	if _built_floor == null:
		_built_floor = MassBuilder.new()
		_build_floor(_built_floor)
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	add_child(body)
	_built_floor.furnish(body, body)


func _add_label(text: String, at: Vector3, pixel: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 72
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = tint
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = 70.0
	add_child(label)
	return label


static func _build(to: MassBuilder) -> void:
	var half := LENGTH * 0.5
	to.prism(PackedVector2Array([
		Vector2(-DEPTH - 0.1, HEIGHT - 0.08), Vector2(-DEPTH - 0.1, HEIGHT + 0.22), Vector2(0.12, HEIGHT + 0.04), Vector2(0.12, HEIGHT - 0.08),
	]), -half, half, STEEL)
	to.lamp(Vector3(0.9, 0.04, LENGTH - 0.6), Vector3(-0.75, HEIGHT - 0.1, 0.0), WARM, 2.6)
	to.lamp(Vector3(0.04, 0.05, LENGTH), Vector3(-DEPTH - 0.11, HEIGHT - 0.06, 0.0), MARK, 3.0)
	for z: float in [-half + 0.08, half - 0.08]:
		to.block(Vector3(0.12, HEIGHT, 0.12), Vector3(-0.02, HEIGHT * 0.5, z), STEEL)
		to.pane(Vector3(1.0, 1.9, 0.03), Vector3(-0.55, 1.15, z))
		to.solid(Vector3(1.0, 2.0, 0.08), Vector3(-0.55, 1.0, z))
	to.pane(Vector3(0.03, 1.9, LENGTH - 0.3), Vector3(-0.02, 1.2, 0.0))
	to.box(Vector3(0.06, 0.14, LENGTH), Vector3(-0.02, 0.16, 0.0), STEEL)
	to.solid(Vector3(0.1, HEIGHT, LENGTH), Vector3(0.0, HEIGHT * 0.5, 0.0))
	# The bench at one end, the board at the other.
	to.box(Vector3(0.46, 0.06, 2.0), Vector3(-0.33, 0.44, 0.5), RUST)
	to.box(Vector3(0.05, 0.4, 2.0), Vector3(-0.08, 0.76, 0.5), RUST)
	for z: float in [-0.35, 1.35]:
		to.box(Vector3(0.36, 0.42, 0.08), Vector3(-0.32, 0.21, z), DARK)
	to.solid(Vector3(0.5, StepClimber.MAX_STEP + 0.12, 2.0), Vector3(-0.32, 0.31, 0.5))
	to.box(Vector3(0.05, 0.9, 1.3), Vector3(-0.05, 1.7, -1.25), DARK)
	# A post one sees from afar, not in the way of whoever walks past.
	to.block(Vector3(0.12, 3.3, 0.12), Vector3(-DEPTH + 0.2, 1.65, -half - 0.5), STEEL)
	to.lamp(Vector3(0.55, 0.7, 0.09), Vector3(-DEPTH - 0.15, 3.0, -half - 0.5), MARK, 2.2)
	to.box(Vector3(0.62, 0.1, 0.1), Vector3(-DEPTH - 0.15, 2.6, -half - 0.5), DARK)


static func _build_floor(to: MassBuilder) -> void:
	var back := FLOOR.y
	var deep := Vector2(FLOOR.x + back, FLOOR.z * 2.0)
	var middle := Vector3((back - FLOOR.x) * 0.5, 0.0, 0.0)
	to.block(Vector3(deep.x, 3.2, deep.y), middle + Vector3.DOWN * 1.6, CONCRETE)
	to.box(Vector3(0.24, 0.02, deep.y), Vector3(-FLOOR.x + 0.14, 0.005, 0.0), MARK)
	to.lamp(Vector3(0.05, 0.07, deep.y), Vector3(-FLOOR.x - 0.02, -0.1, 0.0), MARK, 2.4)
	var long := RAMP.length()
	var slope := atan2(RAMP.y, RAMP.x)
	## Sunk a little, so that the edge of the floor is the edge of the ramp.
	var down := Vector3(RAMP.x * 0.5, -RAMP.y * 0.5, 0.0)
	var under := Vector3(sin(slope), cos(slope), 0.0) * -0.3
	to.block(Vector3(long, 0.6, deep.y), Vector3(back, 0.0, 0.0) + down + under, CONCRETE.darkened(0.08), Basis(Vector3.BACK, -slope))
	for end: float in [-1.0, 1.0]:
		var over := Vector3(0.0, down.y, end * down.x) + Vector3(0.0, under.y, end * under.x)
		to.block(Vector3(deep.x, 0.6, long), Vector3(middle.x, 0.0, end * FLOOR.z) + over,
				CONCRETE.darkened(0.08), Basis(Vector3.RIGHT, end * slope))

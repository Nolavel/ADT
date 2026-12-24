# =============================================================================
# bus_shelter.gd — BusShelter: a roof, a bench and a board at a stop.
#
# The origin is on the walkway under the back wall. -Z is the way the buses go, the
# road is at -X.
# =============================================================================
extends Node3D
class_name BusShelter

const LENGTH: float = 4.6
const DEPTH: float = 1.5
const HEIGHT: float = 2.55
const DETAIL_RANGE: float = 260.0

const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const RUST: Color = Color("a44531")
const MARK: Color = Color("edac45")
const WARM: Color = Color("ffe2b8")

var title: String = ""
var bench: Seats

var _board: Label3D

static var _built: MassBuilder = null


func _ready() -> void:
	if _built == null:
		_built = MassBuilder.new()
		_build(_built)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	add_child(body)
	_built.furnish(self, body).visibility_range_end = DETAIL_RANGE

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

	var light := OmniLight3D.new()
	light.position = Vector3(-0.8, HEIGHT - 0.35, 0.0)
	light.light_color = WARM
	light.light_energy = 1.1
	light.omni_range = 6.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 12.0
	add_child(light)


## Where the n-th person waits: beside the bench, along the kerb.
func get_waiting_place(n: int) -> Vector3:
	return global_transform * Vector3(-1.15 - 0.55 * (n % 2), 0.0, -1.9 + 0.75 * n)


func set_board(text: String) -> void:
	if _board.text != text:
		_board.text = text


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
	# A post one sees from down the street.
	to.block(Vector3(0.12, 3.3, 0.12), Vector3(-DEPTH - 0.55, 1.65, -half - 0.5), STEEL)
	to.lamp(Vector3(0.09, 0.7, 0.55), Vector3(-DEPTH - 0.55, 3.0, -half - 0.85), MARK, 2.2)
	to.box(Vector3(0.1, 0.1, 0.62), Vector3(-DEPTH - 0.55, 2.6, -half - 0.85), DARK)

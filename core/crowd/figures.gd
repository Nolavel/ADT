# =============================================================================
# figures.gd — Figures: people as pictures, all of them in one draw call.
#
# put() says where somebody is, which way they go and how fast. After that they
# walk on by themselves: figure.gdshader works out the rest from one clock. So a
# crowd costs the CPU one line per person and decision, not per frame.
#
# As a child of a carriage it moves with it, and everybody's place is a place in
# the room.
# =============================================================================
extends MultiMeshInstance3D
class_name Figures

const SHEET: FigureSheet = preload("res://data/crowd/passerby.res")
const SHADER: Shader = preload("res://vfx/shaders/figure.gdshader")
const NOWHERE: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

static var _material: ShaderMaterial = null

var _free: Array[int] = []


func _init(capacity: int, seen_from: float) -> void:
	name = "Figures"
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = SHEET.mesh
	multimesh.instance_count = capacity
	for slot in range(capacity - 1, -1, -1):
		multimesh.set_instance_transform(slot, NOWHERE)
		_free.append(slot)
	material_override = _get_material()
	visibility_range_end = seen_from
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## The clock everybody walks by. Once a frame, by whoever keeps the crowd.
static func set_now(seconds: float) -> void:
	_get_material().set_shader_parameter("now", seconds)


## A slot for one more person, or -1.
func take(suit: Color, face: float) -> int:
	if _free.is_empty():
		return -1
	var slot: int = _free.pop_back()
	var linear := suit.srgb_to_linear()
	multimesh.set_instance_color(slot, Color(linear.r, linear.g, linear.b, face))
	return slot


func give_back(slot: int) -> void:
	multimesh.set_instance_transform(slot, NOWHERE)
	_free.append(slot)


## `place` is at the feet and +Z is the way they face. `part` is where in the clip
## they are, 0 to 1; `speed` forward and up, metres a second.
func put(slot: int, place: Transform3D, clip: FigureSheet.Clip, part: float, speed: Vector2, now: float) -> void:
	multimesh.set_instance_transform(slot, place)
	multimesh.set_instance_custom_data(slot, Color(clip + clampf(part, 0.0, 0.999), speed.x, speed.y, now))


static func _get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("positions", SHEET.positions)
		_material.set_shader_parameter("normals", SHEET.normals)
		_material.set_shader_parameter("clips", SHEET.clips)
		_material.set_shader_parameter("rows", float(SHEET.positions.get_height()))
	return _material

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
## How far off their shape may be, metres. Nobody sees a picture from nearer than 20 m,
## and one farther than FAR is a dozen pixels tall.
const OFF: float = 0.1
const OFF_FAR: float = 0.25
const FAR: float = 90.0
const NOWHERE: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

static var _material: ShaderMaterial = null

## Who is drawn, by slot. No gaps: an empty slot costs as much as a full one.
var _shown: Array[Citizen] = []


func _init(capacity: int, seen_from: float, off: float = OFF) -> void:
	name = "Figures"
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = SHEET.get_mesh(off)
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0
	material_override = _get_material()
	## Near enough for a shadow to be missed, people have bodies.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = seen_from
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## The clock everybody walks by. Once a frame, by whoever keeps the crowd.
static func set_now(seconds: float) -> void:
	_get_material().set_shader_parameter("now", seconds)


## False when there is no room for one more. Their slot is Citizen.slot, and changes
## when others go.
func take(citizen: Citizen, suit: Color, face: float) -> bool:
	if _shown.size() >= multimesh.instance_count:
		return false
	citizen.slot = _shown.size()
	_shown.append(citizen)
	multimesh.visible_instance_count = _shown.size()
	var linear := suit.srgb_to_linear()
	multimesh.set_instance_color(citizen.slot, Color(linear.r, linear.g, linear.b, face))
	return true


## The last one moves up into the gap.
func give_back(citizen: Citizen) -> void:
	var last: Citizen = _shown.pop_back()
	if last != citizen:
		multimesh.set_instance_transform(citizen.slot, multimesh.get_instance_transform(last.slot))
		multimesh.set_instance_color(citizen.slot, multimesh.get_instance_color(last.slot))
		multimesh.set_instance_custom_data(citizen.slot, multimesh.get_instance_custom_data(last.slot))
		last.slot = citizen.slot
		_shown[last.slot] = last
	citizen.slot = -1
	multimesh.visible_instance_count = _shown.size()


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

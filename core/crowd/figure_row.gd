# =============================================================================
# figure_row.gd — FigureRow: all who look the same, in one draw call.
#
# put() says where somebody is, which way they go and how fast. After that they walk on
# by themselves: figure.gdshader works out the rest from one clock. So a crowd costs the
# CPU one line per person and decision, not per frame.
# =============================================================================
extends MultiMeshInstance3D
class_name FigureRow

const SHADER: Shader = preload("res://vfx/shaders/figure.gdshader")
const AT_FIRST: int = 8

## One look, one material, wherever they are.
static var _materials: Dictionary[PersonLook, ShaderMaterial] = {}

var look: PersonLook

## Who is drawn, by slot. No gaps: an empty slot costs as much as a full one.
var _shown: Array[Citizen] = []


func _init(of_look: PersonLook, mesh: ArrayMesh) -> void:
	look = of_look
	name = look.resource_path.get_file().get_basename().to_pascal_case()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = AT_FIRST
	multimesh.visible_instance_count = 0
	material_override = _get_material(look)
	## Near enough for a shadow to be missed, people have bodies.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## The clock everybody walks by. Once a frame, by whoever keeps the crowd.
static func set_now(seconds: float) -> void:
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter(&"now", seconds)


## Their slot is Citizen.slot, and changes when others go.
func take(citizen: Citizen, dye: PersonDye) -> void:
	if _shown.size() >= multimesh.instance_count:
		_make_room()
	citizen.slot = _shown.size()
	_shown.append(citizen)
	multimesh.visible_instance_count = _shown.size()
	multimesh.set_instance_color(citizen.slot,
			Color(_pack(dye.upper), _pack(dye.lower), _pack(dye.accent), 1.0))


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


## `place` is at the feet and +Z is the way they face. `part` is where in the movement
## they are, 0 to 1; `speed` forward and up, metres a second.
func put(slot: int, place: Transform3D, move: StringName, part: float, speed: Vector2, now: float) -> void:
	multimesh.set_instance_transform(slot, place)
	multimesh.set_instance_custom_data(slot,
			Color(look.frame.crowd.get_place(move) + clampf(part, 0.0, 0.999), speed.x, speed.y, now))


## Twice as many. More room is new room: whoever is there is put there again.
func _make_room() -> void:
	var places: Array[Transform3D] = []
	var dyes := PackedColorArray()
	var moves := PackedColorArray()
	for slot in _shown.size():
		places.append(multimesh.get_instance_transform(slot))
		dyes.append(multimesh.get_instance_color(slot))
		moves.append(multimesh.get_instance_custom_data(slot))
	multimesh.instance_count *= 2
	for slot in _shown.size():
		multimesh.set_instance_transform(slot, places[slot])
		multimesh.set_instance_color(slot, dyes[slot])
		multimesh.set_instance_custom_data(slot, moves[slot])


## Three bytes in one float, which holds them exactly.
static func _pack(colour: Color) -> float:
	return colour.r8 + colour.g8 * 256.0 + colour.b8 * 65536.0


static func _get_material(of_look: PersonLook) -> ShaderMaterial:
	if not _materials.has(of_look):
		var moves := of_look.frame.crowd
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"painted", of_look.painted)
		material.set_shader_parameter(&"worn", of_look.worn)
		material.set_shader_parameter(&"poses", moves.poses)
		material.set_shader_parameter(&"moves", moves.table)
		_materials[of_look] = material
	return _materials[of_look]

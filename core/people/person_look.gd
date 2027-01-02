# =============================================================================
# person_look.gd — PersonLook: one body as it stands in the wardrobe.
#
# A mesh in its clothes and two pictures: what is painted on it, and which part of that
# is cloth to be dyed. Made by tools/people_kit/; who wears it and in which colours is
# up to NPCArchetypeData.
# =============================================================================
extends Resource
class_name PersonLook

const SHADER: Shader = preload("res://vfx/shaders/person.gdshader")
const HAIR_SHADER: Shader = preload("res://vfx/shaders/person_hair.gdshader")
## Surface of the mesh that is loose hair, if there is one: see-through between strands.
const HAIR: int = 1

@export var frame: PersonFrame
@export var mesh: ArrayMesh
@export var painted: Texture2D
## Red the upper garment, green the lower one, blue what goes with them.
@export var worn: Texture2D
## The same person from afar, for FigureRow: from where nobody has a body any more, and
## from where one is a dozen pixels tall.
@export var from_afar: ArrayMesh
@export var from_farther: ArrayMesh

var _materials: Array[ShaderMaterial] = []


## One for all who look like this: the dye is the instance's own.
func get_material(surface: int) -> ShaderMaterial:
	if _materials.is_empty():
		for shader: Shader in [SHADER, HAIR_SHADER]:
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter(&"painted", painted)
			material.set_shader_parameter(&"worn", worn)
			_materials.append(material)
	return _materials[surface]


## The second surface is the skin of somebody else and not hair (PersonOutfit).
func wear_over(who: PersonLook) -> void:
	_materials = [get_material(0), who.get_material(0)]

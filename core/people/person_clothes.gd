# =============================================================================
# person_clothes.gd — PersonClothes: one set of clothes, and whose it was.
#
# It goes from one to another (ClothesComponent) and stays with whoever has it on: with the Citizen and not with the body
# they have been lent, and in a saved game.
# =============================================================================
extends RefCounted
class_name PersonClothes

const FOLDER: String = "res://data/people/%s.tres"

## Of whom they are, NPCArchetypeData.archetype_name. Empty: Syd's own.
var role: StringName = &""
var look: PersonLook
var dye: PersonDye
## On them, 0 to 1.
var blood: float = 0.0


func _init(of_role: StringName, as_look: PersonLook, in_dye: PersonDye) -> void:
	role = of_role
	look = as_look
	dye = in_dye


func get_id() -> StringName:
	return StringName("%s %s" % [_get_name(), dye.upper.to_html(false)])


func _get_name() -> String:
	return look.resource_path.get_file().get_basename()


func to_save_data() -> Dictionary:
	return {"role": String(role), "look": _get_name(), "dye": [dye.upper.to_html(false), dye.lower.to_html(false), dye.accent.to_html(false)], "blood": blood}


## Null when there is nothing in it, or nobody has such clothes any more.
static func from_save_data(data: Dictionary) -> PersonClothes:
	var path := FOLDER % String(data.get("look", ""))
	var colours: Array = data.get("dye", [])
	if colours.size() != 3 or not ResourceLoader.exists(path):
		return null
	var in_dye := PersonDye.new()
	in_dye.upper = Color(String(colours[0]))
	in_dye.lower = Color(String(colours[1]))
	in_dye.accent = Color(String(colours[2]))
	var clothes := PersonClothes.new(StringName(String(data.get("role", ""))), load(path) as PersonLook, in_dye)
	clothes.blood = float(data.get("blood", 0.0))
	return clothes

# =============================================================================
# appearance_signature.gd — what a character looks like from outside, as ids.
#
# Three observable traits. Two are owned by EquipmentComponent, what is in the
# hands and what is worn, and the third is the face. A snapshot, not a live view — a witness keeps the
# look it saw, and the wearer changing afterwards is the whole point.
#
# It answers "does this trait still match" and stops there. Which traits a
# given witness could have read at all is ActorMemory's question, because it
# depends on how good a look the witness got and not on the clothes.
# =============================================================================
extends RefCounted
class_name AppearanceSignature

## Which face it is. Good for asking whether two looks are of the same one and for nothing
## else: it is no actor id, and nothing looks anybody up by it.
var face: StringName = &""

## Item in the hands, or &"" for empty hands.
var drawn: StringName = &""

## Body slot id -> item id, occupied slots only.
var worn: Dictionary[StringName, StringName] = {}


func same_face(other: AppearanceSignature) -> bool:
	return face != &"" and face == other.face


func same_drawn(other: AppearanceSignature) -> bool:
	return drawn == other.drawn


func same_worn(other: AppearanceSignature) -> bool:
	return worn == other.worn


## Primitives only, per SaveSystem's contract.
func to_save_data() -> Dictionary:
	var worn_out: Dictionary = {}
	for slot_id in worn:
		worn_out[String(slot_id)] = String(worn[slot_id])
	return {"face": String(face), "drawn": String(drawn), "worn": worn_out}


static func from_save_data(data: Dictionary) -> AppearanceSignature:
	var signature := AppearanceSignature.new()
	signature.face = StringName(data.get("face", ""))
	signature.drawn = StringName(data.get("drawn", ""))
	var worn_in := data.get("worn", {}) as Dictionary
	for slot_id: String in worn_in:
		signature.worn[StringName(slot_id)] = StringName(worn_in[slot_id])
	return signature

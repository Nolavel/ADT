# =============================================================================
# loose_things.gd — LooseThings, a WORLD_SYSTEM_SCRIPTS entry (world.gd): what lies about and can be picked up,
# so that it lies there tomorrow as well, and is not there a second time once he has it.
#
# Every InteractableObject with an item in it is one of them. A saved game says where all of them are: on loading
# those that are out are taken away, the ones the scene came with among them, and put where they were.
# =============================================================================
extends Node
class_name LooseThings

## Older ones are forgotten.
const MOST: int = 64
## Those that are more than a parcel.
const SCENES: Dictionary[StringName, PackedScene] = {
	&"carbine": preload("res://world/interactables/carbine/carbine.tscn"),
}


func _ready() -> void:
	name = "LooseThings"


## Put down there and left: it does not fall, roll or slide.
static func lay(tree: SceneTree, item: ItemResource, at: Transform3D) -> InteractableObject:
	var thing: InteractableObject
	if SCENES.has(item.id):
		thing = SCENES[item.id].instantiate() as InteractableObject
		tree.current_scene.add_child(thing)
	else:
		thing = InteractableObject.spawn_dropped(item, at.origin, Vector3.FORWARD, tree.current_scene)
	thing.linear_velocity = Vector3.ZERO
	thing.angular_velocity = Vector3.ZERO
	thing.freeze = true
	thing.global_transform = at
	thing.reset_physics_interpolation()
	return thing


func _get_out_there() -> Array[InteractableObject]:
	var found: Array[InteractableObject] = []
	for node in get_tree().get_nodes_in_group(InteractableObject.LOOSE):
		var thing := node as InteractableObject
		if not thing.is_queued_for_deletion() and not thing.is_being_carried:
			found.append(thing)
	return found.slice(maxi(found.size() - MOST, 0))


# -- Saving, see SaveSystem -----------------------------------------------

func get_save_key() -> StringName:
	return &"loose_things"


func get_save_data() -> Dictionary:
	return {"things": _get_out_there().map(func(thing: InteractableObject) -> Dictionary:
			var turn := thing.global_basis.get_rotation_quaternion()
			var at := thing.global_position
			return {"id": String(thing.item.id), "at": [at.x, at.y, at.z], "turn": [turn.x, turn.y, turn.z, turn.w]})}


func load_save_data(data: Dictionary) -> void:
	for thing in _get_out_there():
		thing.remove_from_group(InteractableObject.LOOSE)
		thing.queue_free()
	for entry: Dictionary in data.get("things", []):
		var item := ItemCatalog.get_item(StringName(str(entry["id"])))
		if item == null:
			continue
		var at: Array = entry["at"]
		var turn: Array = entry["turn"]
		lay(get_tree(), item, Transform3D(Basis(Quaternion(turn[0], turn[1], turn[2], turn[3]).normalized()), Vector3(at[0], at[1], at[2])))

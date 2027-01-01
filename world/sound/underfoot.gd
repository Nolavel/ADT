# =============================================================================
# underfoot.gd — Underfoot: what the ground is made of, as a foot tells it.
#
# Whoever builds a floor knows what it is and writes it on the body of it or on anything
# above that in the tree: `set_meta(Underfoot.META, Underfoot.ICE)`. A floor nobody has said
# anything about is a deck, and most of the city is.
# =============================================================================
extends RefCounted
class_name Underfoot

const META: StringName = &"underfoot"

const DECK: StringName = &"step_deck"
const METAL: StringName = &"step_metal"
const STONE: StringName = &"step_stone"
const GRAVEL: StringName = &"step_gravel"
const ICE: StringName = &"step_ice"
const WOOD: StringName = &"step_wood"
const WATER: StringName = &"step_water"


## Name of the sound of a step on whatever a body stands on, data/sound_bank.tres.
static func get_step(body: CollisionObject3D) -> StringName:
	if Carriage.carrying(body) != null:
		return METAL
	var feet := body.global_position
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.4, feet + Vector3.DOWN * 0.5,
			CollisionLayers.CAMERA_OCCLUSION)
	query.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	return surface_of(hit.get("collider"))


## Shared surface tags for footsteps and jet wash. Untagged city floors are decks.
static func surface_of(under: Node) -> StringName:
	while under != null:
		if under.has_meta(META):
			return under.get_meta(META)
		under = under.get_parent()
	return DECK

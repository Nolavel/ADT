# =============================================================================
# crowd_mix.gd — CrowdMix: who is about in a place, and how many of each
# (docs/npc_archetypes.md §5).
# =============================================================================
extends Resource
class_name CrowdMix

@export var who: Array[NPCArchetypeData] = []
## As many as in `who`; only their proportions count.
@export var shares: PackedFloat32Array = PackedFloat32Array()


func pick(random: RandomNumberGenerator) -> NPCArchetypeData:
	return who[random.rand_weighted(shares)]

# =============================================================================
# brought_in.gd — BroughtIn: somebody has earned the price on his head (OnAir).
#
# They take his coupons, and he is thrown down to where what nobody needs ends up. With that he
# has paid: the city shows him no longer. What he owes on the eye he owes.
# =============================================================================
extends RefCounted
class_name BroughtIn

const HOURS: float = 3.0
const STAYS_SHUT: float = 1.2
## Not in the quarter he was caught in.
const FAR_ENOUGH: float = 120.0


static func begin(player: CharacterBody3D) -> void:
	Blackout.begin(player, STAYS_SHUT, throw_down.bind(player))


## With his eyes shut already.
static func throw_down(player: CharacterBody3D) -> void:
	var tree := player.get_tree()
	player.lose_coupons()
	Respite.of(tree).give(Respite.BROUGHT_IN)
	(tree.get_first_node_in_group(OnAir.GROUP) as OnAir).clear()
	(tree.get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem).total_game_hours += HOURS
	var where := _find_place(player.global_position)
	player.wake_at(where.origin + Vector3.UP * 0.1, where.basis.get_euler().y)


## Somewhere in the poorest quarters, where people stand about.
static func _find_place(from: Vector3) -> Transform3D:
	var places: Array[Transform3D] = []
	for plan in WayMap.quarters.slice(0, 2):
		places.append_array(plan.haunts.filter(func(haunt: Transform3D) -> bool:
				return haunt.origin.distance_to(from) > FAR_ENOUGH))
	return places.pick_random() if not places.is_empty() else Transform3D(Basis.IDENTITY, WorldSystems.spawn_point)

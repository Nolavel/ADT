# =============================================================================
# warmth.gd — Warmth: how cold it is where somebody stands.
#
# Doggerland is cold, that is what it burns everything for (docs/three_strata_plan.md). Whatever
# gives warmth is a Node3D in the group GROUP and says in its meta REACH how far, metres.
# Pure questions; the hours are counted by NeedsComponent, the breath is seen by BreathSystem.
# =============================================================================
extends RefCounted
class_name Warmth

const GROUP: StringName = &"warmth"
const REACH: StringName = &"warms"
## Hours of cold an hour out there is worth, by WorldSystems.Stratum: under the smog, in the draught of the
## works, and up where the air itself is heated.
const CHILL: Array[float] = [1.0, 0.35, 0.0]
## An hour beside a fire takes back so many. In a cabin or a carriage it is only not cold.
const BY_A_FIRE: float = -10.0
const IN_A_CABIN: float = -3.0
## From there on one sees one's breath.
const BREATH_FROM: float = 0.3


static func get_chill(at: Vector3, tree: SceneTree, is_in_cabin: bool = false) -> float:
	if is_in_cabin:
		return IN_A_CABIN
	if is_by_a_fire(at, tree):
		return BY_A_FIRE
	return CHILL[WorldSystems.get_stratum_by_height(at.y)] * WeatherSystem.get_chill_multiplier(at, tree)


static func is_by_a_fire(at: Vector3, tree: SceneTree) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var fire := node as Node3D
		var reach: float = fire.get_meta(REACH, 0.0)
		if fire.global_position.distance_squared_to(at) < reach * reach + 1.0:
			return true
	return false


## Is the air there so cold that breath shows?
static func shows_breath(at: Vector3) -> bool:
	return CHILL[WorldSystems.get_stratum_by_height(at.y)] >= BREATH_FROM

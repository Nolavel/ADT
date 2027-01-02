# =============================================================================
# respite.gd — Respite, a WORLD_SYSTEM_SCRIPTS entry (world.gd): not everything at once
# (docs/architecture/respite.md).
#
# What befalls him by chance asks here first: a thug who has picked him, a gust over his bowl, a check in the train.
# After a defeat there is a while in which nothing new begins, and never do two things begin in the same moment.
# What he has brought on himself does not ask: whoever is after him, what is told of him, and what he owes.
# =============================================================================
extends Node
class_name Respite

const GROUP: StringName = &"respite"
## Seconds between any two of them.
const APART: float = 35.0
## After what, seconds.
const BEATEN: float = 300.0
const BROUGHT_IN: float = 240.0
## And for so long after he has come into the city: he does not know yet what being out of breath means here.
const HAS_JUST_COME: float = 300.0

var _left: float = 0.0
var _since: float = APART


func _ready() -> void:
	name = "Respite"
	add_to_group(GROUP)


func on_world_ready(_context: WorldContext) -> void:
	give(HAS_JUST_COME)


func _physics_process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	_since += delta


static func of(tree: SceneTree) -> Respite:
	return tree.get_first_node_in_group(GROUP) as Respite


func give(seconds: float) -> void:
	_left = maxf(_left, seconds)


func is_on() -> bool:
	return _left > 0.0


func get_left() -> float:
	return _left


## Something may begin. If so, this was it for a while.
func take_turn() -> bool:
	if is_on() or _since < APART:
		return false
	_since = 0.0
	return true


# -- Saving, see SaveSystem -----------------------------------------------

func get_save_key() -> StringName:
	return &"respite"


func get_save_data() -> Dictionary:
	return {"left": _left, "since": minf(_since, APART)}


func load_save_data(data: Dictionary) -> void:
	_left = float(data.get("left", 0.0))
	_since = float(data.get("since", APART))


func load_missing_save_data() -> void:
	load_save_data({})

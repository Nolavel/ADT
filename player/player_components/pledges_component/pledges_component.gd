# =============================================================================
# pledges_component.gd — PledgesComponent: what of himself he has pawned (docs/architecture/pledges.md).
#
# He has no things worth money, so what the Manifold takes is a part of him: his run, his blow, the
# colours, his sleep, the taste of food. Paid at once, and it costs half as much again to get it back
# (docs/core_loop.md §3: fast and safe money is paid for in dependence). After three days it
# has been sold, and somebody in the Glare has it. Nobody sells that back: it is taken (PledgeBuyer).
# =============================================================================
extends Node
class_name PledgesComponent

signal changed()
## Nobody waited any longer.
signal sold(part: Part)

enum Part { RUN, BLOW, COLOUR, SLEEP, TASTE }

const TITLES: Array[String] = ["RUN", "BLOW", "COLOUR", "SLEEP", "TASTE"]
## What a night and a meal are still worth, and his fist.
const HALF: float = 0.5
const LOOK_TICKS: int = 30
const SOLD: float = -1.0

## By part: the hour of the city at which it is sold, or SOLD.
var _gone: Dictionary[Part, float] = {}
var _clock: GameClockSystem = null
var _grey: GreyWorld = null
var buyer := PledgeBuyer.new()


func _ready() -> void:
	buyer.pledges = self
	add_child(buyer)
	changed.connect(_show)


func _physics_process(_delta: float) -> void:
	if _gone.is_empty() or Engine.get_physics_frames() % LOOK_TICKS != 0:
		return
	var now := _get_now()
	for part: Part in _gone.keys():
		if _gone[part] != SOLD and now >= _gone[part]:
			_gone[part] = SOLD
			sold.emit(part)
			changed.emit()


func is_gone(part: Part) -> bool:
	return _gone.has(part)


func is_sold(part: Part) -> bool:
	return _gone.get(part, 0.0) == SOLD


func get_sold() -> Array[Part]:
	var all: Array[Part] = []
	for part: Part in _gone:
		if _gone[part] == SOLD:
			all.append(part)
	return all


func pawn(part: Part) -> void:
	_gone[part] = _get_now() + IrisRecords.FARES.pawned_for
	changed.emit()


## Bought back, or taken back.
func give_back(part: Part) -> void:
	_gone.erase(part)
	changed.emit()


## The colours are in the eye: with another pair he sees them again, and what he owes for them nobody can ask of him.
func get_new_eyes() -> void:
	if is_gone(Part.COLOUR):
		give_back(Part.COLOUR)


static func get_price(part: Part) -> int:
	return IrisRecords.FARES.pawn_pays[part]


static func get_ransom(part: Part) -> int:
	return roundi(get_price(part) * IrisRecords.FARES.ransom)


## How much of a thing is left to him.
func get_worth(part: Part) -> float:
	return HALF if is_gone(part) else 1.0


## For the card: what is gone and for how many hours it can be had back.
func get_line() -> String:
	var words: Array[String] = []
	for part: Part in _gone:
		words.append(TITLES[part] + (" SOLD" if _gone[part] == SOLD else " %d H" % ceili(_gone[part] - _get_now())))
	return "" if words.is_empty() else "PAWNED   " + "   ".join(words)


func _show() -> void:
	if is_gone(Part.COLOUR) == (_grey != null):
		return
	if _grey == null:
		_grey = GreyWorld.new()
		add_child(_grey)
	else:
		_grey.fade_out()
		_grey = null


func _get_now() -> float:
	if _clock == null:
		_clock = get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem
	return _clock.total_game_hours


# -- Saving, see PlayerPersistenceSystem ----------------------------------

func get_save_key() -> StringName:
	return &"pledges"


func get_save_data() -> Dictionary:
	var gone := {}
	for part: Part in _gone:
		gone[str(int(part))] = _gone[part]
	return {"gone": gone}


func load_save_data(data: Dictionary) -> void:
	_gone.clear()
	var gone: Dictionary = data.get("gone", {})
	for part: String in gone:
		_gone[int(part) as Part] = float(gone[part])
	changed.emit()

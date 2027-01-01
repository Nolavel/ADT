# =============================================================================
# price_on_him.gd — PriceOnHim: one of the crowd has the player before them and has seen on
# the air whom the city pays for (OnAir). Is that him, and what is it to them?
#
# Each looks for themselves, and as well as one can from there: across a street nobody knows a
# face. It takes a moment, and one sees it: they stop and look at him. Only then does
# somebody step back, call, or come. IdleNPCController does it, here it is only decided.
# =============================================================================
extends RefCounted
class_name PriceOnHim

## SPOTS: here begins the moment one has, whoever it is will come for him.
enum Verdict { NOTHING, SPOTS, IN_DOUBT, SHIES, CALLS, TAKES }

## So long until one is sure, seconds.
const SURE_AFTER: float = 0.9
## Who has made up their mind leaves it at that for so long.
const SETTLED_FOR: float = 20.0

var _npc: NPCBase
var _air: OnAir = null
var _looks_since: float = 0.0
var _settled: float = 0.0


func _init(npc: NPCBase) -> void:
	_npc = npc


func rest(delta: float) -> void:
	_looks_since = 0.0
	_settled -= delta


func weigh(makes_out: WitnessReport.ObservationLevel, delta: float) -> Verdict:
	_settled -= delta
	var role := _npc.archetype
	if role == null or role.takes_at <= 0 and role.shies_at <= 0 or PlayerState.mode != PlayerState.Mode.ON_FOOT or not _find_air():
		return Verdict.NOTHING
	var price := _air.get_price_on_player(makes_out)
	var takes := role.takes_at > 0 and price >= role.takes_at and not _npc.is_seated() and _air.has_room()
	var shies := role.shies_at > 0 and price >= role.shies_at
	if not takes and (not shies or _settled > 0.0):
		_looks_since = 0.0
		return Verdict.NOTHING
	_looks_since += delta
	if takes and _looks_since <= delta:
		return Verdict.SPOTS
	if _looks_since < SURE_AFTER:
		return Verdict.IN_DOUBT
	_looks_since = 0.0
	if takes and _air.join_hunt(_npc):
		return Verdict.TAKES
	if _settled > 0.0 or not shies:
		return Verdict.NOTHING
	_settled = SETTLED_FOR
	return Verdict.CALLS if role.is_witness_caller and _npc.has_votive() and _air.may_tell() else Verdict.SHIES


## With him beaten: is there anything to be had for him?
func is_worth_it() -> bool:
	return _npc.archetype.takes_at > 0 and _find_air() \
			and _air.get_price_on_player(WitnessReport.ObservationLevel.IRIS if _npc.can_read_iris() \
					else WitnessReport.ObservationLevel.FACE) >= _npc.archetype.takes_at


func _find_air() -> bool:
	if _air == null:
		_air = _npc.get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir
	return _air != null and not _air.is_quiet()

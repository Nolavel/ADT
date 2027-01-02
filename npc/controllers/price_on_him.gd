# =============================================================================
# price_on_him.gd — PriceOnHim: one of the crowd has the player before them and has seen on
# the air whom the city pays for (OnAir). Is that him, and what is it to them?
#
# Each looks for themselves, and as well as one can from there: across a street nobody knows a
# face. It takes a moment, and one sees it: they stop and look at him. Only then does
# somebody step back, call, or come. IdleNPCController does it, here it is only decided.
#
# Blood on his clothes (WoundsComponent) does the same from farther off and without any price, above
# Doggerland. Below nobody minds, and a thug sees somebody who cannot run.
# =============================================================================
extends RefCounted
class_name PriceOnHim

## SPOTS, CHECKS, KNOWS: they stop, hold him against what the city shows, and turn to him. Each comes once, as it begins,
## and IN_DOUBT in between. With KNOWS begins the moment one has, whoever it is will come for him.
## STARES: it is only what he has on.
enum Verdict { NOTHING, SPOTS, CHECKS, KNOWS, IN_DOUBT, SHIES, STARES, CALLS, TAKES, ROBS }

## Somebody who can hardly stand: so long until one is sure of that, seconds.
const SURE_AFTER: float = 0.9
## When each of the steps begins, seconds.
const CHECKS_AFTER: float = 0.35
const CHECKS_FOR: float = 0.8
const KNOWS_AFTER: float = CHECKS_AFTER + CHECKS_FOR
const COMES_AFTER: float = KNOWS_AFTER + 0.5
## He turned his back or went behind somebody: so long one still goes on looking.
const LOSES_IT_AFTER: float = 0.5
## Who has made up their mind leaves it at that for so long.
const SETTLED_FOR: float = 20.0
## The city shows him in other clothes than he has on: so much longer one hesitates.
const DOUBTS_THE_CLOTHES: float = 2.5
## From how far somebody sees that he does not belong there, metres.
const SEES_CLOTHES_FROM: float = 12.0

var _npc: NPCBase
var _air: OnAir = null
var _wounds: WoundsComponent = null
var _clothes: ClothesComponent = null
var _looks_since: float = 0.0
var _settled: float = 0.0
var _lost_for: float = 0.0


func _init(npc: NPCBase) -> void:
	_npc = npc


func rest(delta: float) -> void:
	_let_go(delta)
	_settled -= delta


## Not at once: a passer-by between the two, or a step to one side, and it would all begin again.
func _let_go(delta: float) -> bool:
	_lost_for += delta
	if _lost_for > LOSES_IT_AFTER:
		_looks_since = 0.0
	return _looks_since <= 0.0


func weigh(makes_out: WitnessReport.ObservationLevel, delta: float) -> Verdict:
	_settled -= delta
	var role := _npc.archetype
	if role == null or role.takes_at <= 0 and role.shies_at <= 0 or PlayerState.mode != PlayerState.Mode.ON_FOOT or not _find_air():
		return Verdict.NOTHING
	var is_bloody := _sees_blood()
	if _sees_prey():
		_looks_since += delta
		if _looks_since > SURE_AFTER and _air.has_room() and _air.may_rob():
			_looks_since = 0.0
			return Verdict.ROBS
		return Verdict.IN_DOUBT
	var is_strange := not is_bloody and _sees_strange_clothes()
	if _air.is_quiet() and not is_bloody and not is_strange:
		_looks_since = 0.0
		return Verdict.NOTHING
	var price := _air.get_price_on_player(makes_out)
	var takes := role.takes_at > 0 and (price >= role.takes_at or is_bloody and _takes_for_blood() \
			or is_strange and _takes_for_blood() and _clothes.is_unwelcome()) and not _npc.is_seated() and _air.has_room()
	var shies := role.shies_at > 0 and (price >= role.shies_at or is_bloody or is_strange)
	## Only for what he has on. Nobody holds a picture against him, they see it.
	var only_stares := is_strange and not takes and price < role.shies_at
	if not takes and (not shies or _settled > 0.0):
		return Verdict.NOTHING if _let_go(delta) else Verdict.IN_DOUBT
	_lost_for = 0.0
	var before := _looks_since
	_looks_since += delta / (DOUBTS_THE_CLOTHES if price > 0 and _air.shows_other_clothes() else 1.0)
	if before <= 0.0:
		return Verdict.SPOTS
	if not only_stares and before < CHECKS_AFTER and _looks_since >= CHECKS_AFTER:
		return Verdict.CHECKS
	if takes and before < KNOWS_AFTER and _looks_since >= KNOWS_AFTER:
		return Verdict.KNOWS
	if _looks_since < (COMES_AFTER if takes else KNOWS_AFTER):
		return Verdict.IN_DOUBT
	_looks_since = 0.0
	if takes and _air.join_hunt(_npc):
		return Verdict.TAKES
	if _settled > 0.0 or not shies:
		return Verdict.NOTHING
	_settled = SETTLED_FOR
	if only_stares:
		var is_enough := _clothes.is_unwelcome()
		_clothes.note_stare(_npc)
		return Verdict.CALLS if is_enough and not _is_manifold() and role.is_witness_caller and _npc.has_votive() and _air.may_tell() else Verdict.STARES
	return Verdict.CALLS if role.is_witness_caller and _npc.has_votive() and _air.may_tell() else Verdict.SHIES


## With him beaten: is there anything to be had for him?
func is_worth_it() -> bool:
	if _find_air() and _takes_for_blood() and (_sees_blood() or _sees_strange_clothes() and _clothes.is_unwelcome()):
		return true
	return _npc.archetype.takes_at > 0 and _find_air() \
			and _air.get_price_on_player(WitnessReport.ObservationLevel.IRIS if _npc.can_read_iris() \
					else WitnessReport.ObservationLevel.FACE) >= _npc.archetype.takes_at


func _find_air() -> bool:
	if _air == null:
		_air = _npc.get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir
	return _air != null


func _get_wounds() -> WoundsComponent:
	if not is_instance_valid(_wounds):
		_wounds = (_npc.get_tree().get_first_node_in_group(&"player") as Node).get_node(^"WoundsComponent") as WoundsComponent
	return _wounds


func _is_below() -> bool:
	return _npc.global_position.y < WorldSystems.STRATUM_DOGGERLAND_TOP


func _sees_blood() -> bool:
	return not _is_below() and _get_wounds().is_bloody() \
			and _npc.global_position.distance_to((_wounds.get_parent() as Node3D).global_position) < WoundsComponent.SEEN_FROM


## In the Glare blood is reason enough for the BRPD. In the Manifold they have others to look for.
func _takes_for_blood() -> bool:
	return _npc.archetype.responds_by_approaching and _npc.global_position.y > WorldSystems.STRATUM_MANIFOLD_TOP


func _sees_prey() -> bool:
	return _is_below() and _npc.archetype.robs and not _npc.is_seated() and (_get_wounds().is_easy_prey() or _get_clothes().looks_rich())


func _get_clothes() -> ClothesComponent:
	if not is_instance_valid(_clothes):
		_clothes = (_npc.get_tree().get_first_node_in_group(&"player") as Node).get_node(^"ClothesComponent") as ClothesComponent
	return _clothes


func _sees_strange_clothes() -> bool:
	return not _is_below() and _get_clothes().get_misfit() > 0 \
			and _npc.global_position.distance_to((_clothes.get_parent() as Node3D).global_position) < SEES_CLOTHES_FROM


func _is_manifold() -> bool:
	return _npc.global_position.y < WorldSystems.STRATUM_MANIFOLD_TOP

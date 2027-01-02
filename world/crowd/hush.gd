# =============================================================================
# hush.gd — Hush: how the street takes somebody whose way of acting it knows (Pattern).
#
# Only below. Nobody runs and nobody calls. Whoever he comes near stops talking, turns their
# back on him for a moment and goes: round him it gets empty, and the talk dies (CrowdSystem.tell()).
# It goes along with him. Behind him people come back as they always come.
#
# At the worst they have given up before he does anything. With his fists up, a weapon in his
# hand or at a run he has the whole street on the ground (IdleNPCController.give_up()).
#
# The police do not mind him more than anybody else: they have their own ways (OnAir, EyeLog).
# =============================================================================
extends RefCounted
class_name Hush

const EVERY_TICKS: int = 9
## They mind him from there on, and where he is no place fills up again, metres.
const MINDS: float = 13.0
const KEEPS_CLEAR: float = 19.0
## Another floor does not know that he is there.
const SAME_FLOOR: float = 3.0
## Until it has got round to them, seconds, the farther off the longer.
const DAWNS: Vector2 = Vector2(0.2, 2.6)
## With their back to him before they go.
const TURNED_AWAY: Vector2 = Vector2(0.7, 2.2)
const HASTE: float = 1.3
## At the worst: as near as that, and as fast as that, metres a second.
const SHARP: float = 11.0
const RUNS: float = 4.2

var crowd: CrowdSystem
var _pattern: Pattern = null
var _band: Pattern.Band = Pattern.Band.QUIET
## When it gets round to them, and when they are to be asked again.
var _dawns: Dictionary[Citizen, float] = {}
var _gone: Dictionary[Citizen, float] = {}


func _init(of_crowd: CrowdSystem, pattern: Pattern) -> void:
	crowd = of_crowd
	_pattern = pattern


func step(now: float) -> void:
	_band = _pattern.get_band() if _is_below() and not crowd.player.is_dead() else Pattern.Band.QUIET
	if _band == Pattern.Band.QUIET:
		_dawns.clear()
		_gone.clear()
		return
	var from := crowd.player.global_position
	## As near as that everybody has a body, or gets one within a moment.
	for citizen in crowd.get_embodied():
		if not _minds_him(citizen, from, now):
			_dawns.erase(citizen)
			continue
		if not _dawns.has(citizen):
			_dawns[citizen] = now + lerpf(DAWNS.x, DAWNS.y, citizen.get_position(now).distance_to(from) / MINDS) * crowd.random.randf_range(0.6, 1.4)
		elif now >= _dawns[citizen]:
			_dawns.erase(citizen)
			_gone[citizen] = now + citizen.venue.turn_away(citizen, from, now)
	for citizen: Citizen in _gone.keys():
		if now > _gone[citizen]:
			_gone.erase(citizen)
	for body in crowd.get_bodies_out():
		_tell_the_body(body, from)


## Nobody comes to a place where he is, and nobody serves there.
func is_over(at: Vector3) -> bool:
	return _band != Pattern.Band.QUIET and absf(at.y - crowd.player.global_position.y) < SAME_FLOOR \
			and not crowd.is_far(at, KEEPS_CLEAR)


## 1 or -1 for whoever steps onto a way: the one that leads away from him, or whichever.
func pick_way(way: WayLine, along: float) -> int:
	if is_over(way.get_point(along)):
		var him := way.find(crowd.player.global_position)
		var ahead := along - him
		if way.is_ring:
			ahead = fposmod(ahead + way.get_length() * 0.5, way.get_length()) - way.get_length() * 0.5
		return 1 if ahead >= 0.0 else -1
	return 1 if crowd.random.randf() < 0.5 else -1


## How much of the talk is left.
func get_talk() -> float:
	return 1.0 if _band == Pattern.Band.QUIET else 0.0


## Nobody runs, but they do not dawdle either.
func get_haste(citizen: Citizen) -> float:
	return HASTE if _gone.has(citizen) else 1.0


## Seconds somebody stands there with their back to him.
func get_pause() -> float:
	return crowd.random.randf_range(TURNED_AWAY.x, TURNED_AWAY.y)


func _is_below() -> bool:
	return crowd.player.global_position.y < WorldSystems.STRATUM_DOGGERLAND_TOP \
			and PlayerState.mode == PlayerState.Mode.ON_FOOT and Carriage.carrying(crowd.player) == null


func _minds_him(citizen: Citizen, from: Vector3, now: float) -> bool:
	if _gone.has(citizen) or citizen.frame != null or citizen.is_astray() or citizen.venue == null \
			or citizen.archetype.responds_by_approaching:
		return false
	var at := citizen.get_position(now)
	return absf(at.y - from.y) < SAME_FLOOR and at.distance_squared_to(from) < MINDS * MINDS


func _tell_the_body(body: NPCBase, from: Vector3) -> void:
	if body.archetype == null or body.archetype.responds_by_approaching or body.is_seated() or body.is_knocked_down() \
			or absf(body.global_position.y - from.y) > SAME_FLOOR:
		return
	var controller := body.get_node(^"IdleNPCController") as IdleNPCController
	var away := body.global_position.distance_to(from)
	if _band == Pattern.Band.GIVEN_UP and is_sharp() and away < SHARP:
		controller.give_up()
	elif controller.errand == null and away < MINDS * 0.6:
		## Put here by hand and with no place to go to.
		controller.step_back(from)


## Anything of his that is sudden.
func is_sharp() -> bool:
	var velocity := crowd.player.velocity
	return PlayerState.stance == PlayerState.Stance.COMBAT or Vector2(velocity.x, velocity.z).length() > RUNS

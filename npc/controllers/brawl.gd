# =============================================================================
# brawl.gd — Brawl: somebody with their fists up, from the moment they come at somebody until
# one of the two has had enough (docs/NPC_REACTIONS.md, 4b).
#
# IdleNPCController asks it for every step and does what follows from how it ends. Whom it
# is against does not matter to it: the player, or somebody with a wage on them.
#
# It shows before it does (docs/NPC_REACTIONS.md, 3): fists up, a step, an arm drawn back,
# and only then the blow, which lands on whoever is still there.
# =============================================================================
extends RefCounted
class_name Brawl

enum End { NOT_YET, WON, BEATEN, LOST_SIGHT }
enum Beat { CLOSING, GUARD, DRAWS_BACK, RECOVERS }
## Somebody has hit this one, or has something on them, or is worth something himself (OnAir).
enum Reason { BLOW, ROBBERY, PRICE }

## Chest to chest when a blow is begun, and how much farther off it still lands.
const REACH: float = 1.3
const LANDS_WITHIN: float = 1.75
## Nearer than that one walks, farther off one runs.
const RUNS_FROM: float = 3.2
## Farther away than this, or after so many seconds without a blow on either side, it is over.
const LETS_GO_AT: float = 15.0
const PATIENCE: float = 9.0
## He who is come for runs, faster than that, metres a second, or is so much farther off than at first, metres, or has let
## them walk so long, seconds: then they run as well.
const MAKES_OFF: float = 6.0
const GETS_AWAY: float = 2.5
const WALKS_FOR: float = 6.0
## So that it is a walk and not a trot, metres a second.
const WALKS_AT: float = 1.8
## The arm goes back for so long: time enough to step away.
const DRAWS_BACK: float = 0.42
const RECOVERS: float = 0.5
## Out of a blow taken on the guard: whoever goes on hammering runs into it.
const COUNTERS: float = 0.3
const BETWEEN_BLOWS: Vector2 = Vector2(0.35, 1.1)
## Less health left than this part and one runs, or leaves it at that with the other.
const HAD_ENOUGH: float = 0.26
## The player goes down earlier (Knockout): a third is where his legs give way for good.
const PLAYER_HAD_ENOUGH: float = 0.43
## A guard that was broken through is up again after so many seconds.
const GUARD_BACK: float = 2.6
const EARSHOT: float = 12.0
## Somebody in the way: who has not got so far in so long goes round them for a moment.
const STUCK: float = 0.45
const GETS_AHEAD: float = 0.3
const GOES_ROUND: float = 0.7

var foe: CharacterBody3D
var reason: Reason = Reason.BLOW

var _npc: NPCBase
var _way: NavigationComponent
var _beat: Beat = Beat.CLOSING
## Whoever comes for a price comes at a walk, until he makes off or it takes too long.
var _is_after_him: bool = false
var _walks: float = 0.0
var _nearest: float = INF
var _left: float = 0.0
var _quiet: float = 0.0
var _guard_in: float = 0.0
var _is_countering: bool = false
var _has_hit: bool = false
var _was_at: Vector3 = Vector3.INF
var _stuck: float = 0.0
var _round: float = 0.0
var _side: float = 1.0


func _init(npc: NPCBase, way: NavigationComponent, against: CharacterBody3D, because: Reason = Reason.BLOW) -> void:
	_npc = npc
	_way = way
	foe = against
	reason = because
	_npc.set_guard(true)
	_npc.set_posture(PersonManner.Posture.READY)


func step(delta: float) -> End:
	if not is_instance_valid(foe):
		return End.LOST_SIGHT
	if _npc.get_health() < HAD_ENOUGH * 100.0:
		return End.BEATEN
	var to := foe.global_position - _npc.global_position
	var is_level := absf(to.y) < 1.5
	to.y = 0.0
	var apart := to.length()
	## Somebody who could not go on in the first place has to be reached as well.
	## The player is beaten by a blow and not by a look: whoever is weak already has to be hit as well.
	if _is_done_for(foe) and (foe is NPCBase or _has_hit and apart < LANDS_WITHIN and is_level):
		return End.WON
	_quiet += delta
	_see_whether_he_makes_off(to, delta)
	if apart > LETS_GO_AT or _quiet > PATIENCE or _is_out_of_reach(foe):
		return End.LOST_SIGHT
	_guard_in -= delta
	if not _npc.has_guard() and _guard_in <= 0.0:
		_npc.set_guard(true)
	if _npc.is_flinching():
		_quiet = 0.0
		_guard_in = GUARD_BACK
		_beat = Beat.GUARD
		_left = 0.0
		_is_countering = true
		_npc.set_move_intent(Vector3.ZERO, 0.0)
		return End.NOT_YET
	_npc.set_facing_target(foe.global_position)
	_npc.set_look_target(foe.global_position)
	_left -= delta
	match _beat:
		Beat.CLOSING:
			if apart < REACH and is_level:
				_beat = Beat.GUARD
				_left = randf_range(BETWEEN_BLOWS.x, BETWEEN_BLOWS.y) * 0.5
				## Somebody of the crowd walks on and knows of nothing. The player gets to see it come.
				if reason == Reason.ROBBERY and foe is NPCBase:
					_left = 0.0
					_is_countering = true
				_npc.set_move_intent(Vector3.ZERO, 0.0)
			else:
				var way := _way.steer_to(foe.global_position)
				if way == Vector3.ZERO:
					way = to.normalized()
				way = _go_round(way, delta)
				## After money one runs. After somebody who has had enough and walks off, nobody does.
				var runs := apart > RUNS_FROM and (reason == Reason.ROBBERY or reason == Reason.PRICE and _is_after_him)
				var pace := 1.0 if apart > RUNS_FROM else 0.75
				if reason == Reason.PRICE and not _is_after_him:
					pace = minf(WALKS_AT / _npc.walk_speed, 1.0)
				_npc.set_move_intent(way, pace, true, runs)
		Beat.GUARD:
			if apart > LANDS_WITHIN or not is_level:
				_beat = Beat.CLOSING
			elif _left <= 0.0:
				_beat = Beat.DRAWS_BACK
				_left = COUNTERS if _is_countering else DRAWS_BACK
				_is_countering = false
				_npc.swing()
			_npc.set_move_intent(Vector3.ZERO, 0.0)
		Beat.DRAWS_BACK:
			## Along with somebody who walks on. The player can step out of it.
			if reason == Reason.ROBBERY and foe is NPCBase and apart > REACH * 0.7:
				_npc.set_move_intent(to.normalized(), 0.75, true)
			else:
				_npc.set_move_intent(Vector3.ZERO, 0.0)
			if _left <= 0.0:
				_beat = Beat.RECOVERS
				_left = RECOVERS
				if apart < LANDS_WITHIN and is_level:
					_land()
		Beat.RECOVERS:
			_npc.set_move_intent(Vector3.ZERO, 0.0)
			if _left <= 0.0:
				_beat = Beat.GUARD
				_left = randf_range(BETWEEN_BLOWS.x, BETWEEN_BLOWS.y)
	return End.NOT_YET


func _see_whether_he_makes_off(to: Vector3, delta: float) -> void:
	if reason != Reason.PRICE or _is_after_him:
		return
	_quiet = 0.0
	_walks += delta
	var flees := Vector3(foe.velocity.x, 0.0, foe.velocity.z)
	_nearest = minf(_nearest, to.length())
	if _walks > WALKS_FOR or _npc.is_flinching() or to.length() > _nearest + GETS_AWAY or flees.length() > MAKES_OFF and flees.dot(to) > 0.0:
		_is_after_him = true
		if to.length() > RUNS_FROM:
			SoundSystems.play_at(&"hunter_runs", _npc.global_position + Vector3.UP * _npc.get_eye_height())


func _go_round(way: Vector3, delta: float) -> Vector3:
	_round -= delta
	_stuck += delta
	if _npc.global_position.distance_to(_was_at) > GETS_AHEAD:
		_was_at = _npc.global_position
		_stuck = 0.0
	elif _stuck > STUCK and _round <= 0.0:
		_round = GOES_ROUND
		_side = -_side
		_stuck = 0.0
	return way if _round <= 0.0 else (way * 0.35 + way.cross(Vector3.UP) * _side).normalized()


func leave() -> void:
	_npc.set_guard(false)


func _land() -> void:
	_quiet = 0.0
	var hurts := _npc.archetype.blow if _npc.archetype else 8.0
	if foe is NPCBase:
		(foe as NPCBase).take_hit(_npc.global_position, hurts * 2.0, _npc)
	else:
		foe.be_struck(_npc.global_position, hurts)
		_has_hit = true
	_startle_others()
	var crowd := _npc.get_tree().get_first_node_in_group(CrowdSystem.GROUP) as CrowdSystem
	if crowd != null:
		crowd.uproar.break_out_among_others(foe.global_position, foe as NPCBase)


## Those who see it, and only they. The city is told nothing: whoever did it is not the player,
## and the record cannot say so (Incident). The bottom does not report the bottom.
func _startle_others() -> void:
	for node in _npc.get_tree().get_nodes_in_group(ActorBase.GROUP_PERCEIVED_ACTOR):
		var other := node as NPCBase
		if other == null or other == _npc or other == foe or other.is_asleep() \
				or other.global_position.distance_to(_npc.global_position) > EARSHOT:
			continue
		var controller := other.get_node_or_null(^"IdleNPCController") as IdleNPCController
		if controller != null:
			controller.startle(_npc.global_position)


## On the ground, or so weak that it is decided.
static func _is_done_for(who: CharacterBody3D) -> bool:
	if who is NPCBase:
		return (who as NPCBase).is_knocked_down()
	return who.is_dead() or (who.get_node(^"HealthComponent") as HealthComponent).get_ratio() < PLAYER_HAD_ENOUGH


static func _is_out_of_reach(who: CharacterBody3D) -> bool:
	return not who is NPCBase and PlayerState.mode == PlayerState.Mode.HOVER

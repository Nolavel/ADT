# =============================================================================
# uproar.gd — Uproar: the first minute after somebody has been struck, and what nobody minds in it.
#
# Everybody runs, the cooks too. What is in their way they leave: a case that hangs there and calls
# its owner (LostCase), a car somebody had paid for (HoverCar.leave_open()), the bowl of a stall (Stall).
# It does not last. A curtain of light comes down over every counter, above slowly and by jerks, higher
# up at once, and there is no other clock.
#
# Who began it does not matter to those who run. It matters to whoever lies there: if another struck him
# and the player only helped himself, he is a thief. If he had stood by and waited for it, he is no
# better than the other (_on_theft()). See docs/architecture/uproar.md.
# =============================================================================
extends RefCounted
class_name Uproar


class Outbreak:
	var at: Vector3
	var stratum: WorldSystems.Stratum
	var began: float
	## The curtains are down, and people come by again.
	var shut: float
	var over: float
	var is_his: bool
	## Another struck, and he stood there and saw it coming.
	var stood_by: bool = false
	var victim: NPCBase = null
	var cases: int = 0
	var has_taken: bool = false
	## When it gets round to them. INF: it has.
	var dawns: Dictionary[Object, float] = {}


const EVERY_TICKS: int = 9
## So far off one runs, counters are shut, and nobody comes near for a while, metres.
const FRIGHTENS: float = 18.0
const SHUTS: float = 32.0
const KEEPS_CLEAR: float = 22.0
const SAME_FLOOR: float = 3.5
## Seconds until it has got round to those next to it and to those farthest off.
const DAWNS: Vector2 = Vector2(0.1, 1.7)
## Whoever is still there after that has made up their mind to stay.
const SPREADS_FOR: float = 7.0
## They run until they are so far away.
const RUN_AS_FAR: float = 34.0
## By stratum, seconds after the blow: when the curtains begin to fall, and when they are down.
const CURTAIN: Array[Vector2] = [Vector2(3.0, 25.0), Vector2(2.0, 10.0), Vector2(0.0, 0.5)]
const STAYS_EMPTY: float = 50.0
const STAYS_EMPTY_ROUND_A_BODY: float = 80.0
## What others do to each other empties a place only so often, seconds.
const OTHERS_AGAIN: float = 240.0
## As near as that, for so long, and with his eyes on it he has stood by.
const WATCHES_FROM: float = 17.0
const WATCHES_FOR: float = 3.0
const CASES: int = 4
const DROPS: float = 0.3
## Cars somebody has just got out of, or was about to get in.
const CARS: int = 2
const CARS_WITHIN: float = 60.0
const CARS_HIGHER: float = 9.0
const HALLS_WITHIN: float = 30.0
## Whoever lies there sees who it is from so near.
const SEES_FROM_THE_GROUND: float = 9.0

var crowd: CrowdSystem
var _pattern: Pattern
var _incidents: IncidentRegistry
var _ways: WaySystem
var _going_on: Array[Outbreak] = []
## Where others have been at it, and until when that counts for nothing.
var _others: Dictionary[Vector3, float] = {}
## Where the player was, the latest last, one every second.
var _trail: PackedVector3Array = PackedVector3Array()
var _next_look: float = 0.0


func _init(of_crowd: CrowdSystem, context: WorldContext) -> void:
	crowd = of_crowd
	_pattern = context.get_system(Pattern) as Pattern
	_incidents = context.get_system(IncidentRegistry) as IncidentRegistry
	_ways = context.get_system(WaySystem) as WaySystem
	_incidents.incident_reported.connect(_on_incident_reported)


## Somebody else has been struck, by somebody else.
func break_out_among_others(at: Vector3, victim: NPCBase) -> void:
	var now := crowd.get_now()
	for where: Vector3 in _others.keys():
		if now > _others[where]:
			_others.erase(where)
		elif where.distance_to(at) < KEEPS_CLEAR:
			return
	if crowd.is_far(at, KEEPS_CLEAR * 2.0) or find(at, KEEPS_CLEAR) != null:
		return
	_others[at] = now + OTHERS_AGAIN
	var outbreak := _begin(at, false)
	outbreak.victim = victim
	## Whoever is beaten himself has not stood by.
	outbreak.stood_by = victim != null and _has_watched(at)


## Another game has been loaded.
func forget() -> void:
	_going_on.clear()
	_others.clear()
	_trail.clear()


func step(now: float) -> void:
	if now >= _next_look:
		_next_look = now + 1.0
		_trail.append(crowd.player.global_position)
		if _trail.size() > ceili(WATCHES_FOR):
			_trail.remove_at(0)
	for outbreak: Outbreak in _going_on.duplicate():
		if now > outbreak.over:
			_going_on.erase(outbreak)
			continue
		for citizen: Citizen in crowd.get_embodied().duplicate():
			_tell(outbreak, citizen.body, citizen, now)
		if now < outbreak.began + SPREADS_FOR:
			for body in crowd.get_placed():
				_tell(outbreak, body, null, now)


## What is going on near there, or null.
func find(at: Vector3, within: float) -> Outbreak:
	for outbreak in _going_on:
		if absf(outbreak.at.y - at.y) < SAME_FLOOR and outbreak.at.distance_to(at) < within:
			return outbreak
	return null


## Nobody comes to a place where that has happened.
func is_over(at: Vector3) -> bool:
	return find(at, KEEPS_CLEAR) != null


# -- How it begins ----------------------------------------------------------

func _on_incident_reported(incident: Incident) -> void:
	if incident.source != Incident.Source.DIRECT or incident.kind == Incident.Kind.SIGHTING:
		return
	if incident.kind == Incident.Kind.THEFT:
		_on_theft(incident.position)
		return
	var going_on := find(incident.position, KEEPS_CLEAR)
	if going_on != null:
		## The curtains do not go up again for a second blow.
		if incident.kind == Incident.Kind.KILLING:
			going_on.over = maxf(going_on.over, going_on.began + STAYS_EMPTY_ROUND_A_BODY)
		return
	var outbreak := _begin(incident.position, true)
	if incident.kind == Incident.Kind.KILLING:
		outbreak.over = outbreak.began + STAYS_EMPTY_ROUND_A_BODY


func _begin(at: Vector3, is_his: bool) -> Outbreak:
	var outbreak := Outbreak.new()
	outbreak.at = at
	outbreak.stratum = WorldSystems.get_stratum_by_height(at.y)
	outbreak.is_his = is_his
	outbreak.began = crowd.get_now()
	outbreak.shut = outbreak.began + CURTAIN[outbreak.stratum].y
	outbreak.over = outbreak.began + STAYS_EMPTY
	_going_on.append(outbreak)
	if outbreak.stratum == WorldSystems.Stratum.GLARE:
		for hall in _ways.get_halls():
			if hall.global_position.distance_to(at) < HALLS_WITHIN and absf(hall.global_position.y - at.y) < SAME_FLOOR:
				hall.shut_in(is_his)
	else:
		_leave_cars(outbreak)
	return outbreak


func _leave_cars(outbreak: Outbreak) -> void:
	var near: Array[HoverCar] = []
	for node in crowd.get_tree().get_nodes_in_group(HoverCar.GROUP):
		var car := node as HoverCar
		var to := car.global_position - outbreak.at
		if absf(to.y) < CARS_HIGHER and to.length() < CARS_WITHIN and car.can_be_left():
			near.append(car)
	near.sort_custom(func(a: HoverCar, b: HoverCar) -> bool:
			return a.global_position.distance_squared_to(outbreak.at) < b.global_position.distance_squared_to(outbreak.at))
	for car in near.slice(0, CARS):
		car.leave_open(CURTAIN[outbreak.stratum].y)


func _has_watched(at: Vector3) -> bool:
	if _trail.size() < ceili(WATCHES_FOR) or not crowd.is_seen(at):
		return false
	for was in _trail:
		if was.distance_to(at) > WATCHES_FROM:
			return false
	return true


# -- Those who run ------------------------------------------------------------

func _tell(outbreak: Outbreak, body: NPCBase, citizen: Citizen, now: float) -> void:
	if body == null or body == outbreak.victim:
		return
	var away := body.global_position.distance_to(outbreak.at)
	if away > FRIGHTENS or absf(body.global_position.y - outbreak.at.y) > SAME_FLOOR or Carriage.carrying(body) != null:
		return
	## A body is lent to one and then to another.
	var who: Object = citizen if citizen != null else body
	if not outbreak.dawns.has(who):
		if now < outbreak.began + SPREADS_FOR:
			outbreak.dawns[who] = now + lerpf(DAWNS.x, DAWNS.y, away / FRIGHTENS) * crowd.random.randf_range(0.6, 1.4)
		elif citizen != null and citizen.venue != null and not citizen.archetype.responds_by_approaching and not citizen.is_astray():
			## Somebody who comes by later turns round.
			outbreak.dawns[who] = now + citizen.venue.turn_away(citizen, outbreak.at, now)
		return
	if now < outbreak.dawns[who]:
		return
	if now > outbreak.began + SPREADS_FOR:
		## Once more, if they are still at it.
		outbreak.dawns.erase(who)
		return
	outbreak.dawns[who] = INF
	var controller := body.get_node(^"IdleNPCController") as IdleNPCController
	if citizen != null and citizen.venue != null and citizen.venue.hides(citizen):
		controller.give_up()
	elif controller.panic(outbreak.at, RUN_AS_FAR):
		SoundSystems.play_at(&"cry", body.global_position + Vector3.UP * 1.5)
		_drop_a_case(outbreak, body, citizen)


func _drop_a_case(outbreak: Outbreak, body: NPCBase, citizen: Citizen) -> void:
	if outbreak.cases >= CASES or citizen == null or citizen.archetype == StallCrowd.COOK or not citizen.archetype.worth_taking \
			or outbreak.cases > 0 and crowd.random.randf() > DROPS:
		return
	outbreak.cases += 1
	var case := LostCase.new(outbreak.stratum, outbreak.shut - crowd.get_now())
	crowd.add_child(case)
	case.global_position = crowd.put_on_floor(body.global_position)
	case.rotation.y = crowd.random.randf() * TAU


# -- Whoever helps himself ------------------------------------------------------

func _on_theft(at: Vector3) -> void:
	var outbreak := find(at, CARS_WITHIN)
	if outbreak == null or outbreak.is_his or outbreak.has_taken:
		return
	outbreak.has_taken = true
	var victim := outbreak.victim
	if is_instance_valid(victim) and victim.is_knocked_down() and victim.get_health() > 0.0 \
			and not crowd.is_far(victim.global_position, SEES_FROM_THE_GROUND):
		(victim.get_node(^"IdleNPCController") as IdleNPCController).see_from_the_ground(outbreak.stood_by)
	if outbreak.stood_by:
		_pattern.stand_by()
		_incidents.report(crowd.player.get_actor_id(), Incident.Kind.ASSAULT, outbreak.at)

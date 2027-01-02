# =============================================================================
# ushers.gd — Ushers: two of the BRPD who come for him in the Glare, once somebody has said that he is there.
#
# Up there nobody stands in the street who would do it, and the cruisers only light him up. A human and a robot come along
# the way, from where he does not see them, at a walk. They come for what the city would have him for (PriceOnHim): a
# price, blood, or that he does not belong there and too many have turned round for him (ClothesComponent). Whoever has
# left by then is not looked for, and the lift down takes everybody.
# =============================================================================
extends CrowdVenue
class_name Ushers

const PATROLMAN: NPCArchetypeData = preload("res://data/npc_archetypes/patrolman.tres")
const COME_IN: Vector2 = Vector2(5.0, 9.0)
## Along the way from him, metres.
const COMES_FROM: float = 34.0
const GOES_FOR_HIM: float = 9.0
## He was seen there, and is no farther from it than that.
const AS_FAR_AS: float = 110.0
const LOOKS_AGAIN: float = 0.8
const GIVES_UP_AFTER: float = 70.0
const AGAIN_AFTER: float = 40.0
const WALKS_AT: float = 1.9

var _air: OnAir
var _in: float = -1.0
var _seen_at: Vector3 = Vector3.INF
var _since: float = 0.0
var _looked: float = 0.0
var _rests_until: float = 0.0


func _init(of_crowd: CrowdSystem, context: WorldContext) -> void:
	super._init(of_crowd)
	_air = context.get_system(OnAir) as OnAir
	(context.get_system(IncidentRegistry) as IncidentRegistry).incident_reported.connect(_on_incident_reported)


func look_after(now: float) -> void:
	if not people.is_empty():
		if now - _looked >= LOOKS_AGAIN:
			_looked = now
			_go_for_him(now)
	elif _in >= 0.0 and now >= _in:
		_in = -1.0
		if _is_wanted() and now >= _rests_until:
			_come(now)


func direct(citizen: Citizen, _now: float) -> void:
	citizen.wait(1.0, PersonManner.Posture.LOOK_ROUND)


func find_way_back(citizen: Citizen, now: float) -> void:
	crowd.take_in_stray(citizen, now)


func turn_away(_citizen: Citizen, _from: Vector3, _now: float) -> float:
	return TURNS_AGAIN


func is_on_ground() -> bool:
	return true


func _on_incident_reported(incident: Incident) -> void:
	if incident.source != Incident.Source.WITNESS_REPORT or incident.position.y < WorldSystems.STRATUM_MANIFOLD_TOP or not people.is_empty() or _in >= 0.0:
		return
	_seen_at = incident.position
	_in = crowd.get_now() + crowd.random.randf_range(COME_IN.x, COME_IN.y)


func _is_wanted() -> bool:
	var player := crowd.player
	if player.global_position.y < WorldSystems.STRATUM_MANIFOLD_TOP or player.is_dead() or Blackout.is_going_on() or Rooms.is_inside() \
			or PlayerState.mode != PlayerState.Mode.ON_FOOT or Carriage.carrying(player) != null or player.global_position.distance_to(_seen_at) > AS_FAR_AS:
		return false
	return (player.get_node(^"ClothesComponent") as ClothesComponent).is_unwelcome() or (player.get_node(^"WoundsComponent") as WoundsComponent).is_bloody() \
			or _air.get_price_on_player(WitnessReport.ObservationLevel.FACE) >= PATROLMAN.takes_at


func _come(now: float) -> void:
	var promenade := crowd.get_promenade(crowd.player.global_position)
	if promenade == null:
		return
	var way := promenade.way
	var here := way.find(crowd.player.global_position)
	var ahead := way.place(here, 0.0).basis.z.dot(crowd.player.global_basis.z)
	## From behind his back, if the way goes on there.
	var side := signf(ahead) if ahead != 0.0 else 1.0
	if not way.is_ring and (here + side * COMES_FROM < 0.0 or here + side * COMES_FROM > way.get_length()):
		side = -side
	_since = now
	_looked = now
	for n in 2:
		var who := crowd.make_somebody(PATROLMAN, ActorBase.Nature.HUMAN if n == 0 else ActorBase.Nature.ROBOT)
		welcome(who)
		who.along = 0.7 - 1.4 * n
		var place := way.place(here + side * COMES_FROM, who.along)
		who.place_at(crowd.put_on_floor(place.origin), place.basis.get_euler().y, now)
		who.pace = WALKS_AT
	_go_for_him(now)


func _go_for_him(now: float) -> void:
	var is_over := not _is_wanted() or now - _since > GIVES_UP_AFTER
	var at := crowd.player.global_position
	for who: Citizen in people.duplicate():
		var theirs := who.body.get_node(^"IdleNPCController") as IdleNPCController if who.body != null else null
		if theirs != null and (theirs.is_fighting() or who.body.is_knocked_down()):
			continue
		if is_over:
			_rests_until = now + AGAIN_AFTER
			crowd.take_in_stray(who, now)
		elif theirs != null and who.body.global_position.distance_to(at) < GOES_FOR_HIM:
			theirs.start_fight(crowd.player, Brawl.Reason.PRICE)
		else:
			var from := who.get_position(now)
			var points := crowd.find_way(from, at, COMES_FROM * 3.0)
			if not points.is_empty():
				who.drop_plans(now)
				for point in points:
					who.go(point)

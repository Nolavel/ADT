# =============================================================================
# robbery.gd — Robbery: what goes on at a stall when he comes to one for the first time (FirstEvening).
#
# Somebody who has worked all day pays with coupons, and another leans there without a bowl. The one goes, the other
# goes after him, strikes him down, takes what he had and runs with it to a den. Everybody else runs as well, and the
# bowl stands there. A little later two of the BRPD come by, look at who lies there, and walk on.
#
# Nothing in it is played for him: these are a citizen, a thug, a Brawl and an Uproar like any others, and he can step
# in at every moment, or go after the one who runs. All that is arranged is that it happens once where he sees it.
# =============================================================================
extends CrowdVenue
class_name Robbery

enum Phase { WAITS, PAYS, GOES, RUNS_OFF, OVER }

const MECHANIC: NPCArchetypeData = preload("res://data/npc_archetypes/mechanic.tres")
const THUG: NPCArchetypeData = preload("res://data/npc_archetypes/thug.tres")
const PATROLMAN: NPCArchetypeData = preload("res://data/npc_archetypes/patrolman.tres")
## Seen from the stall.
const AT_THE_BOWL: Vector3 = Vector3(1.3, 0.0, 1.35)
const LEANS_AT: Vector3 = Vector3(-4.3, 0.0, 1.3)
## It begins when he is as near as that and looks that way, metres.
const BEGINS_FROM: float = 17.0
## And when he has had the worker before his eyes for so long, seconds, with nothing between them.
const HAS_SEEN_HIM: float = 0.7
const IN_HIS_POCKET: Vector2i = Vector2i(6, 8)
## Seconds from one thing to the next.
const PAYS_FOR: float = 1.8
const AFTER_HIM: float = 1.5
const GIVES_UP_AFTER: float = 16.0
const LOOKS_DOWN: float = 4.5
const GETS_UP_AFTER: float = 32.0
const RUNS_AT: float = 3.0
const PATROLS_AT: float = 1.9
const COMES_FROM: float = 46.0
const STRIDE: float = 3.0

var phase: Phase = Phase.WAITS
## What he got away with, once he is through the door of the den.
var loot: int = -1

var _at: StallCrowd
## The way to the den on foot, the last of it where no navmesh leads.
var _to_the_den: PackedVector3Array
var _worker: Citizen
var _thief: Citizen
var _patrol: Array[Citizen] = []
var _since: float = 0.0
var _in_sight_since: float = INF
var _struck_at: Vector3 = Vector3.INF
var _has_come_by: bool = false
## Along the way, seen from the stall, metres.
var _comes_from: float = 0.0


func _init(of_crowd: CrowdSystem, at: StallCrowd, to_the_den: PackedVector3Array) -> void:
	super._init(of_crowd)
	_at = at
	_to_the_den = to_the_den
	var now := crowd.get_now()
	_worker = _put(MECHANIC, AT_THE_BOWL, PI, PersonManner.Posture.STAND)
	_worker.pocket = crowd.random.randi_range(IN_HIS_POCKET.x, IN_HIS_POCKET.y)
	_thief = _put(THUG, LEANS_AT, PI * 0.72, PersonManner.Posture.READY)
	_since = now
	_post_patrol(now)


func _put(kind: NPCArchetypeData, inside: Vector3, yaw: float, posture: PersonManner.Posture) -> Citizen:
	var who := crowd.make_somebody(kind)
	welcome(who)
	who.place_at(crowd.put_on_floor(_at.stall.global_transform * inside), _at.stall.global_rotation.y + yaw, crowd.get_now())
	who.wait(1.0e6, posture, _at.stall.global_rotation.y + yaw)
	return who


func look_after(now: float) -> void:
	match phase:
		Phase.WAITS:
			if not _at.is_serving() or _is_out_of_it(_worker) or _is_out_of_it(_thief):
				call_off()
			elif _worker.body != null and _thief.body != null and not crowd.is_far(_at.stall.global_position, BEGINS_FROM) \
					and _has_him_before_his_eyes():
				_in_sight_since = minf(_in_sight_since, now)
				if now - _in_sight_since >= HAS_SEEN_HIM:
					_at.stall.take_one_from_somebody()
					_go_on(Phase.PAYS, now)
			else:
				_in_sight_since = INF
		Phase.PAYS:
			if now - _since > PAYS_FOR:
				_send_off(now)
				_send_patrol(now)
				_go_on(Phase.GOES, now)
		Phase.GOES:
			_go_after_him(now)
		Phase.RUNS_OFF:
			_keep_him_down()
			if _patrol.is_empty() and not people.has(_thief):
				call_off()


## In the picture, and neither a wall nor somebody else before him.
func _has_him_before_his_eyes() -> bool:
	var body := _worker.body
	if not crowd.is_seen(body.global_position):
		return false
	var camera := crowd.get_viewport().get_camera_3d()
	if camera == null:
		return true
	var space := crowd.get_world_3d().direct_space_state
	for height: float in [1.55, 1.05]:
		var at := body.global_position + Vector3.UP * height
		if not camera.is_position_in_frustum(at):
			return false
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, CollisionLayers.ON_FOOT,
				[body.get_rid(), crowd.player.get_rid()])
		if not space.intersect_ray(query).is_empty():
			return false
	return true


func _go_on(to: Phase, now: float) -> void:
	phase = to
	_since = now


## He has laid hands on one of them, or something else has come between.
func _is_out_of_it(who: Citizen) -> bool:
	return who.venue != self or who.health <= 0.0 or who.body != null \
			and (who.body.is_knocked_down() or (who.body.get_node(^"IdleNPCController") as IdleNPCController).is_reacting())


## Everybody goes where they would have gone.
func call_off() -> void:
	phase = Phase.OVER
	for who: Citizen in people.duplicate():
		who.drop_plans(crowd.get_now())
		_at.get_promenade().take_over(who)


func _send_off(now: float) -> void:
	var way := _at.get_promenade().way
	var along := way.find(_at.stall.global_position)
	var his := way.find(crowd.player.global_position)
	var ahead := 1.0 if along >= his else -1.0
	_worker.drop_plans(now)
	_worker.go(crowd.put_on_floor(_at.stall.global_transform * Vector3(1.9, 0.0, 2.6)))
	for off: float in [6.0, 14.0, 24.0, 40.0]:
		_worker.go(crowd.put_on_floor(way.get_point(along + off * ahead)))


func _go_after_him(now: float) -> void:
	if now - _since > GIVES_UP_AFTER or _worker.body == null or _thief.body == null:
		call_off()
		return
	var thug := _thief.body.get_node(^"IdleNPCController") as IdleNPCController
	if _worker.body.is_knocked_down():
		if _struck_at == Vector3.INF:
			_struck_at = _worker.body.global_position
		## Not before he has been through the pockets.
		if _worker.body.has_unsearched_pocket() or thug.is_fighting():
			return
		thug.start_over(_thief)
		_thief.drop_plans(now)
		_thief.pace = RUNS_AT
		_run_to_the_den()
		_go_on(Phase.RUNS_OFF, now)
	elif now - _since > AFTER_HIM and not thug.is_reacting():
		if _thief.body.is_knocked_down():
			call_off()
		else:
			thug.start_fight(_worker.body, Brawl.Reason.ROBBERY)


## Until the two have been by he does not get far: there is nothing more to run for.
func _keep_him_down() -> void:
	if _patrol.is_empty() or _has_come_by and _since + GETS_UP_AFTER < crowd.get_now() or _worker.body == null or _worker.body.is_knocked_down() or _worker.venue != self:
		return
	var his := _worker.body.get_node(^"IdleNPCController") as IdleNPCController
	if not his.is_fighting():
		his.give_up()


func _run_to_the_den() -> void:
	var from := _thief.get_position(crowd.get_now())
	var points := crowd.find_way(from, _to_the_den[0], 220.0)
	if points.is_empty():
		points = PackedVector3Array([from, _to_the_den[0]])
	points.append_array(_to_the_den.slice(1))
	for i in range(1, points.size()):
		var steps := maxi(ceili(points[i - 1].distance_to(points[i]) / STRIDE), 1)
		for k in steps:
			_thief.go(_find_floor(points[i - 1].lerp(points[i], float(k + 1) / steps)))
	_thief.then(func(who: Citizen) -> void:
		loot = who.body.get_pocket() if who.body != null else maxi(who.pocket, 0)
		SoundSystems.play_at(&"doors_open", _to_the_den[-1] + Vector3.UP)
		crowd.dismiss_later(who))


## What he will really have under his feet there. The way leads past a dock, and the ground goes on under it.
func _find_floor(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.6, at + Vector3.DOWN * 4.0, CollisionLayers.FLOOR)
	var hit := crowd.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else crowd.put_on_floor(at)


## Two stand some way off along the road, and one has seen them there. They set out while it happens, look at whoever lies
## there as they come by, and go on the way they were going. That is all.
func _post_patrol(now: float) -> void:
	var way := _at.get_promenade().way
	var there := way.find(_at.stall.global_position)
	var his := way.find(crowd.player.global_position)
	_comes_from = COMES_FROM if there >= his else -COMES_FROM
	if not way.is_ring and (there + _comes_from < 0.0 or there + _comes_from > way.get_length()):
		_comes_from = -_comes_from
	for n in 2:
		var who := crowd.make_somebody(PATROLMAN, ActorBase.Nature.HUMAN if n == 0 else ActorBase.Nature.ROBOT)
		who.along = n
		welcome(who)
		_patrol.append(who)
		var place := way.place(there + _comes_from, _get_side(who))
		who.place_at(crowd.put_on_floor(place.origin), place.basis.get_euler().y + PI * 0.5, now)
		who.wait(1.0e6, PersonManner.Posture.LOOK_ROUND if n == 0 else PersonManner.Posture.STAND)


func _get_side(who: Citizen) -> float:
	return 0.8 if who.along == 0.0 else -0.8


func _send_patrol(now: float) -> void:
	var way := _at.get_promenade().way
	var there := way.find(_at.stall.global_position)
	for who in _patrol:
		who.drop_plans(now)
		who.pace = PATROLS_AT
		for part: float in [0.8, 0.6, 0.4, 0.2, 0.06]:
			who.go(crowd.put_on_floor(way.place(there + _comes_from * part, _get_side(who)).origin))
		who.then(func(one: Citizen) -> void:
			_has_come_by = true
			var to := (_struck_at if _struck_at != Vector3.INF else _at.stall.global_position) - one.get_position(crowd.get_now())
			one.before_that(crowd.get_now(), func() -> void: one.wait(LOOKS_DOWN, PersonManner.Posture.STAND, atan2(to.x, to.z))))
		for part: float in [-0.2, -0.5, -0.9, -1.3, -1.7]:
			who.go(crowd.put_on_floor(way.place(there + _comes_from * part, _get_side(who)).origin))


## The thief goes on to the den, whatever came between. The two walk on along the way.
func direct(citizen: Citizen, _now: float) -> void:
	if phase == Phase.WAITS:
		citizen.wait(4.0, citizen.get_posture())
	elif citizen == _thief:
		crowd.dismiss_later(citizen)
	else:
		_patrol.erase(citizen)
		_at.get_promenade().take_over(citizen)
		citizen.goes_by = true


func find_way_back(citizen: Citizen, now: float) -> void:
	if citizen == _thief and phase == Phase.RUNS_OFF:
		citizen.pace = RUNS_AT
		_run_to_the_den()
	else:
		_patrol.erase(citizen)
		crowd.take_in_stray(citizen, now)


func turn_away(_citizen: Citizen, _from: Vector3, _now: float) -> float:
	return TURNS_AGAIN


## Whoever runs to the den goes from point to point: in the alley there is no navmesh, and it would lead him out again.
func is_on_ground() -> bool:
	return phase < Phase.RUNS_OFF

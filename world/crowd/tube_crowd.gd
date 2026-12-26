# =============================================================================
# tube_crowd.gd — TubeCrowd: the people at a stop of the tubes.
#
# They come from the nearest way, wait before the bell one behind the other, step under it
# when their time has come and are gone (TubeFliers). Those who come out land on their feet
# and walk off. Where no way is near they come out of the towers there and go into them, or
# they have a way of their own (TubePlan.homes).
# =============================================================================
extends CrowdVenue
class_name TubeCrowd

## Nearer to the player than this there is somebody to be seen, metres.
const NEAR: float = 120.0
const QUEUE: int = 4
## On foot from the way to the bell and back, metres.
const LONGEST_WAY: float = 150.0
## A way farther off than that is not theirs, metres.
const BESIDE: float = 60.0
## From the middle of the bell to the first who waits, and from one to the next.
const FIRST: float = 2.35
const BEHIND: float = 0.95
## Seconds from there to under the bell, and how much longer one may stand there.
const STEPS_UP: float = 2.3
const STANDS: float = 1.6
## The player goes first.
const PLAYER_NEAR: float = 1.9
## So many more set out from their doors than there is room for: it is a long way, and until
## they are here others have flown off.
const SPARE: int = 3
## Farther than this nobody sees somebody turn up, metres.
const UNNOTICED: float = 48.0
## Between two who come by their own way, seconds.
const COMES_EVERY: float = 7.0

var _tubes: TubeSystem
var _bell: TubeBell
## The way they come by, or null.
var _pavement: Promenade
var _queue: Array[Citizen] = []
var _coming: int = 0
## Those on their way here from a door.
var _out_of_doors: Array[Citizen] = []
## Whoever has stepped under the bell, or null.
var _going: Citizen = null
var _is_open: bool = false
## Every few metres of the way of their own, from the bell outwards, on its floor.
var _home := PackedVector3Array()
var _next_comes: float = 0.0
## Those who want to get away from here.
var _leaving: Dictionary[Citizen, bool] = {}


func _init(of_crowd: CrowdSystem, tubes: TubeSystem, stop: int) -> void:
	super._init(of_crowd)
	_tubes = tubes
	_bell = tubes.bells[stop]
	_pavement = crowd.get_promenade(_bell.global_position)
	if _pavement.get_distance(_bell.global_position) > BESIDE \
			and WorldSystems.find_deck_level(_bell.global_position.y) >= 0:
		_pavement = null
	tubes.fliers.greeters[stop] = self


func look_after(now: float) -> void:
	for citizen: Citizen in people.duplicate():
		var at := citizen.get_position(now)
		if crowd.is_far(at, NEAR * 1.4) or _leaving.has(citizen) and citizen.is_out_of_plans() \
				and not (crowd.is_seen(at) and not crowd.is_far(at, 50.0)):
			crowd.dismiss(citizen)
	_queue = _queue.filter(func(who: Citizen) -> bool: return who.venue == self)
	if _going != null and _going.venue != self:
		_going = null
	for citizen: Citizen in _leaving.keys():
		if citizen.venue != self:
			_leaving.erase(citizen)
	if crowd.is_far(_bell.global_position, NEAR):
		_coming = 0
		_is_open = false
		return
	var wanted := roundi(QUEUE * crowd.get_share(crowd.RHYTHM.travellers))
	if not _is_open:
		_open(wanted, now)
	_send_up_the_first(now)
	if _queue.size() + _coming >= wanted:
		return
	if _pavement == null:
		_out_of_doors = _out_of_doors.filter(func(who: Citizen) -> bool: return who.venue == crowd.doors)
		if now > _next_comes and _queue.size() + _out_of_doors.size() < wanted + SPARE:
			_next_comes = now + COMES_EVERY * crowd.random.randf_range(0.6, 1.4)
			var citizen := crowd.doors.send_out_to(_get_place(_queue.size()), _line_up)
			if citizen != null:
				_out_of_doors.append(citizen)
	elif _home.is_empty():
		if _pavement.has_in_view(_bell.global_position):
			_coming += 1
			_pavement.expect_turn_off(_get_place(1), _come)
	elif now > _next_comes and _is_unnoticed(_home[-1]):
		_next_comes = now + COMES_EVERY * crowd.random.randf_range(0.6, 1.4)
		var points := _home.duplicate()
		points.reverse()
		var citizen := _make_somebody(points[0], now)
		for point in points.slice(1):
			citizen.go(point)


## Somebody has been waiting there all along.
func _open(wanted: int, now: float) -> void:
	const JUST_BEGUN: float = 4.0
	_is_open = true
	if _home.is_empty() and not TubeSystem.plan.homes[_bell.stop].is_empty():
		_pave()
	if now > JUST_BEGUN and not _is_unnoticed(_bell.global_position):
		return
	for turn in wanted:
		_make_somebody(_get_place(turn), now)


func _make_somebody(at: Vector3, now: float) -> Citizen:
	var is_high := _bell.global_position.y > WorldSystems.STRATUM_DOGGERLAND_TOP
	var citizen := crowd.make_citizen(TubeFliers.MIX_HIGH if is_high else TubeFliers.MIX)
	welcome(citizen)
	citizen.place_at(at, _get_yaw(), now)
	_queue.append(citizen)
	return citizen


func _is_unnoticed(at: Vector3) -> bool:
	return crowd.is_far(at, UNNOTICED) or not crowd.is_seen(at)


## The way of their own, on whatever there is to walk on.
func _pave() -> void:
	var space := crowd.get_world_3d().direct_space_state
	var before := _get_place(0)
	for to in TubeSystem.plan.homes[_bell.stop]:
		var steps := maxi(ceili(before.distance_to(to) / CrowdSystem.STEP_ON_GROUND), 1)
		for i in steps:
			var at := before.lerp(to, float(i + 1) / steps)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					at + Vector3.UP * 6.0, at + Vector3.DOWN * 12.0, CollisionLayers.FLOOR))
			_home.append(hit.position if not hit.is_empty() else at)
		before = to


## Out of the mouth and onto the deck.
func take_in(citizen: Citizen, at: Vector3, yaw: float) -> void:
	crowd.take_in(citizen)
	welcome(citizen)
	citizen.place_at(at, yaw, crowd.get_now())
	_leaving[citizen] = true
	citizen.go(at + Vector3(sin(yaw), 0.0, cos(yaw)) * 0.9)
	_walk_off(citizen, at)


## Nobody has anything to do here but wait for their turn.
func direct(citizen: Citizen, now: float) -> void:
	var turn := _queue.find(citizen)
	if citizen == _going:
		return
	if turn < 0:
		if not _leaving.has(citizen):
			_leaving[citizen] = true
			_walk_off(citizen, citizen.get_position(now))
		return
	var place := _get_place(turn)
	if citizen.get_position(now).distance_to(place) > 0.4:
		citizen.go(place)
	citizen.wait_until(func() -> bool: return _queue.find(citizen) != turn,
			citizen.pick_posture(true), _get_yaw())


func is_on_ground() -> bool:
	return _home.is_empty()


func _come(citizen: Citizen) -> void:
	_coming = maxi(_coming - 1, 0)
	var points := crowd.find_way(citizen.get_position(crowd.get_now()), _get_place(_queue.size()), LONGEST_WAY)
	if points.is_empty() or _queue.size() >= QUEUE:
		_pavement.take_over(citizen)
		return
	welcome(citizen)
	_queue.append(citizen)
	crowd.send_along(citizen, points)


## Somebody who has come all the way already.
func _line_up(citizen: Citizen) -> void:
	if _queue.size() >= QUEUE:
		crowd.doors.find_way_back(citizen, crowd.get_now())
		return
	welcome(citizen)
	_queue.append(citizen)


func _walk_off(citizen: Citizen, from: Vector3) -> void:
	if _pavement == null:
		crowd.doors.find_way_back(citizen, crowd.get_now())
		return
	if not _home.is_empty():
		for point in _home:
			citizen.go(point)
		return
	var on_way := _pavement.way.get_point(_pavement.way.find(from))
	var points := crowd.find_way(from, on_way, LONGEST_WAY) if _pavement.is_open() else PackedVector3Array()
	if points.is_empty():
		return
	crowd.send_along(citizen, points)
	citizen.then(func(who: Citizen) -> void:
		if _pavement.is_open():
			_pavement.take_over(who))


func _send_up_the_first(now: float) -> void:
	if _going != null or _queue.is_empty() or not crowd.is_far(_bell.global_position, PLAYER_NEAR):
		return
	var first := _queue[0]
	if first.is_walking() or first.is_astray() or first.get_position(now).distance_to(_get_place(0)) > 0.8:
		return
	var slot := _tubes.fliers.promise(_bell.stop, STEPS_UP, STANDS)
	if slot == null:
		return
	_going = first
	_queue.pop_front()
	first.drop_plans(now)
	crowd.keep_out_of_reach(first)
	first.go(_bell.global_position)
	first.wait_until(func() -> bool: return _tubes.fliers.clock >= slot.get_start(),
			PersonManner.Posture.STAND, _get_yaw())
	first.then(func(who: Citizen) -> void: _hand_over.call_deferred(who, slot))


func _hand_over(citizen: Citizen, slot: TubeFliers.Flier) -> void:
	_going = null
	if citizen.venue != self:
		return
	crowd.dismiss(citizen)
	citizen.is_out_of_reach = false
	_tubes.fliers.take(slot, citizen)


## Of whoever waits: towards the bell.
func _get_yaw() -> float:
	var line := TubeSystem.plan.queues[_bell.stop]
	return atan2(-line.x, -line.z)


func _get_place(turn: int) -> Vector3:
	var line := TubeSystem.plan.queues[_bell.stop]
	return _bell.global_position + line * (FIRST + BEHIND * turn) + line.cross(Vector3.UP) * sin(turn * 2.4) * 0.22

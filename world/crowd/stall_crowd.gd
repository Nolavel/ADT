# =============================================================================
# stall_crowd.gd — StallCrowd: who cooks at a stall, who waits, who eats.
#
# People turn off the way beside it, wait at the counter for their turn, take their bowl
# to one side and eat on their feet or on their heels. How many goes by the hour. The
# cook keeps behind the counter; whoever drives them off has the pots to himself.
# =============================================================================
extends CrowdVenue
class_name StallCrowd

const COOK: NPCArchetypeData = preload("res://data/npc_archetypes/cook.tres")
## Seen from the stall. The ends of the counter are left to the player.
const TURNS: Array[Vector3] = [Vector3(0.05, 0.0, 1.12), Vector3(0.62, 0.0, 1.2)]
const PLACES: Array[Vector3] = [
	Vector3(-2.35, 0.0, 0.1), Vector3(2.4, 0.0, 0.0), Vector3(-3.0, 0.0, 0.55), Vector3(3.05, 0.0, 0.5),
	Vector3(-2.4, 0.0, 1.05), Vector3(2.45, 0.0, 1.0), Vector3(-3.7, 0.0, 0.0), Vector3(3.8, 0.0, -0.1),
]
## Under an arcade, along the wall the counter is in: others have to get past, between them and the columns.
const PLACES_IN_AN_ARCADE: Array[Vector3] = [
	Vector3(-2.4, 0.0, 0.8), Vector3(2.45, 0.0, 0.78), Vector3(-3.15, 0.0, 0.84), Vector3(3.2, 0.0, 0.8),
	Vector3(-3.95, 0.0, 0.78), Vector3(4.0, 0.0, 0.84), Vector3(-1.7, 0.0, 1.05), Vector3(1.8, 0.0, 1.05),
]
const OUT_IN_FRONT: float = 2.3
const COOKING: Vector2 = Vector2(4.0, 9.0)
const EATING: Vector2 = Vector2(18.0, 50.0)
## That part of the places is taken at the busiest hour, under an arcade, and where nothing to eat is sold.
const FULL: float = 0.8
const FULL_IN_AN_ARCADE: float = 0.55
const FULL_WITHOUT_FOOD: float = 0.3
## One in so many who come past is hungry, while there is room.
const IS_HUNGRY: float = 0.3
const SQUATS: float = 0.4
const TALKS: float = 0.6
const POSTURES: Array[PersonManner.Posture] = [PersonManner.Posture.EAT, PersonManner.Posture.EAT, PersonManner.Posture.STAND]

var stall: Stall

var _promenade: Promenade
var _cook: Citizen = null
var _turns: Dictionary[int, Citizen] = {}
var _places: Dictionary[int, Citizen] = {}
var _is_open: bool = false


func _init(of_crowd: CrowdSystem, at: Stall, promenade: Promenade) -> void:
	super._init(of_crowd)
	stall = at
	_promenade = promenade
	_promenade.add_branch(_at(Vector3(stall.way_in, 0.0, OUT_IN_FRONT)), IS_HUNGRY, _come)
	_promenade.go_round(_at(Vector3(0.0, 0.0, 1.5)))


func look_after(now: float) -> void:
	if not _promenade.has_in_view(stall.global_position):
		dismiss_all()
		_cook = null
		_is_open = false
		stall.is_minded = false
		return
	if not _is_open:
		_is_open = true
		_cook = crowd.make_somebody(COOK)
		welcome(_cook)
		_cook.place_at(_at(stall.get_cook_at()), _get_yaw(), now)
		while _get_guests() < _get_wanted():
			var guest := crowd.make_citizen(Promenade.get_mix(stall.global_position.y))
			welcome(guest)
			if not _give_place(guest, true):
				crowd.dismiss(guest)
				break
	stall.is_minded = _is_at_the_pots(now)


func direct(citizen: Citizen, _now: float) -> void:
	if citizen == _cook:
		citizen.wait(crowd.random.randf_range(6.0, 20.0), citizen.pick_posture(), _get_yaw())
	else:
		_leave(citizen)


## The cook goes back round the end of the counter. Nobody else is hungry any more.
func find_way_back(citizen: Citizen, _now: float) -> void:
	if citizen != _cook:
		_leave(citizen)
		return
	## Nobody gets out of a room behind a counter, and so nobody has to get in.
	if stall.is_in_a_wall():
		citizen.go(_at(stall.get_cook_at()))
		return
	var beside := Stall.SIZE.x * 0.5 + 0.55
	for at: Vector3 in [Vector3(beside, 0.0, 1.4), Vector3(beside, 0.0, Stall.COOK_AT.z), Stall.COOK_AT]:
		citizen.go(_at(at))


func _is_at_the_pots(now: float) -> bool:
	if _cook == null or _cook.venue != self or _cook.body != null and _cook.body.is_knocked_down():
		return false
	return _cook.get_position(now).distance_to(_at(stall.get_cook_at())) < 1.0


func _get_guests() -> int:
	return people.size() - (1 if _cook != null and _cook.venue == self else 0)


func _get_wanted() -> int:
	var full := FULL if not stall.is_in_a_wall() else FULL_IN_AN_ARCADE if stall.feeds() else FULL_WITHOUT_FOOD
	return roundi((PLACES.size() + TURNS.size()) * full * crowd.get_share(crowd.RHYTHM.meals))


## Somebody who came past smells it.
func _come(citizen: Citizen) -> bool:
	if not _is_open or not stall.is_minded or _get_guests() >= _get_wanted():
		return false
	var turn := _find_free(_turns, TURNS.size())
	if turn < 0:
		return false
	welcome(citizen)
	_turns[turn] = citizen
	citizen.go(_at(Vector3(TURNS[turn].x + stall.way_in, 0.0, OUT_IN_FRONT))).go(_at(TURNS[turn]))
	citizen.wait(crowd.random.randf_range(COOKING.x, COOKING.y), PersonManner.Posture.STAND, _get_yaw() + PI)
	citizen.then(func(who: Citizen) -> void:
		_turns.erase(turn)
		if not _give_place(who, false):
			_leave(who))
	return true


func _give_place(citizen: Citizen, at_once: bool) -> bool:
	var place := _find_free(_places, PLACES.size())
	if place < 0:
		return false
	_places[place] = citizen
	var where := PLACES_IN_AN_ARCADE[place] if stall.is_in_a_wall() else PLACES[place]
	var at := _at(where)
	if at_once:
		citizen.place_at(at, 0.0, crowd.get_now())
	else:
		citizen.go(_at(Vector3(where.x * 0.7, 0.0, 1.7))).go(at)
	citizen.then(_eat)
	var posture: PersonManner.Posture = PersonManner.Posture.STAND
	if stall.feeds():
		posture = PersonManner.Posture.SQUAT if crowd.random.randf() < SQUATS else POSTURES[crowd.random.randi() % POSTURES.size()]
	citizen.wait(crowd.random.randf_range(EATING.x, EATING.y) * (crowd.random.randf() if at_once else 1.0),
			posture, _get_yaw() + crowd.random.randf_range(-0.7, 0.7))
	citizen.then(func(_who: Citizen) -> void: _places.erase(place))
	return true


## Over a bowl one gets talking.
func _eat(citizen: Citizen) -> void:
	if crowd.random.randf() < TALKS:
		strike_up(citizen, crowd.get_now())


func _find_free(taken: Dictionary[int, Citizen], count: int) -> int:
	for i in count:
		if not taken.has(i) or taken[i].venue != self:
			return i
	return -1


func _leave(citizen: Citizen) -> void:
	for taken: Dictionary[int, Citizen] in [_turns, _places]:
		for i: int in taken.keys():
			if taken[i] == citizen:
				taken.erase(i)
	var here := stall.global_transform.affine_inverse() * citizen.get_position(crowd.get_now())
	if stall.is_in_a_wall():
		citizen.go(_at(Vector3(stall.way_in, 0.0, 1.5)))
		here.x = stall.way_in
	citizen.go(_at(Vector3(here.x, 0.0, OUT_IN_FRONT)))
	citizen.then(func(who: Citizen) -> void: _promenade.take_over(who))


func _at(inside: Vector3) -> Vector3:
	return crowd.put_on_floor(stall.global_transform * inside)


## The way one looks out over the counter.
func _get_yaw() -> float:
	return stall.global_rotation.y

# =============================================================================
# stall_crowd.gd — StallCrowd: who cooks at a stall, who waits, who eats.
#
# People turn off the way beside it, wait at the counter for their turn, take their bowl
# to one side and eat on their feet or on their heels. How many goes by the hour. The
# cook keeps behind the counter; whoever drives them off has the pots to himself.
#
# Below, where one pays with coupons, one sees here who has any. At night a thug who comes past
# may stay and lean among the others, and go after somebody who walks off alone (Brawl).
# =============================================================================
extends CrowdVenue
class_name StallCrowd

const COOK: NPCArchetypeData = preload("res://data/npc_archetypes/cook.tres")
const THUG: NPCArchetypeData = preload("res://data/npc_archetypes/thug.tres")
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
## Where one is served through a slit there are fewer.
const FULL_AT_A_SLIT: float = 0.4
const LEAVES_UNSEEN: float = 30.0
## One in so many who come past is hungry, while there is room.
const IS_HUNGRY: float = 0.3
const SQUATS: float = 0.25
const TALKS: float = 0.35
const POSTURES: Array[PersonManner.Posture] = [PersonManner.Posture.EAT, PersonManner.Posture.EAT, PersonManner.Posture.EAT, PersonManner.Posture.STAND]

## When that is, by the clock of the city, and how long one of them hangs about.
const NIGHT: Vector2 = Vector2(19.0, 5.0)
const LURKS: Vector2 = Vector2(90.0, 170.0)
## So often one stands there already.
const LURKS_ALREADY: float = 0.5
## How far off they pick somebody, and how near others may be to that one. The player counts as a friend.
const SEES_A_MARK: float = 12.5
const ALONE: float = 5.0
## Farther from the player a body may be taken back in the middle of it (CrowdSystem).
const IN_VIEW: float = 17.0

var stall: Stall

var _promenade: Promenade
var _cook: Citizen = null
## For as long as he is about whom nobody serves, see turn_away().
var _has_left: bool = false
## What has happened near by, once it is known here.
var _outbreak: Uproar.Outbreak = null
## What there is left of what he has done here before, and whether he has laid hands on the cook this time.
var _counter: Yesterday.Counter = Yesterday.Counter.OPEN
var _is_struck: bool = false
var _turns: Dictionary[int, Citizen] = {}
var _places: Dictionary[int, Citizen] = {}
var _is_open: bool = false
var _thief: Citizen = null
## Who has just walked off.
var _gone: Array[Citizen] = []


func _init(of_crowd: CrowdSystem, at: Stall, promenade: Promenade) -> void:
	super._init(of_crowd)
	stall = at
	_promenade = promenade
	_promenade.add_branch(_at(Vector3(stall.way_in, 0.0, OUT_IN_FRONT)), IS_HUNGRY, _come)
	_promenade.go_round(_at(Vector3(0.0, 0.0, 1.5)))


var _listen_again: float = 0.0


func look_after(now: float) -> void:
	if now >= _listen_again and is_serving() and _get_guests() >= 3:
		_listen_again = now + 6.0
		SoundSystems.play_at(&"counter", stall.global_position + Vector3.UP * 1.4)
	var counter := Yesterday.of(crowd.get_tree()).get_counter(stall.global_position) if stall.feeds() else Yesterday.Counter.OPEN
	## Nobody sees it change: when he comes by again it is so.
	var is_another := _is_open and counter != _counter and (Night.is_going_on() or not crowd.is_seen(stall.global_position)) \
			and crowd.is_far(stall.global_position, 0.0 if Night.is_going_on() else LEAVES_UNSEEN)
	if not _promenade.has_in_view(stall.global_position) or is_another:
		dismiss_all()
		_cook = null
		_has_left = false
		_thief = null
		_gone.clear()
		_is_open = false
		_outbreak = null
		stall.is_minded = false
		stall.close_unseen()
		return
	if not _is_open:
		_is_open = true
		_is_struck = false
		_counter = counter
		if stall.feeds():
			stall.hold_open(_counter)
		if _counter == Yesterday.Counter.SHUT:
			return
		_cook = crowd.make_somebody(COOK)
		welcome(_cook)
		_cook.place_at(_at(stall.get_cook_at()), _get_yaw(), now)
		while _get_guests() < _get_wanted():
			var guest := crowd.make_citizen(Promenade.get_mix(stall.global_position.y))
			welcome(guest)
			if not _give_place(guest, true):
				crowd.dismiss(guest)
				break
		if _is_time_for_thieves() and crowd.random.randf() < LURKS_ALREADY:
			var thief := crowd.make_somebody(THUG)
			welcome(thief)
			if not _lurk(thief, true):
				crowd.dismiss(thief)
	if _counter == Yesterday.Counter.SHUT:
		stall.is_minded = false
		return
	_mind_the_uproar(now)
	_mind_the_cook()
	## Whoever hides behind the counter minds nothing.
	var is_at_it := _is_at_the_pots(now)
	if _outbreak != null and is_at_it and _is_clear():
		_outbreak = null
		stall.open_again()
	stall.is_minded = is_at_it and _outbreak == null
	_rob(now)


## There is a cook behind it, and everything is as it always is.
func is_serving() -> bool:
	return _is_open and stall.is_minded and _outbreak == null and _counter == Yesterday.Counter.OPEN


func get_promenade() -> Promenade:
	return _promenade


## It is he who has struck the cook, and not somebody else.
func _mind_the_cook() -> void:
	if _is_struck or _cook == null or _cook.body == null or not _cook.body.is_knocked_down() or _cook.body.get_attacker() != null:
		return
	_is_struck = true
	Yesterday.of(crowd.get_tree()).note(Trace.Kind.COOK, stall.global_position)


## Everybody runs. Those the player has no body for go without one.
func _mind_the_uproar(now: float) -> void:
	var outbreak := crowd.uproar.find(stall.global_position, Uproar.SHUTS)
	if outbreak == null or outbreak == _outbreak or now > outbreak.shut:
		return
	_outbreak = outbreak
	var curtain := Uproar.CURTAIN[outbreak.stratum]
	var is_late := now - outbreak.began
	stall.be_left(maxf(curtain.x - is_late, 0.0), curtain.y - maxf(curtain.x, is_late))
	if _cook != null and _cook.venue == self and _cook.body == null:
		turn_away(_cook, outbreak.at, now)
	for guest: Citizen in people.duplicate():
		if guest != _cook and guest.body == null:
			turn_away(guest, outbreak.at, now)


func direct(citizen: Citizen, _now: float) -> void:
	if citizen == _cook:
		citizen.wait(crowd.random.randf_range(6.0, 20.0), citizen.pick_posture(), _get_yaw())
	else:
		_leave(citizen)


## The cook goes back round the end of the counter. Nobody else is hungry any more.
func find_way_back(citizen: Citizen, _now: float) -> void:
	if citizen != _cook:
		if _is_clear():
			_leave(citizen)
		else:
			_give_up_place(citizen)
			crowd.take_in_stray(citizen, crowd.get_now())
		return
	if not _is_clear():
		_has_left = true
		citizen.wait_until(_is_clear, PersonManner.Posture.STAND, _get_yaw() + PI)
		citizen.then(func(cook: Citizen) -> void: find_way_back(cook, crowd.get_now()))
		return
	_has_left = false
	## Nobody gets out of a room behind a counter, and so nobody has to get in.
	if stall.is_in_a_wall() or citizen.get_position(crowd.get_now()).distance_to(_at(stall.get_cook_at())) < 1.0:
		citizen.go(_at(stall.get_cook_at()))
		return
	var beside := Stall.SIZE.x * 0.5 + 0.55
	for at: Vector3 in [Vector3(beside, 0.0, 1.4), Vector3(beside, 0.0, Stall.COOK_AT.z), Stall.COOK_AT]:
		citizen.go(_at(at))


## The cook as well: round the end of the counter and out of his sight, or, where there is no way
## out, with the face to the wall. Nobody serves while he is there. The pots he can have.
func turn_away(citizen: Citizen, from: Vector3, now: float) -> float:
	if citizen != _cook:
		break_off(citizen, from, now)
		_leave(citizen)
		return TURNS_AGAIN
	if _has_left:
		return TURNS_AGAIN
	_has_left = true
	_cook.drop_plans(now)
	if stall.is_in_a_wall():
		_cook.wait_until(_is_clear, PersonManner.Posture.STAND, _get_yaw() + PI)
	else:
		var beside := Stall.SIZE.x * 0.5 + 0.55
		for at: Vector3 in [Vector3(beside, 0.0, Stall.COOK_AT.z), Vector3(beside + 1.6, 0.0, Stall.COOK_AT.z)]:
			_cook.go(_at(at))
		_cook.wait_until(_is_clear, PersonManner.Posture.STAND, _get_yaw() + PI)
	_cook.then(func(cook: Citizen) -> void:
		_has_left = false
		find_way_back(cook, crowd.get_now()))
	return TURNS_AGAIN


## From behind a counter in a wall there is no way out, and on a deck hardly any.
func hides(citizen: Citizen) -> bool:
	return citizen == _cook and (stall.is_in_a_wall() or stall.global_position.y > WorldSystems.STRATUM_DOGGERLAND_TOP)


func get_refuge(citizen: Citizen, _threat: Vector3) -> Vector3:
	return _at(stall.get_cook_at()) if hides(citizen) else Vector3.INF


func _is_clear() -> bool:
	return not crowd.hush.is_over(stall.global_position) and crowd.uproar.find(stall.global_position, Uproar.SHUTS) == null


func _is_at_the_pots(now: float) -> bool:
	if _has_left or _cook == null or _cook.venue != self or _cook.body != null and _cook.body.is_knocked_down():
		return false
	return _cook.get_position(now).distance_to(_at(stall.get_cook_at())) < 1.0


func _get_guests() -> int:
	return people.size() - (1 if _cook != null and _cook.venue == self else 0)


func _get_wanted() -> int:
	var full := FULL if not stall.is_in_a_wall() else FULL_IN_AN_ARCADE if stall.feeds() else FULL_WITHOUT_FOOD
	return roundi((PLACES.size() + TURNS.size()) * full * crowd.get_share(crowd.RHYTHM.meals) * (1.0 if _counter == Yesterday.Counter.OPEN else FULL_AT_A_SLIT))


## Somebody who came past smells it.
func _come(citizen: Citizen) -> bool:
	if _is_open and citizen.archetype == THUG and _thief == null and _is_time_for_thieves():
		return _lurk(citizen, false)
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
	_go_to_place(citizen, place, at_once)
	citizen.then(_eat)
	var posture: PersonManner.Posture = PersonManner.Posture.STAND
	if stall.feeds():
		posture = PersonManner.Posture.SQUAT if crowd.random.randf() < SQUATS else POSTURES[crowd.random.randi() % POSTURES.size()]
	citizen.wait(crowd.random.randf_range(EATING.x, EATING.y) * (crowd.random.randf() if at_once else 1.0),
			posture, _get_yaw() + crowd.random.randf_range(-0.7, 0.7))
	citizen.then(func(_who: Citizen) -> void: _places.erase(place))
	return true


func _go_to_place(citizen: Citizen, place: int, at_once: bool) -> void:
	_places[place] = citizen
	var where := PLACES_IN_AN_ARCADE[place] if stall.is_in_a_wall() else PLACES[place]
	if at_once:
		citizen.place_at(_at(where), 0.0, crowd.get_now())
	else:
		citizen.go(_at(Vector3(where.x * 0.7, 0.0, 1.7))).go(_at(where))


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
	if citizen == _thief:
		_thief = null
		if citizen.body != null:
			(citizen.body.get_node(^"IdleNPCController") as IdleNPCController).lies_in_wait = false
	elif _thief != null and citizen.archetype.worth_taking:
		_gone.append(citizen)
	_give_up_place(citizen)
	var here := stall.global_transform.affine_inverse() * citizen.get_position(crowd.get_now())
	if stall.is_in_a_wall():
		citizen.go(_at(Vector3(stall.way_in, 0.0, 1.5)))
		here.x = stall.way_in
	citizen.go(_at(Vector3(here.x, 0.0, OUT_IN_FRONT)))
	citizen.then(func(who: Citizen) -> void: _promenade.take_over(who))


func _give_up_place(citizen: Citizen) -> void:
	for taken: Dictionary[int, Citizen] in [_turns, _places]:
		for i: int in taken.keys():
			if taken[i] == citizen:
				taken.erase(i)


# -- When the wind has it (Gusts) --------------------------------------------

## Looks after it for a moment, and then there is nothing to stay for.
func lose_food(citizen: Citizen, dir: Vector3) -> void:
	citizen.drop_plans(crowd.get_now())
	citizen.wait(crowd.random.randf_range(1.2, 2.4), PersonManner.Posture.STAND, atan2(dir.x, dir.z))
	citizen.then(_leave)


func call_the_next() -> void:
	if stall.is_minded and _cook != null and _cook.body != null:
		crowd.say(Gusts.WORD, _cook.body)


# -- Who else looks on ------------------------------------------------------

func _is_time_for_thieves() -> bool:
	var hour := crowd.get_hour()
	return stall.global_position.y < WorldSystems.STRATUM_DOGGERLAND_TOP and (hour >= NIGHT.x or hour < NIGHT.y)


## With no bowl, and looking the other way.
func _lurk(thief: Citizen, at_once: bool) -> bool:
	var place := _find_free(_places, PLACES.size())
	if place < 0:
		return false
	welcome(thief)
	_thief = thief
	_go_to_place(thief, place, at_once)
	thief.wait(crowd.random.randf_range(LURKS.x, LURKS.y), PersonManner.Posture.READY, _get_yaw())
	return true


func _rob(now: float) -> void:
	_gone = _gone.filter(func(who: Citizen) -> bool: return not crowd.is_far(who.get_position(now), IN_VIEW * 2.0))
	if _thief == null or _thief.venue != self or _thief.body == null or _thief.body.is_knocked_down():
		return
	var controller := _thief.body.get_node(^"IdleNPCController") as IdleNPCController
	if controller.is_reacting():
		return
	controller.lies_in_wait = true
	if _prefers_him(_thief.body):
		controller.start_fight(crowd.player, Brawl.Reason.ROBBERY)
		return
	var mark := _find_mark(_thief.body)
	if mark != null:
		_gone.erase(mark)
		controller.start_fight(mark.body, Brawl.Reason.ROBBERY)


## He has stood there too long, and there is nothing left in him (NervesComponent).
func _prefers_him(thief: NPCBase) -> bool:
	var at := crowd.player.global_position
	return not crowd.is_far(thief.global_position, SEES_A_MARK) and absf(at.y - thief.global_position.y) < 1.5 \
			and (crowd.player.get_node(^"NervesComponent") as NervesComponent).is_spent() \
			and (crowd.get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir).may_rob()


## Somebody who has been here, on the way and with nobody beside them.
func _find_mark(thief: NPCBase) -> Citizen:
	if crowd.is_far(thief.global_position, IN_VIEW):
		return null
	var best: Citizen = null
	var nearest := SEES_A_MARK
	for citizen in _gone:
		if citizen.body == null or citizen.body.is_knocked_down() or citizen.body.get_pocket() == 0 or not citizen.is_walking():
			continue
		var at := citizen.body.global_position
		var distance := at.distance_to(thief.global_position)
		if distance < nearest and absf(at.y - thief.global_position.y) < 1.5 and crowd.player.global_position.distance_to(at) > ALONE \
				and not crowd.get_bodies_out().any(func(other: NPCBase) -> bool:
					return other != citizen.body and other != thief and other.global_position.distance_to(at) < ALONE * 0.5):
			best = citizen
			nearest = distance
	return best


func _at(inside: Vector3) -> Vector3:
	return crowd.put_on_floor(stall.global_transform * inside)


## The way one looks out over the counter.
func _get_yaw() -> float:
	return stall.global_rotation.y

# =============================================================================
# stop_crowd.gd — StopCrowd: the people at a dock.
#
# They come from the way beside it and wait, on the bench or on their feet. When a bus
# stands open they get in at the front while others get off behind and walk away.
# Whoever pays with a token gets in behind as well, after them (FareBox).
# =============================================================================
extends CrowdVenue
class_name StopCrowd

## At the dock: x from the back wall, z along it, the buses go to -Z.
const PLACES: Array[Vector3] = [
	Vector3(-0.5, 0.0, -1.75), Vector3(-1.05, 0.0, -1.5), Vector3(-0.5, 0.0, -0.95),
	Vector3(-1.1, 0.0, -0.6), Vector3(-1.1, 0.0, 1.8), Vector3(-0.7, 0.0, 2.75),
]
const FRONT: float = -1.55
const PATIENCE: Vector2 = Vector2(120.0, 320.0)
## One rider in so many gets off at a stop.
const GET_OFF: float = 0.3
## Between two people in one door, seconds.
const APART: float = 0.9
const FULL: int = 18
const TALKS: float = 0.45
## One in so many who come past waits there, while there is room.
const TAKES_THE_BUS: float = 0.4

var dock: Dock

var _promenade: Promenade
var _taken: Dictionary[int, Citizen] = {}
var _is_open: bool = false
## The bus that has been served already.
var _served: BusFlyer = null


func _init(of_crowd: CrowdSystem, at: Dock, promenade: Promenade) -> void:
	super._init(of_crowd)
	dock = at
	_promenade = promenade
	_promenade.add_branch(dock.get_approach()[0], TAKES_THE_BUS, _come)
	_promenade.go_round(dock.global_position)


func wants_more() -> bool:
	return _promenade.has_in_view(dock.global_position) and people.size() < roundi((PLACES.size() + dock.bench.places.size())
			* crowd.get_share(crowd.RHYTHM.travellers))


## Somebody who came past makes up their mind to wait here.
func _come(citizen: Citizen) -> bool:
	if not wants_more():
		return false
	for point in _get_way_in():
		citizen.go(crowd.put_on_floor(point))
	take_in(citizen)
	return true


func take_in(citizen: Citizen, at_once: bool = false) -> void:
	welcome(citizen)
	if crowd.random.randf() < 0.45:
		for place in dock.bench.places.size():
			if dock.bench.hold(place, citizen):
				var front := dock.bench.get_front(place)
				if not at_once:
					citizen.go(_get_front(front)).go(front)
				citizen.sit(dock.bench, place)
				return
	for i in PLACES.size():
		if not _taken.has(i) or _taken[i].venue != self:
			_taken[i] = citizen
			var at := dock.global_transform * PLACES[i]
			if at_once:
				citizen.place_at(at, 0.0, crowd.get_now())
			else:
				citizen.go(_get_front(at)).go(at)
			return
	_promenade.take_over(citizen)


func look_after(_now: float) -> void:
	if not _promenade.has_in_view(dock.global_position):
		dismiss_all()
		_is_open = false
		return
	if not _is_open:
		_is_open = true
		while wants_more():
			take_in(crowd.make_citizen(Promenade.get_mix(dock.global_position.y)), true)
	var bus := crowd.traffic.get_bus_at(dock)
	if bus == null:
		_served = null
	elif bus != _served:
		_served = bus
		_exchange(bus)


## Waiting, looking the way the bus will come from. Whoever has waited for too long
## walks.
func direct(citizen: Citizen, now: float) -> void:
	if citizen.along < 0.0:
		citizen.along = 0.0
		_leave(citizen)
		return
	if not citizen.is_seated() and crowd.random.randf() < TALKS and strike_up(citizen, now):
		return
	citizen.along = -1.0
	var road := dock.global_rotation.y - PI * 0.5
	citizen.wait(crowd.random.randf_range(PATIENCE.x, PATIENCE.y),
			citizen.pick_posture(), road + crowd.random.randf_range(-0.2, 0.9))


func find_way_back(citizen: Citizen, _now: float) -> void:
	_leave(citizen)


func _leave(citizen: Citizen) -> void:
	if citizen.is_seated():
		citizen.rise()
	citizen.go(_get_front(citizen.get_position(crowd.get_now())))
	_walk_off(citizen)


## From the floor of the dock back to the way.
func _walk_off(citizen: Citizen) -> void:
	var points := _get_way_in()
	points.reverse()
	for point in points:
		citizen.go(crowd.put_on_floor(point))
	citizen.then(func(who: Citizen) -> void: _promenade.take_over(who))


## From the way beside it, over the ditch where there is one.
func _get_way_in() -> PackedVector3Array:
	var approach := dock.get_approach()
	var crossing := StreetBed.find_crossing(approach[0], 9.0) if dock.is_on_ground else null
	if crossing == null:
		return approach
	var points := crossing.get_way_out()
	points.append_array(approach)
	return points


func _exchange(bus: BusFlyer) -> void:
	var ride := crowd.get_ride(bus.body as Carriage)
	if ride == null:
		return
	var room := ride.room as HoverBus
	var delay := 0.2
	for rider: Citizen in ride.people.duplicate():
		if crowd.random.randf() < GET_OFF:
			ride.let_out(rider, Vector3(HoverBus.HALF_WIDTH, 0.0, HoverBus.DOORS[1]), delay,
					func(who: Citizen) -> void:
						welcome(who)
						who.enter(null)
						_walk_off(who))
			delay += APART
	## At the front by eye. Behind, once the others are out, with a token.
	var next := PackedFloat32Array([0.8, delay + 0.8])
	for citizen: Citizen in people.duplicate():
		if ride.people.size() + _get_boarding(next, delay) >= FULL:
			break
		var door := 0 if citizen.archetype.pays_by_eye else 1
		_get_in(citizen, ride, room, door, next[door])
		next[door] += APART
	if maxf(next[0], next[1]) > 2.0:
		bus.hold(minf(maxf(delay + 6.0, maxf(next[0], next[1]) + 4.0), 17.0))


func _get_boarding(next: PackedFloat32Array, delay: float) -> int:
	return roundi((next[0] - 0.8 + next[1] - delay - 0.8) / APART)


func _get_in(citizen: Citizen, ride: Ride, room: HoverBus, by: int, delay: float) -> void:
	var door := Vector3(HoverBus.HALF_WIDTH, 0.0, HoverBus.DOORS[by])
	var outside := room.global_transform * (door + Vector3(0.75, 0.0, 0.0))
	outside.y = dock.global_position.y
	citizen.drop_plans(crowd.get_now())
	citizen.wait(delay)
	if citizen.is_seated():
		citizen.rise()
	citizen.go(_get_front(citizen.get_position(crowd.get_now())))
	citizen.go(outside).then(func(who: Citizen) -> void:
		if room.is_open:
			room.fares.let_in(by)
			ride.let_in(who, door)
		else:
			take_in(who))


## Out of the dock, on the kerb.
func _get_front(at: Vector3) -> Vector3:
	var inside := dock.global_transform.affine_inverse() * at
	return dock.global_transform * Vector3(FRONT, 0.0, inside.z)

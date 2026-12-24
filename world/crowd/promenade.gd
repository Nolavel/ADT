# =============================================================================
# promenade.gd — Promenade: the people on one walkway of a street.
#
# Only as much of it as one can see is peopled, a window that goes along with the
# player. Everybody keeps to the right, goes round shelters by the kerb, and walks
# on out of the window at the end of it.
# =============================================================================
extends CrowdVenue
class_name Promenade

const MIX: CrowdMix = preload("res://data/crowd/street_mix.tres")
## Metres of street to either side of the player that have people on them, and how
## far from the street that begins.
const WINDOW: float = 170.0
const IN_REACH: float = 230.0
## Metres of walkway for each person at the busiest hour.
const ROOM: float = 6.5
const NEWCOMERS_AT_ONCE: int = 4
## Farther than this nobody is missed, behind one's back and before one's eyes.
const UNNOTICED: float = 45.0
const BARELY_SEEN: float = 120.0
## Out of the middle of the walkway, to one's right.
const KEEP_RIGHT: float = 0.55
const STAGGER: float = 0.35
## In front of a shelter there is only half of the walkway, for either way.
const SHELTER_REACH: float = 4.4
const SHELTER_PASSAGE: float = 0.78
const SHELTER_RIGHT: float = 0.34
## One in so many who come to a stop waits there, while there is room.
const TAKES_THE_BUS: float = 0.4
## One in so many who come to a zebra crossing goes over to the other side.
const CROSSES: float = 0.14
## Seconds it takes, with some to spare, and how close to the kerb one waits.
const CROSSING_TIME: float = 4.0
const AT_THE_KERB: float = 0.45

var _street: StreetLine
## 1 for the walkway right of the street, -1 for the other.
var _side: int
var _is_open: bool = false
var _here: float = 0.0
## By place in StreetLine.stops: who waits at the shelters of this side.
var _stops: Array[StopCrowd] = []
## Somebody is wanted somewhere else: { along, take: Callable }.
var _turn_offs: Array[Dictionary] = []
var _crossings: PackedFloat32Array
## The other walkway of the street.
var opposite: Promenade


func _init(of_crowd: CrowdSystem, street: StreetLine, side: int) -> void:
	super._init(of_crowd)
	_street = street
	_side = side
	_crossings = street.get_crossings()


## From the middle of this walkway.
func get_distance(point: Vector3) -> float:
	var at := _street.place(_street.find(point), _side * (_street.road_half + _street.walk * 0.5))
	return at.origin.distance_to(point)


func is_open() -> bool:
	return _is_open


## Whether a place on this walkway lies in the window.
func has_in_view(at: Vector3) -> bool:
	return _is_open and absf(_get_ahead(_street.find(at))) < WINDOW


func add_stop(stop: StopCrowd) -> void:
	_stops.append(stop)


## Whoever comes by next leaves the pavement there.
func expect_turn_off(at: Vector3, take: Callable) -> void:
	if _turn_offs.size() < 4:
		_turn_offs.append({"along": _street.find(at), "take": take})


## Somebody steps onto the pavement, from a bus or from the metro.
func take_over(citizen: Citizen) -> void:
	welcome(citizen)
	citizen.along = _street.find(citizen.get_position(crowd.get_now()))
	citizen.way = 1 if crowd.random.randf() < 0.5 else -1
	citizen.aside = crowd.random.randf_range(-STAGGER, STAGGER)


func look_after(now: float) -> void:
	var was_here := _here
	_here = _street.find(crowd.player.global_position)
	if absf(_get_ahead(was_here)) > WINDOW * 0.5:
		_is_open = false
	if crowd.is_far(_street.get_point(_here), IN_REACH):
		dismiss_all()
		_turn_offs.clear()
		_is_open = false
		return
	for citizen: Citizen in people.duplicate():
		if absf(_get_ahead(citizen.along)) > WINDOW + 12.0:
			crowd.dismiss(citizen)
	var wanted := roundi(WINDOW * 2.0 / ROOM * crowd.get_share(crowd.RHYTHM.strollers))
	if not _is_open:
		_is_open = true
		for i in wanted - people.size():
			_add_person(crowd.random.randf_range(-WINDOW, WINDOW))
		for stop in _stops:
			while stop.wants_more():
				stop.take_in(crowd.make_citizen(PlatformCrowd.MIX), true)
	for i in mini(wanted - people.size(), NEWCOMERS_AT_ONCE):
		_add_person(WINDOW * _get_emptier_end())
	if people.size() > wanted:
		_send_somebody_home(now)


func direct(citizen: Citizen, _now: float) -> void:
	var step := crowd.random.randf_range(7.0, 10.0)
	for turn_off in _turn_offs:
		var ahead := _get_way_to(citizen, turn_off["along"])
		if ahead > 0.0 and ahead < step + 1.0:
			_turn_offs.erase(turn_off)
			(turn_off["take"] as Callable).call(citizen)
			return
	for crossing in _crossings:
		var ahead := _get_way_to(citizen, crossing)
		if ahead > 0.6 and ahead < step and crowd.random.randf() < CROSSES:
			_cross(citizen, crossing)
			return
	var stop := _get_shelter_ahead(citizen)
	if stop > 0.0 and stop < step + SHELTER_REACH and crowd.random.randf() < TAKES_THE_BUS:
		var here := _stops[_street.stops.find(_get_nearest_stop(citizen))]
		if here.wants_more():
			here.take_in(citizen)
			return
	if stop < step + SHELTER_REACH and stop > SHELTER_REACH:
		step = maxf(stop - SHELTER_REACH, 0.6)
	elif stop <= SHELTER_REACH and stop > -SHELTER_REACH + 0.6:
		## Past all of it before going back to the middle.
		step = stop + SHELTER_REACH
	citizen.along += citizen.way * step
	citizen.go(_place(citizen))


func find_way_back(citizen: Citizen, now: float) -> void:
	citizen.along = _street.find(citizen.get_position(now))
	citizen.way = 1 if crowd.random.randf() < 0.5 else -1
	direct(citizen, now)


func is_on_ground() -> bool:
	return true


## Signed metres from the middle of the window, the short way round.
func _get_ahead(along: float) -> float:
	if not _street.is_ring:
		return along - _here
	var length := _street.get_length()
	return fposmod(along - _here + length * 0.5, length) - length * 0.5


## It gets late, or a train has brought more than there is room for.
func _send_somebody_home(now: float) -> void:
	for citizen in people:
		var at := citizen.get_position(now)
		if citizen.body == null and crowd.is_far(at, UNNOTICED if not crowd.is_seen(at) else BARELY_SEEN):
			crowd.dismiss(citizen)
			return


## 1 for the end of the window ahead, -1 for the one behind.
func _get_emptier_end() -> float:
	var ahead := 0.0
	var behind := 0.0
	for citizen in people:
		ahead = maxf(ahead, _get_ahead(citizen.along))
		behind = minf(behind, _get_ahead(citizen.along))
	return 1.0 if ahead + behind + crowd.random.randf_range(-ROOM, ROOM) < 0.0 else -1.0


func _add_person(ahead: float) -> void:
	var citizen := crowd.make_citizen(MIX)
	welcome(citizen)
	citizen.way = 1 if crowd.random.randf() < 0.5 else -1
	if absf(ahead) >= WINDOW:
		citizen.way = -int(signf(ahead))
	citizen.aside = crowd.random.randf_range(-STAGGER, STAGGER)
	citizen.along = _here + ahead
	citizen.place_at(_place(citizen), 0.0, crowd.get_now())


func _place(citizen: Citizen) -> Vector3:
	var middle := _street.road_half + _street.walk * 0.5 + 0.1
	var aside := _side * middle + citizen.way * KEEP_RIGHT + citizen.aside
	if absf(_get_shelter_ahead(citizen)) <= SHELTER_REACH + 0.2:
		aside = _side * (_street.road_half + SHELTER_PASSAGE) + citizen.way * SHELTER_RIGHT
	return _street.place(citizen.along, aside, StreetBuilder.KERB).origin


## To the kerb, a look at the traffic, and over. Cars brake for whoever is on it.
func _cross(citizen: Citizen, crossing: float) -> void:
	var at := crossing + crowd.random.randf_range(-1.1, 1.1)
	var near := _side * (_street.road_half + AT_THE_KERB)
	var way_over := _street.place(at, 0.0).basis.x * -_side
	citizen.along = at
	citizen.go(_street.place(at, near, StreetBuilder.KERB).origin)
	citizen.wait_until(func() -> bool: return crowd.traffic.is_clear(_street, at, CROSSING_TIME),
			citizen.pick_posture(), atan2(way_over.x, way_over.z))
	citizen.then(func(who: Citizen) -> void: crowd.set_crossing(who, true))
	citizen.go(_street.place(at, -near, StreetBuilder.KERB).origin)
	citizen.then(func(who: Citizen) -> void:
		crowd.set_crossing(who, false)
		opposite.take_over(who))


## Metres to the nearest shelter, below zero when it lies behind.
func _get_shelter_ahead(citizen: Citizen) -> float:
	var stop := _get_nearest_stop(citizen)
	return _get_way_to(citizen, stop) if not is_nan(stop) else INF


func _get_nearest_stop(citizen: Citizen) -> float:
	var best := NAN
	for stop in _street.stops:
		if is_nan(best) or absf(_get_way_to(citizen, stop)) < absf(_get_way_to(citizen, best)):
			best = stop
	return best


## Metres until somebody passes a place along the street, below zero once they have.
func _get_way_to(citizen: Citizen, along: float) -> float:
	var ahead := along - citizen.along
	if _street.is_ring:
		var length := _street.get_length()
		ahead = fposmod(ahead + length * 0.5, length) - length * 0.5
	return ahead * citizen.way

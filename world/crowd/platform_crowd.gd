# =============================================================================
# platform_crowd.gd — PlatformCrowd: the people on the platform of the metro.
#
# They come up by the lift or the stairs, wait beside the doors, get in once the
# others are out, and those who got off walk to the way out or change to the other
# side.
# =============================================================================
extends CrowdVenue
class_name PlatformCrowd

const MIX: CrowdMix = preload("res://data/crowd/transit_mix.tres")
const MIX_HIGH: CrowdMix = preload("res://data/crowd/transit_high_mix.tres")
## Peopled while the player is nearer than this.
const IN_REACH: float = 260.0
const LEAVE_REACH: float = 320.0
## Aside of the middle, between the benches and those who wait.
const LANE: float = 1.72
## Points along a bent platform are no farther apart than this.
const STRIDE: float = 18.0
const GET_OFF: float = 0.34
const CHANGE: float = 0.3
const APART: float = 0.85
## Seconds after the doors open until the first one gets in.
const OTHERS_FIRST: float = 2.6
## People on one side at the busiest hour.
const CROWDED: int = 15
const TALKS: float = 0.5
## Of the seconds between two newcomers, at the busiest hour.
const NEWCOMER_EVERY: float = 5.0

var station: MetroStation
## Where one leaves the platform and comes from, or null: nobody comes on foot then.
var way_out: WayOut = null

var _is_open: bool = false
## { side, at, yaw, ahead } on the platform, or { side, seat, ahead }.
var _places: Array[Dictionary] = []
var _taken: Dictionary[int, Citizen] = {}
var _served: Array[MetroTrain] = []
var _next_newcomer: float = 0.0
var _mix: CrowdMix


func _init(of_crowd: CrowdSystem, at: MetroStation) -> void:
	super._init(of_crowd)
	station = at
	_mix = MIX_HIGH if station.global_position.y > WorldSystems.STRATUM_DOGGERLAND_TOP else MIX
	for side: int in [-1, 1]:
		for place in station.get_waiting_places(side):
			_places.append({"side": side, "at": place.origin, "yaw": place.basis.get_euler().y + PI, "ahead": -place.origin.z})
	for i in station.benches.places.size():
		var seat := station.benches.places[i]
		_places.append({"side": -1 if seat.origin.x < 0.0 else 1, "seat": i, "ahead": -seat.origin.z})


func look_after(now: float) -> void:
	if crowd.is_far(station.global_position, LEAVE_REACH if _is_open else IN_REACH):
		if _is_open:
			_is_open = false
			dismiss_all()
		return
	var wanted := roundi(CROWDED * crowd.get_share(crowd.RHYTHM.travellers))
	if not _is_open:
		_is_open = true
		_served.clear()
		for side: int in [-1, 1]:
			for i in wanted:
				_appear(side)
		crowd.inspection.consider(self)
	elif now > _next_newcomer and way_out != null:
		_next_newcomer = now + NEWCOMER_EVERY / maxf(crowd.get_share(crowd.RHYTHM.travellers), 0.1) \
				* crowd.random.randf_range(0.5, 1.5)
		if people.size() < wanted * 2:
			way_out.send_somebody_up()
	_serve_trains()


func has_point(point: Vector3) -> bool:
	var at := station.global_transform.affine_inverse() * point
	return absf(at.y) < 1.5 and absf(at.x) < MetroStation.HALF_WIDTH + 1.0 and absf(at.z) < MetroStation.HALF_LENGTH + 1.0


## Waits, looking at the track, or in talk with whoever waits beside them.
func direct(citizen: Citizen, now: float) -> void:
	if not citizen.is_seated() and crowd.random.randf() < TALKS and strike_up(citizen, now):
		return
	citizen.wait(crowd.random.randf_range(30.0, 120.0),
			citizen.pick_posture(), _get_yaw(citizen))


func find_way_back(citizen: Citizen, now: float) -> void:
	if citizen.frame is Carriage or citizen.get_position(now).y < station.global_position.y - 2.0:
		crowd.take_in_stray(citizen, now)
		return
	if citizen.frame != station:
		citizen.enter(station)
	go_and_wait(citizen, citizen.way)


func get_refuge(citizen: Citizen, threat: Vector3) -> Vector3:
	var at := station.global_transform.affine_inverse() * threat
	var here := citizen.get_place(crowd.get_now())
	var end := MetroStation.HALF_LENGTH - 2.0
	return station.global_transform * station.get_place(
			signf(here.x) * LANE, end if at.z > 0.0 else -_get_near_end()).origin


## Somebody is on the platform, from a train or up the stairs, and waits for a train
## on that side.
func go_and_wait(citizen: Citizen, side: int) -> void:
	if citizen.venue != self:
		welcome(citizen)
	citizen.way = side
	var here := station.global_transform.affine_inverse() * citizen.get_position(crowd.get_now())
	if station.gates != null and here.z > MetroStation.GATES_AT:
		station.gates.lead_through(citizen, true)
		citizen.then(func(who: Citizen) -> void: go_and_wait(who, side))
		return
	var place := _find_place(side, -here.z)
	if place < 0:
		leave(citizen)
		return
	_taken[place] = citizen
	var spot := _places[place]
	walk_along(citizen, here, spot["ahead"], side)
	if spot.has("seat"):
		station.benches.hold(spot["seat"], citizen)
		citizen.go(station.global_transform.affine_inverse() * station.benches.get_front(spot["seat"]))
		citizen.sit(station.benches, spot["seat"])
	else:
		citizen.go(spot["at"])


## Up the stairs or out of a lift, for a train on either side.
func enter_from(citizen: Citizen) -> void:
	citizen.enter(station)
	welcome(citizen)
	citizen.then(func(who: Citizen) -> void: go_and_wait(who, 1 if crowd.random.randf() < 0.5 else -1))


## Off the train, on the platform beside its door.
func arrive(citizen: Citizen) -> void:
	citizen.enter(station)
	welcome(citizen)
	citizen.then(func(who: Citizen) -> void:
		var here := who.get_place(crowd.get_now())
		var side := 1 if here.x > 0.0 else -1
		if way_out == null or crowd.random.randf() < CHANGE:
			go_and_wait(who, -side)
		else:
			who.way = side
			leave(who))


func leave(citizen: Citizen) -> void:
	_give_up_place(citizen)
	if way_out == null:
		citizen.wait(60.0)
		return
	var here := citizen.get_place(crowd.get_now())
	if station.gates == null or here.z < MetroStation.GATES_AT:
		walk_along(citizen, here, -_get_near_end(), 1 if here.x > 0.0 else -1)
		if station.gates != null:
			station.gates.lead_through(citizen, false)
	citizen.then(func(who: Citizen) -> void: way_out.take_down(who))


## How far one can go towards the way out before something is in the way.
func _get_near_end() -> float:
	return MetroStation.HALF_LENGTH - 1.6 if station.gates == null else MetroStation.GATES_AT - 1.5


## Along the lane of a side, round the bend of the platform.
func walk_along(citizen: Citizen, from: Vector3, to_ahead: float, side: int) -> void:
	var ahead := -from.z
	var lane := side * (LANE + crowd.random.randf_range(-0.25, 0.25))
	if signf(from.x) != signf(lane) and absf(from.x) > 0.6:
		## Across the middle, where neither a bench nor a column stands.
		ahead = _get_gap(ahead)
		citizen.go(station.get_place(signf(from.x) * LANE, ahead).origin)
	citizen.go(station.get_place(lane, ahead).origin)
	while absf(to_ahead - ahead) > STRIDE:
		ahead += signf(to_ahead - ahead) * STRIDE
		citizen.go(station.get_place(lane, ahead).origin)
	citizen.go(station.get_place(lane, to_ahead).origin)


## The nearest way across: in the stretch of every car the furniture leaves four.
func _get_gap(ahead: float) -> float:
	var best := ahead
	var nearest := INF
	for car in MetroTrain.CARS:
		for z: float in [-8.0, -1.7, 1.7, 8.0]:
			var gap := (0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING - z
			if absf(gap - ahead) < nearest:
				nearest = absf(gap - ahead)
				best = gap
	return best


func _get_yaw(citizen: Citizen) -> float:
	for i: int in _taken:
		if _taken[i] == citizen and _places[i].has("yaw"):
			return _places[i]["yaw"] + crowd.random.randf_range(-0.5, 0.5)
	return NAN


func _find_place(side: int, near: float = NAN) -> int:
	var best := -1
	var nearest := INF
	for i in _places.size():
		var spot := _places[i]
		if spot["side"] != side or _taken.has(i) and _taken[i].venue == self:
			continue
		if spot.has("seat") and not station.benches.is_free(spot["seat"]):
			continue
		var away := crowd.random.randf() * 50.0
		if not is_nan(near):
			away += absf(spot["ahead"] - near) * 0.5
		if spot.has("seat"):
			away += 14.0
		if away < nearest:
			nearest = away
			best = i
	return best


func _give_up_place(citizen: Citizen) -> void:
	for i: int in _taken.keys():
		if _taken[i] == citizen:
			_taken.erase(i)
			if _places[i].has("seat"):
				station.benches.let_go(_places[i]["seat"], citizen)


## Has been waiting there for a while when the player comes near.
func _appear(side: int) -> void:
	var place := _find_place(side)
	if place < 0:
		return
	var citizen := crowd.make_citizen(_mix)
	welcome(citizen)
	citizen.frame = station
	citizen.way = side
	_taken[place] = citizen
	if _places[place].has("seat"):
		citizen.sit(station.benches, _places[place]["seat"])
	else:
		citizen.place_at(_places[place]["at"], _places[place]["yaw"], crowd.get_now())


# -- Trains ---------------------------------------------------------------

func _serve_trains() -> void:
	for train in crowd.metro.get_open_trains():
		var is_here: bool = train.phase == MetroTrain.Phase.OPEN and train.get_stop()["station"] == station
		if is_here and not _served.has(train):
			_served.append(train)
			_exchange(train)
		elif not is_here and train.phase == MetroTrain.Phase.RUNNING:
			_served.erase(train)


func _exchange(train: MetroTrain) -> void:
	var side := train.get_platform_side()
	## A train that has turned round here has been to its last stop.
	var is_last: bool = train.run.next != null and train.run.stops[0]["station"] == station
	## By door: how many get off there, and how many get in.
	var off: Dictionary[Vector2i, int] = {}
	for i in train.cars.size():
		var ride := crowd.get_ride(train.cars[i])
		if ride == null:
			continue
		for rider: Citizen in ride.people.duplicate():
			if not is_last and crowd.random.randf() > GET_OFF:
				continue
			var door := _get_nearest_door(rider.get_place(crowd.get_now()).z)
			var key := Vector2i(i, door)
			off[key] = off.get(key, 0) + 1
			ride.let_out(rider, Vector3(train.get_door_side(i) * MetroCar.HALF_WIDTH, 0.0, MetroCar.DOORS[door]),
					0.1 + APART * (off[key] - 1), arrive)
	var onto: Dictionary[Vector2i, int] = {}
	var longest := 0.0
	for citizen: Citizen in people.duplicate():
		if citizen.way != side or not _is_waiting(citizen):
			continue
		var best := Vector2i(-1, -1)
		var nearest := INF
		for i in train.cars.size():
			for door in MetroCar.DOORS.size():
				var away: float = citizen.get_place(crowd.get_now()).distance_to(get_outside(train, i, door)) \
						+ 1.5 * onto.get(Vector2i(i, door), 0)
				if away < nearest:
					nearest = away
					best = Vector2i(i, door)
		var ride := crowd.get_ride(train.cars[best.x])
		if ride == null or not ride.has_room():
			continue
		var delay: float = OTHERS_FIRST + APART * (onto.get(best, 0) + off.get(best, 0))
		onto[best] = onto.get(best, 0) + 1
		longest = maxf(longest, delay + nearest / citizen.pace)
		_get_in(citizen, ride, train, best, delay)
	train.hold(minf(longest + 2.0, 22.0))


func _is_waiting(citizen: Citizen) -> bool:
	return _taken.values().has(citizen) and not citizen.is_walking()


func _get_in(citizen: Citizen, ride: Ride, train: MetroTrain, where: Vector2i, delay: float) -> void:
	var door := Vector3(train.get_door_side(where.x) * MetroCar.HALF_WIDTH, 0.0, MetroCar.DOORS[where.y])
	var side := citizen.way
	citizen.drop_plans(crowd.get_now())
	citizen.wait(delay, PersonManner.Posture.STAND, _get_yaw(citizen))
	if citizen.is_seated():
		citizen.rise()
	citizen.then(_give_up_place)
	citizen.go(get_outside(train, where.x, where.y)).then(func(who: Citizen) -> void:
		if ride.room.is_open:
			ride.let_in(who, door)
		else:
			go_and_wait(who, side))


## In front of a door of a standing train, in the terms of the platform.
func get_outside(train: MetroTrain, car: int, door: int) -> Vector3:
	return station.global_transform.affine_inverse() * train.cars[car].global_transform * Vector3(
			train.get_door_side(car) * (MetroCar.HALF_WIDTH + 0.95), 0.0, MetroCar.DOORS[door])


func _get_nearest_door(z: float) -> int:
	var best := 0
	for i in MetroCar.DOORS.size():
		if absf(MetroCar.DOORS[i] - z) < absf(MetroCar.DOORS[best] - z):
			best = i
	return best

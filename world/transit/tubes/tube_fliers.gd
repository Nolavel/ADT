# =============================================================================
# tube_fliers.gd — TubeFliers: everybody else in the tubes.
#
# At every stop somebody wants to get in now and then, to one stop or another, rather to a
# near one. They all go by the same table (TubeWay), so it is known at once when they come
# to the beginning of every piece on their way: whoever would be there too close to somebody
# else waits a moment or stays where they are. So nobody ever runs into anybody, however the
# tubes flow together. Only the player comes when it pleases them, and those next to them
# make room.
#
# Only the network of the stratum the player is in has people in it. When they come to
# another one it is filled as if all had been on their way for minutes. At a stop near the
# player nobody comes out of thin air: there somebody has to step under the bell, and whoever
# flies out of the mouth lands and walks off (TubeCrowd).
#
# People in there are pictures (FigureRow), laid down with the tube.
# =============================================================================
extends Node3D
class_name TubeFliers

const MIX: CrowdMix = preload("res://data/crowd/transit_mix.tres")
const MIX_HIGH: CrowdMix = preload("res://data/crowd/transit_high_mix.tres")
## Somebody wants to get in at a stop, once in so many seconds at the busiest hour. Where
## there are fewer stops than that they come more often, up to twice as often, so that it is
## not lonely in there.
const COMES_EVERY: float = 2.4
const MANY_STOPS: float = 13.0
## Nobody follows anybody closer than that, and nobody waits longer than that for a gap.
const APART: float = 1.4
const WAITS: float = 3.0
## Whoever is that much farther away is half as likely to be where one goes, seconds.
const RATHER_NEAR: float = 40.0
## Farther off than this nobody is made out in the glass, metres.
const SEEN: float = 340.0
## Before and behind the player nobody is nearer than this, seconds, and how fast they make
## room, a part of a second in a second.
const ROOM: float = 0.65
const MAKES_ROOM: float = 0.5
const FILLED_EVERY: int = 15
## Trips that are worked out in one go, when a network fills up.
const AT_ONCE: int = 14
## From the mouth to the deck, seconds.
const LEAPS: float = 0.48
const SWAYS: float = 0.8


## From one stop to another: which pieces, when each begins after getting in, and how long
## all of it takes.
class Trip:
	var from: int
	var to: int
	var pieces := PackedInt32Array()
	var begins := PackedFloat32Array()
	var seconds: float = 0.0


class Flier:
	var citizen: Citizen = null
	var trip: Trip
	## When they get in, and how much later they are than that by now.
	var starts: float
	var late: float = 0.0
	var leg: int = 0
	var row: FigureRow = null
	var is_near: bool = false
	## Nobody got in, or not yet.
	var is_empty: bool = false
	var is_promised: bool = false

	func get_start() -> float:
		return starts + late


## Seconds on the clock of the tubes.
var clock: float = 0.0
## Who takes in those who come out of the mouth of a stop, or null.
var greeters: Array[TubeCrowd] = []

var _system: TubeSystem
var _crowd: CrowdSystem = null
var _near: Figures
var _far: Figures
var _random := RandomNumberGenerator.new()
## Whose network has people in it, its stops, and when the next one wants to get in there.
var _level: int = -1
var _stops := PackedInt32Array()
var _next_comes: Dictionary[int, float] = {}
var _is_filling: bool = false
## By where from: every other stop there is a way to.
var _trips: Dictionary[int, Array] = {}
## By piece: when somebody comes to its beginning, in their order.
var _taken: Dictionary[int, PackedFloat64Array] = {}
var _fliers: Array[Flier] = []
## Those one might see, and where every piece lies.
var _in_sight: Array[Flier] = []
var _reaches: Array[AABB] = []


func _init(system: TubeSystem) -> void:
	name = "TubeFliers"
	_system = system
	greeters.resize(TubeSystem.plan.titles.size())


func serve(crowd: CrowdSystem) -> void:
	_crowd = crowd
	_random.randomize()
	_near = Figures.new(HoverFleet.WHOLE_MAP, 0.0)
	_far = Figures.new(HoverFleet.WHOLE_MAP, 0.0, true)
	_far.name = "FarFigures"
	add_child(_near)
	add_child(_far)
	for points in TubeSystem.plan.pieces:
		var reach := AABB(points[0], Vector3.ZERO)
		for point in points:
			reach = reach.expand(point)
		_reaches.append(reach.grow(SEEN))
	_look_where_the_player_is()
	while _is_filling:
		_fill()


# -- Who is on the way ---------------------------------------------------------------

func _look_where_the_player_is() -> void:
	var level := 0
	for i in WorldSystems.DECK_LEVELS.size():
		var height := _crowd.player.global_position.y
		if absf(WorldSystems.DECK_LEVELS[i] - height) < absf(WorldSystems.DECK_LEVELS[level] - height):
			level = i
	if level != _level:
		_wake(level)


## They have been flying all along.
func _wake(level: int) -> void:
	const LONG_AGO: float = 110.0
	for flier in _fliers:
		_hide(flier)
	_fliers.clear()
	_in_sight.clear()
	_taken.clear()
	_next_comes.clear()
	_level = level
	_stops.clear()
	for line in TubeSystem.plan.lines.size():
		if TubeSystem.plan.levels[line] == level:
			_stops.append_array(TubeSystem.plan.stops[line])
	for stop in _stops:
		_next_comes[stop] = clock - LONG_AGO + _random.randf() * COMES_EVERY
	_is_filling = true


## Those who will want to get in soon.
func _fill() -> void:
	const AHEAD: float = 8.0
	for i in AT_ONCE:
		var first := -1
		for stop in _stops:
			if first < 0 or _next_comes[stop] < _next_comes[first]:
				first = stop
		if first < 0 or _next_comes[first] > clock + AHEAD:
			_is_filling = false
			return
		var share := maxf(_crowd.get_share(CrowdSystem.RHYTHM.travellers), 0.02)
		_send(first, _next_comes[first])
		_next_comes[first] += COMES_EVERY * clampf(_stops.size() / MANY_STOPS, 0.5, 1.0) / share \
				* _random.randf_range(0.4, 1.6)


func _send(from: int, at: float) -> void:
	var trip := _pick_trip(from)
	if trip == null:
		return
	var starts := _find_gap(trip, at)
	if is_nan(starts):
		return
	for i in trip.pieces.size():
		var taken: PackedFloat64Array = _taken.get(trip.pieces[i], PackedFloat64Array())
		## Nobody who comes later will ask about those.
		var gone := taken.bsearch(minf(clock, at) - APART)
		if gone > 8:
			taken = taken.slice(gone)
		var there := starts + trip.begins[i]
		taken.insert(taken.bsearch(there), there)
		_taken[trip.pieces[i]] = taken
	var flier := Flier.new()
	flier.trip = trip
	flier.starts = starts
	flier.citizen = Citizen.new((MIX if _level == 0 else MIX_HIGH).pick(_random), _random.randi())
	## Whoever is on the way already got in where nobody was looking.
	flier.is_empty = clock < starts
	if clock < starts + trip.seconds:
		_fliers.append(flier)


## When they can go, so that nobody is too close to them anywhere, or NAN.
func _find_gap(trip: Trip, at: float) -> float:
	var starts := at
	var is_free := false
	while not is_free:
		if starts > at + WAITS:
			return NAN
		is_free = true
		for i in trip.pieces.size():
			var taken: PackedFloat64Array = _taken.get(trip.pieces[i], PackedFloat64Array())
			var there := starts + trip.begins[i]
			var before := taken.bsearch(there - APART, false)
			if before < taken.size() and taken[before] < there + APART:
				starts += taken[before] + APART - there + 0.001
				is_free = false
				break
	return starts


func _pick_trip(from: int) -> Trip:
	if not _trips.has(from):
		_trips[from] = _find_trips(from)
	var sum := 0.0
	for trip: Trip in _trips[from]:
		sum += pow(0.5, trip.seconds / RATHER_NEAR)
	var left := _random.randf() * sum
	for trip: Trip in _trips[from]:
		left -= pow(0.5, trip.seconds / RATHER_NEAR)
		if left <= 0.0:
			return trip
	return null


## The quickest way from one stop to every other.
func _find_trips(from: int) -> Array[Trip]:
	var plan := TubeSystem.plan
	var begins: Dictionary[int, float] = {plan.ways_in[from]: 0.0}
	var came: Dictionary[int, int] = {}
	var open: Array[int] = [plan.ways_in[from]]
	while not open.is_empty():
		var here := open[0]
		for piece in open:
			if begins[piece] < begins[here]:
				here = piece
		open.erase(here)
		var ends := begins[here] + _system.ways[here].seconds
		for next in plan.next[here]:
			if ends < begins.get(next, INF):
				begins[next] = ends
				came[next] = here
				if not open.has(next):
					open.append(next)
	var trips: Array[Trip] = []
	for to in _stops:
		var piece := plan.ways_out[to]
		if to == from or not begins.has(piece):
			continue
		var trip := Trip.new()
		trip.from = from
		trip.to = to
		trip.seconds = begins[piece] + _system.ways[piece].seconds
		trip.pieces.append(piece)
		while came.has(piece):
			piece = came[piece]
			trip.pieces.append(piece)
		trip.pieces.reverse()
		for leg in trip.pieces:
			trip.begins.append(begins[leg])
		trips.append(trip)
	return trips


## The next one somebody can be who steps under a bell in that many seconds, or null.
func promise(stop: int, after: float, within: float) -> Flier:
	for flier in _fliers:
		var left := flier.get_start() - clock
		if flier.trip.from == stop and flier.is_empty and not flier.is_promised and left > after and left < after + within:
			flier.is_promised = true
			return flier
	return null


## Somebody is under the bell and their time has come.
func take(flier: Flier, citizen: Citizen) -> void:
	flier.citizen = citizen
	flier.late = clock - flier.starts
	flier.is_empty = false
	SoundSystems.play_at(&"tube_takes", _system.bells[flier.trip.from].global_position + Vector3.UP * 2.5)


# -- Where they are -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _crowd == null:
		return
	clock += delta
	var is_time := Engine.get_physics_frames() % FILLED_EVERY == 0
	if is_time:
		_look_where_the_player_is()
	if is_time or _is_filling:
		_fill()
	if is_time:
		_look_who_is_in_sight()
	_make_room(delta)
	for flier in _in_sight:
		if not flier.is_empty and clock - flier.get_start() > flier.trip.seconds + LEAPS:
			_land(flier)


## Nobody looks after the others: where they are now is known when somebody asks. Whoever
## should have got in by now has, unless the player would have seen it.
func _look_who_is_in_sight() -> void:
	const SOON: float = 1.0
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else _crowd.player.global_position
	var is_by: Dictionary[int, bool] = {}
	_in_sight.clear()
	var left: Array[Flier] = []
	for flier in _fliers:
		var trip := flier.trip
		var after := clock - flier.get_start()
		if after > trip.seconds + LEAPS + 0.5:
			_hide(flier)
			continue
		if flier.is_empty and not flier.is_promised and after > 0.0:
			if _is_watched(trip.from):
				continue
			flier.is_empty = false
		left.append(flier)
		_find_leg(flier, after)
		var is_there := false
		for leg in range(flier.leg, trip.pieces.size()):
			if trip.begins[leg] > after + SOON and leg > flier.leg:
				break
			var piece := trip.pieces[leg]
			if not is_by.has(piece):
				is_by[piece] = _reaches[piece].has_point(eye)
			is_there = is_there or is_by[piece]
		if is_there:
			_in_sight.append(flier)
		else:
			_hide(flier)
	_fliers = left


func _find_leg(flier: Flier, after: float) -> void:
	var begins := flier.trip.begins
	while flier.leg < begins.size() - 1 and after >= begins[flier.leg + 1]:
		flier.leg += 1
	while flier.leg > 0 and after < begins[flier.leg]:
		flier.leg -= 1


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _crowd == null or camera == null:
		return
	var eye := camera.global_position
	var now := clock - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	for flier in _in_sight:
		if flier.is_empty:
			continue
		var trip := flier.trip
		var after := now - flier.get_start()
		if after < 0.0 or after > trip.seconds and greeters[trip.to] == null:
			_hide(flier)
			continue
		_find_leg(flier, after)
		var way := _system.ways[trip.pieces[flier.leg]]
		var at := way.get_at(after - trip.begins[flier.leg])
		var away := way.get_point(at).distance_to(eye)
		if away > SEEN:
			_hide(flier)
			continue
		_show(flier, away < Figures.FAR)
		var place := way.get_place(at)
		var lies := _lay(place, way.get_sway(at) * pow(way.get_speed(at), 2.0), flier.citizen.who)
		if after > trip.seconds:
			lies = _leap(flier, place, after - trip.seconds)
		elif flier.leg == 0:
			lies = _pick_up(flier, lies, after)
		flier.row.put(flier.citizen.slot, lies, _get_move(flier, after),
				fposmod(flier.citizen.who * 0.37, 1.0), Vector2.ZERO, 0.0)


## Head first and face down.
func _lay(place: Transform3D, press: float, who: int) -> Transform3D:
	var ahead := -place.basis.z
	var up := place.basis.y.rotated(ahead, clampf(atan(press / TubeFlight.WEIGHT), -SWAYS, SWAYS) + sin(who) * 0.25)
	return Transform3D(Basis(up.cross(ahead), ahead, -up), place.origin - ahead * TubeFlight.MIDDLE)


## From standing under the bell.
func _pick_up(flier: Flier, lies: Transform3D, after: float) -> Transform3D:
	var part := smoothstep(0.0, TubeFlight.PICKS_UP, after)
	if part >= 1.0:
		return lies
	var stands := Transform3D(Basis(Vector3.UP, _system.bells[flier.trip.from].global_rotation.y + PI), lies.origin)
	stands.origin.y = maxf(stands.origin.y, _system.bells[flier.trip.from].global_position.y)
	return stands.interpolate_with(lies, part)


## Out of the mouth and onto their feet: they do that every day.
func _leap(flier: Flier, mouth: Transform3D, after: float) -> Transform3D:
	var ahead := _get_way_off(flier, mouth)
	var middle := mouth.origin + ahead * (TubeFlight.CLEAR + TubePlan.LAST_SPEED * after) \
			+ Vector3.UP * (TubeFlight.UP_AND_OUT * after - TubeFlight.WEIGHT * 0.5 * after * after)
	var body := ahead.slerp(Vector3.UP, smoothstep(0.0, 0.36, after))
	var side := Vector3.UP.cross(ahead)
	return Transform3D(Basis(side, body, side.cross(body)), middle - body * TubeFlight.MIDDLE)


## Straight on, or past the player who stands there.
func _get_way_off(flier: Flier, mouth: Transform3D) -> Vector3:
	const WIDTH: float = 1.6
	var ahead := Vector3(-mouth.basis.z.x, 0.0, -mouth.basis.z.z).normalized()
	var to := _crowd.player.global_position - mouth.origin
	var aside := to.dot(mouth.basis.x)
	if absf(to.y) > 4.0 or to.dot(ahead) < 0.0 or to.dot(ahead) > 9.0 or absf(aside) > WIDTH:
		return ahead
	return ahead.rotated(Vector3.UP, 0.3 if aside > 0.0 or aside == 0.0 and flier.citizen.who % 2 == 0 else -0.3)


func _land(flier: Flier) -> void:
	_hide(flier)
	flier.is_empty = true
	flier.is_promised = true
	var greeter := greeters[flier.trip.to]
	if greeter == null or not _is_watched(flier.trip.to):
		return
	var way := _system.ways[flier.trip.pieces[-1]]
	SoundSystems.play_at(&"tube_throws", way.points[-1])
	var stands := _leap(flier, way.get_place(way.length), LEAPS)
	greeter.take_in(flier.citizen, Vector3(stands.origin.x, way.points[-1].y - TubeBuilder.MOUTH, stands.origin.z),
			atan2(stands.basis.z.x, stands.basis.z.z))


## Whether somebody who appears at that stop or vanishes there would be noticed.
func _is_watched(stop: int) -> bool:
	return greeters[stop] != null and not _crowd.is_far(_system.bells[stop].global_position, TubeCrowd.NEAR)


## The player goes when it pleases them: those next to them move up or fall back.
func _make_room(delta: float) -> void:
	const LOOKS_AHEAD: int = 4
	var flight := _system.flight
	if flight.phase != TubeFlight.Phase.FLYING:
		return
	var mine := flight.get_times(clock)
	for flier in _in_sight:
		var trip := flier.trip
		for leg in range(flier.leg, mini(flier.leg + LOOKS_AHEAD, trip.pieces.size())):
			if not mine.has(trip.pieces[leg]):
				continue
			var gap := flier.get_start() + trip.begins[leg] - mine[trip.pieces[leg]]
			if absf(gap) < ROOM:
				flier.late += (1.0 if gap >= 0.0 else -1.0) * MAKES_ROOM * delta
			break


func _get_move(flier: Flier, after: float) -> StringName:
	var citizen := flier.citizen
	if after > flier.trip.seconds:
		return &"run_fast"
	return citizen.archetype.manner.get_move(PersonManner.Posture.STAND, citizen.who)


func _show(flier: Flier, is_near: bool) -> void:
	if flier.row != null and flier.is_near == is_near:
		return
	_hide(flier)
	flier.is_near = is_near
	flier.row = (_near if is_near else _far).get_row(flier.citizen.look)
	flier.row.take(flier.citizen, flier.citizen.dye)


func _hide(flier: Flier) -> void:
	if flier.row != null:
		flier.row.give_back(flier.citizen)
	flier.row = null

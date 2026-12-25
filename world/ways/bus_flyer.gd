# =============================================================================
# bus_flyer.gd — BusFlyer: a Flyer that serves the docks of its lane.
#
# Leaves the lane to the side, glides down, opens, waits, holds the doors for whoever
# stands in them, rises straight up and is off. Whether anybody sees it or not: the
# board at the next dock counts on it.
# =============================================================================
extends Flyer
class_name BusFlyer

enum Phase { FLYING, OPENING, OPEN, CLOSING, RISING }

const DOOR_TIME: float = 1.1
const DWELL: float = 9.0
const PATIENCE: float = 10.0
const BRAKING: float = 1.4
## Metres of way for every metre down, and before that over to the side.
const GLIDE: float = 2.2
const OVER: float = 42.0
## Up again, metres a second, and back into the lane within that many metres.
const CLIMB: float = 5.0
const BACK: float = 17.0

var phase: Phase = Phase.FLYING
## 0 shut, 1 open.
var doors: float = 0.0
## { at, dock, shift, drop }, by place in the lane.
var stops: Array[Dictionary] = []

## Somebody flies it by hand: the doors do what they are told.
var wants_doors: bool = false

var _next: int = 0
var _wait: float = 0.0
var _held: float = 0.0
## Where it set out from: how far beside its lane and below it, where along, turned how.
var _from: Vector3 = Vector3.ZERO
var _turned: Basis = Basis.IDENTITY
## 0 down there, 1 up in the lane.
var _risen: float = 1.0


func start(from: float) -> void:
	at = from
	phase = Phase.FLYING if doors <= 0.0 else Phase.CLOSING
	_from = Vector3.ZERO
	_risen = 1.0
	_find_next()


## Back to its lane from wherever somebody has left it: straight up, or down, and over.
func set_out(on: AirLane, from: Transform3D) -> void:
	lane = on
	at = lane.get_at(lane.airway.find(from.origin))
	var there := lane.place(at).affine_inverse() * from
	at = fposmod(at - there.origin.z, lane.length)
	there = lane.place(at).affine_inverse() * from
	_from = Vector3(there.origin.x, -there.origin.y, at)
	_turned = there.basis.orthonormalized()
	shift = _from.x
	drop = _from.y
	speed = 0.0
	_risen = 0.0
	phase = Phase.CLOSING
	lane.add(self)


## By hand, one way or the other. Whoever is in the doorway has a while to get out of
## it, as with any other driver.
func move_doors(delta: float, is_doorway_taken: bool) -> void:
	if wants_doors or doors <= 0.0:
		_held = 0.0
	if wants_doors or is_doorway_taken and doors > 0.0 and _held < PATIENCE:
		doors = minf(doors + delta / DOOR_TIME, 1.0)
		_held += delta
	else:
		doors = maxf(doors - delta / DOOR_TIME, 0.0)


## People are still getting in or out: not off before that many seconds.
func hold(seconds: float) -> void:
	_wait = maxf(_wait, seconds)


func get_stop() -> Dictionary:
	return stops[_next]


## It stands at a dock.
func is_docked() -> bool:
	return phase != Phase.FLYING and phase != Phase.RISING and is_equal_approx(at, float(get_stop()["at"]))


func tick(delta: float, leader: Flyer) -> void:
	match phase:
		Phase.FLYING:
			_approach(delta, leader)
		Phase.OPENING:
			doors = minf(doors + delta / DOOR_TIME, 1.0)
			if doors >= 1.0:
				phase = Phase.OPEN
		Phase.OPEN:
			_wait -= delta
			if _wait <= 0.0:
				phase = Phase.CLOSING
		Phase.CLOSING:
			_close(delta)
		Phase.RISING:
			_risen = minf(_risen + delta / _get_rise_time(absf(_from.y)), 1.0)
			drop = _from.y * (1.0 - smoothstep(0.0, 1.0, _risen))
			if _risen >= 1.0:
				phase = Phase.FLYING
				_find_next()


func get_distance_to_stop() -> float:
	return lane.get_distance(at, float(get_stop()["at"]))


## Seconds until the doors open at a stop of the lane.
func get_time_to(stop: int) -> float:
	if stop == _next and is_docked():
		return 0.0
	var seconds := 0.0
	var i := _next
	if phase == Phase.RISING:
		seconds = (1.0 - _risen) * _get_rise_time(absf(_from.y))
	elif phase != Phase.FLYING:
		seconds = maxf(_wait, 0.0) + _get_rise_time(absf(_from.y))
		i = (_next + 1) % stops.size()
	var from := at
	for _k in stops.size():
		var to := float(stops[i]["at"])
		seconds += lane.get_distance(from, to) / wanted_speed + wanted_speed / acceleration
		if i == stop:
			return seconds
		seconds += DWELL + DOOR_TIME * 2.0 + _get_rise_time(float(stops[i]["drop"]))
		from = to
		i = (i + 1) % stops.size()
	return INF


func place(behind: float = 0.0) -> Transform3D:
	var here := _lean(lane.place(at - behind, shift, -drop))
	if phase == Phase.CLOSING or phase == Phase.RISING:
		here.basis *= _turned.slerp(Basis.IDENTITY, smoothstep(0.3, 1.0, _risen))
	return here


func _get_rise_time(height: float) -> float:
	return 1.6 + height * 1.5 / CLIMB


func _approach(delta: float, leader: Flyer) -> void:
	var stop := get_stop()
	var left := get_distance_to_stop()
	drive(delta, get_gap(leader), leader.speed if leader != null else wanted_speed, wanted_speed)
	speed = minf(speed, sqrt(2.0 * BRAKING * left))
	var after := get_distance_to_stop()
	var glide := float(stop["drop"]) * GLIDE
	if after < 0.02 or after > left + 1.0:
		_dock(stop)
		return
	var since := lane.get_distance(_from.z, at)
	shift = float(stop["shift"]) * smoothstep(glide + OVER, glide, after) \
			+ _from.x * smoothstep(maxf(BACK, absf(_from.x) * 2.6), 0.0, since)
	drop = float(stop["drop"]) * smoothstep(glide, 0.0, after)


func _dock(stop: Dictionary) -> void:
	at = float(stop["at"])
	speed = 0.0
	shift = stop["shift"]
	drop = stop["drop"]
	phase = Phase.OPENING
	_from = Vector3(shift, drop, at)
	_turned = Basis.IDENTITY
	_risen = 0.0
	_wait = DWELL
	_held = 0.0


func _close(delta: float) -> void:
	var bus := body as HoverBus
	if bus != null and _held < PATIENCE and bus.is_doorway_taken():
		_held += delta
		doors = minf(doors + delta / DOOR_TIME, 1.0)
		return
	doors = maxf(doors - delta / DOOR_TIME, 0.0)
	if doors <= 0.0:
		phase = Phase.RISING


func _find_next() -> void:
	_next = 0
	for i in stops.size():
		if _get_way_to(i) < _get_way_to(_next):
			_next = i


## Round once more when it stands at that very one, or has no room left to come down.
func _get_way_to(stop: int) -> float:
	var ahead := lane.get_distance(at, float(stops[stop]["at"]))
	return ahead if ahead > float(stops[stop]["drop"]) * GLIDE + 1.0 else ahead + lane.length

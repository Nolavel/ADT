# =============================================================================
# bus_user.gd — BusUser: a RoadUser that serves the stops of its street.
#
# Pulls over to the kerb, opens, waits, holds the doors for whoever stands in them.
# Whether anybody sees it or not: the board at the next shelter counts on it.
# =============================================================================
extends RoadUser
class_name BusUser

enum Phase { DRIVING, OPENING, OPEN, CLOSING }

const DOOR_TIME: float = 1.1
const DWELL: float = 9.0
const PATIENCE: float = 10.0
## It starts to pull over this far before a stop, and that far to the right.
const PULL_OVER: float = 26.0
const TO_THE_KERB: float = 0.72
const BRAKING: float = 1.4

var phase: Phase = Phase.DRIVING
## 0 shut, 1 open.
var doors: float = 0.0
## { at, shelter }, by place in the lane.
var stops: Array[Dictionary] = []

## Somebody drives it by hand: the doors do what the button says.
var wants_doors: bool = false

var _next: int = 0
var _wait: float = 0.0
var _held: float = 0.0


func start(from: float) -> void:
	at = from
	phase = Phase.DRIVING if doors <= 0.0 else Phase.CLOSING
	_next = 0
	for i in stops.size():
		if lane.get_distance(at, float(stops[i]["at"])) < lane.get_distance(at, float(stops[_next]["at"])):
			_next = i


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


func tick(delta: float, leader: RoadUser) -> void:
	match phase:
		Phase.DRIVING:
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


func get_distance_to_stop() -> float:
	return lane.get_distance(at, float(get_stop()["at"]))


## Seconds until the doors open at a stop of the lane.
func get_time_to(stop: int) -> float:
	if stop == _next and phase != Phase.DRIVING:
		return 0.0
	var seconds := maxf(_wait, 0.0) if phase != Phase.DRIVING else 0.0
	var i := _next if phase == Phase.DRIVING else (_next + 1) % stops.size()
	var from := at
	for _k in stops.size():
		var to := float(stops[i]["at"])
		seconds += lane.get_distance(from, to) / wanted_speed + wanted_speed / acceleration
		if i == stop:
			return seconds
		seconds += DWELL + DOOR_TIME * 2.0
		from = to
		i = (i + 1) % stops.size()
	return INF


func _approach(delta: float, leader: RoadUser) -> void:
	var left := get_distance_to_stop()
	var gap := get_gap(leader)
	drive(delta, gap, leader.speed if leader != null else wanted_speed, wanted_speed)
	speed = minf(speed, sqrt(2.0 * BRAKING * left))
	var after := get_distance_to_stop()
	if after < 0.02 or after > left + 1.0:
		at = float(get_stop()["at"])
		speed = 0.0
		phase = Phase.OPENING
		_wait = DWELL
		_held = 0.0
	var since := lane.get_distance(float(stops[(_next + stops.size() - 1) % stops.size()]["at"]), at)
	shift = TO_THE_KERB * maxf(
			smoothstep(PULL_OVER, 4.0, after), smoothstep(PULL_OVER, 4.0, since))


func _close(delta: float) -> void:
	var bus := body as StreetBus
	if bus != null and _held < PATIENCE and bus.is_doorway_taken():
		_held += delta
		doors = minf(doors + delta / DOOR_TIME, 1.0)
		return
	doors = maxf(doors - delta / DOOR_TIME, 0.0)
	if doors <= 0.0:
		phase = Phase.DRIVING
		_next = (_next + 1) % stops.size()

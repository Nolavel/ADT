# =============================================================================
# metro_train.gd — MetroTrain: four cars, their doors, and who drives them.
#
# Left alone it drives itself: up to the speed of the line, down again for the
# next stop, to the centimetre, never closer to the train in front than it can
# brake. A driver gets the throttle and the doors. What cannot be had by driving
# badly stays with the train: bends, the end of the track, the train in front.
#
# Here is only where the train is. The cars somebody can walk into are MetroCar,
# lent to a train while the player is near (HoverMetroSystem).
# =============================================================================
extends RefCounted
class_name MetroTrain

enum Phase { RUNNING, OPENING, OPEN, CLOSING }

const CARS: int = 4
const SPACING: float = 19.5
const LENGTH: float = CARS * SPACING
const ACCELERATION: float = 1.2
const BRAKING: float = 1.2
## What the driver has in the lever, m/s².
const DRIVER_BRAKING: float = 1.6
const ROLLING: float = 0.04
const EMERGENCY: float = 3.0
## Least room between two trains.
const HEADWAY: float = 40.0
const DOOR_TIME: float = 1.3
const DWELL: float = 14.0
const TERMINAL_DWELL: float = 26.0
## Somebody in the doorway holds the train no longer than this.
const PATIENCE: float = 12.0
## The doors of the platform are wider than those of a car by this much each way.
const PRECISION: float = 0.35
## Slow enough to open the doors, m/s.
const CRAWL: float = 0.25

var run: MetroRun
## The middle of the train, along the run.
var at: float
var speed: float = 0.0
## The car that used to be the last one leads: it left a terminal.
var is_turned: bool = false
var phase: Phase = Phase.RUNNING
## 0 shut, 1 open.
var doors: float = 0.0
## Lent by the system while the player is near, first the one at the front of an
## unturned train. Empty otherwise.
var cars: Array[MetroCar] = []

## Whoever sits in the leading cab, and what they do with the lever, -1 to 1.
var driver: Node3D = null:
	set(value):
		driver = value
		lever = 0.0
		_wait = maxf(_wait, DWELL * 0.5)
var lever: float = 0.0

var _next_stop: int = 0
var _wait: float = 0.0
var _held: float = 0.0


func _init(on_run: MetroRun, from: float) -> void:
	run = on_run
	at = from
	run.trains.append(self)
	_next_stop = _find_next_stop()


func tick(delta: float) -> void:
	match phase:
		Phase.RUNNING:
			_drive(delta)
		Phase.OPENING:
			doors = minf(doors + delta / DOOR_TIME, 1.0)
			if doors >= 1.0:
				phase = Phase.OPEN
		Phase.OPEN:
			_wait -= delta
			if _wait <= 0.0 and driver == null:
				phase = Phase.CLOSING
				for car in cars:
					SoundSystems.play_at(&"closing", car.global_position + Vector3.UP * 2.2)
		Phase.CLOSING:
			_close(delta)
	for i in cars.size():
		cars[i].move_to(place_car(i))
		cars[i].set_doors(get_door_side(i), doors)
		if cars[i].has_cab:
			cars[i].set_leading(is_leading(i))
			cars[i].set_levers(lever if is_leading(i) else 0.0, doors if is_leading(i) else 0.0, delta)


## People are still getting in or out: not off before that many seconds.
func hold(seconds: float) -> void:
	_wait = maxf(_wait, seconds)


## Seconds the doors stay open yet. INF with somebody at the controls.
func get_time_to_close() -> float:
	return _wait if driver == null else INF


func get_stop() -> Dictionary:
	return run.stops[_next_stop]


## Metres to where the train stops next, below zero when it is past it.
func get_distance_to_stop() -> float:
	var distance := run.get_distance(at, float(get_stop()["at"]))
	if run.axis.is_ring and distance > run.get_length() - LENGTH:
		distance -= run.get_length()
	return distance


## Which side of the platform the train is at, seen along the axis: -1 left.
func get_platform_side() -> int:
	return -1 if bool(get_stop()["is_platform_right"]) != run.is_backwards else 1


## Which doors of a car open here: -1 its left, 1 its right.
func get_door_side(car: int) -> int:
	return 1 if bool(get_stop()["is_platform_right"]) != _faces_back(car) else -1


func is_leading(car: int) -> bool:
	return car == (CARS - 1 if is_turned else 0)


## Seconds until the doors open at a stop of this run. INF once it is past that.
func get_time_to(stop: int) -> float:
	if stop == _next_stop and phase != Phase.RUNNING:
		return 0.0
	var seconds := 0.0
	var from := at
	var i := _next_stop
	if phase != Phase.RUNNING:
		seconds = maxf(_wait, 0.0) + DOOR_TIME
		i += 1
	for _k in run.stops.size():
		if i >= run.stops.size():
			if run.next != null:
				return INF
			i = 0
		var to := float(run.stops[i]["at"])
		seconds += _get_leg_time(run.get_distance(from, to))
		if i == stop:
			return seconds
		seconds += DWELL + DOOR_TIME * 2.0
		from = to
		i += 1
	return INF


func _get_leg_time(distance: float) -> float:
	var top := run.get_speed_limit(at)
	if distance < top * top / ACCELERATION:
		return 2.0 * sqrt(maxf(distance, 0.0) / ACCELERATION)
	return distance / top + top / ACCELERATION


## Where a car is. `behind` puts the train back by some metres, for drawing it
## between two ticks.
func place_car(car: int, behind: float = 0.0) -> Transform3D:
	var from_middle := (0.5 * (CARS - 1) - car) * SPACING
	var place := run.place_car(at - behind + (-from_middle if is_turned else from_middle))
	if _faces_back(car):
		place.basis = place.basis.rotated(Vector3.UP, PI)
	return place


## The driver's button. Doors open only beside a platform.
func toggle_doors() -> void:
	if phase == Phase.OPEN or phase == Phase.OPENING:
		phase = Phase.CLOSING
	elif phase == Phase.CLOSING:
		phase = Phase.OPENING
	elif speed < CRAWL and absf(get_distance_to_stop()) <= PRECISION:
		speed = 0.0
		_arrive()


## What the bends, the train in front and the end of the track leave.
func get_allowed_speed() -> float:
	var allowed := minf(run.get_speed_limit(at + LENGTH * 0.5), _safe(_get_room_ahead()))
	if driver == null or _is_terminal():
		allowed = minf(allowed, _safe(get_distance_to_stop()))
	return allowed


func _drive(delta: float) -> void:
	var to_stop := get_distance_to_stop()
	if driver != null and to_stop < -PRECISION:
		_next_stop = (_next_stop + 1) % run.stops.size()
		to_stop = get_distance_to_stop()

	var allowed := get_allowed_speed()
	var push := ACCELERATION
	if driver != null:
		push = lever * (ACCELERATION if lever > 0.0 else DRIVER_BRAKING) - ROLLING
	speed = clampf(speed + push * delta, 0.0, maxf(allowed, speed - EMERGENCY * delta))

	var step := speed * delta
	if (driver == null or _is_terminal()) and step >= to_stop:
		at += to_stop
		speed = 0.0
		_arrive()
		return
	at += step
	if run.axis.is_ring:
		at = fposmod(at, run.get_length())


func _arrive() -> void:
	phase = Phase.OPENING
	_wait = DWELL
	_held = 0.0
	if _is_terminal():
		_wait = TERMINAL_DWELL
		_turn_round()


## The same platform, the other way.
func _turn_round() -> void:
	run.trains.erase(self)
	at = run.get_length() - at
	run = run.next
	run.trains.append(self)
	is_turned = not is_turned
	_next_stop = 0
	driver = null


func _close(delta: float) -> void:
	if _held < PATIENCE and range(cars.size()).any(func(i: int) -> bool:
			return cars[i].is_doorway_taken(get_door_side(i))):
		_held += delta
		doors = minf(doors + delta / DOOR_TIME, 1.0)
		return
	doors = maxf(doors - delta / DOOR_TIME, 0.0)
	if doors <= 0.0:
		phase = Phase.RUNNING
		_next_stop = (_next_stop + 1) % run.stops.size()


## The last car is built like the first and stands the other way round.
func _faces_back(car: int) -> bool:
	return is_turned != (car == CARS - 1)


func _is_terminal() -> bool:
	return run.next != null and _next_stop == run.stops.size() - 1


## Speed from which one can still stop within that many metres.
func _safe(distance: float) -> float:
	return sqrt(2.0 * BRAKING * maxf(distance, 0.0))


## Metres to where the train in front, or a taken terminal, makes this one stop.
func _get_room_ahead() -> float:
	var room := INF
	for other in run.trains:
		if other != self:
			var ahead := run.get_distance(at, other.at)
			if ahead > 0.0:
				room = minf(room, ahead - LENGTH - HEADWAY)
	if run.next == null:
		return room
	## A terminal has one track for both ways. Whoever comes in waits outside
	## until whoever leaves is over the crossing.
	var gate := run.get_length() - MetroRun.END * 2.0 - LENGTH * 0.5 - HEADWAY
	if at > gate:
		return room
	var is_taken := run.trains.any(func(other: MetroTrain) -> bool:
			return other != self and other.at > gate)
	is_taken = is_taken or run.next.trains.any(func(other: MetroTrain) -> bool:
			return other.at < MetroRun.END * 2.0 + MetroRun.CROSSING + LENGTH * 0.5)
	return minf(room, gate - at) if is_taken else room


func _find_next_stop() -> int:
	for i in run.stops.size():
		if float(run.stops[i]["at"]) >= at:
			return i
	return 0

# =============================================================================
# tube_service.gd — TubeService: the pod that comes for the player.
#
# It flies into the gate somebody walks up to and opens. One walks in and holds F at the
# desk: the eye is read, the doors shut, the pod goes. F takes it on to the end of the line,
# Shift and F the other way; F on the way gets one out at the next stop. Round the ring the
# end is where one got in. There the doors open, and one walks out or goes on.
#
# There is one pod for all stops, for there is one player, and a second one: nobody has to
# wait at the next gate until the first is gone. The others in the tubes are TubeTraffic.
# =============================================================================
extends Node
class_name TubeService

enum Phase { PARKED, COMING, DOCKED, RIDING }

## From there on the pod comes, metres from the middle of a stop, and so much sooner for
## every metre between the gate and the line: it is there when one gets to the door.
const CALLS: float = 9.0
const CALLS_SOONER: float = 0.16
## One that stands farther off than this can go without being seen.
const OUT_OF_SIGHT: float = 150.0
const LOOK_TICKS: int = 6
const DOOR_TIME: float = 0.55
## The faster it is the harder it speeds up, and it brakes the same way: a gentle pull,
## and then it is gone. Metres a second squared, and so much more for every metre a second.
const PULL: float = 12.0
const GROWS: float = 3.2
## That much faster than the line says, so that a ride takes as long as it says for all the
## time it needs to get going.
const FASTER: float = 1.22
const AT_A_BEND: float = 14.0
const CREEP: float = 1.6
## Along the line, when it comes and when it leaves empty, metres.
const FROM_AFAR: float = 70.0
## It faces the next gate that far before the leg, metres.
const TURNED_BY: float = 25.0

var phase: Phase = Phase.PARKED
## The one that serves the player.
var pod: TubePod
## Where it stands, where it goes or, on a ride, where that began.
var stop: TubeStation = null
## Metres a second, where along the line that is, and which way it goes there.
var speed: float = 0.0
var line_at: float = 0.0
var way: float = 1.0

var _network: TubeNetworkSystem
var _player: CharacterBody3D
var _pods: Array[TubePod] = [TubePod.new(), TubePod.new()]
## The other one while it goes away empty: its way, how far along it is, how fast.
var _away: TubePod = null
var _away_path: TubePath
var _away_at: float = 0.0
var _away_speed: float = 0.0
var _goal: TubeStation = null
var _path: TubePath
var _along: float = 0.0
var _bends := PackedFloat32Array()
var _top: float = 0.0
var _doors: float = 0.0
## Of the path, how much of it is the leg out of a gate and the leg into the next, and where
## on the line it gets to at the end of the first.
var _first_leg: float = 0.0
var _last_leg: float = 0.0
var _joins_at: float = 0.0
var _is_getting_out: bool = false
var _is_heard_braking: bool = false
var _until_written: float = 0.0


func _init(network: TubeNetworkSystem) -> void:
	name = "TubeService"
	_network = network
	process_physics_priority = Carriage.BEFORE_PASSENGERS


func _ready() -> void:
	pod = _pods[0]
	for each in _pods:
		add_child(each)
		_put_away(each)
		each.spot.is_wanted = func() -> bool:
			return each == pod and phase == Phase.DOCKED and _goal == null and _doors >= 1.0 and pod.holds(_player)
		each.spot.used.connect(_on_go)


func serve(player: CharacterBody3D) -> void:
	_player = player


## Is it on that line, where the others go? The gate of a shaft stands in the line.
func is_on(route_id: String) -> bool:
	if phase == Phase.PARKED or stop.route_id != route_id:
		return false
	return TubeNetworkSystem.is_shaft(route_id) or phase != Phase.DOCKED and _along < _path.length - _last_leg


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if _away != null:
		_see_off(delta)
	match phase:
		Phase.PARKED:
			if Engine.get_physics_frames() % LOOK_TICKS == 0:
				var wanted := _find_stop()
				if wanted != null:
					_come_to(wanted)
		Phase.DOCKED:
			_wait(delta)
		_:
			_go(delta)


# -- At a stop -------------------------------------------------------------

func _find_stop() -> TubeStation:
	var best: TubeStation = null
	var least := INF
	for other in _network.stops:
		var away := _player.global_position - other.global_position
		var far := Vector2(away.x, away.z).length() - (1.0 if other == stop else 0.0)
		if absf(away.y) < 3.0 and far < minf(least, CALLS + CALLS_SOONER * other.leg.length):
			least = far
			best = other
	return best


func _wait(delta: float) -> void:
	var is_wanted := _goal == null
	if is_wanted and pod.is_empty():
		var nearest := _find_stop()
		is_wanted = nearest == stop
		if nearest != null and nearest != stop:
			if _player.global_position.distance_to(stop.global_position) > OUT_OF_SIGHT:
				_move_doors(0.0, DOOR_TIME)
				_park()
				return
			if _doors <= 0.0 and _away == null:
				_leave()
				return
	_move_doors(1.0 if is_wanted else 0.0, delta)
	pod.move_to(stop.dock)
	if _goal == null:
		pod.write(stop.board)
	elif _doors <= 0.0:
		phase = Phase.RIDING
		SoundSystems.play(&"tube_go")
		InputSystems.claim_interact(self)


func _move_doors(to: float, delta: float) -> void:
	if _doors == to:
		return
	if _doors == 0.0 or _doors == 1.0:
		SoundSystems.play_at(&"doors_open" if to > _doors else &"doors_close", pod.global_position)
	_doors = move_toward(_doors, to, delta / DOOR_TIME)
	pod.set_doors(_doors, _goal != null)
	stop.set_doors(_doors)


func _on_go(player: CharacterBody3D) -> void:
	if pod.reader.read(player) != IrisRecords.Answer.PASS:
		return
	var is_back := InputSystems.is_sprint_held()
	way = _network.get_way(stop, is_back)
	_goal = _network.get_terminus(stop, is_back)
	_top = _network.get_speed(stop) * FASTER
	_is_getting_out = false
	_is_heard_braking = false
	line_at = stop.join_at
	_joins_at = line_at
	_set_path(_network.find_ride(stop, _goal, way), stop.leg.length, _goal.leg.length)


# -- On the way ------------------------------------------------------------

## F on the way: out at the next stop.
func on_interact_claimed() -> void:
	if phase != Phase.RIDING or _is_getting_out:
		return
	_is_getting_out = true
	var next := _network.get_next_stop(stop, line_at, way, _get_run(speed) + 4.0)
	if next == null or next == _goal and next != stop:
		return
	_goal = next
	var points := PackedVector3Array([_path.get_point(_along)])
	points.append_array(_path.get_points(_along, _first_leg + 0.02))
	points.append_array(_network.find_way_on(stop, line_at, next, way))
	_joins_at = line_at
	_set_path(points, maxf(_first_leg - _along, 0.0), _goal.leg.length)


func _set_path(points: PackedVector3Array, first_leg: float, last_leg: float) -> void:
	_path = TubePath.new(points)
	_bends = _path.get_bends()
	_along = 0.0
	_first_leg = first_leg
	_last_leg = last_leg


func _come_to(wanted: TubeStation) -> void:
	stop = wanted
	_top = _network.get_speed(stop)
	speed = _top * 0.6
	way = _network.get_way_in(stop)
	line_at = _network.keep_on_line(stop, stop.join_at - way * FROM_AFAR)
	_joins_at = line_at
	_set_path(_network.find_way_in(stop, line_at, way), 0.0, stop.leg.length)
	_belong_to(stop)
	pod.place_at(_get_place(_path, _along, stop.global_rotation.y))
	_turn_cage(pod, _path, _along, 1.0)
	pod.visible = true
	phase = Phase.COMING
	SoundSystems.play_at(&"tube_stop", stop.global_position)


## On the way it came, or back where the line ends. The other one is ready.
func _leave() -> void:
	var on := _network.get_way_in(stop) * (1.0 if _network.goes_on(stop, FROM_AFAR) else -1.0)
	_away = pod
	_away_path = TubePath.new(_network.find_way_out(stop, on, FROM_AFAR))
	_away_at = 0.0
	_away_speed = 0.0
	pod = _pods[1] if pod == _pods[0] else _pods[0]
	phase = Phase.PARKED
	SoundSystems.play_at(&"tube_go", stop.global_position)


func _see_off(delta: float) -> void:
	_away_speed += (PULL + GROWS * _away_speed) * delta
	_away_at += _away_speed * delta
	if _away_at >= _away_path.length:
		_put_away(_away)
		_away = null
		return
	_away.move_to(_get_place(_away_path, _away_at, _away.global_rotation.y))
	_turn_cage(_away, _away_path, _away_at, Smoothing.damp_factor(14.0, delta))


func _park() -> void:
	phase = Phase.PARKED
	_put_away(pod)


func _put_away(which: TubePod) -> void:
	which.visible = false
	which.place_at(Transform3D(Basis.IDENTITY, Vector3.DOWN * 200.0))


func _go(delta: float) -> void:
	if phase == Phase.RIDING and Carriage.carrying(_player) != pod:
		_lose_rider()
		return
	_change_speed(delta)
	var step := speed * delta
	if _along + step >= _path.length:
		_arrive()
		return
	var yaw := pod.global_rotation.y
	if phase == Phase.RIDING:
		var left := _path.length - _last_leg - TURNED_BY - _along
		yaw += angle_difference(yaw, _goal.global_rotation.y) * clampf(step / maxf(left, step), 0.0, 1.0)
	_along += step
	pod.move_to(_get_place(_path, _along, yaw))
	_turn_cage(pod, _path, _along, Smoothing.damp_factor(14.0, delta))
	var on_line := clampf(_along - _first_leg, 0.0, _path.length - _last_leg - _first_leg)
	line_at = _network.keep_on_line(stop, _joins_at + way * on_line)
	if phase == Phase.RIDING:
		_say_where(delta)


func _arrive() -> void:
	if phase == Phase.RIDING:
		stop = _goal
		InputSystems.release_interact(self)
	_goal = null
	speed = 0.0
	line_at = stop.join_at
	phase = Phase.DOCKED
	pod.move_to(stop.dock)
	pod.turn_cage(Vector3.UP, stop.global_basis.x, 1.0)
	_belong_to(stop)


## Somebody took the rider out of it: arrested, or home by the console.
func _lose_rider() -> void:
	InputSystems.release_interact(self)
	_goal = null
	_park()


func _belong_to(to: TubeStation) -> void:
	pod.set_livery(to.accent_color)
	pod.write(to.board)
	pod.reader.price = to.price
	pod.reader.idle_text = "EYE   %d" % to.price
	pod.reader.rest()


## Brakes for the next bend and for the end, and no sooner than it has to.
func _change_speed(delta: float) -> void:
	var run := _get_run(speed) + speed * delta
	var least := 0.0
	for bend in _bends:
		if bend > _along and run - _get_run(minf(AT_A_BEND, speed)) >= bend - _along:
			least = AT_A_BEND
	if run >= _path.length - _along:
		least = CREEP
		if phase == Phase.RIDING and not _is_heard_braking:
			_is_heard_braking = true
			SoundSystems.play(&"tube_stop")
	var pull := (PULL + GROWS * speed) * delta
	speed = maxf(speed - pull, least) if least > 0.0 else minf(speed + pull, _top)


## How far it goes until it stands.
static func _get_run(from: float) -> float:
	return from / GROWS - PULL / (GROWS * GROWS) * log(1.0 + from * GROWS / PULL)


static func _get_place(path: TubePath, at: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), path.get_point(at) + Vector3.DOWN * TubePod.MIDDLE)


## Along the tube, its yokes level, or in a gate to either side of the door.
static func _turn_cage(which: TubePod, path: TubePath, at: float, part: float) -> void:
	var ahead := path.get_direction(at)
	var across := which.global_basis.x if absf(ahead.y) > 0.98 else ahead.cross(Vector3.UP).normalized()
	which.turn_cage(ahead, across, part)


func _say_where(delta: float) -> void:
	_until_written -= delta
	if _until_written > 0.0:
		return
	_until_written = 0.12
	var next := _goal if _is_getting_out else _network.get_next_stop(stop, line_at, way, 1.0)
	pod.write(_network.describe(_goal, next, _is_getting_out, pod.global_position.y))

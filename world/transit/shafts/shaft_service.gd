# =============================================================================
# shaft_service.gd — ShaftService: the cabin that comes for the player.
#
# It comes into the gate somebody walks up to and opens. One walks in and holds F at the
# desk: the eye is read, the doors shut, it goes. F takes it to the end of the shaft, Shift
# and F the other way; F on the way gets one out at the gate it passes next.
#
# There is one cabin for all gates, for there is one player, and a second one: nobody has
# to wait at the next gate until the first is gone. The others in the shafts are
# ShaftTraffic.
# =============================================================================
extends Node
class_name ShaftService

enum Phase { PARKED, COMING, DOCKED, RIDING }

## From there on the cabin comes, metres from the middle of a gate.
const CALLS: float = 9.0
## One that stands farther off than this can go without being seen.
const OUT_OF_SIGHT: float = 150.0
const LOOK_TICKS: int = 6
const DOOR_TIME: float = 0.55
## The faster it is the harder it speeds up, and it brakes the same way: a gentle pull,
## and then it is gone. Metres a second squared, and so much more for every metre a second.
const PULL: float = 12.0
const GROWS: float = 3.2
const SPEED: float = 165.0
const CREEP: float = 1.6
## In the shaft, when it comes and when it leaves empty, metres.
const FROM_AFAR: float = 70.0
const PARKED_AT: Vector3 = Vector3(0.0, -200.0, 0.0)

var phase: Phase = Phase.PARKED
## The one that serves the player.
var cabin: ShaftCabin
## Where it stands, where it goes or, on a ride, where that began.
var gate: ShaftGate = null
## Metres a second, and the height of its floor.
var speed: float = 0.0
var height: float = 0.0
var way: float = 1.0

var _system: ShaftSystem
var _player: CharacterBody3D
var _cabins: Array[ShaftCabin] = [ShaftCabin.new(), ShaftCabin.new()]
## The other one while it goes away empty: which way, how far still, how fast.
var _away: ShaftCabin = null
var _away_way: float = 1.0
var _away_left: float = 0.0
var _away_speed: float = 0.0
var _goal: ShaftGate = null
var _doors: float = 0.0
var _is_getting_out: bool = false
var _is_heard_braking: bool = false
var _until_written: float = 0.0


func _init(system: ShaftSystem) -> void:
	name = "ShaftService"
	_system = system
	process_physics_priority = Carriage.BEFORE_PASSENGERS


func _ready() -> void:
	cabin = _cabins[0]
	for each in _cabins:
		add_child(each)
		_put_away(each)
		each.spot.is_wanted = func() -> bool:
			return each == cabin and phase == Phase.DOCKED and _goal == null and _doors >= 1.0 and cabin.holds(_player)
		each.spot.used.connect(_on_go)


func serve(player: CharacterBody3D) -> void:
	_player = player


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if _away != null:
		_see_off(delta)
	match phase:
		Phase.PARKED:
			if Engine.get_physics_frames() % LOOK_TICKS == 0:
				var wanted := _find_gate()
				if wanted != null:
					_come_to(wanted)
		Phase.DOCKED:
			_wait(delta)
		_:
			_go(delta)


# -- At a gate -------------------------------------------------------------

func _find_gate() -> ShaftGate:
	var best: ShaftGate = null
	var least := CALLS
	for gates in _system.shafts:
		for other: ShaftGate in gates:
			var away := _player.global_position - other.global_position
			var far := Vector2(away.x, away.z).length() - (1.0 if other == gate else 0.0)
			if absf(away.y) < 3.0 and far < least:
				least = far
				best = other
	return best


func _wait(delta: float) -> void:
	var is_wanted := _goal == null
	if is_wanted and cabin.is_empty():
		var nearest := _find_gate()
		is_wanted = nearest == gate
		if nearest != null and nearest != gate:
			if _player.global_position.distance_to(gate.global_position) > OUT_OF_SIGHT:
				_move_doors(0.0, DOOR_TIME)
				_park()
				return
			if _doors <= 0.0 and _away == null:
				_leave()
				return
	_move_doors(1.0 if is_wanted else 0.0, delta)
	cabin.move_to(gate.dock)
	if _goal == null:
		cabin.write(gate.board)
	elif _doors <= 0.0:
		phase = Phase.RIDING
		SoundSystems.play(&"tube_go")
		InputSystems.claim_interact(self)


func _move_doors(to: float, delta: float) -> void:
	if _doors == to:
		return
	if _doors == 0.0 or _doors == 1.0:
		SoundSystems.play_at(&"doors_open" if to > _doors else &"doors_close", cabin.global_position)
	_doors = move_toward(_doors, to, delta / DOOR_TIME)
	cabin.set_doors(_doors, _goal != null)
	gate.set_doors(_doors)


func _on_go(player: CharacterBody3D) -> void:
	var gates: Array = _system.shafts[gate.shaft]
	var is_down := gate.level == gates.size() - 1 or gate.level > 0 and InputSystems.is_sprint_held()
	## Nobody is taken up into the Glare with blood on them.
	if not is_down and (player.get_node(^"WoundsComponent") as WoundsComponent).is_bloody() \
			and (gates[-1] as ShaftGate).dock.origin.y > WorldSystems.STRATUM_MANIFOLD_TOP:
		cabin.reader.say("NOT LIKE THAT", IrisAccess.BAD)
		return
	if is_down:
		cabin.reader.see_off(player)
	elif cabin.reader.read(player) != IrisRecords.Answer.PASS:
		return
	way = -1.0 if is_down else 1.0
	_goal = gates[0 if is_down else -1]
	_is_getting_out = false
	_is_heard_braking = false


# -- On the way ------------------------------------------------------------

## F on the way: out at the next gate.
func on_interact_claimed() -> void:
	if phase != Phase.RIDING or _is_getting_out:
		return
	_is_getting_out = true
	_goal = _get_next(_get_run(speed) + 4.0)


## The first gate at least that far on, metres.
func _get_next(least: float) -> ShaftGate:
	var best := _goal
	for other: ShaftGate in _system.shafts[gate.shaft]:
		var away := (other.dock.origin.y - height) * way
		if away >= least and away < (best.dock.origin.y - height) * way:
			best = other
	return best


func _come_to(wanted: ShaftGate) -> void:
	gate = wanted
	## From where there is more of the shaft: down to the lowest one, up to the others.
	way = -1.0 if gate.level == 0 else 1.0
	height = gate.dock.origin.y - way * FROM_AFAR
	speed = SPEED * 0.6
	_goal = null
	_belong_to(gate)
	cabin.place_at(_get_place(gate.global_rotation.y))
	cabin.visible = true
	phase = Phase.COMING
	SoundSystems.play_at(&"tube_stop", gate.global_position)


## The other one is ready.
func _leave() -> void:
	_away = cabin
	_away_way = 1.0 if gate.level == 0 else -1.0
	_away_left = FROM_AFAR
	_away_speed = 0.0
	cabin = _cabins[1] if cabin == _cabins[0] else _cabins[0]
	phase = Phase.PARKED
	SoundSystems.play_at(&"tube_go", gate.global_position)


func _see_off(delta: float) -> void:
	_away_speed += (PULL + GROWS * _away_speed) * delta
	_away_left -= _away_speed * delta
	if _away_left <= 0.0:
		_put_away(_away)
		_away = null
		return
	_away.move_to(_away.global_transform.translated(Vector3.UP * _away_way * _away_speed * delta))


func _park() -> void:
	phase = Phase.PARKED
	_put_away(cabin)


func _put_away(which: ShaftCabin) -> void:
	which.visible = false
	which.place_at(Transform3D(Basis.IDENTITY, PARKED_AT))


func _go(delta: float) -> void:
	var to := _goal if phase == Phase.RIDING else gate
	if phase == Phase.RIDING and Carriage.carrying(_player) != cabin:
		_lose_rider()
		return
	var left := (to.dock.origin.y - height) * way
	_change_speed(left, delta)
	var step := speed * delta
	if step >= left:
		_arrive(to)
		return
	var yaw := cabin.global_rotation.y
	yaw += angle_difference(yaw, to.global_rotation.y) * clampf(step / maxf(left - ShaftGate.CROWN, step), 0.0, 1.0)
	height += step * way
	cabin.move_to(_get_place(yaw))
	if phase == Phase.RIDING:
		_say_where(delta)


func _arrive(at: ShaftGate) -> void:
	if phase == Phase.RIDING:
		InputSystems.release_interact(self)
	gate = at
	_goal = null
	speed = 0.0
	height = gate.dock.origin.y
	phase = Phase.DOCKED
	cabin.move_to(gate.dock)
	_belong_to(gate)


## Somebody took the rider out of it: arrested, or home by the console.
func _lose_rider() -> void:
	InputSystems.release_interact(self)
	_goal = null
	_park()


func _belong_to(to: ShaftGate) -> void:
	cabin.set_livery(to.accent_color)
	cabin.write(to.board)
	cabin.reader.price = to.price
	cabin.reader.idle_text = to.get_fare()
	cabin.reader.rest()


## Brakes for the end, and no sooner than it has to.
func _change_speed(left: float, delta: float) -> void:
	var pull := (PULL + GROWS * speed) * delta
	if _get_run(speed) + speed * delta < left:
		speed = minf(speed + pull, SPEED)
		return
	speed = maxf(speed - pull, CREEP)
	if phase == Phase.RIDING and not _is_heard_braking:
		_is_heard_braking = true
		SoundSystems.play(&"tube_stop")


## How far it goes until it stands.
static func _get_run(from: float) -> float:
	return from / GROWS - PULL / (GROWS * GROWS) * log(1.0 + from * GROWS / PULL)


func _get_place(yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(gate.dock.origin.x, height, gate.dock.origin.z))


func _say_where(delta: float) -> void:
	_until_written -= delta
	if _until_written > 0.0:
		return
	_until_written = 0.12
	var next := _get_next(1.0)
	var second := "NEXT STOP" if next == _goal else "F   OUT AT " + next.place
	cabin.write("%d M   TO %s\n%s" % [roundi(height), _goal.place, second])

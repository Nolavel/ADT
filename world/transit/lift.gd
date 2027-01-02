# =============================================================================
# lift.gd — Lift: a cabin between two floors in an open shaft.
#
# Nobody presses anything. It comes to whoever stands at its door, shuts a
# moment after the last one has walked in and goes to the other floor. The cabin
# is a Carriage, so people stand, walk and look around in it on the way, and the
# shaft is open for the sake of what they see.
#
# The origin is the middle of the cabin's floor downstairs; the door is at -Z on
# both floors.
# =============================================================================
extends Node3D
class_name Lift

enum Phase { WAITING, SHUTTING, MOVING, OPENING }

const HALF: float = 1.25
const HEIGHT: float = 2.5
const DOOR_WIDTH: float = 1.5
const DOOR_HEIGHT: float = 2.1
const TOP_SPEED: float = 8.0
const ACCELERATION: float = 1.6
const DOOR_TIME: float = 0.9
## From the last one walking in to the doors shutting, seconds.
const PAUSE: float = 1.6
## How far from the door one is taken for waiting, metres.
const WAITING_ROOM: float = 2.6
const DETAIL_RANGE: float = 900.0
## While it stands open it looks who is there only so often.
const WAITING_TICKS: int = 6

const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const PANEL: Color = Color("386064")
const MARK: Color = Color("edac45")
const WARM: Color = Color("ffe2b8")

## How far up the other floor is.
var rise: float
## People of the crowd without a body: waiting on each floor, and just walked in.
var guests: Array[int] = [0, 0]
var new_guests: int = 0

var _cabin: Carriage
var _phase: Phase = Phase.WAITING
## 0 downstairs, 1 upstairs.
var _floor: int = 0
var _height: float = 0.0
var _speed: float = 0.0
var _doors: float = 1.0
var _pause: float = 0.0
## Who has just been brought here. They are not taken back before stepping out.
var _came: Dictionary[int, bool] = {}
var _cabin_door: Array[MeshInstance3D] = []
var _cabin_shutter: Array[CollisionShape3D] = []
var _landing_doors: Array[Array] = [[], []]
var _landing_shutters: Array[Array] = [[], []]


func _init(up: float) -> void:
	rise = up


func _ready() -> void:
	process_physics_priority = Carriage.BEFORE_PASSENGERS
	_build_shaft()
	_cabin = Carriage.new()
	_cabin.name = "Cabin"
	_cabin.room = AABB(Vector3(-HALF, 0.0, -HALF), Vector3(HALF * 2.0, HEIGHT, HALF * 2.0))
	var cabin := MassBuilder.new()
	_build_cabin(cabin)
	cabin.furnish(_cabin, _cabin).visibility_range_end = DETAIL_RANGE
	_cabin_door = _add_door(_cabin, -HALF + 0.05)
	_cabin_shutter = _add_shutter(_cabin, -HALF + 0.05)
	add_child(_cabin)
	_cabin.place_at(global_transform)
	for level: int in 2:
		var landing := StaticBody3D.new()
		landing.name = "Landing%d" % level
		landing.collision_layer = CollisionLayers.WALL
		landing.position.y = rise * level
		add_child(landing)
		_landing_doors[level] = _add_door(landing, -HALF - 0.14)
		_landing_shutters[level] = _add_shutter(landing, -HALF - 0.14)
	_set_doors(1.0)


func get_cabin() -> Carriage:
	return _cabin


## Whether one can walk in there, or out: 0 downstairs, 1 upstairs.
func is_open_at(level: int) -> bool:
	return _floor == level and _phase == Phase.WAITING


func _physics_process(delta: float) -> void:
	if _phase == Phase.WAITING:
		if (Engine.get_physics_frames() + get_instance_id()) % WAITING_TICKS != 0:
			return
		delta *= WAITING_TICKS
	match _phase:
		Phase.WAITING:
			_wait(delta)
		Phase.SHUTTING:
			_set_doors(_doors - delta / DOOR_TIME)
			if _doors <= 0.0:
				_floor = 1 - _floor
				_phase = Phase.MOVING
			elif _is_doorway_taken():
				_phase = Phase.OPENING
		Phase.MOVING:
			_travel(delta)
		Phase.OPENING:
			_set_doors(_doors + delta / DOOR_TIME)
			if _doors >= 1.0:
				_phase = Phase.WAITING
				_pause = PAUSE
	_cabin.move_to(global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * _height))


func _wait(delta: float) -> void:
	var wants_to_go := _is_anyone_new()
	if _cabin.is_empty() and new_guests == 0:
		_came = {}
		wants_to_go = _is_anyone_waiting(1 - _floor) and not _is_anyone_waiting(_floor)
	if not wants_to_go or _is_doorway_taken():
		_pause = PAUSE
		return
	_pause -= delta
	if _pause <= 0.0:
		_phase = Phase.SHUTTING


func _is_anyone_new() -> bool:
	return new_guests > 0 or _cabin.get_passengers().any(func(body: CharacterBody3D) -> bool:
			return not _came.has(body.get_instance_id()))


func _travel(delta: float) -> void:
	var goal := rise * _floor
	var left := absf(goal - _height)
	_speed = minf(minf(_speed + ACCELERATION * delta, TOP_SPEED), sqrt(2.0 * ACCELERATION * left))
	if _speed * delta >= left:
		_height = goal
		_speed = 0.0
		_phase = Phase.OPENING
		_came = {}
		new_guests = 0
		for body in _cabin.get_passengers():
			_came[body.get_instance_id()] = true
			if _floor > 0 and body.has_method(&"get_actor_id") and body.call(&"get_actor_id") == &"player":
				SoundSystems.play(&"upper")
	else:
		_height += signf(goal - _height) * _speed * delta


func _is_anyone_waiting(level: int) -> bool:
	if guests[level] > 0:
		return true
	var into := global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(Carriage.PASSENGERS):
		var at := into * (node as Node3D).global_position
		if absf(at.y - rise * level) < 1.2 and absf(at.x) < HALF and at.z < -HALF \
				and at.z > -HALF - WAITING_ROOM:
			return true
	return false


func _is_doorway_taken() -> bool:
	var into := global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(Carriage.PASSENGERS):
		var at := into * (node as Node3D).global_position
		if absf(at.y - _height) < 1.2 and absf(at.x) < HALF and absf(at.z + HALF) < 0.55:
			return true
	return false


func _set_doors(open: float) -> void:
	_doors = clampf(open, 0.0, 1.0)
	var part := smoothstep(0.0, 1.0, _doors) * DOOR_WIDTH * 0.5
	for level: int in 2:
		_slide(_landing_doors[level], _landing_shutters[level], part if level == _floor else 0.0)
	_slide(_cabin_door, _cabin_shutter, part)
	_cabin.is_open = _doors > 0.7


func _slide(wings: Array, shutters: Array, by: float) -> void:
	for i in wings.size():
		wings[i].position.x = by * (-1.0 if i == 0 else 1.0)
	for shutter: CollisionShape3D in shutters:
		shutter.disabled = by > DOOR_WIDTH * 0.35


# -- What it is built of --------------------------------------------------

func _add_door(to: Node3D, z: float) -> Array[MeshInstance3D]:
	var wings: Array[MeshInstance3D] = []
	for way: float in [-1.0, 1.0]:
		var wing := MassBuilder.new()
		var wide := DOOR_WIDTH * 0.5 - 0.01
		var x := way * DOOR_WIDTH * 0.25
		wing.box(Vector3(wide, 0.8, 0.05), Vector3(x, 0.4, z), PANEL)
		wing.box(Vector3(wide, 0.16, 0.05), Vector3(x, DOOR_HEIGHT - 0.08, z), PANEL)
		wing.box(Vector3(0.07, DOOR_HEIGHT, 0.055), Vector3(x - way * (wide * 0.5 - 0.035), DOOR_HEIGHT * 0.5, z), MARK)
		wing.pane(Vector3(wide, 1.2, 0.02), Vector3(x, 1.36, z))
		var instance := wing.furnish(to)
		instance.visibility_range_end = 250.0
		wings.append(instance)
	return wings


func _add_shutter(to: CollisionObject3D, z: float) -> Array[CollisionShape3D]:
	var shutter := MassBuilder.new()
	shutter.solid(Vector3(DOOR_WIDTH, DOOR_HEIGHT, 0.12), Vector3(0.0, DOOR_HEIGHT * 0.5, z))
	return shutter.add_solids(to)


func _build_cabin(to: MassBuilder) -> void:
	var side := HALF * 2.0
	to.block(Vector3(side, 0.14, side), Vector3(0.0, -0.07, 0.0), DARK)
	to.box(Vector3(side - 0.3, 0.012, side - 0.3), Vector3(0.0, 0.0, 0.0), STEEL)
	to.block(Vector3(side, 0.16, side), Vector3(0.0, HEIGHT + 0.08, 0.0), STEEL)
	to.lamp(Vector3(1.5, 0.04, 1.5), Vector3(0.0, HEIGHT - 0.03, 0.0), WARM, 2.6)
	for x: float in [-1.0, 1.0]:
		to.box(Vector3(0.05, 0.85, side), Vector3(x * (HALF - 0.03), 0.42, 0.0), PANEL)
		to.pane(Vector3(0.02, HEIGHT - 0.85, side), Vector3(x * (HALF - 0.03), 0.85 + (HEIGHT - 0.85) * 0.5, 0.0))
		to.solid(Vector3(0.1, HEIGHT, side), Vector3(x * (HALF - 0.05), HEIGHT * 0.5, 0.0))
		to.box(Vector3(0.09, HEIGHT, 0.09), Vector3(x * (HALF - 0.05), HEIGHT * 0.5, HALF - 0.05), MARK)
		var jamb := HALF - DOOR_WIDTH * 0.5
		to.block(Vector3(jamb, HEIGHT, 0.1), Vector3(x * (HALF - jamb * 0.5), HEIGHT * 0.5, -HALF + 0.05), PANEL)
	to.box(Vector3(side, 0.85, 0.05), Vector3(0.0, 0.42, HALF - 0.03), PANEL)
	to.pane(Vector3(side, HEIGHT - 0.85, 0.02), Vector3(0.0, 0.85 + (HEIGHT - 0.85) * 0.5, HALF - 0.03))
	to.solid(Vector3(side, HEIGHT, 0.1), Vector3(0.0, HEIGHT * 0.5, HALF - 0.05))
	to.block(Vector3(DOOR_WIDTH, HEIGHT - DOOR_HEIGHT, 0.1), Vector3(0.0, (HEIGHT + DOOR_HEIGHT) * 0.5, -HALF + 0.05), PANEL)


## Four posts, braces and a head. The two floors are walled in, or somebody walks
## under the cabin.
func _build_shaft() -> void:
	var to := MassBuilder.new()
	var out := HALF + 0.3
	var top := rise + HEIGHT + 1.1
	var foot := -3.0
	for x: float in [-out, out]:
		for z: float in [-out, out]:
			to.box(Vector3(0.24, top - foot, 0.24), Vector3(x, (top + foot) * 0.5, z), STEEL)
	var bays := maxi(roundi(top / 6.0), 1)
	for i in bays + 1:
		var y := minf(top * i / bays, top - 0.15)
		if i == 0 or absf(y - rise) < 1.5 and y > rise:
			continue
		for x: float in [-out, out]:
			to.box(Vector3(0.14, 0.2, out * 2.0), Vector3(x, y, 0.0), STEEL)
		to.box(Vector3(out * 2.0, 0.2, 0.14), Vector3(0.0, y, out), STEEL)
		if y > DOOR_HEIGHT + 0.4 and absf(y - rise) > 1.0:
			to.box(Vector3(out * 2.0, 0.2, 0.14), Vector3(0.0, y, -out), STEEL)
		for x: float in [-out, out]:
			to.lamp(Vector3(0.3, 0.7, 0.3), Vector3(x, y - 0.6, out), MARK, 5.0)
	to.box(Vector3(out * 2.0 + 0.3, 0.5, out * 2.0 + 0.3), Vector3(0.0, top + 0.25, 0.0), DARK)
	to.box(Vector3(1.4, 0.8, 1.4), Vector3(0.0, top + 0.9, 0.0), STEEL)

	var body := StaticBody3D.new()
	body.name = "Shaft"
	body.collision_layer = CollisionLayers.WALL
	body.add_to_group(&"wall")
	for level: int in 2:
		var y := rise * level
		var jamb := out - DOOR_WIDTH * 0.5
		for x: float in [-1.0, 1.0]:
			to.block(Vector3(jamb, 2.7, 0.1), Vector3(x * (out - jamb * 0.5), y + 1.35, -out + 0.12), STEEL)
			to.block(Vector3(0.1, 1.2, out * 2.0), Vector3(x * out, y + 0.6, 0.0), STEEL)
			to.solid(Vector3(0.1, 2.7, out * 2.0), Vector3(x * out, y + 1.35, 0.0))
			to.lamp(Vector3(0.12, 0.5, 0.06), Vector3(x * (DOOR_WIDTH * 0.5 + 0.22), y + 1.5, -out + 0.04), MARK, 2.0)
		to.solid(Vector3(out * 2.0, 2.7, 0.1), Vector3(0.0, y + 1.35, out))
		to.block(Vector3(DOOR_WIDTH, 0.6, 0.1), Vector3(0.0, y + DOOR_HEIGHT + 0.3, -out + 0.12), STEEL)
		to.lamp(Vector3(DOOR_WIDTH, 0.08, 0.08), Vector3(0.0, y + DOOR_HEIGHT + 0.06, -out + 0.03), WARM, 3.0)
	to.furnish(self, body)
	add_child(body)

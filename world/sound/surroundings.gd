# =============================================================================
# surroundings.gd — Surroundings: how shut in the player's ears are.
#
# Thirteen rays, one in a tick, so that nobody has to write down for each tunnel, stairwell
# and square of the city what it sounds like. From them comes how much of an echo there is,
# how long it lasts, and how much of the wind gets here.
# =============================================================================
extends RefCounted
class_name Surroundings

const REACH: float = 45.0
## Rays to the sides come first, those upwards after them.
const SIDES: int = 8
## A hall no larger than that on the average is a room, metres.
const HALL: float = 26.0

var _ways: PackedVector3Array = PackedVector3Array()
var _room: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _openness: float = 0.6
## 0 under the sky, 1 with a ceiling on the head.
var _roof: float = 0.0
## 0 a cupboard, 1 a hall.
var _size: float = 1.0
var _echoes: Array[AudioEffectReverb] = []


func _init() -> void:
	for i in SIDES:
		_ways.append(Vector3(0.0, 0.08, -1.0).rotated(Vector3.UP, TAU * i / SIDES).normalized())
	for i in 4:
		_ways.append(Vector3(0.0, 1.0, -1.0).rotated(Vector3.UP, TAU * (i + 0.5) / 4.0).normalized())
	_ways.append(Vector3.UP)
	_room.resize(_ways.size())
	_room.fill(REACH * 0.6)
	for bus: StringName in [&"City", &"Here"]:
		_echoes.append(AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 0) as AudioEffectReverb)


func look(from: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var query := PhysicsRayQueryParameters3D.create(from, from + _ways[_next] * REACH, CollisionLayers.CAMERA_OCCLUSION)
	var hit := space.intersect_ray(query)
	_room[_next] = from.distance_to(hit["position"]) if not hit.is_empty() else REACH
	_next = (_next + 1) % _ways.size()


## 0 in a cupboard, 1 on a mountain.
func get_openness() -> float:
	return _openness


## 0 anywhere under the sky or in a street, 1 inside of a mountain: a ceiling all over, and not far to it.
func get_depth() -> float:
	return smoothstep(0.5, 0.85, _roof) * (1.0 - smoothstep(0.28, 0.55, _openness))


## In a cabin there is no echo to speak of, whatever the rays say.
func update(delta: float, is_in_cabin: bool) -> void:
	var aside := 0.0
	var above := 0.0
	for i in _room.size():
		if i < SIDES:
			aside += _room[i]
		else:
			above += _room[i]
	var part := Smoothing.damp_factor(3.0, delta)
	var mean := (aside + above) / _room.size()
	_openness = lerpf(_openness, mean / REACH, part)
	_roof = lerpf(_roof, 1.0 - above / ((_room.size() - SIDES) * REACH), part)
	_size = lerpf(_size, clampf(mean / HALL, 0.0, 1.0), part)
	for echo in _echoes:
		echo.wet = 0.02 if is_in_cabin and echo == _echoes[1] else lerpf(0.04, 0.27, _roof * _roof)
		echo.room_size = lerpf(0.3, 0.9, _size)
		echo.damping = lerpf(0.35, 0.75, _size)

# =============================================================================
# takeaway.gd — Takeaway: somebody's meal on its way without them.
#
# A hot pouch the wind has taken out of a hand. It goes where the wind goes, and over the edge of a deck
# it goes down and is not seen again. If somebody stands in the way it is in their face: they stand still,
# take it off, let it fall and go on. Nobody says anything.
# =============================================================================
extends Node3D
class_name Takeaway

const FALLS: float = 6.5
const WIND: float = 12.0
const WIND_LASTS: float = 0.8
const FLUTTERS: float = 7.0
## It begins to look for a face after so long, and is there or has missed it after that, seconds.
const TURNS_AFTER: float = 0.2
const MISSES_AFTER: float = 2.6
const IN_THE_FACE: float = 1.4
const LIES: float = 25.0
## Farther down than that nobody looks after it.
const DEPTH: float = 60.0
## From the middle of a head to its face.
const FACE: Vector3 = Vector3(0.0, 0.07, 0.108)

var _velocity: Vector3
var _wind: Vector3
var _face: NPCBase
var _age: float = 0.0
var _stuck_for: float = -1.0
var _lain: float = -1.0
var _began: Vector3
var _spin: Vector3 = Vector3(randf_range(-9.0, 9.0), randf_range(-7.0, 7.0), randf_range(-9.0, 9.0))


## `face`: whose it ends up in, or null.
func _init(from: Vector3, wind: Vector3, face: NPCBase) -> void:
	name = "Takeaway"
	position = from
	_began = from
	_wind = wind.normalized() * WIND
	_velocity = _wind * 0.5 + Vector3.UP * randf_range(2.6, 3.8)
	_face = face


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var pouch := MeshInstance3D.new()
	pouch.mesh = PersonProps.get_mesh(&"pouch")
	pouch.visibility_range_end = 120.0
	add_child(pouch)


func _process(delta: float) -> void:
	_age += delta
	if _lain >= 0.0:
		_lain += delta
		if _lain > LIES:
			queue_free()
	elif _stuck_for >= 0.0:
		_stay_in_the_face(delta)
	elif not _is_coming_for_the_face(delta):
		_fly(delta)


func _fly(delta: float) -> void:
	var wind := _wind * exp(-_age / WIND_LASTS)
	wind += Vector3(sin(_age * 9.0), sin(_age * 6.3) * 0.7, cos(_age * 7.7)) * FLUTTERS * exp(-_age / 1.6)
	_velocity = _velocity.lerp(wind, minf(1.6 * delta, 1.0)) + Vector3.DOWN * FALLS * delta
	var to := global_position + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, to, CollisionLayers.FLOOR | CollisionLayers.WALL)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		rotation += _spin * delta
		if to.y < _began.y - DEPTH:
			queue_free()
	elif (hit["normal"] as Vector3).y > 0.6:
		_lain = 0.0
		global_position = (hit["position"] as Vector3) + Vector3.UP * 0.024
		rotation = Vector3(-PI * 0.5, rotation.y, 0.0)
		SoundSystems.play_at(&"pouch_lands", global_position, 6.0)
	else:
		_velocity = _velocity.bounce(hit["normal"]) * 0.3


func _is_coming_for_the_face(delta: float) -> bool:
	if not is_instance_valid(_face) or _face.is_asleep() or _face.is_knocked_down() or _age > MISSES_AFTER:
		_face = null
		return false
	if _age < TURNS_AFTER:
		return false
	var to := _get_face().origin - global_position
	if to.length() < maxf(0.25, _velocity.length() * delta * 1.5):
		_stuck_for = 0.0
		SoundSystems.play_at(&"pouch_lands", global_position)
		return true
	_velocity = _velocity.lerp(to.normalized() * WIND, minf(7.0 * delta, 1.0))
	global_position += _velocity * delta
	rotation += _spin * delta
	return true


func _get_face() -> Transform3D:
	var head := (_face.get_node(^"Rig") as PersonRig).head.global_transform.orthonormalized()
	return head * Transform3D(Basis(Vector3.BACK, PI * 0.5), FACE)


func _stay_in_the_face(delta: float) -> void:
	_stuck_for += delta
	if is_instance_valid(_face) and not _face.is_knocked_down() and _stuck_for < IN_THE_FACE:
		global_transform = _get_face()
		return
	_velocity = Vector3(randf_range(-0.7, 0.7), 0.6, randf_range(-0.7, 0.7))
	_wind = Vector3.ZERO
	_age = 10.0
	_face = null
	_stuck_for = -1.0

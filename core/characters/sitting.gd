# =============================================================================
# sitting.gd — Sitting: a character on a seat, whatever the seat is part of.
#
# Sits the body down, keeps it on the seat every tick while the seat moves, and
# puts it back on its feet in front of it. For the player and for people alike:
# all a body has to have is set_seated(), and to keep still meanwhile.
# =============================================================================
extends Node
class_name Sitting

enum Posture { STANDING, SEATED, AT_CONTROLS }

signal posture_changed(posture: Posture)

## Seconds from standing in front of a seat to sitting on it.
const TIME: float = 1.1
## After whatever moves the seat, before the body and the camera.
const PRIORITY: int = Carriage.BEFORE_PASSENGERS + 50

var seats: Seats = null
var place: int = -1

var _body: CharacterBody3D
var _pose: SitPose
## 0 on the feet, 1 on the seat.
var _down: float = 0.0
var _is_getting_up: bool = false
## Where the body stood, seen from the seats, and which way it faced.
var _from: Vector3
var _from_yaw: float


static func of(body: CharacterBody3D) -> Sitting:
	var sitting := body.get_node_or_null(^"Sitting") as Sitting
	if sitting == null:
		sitting = Sitting.new()
		sitting.name = "Sitting"
		body.add_child(sitting)
	return sitting


func _ready() -> void:
	process_physics_priority = PRIORITY
	_body = get_parent() as CharacterBody3D
	_pose = SitPose.on(_body)
	set_physics_process(false)


func _exit_tree() -> void:
	if seats != null and is_instance_valid(seats):
		seats.leave(place, _body)


func is_sitting() -> bool:
	return seats != null


func get_posture() -> Posture:
	if seats == null:
		return Posture.STANDING
	return Posture.AT_CONTROLS if seats.has_controls else Posture.SEATED


## Between standing and sitting, one way or the other.
func is_on_the_way() -> bool:
	return seats != null and (_is_getting_up or _down < 1.0)


func is_getting_up() -> bool:
	return _is_getting_up


## 0 to 1: how far down the body is, for the camera.
func get_depth() -> float:
	return smoothstep(0.0, 1.0, _down)


## `at_once` for somebody who has been sitting there all along, unseen.
func sit(on: Seats, at: int, at_once: bool = false) -> bool:
	if seats != null or not on.is_free(at):
		return false
	seats = on
	place = at
	_down = 1.0 if at_once else 0.0
	_is_getting_up = false
	_from = seats.global_transform.affine_inverse() * _body.global_position
	_from_yaw = _body.global_rotation.y - seats.global_rotation.y
	_body.velocity = Vector3.ZERO
	_body.set_seated(true)
	if _pose != null:
		_pose.seat_height = seats.height
		_pose.active = true
	set_physics_process(true)
	## Last: whoever hears of it may ask at once where this body sits.
	on.take(at, _body)
	posture_changed.emit(get_posture())
	return true


func stand() -> void:
	if seats != null and _down >= 1.0 and not seats.is_locked:
		_is_getting_up = true
		_from = seats.global_transform.affine_inverse() * seats.get_way_out(place, _body)
		_from_yaw = _get_seat_yaw() - seats.global_rotation.y


## Off the seat at once, wherever the body is: it was hit, or it goes back to the pool.
func fall_off() -> void:
	if seats != null:
		if is_instance_valid(seats):
			seats.leave(place, _body)
		_finish()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(seats):
		seats = null
		_finish()
		return
	_down = clampf(_down + delta / TIME * (-1.0 if _is_getting_up else 1.0), 0.0, 1.0)
	var part := get_depth()
	var seat := seats.get_place(place)
	var under := seat.origin - (seat.basis.y if seats.leans else Vector3.UP) * seats.height
	_body.global_position = (seats.global_transform * _from).lerp(under, part)
	_body.global_rotation = Vector3(
			0.0, lerp_angle(_from_yaw + seats.global_rotation.y, _get_seat_yaw(), part), 0.0)
	if seats.leans:
		_body.global_basis = _body.global_basis.slerp(
				seat.basis.orthonormalized() * Basis(Vector3.UP, PI), part)
	if _pose != null:
		_pose.influence = part
		_put_hands(delta)
	if _is_getting_up and _down <= 0.0:
		seats.leave(place, _body)
		_finish()


## On the wheel or the lever, and after it when it turns.
func _put_hands(delta: float) -> void:
	const FOLLOW: float = 9.0
	var to_body := _body.global_transform.affine_inverse() * seats.get_place(place)
	var is_new := _pose.hands.size() != seats.hands.size()
	if is_new:
		_pose.hands = seats.hands.duplicate()
	for i in seats.hands.size():
		var at := to_body * seats.hands[i]
		_pose.hands[i] = at if is_new or is_on_the_way() \
				else _pose.hands[i].lerp(at, Smoothing.damp_factor(FOLLOW, delta))


## A body faces +Z, a seat looks along -Z.
func _get_seat_yaw() -> float:
	return seats.get_place(place).basis.get_euler().y + PI


func _finish() -> void:
	seats = null
	place = -1
	_down = 0.0
	if _pose != null:
		_pose.influence = 0.0
		_pose.active = false
		_pose.hands.clear()
	_body.velocity = Vector3.ZERO
	_body.global_rotation = Vector3(0.0, _body.global_rotation.y, 0.0)
	_body.set_seated(false)
	set_physics_process(false)
	posture_changed.emit(Posture.STANDING)

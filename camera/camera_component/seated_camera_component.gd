# =============================================================================
# seated_camera_component.gd — SeatedCameraComponent
#
# The player on a seat. EYES is what he sees from there: the car, the window, the
# city going by. ACROSS is he himself from the other side of the aisle, with the
# window behind him. V changes over, as it does everywhere else.
#
# Worked out in the seat's own space every tick, so the view turns with a train
# and trails behind nothing. camera_follow.gd draws it between the ticks.
# =============================================================================
extends Node
class_name SeatedCameraComponent

enum View { EYES, ACROSS, OUTSIDE }

@export_group("Eyes")
## From the seat: up to the eyes and out of the face.
@export var eyes: Vector3 = Vector3(0.0, 0.74, -0.17)
@export var eyes_yaw_limit_deg: float = 115.0
@export var eyes_pitch_limit_deg: float = 62.0
@export var eyes_fov: float = 74.0

@export_group("Across")
@export var across_distance: float = 1.7
@export var across_height: float = 0.62
@export var across_yaw_limit_deg: float = 55.0
@export var across_fov: float = 58.0
## How far to the side of straight ahead the camera stands, radians.
@export var across_aside: float = 0.32
## How far it looks down on the face, radians.
@export var across_up: float = 0.17

@export_group("Outside")
## How fast the view swings round after the vehicle.
@export var outside_turn_rate: float = 3.6
@export var outside_fov_kick: float = 16.0
## At full pace it falls back by this part of its distance.
@export var outside_falls_back: float = 0.28
## How much of the lean of what one drives the view takes part in, from outside and from the seat.
@export var leans_with: Vector2 = Vector2(0.24, 0.45)

@export_group("Going over")
@export var blend_time: float = 0.55

var camera: Camera3D
var target: Node3D
## Its sensitivity is the player's setting for the mouse, on foot and seated.
var on_foot: OnFootCameraComponent

var _view: View = View.EYES
var _heading: float = 0.0
var _idle: float = 0.0
## The side of ACROSS that has more room.
var _side: float = -1.0
var _yaw: float = 0.0
var _pitch: float = 0.0
## Where the view came from, in the seat's space, and how far it still is.
var _from: Transform3D
var _left: float = 0.0
var _fov_before: float = 0.0


func enter() -> void:
	var sitting := Sitting.of(target)
	if sitting.seats.chase_fov > 0.0 and sitting.is_on_the_way():
		_view = View.OUTSIDE
	elif _view != View.EYES:
		_view = _get_other_view(sitting)
	_heading = _get_heading(sitting)
	_yaw = 0.0
	_pitch = 0.0
	_fov_before = camera.fov
	_start_from_here()


func exit() -> void:
	_show_votive(true)
	camera.fov = _fov_before
	on_foot.look_along(camera.global_rotation.y)


func in_fitted_cockpit() -> bool:
	if _view != View.EYES or not is_instance_valid(target):
		return false
	var seats := Sitting.of(target).seats
	return is_instance_valid(seats) and seats.cockpit_eyes.is_finite()


func update(delta: float) -> void:
	var sitting := Sitting.of(target)
	if not sitting.is_sitting():
		return
	if InputSystems.is_toggle_view_just_pressed():
		_view = _get_other_view(sitting) if _view == View.EYES else View.EYES
		_yaw = 0.0
		_pitch = 0.0
		_side = 1.0 if _get_room_across(1.0) > _get_room_across(-1.0) else -1.0
		_start_from_here()

	var look := InputSystems.get_look_delta()
	var is_across := _view == View.ACROSS
	var is_outside := _view == View.OUTSIDE
	var yaw_limit := deg_to_rad(across_yaw_limit_deg if is_across else eyes_yaw_limit_deg)
	if is_outside:
		yaw_limit = PI
		_come_back_behind(look, delta)
	_yaw = clampf(_yaw - look.x * on_foot.look_sensitivity_x
			* (-1.0 if on_foot.invert_look_x else 1.0), -yaw_limit, yaw_limit)
	var pitch_limit := deg_to_rad(25.0 if is_across else eyes_pitch_limit_deg)
	_pitch = clampf(_pitch - look.y * on_foot.look_sensitivity_y
			* (-1.0 if on_foot.invert_look_y else 1.0), -pitch_limit, pitch_limit)

	_show_votive(_view != View.EYES)
	_left = maxf(_left - delta / blend_time, 0.0)
	var part := smoothstep(0.0, 1.0, 1.0 - _left)
	_heading = lerp_angle(_heading, _get_heading(sitting), Smoothing.damp_factor(outside_turn_rate, delta))
	var seat := _get_seat(sitting)
	var view := seat.affine_inverse() * _get_outside(sitting) if is_outside else _get_view()
	camera.global_transform = seat * _from.interpolate_with(view, part)
	var fov := across_fov if is_across else eyes_fov
	if is_outside and sitting.seats.chase_fov > 0.0:
		fov = sitting.seats.chase_fov
	camera.fov = lerpf(camera.fov, fov + outside_fov_kick * sitting.seats.pace, part)
	camera.h_offset = lerpf(camera.h_offset, 0.0, part)
	camera.v_offset = lerpf(camera.v_offset, 0.0, part)


## Their own Votive hangs a hand's breadth before their eyes, and that is where the camera
## is: it would blink in and out of the picture with every breath.
func _show_votive(is_shown: bool) -> void:
	(target.get_node(^"Rig") as PersonRig).votive.visible = is_shown


## Radians to the left what one drives leans just now, nobody else's lean.
func _get_lean() -> float:
	var seats := Sitting.of(target).seats
	var vehicle := seats.get_parent() as Node3D
	return asin(clampf(vehicle.global_basis.x.y, -1.0, 1.0)) if seats.has_controls and vehicle != null else 0.0


## The camera in the seat's space, -Z along the look of whoever sits.
func _get_view() -> Transform3D:
	if _view == View.EYES:
		var roll := Basis(Vector3.BACK, _get_lean() * leans_with.y)
		var sitting := Sitting.of(target)
		if sitting.seats.cockpit_eyes.is_finite():
			# Keep the eye on the pilot's side of the canopy at full bank.
			var cockpit := _get_seat(sitting).affine_inverse() * sitting.seats.get_place(sitting.place)
			var look := Basis.from_euler(Vector3(_pitch - 0.235, _yaw, 0.0))
			return Transform3D(roll * look, cockpit * sitting.seats.cockpit_eyes)
		return Transform3D(roll * Basis.from_euler(Vector3(_pitch, _yaw, 0.0)), eyes)
	var face := Vector3(0.0, across_height, -0.1)
	var at := face + _get_way_across(_side) * _get_room_across(_side)
	return Transform3D(Basis.looking_at(face - at, Vector3.UP), at)


func _get_other_view(sitting: Sitting) -> View:
	return View.OUTSIDE if sitting.seats.has_controls else View.ACROSS


func _get_heading(sitting: Sitting) -> float:
	return sitting.seats.global_basis.get_euler().y


## Behind and above what one drives, swinging out a little in the bends.
func _get_outside(sitting: Sitting) -> Transform3D:
	var seats := sitting.seats
	var pivot := seats.global_position + Vector3.UP * seats.outside.y
	var behind_yaw: float = PI if InputSystems.is_look_behind_pressed() else 0.0
	var back := Basis.from_euler(Vector3(-0.10 + _pitch, _heading + _yaw + behind_yaw, 0.0)) * Vector3.BACK
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.3
	query.shape = probe
	query.collision_mask = CollisionLayers.CAMERA_OCCLUSION
	query.transform = Transform3D(Basis.IDENTITY, pivot)
	var away := seats.outside.x * (1.0 + outside_falls_back * seats.pace)
	query.motion = back * away
	var vehicle := seats.get_parent() as CollisionObject3D
	if vehicle != null:
		query.exclude = [vehicle.get_rid()]
	var room: float = camera.get_world_3d().direct_space_state.cast_motion(query)[0]
	var at := pivot + back * maxf(away * room, 1.0)
	return Transform3D(Basis.looking_at(pivot - at, Vector3.UP) * Basis(Vector3.BACK, _get_lean() * leans_with.x), at)


## Nobody has touched the mouse for a while and it goes: look ahead again.
func _come_back_behind(look: Vector2, delta: float) -> void:
	_idle = 0.0 if look.length_squared() > 0.0 else _idle + delta
	var sitting := Sitting.of(target)
	if _idle > 1.2 and sitting.seats.pace > 0.05:
		_yaw = lerp_angle(_yaw, 0.0, Smoothing.damp_factor(2.5, delta))
		_pitch = lerpf(_pitch, 0.0, Smoothing.damp_factor(2.5, delta))


## From the face to the camera, a little to one side or the other.
func _get_way_across(side: float) -> Vector3:
	return Basis.from_euler(Vector3(across_up + _pitch, _yaw + across_aside * side, 0.0)) * Vector3.FORWARD


## How far across there is room, in the seat's space: a bus is narrow.
func _get_room_across(side: float) -> float:
	var seat := _get_seat(Sitting.of(target))
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.16
	query.shape = probe
	query.collision_mask = CollisionLayers.WALL
	query.transform = Transform3D(Basis.IDENTITY, seat * Vector3(0.0, across_height, -0.1))
	query.motion = seat.basis * _get_way_across(side) * across_distance
	return across_distance * camera.get_world_3d().direct_space_state.cast_motion(query)[0]


func _start_from_here() -> void:
	var sitting := Sitting.of(target)
	_from = _get_seat(sitting).affine_inverse() * camera.global_transform
	# A continuous dolly into a closed cockpit would pass through the roof.
	_left = 0.0 if sitting.seats.cockpit_eyes.is_finite() else 1.0


## Without the lean of a sloping floor.
func _get_seat(sitting: Sitting) -> Transform3D:
	var seat := sitting.seats.get_place(sitting.place)
	return Transform3D(Basis(Vector3.UP, seat.basis.get_euler().y), seat.origin)

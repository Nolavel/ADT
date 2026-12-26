# =============================================================================
# flight_camera_component.gd — FlightCameraComponent: the camera behind the player in a
# tube (TubeFlight).
#
# It is where the player was a moment ago, so it goes round every bend inside the glass,
# and looks to where the player will be. The mouse looks about from there; let alone it
# comes back to the way ahead. V: from outside, over the glass.
#
# Like SeatedCameraComponent it writes the camera in the physics tick, and the camera draws
# it by the room that moves (camera_follow.gd).
# =============================================================================
extends Node
class_name FlightCameraComponent

@export_group("Inside")
@export var behind: float = 2.35
@export var above: float = 0.4
@export var looks_ahead: float = 8.0
@export var fov: float = 72.0
@export var fov_kick: float = 15.0

@export_group("Outside")
@export var outside: Vector3 = Vector3(2.6, 2.3, 4.6)

@export_group("Look")
@export var yaw_limit_deg: float = 150.0
@export var pitch_limit_deg: float = 70.0
## Seconds without the mouse until it comes back, and how fast it does.
@export var comes_back_after: float = 1.3
@export var comes_back: float = 2.2
## How far it lies over with the player in a bend, as a part of that.
@export var banks: float = 0.35

@export_group("Going over")
@export var blend_time: float = 0.6
@export var follows: float = 14.0

## Set by camera_follow.gd.
var camera: Camera3D
var target: Node3D
var on_foot: OnFootCameraComponent

var _is_outside: bool = false
var _yaw: float = 0.0
var _pitch: float = 0.0
var _idle: float = 0.0
var _aim: Vector3
var _bank: float = 0.0
## From where the camera was, in the frame of the flight, over to the view.
var _from: Transform3D
var _left: float = 0.0
var _fov_before: float = 0.0


func enter() -> void:
	_yaw = 0.0
	_pitch = 0.0
	_bank = 0.0
	_fov_before = camera.fov
	_show_votive(false)
	_start_from_here()
	var flight := _get_flight()
	_aim = flight.look(looks_ahead).origin - flight.look(-behind).origin


func exit() -> void:
	_show_votive(true)
	camera.fov = _fov_before
	on_foot.look_along(camera.global_rotation.y)


func update(delta: float) -> void:
	var flight := _get_flight()
	if flight == null:
		return
	if InputSystems.is_toggle_view_just_pressed():
		_is_outside = not _is_outside
		_start_from_here()
	_look_about(delta)

	var from := flight.look(-behind)
	var here := flight.look(0.0)
	var eye := here * outside if _is_outside else from.origin + from.basis.y * above
	var to := flight.look(looks_ahead * (0.5 if _is_outside else 1.0)).origin
	_aim = _aim.lerp(to - eye, Smoothing.damp_factor(follows, delta))
	_bank = lerpf(_bank, flight.get_bank() * banks, Smoothing.damp_factor(4.0, delta))
	var up := from.basis.y.rotated(-from.basis.z, _bank)
	var view := Transform3D(Basis.looking_at(_aim, up) * Basis.from_euler(Vector3(_pitch, _yaw, 0.0)), eye)

	_left = maxf(_left - delta / blend_time, 0.0)
	var part := smoothstep(0.0, 1.0, 1.0 - _left)
	camera.global_transform = here * _from.interpolate_with(here.affine_inverse() * view, part)
	camera.fov = lerpf(camera.fov, fov + fov_kick * flight.pace, Smoothing.damp_factor(5.0, delta))
	camera.h_offset = lerpf(camera.h_offset, 0.0, part)
	camera.v_offset = lerpf(camera.v_offset, 0.0, part)


func _look_about(delta: float) -> void:
	var by := InputSystems.get_look_delta()
	_idle = 0.0 if by.length_squared() > 0.0 else _idle + delta
	var yaw_limit := deg_to_rad(yaw_limit_deg)
	var pitch_limit := deg_to_rad(pitch_limit_deg)
	_yaw = clampf(_yaw - by.x * on_foot.look_sensitivity_x
			* (-1.0 if on_foot.invert_look_x else 1.0), -yaw_limit, yaw_limit)
	_pitch = clampf(_pitch - by.y * on_foot.look_sensitivity_y
			* (-1.0 if on_foot.invert_look_y else 1.0), -pitch_limit, pitch_limit)
	if _idle > comes_back_after:
		_yaw = lerpf(_yaw, 0.0, Smoothing.damp_factor(comes_back, delta))
		_pitch = lerpf(_pitch, 0.0, Smoothing.damp_factor(comes_back, delta))


func _show_votive(is_shown: bool) -> void:
	(target.get_node(^"Rig") as PersonRig).votive.visible = is_shown


func _start_from_here() -> void:
	var flight := _get_flight()
	if flight != null:
		_from = flight.look(0.0).affine_inverse() * camera.global_transform
	_left = 1.0


func _get_flight() -> TubeFlight:
	return TubeFlight.flying(target)

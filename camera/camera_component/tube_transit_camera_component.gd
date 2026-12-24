# =============================================================================
# tube_transit_camera_component.gd — TubeTransitCameraComponent
#
# Observation camera for PlayerState.Mode.TUBE_TRANSIT. Tracks the riding
# player/pod smoothly along the pneumatic tube spline while letting the player
# look around freely via InputSystems.get_look_delta() (no direct Input.* calls).
# =============================================================================
extends Node
class_name TubeTransitCameraComponent

@export var look_sensitivity: float = 1.0
@export var pitch_limit_deg: float = 75.0
@export var follow_distance: float = 8.5
@export var follow_height: float = 2.6
@export var follow_smoothing: float = 10.0

var camera: Camera3D
var target: Node3D

var _yaw: float = 0.0
var _pitch: float = -0.12
var _current_focus: Vector3 = Vector3.ZERO


func setup() -> void:
	pass


func enter() -> void:
	if is_instance_valid(target):
		_current_focus = target.global_position
	if is_instance_valid(camera):
		_yaw = camera.global_rotation.y
		_pitch = clampf(camera.global_rotation.x,
				deg_to_rad(-pitch_limit_deg), deg_to_rad(pitch_limit_deg))


func exit() -> void:
	pass


func update(delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(target):
		return

	var look_delta: Vector2 = InputSystems.get_look_delta()
	_yaw -= look_delta.x * look_sensitivity
	_pitch = clampf(_pitch - look_delta.y * look_sensitivity,
			deg_to_rad(-pitch_limit_deg), deg_to_rad(pitch_limit_deg))

	var smooth_t: float = 1.0 - exp(-follow_smoothing * delta)
	_current_focus = _current_focus.lerp(target.global_position, smooth_t)

	var rot_basis: Basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var offset: Vector3 = rot_basis * Vector3(0.0, follow_height, follow_distance)
	camera.global_position = _current_focus + offset
	camera.look_at(_current_focus, Vector3.UP)

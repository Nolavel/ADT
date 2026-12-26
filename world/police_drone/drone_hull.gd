# =============================================================================
# drone_hull.gd — DroneHull: what one sees of a police drone, and what its face does.
#
# It is the node DroneBase turns to what the drone looks at. The model comes from Blender
# (tools/coachwork/drone.py). Nothing is decided here, it only shows what has been: the eye
# goes where the drone looks or where its spotlight points, the engines lean into its flight,
# their lamps burn when the light bar does, and all of it goes dark once it is shot down.
#
# THE GAZE COMES FIRST. A drone that only watches (OBSERVE) has no light on
# (docs/NPC_REACTIONS.md, 4a), so an eye that stays on somebody is all the warning they get.
# On patrol it wanders, and one can tell the two apart.
# =============================================================================
extends Node3D
class_name DroneHull

## Up to here it has its lines, farther off its outline will do, metres. As in the scene.
const LINES: float = 60.0
## The middle of the blue lamp on its flank (HoverFleet.make_outline_finish).
const BEACON_AT: Vector3 = Vector3(0.625, 0.03, 0.105)

## The socket looks a little down. So far round its axis the eye turns, radians.
const SOCKET_DOWN: float = 0.314
const EYE_TURNS: float = 0.9
const EYE_SPEED: float = 9.0
## Whoever it looks at stands on the ground: it looks them in the chest, metres.
const CHEST: float = 1.2
## Between one glance and the next, on patrol, seconds.
const GLANCES: Vector2 = Vector2(0.7, 2.4)

## The lens, when nothing shines out of it, and when the spotlight does.
const LENS: Vector2 = Vector2(0.1, 1.5)
## A lamp of the light bar that is not on.
const LAMP_OUT: float = 0.05

## Radians for each metre a second.
const ENGINES_LEAN: float = 0.05
const HULL_LEANS: float = 0.013
const MOST_LEAN: float = 0.65
## How much the two of them differ in a turn, radians for each radian a second.
const TURNS_BY: float = 0.12
const SPEED_OF_LEANING: float = 5.0
## Shot down, it comes to lie on one foot and one engine, while the other engine hangs:
## how far it has rolled over then, and how low its middle is in the ball one collides with.
const ROLLS: float = 0.57
const LIES: float = -0.17
const HANGS: float = -1.15
## Seconds from then on. After that nothing on it moves any more.
const DIES_IN: float = 4.0

## What one sees of its spotlight in the air, metres, and how far that opens, degrees
## (PatrolDroneController.spotlight_angle_deg).
const BEAM: float = 9.0
const WIDE_OPEN: float = 20.0
const LENS_WIDE: float = 0.05
const HAZE: float = 0.4

var _age: float = randf() * 60.0
var _dead_for: float = 0.0
var _yaw: float = 0.0
var _glance: Vector3 = Vector3.FORWARD
var _until_glance: float = 0.0
var _falls_to: float = 1.0 if randf() < 0.5 else -1.0
var _lamps: Vector2 = -Vector2.ONE
var _open: float = -1.0
## As wide at its end as it is long, before it is scaled.
var _beam: SearchlightBeam = null

static var _outline: ShaderMaterial = null

@onready var _drone: DroneBase = get_parent() as DroneBase
@onready var _spotlight: SpotLight3D = $Spotlight
@onready var _red: Light3D = $LightBarRed
@onready var _blue: Light3D = $LightBarBlue
@onready var _hull: Node3D = $Hull
@onready var _eye: MeshInstance3D = $Hull/Eye
@onready var _left: MeshInstance3D = $Hull/Left
@onready var _right: MeshInstance3D = $Hull/Right
@onready var _far: MeshInstance3D = $Hull/Far


func _ready() -> void:
	## After the one who decides and the body that flies.
	process_physics_priority = 1
	if _outline == null:
		_outline = HoverFleet.make_outline_finish(Vector2.ZERO, BEACON_AT)
	for part: MeshInstance3D in _hull.get_children():
		HoverFleet.dress(part, BrpdCruiser.COAT, LINES, AABB())
		if part != _far:
			part.visibility_range_end = LINES
	_far.visibility_range_begin = LINES
	_far.material_override = _outline
	_yaw = global_rotation.y
	_beam = SearchlightBeam.new(LENS_WIDE / tan(deg_to_rad(WIDE_OPEN)), BEAM, BEAM)
	_spotlight.add_child(_beam)


func _physics_process(delta: float) -> void:
	_age += delta
	if _drone.is_destroyed():
		_die(delta)
		return
	_lean(delta)
	_turn_eye(delta)
	_light_lamps()


func _lean(delta: float) -> void:
	var going := global_basis.inverse() * _drone.velocity
	var turning := angle_difference(_yaw, global_rotation.y) / delta
	_yaw = global_rotation.y
	var part := Smoothing.damp_factor(SPEED_OF_LEANING, delta)
	var lean := going.z * ENGINES_LEAN
	for side: float in [-1.0, 1.0]:
		var engine := _left if side < 0.0 else _right
		var idle := sin(_age * 1.9 + side) * 0.05
		engine.rotation.x = lerpf(engine.rotation.x,
				clampf(lean - side * turning * TURNS_BY + idle, -MOST_LEAN, MOST_LEAN), part)
	_hull.rotation.x = lerpf(_hull.rotation.x, going.z * HULL_LEANS, part)
	_hull.rotation.z = lerpf(_hull.rotation.z, -going.x * HULL_LEANS, part)
	_hull.position.y = sin(_age * 1.3) * 0.025


func _turn_eye(delta: float) -> void:
	var look := _glance
	var target := _drone.get_look_target()
	if _spotlight.visible:
		look = _hull.global_basis.inverse() * -_spotlight.global_basis.z
	elif _drone.is_looking_around or target == Vector3.INF:
		_until_glance -= delta
		if _until_glance <= 0.0:
			_until_glance = randf_range(GLANCES.x, GLANCES.y)
			_glance = Vector3(randf_range(-0.7, 0.7), randf_range(-0.9, -0.1), -1.0)
	else:
		look = _hull.global_basis.inverse() * (target + Vector3.UP * CHEST - _eye.global_position)
	_aim_eye(look, delta)


## In the hull's own space, and no farther than the socket lets it.
func _aim_eye(look: Vector3, delta: float) -> void:
	var axis := Vector3(0.0, -sin(SOCKET_DOWN), -cos(SOCKET_DOWN))
	look = look.normalized()
	var angle := axis.angle_to(look)
	if angle > EYE_TURNS:
		look = axis.slerp(look, EYE_TURNS / angle)
	_eye.basis = _eye.basis.orthonormalized().slerp(
			Basis.looking_at(look), Smoothing.damp_factor(EYE_SPEED, delta))


func _light_lamps() -> void:
	var lamps := Vector2(1.0 if _red.visible else LAMP_OUT, 1.0 if _blue.visible else LAMP_OUT)
	if lamps != _lamps:
		_lamps = lamps
		for part: MeshInstance3D in [_left, _right, _far]:
			part.set_instance_shader_parameter(&"beacons", lamps)
	## PatrolDroneController opens and shuts the spotlight.
	var width := tan(deg_to_rad(_spotlight.spot_angle)) if _spotlight.visible else 0.0
	var open := clampf(width / tan(deg_to_rad(WIDE_OPEN)), 0.0, 1.0)
	if absf(open - _open) < 0.002:
		return
	_open = open
	for part: MeshInstance3D in [_eye, _far]:
		part.set_instance_shader_parameter(&"power", lerpf(LENS.x, LENS.y, open))
	_beam.haze = HAZE * open
	_beam.scale = Vector3(maxf(width, 0.01), maxf(width, 0.01), 1.0)


func _die(delta: float) -> void:
	if _dead_for == 0.0:
		for part: MeshInstance3D in _hull.get_children():
			part.set_instance_shader_parameter(&"power", 0.0)
			part.set_instance_shader_parameter(&"beacons", Vector2.ZERO)
	_dead_for += delta
	var part := Smoothing.damp_factor(SPEED_OF_LEANING, delta)
	for side: float in [-1.0, 1.0]:
		var engine := _left if side < 0.0 else _right
		engine.rotation.x = lerpf(engine.rotation.x, 0.0 if side == _falls_to else HANGS, part)
	_hull.rotation = _hull.rotation.lerp(Vector3(0.0, 0.0, -_falls_to * ROLLS), part)
	_hull.position.y = lerpf(_hull.position.y, LIES, part)
	_aim_eye(Vector3.DOWN, delta)
	if _dead_for > DIES_IN:
		set_physics_process(false)

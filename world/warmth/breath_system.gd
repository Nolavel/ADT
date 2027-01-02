# =============================================================================
# breath_system.gd — BreathSystem, a WORLD_SYSTEM_SCRIPTS entry (world.gd): in the cold one
# sees everybody breathe, the player as well.
#
# One MultiMesh, one draw call. A breath is written once, when it is let out, and the shader
# (vfx/shaders/breath.gdshader) does the rest: it stays behind while its owner walks on.
# =============================================================================
extends MultiMeshInstance3D
class_name BreathSystem

const SHADER: Shader = preload("res://vfx/shaders/breath.gdshader")
const PLACES: int = 48
## Nobody farther from the eye than this is worth one, metres.
const SEEN: float = 16.0
const LOOKS_EVERY: float = 0.2
## Seconds from one breath to the next, at rest and out of breath.
const PACE: Vector2 = Vector2(3.4, 1.3)
const LASTS: float = 1.7
const SIZE: Vector2 = Vector2(0.34, 0.46)
## From the middle of the eyes down and ahead to the mouth.
const MOUTH: Vector3 = Vector3(0.0, -0.07, -0.05)
const RUNS_AT: float = 4.5

var _crowd: CrowdSystem = null
var _player: CharacterBody3D = null
var _now: float = 0.0
var _until_look: float = 0.0
var _next: int = 0
## By person: when the next breath is due.
var _due: Dictionary[int, float] = {}
var _material: ShaderMaterial = null


func _ready() -> void:
	name = "Breath"
	var quad := QuadMesh.new()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = PLACES
	for i in PLACES:
		multimesh.set_instance_custom_data(i, Color(-100.0, 1.0, 0.0, 0.0))
	## It is wherever the player is.
	custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func on_world_ready(context: WorldContext) -> void:
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_player = get_tree().get_first_node_in_group(&"player") as CharacterBody3D


func _process(delta: float) -> void:
	_now += delta
	_material.set_shader_parameter(&"now", _now)
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = LOOKS_EVERY
	var camera := get_viewport().get_camera_3d()
	if camera == null or not Warmth.shows_breath(camera.global_position):
		return
	if is_instance_valid(_player) and _player.visible and not is_instance_valid(PlayerState.current_hover):
		_breathe(_player, Warmth.shows_breath(_player.global_position))
	if _crowd == null:
		return
	for body in _crowd.get_bodies_out():
		if body.global_position.distance_squared_to(camera.global_position) < SEEN * SEEN:
			_breathe(body, body.get_health() > 0.0)
	if _due.size() > PLACES * 4:
		_due.clear()


func _breathe(who: CharacterBody3D, does: bool) -> void:
	var id := who.get_instance_id()
	var haste := clampf(who.velocity.length() / RUNS_AT, 0.0, 1.0)
	if who == _player:
		haste = maxf(haste, (_player.get_node(^"NervesComponent") as NervesComponent).tension)
	if not _due.has(id):
		_due[id] = _now + randf() * PACE.x
	if _now < _due[id] or not does:
		return
	_due[id] = _now + lerpf(PACE.x, PACE.y, haste) * randf_range(0.85, 1.15)
	var ahead: Vector3 = who.call(&"get_facing_direction")
	var facing := Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z).normalized(), Vector3.UP)
	## Whoever sits on their heels breathes down there, so ask the head and not the height.
	var anchor := IrisScanEffectSystem.resolve_eye_anchor(who)
	var eyes: Vector3 = anchor.global_position if anchor != null else who.global_position + Vector3.UP * float(who.call(&"get_eye_height"))
	## Whoever walks has gone on by the time it shows.
	var at := eyes + facing * MOUTH + Vector3(who.velocity.x, 0.0, who.velocity.z) * 0.12
	multimesh.set_instance_transform(_next, Transform3D(facing, at))
	multimesh.set_instance_custom_data(_next, Color(_now, LASTS * lerpf(1.0, 0.7, haste), randf_range(SIZE.x, SIZE.y), randf()))
	_next = (_next + 1) % PLACES

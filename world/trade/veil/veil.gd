# =============================================================================
# veil.gd — Veil: a curtain of light in the doorway of a hall of the Glare.
#
# One walks through it and is clean and whole. Nobody asks and nobody looks at one. Above the clouds
# cloth does not keep a stain in the first place: it is there for what comes up from below. It has read
# the eye, and what it took off him it has read as well. Whose blood that was the city knows from
# then on, and lays it beside his name (EyeLog).
#
# When somebody has been struck near by it is a wall for a while (GlareHall.shut_in()).
#
# The origin is the middle of the sill, one walks along Z.
# =============================================================================
extends Node3D
class_name Veil

const SIZE: Vector2 = Vector2(2.7, 3.1)
const SHADER: Shader = preload("res://vfx/shaders/veil.gdshader")
const IDLE: Color = Color(0.75, 0.93, 1.0)
const NEAR: float = 14.0
const LOOK_TICKS: int = 12
const FLASHES: float = 1.1

var _reader := IrisAccess.new()
var _look := ShaderMaterial.new()
var _player: CharacterBody3D = null
var _was: Vector3 = Vector3.INF
var _flash: float = 0.0
var _wall := CollisionShape3D.new()


func _ready() -> void:
	name = "Veil"
	var curtain := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SIZE
	_look.shader = SHADER
	_look.set_shader_parameter(&"tint", IDLE)
	curtain.mesh = quad
	curtain.material_override = _look
	curtain.position.y = SIZE.y * 0.5
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.visibility_range_end = 60.0
	add_child(curtain)
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE.x, SIZE.y, 0.16)
	_wall.shape = box
	_wall.position.y = SIZE.y * 0.5
	_wall.disabled = true
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_child(_wall)
	add_child(body)
	_reader.price = IrisRecords.FARES.veil
	_reader.label = IrisAccess.make_sign("", 0.0016, 20.0)
	_reader.label.position = Vector3(0.0, SIZE.y + 0.14, 0.06)
	_reader.add_child(_reader.label)
	add_child(_reader)


func bar(is_barred: bool) -> void:
	_wall.disabled = not is_barred
	_look.set_shader_parameter(&"tint", IrisAccess.BAD if is_barred else IDLE)
	_look.set_shader_parameter(&"flash", 1.0 if is_barred else 0.0)
	if is_barred:
		SoundSystems.play_at(&"curtain_drops", global_position)


func say(what: String) -> void:
	_reader.say(what, IrisAccess.BAD, 1.2)


func _physics_process(delta: float) -> void:
	if _was == Vector3.INF and (Engine.get_physics_frames() + get_instance_id()) % LOOK_TICKS != 0:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if _player == null or _player.global_position.distance_to(global_position) > NEAR:
		_was = Vector3.INF
		return
	var at := global_transform.affine_inverse() * _player.global_position
	if _was != Vector3.INF and _was.z * at.z <= 0.0 and absf(at.x) < SIZE.x * 0.5 and absf(at.y) < SIZE.y \
			and absf(at.z - _was.z) < 1.0:
		_pass()
	_was = at
	if _flash > 0.0:
		_flash = maxf(_flash - delta / FLASHES, 0.0)
		_look.set_shader_parameter(&"flash", _flash)
		if _flash == 0.0:
			_look.set_shader_parameter(&"tint", IDLE)


func _pass() -> void:
	var wounds := _player.get_node(^"WoundsComponent") as WoundsComponent
	if wounds.blood <= 0.0 and not wounds.is_hurt():
		return
	_flash = 1.0
	if _reader.read(_player) != IrisRecords.Answer.PASS:
		_look.set_shader_parameter(&"tint", IrisAccess.BAD)
		return
	if wounds.is_others:
		(get_tree().get_first_node_in_group(EyeLog.GROUP) as EyeLog).note_blood(_player.get_actor_id())
	wounds.clean()
	wounds.mend(1.0)

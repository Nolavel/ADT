# =============================================================================
# votive_news.gd — VotiveNews: how the player learns that the city looks for him (OnAir).
#
# There are no stars and nothing in the HUD. On X, when he comes into the city, and whenever it changes, the card of
# himself unfolds (StandingCard), and above it the notice if there is one.
# What he wears at his temple shows everybody
# what is on the air, and so it shows him as well: it unfolds by itself, red, for as long as it takes to
# see what was done, what is paid and what he is known by, and folds up. From then on its lens burns red for as
# long as somebody here could know him as he looks now. With the carbine put away that may be over at once.
# =============================================================================
extends Node3D
class_name VotiveNews

const SHADER: Shader = preload("res://vfx/shaders/votive_news.gdshader")
const FAN: Shader = preload("res://vfx/shaders/diegetic_votive_fan.gdshader")
const SIZE: Vector2 = Vector2(0.60, 0.3375)
const COLOR: Color = Color(1.0, 0.17, 0.09)
## On the picture, as parts of it: beside his head, where the inventory unfolds too, and how high.
const AT: Vector2 = Vector2(0.715, 0.33)
const HIGH: float = 0.27
const AWAY: float = 1.5
const UNFOLDS: float = 0.34
const STAYS: float = 2.6
const FOLDS: float = 0.26
## Between the notice and the card under it, as it is measured on them.
const GAP: float = 0.014

var _player: CharacterBody3D = null
var _glass := MeshInstance3D.new()
var _fan := MeshInstance3D.new()
var _glass_look := ShaderMaterial.new()
var _fan_look := ShaderMaterial.new()
var _card := StandingCard.new()
var _tween: Tween = null
var _is_on_air: bool = false
var _can_be_known: bool = false
## Something has come in while he could not see it.
var _waits: bool = false
## The card is to be shown: he has just come, or nobody looks for him any more.
var _card_waits: bool = true
## Writes the card, see OnAir.
var write_card: Callable


func _ready() -> void:
	name = "VotiveNews"
	process_priority = 100
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.subdivide_width = 8
	_glass_look.shader = SHADER
	_glass_look.render_priority = 20
	_fan_look.shader = FAN
	_fan_look.set_shader_parameter(&"beam_color", COLOR)
	_fan_look.set_shader_parameter(&"intensity", 0.34)
	_glass.mesh = quad
	_glass.material_override = _glass_look
	_fan.material_override = _fan_look
	for part: MeshInstance3D in [_glass, _fan]:
		part.top_level = true
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		part.layers = VotiveCamera.FOR_HIS_EYES
		part.hide()
		add_child(part)
	_card.top_level = true
	_card.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_card)
	InputSystems.status_pressed.connect(show_card)
	set_process(false)


func follow(player: CharacterBody3D) -> void:
	_player = player


## Asked four times a second: whether he is on the air where he stands, whether there is something he has not
## been shown yet, and whether anybody could know him by what is shown.
func tell(is_on_air: bool, is_new: bool, can_be_known: bool) -> void:
	## Coming to where he is known already is news as well.
	_waits = (_waits or is_new or not _is_on_air) and is_on_air
	_card_waits = _card_waits or _is_on_air and not is_on_air
	_is_on_air = is_on_air
	if can_be_known != _can_be_known:
		_can_be_known = can_be_known
		_get_votive().set_on_air(can_be_known)
		if not can_be_known:
			SoundSystems.play(&"off_air")
	if (_waits or _card_waits) and not InputSystems.has_ui_overlay() and not Blackout.is_going_on() and not _player.is_dead():
		if _waits:
			SoundSystems.play(&"on_air")
		_waits = false
		_card_waits = false
		_unfold()


## As soon as he can see it.
func show_card() -> void:
	_card_waits = true


func is_unfolded() -> bool:
	return _card.visible


func get_card() -> StandingCard:
	return _card


func _unfold() -> void:
	if _tween != null:
		_tween.kill()
	write_card.call(_card)
	_fan_look.set_shader_parameter(&"beam_color", COLOR if _is_on_air else _card.get_color())
	_glass.visible = _is_on_air
	_fan.show()
	set_process(true)
	_tween = create_tween()
	_tween.tween_method(_set_deploy, 0.0, 1.0, UNFOLDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_interval(STAYS)
	_tween.tween_method(_set_deploy, 1.0, 0.0, FOLDS).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_fold)


func _fold() -> void:
	_glass.hide()
	_card.set_deploy(0.0)
	_fan.hide()
	set_process(false)


func _set_deploy(part: float) -> void:
	_glass_look.set_shader_parameter(&"deploy", part)
	_card.set_deploy(part)
	_fan_look.set_shader_parameter(&"deploy", part)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if InputSystems.has_ui_overlay() and _tween != null:
		_tween.kill()
		_fold()
		return
	_glass.global_transform = get_place(camera, AT, HIGH / SIZE.y)
	## Alone it stands where the notice would.
	_card.global_transform = _glass.global_transform.translated_local(Vector3.DOWN * ((SIZE.y + StandingCard.SIZE.y) * 0.5 + GAP)) \
			if _is_on_air else _glass.global_transform
	var lens := _get_votive().get_lens_position()
	_fan.visible = not camera.is_position_behind(lens) and lens.distance_to(_glass.global_position) < 4.0
	if _fan.visible:
		_fan.global_transform = Transform3D.IDENTITY
		_fan.mesh = draw_fan(lens, _glass.global_transform, SIZE if _is_on_air else StandingCard.SIZE)


## Where something hangs before the camera: `at` as parts of the picture, a metre of it `high` as part of the height.
## By the angle and not by points of the screen: the picture of the world may have others than the HUD.
static func get_place(camera: Camera3D, at: Vector2, high: float, turned: float = -0.24) -> Transform3D:
	var screen := camera.get_viewport().get_visible_rect().size
	var tall := 2.0 * AWAY * tan(deg_to_rad(camera.fov) * 0.5)
	var place := Vector3((at.x - 0.5) * tall * screen.x / screen.y + camera.h_offset, (0.5 - at.y) * tall + camera.v_offset, -AWAY)
	return Transform3D(camera.global_basis.orthonormalized() * Basis(Vector3.UP, turned) * Basis.from_scale(Vector3.ONE * high * tall),
			camera.global_transform * place)


## Light out of the lens to the four corners of a thing of that size.
static func draw_fan(from: Vector3, glass: Transform3D, size: Vector2) -> ArrayMesh:
	var half := size * Vector2(0.48, 0.46)
	var corners: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		corners.append(glass * Vector3(corner.x * half.x, corner.y * half.y, 0.0))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		surface.set_uv(Vector2(0.5, 0.0))
		surface.add_vertex(from)
		surface.set_uv(Vector2(0.0, 1.0))
		surface.add_vertex(corners[i])
		surface.set_uv(Vector2(1.0, 1.0))
		surface.add_vertex(corners[(i + 1) % 4])
	return surface.commit()


func _get_votive() -> VotiveProjector:
	return (_player.get_node(^"Rig") as PersonRig).votive

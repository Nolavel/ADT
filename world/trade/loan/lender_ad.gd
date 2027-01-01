# =============================================================================
# lender_ad.gd — LenderAd: one advertisement of the lenders, out of his own Votive (Lenders).
#
# It hangs before the camera as the notices do (VotiveNews), but it is not put where it would be out of the way.
# =============================================================================
extends Node3D
class_name LenderAd

signal closed()

const SHADER: Shader = preload("res://vfx/shaders/lender_ad.gdshader")
const SIZE: Vector2 = Vector2(0.60, 0.3375)
const UNFOLDS: float = 0.3
const FOLDS: float = 0.18

var _player: CharacterBody3D = null
var _glass := MeshInstance3D.new()
var _fan := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _fan_look := ShaderMaterial.new()
var _lines: Array[Label3D] = []
var _tween: Tween = null
var _at: Vector2
var _high: float


func _ready() -> void:
	process_priority = 101
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.subdivide_width = 8
	_look.shader = SHADER
	_look.set_shader_parameter(&"ratio", SIZE.x / SIZE.y)
	_look.render_priority = 30
	_glass.mesh = quad
	_glass.material_override = _look
	_fan_look.shader = VotiveNews.FAN
	_fan_look.set_shader_parameter(&"beam_color", PledgeBuyer.PINK)
	_fan_look.set_shader_parameter(&"intensity", 0.3)
	_fan.material_override = _fan_look
	for part: MeshInstance3D in [_glass, _fan]:
		part.top_level = true
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(part)
	_lines = [_add_line(-0.055, 0.00062, UiTheme.font_body_bold()), _add_line(-0.103, 0.00034, UiTheme.font_body_bold()), _add_line(-0.143, 0.00024, UiTheme.font_body_bold())]
	_lines[1].modulate = Color(1.0, 0.72, 0.86)
	_lines[2].modulate = Color(1.0, 0.55, 0.76)
	VotiveCamera.keep_out(self)
	hide()
	_glass.hide()
	_fan.hide()
	set_process(false)


## `at` and `high` are parts of the picture, `solid` how much of what is behind it one does not see.
func unfold(player: CharacterBody3D, says: PackedStringArray, at: Vector2, high: float, stays: float, solid: float) -> void:
	_look.set_shader_parameter(&"solid", solid)
	_player = player
	_at = at
	_high = high
	_lines[0].text = says[0]
	_lines[1].text = says[1]
	_lines[2].text = "%s   CLOSE" % GameSettings.format_action_label(&"status", InputSystems.using_gamepad)
	_glass.show()
	show()
	set_process(true)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_deploy, 0.0, 1.0, UNFOLDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_interval(stays)
	_tween.tween_callback(fold)


func is_unfolded() -> bool:
	return is_processing()


func fold() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_deploy, 1.0, 0.0, FOLDS).set_ease(Tween.EASE_IN)
	_tween.tween_callback(vanish)


func vanish() -> void:
	if _tween != null:
		_tween.kill()
	_glass.hide()
	_fan.hide()
	set_process(false)
	closed.emit()


func get_texts() -> Array:
	return _lines.map(func(line: Label3D) -> String: return line.text)


func _set_deploy(part: float) -> void:
	_look.set_shader_parameter(&"deploy", part)
	_fan_look.set_shader_parameter(&"deploy", part)
	for line in _lines:
		line.transparency = 1.0 - smoothstep(0.7, 1.0, part)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if InputSystems.has_ui_overlay():
		vanish()
		return
	_glass.global_transform = VotiveNews.get_place(camera, _at, _high / SIZE.y, (0.5 - _at.x) * 1.1)
	var lens := (_player.get_node(^"Rig") as PersonRig).votive.get_lens_position()
	_fan.visible = not camera.is_position_behind(lens) and lens.distance_to(_glass.global_position) < 4.0
	if _fan.visible:
		_fan.global_transform = Transform3D.IDENTITY
		_fan.mesh = VotiveNews.draw_fan(lens, _glass.global_transform, SIZE)


func _add_line(y: float, pixel: float, font: Font) -> Label3D:
	var line := Label3D.new()
	line.font = font
	line.font_size = 88
	line.pixel_size = pixel
	line.outline_size = 0
	line.shaded = false
	line.no_depth_test = true
	line.render_priority = 31
	line.outline_render_priority = 30
	line.position = Vector3(0.0, y, 0.006)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.add_child(line)
	return line

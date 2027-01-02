# =============================================================================
# standing_card.gd — StandingCard: who he is at the moment, and whether anybody looks for him.
#
# A card of light out of his own Votive (VotiveNews unfolds and places it): the name the city
# reads in his eye, what is on that eye, and one line on how he stands. The line has three
# answers and a colour each, so that it can be told from the corner of the eye:
# nobody looks for him, somebody is looked for and he does not look like that, or it is him.
# =============================================================================
extends Node3D
class_name StandingCard

enum Standing { NOBODY, NOT_LIKE_HIM, HIM }

const SIZE: Vector2 = Vector2(0.60, 0.205)
## It grows by that for each line on what he has pawned and what he owes.
const ROOM: float = 0.032
const NEEDLE: Vector3 = Vector3(0.034, 0.062, 0.002)
const NEEDLE_AT: Vector3 = Vector3(0.245, 0.045, 0.003)
const SHADER: Shader = preload("res://vfx/shaders/standing_card.gdshader")
const COLORS: Dictionary[Standing, Color] = {
	Standing.NOBODY: Color(0.45, 0.88, 0.94), Standing.NOT_LIKE_HIM: Color(1.0, 0.68, 0.24), Standing.HIM: Color(1.0, 0.24, 0.14),
}
const LINES: Dictionary[Standing, String] = {
	Standing.NOBODY: "NOBODY LOOKS FOR YOU", Standing.NOT_LIKE_HIM: "NOT KNOWN TO BE YOU", Standing.HIM: "THEY LOOK FOR YOU",
}
## By what somebody is known, in the order of AirNotice.Known.
const KNOWN: Array[String] = ["SOMEBODY", "WHAT WAS IN HAND", "THE CARBINE", "YOUR FACE"]
const PAPER: Color = Color(0.97, 0.95, 0.90)

var _needle_look := StandardMaterial3D.new()
var _plate := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _name_line: Label3D = null
var _purse_line: Label3D = null
var _standing_line: Label3D = null
var _reason_line: Label3D = null
var _pledge_line: Label3D = null
## Turns to where he was told to go, for as long as he looks at the card.
var _needle := MeshInstance3D.new()
var _reader: Node3D = null
var _goal: Vector3 = Vector3.INF


func _ready() -> void:
	name = "StandingCard"
	var quad := QuadMesh.new()
	quad.size = SIZE
	_look.shader = SHADER
	_look.render_priority = 20
	_plate.mesh = quad
	_plate.material_override = _look
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plate)
	_name_line = _add_line(0.066, 0.00052, UiTheme.font_body_bold())
	_purse_line = _add_line(0.021, 0.00030, UiTheme.font_body_bold())
	_standing_line = _add_line(-0.029, 0.00041, UiTheme.font_body_bold())
	_reason_line = _add_line(-0.073, 0.00030, UiTheme.font_body_bold())
	_pledge_line = _add_line(-SIZE.y * 0.5 - ROOM * 0.5 + 0.011, 0.00030, UiTheme.font_body_bold())
	_pledge_line.modulate = PledgeBuyer.PINK.lerp(Color.WHITE, 0.3)
	_pledge_line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_pledge_line.position.y = -SIZE.y * 0.5 + 0.012
	_pledge_line.line_spacing = -20.0
	var needle := PrismMesh.new()
	needle.size = NEEDLE
	needle.material = _needle_look
	_needle_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_needle_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_needle_look.albedo_color = DoorMark.GREEN
	_needle_look.no_depth_test = true
	_needle_look.render_priority = 21
	_needle.mesh = needle
	_needle.position = NEEDLE_AT
	_needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_needle)
	VotiveCamera.keep_out(self)
	set_deploy(0.0)


## `known` and `hours` only count while somebody is looked for.
func write(holder: String, tokens: int, is_shut: bool, is_bloody: bool, standing: Standing, known: AirNotice.Known, hours: float, pledged: String = "") -> void:
	_pledge_line.text = pledged
	var quad := _plate.mesh as QuadMesh
	quad.size.y = SIZE.y + (0.0 if pledged.is_empty() else ROOM * (pledged.count("\n") + 1))
	quad.center_offset.y = (SIZE.y - quad.size.y) * 0.5
	_look.set_shader_parameter(&"high", quad.size.y)
	_name_line.text = holder
	_purse_line.text = ("YOUR EYE IS SHUT   %d TOKENS FROZEN" if is_shut else "%d TOKENS ON YOUR EYE") % tokens
	_purse_line.modulate = COLORS[Standing.HIM] if is_shut else PAPER
	## Nobody knows his face, but every door knows his name.
	if is_shut and standing != Standing.HIM:
		standing = Standing.HIM
		_standing_line.text = "THE CITY HAS YOUR NAME"
		_reason_line.text = ""
	else:
		_standing_line.text = LINES[standing]
		_reason_line.text = "" if standing == Standing.NOBODY else "%s   %d H" % [KNOWN[known], ceili(hours)]
	_standing_line.modulate = COLORS[standing]
	_look.set_shader_parameter(&"tint", COLORS[standing])
	if is_bloody:
		_reason_line.text += ("   " if not _reason_line.text.is_empty() else "") + "BLOOD ON YOU"


## INF for nowhere.
func point(reader: Node3D, goal: Vector3) -> void:
	_reader = reader
	_goal = goal


## Up is ahead, as he looks.
func _process(_delta: float) -> void:
	_needle.visible = visible and _goal.is_finite()
	var camera := get_viewport().get_camera_3d()
	if not _needle.visible or camera == null:
		return
	var to := _goal - _reader.global_position
	var ahead := -camera.global_basis.z
	_needle.rotation.z = Vector2(ahead.x, -ahead.z).angle_to(Vector2(to.x, -to.z))


func set_deploy(part: float) -> void:
	visible = part > 0.01
	_needle_look.albedo_color.a = smoothstep(0.7, 1.0, part)
	_look.set_shader_parameter(&"deploy", part)
	var written := smoothstep(0.7, 1.0, part)
	for line: Label3D in [_name_line, _purse_line, _standing_line, _reason_line, _pledge_line]:
		line.transparency = 1.0 - written


func get_color() -> Color:
	return _standing_line.modulate


func get_texts() -> Array[String]:
	return [_name_line.text, _purse_line.text, _standing_line.text, _reason_line.text, _pledge_line.text]


func _add_line(y: float, pixel: float, font: Font) -> Label3D:
	var line := Label3D.new()
	line.font = font
	line.font_size = 88
	line.pixel_size = pixel
	line.outline_size = 0
	line.modulate = PAPER
	line.shaded = false
	line.no_depth_test = true
	line.render_priority = 21
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.position = Vector3(-SIZE.x * 0.5 + 0.032, y, 0.002)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	return line

# =============================================================================
# under_the_door.gd — UnderTheDoor: what is left of somebody who stood outside (Night).
#
# A red line on the floor where the door is, and a lamp behind it that goes along once and is gone.
# Nobody is there. He can look.
# =============================================================================
extends Node3D
class_name UnderTheDoor

const WIDE: float = 1.9
const LASTS: float = 5.5
const GOES_OUT: float = 1.4

var _line := MeshInstance3D.new()
var _lamp := SpotLight3D.new()


## `at` is the middle of the sill, seen from the room. +Z is out.
static func show_at(room: Node3D, at: Vector3) -> void:
	var under := UnderTheDoor.new()
	under.position = at
	room.add_child(under)


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(WIDE, 0.012, 0.05)
	var glows := StandardMaterial3D.new()
	glows.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glows.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glows.albedo_color = Color(2.2, 0.16, 0.1, 0.9)
	box.material = glows
	_line.mesh = box
	_line.position.y = 0.012
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_lamp.light_color = Color(1.0, 0.12, 0.07)
	_lamp.light_energy = 9.0
	_lamp.spot_range = 7.0
	_lamp.spot_angle = 24.0
	_lamp.position = Vector3(-WIDE * 0.5, 0.16, 0.7)
	_lamp.rotation_degrees.x = -3.0
	add_child(_lamp)
	var tween := create_tween()
	tween.tween_property(_lamp, ^"position:x", WIDE * 0.5, LASTS).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_lamp, ^"light_energy", 0.0, GOES_OUT)
	tween.parallel().tween_property(glows, ^"albedo_color:a", 0.0, GOES_OUT)
	tween.tween_callback(queue_free)

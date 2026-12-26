# =============================================================================
# tube_bell.gd — TubeBell: where one is sucked in. The origin is on the floor under it, one
# reads its board from +Z.
# =============================================================================
extends Node3D
class_name TubeBell

const LETTERS: Color = Color("f5f0e0")

var stop: int
var title: String
var goes_to: PackedStringArray
var reader := IrisAccess.new()


func _ready() -> void:
	name = "Bell_%s" % title.replace(" ", "")
	var writing := IrisAccess.make_sign(title, 0.0058, 160.0)
	writing.modulate = LETTERS
	writing.position = Vector3(0.0, 4.62, 1.246)
	add_child(writing)
	var where := "  ·  ".join(goes_to)
	var below := IrisAccess.make_sign(where, ShaftGate.get_letter_size(where, 3.3, 0.0034), 90.0)
	below.modulate = IrisAccess.BRASS
	below.position = Vector3(0.0, 4.19, 1.246)
	add_child(below)

	reader.name = "Reader"
	reader.position = Vector3(0.0, 1.98, -1.7)
	reader.price = IrisRecords.FARES.tube
	reader.idle_text = "EYE   %d" % reader.price
	reader.label = IrisAccess.make_sign("", 0.0011, 30.0)
	reader.label.position = Vector3(0.0, -0.11, 0.0)
	reader.add_child(reader.label)
	add_child(reader)

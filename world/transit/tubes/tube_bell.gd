# =============================================================================
# tube_bell.gd — TubeBell: where one is sucked in. The origin is on the floor under it, one
# reads its board from +Z.
# =============================================================================
extends Node3D
class_name TubeBell

const LETTERS: Color = Color("f5f0e0")
## Where the map hangs, beside the machine and a little turned to whoever stands before it.
const MAP: Vector3 = Vector3(1.78, 1.86, -1.58)
const MAP_TURNS: float = -0.3
## Nobody reads it from farther away, metres.
const MAP_SEEN: float = 26.0

var stop: int
var title: String
var goes_to: PackedStringArray
## The drawing for the map, and where on it this stop is.
var map: Material
var map_at: Vector2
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

	_hang_map()
	AirScreens.offer(self, Vector3(0.0, 6.7, 1.3), 2.0)

	reader.name = "Reader"
	reader.position = Vector3(0.0, 1.98, -1.7)
	reader.price = IrisRecords.FARES.tube
	reader.idle_text = "EYE   %d" % reader.price
	reader.scanner_offset = Vector3(0.0, -0.02, 0.04)
	reader.label = IrisAccess.make_sign("", 0.0011, 30.0)
	reader.label.position = Vector3(0.0, -0.11, 0.0)
	reader.add_child(reader.label)
	add_child(reader)


static func get_map_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, MAP_TURNS), MAP)


func _hang_map() -> void:
	const PROUD: float = 0.012
	var sheet := MeshInstance3D.new()
	sheet.name = "Map"
	var quad := QuadMesh.new()
	quad.size = TubeMap.BOARD
	sheet.mesh = quad
	sheet.material_override = map
	sheet.transform = get_map_place()
	var here := MeshInstance3D.new()
	here.name = "Here"
	var dot := CylinderMesh.new()
	dot.top_radius = 0.021
	dot.bottom_radius = 0.021
	dot.height = PROUD
	dot.radial_segments = 12
	dot.rings = 0
	here.mesh = dot
	here.material_override = IrisAccess.get_light(LETTERS)
	here.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(map_at.x, map_at.y, PROUD * 0.5))
	sheet.add_child(here)
	for part: GeometryInstance3D in [sheet, here]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = MAP_SEEN
	add_child(sheet)

# =============================================================================
# car_shapes.gd — CarShapes: what drives on the streets besides the bus.
#
# Wedges on four pads, in the few planes docs/3D_ART_BIBLE.md asks for. What is
# painted LIVERY takes the colour of the instance (painted_mass.gdshader), so all
# cars of a kind are one MultiMesh.
#
# The origin is on the road under the middle, -Z the front.
# =============================================================================
extends RefCounted
class_name CarShapes

enum Kind { SEDAN, VAN, TRUCK }

## Length, height and width, metres.
const SIZES: Dictionary[Kind, Vector3] = {
	Kind.SEDAN: Vector3(2.1, 1.45, 4.9),
	Kind.VAN: Vector3(2.3, 2.35, 6.0),
	Kind.TRUCK: Vector3(2.6, 3.2, 9.2),
}
## Dirty enamel, nothing that shouts.
const LIVERIES: Array[Color] = [
	Color("7d3b2c"), Color("35525a"), Color("8a7a52"), Color("4c5560"), Color("9a8f7c"),
	Color("2e3c46"), Color("a0652a"), Color("5d6b52"), Color("6e6a66"), Color("7a2f2a"),
]
const LIVERY: Color = Color(1.0, 0.0, 1.0)
const DARK: Color = Color("1b252c")
const IRON: Color = Color("384856")
const GLASS: Color = Color("0e171d")
const ICE: Color = Color("8ce5df")
const HEAD: Color = Color("fff2d0")
const TAIL: Color = Color("ff3a30")

static var _built: Dictionary[Kind, MassBuilder] = {}


static func get_shape(kind: Kind) -> MassBuilder:
	if not _built.has(kind):
		var builder := MassBuilder.new()
		match kind:
			Kind.SEDAN:
				_build_sedan(builder)
			Kind.VAN:
				_build_van(builder)
			Kind.TRUCK:
				_build_truck(builder)
		_built[kind] = builder
	return _built[kind]


## Outline of the side of a car: metres ahead of its middle and up, clockwise as
## seen from its right.
static func _hull(to: MassBuilder, outline: PackedVector2Array, half_width: float, color: Color) -> void:
	to.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	to.prism(outline, -half_width, half_width, color)
	to.frame = Transform3D.IDENTITY


static func _pads(to: MassBuilder, half_width: float, ahead: float, long: float) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-ahead, ahead]:
			to.box(Vector3(0.42, 0.34, long), Vector3(side * (half_width - 0.1), 0.42, z), DARK)
			to.box(Vector3(0.46, 0.08, long * 0.7), Vector3(side * (half_width - 0.1), 0.62, z), IRON)
			to.lamp(Vector3(0.28, 0.03, long * 0.8), Vector3(side * (half_width - 0.1), 0.24, z), ICE, 2.4)


static func _lamps(to: MassBuilder, half_width: float, half_length: float, up: float) -> void:
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.42, 0.12, 0.06), Vector3(side * (half_width - 0.36), up, -half_length - 0.01), HEAD, 6.0)
		to.lamp(Vector3(0.38, 0.1, 0.06), Vector3(side * (half_width - 0.34), up + 0.16, half_length + 0.01), TAIL, 4.0)


static func _build_sedan(to: MassBuilder) -> void:
	_hull(to, PackedVector2Array([
		Vector2(-2.4, 0.34), Vector2(-2.45, 0.92), Vector2(2.2, 0.80), Vector2(2.45, 0.60), Vector2(2.3, 0.34),
	]), 0.98, LIVERY)
	_hull(to, PackedVector2Array([
		Vector2(-1.9, 0.90), Vector2(-1.15, 1.40), Vector2(0.10, 1.44), Vector2(1.15, 0.84),
	]), 0.80, GLASS)
	_hull(to, PackedVector2Array([
		Vector2(-1.2, 1.38), Vector2(-1.1, 1.47), Vector2(0.05, 1.49), Vector2(0.18, 1.42),
	]), 0.84, LIVERY)
	to.box(Vector3(2.0, 0.12, 4.3), Vector3(0.0, 0.40, 0.0), DARK)
	to.box(Vector3(1.9, 0.1, 0.5), Vector3(0.0, 0.98, 2.2), DARK)
	_pads(to, 1.05, 1.5, 1.15)
	_lamps(to, 0.98, 2.42, 0.62)


static func _build_van(to: MassBuilder) -> void:
	_hull(to, PackedVector2Array([
		Vector2(-2.95, 0.36), Vector2(-3.0, 2.22), Vector2(-2.8, 2.35), Vector2(1.35, 2.35),
		Vector2(2.45, 1.15), Vector2(2.95, 0.95), Vector2(3.0, 0.36),
	]), 1.08, LIVERY)
	var lean := Basis(Vector3.RIGHT, -0.74)
	to.box(Vector3(1.95, 1.25, 0.05), Vector3(0.0, 1.70, -1.97), GLASS, lean.inverse())
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.04, 0.62, 1.0), Vector3(side * 1.08, 1.62, -1.05), GLASS)
		to.box(Vector3(0.04, 1.5, 0.05), Vector3(side * 1.09, 1.3, -0.35), DARK)
		to.box(Vector3(0.05, 0.14, 5.6), Vector3(side * 1.09, 0.9, 0.0), DARK)
	to.box(Vector3(1.4, 0.16, 2.0), Vector3(0.0, 2.42, 0.9), IRON)
	_pads(to, 1.14, 1.95, 1.3)
	_lamps(to, 1.08, 2.97, 0.66)


static func _build_truck(to: MassBuilder) -> void:
	_hull(to, PackedVector2Array([
		Vector2(1.9, 0.42), Vector2(1.9, 2.55), Vector2(3.6, 2.55), Vector2(4.35, 1.5), Vector2(4.6, 0.95), Vector2(4.6, 0.42),
	]), 1.18, LIVERY)
	to.box(Vector3(2.1, 1.0, 0.05), Vector3(0.0, 2.0, -4.0), GLASS, Basis(Vector3.RIGHT, 0.62))
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.04, 0.7, 1.1), Vector3(side * 1.18, 1.95, -2.9), GLASS)
	to.box(Vector3(2.3, 0.3, 9.0), Vector3(0.0, 0.5, 0.0), DARK)
	to.box(Vector3(2.6, 2.5, 6.1), Vector3(0.0, 1.95, 1.5), IRON)
	for i in 5:
		to.box(Vector3(2.68, 2.5, 0.12), Vector3(0.0, 1.95, -1.4 + i * 1.45), LIVERY)
	to.box(Vector3(2.64, 0.14, 6.1), Vector3(0.0, 3.2, 1.5), DARK)
	_pads(to, 1.24, 3.0, 1.9)
	_lamps(to, 1.18, 4.58, 0.72)

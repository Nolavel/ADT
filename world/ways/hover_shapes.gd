# =============================================================================
# hover_shapes.gd — HoverShapes: what flies between the towers besides the bus.
#
# A wedge for a body, a cabin on it, a jet with a fin on either side of the tail, each a
# mass of its own (docs/3D_ART_BIBLE.md §4). What is painted LIVERY takes the colour of the
# instance (painted_mass.gdshader), so all hovers of a kind are one MultiMesh.
#
# The origin is under the middle, where the skids touch, -Z the front.
# =============================================================================
extends RefCounted
class_name HoverShapes

enum Kind { SEDAN, VAN, TRUCK }

## Length, height and width, metres.
const SIZES: Dictionary[Kind, Vector3] = {
	Kind.SEDAN: Vector3(3.2, 1.5, 4.9),
	Kind.VAN: Vector3(3.7, 2.4, 6.0),
	Kind.TRUCK: Vector3(4.6, 3.2, 9.2),
}
## How many times larger than the far mesh each of them is.
const FROM_AFAR: Dictionary[Kind, Vector3] = {
	Kind.SEDAN: Vector3.ONE,
	Kind.VAN: Vector3(1.12, 1.55, 1.22),
	Kind.TRUCK: Vector3(1.35, 1.95, 1.8),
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
const RUST: Color = Color("8f4a32")
const CHROME: Color = Color("8b9499")
const AMBER: Color = Color("ffba67")

## Of the car one gets into: a jet, a wing, and where the right ones are.
const JET: Vector3 = Vector3(0.44, 0.42, 1.55)
const JET_AT: Vector3 = Vector3(1.27, 0.34, 1.68)
const WING: Vector3 = Vector3(0.56, 0.07, 0.66)
const WING_AT: Vector3 = Vector3(1.22, 0.2, -1.78)

## In `_built`, beside the kinds.
const LIFTER: int = 100

static var _built: Dictionary[int, MassBuilder] = {}
static var _far_mesh: ArrayMesh = null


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


## The car one gets into (HoverCar): the same wedge, but one sees in, and out.
static func get_open_car(is_taxi: bool) -> MassBuilder:
	var key := Kind.size() + int(is_taxi)
	if not _built.has(key):
		var builder := MassBuilder.new()
		_build_open_car(builder, is_taxi)
		_built[key] = builder
	return _built[key]


## A hover from afar, a few pixels long: a hull as wide as its engines, a cabin, the
## lamps and the glow below. Only the faces somebody could see, for there are thousands.
## Its colours are for hover_from_afar.gdshaderinc.
static func get_far_mesh() -> ArrayMesh:
	if _far_mesh != null:
		return _far_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(size: Vector3, at: Vector3, what: Color, faces: Array[Vector3]) -> void:
		var box := BoxMesh.new()
		box.size = size
		var arrays := box.get_mesh_arrays()
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][index]
			if not faces.has(normal.round()):
				continue
			surface.set_color(what)
			surface.set_uv(Vector2(at.x, at.y))
			surface.set_uv2(Vector2(at.z, 0.0))
			surface.set_normal(normal)
			surface.add_vertex(arrays[Mesh.ARRAY_VERTEX][index] + at)
	var round_it: Array[Vector3] = [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, Vector3.BACK]
	add.call(Vector3(3.1, 0.6, 4.7), Vector3(0.0, 0.66, 0.0), Color(1.0, 0.0, 0.0, 0.0), round_it)
	add.call(Vector3(3.1, 0.6, 4.7), Vector3(0.0, 0.66, 0.0), Color(0.0, 0.0, 0.0, 0.12), [Vector3.DOWN] as Array[Vector3])
	add.call(Vector3(1.6, 0.55, 2.4), Vector3(0.0, 1.22, 0.45), Color(0.0, 0.0, 0.0, 0.0), round_it)
	add.call(Vector3(1.7, 0.18, 0.08), Vector3(0.0, 0.66, -2.42), Color(0.0, 1.0, 0.0, 0.0),
			[Vector3.FORWARD, Vector3.UP, Vector3.DOWN] as Array[Vector3])
	add.call(Vector3(1.7, 0.15, 0.08), Vector3(0.0, 0.74, 2.42), Color(0.0, 0.0, 1.0, 0.0),
			[Vector3.BACK, Vector3.UP, Vector3.DOWN] as Array[Vector3])
	surface.index()
	_far_mesh = surface.commit()
	return _far_mesh


## Outline of the side of a car: metres ahead of its middle and up, clockwise as
## seen from its right.
static func _hull(to: MassBuilder, outline: PackedVector2Array, half_width: float, color: Color) -> void:
	to.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	to.prism(outline, -half_width, half_width, color)
	to.frame = Transform3D.IDENTITY


## An engine along Z: a dark cowl in front, a painted barrel, light below and behind.
static func add_engine(to: MassBuilder, at: Vector3, radius: float, long: float, color: Color) -> void:
	var before := to.frame
	to.frame = before * Transform3D(Basis.IDENTITY, at)
	to.prism(_get_ring(radius), -long * 0.3, long * 0.36, color)
	to.prism(_get_ring(radius * 1.17), -long * 0.5, -long * 0.26, DARK)
	to.prism(_get_ring(radius * 0.74), long * 0.36, long * 0.5, CHROME.darkened(0.35))
	to.lamp(Vector3(radius * 0.95, radius * 0.95, 0.04), Vector3(0.0, 0.0, long * 0.5 + 0.01), ICE, 4.0)
	to.box(Vector3(radius * 1.5, radius * 1.5, 0.05), Vector3(0.0, 0.0, -long * 0.5 - 0.005), GLASS)
	to.lamp(Vector3(radius * 0.8, 0.05, long * 0.52), Vector3(0.0, -radius * 0.93, 0.03), ICE, 2.6)
	to.frame = before


## What holds a platform in the air: an engine that points down.
static func get_lifter() -> MassBuilder:
	if not _built.has(LIFTER):
		var pod := MassBuilder.new()
		pod.frame = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		add_engine(pod, Vector3.ZERO, 1.5, 4.2, IRON)
		pod.frame = Transform3D.IDENTITY
		pod.lamp(Vector3(1.8, 0.1, 1.8), Vector3(0.0, -2.15, 0.0), ICE, 6.0)
		_built[LIFTER] = pod
	return _built[LIFTER]


## Clockwise as seen from +Z, for MassBuilder.prism().
static func _get_ring(radius: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in 8:
		ring.append(Vector2.from_angle(-TAU * (i + 0.5) / 8.0) * radius)
	return ring


## What a car flies on: a jet on either side of its tail with a fin on it, small wings at
## its nose, light under its belly. Four dark round things at its corners, however they
## are called, are wheels to whoever sees them.
static func _add_jets(to: MassBuilder, half_width: float, jet: Vector3, up: float, back: float, fin: float) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * (half_width + jet.x * 0.5 + 0.05)
		to.box(Vector3(0.3, jet.y * 0.4, jet.z * 0.5), Vector3(side * half_width, up, back), DARK)
		add_jet(to, Vector3(x, up, back), jet, LIVERY)
		if fin <= 0.0:
			continue
		## Seen from the side, and leaning out.
		to.frame = Transform3D(Basis(Vector3.BACK, -side * 0.38) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
				Vector3(x, up + jet.y * 0.5 - 0.03, back))
		to.prism(PackedVector2Array([
			Vector2(-jet.z * 0.5, 0.0), Vector2(-jet.z * 0.5 - fin * 0.4, fin), Vector2(-jet.z * 0.5 + fin * 0.35, fin), Vector2(jet.z * 0.12, 0.0),
		]), -0.035, 0.035, LIVERY)
		to.lamp(Vector3(0.05, fin * 0.7, 0.05), Vector3(-jet.z * 0.5 - fin * 0.24, fin * 0.55, 0.0), TAIL, 3.4, Basis(Vector3.BACK, 0.38))
		to.frame = Transform3D.IDENTITY


static func _add_wings(to: MassBuilder, half_width: float, wing: Vector3, up: float, ahead: float) -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (half_width + wing.x * 0.5 - 0.06), up, -ahead)
		var lift := Basis(Vector3.BACK, side * 0.14)
		to.box(wing, at, LIVERY, lift)
		to.lamp(Vector3(wing.x * 0.7, 0.03, wing.z * 0.7), at + lift * Vector3(0.0, -wing.y * 0.5 - 0.012, 0.0), ICE, 2.6, lift)


## Bars across its belly: what one sees of somebody who flies overhead.
static func _add_belly(to: MassBuilder, half_width: float, long: float, up: float) -> void:
	for z: float in [-0.36, 0.0, 0.36]:
		to.lamp(Vector3(half_width * 1.5, 0.04, 0.2), Vector3(0.0, up - 0.02, z * long), ICE, 2.2)


## A jet along Z: square, with a slanted mouth in front and light behind and below.
static func add_jet(to: MassBuilder, at: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	var before := to.frame
	to.frame = before * Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), at)
	to.prism(PackedVector2Array([
		Vector2(-half.z, -half.y * 0.7), Vector2(-half.z, half.y * 0.75), Vector2(-half.z * 0.5, half.y), Vector2(half.z * 0.45, half.y),
		Vector2(half.z, -half.y * 0.35), Vector2(half.z * 0.8, -half.y), Vector2(-half.z * 0.5, -half.y),
	]), -half.x, half.x, color)
	to.frame = before * Transform3D(Basis.IDENTITY, at)
	var slope := Vector2(half.z * 0.55, half.y * 1.35)
	to.box(Vector3(size.x * 0.74, 0.03, slope.length() * 0.74), Vector3(0.0, half.y * 0.335, -half.z * 0.735), GLASS,
			Basis(Vector3.RIGHT, -slope.angle()))
	to.box(Vector3(size.x * 0.86, size.y * 0.58, 0.08), Vector3(0.0, 0.0, half.z + 0.02), DARK)
	to.lamp(Vector3(size.x * 0.64, size.y * 0.36, 0.04), Vector3(0.0, 0.0, half.z + 0.06), ICE, 4.5)
	to.lamp(Vector3(size.x * 0.5, 0.04, size.z * 0.6), Vector3(0.0, -half.y - 0.01, 0.0), ICE, 2.6)
	to.frame = before


## What it stands on.
static func _add_skids(to: MassBuilder, aside: float, long: float, up: float) -> void:
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.14, 0.07, long), Vector3(side * aside, 0.035, 0.0), DARK)
		for z: float in [-0.32, 0.32]:
			to.box(Vector3(0.07, up, 0.12), Vector3(side * aside, up * 0.5, z * long), IRON)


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
	_add_jets(to, 0.98, Vector3(0.46, 0.44, 1.7), 0.68, 1.62, 0.52)
	_add_wings(to, 0.98, Vector3(0.6, 0.07, 0.7), 0.56, 1.75)
	_add_belly(to, 0.9, 4.0, 0.34)
	_add_skids(to, 0.62, 2.4, 0.36)
	_lamps(to, 0.98, 2.42, 0.62)


static func _build_open_car(to: MassBuilder, is_taxi: bool) -> void:
	const HALF: float = 1.0
	# The tub: floor, sides up to the elbow, bow and stern.
	to.box(Vector3(1.9, 0.14, 4.4), Vector3(0.0, 0.0, 0.0), DARK)
	for side: float in [-1.0, 1.0]:
		to.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(side * (HALF - 0.05), 0.0, 0.0))
		to.prism(PackedVector2Array([
			Vector2(-2.35, 0.02), Vector2(-2.45, 0.42), Vector2(-1.9, 0.66), Vector2(1.0, 0.62), Vector2(2.3, 0.40), Vector2(2.45, 0.20), Vector2(2.2, -0.04),
		]), -0.05, 0.05, LIVERY)
		to.frame = Transform3D.IDENTITY
		to.box(Vector3(0.05, 0.08, 2.5), Vector3(side * (HALF - 0.02), 0.6, 0.35), DARK)
		to.box(Vector3(0.03, 0.5, 0.03), Vector3(side * (HALF + 0.005), 0.32, -0.45), DARK)
		to.box(Vector3(0.03, 0.5, 0.03), Vector3(side * (HALF + 0.005), 0.32, 0.72), DARK)
		to.box(Vector3(0.05, 0.04, 0.2), Vector3(side * (HALF + 0.02), 0.5, 0.55), CHROME)
	_hull(to, PackedVector2Array([
		Vector2(0.95, -0.04), Vector2(0.95, 0.62), Vector2(2.3, 0.40), Vector2(2.45, 0.20), Vector2(2.2, -0.04),
	]), HALF - 0.08, LIVERY)
	_hull(to, PackedVector2Array([
		Vector2(-2.35, 0.02), Vector2(-2.45, 0.42), Vector2(-1.9, 0.66), Vector2(-1.45, 0.64), Vector2(-1.45, 0.02),
	]), HALF - 0.08, LIVERY)

	# The roof on its posts, glass between them.
	_hull(to, PackedVector2Array([
		Vector2(-1.25, 1.30), Vector2(-1.1, 1.40), Vector2(0.0, 1.42), Vector2(0.25, 1.33),
	]), HALF - 0.14, LIVERY)
	for side: float in [-1.0, 1.0]:
		var x := side * (HALF - 0.12)
		_post(to, Vector3(x, 0.60, -1.02), Vector3(x * 0.98, 1.33, -0.22), DARK)
		_post(to, Vector3(x, 0.62, 0.42), Vector3(x * 0.98, 1.36, 0.36), DARK)
		_post(to, Vector3(x, 0.64, 1.75), Vector3(x * 0.98, 1.33, 1.18), DARK)
		to.pane(Vector3(0.015, 0.7, 1.05), Vector3(x, 0.98, -0.08))
		to.pane(Vector3(0.015, 0.7, 0.95), Vector3(x, 0.98, 0.92))
	to.pane(Vector3(1.72, 1.08, 0.015), Vector3(0.0, 0.97, -0.62), Basis(Vector3.RIGHT, 0.83))
	to.pane(Vector3(1.72, 0.9, 0.015), Vector3(0.0, 0.98, 1.46), Basis(Vector3.RIGHT, -0.69))

	# Inside: four seats, a desk, a wheel.
	for x: float in [-0.42, 0.42]:
		for z: float in [0.12, 1.05]:
			to.box(Vector3(0.56, 0.16, 0.52), Vector3(x, 0.27, z), RUST)
			to.box(Vector3(0.54, 0.66, 0.12), Vector3(x, 0.62, z + 0.34), RUST, Basis(Vector3.RIGHT, 0.2))
	to.box(Vector3(0.2, 0.2, 1.2), Vector3(0.0, 0.2, 0.0), IRON)
	to.box(Vector3(1.78, 0.2, 0.42), Vector3(0.0, 0.56, -0.86), DARK)
	to.box(Vector3(0.42, 0.13, 0.06), Vector3(-0.42, 0.69, -0.72), IRON, Basis(Vector3.RIGHT, -0.3))
	for i in 4:
		to.lamp(Vector3(0.07, 0.05, 0.02), Vector3(-0.56 + i * 0.09, 0.69, -0.685), ICE if i % 2 == 0 else AMBER, 0.8, Basis(Vector3.RIGHT, -0.3))
	to.lamp(Vector3(0.3, 0.09, 0.02), Vector3(0.12, 0.6, -0.645), AMBER, 0.35)
	for turn in 8:
		var angle := TAU * turn / 8.0
		var tilt := Basis(Vector3.RIGHT, -0.35)
		to.box(Vector3(0.135, 0.028, 0.028),
				Vector3(-0.42, 0.66, -0.42) + tilt * Vector3(cos(angle) * 0.155, sin(angle) * 0.155, 0.0),
				CHROME, tilt * Basis(Vector3.BACK, angle + PI * 0.5))
	to.box(Vector3(0.03, 0.03, 0.26), Vector3(-0.42, 0.62, -0.55), DARK, Basis(Vector3.RIGHT, -0.35))

	# What it flies on, and what it stands on.
	_add_jets(to, HALF, JET, JET_AT.y, JET_AT.z, 0.52)
	_add_wings(to, HALF, WING, WING_AT.y, -WING_AT.z)
	_add_belly(to, 0.9, 4.0, -0.07)
	to.frame = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.38, 0.0))
	_add_skids(to, 0.62, 2.4, 0.34)
	to.frame = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.42, 0.11, 0.06), Vector3(side * 0.62, 0.24, -2.40), HEAD, 6.0)
		to.lamp(Vector3(0.38, 0.1, 0.06), Vector3(side * 0.62, 0.36, 2.44), TAIL, 4.0)
	if is_taxi:
		to.box(Vector3(0.7, 0.2, 0.26), Vector3(0.0, 1.52, 0.45), DARK)
		to.lamp(Vector3(0.62, 0.14, 0.28), Vector3(0.0, 1.52, 0.45), AMBER, 3.0)
		for i in 9:
			for side: float in [-1.0, 1.0]:
				to.box(Vector3(0.012, 0.09, 0.13), Vector3(side * (HALF + 0.004), 0.42 + 0.09 * (i % 2), -0.95 + i * 0.26), DARK)


## A post from one point to another.
static func _post(to: MassBuilder, from: Vector3, end: Vector3, color: Color) -> void:
	to.box(Vector3(0.07, 0.07, from.distance_to(end) + 0.06), (from + end) * 0.5, color,
			Basis.looking_at(end - from, Vector3.RIGHT if absf((end - from).normalized().y) > 0.99 else Vector3.UP))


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
	_add_jets(to, 1.08, Vector3(0.58, 0.62, 2.5), 1.55, 1.55, 0.62)
	_add_wings(to, 1.08, Vector3(0.7, 0.09, 0.95), 0.98, 1.95)
	_add_belly(to, 1.0, 5.2, 0.36)
	_add_skids(to, 0.7, 3.2, 0.4)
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
	_add_jets(to, 1.3, Vector3(0.86, 0.9, 3.4), 2.35, 2.55, 0.0)
	_add_jets(to, 1.3, Vector3(0.62, 0.62, 2.0), 2.0, -0.75, 0.0)
	_add_wings(to, 1.18, Vector3(0.75, 0.1, 1.1), 1.15, 3.35)
	_add_belly(to, 1.2, 8.0, 0.35)
	_add_skids(to, 0.8, 5.0, 0.46)
	_lamps(to, 1.18, 4.58, 0.72)

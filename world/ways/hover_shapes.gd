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
const JET: Vector3 = Vector3(0.18, 0.55, 0.91)
const JET_AT: Vector3 = Vector3(1.0, 0.295, 1.94)
const WING: Vector3 = Vector3(0.13, 0.55, 0.86)
const WING_AT: Vector3 = Vector3(1.0, 0.392, -1.78)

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
	to.prism(MassBuilder.get_ring(radius), -long * 0.3, long * 0.36, color)
	to.prism(MassBuilder.get_ring(radius * 1.17), -long * 0.5, -long * 0.26, DARK)
	to.prism(MassBuilder.get_ring(radius * 0.74), long * 0.36, long * 0.5, CHROME.darkened(0.35))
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


const IVORY := Color("dacfb4")
const RAIL := 0.766
const ROOF := 1.33
## Of the yoke, from its middle: where the right hand holds it.
const YOKE_GRIP := Vector2(0.191, 0.012)


static func _section(width: float, low: float, high: float) -> PackedVector2Array:
	var cut := (high - low) * 0.24
	return PackedVector2Array([
		Vector2(-width, low + cut), Vector2(-width, high - cut),
		Vector2(-width * 0.72, high), Vector2(width * 0.72, high),
		Vector2(width, high - cut), Vector2(width, low + cut),
		Vector2(width * 0.78, low), Vector2(-width * 0.78, low)])


## Outer skin from the glass down to the rocker, shared by wings and doors.
static func _flank(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(minf(0.95, w * 0.94), h * 0.98),
			Vector2(w * 0.977, h * 0.95), Vector2(w, h * 0.872),
			Vector2(w - 0.008, h * 0.8), Vector2(w - 0.049, h * 0.51),
			Vector2(w - 0.059, h * 0.426), Vector2(w - 0.035, h * 0.36),
			Vector2(w - 0.063, 0.144)])


static func _skin(w: float, h: float) -> PackedVector2Array:
	var right := _flank(w, h)
	var outline := PackedVector2Array([Vector2(-w * 0.81, 0.04)])
	for i in range(right.size() - 1, -1, -1):
		outline.append(Vector2(-right[i].x, right[i].y))
	outline.append_array(PackedVector2Array([Vector2(-w * 0.73, h * 1.018),
			Vector2(-w * 0.54, h * 0.977), Vector2(0, h * 0.992),
			Vector2(w * 0.54, h * 0.977), Vector2(w * 0.73, h * 1.018)]))
	outline.append_array(right)
	outline.append(Vector2(w * 0.81, 0.04))
	return outline


## A tucked waist between the two wider shoulders.
static func _width(z: float) -> float:
	return 1.008 + 0.041 * smoothstep(0.1, 1.45, absf(z)) + 0.02 * smoothstep(0.5, 1.55, z)


static func _door_skin(to: MassBuilder, side: float, start: float, end: float) -> void:
	var rings: Array[PackedVector2Array] = []
	var depths := PackedFloat32Array()
	for i in 5:
		var z := lerpf(start, end, i / 4.0)
		var panel := PackedVector2Array([Vector2(0.864, 0.144), Vector2(0.864, 0.784)])
		panel.append_array(_flank(_width(z), 0.8))
		if side < 0:
			for j in panel.size():
				panel[j].x *= -1
			panel.reverse()
		rings.append(panel)
		depths.append(z)
	to.sweep(rings, depths, LIVERY)


## Project trim onto the sloping face below the shoulder.
static func _trim(to: MassBuilder, side: float, z: float, y: float, length: float, height: float) -> void:
	var slope := 0.041 / 0.232
	var x := _width(z) - 0.008 + slope * (y - 0.64)
	var yaw := side * (_width(z + 0.01) - _width(z - 0.01)) / 0.02
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -side * atan(slope))
	var centre := Vector3(side * (x + 0.006), y, z)
	var across := turn.z * length * -side * 0.5
	var up := turn.y * height * 0.5
	to.patch(centre - across - up, centre - across + up, centre + across + up, centre + across - up, DARK)


static func _stations(to: MassBuilder, stations: Array[Vector3]) -> void:
	var rings: Array[PackedVector2Array] = [_skin(stations[0].x, stations[0].y)]
	var depths := PackedFloat32Array([stations[0].z])
	for i in range(1, stations.size()):
		var a := stations[i - 1]
		var b := stations[i]
		var before := stations[maxi(0, i - 2)]
		var after := stations[mini(stations.size() - 1, i + 1)]
		for step in range(1, 3):
			var at := a.cubic_interpolate(b, before, after, step / 2.0)
			rings.append(_skin(at.x, at.y))
			depths.append(at.z)
	to.sweep(rings, depths, LIVERY)


static func _build_open_car(to: MassBuilder, is_taxi: bool) -> void:
	_stations(to, [Vector3(0.81, 0.468, -2.46), Vector3(0.963, 0.552, -2.32),
			Vector3(1.045, 0.69, -2.02), Vector3(1.075, 0.795, -1.65),
			Vector3(_width(-1.15), 0.80, -1.15)])
	_stations(to, [Vector3(_width(1.36), 0.80, 1.36), Vector3(1.097, 0.867, 1.69),
			Vector3(1.088, 0.879, 1.99), Vector3(1.01, 0.797, 2.31),
			Vector3(0.907, 0.702, 2.46)])
	to.loft(_section(0.9, -0.04, 0.148), _section(0.93, -0.04, 0.148), -2.27, 2.31, DARK)
	to.loft(_section(0.799, 0.06, 0.287), _section(1.012, 0.018, 0.24), -2.477, -2.113, DARK)
	to.prism(_section(0.618, 0.101, 0.255), -2.485, -2.46, GLASS)
	to.prism(_section(0.787, 0.344, 0.435), -2.478, -2.45, GLASS)
	to.prism(_section(0.888, 0.403, 0.629), 2.45, 2.475, GLASS)
	to.lamp(Vector3(1.73, 0.032, 0.014), Vector3(0, 0.582, 2.477), TAIL, 3.0)
	var roof_color := IVORY if is_taxi else LIVERY
	var bows: Array[Vector3] = [Vector3(0.775, 1.318, -0.43), Vector3(0.79, 1.406, -0.06),
			Vector3(0.8, 1.428, 0.36), Vector3(0.79, 1.402, 0.74), Vector3(0.775, 1.337, 1.035)]
	for i in range(1, bows.size()):
		var a := bows[i - 1]
		var b := bows[i]
		to.loft(_section(a.x, a.y - 0.08, a.y), _section(b.x, b.y - 0.08, b.y), a.z, b.z, roof_color)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.956, 0.772, -1.15)
		var crown := Vector3(side * RAIL, 1.28, -0.43)
		var back := Vector3(side * RAIL, 1.295, 1.035)
		var tail := Vector3(side * 0.944, 0.867, 1.892)
		_post(to, foot, crown, DARK)
		_post(to, back, tail, DARK)
		_post(to, Vector3(side * 0.95, 0.783, 0.258), Vector3(side * RAIL, 1.36, 0.258), DARK)
		to.window(Vector3(side * 0.815, 1.146, 1.36), tail, Vector3(side * 0.95, 0.795, 1.36), Vector3(side * 0.8825, 0.9705, 1.36))
		to.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(side * 0.95, 0, 0))
		to.prism(PackedVector2Array([Vector2(-1.88, 0.0), Vector2(-1.37, 0.198),
				Vector2(0.1, 0.189), Vector2(1.37, 0.187), Vector2(1.81, 0.004)]), -0.058, 0.058, DARK)
		to.frame = Transform3D.IDENTITY
		to.box(Vector3(0.11, 0.65, 0.052), Vector3(side * 0.905, 0.467, 0.258), DARK)
		to.lamp(Vector3(0.491, 0.046, 0.022), Vector3(side * 0.546, 0.396, -2.484), HEAD, 3.4)
		to.lamp(Vector3(0.206, 0.041, 0.025), Vector3(side * 0.852, 0.396, -2.414), HEAD, 3.4, Basis(Vector3.UP, -side * 0.764))
		to.lamp(Vector3(0.31, 0.025, 0.014), Vector3(side * 0.665, 0.525, 2.477), TAIL, 3.0)
		add_engine(to, Vector3(side * 0.848, 0.163, 2.038), 0.203, 0.929, IRON)
	to.window(Vector3(-0.956, 0.772, -1.15), Vector3(-RAIL, 1.28, -0.43),
			Vector3(RAIL, 1.28, -0.43), Vector3(0.956, 0.772, -1.15))
	to.window(Vector3(-RAIL, 1.295, 1.035), Vector3(-0.944, 0.867, 1.892),
			Vector3(0.944, 0.867, 1.892), Vector3(RAIL, 1.295, 1.035))
	if is_taxi:
		to.loft(_section(0.244, 1.42, 1.493), _section(0.273, 1.41, 1.532), 0.128, 0.365, DARK)
		to.lamp(Vector3(0.421, 0.049, 0.015), Vector3(0, 1.456, 0.127), AMBER, 1.5)
	to.loft(_section(0.68, -0.102, 0.02), _section(0.768, -0.102, 0.02), -2.051, 1.919, IRON)
	_add_belly(to, 0.82, 4.0, -0.097)
	_cockpit(to)


## Roof hinges share a longitudinal axis, but each row has its own leaf.
static func get_door(side: float, rear: bool, is_taxi: bool) -> MassBuilder:
	var key := 110 + int(side > 0) + 2 * int(rear) + 4 * int(is_taxi)
	if _built.has(key):
		return _built[key]
	var to := MassBuilder.new()
	_built[key] = to
	var start := 0.286 if rear else -1.142
	var end := 1.352 if rear else 0.23
	to.frame = Transform3D(Basis.IDENTITY, Vector3(-side * RAIL, -ROOF, 0))
	_door_skin(to, side, start, end)
	var a := Vector3(side * 0.952, 0.782, start)
	var b := Vector3(side * RAIL, 1.36 if rear else 1.28, start if rear else -0.43)
	var c := Vector3(side * RAIL, 1.295 if rear else 1.36, 1.035 if rear else end)
	var d := Vector3(side * 0.952, 0.782, end)
	if not rear:
		to.window(a, b, c, d)
	_post(to, a, b, DARK)
	if not rear:
		_post(to, c, d, DARK)
	_post(to, b, c, DARK)
	_post(to, a, d, DARK)
	if rear:
		var corner := Vector3(side * 0.815, 1.146, end)
		var split := a.lerp(d, (c.z - start) / (end - start))
		to.window(a, b, c, split)
		to.window(c, corner, d, split)
		_post(to, c, corner, DARK)
		_post(to, corner, d, DARK)
	_trim(to, side, end - 0.207, 0.607, 0.194, 0.031)
	if is_taxi:
		var count := floori((end - start) / 0.06)
		for i in count:
			_trim(to, side, start + 0.036 + i * 0.06, 0.456 + 0.059 * (i % 2), 0.06, 0.06)
	to.frame = Transform3D.IDENTITY
	return to


static func get_yoke() -> MassBuilder:
	const KEY := 120
	if _built.has(KEY):
		return _built[KEY]
	var to := MassBuilder.new()
	_built[KEY] = to
	to.prism(_section(0.087, -0.057, 0.043), -0.05, 0.039, IRON)
	to.prism(_section(0.068, -0.043, 0.031), 0.039, 0.045, GLASS)
	to.lamp(Vector3(0.052, 0.006, 0.006), Vector3(0, 0, 0.046), ICE, 1.3)
	for side: float in [-1.0, 1.0]:
		var grip := Basis(Vector3.BACK, -side * 0.15)
		to.box(Vector3(0.155, 0.042, 0.046), Vector3(side * 0.125, -0.044, 0), CHROME, Basis(Vector3.BACK, -side * 0.32))
		to.box(Vector3(0.05, 0.18, 0.057), Vector3(side * YOKE_GRIP.x, YOKE_GRIP.y, 0), DARK, grip)
		to.box(Vector3(0.076, 0.063, 0.075), Vector3(side * 0.19, 0.097, 0), IRON, grip)
		to.lamp(Vector3(0.025, 0.018, 0.009), Vector3(side * 0.178, 0.096, 0.039), AMBER if side < 0 else TAIL, 1.0, grip)
	return to


static func _cockpit(to: MassBuilder) -> void:
	for x: float in [-0.42, 0.42]:
		for z: float in [0.12, 1.05]:
			for edge: float in [-0.246, 0.246]:
				to.box(Vector3(0.085, 0.63, 0.17), Vector3(x + edge, 0.615, z + 0.308), RUST.darkened(0.3), Basis(Vector3.RIGHT, 0.2))
			to.box(Vector3(0.31, 0.13, 0.108), Vector3(x, 1.02, z + 0.41), DARK)
			to.box(Vector3(0.56, 0.16, 0.52), Vector3(x, 0.27, z), RUST)
			to.box(Vector3(0.54, 0.66, 0.12), Vector3(x, 0.62, z + 0.34), RUST, Basis(Vector3.RIGHT, 0.2))
	to.box(Vector3(0.2, 0.2, 1.2), Vector3(0.0, 0.2, 0.0), IRON)
	to.box(Vector3(1.78, 0.2, 0.42), Vector3(0.0, 0.56, -0.86), DARK)
	to.frame = Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(-0.42, 0.705, -0.694))
	to.box(Vector3(0.49, 0.147, 0.088), Vector3.ZERO, IRON)
	to.box(Vector3(0.468, 0.13, 0.009), Vector3(0, 0, 0.045), GLASS)
	to.box(Vector3(0.5, 0.017, 0.152), Vector3(0, 0.078, 0.024), DARK)
	for side: float in [-1.0, 1.0]:
		var centre := Vector3(side * 0.145, -0.019, 0.052)
		for i in 13:
			var dial := Basis(Vector3.BACK, (i - 6) * 0.27)
			to.lamp(Vector3(0.004, 0.009 if i % 3 else 0.018, 0.003),
					centre + dial.y * 0.067, AMBER if i < 3 else ICE, 1.25, dial)
		var needle := Basis(Vector3.BACK, side * 0.65)
		to.lamp(Vector3(0.004, 0.059, 0.003), centre + needle.y * 0.029, TAIL, 1.5, needle)
	for i in 7:
		to.lamp(Vector3(0.082 if i % 3 == 0 else 0.049, 0.004, 0.003),
				Vector3(0, 0.043 - i * 0.013, 0.052), ICE, 0.95)
	to.frame = Transform3D.IDENTITY
	to.box(Vector3(0.34, 0.185, 0.035), Vector3(0.12, 0.58, -0.64), IRON)
	to.box(Vector3(0.307, 0.084, 0.013), Vector3(0.12, 0.61, -0.62), GLASS)
	for i in 10:
		to.lamp(Vector3(0.018, 0.034, 0.006), Vector3(i * 0.028, 0.61, -0.612), AMBER, 1.1 if i < 6 else 0.12)
		to.box(Vector3(0.019, 0.027, 0.028), Vector3(i * 0.028, 0.53, -0.61), DARK if i < 8 else RUST)
	to.box(Vector3(0.074, 0.072, 0.29), Vector3(-0.42, 0.615, -0.54), IRON, Basis(Vector3.RIGHT, -0.35))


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

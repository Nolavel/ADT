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

## Of the car one gets into (muscular Syd Mead widebody): rear shrouded
## turbine pods, forward armored lift nacelles, and door hinge line.
const JET: Vector3 = Vector3(0.56, 0.50, 1.88)
const JET_AT: Vector3 = Vector3(1.12, 0.34, 1.66)
const WING: Vector3 = Vector3(0.52, 0.34, 1.18)
const WING_AT: Vector3 = Vector3(1.04, 0.25, -1.66)
const DOOR_HINGE: Vector3 = Vector3(0.62, 1.32, -0.06)
const DOOR_MAX_ANGLE: float = 1.24 # ~71 deg upward gullwing swing
const YOKE_AT: Vector3 = Vector3(-0.42, 0.72, -0.44)
const YOKE_TILT: float = -0.34

## In `_built`, beside the kinds.
const LIFTER: int = 100
const DOOR_BASE: int = 200
const YOKE_KEY: int = 300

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


## The car one gets into (HoverCar): muscular Syd Mead / Spinner widebody hull
## with openable cockpit; doors and steering yoke are separate moving meshes.
static func get_open_car(is_taxi: bool) -> MassBuilder:
	var key := Kind.size() + int(is_taxi)
	if not _built.has(key):
		var builder := MassBuilder.new()
		_build_open_car(builder, is_taxi)
		_built[key] = builder
	return _built[key]


## One gullwing door hinged at the roof spine (local origin = hinge pivot).
## `side` is -1.0 (left/driver) or +1.0 (right/passenger).
static func get_open_door(side: float, is_taxi: bool) -> MassBuilder:
	var key := DOOR_BASE + (0 if side < 0.0 else 1) + (2 if is_taxi else 0)
	if not _built.has(key):
		var builder := MassBuilder.new()
		_build_open_door(builder, side, is_taxi)
		_built[key] = builder
	return _built[key]


## Blade Runner 1982 Spinner twin-grip steering yoke (local origin = column hub).
static func get_yoke() -> MassBuilder:
	if not _built.has(YOKE_KEY):
		var builder := MassBuilder.new()
		_build_yoke(builder)
		_built[YOKE_KEY] = builder
	return _built[YOKE_KEY]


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


static func _build_open_car(to: MassBuilder, is_taxi: bool) -> void:
	const HULL_HW: float = 0.96
	const CREAM: Color = Color("d8ceb2")
	const MAROON: Color = Color("5f2422")
	const MAROON_DARK: Color = Color("3b1515")
	var roof_col: Color = CREAM if is_taxi else LIVERY
	const TAILFIN_COL: Color = LIVERY

	# --- 1. Armored floor tub, lower rocker skirts & belly lift vents ---
	to.box(Vector3(1.88, 0.14, 4.70), Vector3(0.0, -0.02, -0.04), DARK)
	to.box(Vector3(1.62, 0.08, 4.30), Vector3(0.0, -0.10, -0.04), IRON)
	_add_belly(to, 0.88, 4.0, -0.10)
	for side: float in [-1.0, 1.0]:
		# Heavy stepped rocker sill along door opening (door closes down onto this)
		to.box(Vector3(0.24, 0.24, 1.48), Vector3(side * 0.94, 0.08, -0.10), DARK)
		to.box(Vector3(0.06, 0.08, 1.38), Vector3(side * 1.06, 0.06, -0.10), IRON)
		to.lamp(Vector3(0.03, 0.04, 0.24), Vector3(side * 1.08, 0.10, -0.62), AMBER, 2.2)
		to.lamp(Vector3(0.03, 0.04, 0.24), Vector3(side * 1.08, 0.10, 0.42), TAIL, 2.0)

	# --- 2. Aggressive Syd Mead front nose, splitter & quad recessed headlamps ---
	# Low wide chin splitter
	_hull(to, PackedVector2Array([
		Vector2(2.08, -0.12), Vector2(2.08, 0.08), Vector2(2.60, 0.04), Vector2(2.54, -0.12),
	]), 1.02, DARK)
	# Heavy lower armored bumper bar
	to.box(Vector3(2.26, 0.18, 0.34), Vector3(0.0, 0.12, -2.42), IRON)
	to.box(Vector3(2.02, 0.10, 0.22), Vector3(0.0, 0.22, -2.52), DARK)
	# Recessed dark front cooling grille + framed chrome slats (clean bezel, zero poke)
	to.box(Vector3(1.22, 0.26, 0.12), Vector3(0.0, 0.31, -2.37), DARK)
	to.box(Vector3(1.26, 0.04, 0.14), Vector3(0.0, 0.43, -2.40), IRON)
	to.box(Vector3(1.26, 0.04, 0.14), Vector3(0.0, 0.19, -2.40), IRON)
	for g: int in 9:
		to.box(Vector3(0.032, 0.20, 0.05), Vector3(-0.48 + g * 0.12, 0.31, -2.425), CHROME.darkened(0.18))
	# Sculpted center hood deck with raised muscular power-dome
	_hull(to, PackedVector2Array([
		Vector2(0.76, 0.04), Vector2(0.76, 0.72), Vector2(1.48, 0.66), Vector2(2.38, 0.50),
		Vector2(2.48, 0.32), Vector2(2.36, 0.04),
	]), 0.68, LIVERY)
	_hull(to, PackedVector2Array([
		Vector2(0.92, 0.66), Vector2(1.06, 0.77), Vector2(2.06, 0.60), Vector2(2.22, 0.50),
	]), 0.38, LIVERY)
	# Twin hood heat-extractor louvers + center nose badge crest
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.28, 0.04, 0.58), Vector3(side * 0.52, 0.64, -1.56), DARK, Basis(Vector3.RIGHT, -0.17))
		for s: int in 3:
			to.box(Vector3(0.24, 0.02, 0.06), Vector3(side * 0.52, 0.66 - s * 0.028, -1.40 - s * 0.16), IRON, Basis(Vector3.RIGHT, -0.17))
	to.box(Vector3(0.06, 0.09, 0.04), Vector3(0.0, 0.48, -2.45), CHROME)
	# Quad armored brow headlights (two bright warm-white + outer amber slit)
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.56, 0.24, 0.22), Vector3(side * 0.84, 0.42, -2.35), IRON)
		to.box(Vector3(0.58, 0.06, 0.26), Vector3(side * 0.84, 0.54, -2.38), LIVERY)
		to.lamp(Vector3(0.18, 0.12, 0.06), Vector3(side * 0.70, 0.41, -2.45), HEAD, 6.2)
		to.lamp(Vector3(0.18, 0.12, 0.06), Vector3(side * 0.94, 0.41, -2.45), HEAD, 5.4)
		to.lamp(Vector3(0.10, 0.07, 0.06), Vector3(side * 1.12, 0.36, -2.40), AMBER, 3.2)

	# --- 3. Muscular flared front fender pontoons & forward lift nacelles ---
	for side: float in [-1.0, 1.0]:
		# Main sculpted shoulder flanking the hood
		to.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(side * 0.92, 0.0, 0.0))
		to.prism(PackedVector2Array([
			Vector2(0.76, 0.04), Vector2(0.76, 0.74), Vector2(2.14, 0.62), Vector2(2.40, 0.46),
			Vector2(2.38, 0.14),
		]), -0.26, 0.26, LIVERY)
		# Flared muscular outer front cheek (tumblehome bevel)
		to.frame = Transform3D(Basis(Vector3.BACK, -side * 0.24) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
				Vector3(side * 1.10, 0.38, 0.0))
		to.prism(PackedVector2Array([
			Vector2(0.84, -0.24), Vector2(0.88, 0.24), Vector2(2.04, 0.18), Vector2(2.26, -0.02), Vector2(2.12, -0.26),
		]), -0.10, 0.10, LIVERY)
		to.frame = Transform3D.IDENTITY
		# Front fender side vent scoop behind nacelle
		to.box(Vector3(0.10, 0.22, 0.42), Vector3(side * 1.14, 0.36, -0.96), DARK)
		for v: int in 3:
			to.box(Vector3(0.12, 0.03, 0.34), Vector3(side * 1.15, 0.29 + v * 0.07, -0.96), IRON)
		# Forward armored ram-air lift nacelle (Syd Mead pod — zero wheel look!)
		_add_front_nacelle(to, Vector3(side * WING_AT.x, WING_AT.y, WING_AT.z), WING, side)

	# --- 4. Widebody rear haunches, fastback buttresses & twin canted tailfins ---
	# Rear bulkhead & trunk deck base behind passenger bench
	_hull(to, PackedVector2Array([
		Vector2(-2.40, -0.02), Vector2(-2.48, 0.36), Vector2(-2.20, 0.66), Vector2(-0.56, 0.72),
		Vector2(-0.56, -0.02),
	]), HULL_HW - 0.02, LIVERY)
	for side: float in [-1.0, 1.0]:
		# Wide rear muscular haunch swelling outward over rear turbine pod
		to.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(side * 0.96, 0.0, 0.0))
		to.prism(PackedVector2Array([
			Vector2(-2.42, 0.02), Vector2(-2.46, 0.56), Vector2(-2.00, 0.78), Vector2(-0.54, 0.72),
			Vector2(-0.54, 0.02),
		]), -0.28, 0.28, LIVERY)
		# Beveled upper flare cheek
		to.frame = Transform3D(Basis(Vector3.BACK, -side * 0.28) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
				Vector3(side * 1.16, 0.42, 0.0))
		to.prism(PackedVector2Array([
			Vector2(-2.34, -0.24), Vector2(-2.28, 0.22), Vector2(-1.82, 0.32), Vector2(-0.62, 0.24), Vector2(-0.62, -0.24),
		]), -0.10, 0.10, LIVERY)
		# Muscular Syd Mead canted tailfin crowning each rear haunch
		to.frame = Transform3D(Basis(Vector3.BACK, -side * 0.34) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
				Vector3(side * 1.10, 0.70, 0.0))
		to.prism(PackedVector2Array([
			Vector2(-2.44, 0.0), Vector2(-2.54, 0.36), Vector2(-2.10, 0.40), Vector2(-1.05, 0.06), Vector2(-1.05, -0.02),
		]), -0.055, 0.055, TAILFIN_COL)
		# Ruby edge marker blade along trailing edge of fin
		to.lamp(Vector3(0.05, 0.32, 0.06), Vector3(-2.49, 0.18, 0.0), TAIL, 4.4, Basis(Vector3.BACK, 0.24))
		to.frame = Transform3D.IDENTITY
		# Swept rear turbine shroud pod (extends past rear bumper so nozzles glow clearly)
		_add_rear_thruster(to, Vector3(side * JET_AT.x, JET_AT.y, JET_AT.z), JET, side)

	# --- 5. Louvred rear engine deck, armored diffuser & full-width tail blade ---
	to.box(Vector3(1.48, 0.14, 1.32), Vector3(0.0, 0.78, 1.66), DARK, Basis(Vector3.RIGHT, -0.18))
	to.lamp(Vector3(0.96, 0.04, 0.86), Vector3(0.0, 0.76, 1.62), AMBER, 0.9, Basis(Vector3.RIGHT, -0.18))
	for lv: int in 6:
		to.box(Vector3(1.44, 0.04, 0.12), Vector3(0.0, 0.90 - lv * 0.036, 1.14 + lv * 0.19), IRON, Basis(Vector3.RIGHT, -0.34))
	# Heavy rear armored bumper, diffuser strakes & recessed lamp cove
	to.box(Vector3(1.88, 0.20, 0.28), Vector3(0.0, 0.12, 2.40), DARK)
	to.box(Vector3(1.82, 0.12, 0.22), Vector3(0.0, 0.24, 2.48), IRON)
	for st_i: int in 5:
		to.box(Vector3(0.06, 0.18, 0.26), Vector3(-0.62 + st_i * 0.31, 0.06, 2.38), DARK)
	to.box(Vector3(1.78, 0.26, 0.10), Vector3(0.0, 0.44, 2.43), DARK)
	to.lamp(Vector3(1.66, 0.07, 0.06), Vector3(0.0, 0.44, 2.48), TAIL, 4.4)
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.24, 0.14, 0.07), Vector3(side * 0.62, 0.44, 2.49), TAIL, 5.6)
		to.lamp(Vector3(0.14, 0.08, 0.07), Vector3(side * 0.36, 0.36, 2.49), HEAD, 1.8)

	# --- 6. Fastback roof spine, thick A/C pillars & windshield/rear glass ---
	# Center structural roof spine carrying both gullwing hinges + solid front/rear headers
	_hull(to, PackedVector2Array([
		Vector2(-1.18, 1.24), Vector2(-0.96, 1.38), Vector2(0.06, 1.40), Vector2(0.32, 1.30),
	]), 0.64, roof_col)
	to.box(Vector3(1.28, 0.07, 0.14), Vector3(0.0, 1.32, -0.26), DARK)
	to.box(Vector3(1.28, 0.07, 0.14), Vector3(0.0, 1.31, 0.56), DARK)
	# Dark center gullwing hinge spine & overhead amber cockpit strip
	to.box(Vector3(0.28, 0.06, 1.34), Vector3(0.0, 1.40, 0.02), DARK)
	to.lamp(Vector3(0.08, 0.03, 0.86), Vector3(0.0, 1.28, -0.02), AMBER, 1.1)
	for side: float in [-1.0, 1.0]:
		# Sculpted angled A-pillar
		_post_thick(to, Vector3(side * 0.88, 0.68, -0.92), Vector3(side * 0.62, 1.32, -0.24), 0.105, DARK)
		# Muscular swept fastback B/C buttress sail panel framing rear deck
		_post_thick(to, Vector3(side * 0.90, 0.70, 0.64), Vector3(side * 0.62, 1.32, 0.56), 0.115, roof_col)
		_post_thick(to, Vector3(side * 0.94, 0.72, 1.66), Vector3(side * 0.62, 1.30, 0.94), 0.145, roof_col)
		# Rear quarter privacy pane tucked behind the buttress
		to.pane(Vector3(0.02, 0.56, 0.72), Vector3(side * 0.78, 1.00, 0.92), Basis(Vector3.BACK, side * 0.42))
	# Steep wraparound fighter windshield & rear fastback window
	to.pane(Vector3(1.48, 0.96, 0.02), Vector3(0.0, 1.01, -0.58), Basis(Vector3.RIGHT, 0.80))
	to.pane(Vector3(1.36, 0.82, 0.02), Vector3(0.0, 1.01, 1.22), Basis(Vector3.RIGHT, -0.76))

	# --- 7. Interior: firewall liner, maroon bolstered seats, console & Blade Runner dashboard ---
	# Matte-dark cockpit firewall & footwell liner so zero outer livery leaks inside!
	to.box(Vector3(1.88, 0.72, 0.12), Vector3(0.0, 0.36, -0.72), DARK)
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.06, 0.44, 0.46), Vector3(side * 0.90, 0.46, -0.62), DARK)
	for x: float in [-0.42, 0.42]:
		for z: float in [0.12, 1.05]:
			to.box(Vector3(0.56, 0.16, 0.54), Vector3(x, 0.25, z), MAROON)
			to.box(Vector3(0.54, 0.62, 0.14), Vector3(x, 0.58, z + 0.30), MAROON, Basis(Vector3.RIGHT, 0.22))
			# Headrest & side bolsters for sculpted seat look
			to.box(Vector3(0.32, 0.20, 0.12), Vector3(x, 0.96, z + 0.38), MAROON_DARK)
			for bs: float in [-1.0, 1.0]:
				to.box(Vector3(0.08, 0.22, 0.50), Vector3(x + bs * 0.26, 0.31, z), MAROON_DARK)
				to.box(Vector3(0.09, 0.48, 0.20), Vector3(x + bs * 0.25, 0.56, z + 0.24), MAROON_DARK, Basis(Vector3.RIGHT, 0.22))
	# Center avionics tunnel + twin flight thrust levers
	to.box(Vector3(0.28, 0.30, 1.98), Vector3(0.0, 0.22, -0.02), DARK)
	to.box(Vector3(0.22, 0.06, 0.68), Vector3(0.0, 0.39, -0.44), IRON)
	to.lamp(Vector3(0.12, 0.02, 0.16), Vector3(0.0, 0.42, -0.58), AMBER, 0.75)
	for th: float in [-0.055, 0.055]:
		to.box(Vector3(0.026, 0.19, 0.03), Vector3(th, 0.47, -0.28), CHROME, Basis(Vector3.RIGHT, -0.32))
		to.box(Vector3(0.048, 0.042, 0.058), Vector3(th, 0.56, -0.31), DARK)
	# Wraparound stepped Spinner cockpit dashboard
	to.box(Vector3(1.86, 0.28, 0.52), Vector3(0.0, 0.56, -0.84), DARK)
	to.box(Vector3(1.80, 0.08, 0.44), Vector3(0.0, 0.70, -0.90), IRON)
	# Driver hooded telemetry binnacle (restrained glowing CRT screens with reticle bars)
	to.box(Vector3(0.64, 0.22, 0.24), Vector3(-0.42, 0.78, -0.78), DARK)
	to.box(Vector3(0.24, 0.13, 0.02), Vector3(-0.54, 0.77, -0.66), IRON, Basis(Vector3.RIGHT, -0.20))
	to.lamp(Vector3(0.20, 0.09, 0.015), Vector3(-0.54, 0.77, -0.652), ICE.darkened(0.15), 0.72, Basis(Vector3.RIGHT, -0.20))
	to.box(Vector3(0.20, 0.014, 0.018), Vector3(-0.54, 0.77, -0.649), DARK, Basis(Vector3.RIGHT, -0.20))
	to.box(Vector3(0.014, 0.09, 0.018), Vector3(-0.54, 0.77, -0.649), DARK, Basis(Vector3.RIGHT, -0.20))
	to.box(Vector3(0.22, 0.13, 0.02), Vector3(-0.29, 0.77, -0.66), IRON, Basis(Vector3.RIGHT, -0.20))
	to.lamp(Vector3(0.18, 0.09, 0.015), Vector3(-0.29, 0.77, -0.652), AMBER.darkened(0.10), 0.68, Basis(Vector3.RIGHT, -0.20))
	to.box(Vector3(0.18, 0.014, 0.018), Vector3(-0.29, 0.79, -0.649), DARK, Basis(Vector3.RIGHT, -0.20))
	to.box(Vector3(0.18, 0.014, 0.018), Vector3(-0.29, 0.75, -0.649), DARK, Basis(Vector3.RIGHT, -0.20))
	# Center navigation CRT (bezel + grid dividers) + passenger status pips
	to.box(Vector3(0.36, 0.20, 0.02), Vector3(0.06, 0.62, -0.585), IRON, Basis(Vector3.RIGHT, -0.18))
	to.lamp(Vector3(0.31, 0.15, 0.015), Vector3(0.06, 0.62, -0.576), ICE.darkened(0.20), 0.62, Basis(Vector3.RIGHT, -0.18))
	to.box(Vector3(0.31, 0.014, 0.018), Vector3(0.06, 0.62, -0.572), DARK, Basis(Vector3.RIGHT, -0.18))
	to.box(Vector3(0.014, 0.15, 0.018), Vector3(0.06, 0.62, -0.572), DARK, Basis(Vector3.RIGHT, -0.18))
	for i in 5:
		to.lamp(Vector3(0.045, 0.036, 0.02), Vector3(0.36 + i * 0.08, 0.62, -0.575), AMBER if i % 2 == 0 else ICE, 0.85)
	# Steering column housing & collar (the rotating Blade Runner 1982 yoke attaches here!)
	to.box(Vector3(0.11, 0.11, 0.34), Vector3(-0.42, 0.66, -0.60), DARK, Basis(Vector3.RIGHT, YOKE_TILT))
	to.box(Vector3(0.13, 0.13, 0.04), Vector3(-0.42, 0.70, -0.49), IRON, Basis(Vector3.RIGHT, YOKE_TILT))

	# --- 8. Tucked landing skids beneath the armored floor ---
	to.frame = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.32, 0.0))
	_add_skids(to, 0.62, 2.1, 0.24)
	to.frame = Transform3D.IDENTITY

	# --- 9. Taxi livery details: symmetric roof lightbox + zero-z-fight checker bands ---
	if is_taxi:
		# Symmetric front-and-rear glowing amber TAXI pod inside dark armored frame
		to.box(Vector3(0.86, 0.05, 0.30), Vector3(0.0, 1.64, 0.22), DARK)
		to.box(Vector3(0.86, 0.05, 0.30), Vector3(0.0, 1.44, 0.22), DARK)
		for ex: float in [-0.41, 0.41]:
			to.box(Vector3(0.06, 0.22, 0.30), Vector3(ex, 1.54, 0.22), DARK)
		for lx: float in [-0.26, 0.26]:
			to.box(Vector3(0.08, 0.09, 0.14), Vector3(lx, 1.40, 0.22), IRON)
		to.lamp(Vector3(0.76, 0.15, 0.28), Vector3(0.0, 1.54, 0.22), AMBER, 3.0)
		# Crisp checker strips proud of the side panels (zero z-fighting)
		for side: float in [-1.0, 1.0]:
			for i in 4:
				var c := DARK if i % 2 == 0 else CREAM
				to.box(Vector3(0.025, 0.08, 0.14), Vector3(side * 1.24, 0.44, -1.60 + i * 0.155), c)
				to.box(Vector3(0.025, 0.08, 0.14), Vector3(side * 1.24, 0.36, -1.60 + i * 0.155), CREAM if i % 2 == 0 else DARK)


## One sculpted upward-opening gullwing door (local origin = roof cantrail hinge).
static func _build_open_door(to: MassBuilder, side: float, is_taxi: bool) -> void:
	const CREAM: Color = Color("d8ceb2")
	const MAROON: Color = Color("5f2422")
	var roof_col: Color = CREAM if is_taxi else LIVERY
	# Offsets relative to DOOR_HINGE (±0.62, 1.32, -0.06)
	var ox: float = side * 0.40 # outer beltline sits ~1.02 m from car centerline
	var half_len: float = 0.68
	# Solid upper roof-lip hinge flap + steel window frame ribs
	to.box(Vector3(0.22, 0.08, half_len * 1.62), Vector3(side * 0.06, 0.01, -0.05), roof_col)
	_post_thick(to, Vector3(side * 0.04, -0.04, -0.60), Vector3(ox - side * 0.06, -0.60, -0.60), 0.065, DARK)
	_post_thick(to, Vector3(side * 0.04, -0.04, 0.50), Vector3(ox - side * 0.06, -0.60, 0.50), 0.065, DARK)
	_post_thick(to, Vector3(side * 0.04, -0.04, -0.05), Vector3(ox - side * 0.04, -0.60, -0.05), 0.042, DARK)
	# Angled gullwing window pane following the tumblehome slope
	var slope := Basis(Vector3.BACK, side * 0.56)
	to.pane(Vector3(0.02, 0.66, half_len * 1.50), Vector3(side * 0.22, -0.32, -0.05), slope)
	# Lower thick muscular door skin + waist crease + chrome flush handle
	to.box(Vector3(0.12, 0.48, half_len * 1.98), Vector3(ox - side * 0.03, -0.86, -0.05), LIVERY)
	to.box(Vector3(0.14, 0.07, half_len * 1.98), Vector3(ox - side * 0.02, -0.64, -0.05), DARK)
	to.box(Vector3(0.15, 0.08, half_len * 1.96), Vector3(ox - side * 0.02, -1.06, -0.05), IRON)
	to.box(Vector3(0.04, 0.04, 0.22), Vector3(ox + side * 0.048, -0.74, 0.34), CHROME)
	# Inner padded maroon door card + armrest + glowing amber safety edge pip
	to.box(Vector3(0.04, 0.40, half_len * 1.78), Vector3(ox - side * 0.10, -0.86, -0.05), MAROON)
	to.box(Vector3(0.09, 0.06, 0.52), Vector3(ox - side * 0.13, -0.82, 0.06), DARK)
	to.lamp(Vector3(0.04, 0.04, 0.18), Vector3(ox - side * 0.03, -1.09, -0.05), AMBER, 2.8)
	if is_taxi:
		# Proud by 0.035 m outside door skin so zero z-fighting at any angle/distance!
		for i in 8:
			var z_c: float = -0.60 + i * 0.165
			to.box(Vector3(0.020, 0.088, 0.158), Vector3(ox + side * 0.062, -0.82, z_c), DARK if i % 2 == 0 else CREAM)
			to.box(Vector3(0.020, 0.088, 0.158), Vector3(ox + side * 0.062, -0.908, z_c), CREAM if i % 2 == 0 else DARK)


## Blade Runner 1982 Spinner twin-grip steering yoke (local origin = hub pivot).
static func _build_yoke(to: MassBuilder) -> void:
	# Central heavy hub casting + illuminated artificial horizon telemetry pod
	to.box(Vector3(0.165, 0.105, 0.06), Vector3(0.0, 0.0, 0.0), DARK)
	to.box(Vector3(0.145, 0.078, 0.025), Vector3(0.0, 0.005, 0.032), IRON)
	to.lamp(Vector3(0.105, 0.020, 0.015), Vector3(0.0, 0.018, 0.046), ICE.darkened(0.08), 1.6)
	to.lamp(Vector3(0.028, 0.014, 0.015), Vector3(-0.036, -0.014, 0.046), AMBER, 1.8)
	to.lamp(Vector3(0.028, 0.014, 0.015), Vector3(0.036, -0.014, 0.046), TAIL, 1.8)
	# Swept fighter-style twin lower arms + open top (classic 1982 Spinner silhouette!)
	for side: float in [-1.0, 1.0]:
		var arm_tilt := Basis(Vector3.BACK, -side * 0.24)
		to.box(Vector3(0.16, 0.042, 0.044), Vector3(side * 0.135, -0.028, 0.0), IRON, arm_tilt)
		to.box(Vector3(0.082, 0.030, 0.036), Vector3(side * 0.20, 0.014, 0.006), CHROME, Basis(Vector3.BACK, side * 0.18))
		# Vertical canted ribbed pistol grips with red/amber thumb switches
		var grip_tilt := Basis(Vector3.BACK, -side * 0.14) * Basis(Vector3.RIGHT, 0.12)
		to.box(Vector3(0.046, 0.19, 0.052), Vector3(side * 0.225, 0.022, 0.022), DARK, grip_tilt)
		for rib: int in 4:
			to.box(Vector3(0.050, 0.013, 0.056), Vector3(side * 0.225, -0.038 + rib * 0.034, 0.022), IRON, grip_tilt)
		to.lamp(Vector3(0.024, 0.022, 0.024), Vector3(side * 0.214, 0.118, 0.036), TAIL if side < 0.0 else AMBER, 2.2)


## Muscular armored forward hover nacelle (horizontal ducted lift pod, not a wheel).
static func _add_front_nacelle(to: MassBuilder, at: Vector3, size: Vector3, side: float) -> void:
	var half := size * 0.5
	var before := to.frame
	to.frame = before * Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), at)
	to.prism(PackedVector2Array([
		Vector2(-half.z, -half.y * 0.8), Vector2(-half.z, half.y * 0.72), Vector2(-half.z * 0.45, half.y),
		Vector2(half.z * 0.58, half.y * 0.92), Vector2(half.z, half.y * 0.22), Vector2(half.z * 0.88, -half.y * 0.85),
	]), -half.x, half.x, DARK)
	# Sculpted beveled outer armor cheek painted in body livery
	to.frame = before * Transform3D(Basis(Vector3.BACK, -side * 0.20) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
			at + Vector3(side * (half.x - 0.04), 0.02, 0.0))
	to.prism(PackedVector2Array([
		Vector2(-half.z * 0.78, -half.y * 0.62), Vector2(-half.z * 0.70, half.y * 0.66),
		Vector2(half.z * 0.58, half.y * 0.68), Vector2(half.z * 0.84, 0.0), Vector2(half.z * 0.72, -half.y * 0.66),
	]), -0.045, 0.045, LIVERY)
	to.frame = before * Transform3D(Basis.IDENTITY, at)
	to.box(Vector3(size.x * 0.78, 0.05, size.z * 0.80), Vector3(0.0, half.y + 0.01, -0.02), IRON)
	# Recessed glowing ram-air intake & underside cyan hover cushion
	to.box(Vector3(size.x * 0.76, size.y * 0.48, 0.08), Vector3(0.0, 0.01, -half.z - 0.01), GLASS)
	to.lamp(Vector3(size.x * 0.52, 0.05, 0.05), Vector3(0.0, -0.03, -half.z - 0.03), ICE, 2.4)
	to.lamp(Vector3(size.x * 0.70, 0.04, size.z * 0.68), Vector3(0.0, -half.y - 0.01, 0.0), ICE, 3.6)
	to.frame = before


## Shrouded twin-vane rear vector-thrust turbine pod (heavy muscular housing).
static func _add_rear_thruster(to: MassBuilder, at: Vector3, size: Vector3, side: float) -> void:
	var half := size * 0.5
	var before := to.frame
	to.frame = before * Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), at)
	to.prism(PackedVector2Array([
		Vector2(-half.z, -half.y * 0.78), Vector2(-half.z, half.y * 0.65), Vector2(-half.z * 0.55, half.y),
		Vector2(half.z * 0.45, half.y), Vector2(half.z, half.y * 0.35), Vector2(half.z * 0.90, -half.y),
		Vector2(-half.z * 0.75, -half.y),
	]), -half.x, half.x, DARK)
	# Sculpted beveled outer armor cheek
	to.frame = before * Transform3D(Basis(Vector3.BACK, -side * 0.18) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
			at + Vector3(side * (half.x - 0.03), 0.02, -0.04))
	to.prism(PackedVector2Array([
		Vector2(-half.z * 0.78, -half.y * 0.60), Vector2(-half.z * 0.68, half.y * 0.68),
		Vector2(half.z * 0.42, half.y * 0.70), Vector2(half.z * 0.76, 0.10), Vector2(half.z * 0.68, -half.y * 0.66),
	]), -0.05, 0.05, LIVERY)
	to.frame = before * Transform3D(Basis.IDENTITY, at)
	to.box(Vector3(size.x * 0.86, 0.07, size.z * 0.58), Vector3(0.0, half.y + 0.02, -0.10), IRON)
	# Twin horizontal thrust-vector vanes + bright cyan plasma core clearly visible aft
	to.lamp(Vector3(size.x * 0.72, size.y * 0.50, 0.08), Vector3(0.0, 0.0, half.z + 0.03), ICE, 5.4)
	to.box(Vector3(size.x * 0.84, 0.04, 0.14), Vector3(0.0, 0.06, half.z + 0.08), IRON)
	to.box(Vector3(size.x * 0.84, 0.04, 0.14), Vector3(0.0, -0.07, half.z + 0.08), IRON)
	to.lamp(Vector3(size.x * 0.66, 0.04, size.z * 0.66), Vector3(0.0, -half.y - 0.01, 0.0), ICE, 3.6)
	to.frame = before


## A post from one point to another.
static func _post(to: MassBuilder, from: Vector3, end: Vector3, color: Color) -> void:
	_post_thick(to, from, end, 0.07, color)


static func _post_thick(to: MassBuilder, from: Vector3, end: Vector3, thick: float, color: Color) -> void:
	to.box(Vector3(thick, thick, from.distance_to(end) + thick), (from + end) * 0.5, color,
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

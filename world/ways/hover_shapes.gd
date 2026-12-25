# =============================================================================
# hover_shapes.gd — HoverShapes: what flies between the towers besides the bus.
#
# The car, the van and the truck come from Blender (tools/coachwork/README.md), each with
# its lines and as an outline for farther off. The car is the one people get into
# (HoverCar). From afar all of them are one mesh of a few triangles that is made here. All
# take their colour from the instance, so each is a MultiMesh (HoverFleet).
#
# The origin is under the middle, where the skids touch, -Z the front.
# =============================================================================
extends RefCounted
class_name HoverShapes

## In the order of hover_from_afar.gdshaderinc.
enum Kind { CAR, VAN, TRUCK }

## Width, height and length, metres.
const SIZES: Dictionary[Kind, Vector3] = {
	Kind.CAR: Vector3(2.2, 1.55, 5.0),
	Kind.VAN: Vector3(2.4, 2.4, 6.0),
	Kind.TRUCK: Vector3(3.0, 3.1, 9.3),
}
## Dirty enamel, nothing that shouts.
const LIVERIES: Array[Color] = [
	Color("7d3b2c"), Color("35525a"), Color("8a7a52"), Color("4c5560"), Color("9a8f7c"),
	Color("2e3c46"), Color("a0652a"), Color("5d6b52"), Color("6e6a66"), Color("7a2f2a"),
]
## In the Glare: pearl, or black.
const LIVERIES_HIGH: Array[Color] = [
	Color("ced4da"), Color("ced4da"), Color("ced4da"), Color("404750"), Color("404750"),
]
const DARK: Color = Color("1b252c")
const IRON: Color = Color("384856")
const GLASS: Color = Color("0e171d")
const ICE: Color = Color("8ce5df")
const HEAD: Color = Color("fff2d0")
const CHROME: Color = Color("8b9499")

## Of the car one gets into: a jet, a wing, and where the right ones are.
const JET: Vector3 = Vector3(0.18, 0.55, 0.91)
const JET_AT: Vector3 = Vector3(1.0, 0.295, 1.94)
const WING: Vector3 = Vector3(0.13, 0.55, 0.86)
const WING_AT: Vector3 = Vector3(1.0, 0.392, -1.78)
## And of its yoke, from the middle: where the right hand holds it.
const YOKE_GRIP: Vector2 = Vector2(0.191, 0.012)

const COACH: PackedScene = preload("res://assets/vehicles/blackrock.glb")
const FREIGHT: PackedScene = preload("res://assets/vehicles/freight.glb")
## How high the floor of all three is over the skids, and how high over that floor the bars
## of light are, at the nose and at the stern.
const FLOOR_UP: float = 0.09
const BARS_AT: Dictionary[Kind, Vector2] = {
	Kind.CAR: Vector2(0.395, 0.57),
	Kind.VAN: Vector2(0.47, 0.665),
	Kind.TRUCK: Vector2(0.6, 0.545),
}
## What holds the car up are pads below it, of three slats that shine: where the right ones
## are, from the floor, how large a slat is, and how far from one to the next.
const PADS_AT: Array[Vector3] = [Vector3(0.585, -0.13, -1.54), Vector3(0.585, -0.13, 1.46)]
const SLAT: Vector2 = Vector2(0.35, 0.06)
const SLATS_APART: float = 0.15

## Of every kind the one with its lines and the outline.
static var _meshes: Array[Mesh] = []
static var _far_mesh: ArrayMesh = null
static var _lifter: MassBuilder = null


## Somebody from nearer, or their outline.
static func get_mesh(kind: Kind, is_outline: bool) -> Mesh:
	if _meshes.is_empty():
		var coach := COACH.instantiate()
		_meshes.append(_add_pads(_get_part(coach, ^"Cruise"), false))
		_meshes.append(_add_pads(_get_part(coach, ^"Horizon"), true))
		coach.free()
		var freight := FREIGHT.instantiate()
		for part: NodePath in [^"Van", ^"VanFar", ^"Truck", ^"TruckFar"]:
			_meshes.append(_get_part(freight, part))
		freight.free()
	return _meshes[kind * 2 + int(is_outline)]


static func _get_part(model: Node, part: NodePath) -> Mesh:
	return (model.get_node(part) as MeshInstance3D).mesh


## From a deck one sees the lanes from below, and there only the version with a cabin has
## its pads. On the outline a pad is a single light, half as bright.
static func _add_pads(car: Mesh, is_outline: bool) -> ArrayMesh:
	var arrays := car.surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var half := Vector3(SLAT.x, 0.0, SLAT.y + (SLATS_APART * 2.0 if is_outline else 0.0)) * 0.5
	## The less alpha the brighter (coachwork.gdshader).
	var light := Color(ICE.srgb_to_linear(), 0.8 if is_outline else 0.6)
	for pad in PADS_AT:
		for side: float in [-1.0, 1.0]:
			for slat: float in [0.0] if is_outline else [-1.0, 0.0, 1.0]:
				var middle := Vector3(pad.x * side, pad.y, pad.z + slat * SLATS_APART)
				for i: int in [0, 1, 2, 0, 2, 3]:
					indices.append(corners.size() + i)
				for turn: Vector2 in [Vector2(-1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0)]:
					corners.append(middle + half * Vector3(turn.x, 0.0, turn.y))
					normals.append(Vector3.DOWN)
					colors.append(light)
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = corners
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh


## The colour of somebody by a number that stays theirs. Whoever is from the Glare has one
## of its own.
static func get_livery(number: int, is_high: bool) -> Color:
	var liveries := LIVERIES_HIGH if is_high else LIVERIES
	return liveries[number % liveries.size()]


## A hover from afar, a few pixels long: a hull, what stands on it, the lamps and the glow
## below. Only the faces somebody could see, for there are thousands. Every corner of it is
## in three places, on the car, on the van and on the truck, and the shader takes one of them
## (hover_from_afar.gdshaderinc).
static func get_far_mesh() -> ArrayMesh:
	if _far_mesh != null:
		return _far_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for channel: int in [0, 2]:
		surface.set_custom_format(channel, SurfaceTool.CUSTOM_RGBA_FLOAT)
		surface.set_custom_format(channel + 1, SurfaceTool.CUSTOM_RGBA8_SNORM)
	## Of the three, a block by its corners on the right: at the front below and above, then at
	## the back. The hull of the truck is its load, and its cab what stands before it.
	var hulls: Array[PackedVector3Array] = [
		[Vector3(1.0, 0.1, -2.42), Vector3(1.0, 0.7, -2.42), Vector3(1.0, 0.1, 2.4), Vector3(1.0, 0.9, 2.4)],
		[Vector3(1.03, 0.1, -2.95), Vector3(0.98, 0.7, -2.95), Vector3(1.05, 0.1, 2.95), Vector3(1.1, 1.05, 2.95)],
		[Vector3(1.26, 0.3, -2.1), Vector3(1.26, 3.12, -2.1), Vector3(1.26, 0.3, 4.48), Vector3(1.26, 3.12, 4.48)],
	]
	var tops: Array[PackedVector3Array] = [
		[Vector3(0.87, 0.74, -1.25), Vector3(0.77, 1.5, -0.4), Vector3(0.88, 0.86, 1.95), Vector3(0.77, 1.5, 0.95)],
		[Vector3(1.04, 0.8, -2.55), Vector3(0.92, 2.1, -1.45), Vector3(1.09, 1.0, 2.93), Vector3(0.95, 2.3, 2.8)],
		[Vector3(1.13, 0.3, -4.65), Vector3(1.05, 2.45, -3.7), Vector3(1.27, 0.3, -2.35), Vector3(1.1, 3.05, -2.35)],
	]
	var bellies: Array[PackedVector3Array] = [hulls[0], hulls[1],
		[Vector3(1.1, 0.1, -4.5), Vector3.ZERO, Vector3(1.15, 0.1, 4.5), Vector3.ZERO]]
	var heads := _get_far_lamps([Vector3(0.85, 0.49, -2.48), Vector3(0.93, 0.56, -3.0), Vector3(1.05, 0.69, -4.68)])
	var tails := _get_far_lamps([Vector3(0.85, 0.66, 2.46), Vector3(0.88, 0.75, 3.0), Vector3(1.0, 0.63, 4.66)])
	## How much of a face is livery, of the car, the van and the truck. The rest is glass, or
	## the module that is somebody else's.
	_add_far(surface, [Vector3.LEFT, Vector3.RIGHT], hulls, Vector3(1.0, 1.0, 0.5))
	_add_far(surface, [Vector3.UP], hulls, Vector3(1.0, 1.0, 0.6))
	_add_far(surface, [Vector3.FORWARD, Vector3.BACK], hulls, Vector3(1.0, 1.0, 0.0))
	_add_far(surface, [Vector3.LEFT, Vector3.RIGHT], tops, Vector3(0.0, 0.75, 0.8))
	_add_far(surface, [Vector3.UP], tops, Vector3(1.0, 1.0, 1.0))
	_add_far(surface, [Vector3.FORWARD], tops, Vector3(0.0, 0.0, 0.12))
	_add_far(surface, [Vector3.BACK], tops, Vector3(0.0, 1.0, 1.0))
	_add_far(surface, [Vector3.DOWN], bellies, Vector3.ZERO, Color(0.0, 0.0, 0.0, 0.12))
	_add_far(surface, [Vector3.FORWARD, Vector3.UP, Vector3.DOWN], heads, Vector3.ZERO, Color(0.0, 1.0, 0.0, 0.0))
	_add_far(surface, [Vector3.BACK, Vector3.UP, Vector3.DOWN], tails, Vector3.ZERO, Color(0.0, 0.0, 1.0, 0.0))
	surface.index()
	_far_mesh = surface.commit()
	return _far_mesh


## A bar of light on each of the three, by its end on the right.
static func _get_far_lamps(ends: Array[Vector3]) -> Array[PackedVector3Array]:
	var lamps: Array[PackedVector3Array] = []
	for end in ends:
		var corners := PackedVector3Array()
		for z: float in [-0.04, 0.04]:
			for y: float in [-0.09, 0.09]:
				corners.append(end + Vector3(0.0, y, z))
		lamps.append(corners)
	return lamps


## Those faces of a block, on all three at once.
static func _add_far(to: SurfaceTool, faces: Array[Vector3], blocks: Array[PackedVector3Array],
		livery: Vector3, light: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var truck := blocks[Kind.TRUCK]
	var middle := (truck[0] + truck[3]) * 0.5
	to.set_uv(Vector2(0.0, middle.y))
	to.set_uv2(Vector2(middle.z, 0.0))
	to.set_color(Color(livery[Kind.TRUCK], light.g, light.b, light.a))
	for facing in faces:
		var across := (Vector3.UP if facing.y == 0.0 else Vector3.FORWARD).cross(facing)
		var up := facing.cross(across)
		var corners: Array[PackedVector3Array] = []
		var turned: Array[Vector3] = []
		for block in blocks:
			var four := PackedVector3Array()
			for turn: Vector2 in [Vector2(-1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0)]:
				var way := facing + across * turn.x + up * turn.y
				var right := block[int(way.z > 0.0) * 2 + int(way.y > 0.0)]
				four.append(Vector3(right.x * signf(way.x), right.y, right.z))
			corners.append(four)
			turned.append((four[2] - four[0]).cross(four[1] - four[0]).normalized())
		to.set_normal(turned[Kind.TRUCK])
		for i: int in [0, 1, 2, 0, 2, 3]:
			for kind: Kind in [Kind.CAR, Kind.VAN]:
				var there := corners[kind][i]
				to.set_custom(kind * 2, Color(there.x, there.y, there.z, livery[kind]))
				to.set_custom(kind * 2 + 1, Color(turned[kind].x, turned[kind].y, turned[kind].z))
			to.add_vertex(corners[Kind.TRUCK][i])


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
	if _lifter == null:
		_lifter = MassBuilder.new()
		_lifter.frame = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		add_engine(_lifter, Vector3.ZERO, 1.5, 4.2, IRON)
		_lifter.frame = Transform3D.IDENTITY
		_lifter.lamp(Vector3(1.8, 0.1, 1.8), Vector3(0.0, -2.15, 0.0), ICE, 6.0)
	return _lifter

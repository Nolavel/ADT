# =============================================================================
# mass_builder.gd — MassBuilder: large plain masses (docs/3D_ART_BIBLE.md §1)
# put together in code, as ONE mesh and the boxes that make it solid.
#
# A car is sixty masses and a train four cars; as nodes that is a draw call
# each. Here everything painted and everything that shines is one surface
# (vfx/shaders/painted_mass.gdshader), glass is a second one. Build once, call
# furnish() for every copy: the mesh and the shapes are shared.
# =============================================================================
extends RefCounted
class_name MassBuilder

const PAINT: ShaderMaterial = preload("res://assets/tres/painted_mass.tres")
const GLASS: StandardMaterial3D = preload("res://assets/tres/cabin_glass.tres")
## Emission of the brightest lamp: LAMP in the shader.
const BRIGHTEST: float = 8.0

const FACES: Array[Vector3] = [
	Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD,
]

var _paint := SurfaceTool.new()
var _glass := SurfaceTool.new()
var _has_paint: bool = false
var _has_glass: bool = false
var _solids: Array[Dictionary] = []
var _mesh: ArrayMesh = null
## Everything is put down in this frame: turn it to build something askew.
var frame: Transform3D = Transform3D.IDENTITY


func _init() -> void:
	_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glass.begin(Mesh.PRIMITIVE_TRIANGLES)


## A painted box. `size` and the middle of it, metres.
func box(size: Vector3, at: Vector3, color: Color, turn: Basis = Basis.IDENTITY) -> void:
	_has_paint = true
	_add_box(_paint, size, frame * Transform3D(turn, at), color.srgb_to_linear())


## A box that shines.
func lamp(size: Vector3, at: Vector3, color: Color, energy: float = 2.0,
		turn: Basis = Basis.IDENTITY) -> void:
	_has_paint = true
	var shade := color.srgb_to_linear()
	shade.a = 1.0 - clampf(energy / BRIGHTEST, 0.0, 1.0)
	_add_box(_paint, size, frame * Transform3D(turn, at), shade)


## A sheet of glass: a box with one side next to nothing.
func pane(size: Vector3, at: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	_has_glass = true
	_add_box(_glass, size, frame * Transform3D(turn, at), Color.WHITE)


## Something to bump into, not to see.
func solid(size: Vector3, at: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solids.append({"shape": shape, "at": frame * Transform3D(turn, at)})


## A painted box one can bump into.
func block(size: Vector3, at: Vector3, color: Color, turn: Basis = Basis.IDENTITY) -> void:
	box(size, at, color, turn)
	solid(size, at, turn)


## A convex outline in X and Y, clockwise as seen from +Z, drawn out along Z from
## the lower to the higher.
func prism(outline: PackedVector2Array, from_z: float, to_z: float, color: Color) -> void:
	_has_paint = true
	_paint.set_color(color.srgb_to_linear())
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_quad(_paint, frame * Vector3(a.x, a.y, from_z), frame * Vector3(b.x, b.y, from_z),
				frame * Vector3(b.x, b.y, to_z), frame * Vector3(a.x, a.y, to_z))
	for i in range(1, outline.size() - 1):
		_triangle(_paint, outline, [0, i, i + 1], to_z)
		_triangle(_paint, outline, [0, i + 1, i], from_z)


## Two clockwise sections, looking along -Z. Match corners to keep the shoulder creases.
func loft(front: PackedVector2Array, rear: PackedVector2Array, start: float, end: float, color: Color) -> void:
	assert(front.size() == rear.size())
	_has_paint = true
	_paint.set_color(color.srgb_to_linear())
	for i in front.size():
		var j := (i + 1) % front.size()
		_quad(_paint, frame * Vector3(front[i].x, front[i].y, start),
				frame * Vector3(front[j].x, front[j].y, start),
				frame * Vector3(rear[j].x, rear[j].y, end),
				frame * Vector3(rear[i].x, rear[i].y, end))
	for i in range(1, front.size() - 1):
		_triangle(_paint, rear, [0, i, i + 1], end)
		_triangle(_paint, front, [0, i + 1, i], start)


## A closed shell. Blend along each rail but keep transverse creases sharp.
## Only the two exposed ends receive caps.
func sweep(rings: Array[PackedVector2Array], depths: PackedFloat32Array, color: Color) -> void:
	_has_paint = true
	_paint.set_color(color.srgb_to_linear())
	var count := rings[0].size()
	for i in count:
		var points := PackedVector3Array()
		for k in rings.size():
			for j in [i, (i + 1) % count]:
				var p := rings[k][j]
				points.append(frame * Vector3(p.x, p.y, depths[k]))
		var normals := PackedVector3Array()
		for k in rings.size():
			var chord := points[2 * k + 1] - points[2 * k]
			for edge in 2:
				var prev := points[2 * maxi(k - 1, 0) + edge]
				var next := points[2 * mini(k + 1, rings.size() - 1) + edge]
				normals.append((next - prev).cross(chord).normalized())
		for k in rings.size() - 1:
			for offset in [0, 1, 3, 0, 3, 2]:
				var index: int = 2 * k + offset
				_paint.set_normal(normals[index])
				_paint.add_vertex(points[index])
	for i in range(1, count - 1):
		_triangle(_paint, rings[-1], [0, i, i + 1], depths[-1])
		_triangle(_paint, rings[0], [0, i + 1, i], depths[0])


## Flush trim has no hidden back or side faces.
func patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_has_paint = true
	_paint.set_color(color.srgb_to_linear())
	_quad(_paint, frame * a, frame * b, frame * c, frame * d)


func window(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_has_glass = true
	_glass.set_color(Color.WHITE)
	_quad(_glass, frame * a, frame * b, frame * c, frame * d)


## An outline for prism(): round, as far as eight corners go.
static func get_ring(radius: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in 8:
		ring.append(Vector2.from_angle(-TAU * (i + 0.5) / 8.0) * radius)
	return ring


func get_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = ArrayMesh.new()
		if _has_paint:
			_add_surface(_paint, PAINT)
		if _has_glass:
			_add_surface(_glass, GLASS)
	return _mesh


## From afar the engine draws it coarser (Copies), but never without its lamps: they are
## small, and at night they are what one sees.
func _add_surface(surface: SurfaceTool, material: Material) -> void:
	surface.index()
	var arrays := surface.commit_to_arrays()
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var plain := PackedInt32Array()
	var lamps := PackedInt32Array()
	for i in range(0, all.size(), 3):
		(lamps if colors[all[i]].a < 0.999 else plain).append_array(all.slice(i, i + 3))
	arrays[Mesh.ARRAY_INDEX] = plain
	var coarser := Copies.get_coarser(arrays, lamps)
	arrays[Mesh.ARRAY_INDEX] = all
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], coarser)
	_mesh.surface_set_material(_mesh.get_surface_count() - 1, material)


## Puts a copy into `parent`, and what is solid of it into `body`.
func furnish(parent: Node3D, body: CollisionObject3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = get_mesh()
	parent.add_child(instance)
	if body != null:
		add_solids(body)
	return instance


## The same thing in many places, for one draw call a surface. All of them near each
## other or on the move: what is spread over the map is for Copies.
func multiply(places: Array[Transform3D]) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = get_mesh()
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	return multimesh


func add_solids(body: CollisionObject3D) -> Array[CollisionShape3D]:
	var colliders: Array[CollisionShape3D] = []
	for entry: Dictionary in _solids:
		var collider := CollisionShape3D.new()
		collider.shape = entry["shape"]
		collider.transform = entry["at"]
		body.add_child(collider)
		colliders.append(collider)
	return colliders


func _add_box(surface: SurfaceTool, size: Vector3, at: Transform3D, color: Color) -> void:
	surface.set_color(color)
	var half := size * 0.5
	for face in FACES:
		var across := Vector3(face.y, face.z, face.x).abs()
		var up := face.cross(across)
		var middle := face * half
		var a := across * half
		var b := up * half
		_quad(surface, at * (middle - a + b), at * (middle + a + b),
				at * (middle + a - b), at * (middle - a - b))


## Four corners clockwise as seen from the front, which is Godot's front face.
func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	for corner: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(corner)


func _triangle(surface: SurfaceTool, outline: PackedVector2Array, corners: Array, z: float) -> void:
	var points: Array[Vector3] = []
	for i: int in corners:
		points.append(frame * Vector3(outline[i].x, outline[i].y, z))
	surface.set_normal((points[2] - points[0]).cross(points[1] - points[0]).normalized())
	for point in points:
		surface.add_vertex(point)

# =============================================================================
# copies.gd — Copies: one thing in many places of a ten-kilometre map.
#
# As ONE MultiMesh they are one draw call, and as soon as a single copy is in sight the
# engine draws every one of them, each in full detail. Here they lie in cells of the
# map: a cell nobody looks at is left out, and a far one is drawn with a coarser version
# of the thing. Those versions the engine makes itself (ImporterMesh), and it takes one
# when the difference would be less than a pixel.
# =============================================================================
extends RefCounted
class_name Copies

## Metres along a cell. Smaller ones leave out more and cost more draw calls.
const CELL: float = 900.0


static func add(parent: Node3D, title: String, what: Mesh, places: Array[Transform3D],
		material: Material = null, casts_shadow: bool = false, cell: float = CELL) -> Node3D:
	var cells: Dictionary[Vector3i, Array] = {}
	for place in places:
		var key := Vector3i((place.origin / cell).floor())
		if not cells.has(key):
			cells[key] = []
		cells[key].append(place)
	var root := Node3D.new()
	root.name = title
	for key in cells:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = what
		multimesh.instance_count = cells[key].size()
		for i in multimesh.instance_count:
			multimesh.set_instance_transform(i, cells[key][i])
		var instance := MultiMeshInstance3D.new()
		instance.name = "Cell_%d_%d_%d" % [key.x, key.y, key.z]
		instance.multimesh = multimesh
		instance.material_override = material
		if not casts_shadow:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.add_child(instance)
	parent.add_child(root)
	return root


## A mesh of one surface, with coarser versions of itself in it.
static func make_mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], get_coarser(arrays))
	return mesh


## Those versions: by how far they are off, metres, what is left of the triangles. The
## ones in `keep` are left in all of them. Threads may ask as well.
static func get_coarser(arrays: Array, keep: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	const MERGED_UP_TO: float = 60.0
	const SPLIT_FROM: float = 25.0
	var versions: Dictionary = {}
	if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return versions
	var made := ImporterMesh.new()
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.generate_lods(MERGED_UP_TO, SPLIT_FROM, [])
	for i in made.get_surface_lod_count(0):
		var left := made.get_surface_lod_indices(0, i)
		left.append_array(keep)
		versions[made.get_surface_lod_size(0, i)] = left
	return versions

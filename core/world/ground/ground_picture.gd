# =============================================================================
# ground_picture.gd — GroundPicture: what one sees of the terrain, cut in pieces.
#
# The grid of the collider itself, so nobody stands in the air. As one mesh it was half
# a million triangles, and as many again in each of the four cascades of the sun. In
# pieces the engine leaves out what is behind the eye or far from a shadow, and draws
# those far away coarser. Pieces keep their edges as they are, so no gap opens between
# a fine one and a coarse one. What lies under the ice is not there at all.
# =============================================================================
extends Node3D
class_name GroundPicture

## Corners of the grid along a piece, less one.
const CELLS: int = 64
## How soon it gets coarser: 1 is when the difference measures a pixel. There is no
## line in the paint that follows a corner of the grid.
const FINENESS: float = 0.4
## Nothing of a piece this far under the ice shows, metres.
const UNDER_THE_ICE: float = 1.0

var _heights: PackedFloat32Array
## The same with the corners missing that are lost to a hole (GroundOpenings).
var _holed: PackedFloat32Array
var _width: int
var _cell: float
## Of every piece its arrays and the coarser versions of it.
var _made: Array[Array] = []
var _corners: Array[Vector2i] = []


## `at` is the frame of the collider, whose unit is one cell.
func _init(heights: PackedFloat32Array, holed: PackedFloat32Array, width: int, at: Transform3D, material: Material) -> void:
	name = "GroundPicture"
	_heights = heights
	_holed = holed
	_width = width
	_cell = at.basis.get_scale().x
	var ice := WorldSystems.SEA_LEVEL - UNDER_THE_ICE - at.origin.y
	for z in range(0, _width - 1, CELLS):
		for x in range(0, _width - 1, CELLS):
			if _get_top(Vector2i(x, z)) > ice:
				_corners.append(Vector2i(x, z))
	_made.resize(_corners.size())
	WorkerThreadPool.wait_for_group_task_completion(
			WorkerThreadPool.add_group_task(_make_piece, _corners.size(), -1, true, "ground picture"))
	var half := (_width - 1) * 0.5
	for i in _corners.size():
		var piece := MeshInstance3D.new()
		piece.name = "Piece_%d_%d" % [_corners[i].x / CELLS, _corners[i].y / CELLS]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made[i][0], [], _made[i][1])
		piece.mesh = mesh
		piece.material_override = material
		piece.lod_bias = FINENESS
		piece.position = Vector3(_corners[i].x - half, 0.0, _corners[i].y - half) * _cell
		add_child(piece)
	_made.clear()


## The pieces of ground beside the holes, in the world, that far under the collider. Only once this
## is in the tree.
func add_beside(faces: PackedVector3Array, material: Material, under: float) -> void:
	const CELL: float = 240.0
	var cells: Dictionary[Vector2i, SurfaceTool] = {}
	for i in range(0, faces.size(), 3):
		var cell := Vector2i(floori(faces[i].x / CELL), floori(faces[i].z / CELL))
		if not cells.has(cell):
			cells[cell] = SurfaceTool.new()
			cells[cell].begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:
			cells[cell].set_normal(_get_normal(faces[i + k]))
			cells[cell].add_vertex(faces[i + k])
	for cell: Vector2i in cells:
		var piece := MeshInstance3D.new()
		piece.name = "Beside_%d_%d" % [cell.x, cell.y]
		piece.mesh = cells[cell].commit()
		piece.material_override = material
		add_child(piece)
		piece.global_transform = Transform3D(Basis.IDENTITY, Vector3.DOWN * under)


## Between the corners of the grid as light sees it there.
func _get_normal(point: Vector3) -> Vector3:
	var grid := Vector2(point.x, point.z) / _cell + Vector2.ONE * (_width - 1) * 0.5
	var x := floori(grid.x)
	var z := floori(grid.y)
	var part := grid - Vector2(x, z)
	var corner := func(at_x: int, at_z: int) -> Vector3:
		return Vector3(_get_height(at_x - 1, at_z) - _get_height(at_x + 1, at_z), 2.0 * _cell,
				_get_height(at_x, at_z - 1) - _get_height(at_x, at_z + 1)).normalized()
	return (corner.call(x, z) as Vector3).lerp(corner.call(x + 1, z), part.x).lerp(
			(corner.call(x, z + 1) as Vector3).lerp(corner.call(x + 1, z + 1), part.x), part.y).normalized()


func _get_top(corner: Vector2i) -> float:
	var top := -INF
	for z in range(corner.y, mini(corner.y + CELLS + 1, _width)):
		for x in range(corner.x, mini(corner.x + CELLS + 1, _width)):
			top = maxf(top, _heights[z * _width + x])
	return top


func _get_height(x: int, z: int) -> float:
	return _heights[clampi(z, 0, _width - 1) * _width + clampi(x, 0, _width - 1)]


## On a thread of its own: nothing here touches the tree or the renderer.
func _make_piece(i: int) -> void:
	var corner := _corners[i]
	var wide := mini(CELLS, _width - 1 - corner.x)
	var long := mini(CELLS, _width - 1 - corner.y)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for z in range(corner.y, corner.y + long + 1):
		for x in range(corner.x, corner.x + wide + 1):
			points.append(Vector3((x - corner.x) * _cell, _get_height(x, z), (z - corner.y) * _cell))
			normals.append(Vector3(_get_height(x - 1, z) - _get_height(x + 1, z), 2.0 * _cell,
					_get_height(x, z - 1) - _get_height(x, z + 1)).normalized())
	## Cut along the same diagonal as the collider.
	var corners := PackedInt32Array()
	for z in long:
		for x in wide:
			var a := z * (wide + 1) + x
			var here := (corner.y + z) * _width + corner.x + x
			var across := _holed[here + 1] + _holed[here + _width]
			if not is_nan(across + _holed[here]):
				corners.append_array([a, a + 1, a + wide + 1])
			if not is_nan(across + _holed[here + _width + 1]):
				corners.append_array([a + 1, a + wide + 2, a + wide + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = corners
	_made[i] = [arrays, Copies.get_coarser(arrays)]

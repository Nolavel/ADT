# =============================================================================
# ground_height.gd — GroundHeight: how high the ground is at a point, read from
# the terrain collider's own array.
#
# For systems that lay something out in _ready(), before the physics server has
# anything to answer a ray with. The ground is the island or the frozen sea,
# whichever is higher. Buildings are not on it: whoever needs to miss those
# keeps to the avenues and the ring boulevard, which
# tools/city_generator/city_layout.gd leaves open.
# =============================================================================
extends RefCounted
class_name GroundHeight

## Distance between the points of a line laid over the ground, metres.
const LINE_STEP: float = 30.0

var _heights: PackedFloat32Array
var _size: Vector2i
var _to_grid: Transform3D
var _sea: float


func _init(tree: SceneTree) -> void:
	var terrain := find_terrain(tree)
	if terrain == null:
		push_error("[GroundHeight] no HeightMapShape3D in group 'floor' - the ground is all sea")
		_to_grid = Transform3D.IDENTITY
	else:
		var shape := terrain.shape as HeightMapShape3D
		_heights = GroundOpenings.get_heights(shape)
		_size = Vector2i(shape.map_width, shape.map_depth)
		_to_grid = terrain.global_transform.affine_inverse()
	_sea = (_to_grid * Vector3(0.0, WorldSystems.SEA_LEVEL, 0.0)).y


static func find_terrain(tree: SceneTree) -> CollisionShape3D:
	for body in tree.get_nodes_in_group(&"floor"):
		for child in body.get_children():
			var collider := child as CollisionShape3D
			if collider != null and collider.shape is HeightMapShape3D:
				return collider
	return null


## Height of the ground at a point of the map (world X, world Z), of the street where one lies
## there (StreetBed).
func at(point: Vector2) -> float:
	var street := StreetBed.find_height(point)
	if not is_nan(street):
		return street
	var grid := _to_grid * Vector3(point.x, 0.0, point.y) \
			+ Vector3(_size.x - 1, 0.0, _size.y - 1) * 0.5
	var cell := Vector2i(floori(grid.x), floori(grid.z))
	var part := Vector2(grid.x - cell.x, grid.z - cell.y)
	var near := lerpf(_corner(cell), _corner(cell + Vector2i(1, 0)), part.x)
	var far := lerpf(_corner(cell + Vector2i(0, 1)), _corner(cell + Vector2i(1, 1)), part.x)
	return lerpf(near, far, part.y) - _sea + WorldSystems.SEA_LEVEL


## The same as the collider has it: two triangles to a cell, not a smooth sheet.
func get_surface(point: Vector2) -> float:
	var grid := _find(point)
	var cell := Vector2i(floori(grid.x), floori(grid.y))
	var part := grid - Vector2(cell)
	var b := _corner(cell + Vector2i(1, 0))
	var c := _corner(cell + Vector2i(0, 1))
	var height: float
	if part.x + part.y <= 1.0:
		var a := _corner(cell)
		height = a + (b - a) * part.x + (c - a) * part.y
	else:
		var d := _corner(cell + Vector2i(1, 1))
		height = d + (c - d) * (1.0 - part.x) + (b - d) * (1.0 - part.y)
	return height - _sea + WorldSystems.SEA_LEVEL


## Smooth, for light.
func get_normal(point: Vector2) -> Vector3:
	const REACH: float = 4.0
	return Vector3(at(point - Vector2(REACH, 0.0)) - at(point + Vector2(REACH, 0.0)), 2.0 * REACH,
			at(point - Vector2(0.0, REACH)) - at(point + Vector2(0.0, REACH))).normalized()


## The triangles of the collider that may lie under an outline, seen from above.
func get_triangles(outline: PackedVector2Array) -> Array[PackedVector2Array]:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in outline:
		var grid := _find(point)
		low = low.min(grid)
		high = high.max(grid)
	var found: Array[PackedVector2Array] = []
	for z in range(floori(low.y), floori(high.y) + 1):
		for x in range(floori(low.x), floori(high.x) + 1):
			var a := _get_place(Vector2(x, z))
			var b := _get_place(Vector2(x + 1, z))
			var c := _get_place(Vector2(x, z + 1))
			found.append(PackedVector2Array([a, b, c]))
			found.append(PackedVector2Array([b, _get_place(Vector2(x + 1, z + 1)), c]))
	return found


func _find(point: Vector2) -> Vector2:
	var grid := _to_grid * Vector3(point.x, 0.0, point.y)
	return Vector2(grid.x, grid.z) + Vector2(_size.x - 1, _size.y - 1) * 0.5


func _get_place(grid: Vector2) -> Vector2:
	var half := Vector2(_size.x - 1, _size.y - 1) * 0.5
	var place := _to_grid.affine_inverse() * Vector3(grid.x - half.x, 0.0, grid.y - half.y)
	return Vector2(place.x, place.z)


## Lowest (x) and highest (y) ground under a square of the map.
func under(centre: Vector2, half_side: float) -> Vector2:
	var low := INF
	var high := -INF
	for x in range(-2, 3):
		for y in range(-2, 3):
			var height := at(centre + Vector2(x, y) * half_side * 0.5)
			low = minf(low, height)
			high = maxf(high, height)
	return Vector2(low, high)


## The same line on the map, raised wherever it comes closer to the ground than
## `clearance`, with a point every LINE_STEP. The points it was given stay among
## them; `kept` receives where.
func lay_over(line: PackedVector3Array, clearance: float, kept: PackedInt32Array) -> PackedVector3Array:
	var laid := PackedVector3Array()
	for i in line.size() - 1:
		kept.append(laid.size())
		var steps := maxi(ceili(line[i].distance_to(line[i + 1]) / LINE_STEP), 1)
		for step in steps:
			laid.append(line[i].lerp(line[i + 1], float(step) / steps))
	kept.append(laid.size())
	laid.append(line[-1])

	var needed := PackedFloat32Array()
	for point in laid:
		needed.append(maxf(point.y, at(Vector2(point.x, point.z)) + clearance))
	## Averaging the highest of the neighbours rounds the hill off and can never
	## dip below what is needed: every one of the averaged values already covers
	## the point itself.
	var ridge := _windowed(needed, true)
	var smooth := _windowed(ridge, false)
	for i in laid.size():
		laid[i].y = smooth[i]
	return laid


func _windowed(values: PackedFloat32Array, take_highest: bool) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in values.size():
		var window := values.slice(maxi(i - 2, 0), mini(i + 3, values.size()))
		var value := window[0]
		for k in range(1, window.size()):
			value = maxf(value, window[k]) if take_highest else value + window[k]
		result.append(value if take_highest else value / window.size())
	return result


func _corner(cell: Vector2i) -> float:
	if cell.x < 0 or cell.y < 0 or cell.x >= _size.x or cell.y >= _size.y:
		return _sea
	return maxf(_heights[cell.y * _size.x + cell.x], _sea)

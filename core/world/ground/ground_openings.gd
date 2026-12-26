# =============================================================================
# ground_openings.gd — GroundOpenings: holes in the terrain, at the mouths of tunnels and along
# the streets.
#
# The ground is a grid of heights. Behind the mouth of a tunnel (QuarterPlan.portals) it rises
# through the bore, and a street with its ditches (StreetBed) is far finer than seven metres from
# corner to corner. There it is open, for the eye and for whoever walks in. A grid can only lose
# whole corners, and with a corner all that hangs on it: what of that lies outside of the hole is
# put back as triangles cut along its edge. The collider, the picture (GroundPicture) and the
# navmesh all take the same ones.
#
# How high the ground is there does not change: whoever asks gets the whole of it
# (get_heights(), GroundHeight).
# =============================================================================
extends RefCounted
class_name GroundOpenings

## Of an opening, from the middle of the floor in the mouth: half its width, how far under
## the floor and over it, how far out of the mountain and into it, metres. Beyond that the
## ground is over the vault: it is cut one cell deep behind the mouth and rises within the
## next (GroundGrading).
const HALF_WIDTH: float = 10.8
const BELOW: float = 0.7
const ABOVE: float = 18.2
const OUT: float = 0.6
const IN: float = 14.4

const WHOLE: StringName = &"whole_heights"
const FACES: StringName = &"faces_beside_openings"


## The heights of the terrain without the holes in it.
static func get_heights(shape: HeightMapShape3D) -> PackedFloat32Array:
	return shape.get_meta(WHOLE, shape.map_data)


## The triangles that stand in for lost corners, in the world.
static func get_faces(shape: HeightMapShape3D) -> PackedVector3Array:
	return shape.get_meta(FACES, PackedVector3Array())


## From the unit cube, -1 to 1 along every axis, to the opening behind a mouth.
static func get_box(portal: Transform3D) -> Transform3D:
	var half := Vector3(HALF_WIDTH, (ABOVE + BELOW) * 0.5, (OUT + IN) * 0.5)
	return portal * Transform3D(Basis.from_scale(half), Vector3(0.0, (ABOVE - BELOW) * 0.5, (OUT - IN) * 0.5))


## Opens the terrain at the mouths of tunnels and along the streets. From then on the collider has
## holes, and `faces` beside them.
static func punch(terrain: CollisionShape3D, portals: Array[Transform3D], beds: Array[StreetBed]) -> void:
	var shape := terrain.shape as HeightMapShape3D
	var heights := get_heights(shape)
	shape.set_meta(WHOLE, heights)
	shape.set_meta(FACES, PackedVector3Array())
	if portals.is_empty() and beds.is_empty():
		return
	var boxes: Array[Transform3D] = []
	for portal in portals:
		boxes.append(get_box(portal))
	var width := shape.map_width
	var at := terrain.global_transform
	var into := at.affine_inverse()
	var half := Vector2(width - 1, shape.map_depth - 1) * 0.5
	var corner := func(index: int) -> Vector3:
		@warning_ignore("integer_division")
		return at * Vector3(index % width - half.x, heights[index], index / width - half.y)
	var lost: Dictionary[int, bool] = {}
	## A triangle that has to go loses the corner nearest to the middle of the hole.
	var lose := func(triangle: PackedInt32Array, get_reach: Callable) -> void:
		if lost.has(triangle[0]) or lost.has(triangle[1]) or lost.has(triangle[2]):
			return
		var nearest := triangle[0]
		for index in triangle:
			if get_reach.call(corner.call(index)) < get_reach.call(corner.call(nearest)):
				nearest = index
		lost[nearest] = true

	for box in boxes:
		var bounds := into * (box * AABB(-Vector3.ONE, Vector3.ONE * 2.0))
		for index in _get_cells(bounds.position, bounds.end, half, width):
			for triangle: PackedInt32Array in _get_triangles(index, width):
				var points := PackedVector3Array([corner.call(triangle[0]), corner.call(triangle[1]), corner.call(triangle[2])])
				if _carve(points, box).size() != 1:
					lose.call(triangle, func(point: Vector3) -> float: return _get_reach(point, box))
	for bed in beds:
		for i in bed.places.size() - 1:
			var gap := bed.get_gap(i)
			var middle := (gap[0] + gap[2]) * 0.5
			var low := gap[0].min(gap[1]).min(gap[2]).min(gap[3])
			var high := gap[0].max(gap[1]).max(gap[2]).max(gap[3])
			for index in _get_cells(into * Vector3(low.x, 0.0, low.y), into * Vector3(high.x, 0.0, high.y), half, width):
				for triangle: PackedInt32Array in _get_triangles(index, width):
					var outline := PackedVector2Array()
					for k in triangle:
						var point: Vector3 = corner.call(k)
						outline.append(Vector2(point.x, point.z))
					if not Geometry2D.intersect_polygons(outline, gap).is_empty():
						lose.call(triangle, func(point: Vector3) -> float: return Vector2(point.x, point.z).distance_to(middle))

	var faces := PackedVector3Array()
	var seen: Dictionary[int, bool] = {}
	for index: int in lost:
		for cell: int in [index, index - 1, index - width, index - width - 1]:
			if seen.has(cell):
				continue
			seen[cell] = true
			for triangle: PackedInt32Array in _get_triangles(cell, width):
				if not (lost.has(triangle[0]) or lost.has(triangle[1]) or lost.has(triangle[2])):
					continue
				var pieces: Array[PackedVector3Array] = [
					PackedVector3Array([corner.call(triangle[0]), corner.call(triangle[1]), corner.call(triangle[2])])]
				var ground := Plane(pieces[0][0], pieces[0][1], pieces[0][2])
				for box in boxes:
					var left: Array[PackedVector3Array] = []
					for piece in pieces:
						left.append_array(_carve(piece, box))
					pieces = left
				for piece in _cut_streets(pieces, ground, beds):
					var corners := Geometry2D.triangulate_polygon(_flatten(piece))
					for i in range(0, corners.size(), 3):
						var three := [piece[corners[i]], piece[corners[i + 1]], piece[corners[i + 2]]]
						if (three[2] - three[0]).cross(three[1] - three[0]).y < 0.0:
							three.reverse()
						faces.append_array(three)
	var holed := heights.duplicate()
	for index: int in lost:
		holed[index] = NAN
	shape.map_data = holed
	shape.set_meta(FACES, faces)
	var beside := ConcavePolygonShape3D.new()
	beside.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.name = "BesideOpenings"
	collider.shape = beside
	terrain.get_parent().add_child(collider)
	collider.global_transform = Transform3D.IDENTITY


## What of flat pieces of the ground lies beside the streets.
static func _cut_streets(pieces: Array[PackedVector3Array], ground: Plane, beds: Array[StreetBed]) -> Array[PackedVector3Array]:
	for bed in beds:
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for piece in pieces:
			for point in piece:
				low = low.min(Vector2(point.x, point.z))
				high = high.max(Vector2(point.x, point.z))
		for i: int in bed.get_near(low, high):
			var gap := bed.get_gap(i)
			var left: Array[PackedVector3Array] = []
			for piece in pieces:
				for outline in Geometry2D.clip_polygons(_flatten(piece), gap):
					var lifted := PackedVector3Array()
					for point in outline:
						lifted.append(Vector3(point.x, (ground.d - ground.normal.x * point.x - ground.normal.z * point.y) / ground.normal.y, point.y))
					left.append(lifted)
			pieces = left
	return pieces


static func _flatten(piece: PackedVector3Array) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for point in piece:
		flat.append(Vector2(point.x, point.z))
	return flat


## By their first corner the cells of the grid between two points of it.
static func _get_cells(low: Vector3, high: Vector3, half: Vector2, width: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for z in range(floori(low.z + half.y) - 1, ceili(high.z + half.y) + 1):
		for x in range(floori(low.x + half.x) - 1, ceili(high.x + half.x) + 1):
			found.append(z * width + x)
	return found


## The two of a cell of the grid, by the corner they begin at, cut as the engine cuts them.
static func _get_triangles(index: int, width: int) -> Array[PackedInt32Array]:
	return [PackedInt32Array([index, index + 1, index + width]), PackedInt32Array([index + 1, index + width + 1, index + width])]


static func _get_reach(point: Vector3, box: Transform3D) -> float:
	var inside := (box.affine_inverse() * point).abs()
	return maxf(inside.x, inside.z)


## What is left of a flat piece outside of a box: the piece itself where the two do not meet.
static func _carve(piece: PackedVector3Array, box: Transform3D) -> Array[PackedVector3Array]:
	var left: Array[PackedVector3Array] = []
	var rest := box.affine_inverse() * piece
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var within := PackedVector3Array()
			var beyond := PackedVector3Array()
			for i in rest.size():
				var a := rest[i]
				var b := rest[(i + 1) % rest.size()]
				var over_a := a[axis] * side - 1.0
				var over_b := b[axis] * side - 1.0
				(within if over_a <= 0.0 else beyond).append(a)
				if (over_a < 0.0) != (over_b < 0.0) and absf(over_a - over_b) > 1e-6:
					var cut := a.lerp(b, over_a / (over_a - over_b))
					within.append(cut)
					beyond.append(cut)
			if beyond.size() > 2:
				left.append(box * beyond)
			rest = within
			if rest.size() < 3:
				return [piece]
	return left

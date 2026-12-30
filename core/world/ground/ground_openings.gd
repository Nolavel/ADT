# =============================================================================
# ground_openings.gd — GroundOpenings: holes in the terrain, where a street cuts into a slope.
#
# The ground is a grid of heights, seven metres from corner to corner. A lane two metres wide
# between a wall and a house is far finer than that. There the terrain is open, for the eye and
# for whoever walks in, and a floor and walls of the quarter are what there is (QuarterPlan.openings).
# A grid can only lose whole corners, and with a corner all that hangs on it: what of that lies
# outside of the hole is put back as triangles cut along its edge. The collider, the picture
# (GroundPicture) and the navmesh all take the same ones.
#
# How high the ground is there does not change: whoever asks gets the whole of it
# (get_heights(), GroundHeight).
# =============================================================================
extends RefCounted
class_name GroundOpenings

const WHOLE: StringName = &"whole_heights"
const FACES: StringName = &"faces_beside_openings"
## Metres. A triangle no wider than this is not ground.
const SPLINTER: float = 0.01


## The heights of the terrain without the holes in it.
static func get_heights(shape: HeightMapShape3D) -> PackedFloat32Array:
	return shape.get_meta(WHOLE, shape.map_data)


## The triangles that stand in for lost corners, in the world.
static func get_faces(shape: HeightMapShape3D) -> PackedVector3Array:
	return shape.get_meta(FACES, PackedVector3Array())


## Opens the terrain under outlines seen from above, each of them convex. From then on the collider
## has holes, and `faces` beside them.
static func punch(terrain: CollisionShape3D, outlines: Array[PackedVector2Array]) -> void:
	var shape := terrain.shape as HeightMapShape3D
	var heights := get_heights(shape)
	shape.set_meta(WHOLE, heights)
	shape.set_meta(FACES, PackedVector3Array())
	if outlines.is_empty():
		return
	var holes: Array[Hole] = []
	for outline in outlines:
		holes.append(Hole.new(outline))
	var width := shape.map_width
	var at := terrain.global_transform
	var into := at.affine_inverse()
	var half := Vector2(width - 1, shape.map_depth - 1) * 0.5
	var corner := func(index: int) -> Vector3:
		@warning_ignore("integer_division")
		return at * Vector3(index % width - half.x, heights[index], index / width - half.y)
	## What of the holes reaches into a triangle, by its first corner and which of the two it is.
	var cut_by: Dictionary[Vector2i, PackedInt32Array] = {}
	var lost: Dictionary[int, bool] = {}
	for i in holes.size():
		var low := into * holes[i].low
		var high := into * holes[i].high
		for z in range(maxi(floori(low.z + half.y), 0), mini(ceili(high.z + half.y), shape.map_depth - 1)):
			for x in range(maxi(floori(low.x + half.x), 0), mini(ceili(high.x + half.x), width - 1)):
				var index := z * width + x
				var both := _get_triangles(index, width)
				for k in 2:
					var three := both[k]
					var points := PackedVector3Array([corner.call(three[0]), corner.call(three[1]), corner.call(three[2])])
					if not holes[i].meets(points):
						continue
					var key := Vector2i(index, k)
					if not cut_by.has(key):
						cut_by[key] = PackedInt32Array()
					cut_by[key].append(i)
					if lost.has(three[0]) or lost.has(three[1]) or lost.has(three[2]):
						continue
					## It has to go: the corner nearest to the middle of the hole does.
					var nearest := 0
					for n in range(1, 3):
						if points[n].distance_squared_to(holes[i].middle) < points[nearest].distance_squared_to(holes[i].middle):
							nearest = n
					lost[three[nearest]] = true

	var faces := PackedVector3Array()
	var seen: Dictionary[int, bool] = {}
	for index: int in lost:
		for cell: int in [index, index - 1, index - width, index - width - 1]:
			if seen.has(cell):
				continue
			seen[cell] = true
			var both := _get_triangles(cell, width)
			for k in 2:
				var three := both[k]
				if not (lost.has(three[0]) or lost.has(three[1]) or lost.has(three[2])):
					continue
				var pieces: Array[PackedVector3Array] = [PackedVector3Array([corner.call(three[0]), corner.call(three[1]), corner.call(three[2])])]
				for i in cut_by.get(Vector2i(cell, k), PackedInt32Array()):
					var left: Array[PackedVector3Array] = []
					for piece in pieces:
						left.append_array(holes[i].carve(piece))
					pieces = left
				for piece in pieces:
					for n in range(1, piece.size() - 1):
						if not _is_splinter(piece[0], piece[n], piece[n + 1]):
							faces.append_array([piece[0], piece[n], piece[n + 1]])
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


## Between two holes that share an edge rounding leaves a little of the ground. Nobody sees it, but one walks into it.
static func _is_splinter(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	return (b - a).cross(c - a).length() < SPLINTER * longest


## The two of a cell of the grid, by the corner they begin at, cut as the engine cuts them.
static func _get_triangles(index: int, width: int) -> Array[PackedInt32Array]:
	return [PackedInt32Array([index, index + 1, index + width]), PackedInt32Array([index + 1, index + width + 1, index + width])]


## Something convex that is taken out of the ground, all the way down and up: what lies behind
## all of its planes.
class Hole extends RefCounted:
	const THIN: float = 1e-4

	var planes: Array[Plane] = []
	var middle: Vector3
	var low := Vector3(INF, 0.0, INF)
	var high := Vector3(-INF, 0.0, -INF)

	func _init(outline: PackedVector2Array) -> void:
		var sum := Vector2.ZERO
		for point in outline:
			sum += point / outline.size()
			low = low.min(Vector3(point.x, 0.0, point.y))
			high = high.max(Vector3(point.x, 0.0, point.y))
		middle = Vector3(sum.x, 0.0, sum.y)
		for i in outline.size():
			var along := outline[(i + 1) % outline.size()] - outline[i]
			var out := along.orthogonal().normalized()
			if out.dot(outline[i] - sum) < 0.0:
				out = -out
			planes.append(Plane(Vector3(out.x, 0.0, out.y), Vector3(outline[i].x, 0.0, outline[i].y)))

	func meets(piece: PackedVector3Array) -> bool:
		var left := carve(piece)
		return left.size() != 1 or left[0] != piece

	## What is left of a flat piece beside it: the piece itself where the two do not meet.
	func carve(piece: PackedVector3Array) -> Array[PackedVector3Array]:
		var left: Array[PackedVector3Array] = []
		var rest := piece
		for plane in planes:
			var within := PackedVector3Array()
			var beyond := PackedVector3Array()
			for i in rest.size():
				var a := rest[i]
				var b := rest[(i + 1) % rest.size()]
				var over_a := plane.distance_to(a)
				var over_b := plane.distance_to(b)
				if over_a <= THIN:
					within.append(a)
				if over_a >= -THIN:
					beyond.append(a)
				if over_a < -THIN and over_b > THIN or over_a > THIN and over_b < -THIN:
					var cut := a.lerp(b, over_a / (over_a - over_b))
					within.append(cut)
					beyond.append(cut)
			if within.size() < 3:
				return [piece]
			if beyond.size() > 2:
				left.append(beyond)
			rest = within
		return left

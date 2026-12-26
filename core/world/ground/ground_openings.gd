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
	var holes: Array[Hole] = []
	for portal in portals:
		holes.append(Hole.of_a_box(get_box(portal)))
	for bed in beds:
		for gap in bed.gaps:
			holes.append(Hole.of_an_outline(gap))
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


## The two of a cell of the grid, by the corner they begin at, cut as the engine cuts them.
static func _get_triangles(index: int, width: int) -> Array[PackedInt32Array]:
	return [PackedInt32Array([index, index + 1, index + width]), PackedInt32Array([index + 1, index + width + 1, index + width])]


## Something convex that is taken out of the ground: what lies behind all of its planes.
class Hole extends RefCounted:
	const THIN: float = 1e-4

	var planes: Array[Plane] = []
	var middle: Vector3
	var low: Vector3
	var high: Vector3

	static func of_a_box(box: Transform3D) -> Hole:
		var hole := Hole.new()
		for axis in 3:
			for side: float in [-1.0, 1.0]:
				var out := box.basis[axis] * side
				hole.planes.append(Plane(out.normalized(), box.origin + out))
		hole.middle = box.origin
		var bounds := box * AABB(-Vector3.ONE, Vector3.ONE * 2.0)
		hole.low = bounds.position
		hole.high = bounds.end
		return hole

	## All the way down and up, under an outline seen from above.
	static func of_an_outline(outline: PackedVector2Array) -> Hole:
		var hole := Hole.new()
		var sum := Vector2.ZERO
		hole.low = Vector3(INF, 0.0, INF)
		hole.high = Vector3(-INF, 0.0, -INF)
		for point in outline:
			sum += point / outline.size()
			hole.low = hole.low.min(Vector3(point.x, 0.0, point.y))
			hole.high = hole.high.max(Vector3(point.x, 0.0, point.y))
		hole.middle = Vector3(sum.x, 0.0, sum.y)
		for i in outline.size():
			var along := outline[(i + 1) % outline.size()] - outline[i]
			var out := along.orthogonal().normalized()
			if out.dot(outline[i] - sum) < 0.0:
				out = -out
			hole.planes.append(Plane(Vector3(out.x, 0.0, out.y), Vector3(outline[i].x, 0.0, outline[i].y)))
		return hole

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

# =============================================================================
# ground_openings.gd — GroundOpenings: the mouths of tunnels in the terrain.
#
# The ground is a grid of heights, and behind the mouth of a tunnel (QuarterPlan.portals)
# it rises through the bore. There it is open, for the eye and for whoever walks in. The
# picture leaves out what lies in the box of an opening (aogashima_terrain.gdshader). The
# collider can only lose whole corners of the grid, and with a corner all that hangs on
# it: what of that lies outside of the box is put back as triangles cut along the box.
#
# How high the ground is there does not change: whoever asks gets the whole of it
# (get_heights(), GroundHeight).
# =============================================================================
extends RefCounted
class_name GroundOpenings

## As many as the shader has room for.
const MOST: int = 8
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


static func punch(terrain: CollisionShape3D, portals: Array[Transform3D]) -> void:
	var shape := terrain.shape as HeightMapShape3D
	var heights := get_heights(shape)
	shape.set_meta(WHOLE, heights)
	shape.set_meta(FACES, PackedVector3Array())
	if portals.is_empty():
		return
	var boxes: Array[Transform3D] = []
	for portal in portals:
		boxes.append(get_box(portal))
	var width := shape.map_width
	var at := terrain.global_transform
	var half := Vector2(width - 1, shape.map_depth - 1) * 0.5
	var corner := func(index: int) -> Vector3:
		@warning_ignore("integer_division")
		return at * Vector3(index % width - half.x, heights[index], index / width - half.y)

	var lost: Dictionary[int, bool] = {}
	for box in boxes:
		var bounds := at.affine_inverse() * (box * AABB(-Vector3.ONE, Vector3.ONE * 2.0))
		for z in range(floori(bounds.position.z + half.y) - 1, ceili(bounds.end.z + half.y) + 1):
			for x in range(floori(bounds.position.x + half.x) - 1, ceili(bounds.end.x + half.x) + 1):
				for triangle: PackedInt32Array in _get_triangles(z * width + x, width):
					var points := PackedVector3Array([corner.call(triangle[0]), corner.call(triangle[1]), corner.call(triangle[2])])
					if _carve(points, box).size() == 1:
						continue
					## It has to go, and with the corner nearest to the middle the least goes with it.
					var nearest := triangle[0]
					for index in triangle:
						if _get_reach(corner.call(index), box) < _get_reach(corner.call(nearest), box):
							nearest = index
					if not (lost.has(triangle[0]) or lost.has(triangle[1]) or lost.has(triangle[2])):
						lost[nearest] = true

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
				for box in boxes:
					var left: Array[PackedVector3Array] = []
					for piece in pieces:
						left.append_array(_carve(piece, box))
					pieces = left
				for piece in pieces:
					for i in range(2, piece.size()):
						faces.append_array([piece[0], piece[i - 1], piece[i]])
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


## For the picture of the ground: three rows of a matrix for each opening, from the world
## into its cube.
static func tell(material: ShaderMaterial, portals: Array[Transform3D]) -> void:
	var rows := PackedVector4Array()
	rows.resize(MOST * 3)
	for i in mini(portals.size(), MOST):
		var into := get_box(portals[i]).affine_inverse()
		for row in 3:
			rows[i * 3 + row] = Vector4(into.basis.x[row], into.basis.y[row], into.basis.z[row], into.origin[row])
	if portals.size() > MOST:
		push_error("[GroundOpenings] %d mouths of tunnels, the shader knows of %d" % [portals.size(), MOST])
	material.set_shader_parameter("openings", rows)
	material.set_shader_parameter("opening_count", mini(portals.size(), MOST))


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

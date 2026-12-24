# =============================================================================
# ground_grading.gd — GroundGrading: cuts the terrain to the streets laid on it, and
# shows the very ground that people stand on.
#
# The collider is a grid of heights, the picture was a second one read from an
# 8-bit image: on average 0.7 m lower and up to 4 m off, so everybody stood in the
# air. Now both are the grid of the collider.
#
# Called once by StreetSystem before anybody asks GroundHeight for anything.
# =============================================================================
extends RefCounted
class_name GroundGrading

## The bed lies this far under a street, or a triangle of the terrain that is seven
## metres long comes up through the asphalt.
const DEPTH: float = 0.45
## How steep the ground beside a street may stand, up and down.
const SLOPE: float = 0.75
## Farther from the edge of a street than this the ground stays as it is.
const REACH: float = 16.0
const STEP: float = 3.0
## The picture lies a little under the collider: a sole on it does not flicker.
const PICTURE_UNDER: float = 0.03


static func lay(tree: SceneTree, streets: Array[StreetLine]) -> void:
	var terrain := GroundHeight.find_terrain(tree)
	if terrain == null:
		push_error("[GroundGrading] no HeightMapShape3D in group 'floor'")
		return
	var shape := terrain.shape as HeightMapShape3D
	var heights := shape.map_data
	var on_land := streets.filter(func(street: StreetLine) -> bool: return not street.is_on_ice())
	for street: StreetLine in on_land:
		_cut(heights, shape, terrain.global_transform, street, true)
	## Where two streets meet, the bank of the higher one would lie on the lower.
	for street: StreetLine in on_land:
		_cut(heights, shape, terrain.global_transform, street, false)
	shape.map_data = heights
	_show(terrain, shape, heights)


## Every corner of the grid near a street looks for the nearest point of it: under
## the street it goes to the bed, beside it no farther off than SLOPE lets it.
static func _cut(heights: PackedFloat32Array, shape: HeightMapShape3D, at: Transform3D,
		street: StreetLine, fills_up: bool) -> void:
	var to_grid := at.affine_inverse()
	var cell := at.basis.get_scale().x
	var half := Vector2(shape.map_width - 1, shape.map_depth - 1) * 0.5
	## Half a cell more, for a corner outside still bends the triangle inside.
	var bed := street.get_half_width() + cell
	var span := ceili((bed + REACH) / cell)
	var away: Dictionary[int, float] = {}
	var level: Dictionary[int, float] = {}
	for i in ceili(street.get_length() / STEP) + 1:
		var point := to_grid * street.get_point(minf(i * STEP, street.get_length()))
		var middle := Vector2i(roundi(point.x + half.x), roundi(point.z + half.y))
		for z in range(maxi(middle.y - span, 0), mini(middle.y + span + 1, shape.map_depth)):
			for x in range(maxi(middle.x - span, 0), mini(middle.x + span + 1, shape.map_width)):
				var corner := z * shape.map_width + x
				var distance := Vector2(x - half.x - point.x, z - half.y - point.z).length() * cell
				if distance < away.get(corner, bed + REACH):
					away[corner] = distance
					level[corner] = point.y
	for corner: int in away:
		var bed_level := level[corner] - DEPTH
		var room := maxf(away[corner] - bed, 0.0) * SLOPE
		heights[corner] = clampf(heights[corner], bed_level - room if fills_up else -INF, bed_level + room)


## One vertex of the picture for every corner of the grid.
static func _show(terrain: CollisionShape3D, shape: HeightMapShape3D, heights: PackedFloat32Array) -> void:
	var picture := terrain.get_parent().get_parent().get_node_or_null(^"TerrainVisual") as MeshInstance3D
	var material := picture.material_override as ShaderMaterial if picture != null else null
	var plane := picture.mesh as PlaneMesh if picture != null else null
	if material == null or plane == null:
		push_warning("[GroundGrading] no TerrainVisual beside the collider: streets will lie buried")
		return
	plane.subdivide_width = shape.map_width - 2
	plane.subdivide_depth = shape.map_depth - 2
	var image := Image.create_from_data(
			shape.map_width, shape.map_depth, false, Image.FORMAT_RF, heights.to_byte_array())
	material.set_shader_parameter("heightmap", ImageTexture.create_from_image(image))
	material.set_shader_parameter("height_range", 1.0)
	material.set_shader_parameter("grid", Vector2(shape.map_width, shape.map_depth))
	material.set_shader_parameter("cell", terrain.global_basis.get_scale().x)
	picture.global_position.y = terrain.global_position.y - PICTURE_UNDER

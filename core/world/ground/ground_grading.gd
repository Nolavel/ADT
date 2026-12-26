# =============================================================================
# ground_grading.gd — GroundGrading: cuts the terrain to the ways laid on it and to the
# floors of the quarters (QuarterPlan), opens it at the mouths of their tunnels
# (GroundOpenings), and shows the very ground that people stand on.
#
# The collider is a grid of heights, the picture was a second one read from an
# 8-bit image: on average 0.7 m lower and up to 4 m off, so everybody stood in the
# air. Now both are the grid of the collider.
#
# Called once by WaySystem before anybody asks GroundHeight for anything.
# =============================================================================
extends RefCounted
class_name GroundGrading

## The bed lies this far under a way, or a triangle of the terrain that is seven
## metres long comes up through the slabs.
const DEPTH: float = 0.45
## How steep the ground beside a way may stand, up and down.
const SLOPE: float = 0.75
## Farther from the edge of a way than this the ground stays as it is.
const REACH: float = 16.0
const STEP: float = 3.0
## The picture lies a little under the collider: a sole on it does not flicker.
const PICTURE_UNDER: float = 0.03
## Behind the mouth of a tunnel the mountain stands as it is, that far to either side.
const BESIDE_A_MOUTH: float = 16.0


static func lay(tree: SceneTree, ways: Array[WayLine], quarters: Array[QuarterPlan]) -> void:
	var terrain := cut(tree, ways, quarters)
	if terrain == null:
		return
	StreetBed.all.clear()
	StreetBed.lay_out_all(GroundHeight.new(tree))
	GroundOpenings.punch(terrain, _get_portals(quarters), StreetBed.all)
	_show(terrain, terrain.shape as HeightMapShape3D)


## Without showing it: planners ask as well.
static func cut(tree: SceneTree, ways: Array[WayLine], quarters: Array[QuarterPlan]) -> CollisionShape3D:
	var terrain := GroundHeight.find_terrain(tree)
	if terrain == null:
		push_error("[GroundGrading] no HeightMapShape3D in group 'floor'")
		return null
	var shape := terrain.shape as HeightMapShape3D
	var heights := GroundOpenings.get_heights(shape)
	var portals := _get_portals(quarters)
	var on_land := ways.filter(func(way: WayLine) -> bool: return way.kind == WayLine.Kind.WALK)
	for way: WayLine in on_land:
		_cut(heights, shape, terrain.global_transform, way, true)
	## Where two ways meet, the bank of the higher one would lie on the lower.
	for way: WayLine in on_land:
		_cut(heights, shape, terrain.global_transform, way, false)
	for quarter in quarters:
		for plate in quarter.places.size():
			if not quarter.kinds[plate] in [DeckPlates.Kind.PAD, DeckPlates.Kind.ROOF, DeckPlates.Kind.BORE]:
				_cut_under(heights, shape, terrain.global_transform, quarter, plate, portals)
	shape.map_data = heights
	shape.set_meta(GroundOpenings.WHOLE, heights)
	return terrain


static func _get_portals(quarters: Array[QuarterPlan]) -> Array[Transform3D]:
	var portals: Array[Transform3D] = []
	for quarter in quarters:
		portals.append_array(quarter.portals)
	return portals


## A cell behind the mouth, so that what rises there rises behind the masonry of the gate.
static func _is_in_the_mountain(point: Vector3, portals: Array[Transform3D], cell: float) -> bool:
	for portal in portals:
		var inside := portal.affine_inverse() * point
		if inside.z < -cell and inside.z > -60.0 and absf(inside.x) < BESIDE_A_MOUTH:
			return true
	return false


## A floor stands on walls of its own where the ground is lower, so nothing is filled up. At
## the foot of a flight that ends on the ground it is level with that, or one could not get on.
static func _cut_under(heights: PackedFloat32Array, shape: HeightMapShape3D, at: Transform3D,
		quarter: QuarterPlan, plate: int, portals: Array[Transform3D]) -> void:
	var cell := at.basis.get_scale().x
	var place := quarter.places[plate]
	var size := quarter.sizes[plate] * 0.5
	var reach := size.length() + cell + REACH
	var middle := at.affine_inverse() * place.origin
	var half := Vector2(shape.map_width - 1, shape.map_depth - 1) * 0.5
	var span := ceili(reach / cell)
	var from := Vector2i(roundi(middle.x + half.x), roundi(middle.z + half.y))
	var foot := (place * Vector3(0.0, 0.0, -size.y)).y if quarter.ends_on_the_ground(plate) else -INF
	for z in range(maxi(from.y - span, 0), mini(from.y + span + 1, shape.map_depth)):
		for x in range(maxi(from.x - span, 0), mini(from.x + span + 1, shape.map_width)):
			var corner := at * Vector3(x - half.x, 0.0, z - half.y)
			if _is_in_the_mountain(corner, portals, cell):
				continue
			corner.y = quarter.get_height(plate, corner)
			var inside := place.affine_inverse() * corner
			var nearest := place * Vector3(clampf(inside.x, -size.x, size.x), 0.0, clampf(inside.z, -size.y, size.y))
			var away := Vector2(corner.x - nearest.x, corner.z - nearest.z).length()
			var bed := maxf(nearest.y - DEPTH, foot) + maxf(away - cell, 0.0) * SLOPE
			var index := z * shape.map_width + x
			heights[index] = minf(heights[index], bed - at.origin.y)


## Every corner of the grid near a way looks for the nearest point of it: under
## the way it goes to the bed, beside it no farther off than SLOPE lets it.
static func _cut(heights: PackedFloat32Array, shape: HeightMapShape3D, at: Transform3D,
		way: WayLine, fills_up: bool) -> void:
	var to_grid := at.affine_inverse()
	var cell := at.basis.get_scale().x
	var half := Vector2(shape.map_width - 1, shape.map_depth - 1) * 0.5
	## Half a cell more, for a corner outside still bends the triangle inside.
	var bed := way.half_width + cell
	var span := ceili((bed + REACH) / cell)
	var away: Dictionary[int, float] = {}
	var level: Dictionary[int, float] = {}
	for i in ceili(way.get_length() / STEP) + 1:
		var point := to_grid * way.get_point(minf(i * STEP, way.get_length()))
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


## In the place of the flat plane of the scene, which is what the editor shows.
static func _show(terrain: CollisionShape3D, shape: HeightMapShape3D) -> void:
	var preview := terrain.get_parent().get_parent().get_node_or_null(^"TerrainVisual") as MeshInstance3D
	var material := preview.material_override as ShaderMaterial if preview != null else null
	if material == null:
		push_warning("[GroundGrading] no TerrainVisual beside the collider: ways will lie buried")
		return
	preview.mesh = null
	material.set_shader_parameter("heightmap", null)
	material.set_shader_parameter("has_heights", true)
	var picture := GroundPicture.new(GroundOpenings.get_heights(shape), shape.map_data, shape.map_width, terrain.global_transform, material)
	preview.add_child(picture)
	picture.global_position.y = terrain.global_position.y - PICTURE_UNDER
	picture.add_beside(GroundOpenings.get_faces(shape), material, PICTURE_UNDER)

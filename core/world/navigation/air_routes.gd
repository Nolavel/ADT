# =============================================================================
# air_routes.gd — AirRoutes: a way between the towers for whatever flies.
#
# A hover steers straight at its next point and stops dead against a wall, and
# WorldNavigationSystem knows only the ground around the player. Here the whole
# city lies as ONE FLAT MAP: a tower takes the same place on it at any height,
# so one way round it serves every stratum. 320 towers make 750 polygons, baked
# once on a background thread (0.2 s); a way costs 0.1 ms.
#
# Create it when the towers stand: StreamingSystems.initialized.
# =============================================================================
extends RefCounted
class_name AirRoutes

## Distance a route keeps from the walls. AIHoverController turns
## `arrival_radius` before a corner, so this covers what it cuts off as well.
const WALL_DISTANCE: float = 15.0
## Least height over the ground.
const CLEARANCE: float = 60.0

var _map: RID = NavigationServer2D.map_create()
var _region: RID = NavigationServer2D.region_create()
var _ground: GroundHeight


func _init(tree: SceneTree) -> void:
	_ground = GroundHeight.new(tree)
	NavigationServer2D.map_set_active(_map, true)
	NavigationServer2D.region_set_map(_region, _map)

	var half := WorldSystems.WORLD_ZONE_SIZE * 0.5
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(PackedVector2Array([
		-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y),
	]))
	for body in tree.get_nodes_in_group(&"wall"):
		var outline := _tower_outline(body)
		if not outline.is_empty():
			source.add_obstruction_outline(outline)

	var polygon := NavigationPolygon.new()
	polygon.agent_radius = WALL_DISTANCE
	NavigationServer2D.bake_from_source_geometry_data_async(
			polygon, source, _on_baked.bind(polygon))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		NavigationServer2D.free_rid(_region)
		NavigationServer2D.free_rid(_map)


## Straight up, round the towers at one height, straight down. To a place under a
## tower it leads as near as there is open sky. Before the map is ready it is the
## straight line.
func between(from: Vector3, to: Vector3) -> PackedVector3Array:
	var way := NavigationServer2D.map_get_path(
			_map, Vector2(from.x, from.z), Vector2(to.x, to.z), true)
	if way.is_empty():
		return PackedVector3Array([to])

	var altitude := maxf(from.y, to.y)
	var route := PackedVector3Array()
	for point in way:
		route.append(Vector3(point.x, altitude, point.y))
	for point in _ground.lay_over(route, CLEARANCE, PackedInt32Array()):
		altitude = maxf(altitude, point.y)
	for i in route.size():
		route[i].y = altitude
	route.append(Vector3(route[-1].x, to.y, route[-1].z))
	return route


func _on_baked(polygon: NavigationPolygon) -> void:
	NavigationServer2D.region_set_navigation_polygon(_region, polygon)


## The widest box of a tower, seen from above. Empty for what is lower than any
## route: rooms, tube stations.
func _tower_outline(body: Node) -> PackedVector2Array:
	var widest := Vector3.ZERO
	var outline := PackedVector2Array()
	for child in body.get_children():
		var collider := child as CollisionShape3D
		var box := collider.shape as BoxShape3D if collider != null else null
		if box == null or box.size.y < CLEARANCE or box.size.x <= widest.x:
			continue
		widest = box.size
		outline.clear()
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var at := collider.global_transform * Vector3(corner.x * box.size.x, 0.0, corner.y * box.size.z)
			outline.append(Vector2(at.x, at.z))
	return outline

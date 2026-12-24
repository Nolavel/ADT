# =============================================================================
# world_navigation_system.gd — WorldNavigationSystem, a WORLD_SYSTEM_SCRIPTS
# entry (world.gd). Keeps a navmesh on the ground around the player, so that
# whoever walks through NavigationComponent goes round buildings.
#
# A RING OF CHUNKS, NOT THE ISLAND. The whole island is 64 000 polygons and
# +55 MB for people who only live near the player. The ring is a few thousand,
# 2-4 ms a chunk on a background thread, and follows the same anchor
# StreamingSystems does. Beyond it there is no navmesh, and NavigationComponent
# falls back to a straight line.
#
# IT BAKES FROM THE COLLISION WORLD, never from visuals:
#   terrain    the HeightMapShape3D in group "floor", read as an array. The
#              engine's own parser copies all 524 000 of its triangles at once.
#   buildings  group "wall", each as a column without top or bottom. Towers hang
#              above the low side of a slope and sink into the high side, so
#              their real boxes would send people underneath and leave walkable
#              pockets inside.
#   the rest   static colliders on the floor layer under StreamContainer
#              (LodgingRoom), parsed by the engine.
# All of it is permanent, so a chunk is baked once. Block CONTENT carries no
# colliders today; the day it does, its chunks need baking again when the cell
# turns ACTIVE.
#
# THE BAKE NUMBERS HOLD TOGETHER, and were measured over 700 city chunks:
# neighbouring chunks only line up while edge_max_error stays at or below 1.0
# and BORDER exceeds AGENT_RADIUS, and a finer detail mesh makes slivers the
# server reports as edge errors on this 8-bit, terraced heightmap.
# =============================================================================
extends Node
class_name WorldNavigationSystem

## Side of one chunk, metres.
const CHUNK_SIZE: float = 64.0
## Chunks kept on each side of the anchor's own: at least 256 m in every
## direction. A chunk is dropped one step further out, so walking back and forth
## over a chunk border bakes nothing.
const RING_CHUNKS: int = 4

const CELL_SIZE: float = 0.5
const CELL_HEIGHT: float = 0.25
## Distance the navmesh keeps from walls. Wider than a body (0.39 m) on purpose:
## it is also how far a path may cut a corner without touching the building.
const AGENT_RADIUS: float = 1.0
const AGENT_HEIGHT: float = 2.0
## One cell at 45 degrees climbs 0.5 m.
const AGENT_MAX_CLIMB: float = 0.5
const AGENT_MAX_SLOPE: float = 45.0
## Extra ground baked around a chunk and then cut off, see the file header.
const BORDER: float = 3.0
const DETAIL_SAMPLE_DISTANCE: float = 36.0
const DETAIL_SAMPLE_MAX_ERROR: float = 10.0
## Default is 1.0, which welds distinct vertices of thin triangles together.
const MERGE_CELL_SCALE: float = 0.25
## Vertical span everything is baked in; its floor is below the lowest terrain.
const BOTTOM_Y: float = -10.0

var _player: Node3D = null
var _stream_container: Node3D = null
## The island's collider. Null until StreamingSystems has spawned Ring 0, and
## nothing is baked before that: the towers are not standing yet.
var _terrain: CollisionShape3D = null
## Everything that is not terrain, collected once and merged into every chunk.
var _obstacles := NavigationMeshSourceGeometryData3D.new()

var _regions: Dictionary[Vector2i, NavigationRegion3D] = {}
var _queue: Array[Vector2i] = []
var _center: Vector2i = Vector2i.MAX
## One bake at a time: the target machine has two cores and is loading blocks on
## the other one.
var _is_baking: bool = false
var _baking_chunk: Vector2i = Vector2i.MAX


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_stream_container = context.stream_container
	if _player == null:
		return
	var map := _player.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, CELL_SIZE)
	NavigationServer3D.map_set_cell_height(map, CELL_HEIGHT)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, MERGE_CELL_SCALE)
	StreamingSystems.initialized.connect(_on_ring0_spawned)


func _process(_delta: float) -> void:
	if _terrain == null or not is_instance_valid(_player):
		return
	var anchor := _player
	if is_instance_valid(PlayerState.current_hover):
		anchor = PlayerState.current_hover
	var center := _chunk_at(anchor.global_position)
	if center != _center:
		_center = center
		_refresh_ring()
	if not _is_baking and not _queue.is_empty():
		_start_bake(_queue.pop_front())


func _on_ring0_spawned(_cell_count: int) -> void:
	_terrain = _find_terrain()
	if _terrain == null:
		push_warning("[WorldNavigationSystem] no HeightMapShape3D in group 'floor' - no navmesh")
		return
	_collect_obstacles()


# -----------------------------------------------------------------------------
# ## ENG: The ring
# -----------------------------------------------------------------------------

func _refresh_ring() -> void:
	for chunk: Vector2i in _regions.keys():
		if _ring_distance(chunk) > RING_CHUNKS + 1:
			_regions[chunk].queue_free()
			_regions.erase(chunk)

	_queue.clear()
	for x in range(-RING_CHUNKS, RING_CHUNKS + 1):
		for y in range(-RING_CHUNKS, RING_CHUNKS + 1):
			var chunk := _center + Vector2i(x, y)
			if not _regions.has(chunk) and not (_is_baking and chunk == _baking_chunk):
				_queue.append(chunk)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(_center) < b.distance_squared_to(_center))


func _start_bake(chunk: Vector2i) -> void:
	_is_baking = true
	_baking_chunk = chunk
	var area := Rect2(Vector2(chunk) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE).grow(BORDER)
	var navigation_mesh := _make_navigation_mesh(area)
	var source := NavigationMeshSourceGeometryData3D.new()
	source.add_faces(_terrain_faces(area), _terrain.global_transform)
	source.merge(_obstacles)
	NavigationServer3D.bake_from_source_geometry_data_async(
		navigation_mesh, source, _on_chunk_baked.bind(chunk, navigation_mesh)
	)


func _on_chunk_baked(chunk: Vector2i, navigation_mesh: NavigationMesh) -> void:
	_is_baking = false
	if _ring_distance(chunk) > RING_CHUNKS + 1:
		return
	var region := NavigationRegion3D.new()
	region.navigation_mesh = navigation_mesh
	add_child(region)
	_regions[chunk] = region


func _chunk_at(point: Vector3) -> Vector2i:
	return Vector2i((Vector2(point.x, point.z) / CHUNK_SIZE).floor())


func _ring_distance(chunk: Vector2i) -> int:
	var offset := (chunk - _center).abs()
	return maxi(offset.x, offset.y)


# -----------------------------------------------------------------------------
# ## ENG: What a chunk is baked from
# -----------------------------------------------------------------------------

func _make_navigation_mesh(area: Rect2) -> NavigationMesh:
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.cell_size = CELL_SIZE
	navigation_mesh.cell_height = CELL_HEIGHT
	navigation_mesh.agent_radius = AGENT_RADIUS
	navigation_mesh.agent_height = AGENT_HEIGHT
	navigation_mesh.agent_max_climb = AGENT_MAX_CLIMB
	navigation_mesh.agent_max_slope = AGENT_MAX_SLOPE
	navigation_mesh.border_size = BORDER
	navigation_mesh.edge_max_error = 1.0
	navigation_mesh.region_min_size = 8.0
	navigation_mesh.detail_sample_distance = DETAIL_SAMPLE_DISTANCE
	navigation_mesh.detail_sample_max_error = DETAIL_SAMPLE_MAX_ERROR
	navigation_mesh.filter_walkable_low_height_spans = true
	navigation_mesh.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_LAYERS
	navigation_mesh.filter_baking_aabb = AABB(
		Vector3(area.position.x, BOTTOM_Y, area.position.y),
		Vector3(area.size.x, WorldSystems.GAMEPLAY_HEIGHT - BOTTOM_Y, area.size.y)
	)
	return navigation_mesh


func _find_terrain() -> CollisionShape3D:
	for body in get_tree().get_nodes_in_group(&"floor"):
		for child in body.get_children():
			var collider := child as CollisionShape3D
			if collider != null and collider.shape is HeightMapShape3D:
				return collider
	return null


func _collect_obstacles() -> void:
	var parsing := NavigationMesh.new()
	parsing.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	parsing.geometry_collision_mask = CollisionLayers.FLOOR
	NavigationServer3D.parse_source_geometry_data(parsing, _obstacles, _stream_container)

	for body in get_tree().get_nodes_in_group(&"wall"):
		for child in body.get_children():
			var collider := child as CollisionShape3D
			if collider == null:
				continue
			var box := collider.shape as BoxShape3D
			if box == null:
				push_warning("[WorldNavigationSystem] %s: only box walls are avoided" % body.get_path())
				continue
			var half := box.size * 0.5
			var outline := PackedVector3Array([
				Vector3(-half.x, 0.0, -half.z), Vector3(half.x, 0.0, -half.z),
				Vector3(half.x, 0.0, half.z), Vector3(-half.x, 0.0, half.z),
			])
			_obstacles.add_projected_obstruction(
				collider.global_transform * outline, BOTTOM_Y,
				WorldSystems.GAMEPLAY_HEIGHT - BOTTOM_Y, false
			)


## The terrain triangles covering an area, in the collider's own space: two per
## grid cell, wound clockwise as add_faces() requires.
func _terrain_faces(area: Rect2) -> PackedVector3Array:
	var shape := _terrain.shape as HeightMapShape3D
	var width := shape.map_width
	var heights := shape.map_data
	var half := Vector2(width - 1, shape.map_depth - 1) * 0.5
	var to_grid := _terrain.global_transform.affine_inverse()
	var low := to_grid * Vector3(area.position.x, 0.0, area.position.y)
	var high := to_grid * Vector3(area.end.x, 0.0, area.end.y)
	var from := Vector2i(maxi(floori(low.x + half.x), 0), maxi(floori(low.z + half.y), 0))
	var to := Vector2i(
		mini(ceili(high.x + half.x), width - 1), mini(ceili(high.z + half.y), shape.map_depth - 1)
	)

	var faces := PackedVector3Array()
	for z in range(from.y, to.y):
		for x in range(from.x, to.x):
			var row := z * width + x
			var a := Vector3(x - half.x, heights[row], z - half.y)
			var b := Vector3(x + 1 - half.x, heights[row + 1], z - half.y)
			var c := Vector3(x - half.x, heights[row + width], z + 1 - half.y)
			var d := Vector3(x + 1 - half.x, heights[row + width + 1], z + 1 - half.y)
			faces.append_array([a, b, c, b, d, c])
	return faces

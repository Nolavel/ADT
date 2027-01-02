# =============================================================================
# world_navigation_system.gd — WorldNavigationSystem, a WORLD_SYSTEM_SCRIPTS
# entry (world.gd). Keeps a navmesh on the ground around the player, so that
# whoever walks through NavigationComponent goes round buildings.
#
# A RING OF CHUNKS, NOT THE WORLD. The island alone is 64 000 polygons and
# +55 MB for people who only live near the player. The ring is a few thousand,
# 2-4 ms a chunk on a background thread, and follows the same anchor
# StreamingSystems does. Beyond it there is no navmesh, and NavigationComponent
# falls back to a straight line.
#
# IT BAKES FROM THE COLLISION WORLD, never from visuals:
#   ground     the terrain's HeightMapShape3D in group "floor", read as an array
#              (the engine's own parser copies all 524 000 of its triangles at
#              once), or the frozen sea wherever that lies higher. ONE surface:
#              baked as two, the ice carries on as a hidden floor under the
#              whole island and the sea bed as another under the ice.
#   buildings  group "wall", box by box, so people walk between the pilings of
#              a tower on the ice. A box blocks a little below itself too, see
#              MIN_PASSAGE.
#   openings   where a street stands in the slope there is no terrain (GroundOpenings): what is left
#              beside it comes as triangles.
#   decks      what WayMap has between the towers, with nothing under the edge:
#              the navmesh keeps off it by itself. Over the ice it is a second
#              floor, 37 m above the first. In the two upper strata the decks are
#              all there is: a ring is baked for the stratum the player is in.
#   quarters   the floors and flights of a QuarterPlan, laid over the slope. The
#              ground under them is cut away and too low to stand in.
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
## A wall thinner than this falls between the cells, turned to the grid at an
## angle, and the navmesh leads straight at it.
const THINNEST_WALL: float = CELL_SIZE * 1.5
## Distance the navmesh keeps from walls. Wider than a body (0.39 m) on purpose:
## it is also how far a path may cut a corner without touching the building.
const AGENT_RADIUS: float = 1.0
const AGENT_HEIGHT: float = 2.0
## Beside a railing, metres, and the step from which on nobody gets over there anyhow.
const BESIDE_A_RAILING: float = 0.8
const NO_DROP: float = 0.9
const RAILING_STEP: float = 2.0
## One cell at 45 degrees climbs 0.5 m.
const AGENT_MAX_CLIMB: float = 0.5
const AGENT_MAX_SLOPE: float = 45.0
## Extra ground baked around a chunk and then cut off, see the file header.
const BORDER: float = 3.0
const DETAIL_SAMPLE_DISTANCE: float = 36.0
const DETAIL_SAMPLE_MAX_ERROR: float = 10.0
## Default is 1.0, which welds distinct vertices of thin triangles together.
const MERGE_CELL_SCALE: float = 0.25
## Top of the vertical span everything is baked in: the island's heightmap ends
## at 500 m. NOT the world's ceiling, Recast holds 2 km of height at this
## CELL_HEIGHT and no more.
const TOP_Y: float = 520.0
## A building this close above the ground stands on it: what is left open is the
## slope falling away from its foot, not a passage. The 34 m under a tower on
## pilings is one.
const MIN_PASSAGE: float = 4.0

var _player: Node3D = null
var _stream_container: Node3D = null
## The island's collider. Null until StreamingSystems has spawned Ring 0, and
## nothing is baked before that: the towers are not standing yet.
var _terrain: CollisionShape3D = null
## Everything that is not terrain, collected once and merged into every chunk.
var _obstacles := NavigationMeshSourceGeometryData3D.new()
## Triangles beside the holes in the terrain, by the chunks they reach into.
var _beside: Dictionary[Vector2i, PackedVector3Array] = {}

var _regions: Dictionary[Vector2i, NavigationRegion3D] = {}
var _queue: Array[Vector2i] = []
var _center: Vector2i = Vector2i.MAX
## Place in WorldSystems.DECK_LEVELS of what the ring is baked for.
var _level: int = 0
## And how high that deck lies: those of the Glare hang at several heights, one is baked at a time.
var _height: float = WorldSystems.DECK_LEVEL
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
	var level := WorldSystems.get_stratum_by_height(anchor.global_position.y) as int
	var height := WorldSystems.get_deck_height(anchor.global_position.y) if level == WorldSystems.Stratum.GLARE else WorldSystems.DECK_LEVELS[level]
	if level != _level or height != _height:
		_level = level
		_height = height
		for chunk: Vector2i in _regions.keys():
			_regions[chunk].queue_free()
		_regions.clear()
		_center = Vector2i.MAX
	if center != _center:
		_center = center
		_refresh_ring()
	if not _is_baking and not _queue.is_empty():
		_start_bake(_queue.pop_front())


func _on_ring0_spawned(_cell_count: int) -> void:
	_terrain = GroundHeight.find_terrain(get_tree())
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
	if _level == 0:
		source.add_faces(_ground_faces(area), _terrain.global_transform)
		var beside := _get_beside(area)
		if not beside.is_empty():
			source.add_faces(beside, Transform3D.IDENTITY)
	var decks := _deck_faces(area)
	if not decks.is_empty():
		source.add_faces(decks, Transform3D.IDENTITY)
	elif _level > 0:
		## Nothing but air.
		_on_chunk_baked(chunk, _height, navigation_mesh)
		return
	source.merge(_obstacles)
	NavigationServer3D.bake_from_source_geometry_data_async(
		navigation_mesh, source, _on_chunk_baked.bind(chunk, _height, navigation_mesh)
	)


func _on_chunk_baked(chunk: Vector2i, height: float, navigation_mesh: NavigationMesh) -> void:
	_is_baking = false
	if height != _height or _ring_distance(chunk) > RING_CHUNKS + 1:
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
	var bottom := WorldSystems.SEA_LEVEL - 1.0
	var top := TOP_Y
	if _level > 0:
		bottom = _height - 3.0
		top = bottom + 12.0
	navigation_mesh.filter_baking_aabb = AABB(
		Vector3(area.position.x, bottom, area.position.y),
		Vector3(area.size.x, top - bottom, area.size.y)
	)
	return navigation_mesh


func _collect_obstacles() -> void:
	var parsing := NavigationMesh.new()
	parsing.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	parsing.geometry_collision_mask = CollisionLayers.FLOOR
	NavigationServer3D.parse_source_geometry_data(parsing, _obstacles, _stream_container)
	_fence_off_level_railings()

	for body in get_tree().get_nodes_in_group(&"wall"):
		for child in body.get_children():
			var collider := child as CollisionShape3D
			if collider == null:
				continue
			if collider.has_meta(&"navigation_boxes"):
				for bounds: AABB in collider.get_meta(&"navigation_boxes"):
					_project_box(collider.global_transform.translated_local(bounds.get_center()), bounds.size)
				continue
			var box := collider.shape as BoxShape3D
			if box == null:
				push_warning("[WorldNavigationSystem] %s: only box walls are avoided" % body.get_path())
				continue
			_project_box(collider.global_transform, box.size)


## A railing keeps nobody back where there is no drop behind it, for the bake only knows of floors: where the ground comes
## up to a street the navmesh ran on through the bars, and whoever went by it stood there and pushed.
func _fence_off_level_railings() -> void:
	var ground := GroundHeight.new(get_tree())
	var fenced := 0.0
	for quarter in WayMap.quarters:
		for line: PackedVector3Array in [quarter.rails, quarter.guards]:
			for i in range(0, line.size(), 2):
				var along := line[i + 1] - line[i]
				var flat := Vector3(along.x, 0.0, along.z)
				if flat.length() < 0.1:
					continue
				var out := flat.normalized().cross(Vector3.UP) * BESIDE_A_RAILING
				var count := ceili(flat.length() / RAILING_STEP)
				for k in count:
					var at := line[i] + along * (k + 0.5) / count
					if absf(_get_footing(ground, at + out) - _get_footing(ground, at - out)) < NO_DROP:
						var long := flat.length() / count
						_project_box(Transform3D(Basis.looking_at(flat), at + Vector3.UP * 0.5), Vector3(0.0, 1.0, long))
						fenced += long
	print("[WorldNavigationSystem] %.0f m of railing with no drop behind it" % fenced)


func _get_footing(ground: GroundHeight, at: Vector3) -> float:
	var floor_there := WayMap.get_floor(at)
	return ground.at(Vector2(at.x, at.z)) if is_nan(floor_there) else floor_there


func _project_box(at: Transform3D, size: Vector3) -> void:
	var half := size.max(Vector3(THINNEST_WALL, 0.0, THINNEST_WALL)) * 0.5
	var outline := PackedVector3Array([
		Vector3(-half.x, 0.0, -half.z), Vector3(half.x, 0.0, -half.z),
		Vector3(half.x, 0.0, half.z), Vector3(-half.x, 0.0, half.z),
	])
	var elevation := at.origin.y - half.y - MIN_PASSAGE
	_obstacles.add_projected_obstruction(
		at * outline, elevation, size.y + MIN_PASSAGE, false
	)


## The triangles of the ground under an area, in the terrain collider's own
## space: two per cell of its grid, wound clockwise as add_faces() requires. The
## grid simply carries on past the terrain's edge, where there is only the sea. A corner that
## is lost to an opening has none (GroundOpenings).
func _ground_faces(area: Rect2) -> PackedVector3Array:
	var shape := _terrain.shape as HeightMapShape3D
	var size := Vector2i(shape.map_width, shape.map_depth)
	var heights := shape.map_data
	var half := Vector2(size - Vector2i.ONE) * 0.5
	var to_grid := _terrain.global_transform.affine_inverse()
	var low := to_grid * Vector3(area.position.x, WorldSystems.SEA_LEVEL, area.position.y)
	var high := to_grid * Vector3(area.end.x, WorldSystems.SEA_LEVEL, area.end.y)
	var from := Vector2i(floori(low.x + half.x), floori(low.z + half.y))
	var to := Vector2i(ceili(high.x + half.x), ceili(high.z + half.y))

	var points := PackedVector3Array()
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var height := low.y
			if x >= 0 and z >= 0 and x < size.x and z < size.y:
				var here := heights[z * size.x + x]
				height = here if is_nan(here) else maxf(height, here)
			points.append(Vector3(x - half.x, height, z - half.y))

	var faces := PackedVector3Array()
	var row := to.x - from.x + 1
	for z in to.y - from.y:
		for x in to.x - from.x:
			var a := z * row + x
			var c := a + row
			for triangle: Vector3i in [Vector3i(a, a + 1, c), Vector3i(a + 1, c + 1, c)]:
				if not is_nan(points[triangle.x].y + points[triangle.y].y + points[triangle.z].y):
					faces.append_array([points[triangle.x], points[triangle.y], points[triangle.z]])
	return faces


## What of the ground beside the openings reaches into an area.
func _get_beside(area: Rect2) -> PackedVector3Array:
	if _beside.is_empty():
		var faces := GroundOpenings.get_faces(_terrain.shape as HeightMapShape3D)
		for i in range(0, faces.size(), 3):
			var low := faces[i].min(faces[i + 1]).min(faces[i + 2])
			var high := faces[i].max(faces[i + 1]).max(faces[i + 2])
			for x in range(floori(low.x / CHUNK_SIZE), floori(high.x / CHUNK_SIZE) + 1):
				for z in range(floori(low.z / CHUNK_SIZE), floori(high.z / CHUNK_SIZE) + 1):
					var chunk := Vector2i(x, z)
					if not _beside.has(chunk):
						_beside[chunk] = PackedVector3Array()
					_beside[chunk].append_array([faces[i], faces[i + 1], faces[i + 2]])
	var found := PackedVector3Array()
	for x in range(floori(area.position.x / CHUNK_SIZE), floori(area.end.x / CHUNK_SIZE) + 1):
		for z in range(floori(area.position.y / CHUNK_SIZE), floori(area.end.y / CHUNK_SIZE) + 1):
			found.append_array(_beside.get(Vector2i(x, z), PackedVector3Array()))
	return found


## The floors over the ice that reach into an area, two triangles each.
func _deck_faces(area: Rect2) -> PackedVector3Array:
	const STRETCH: float = 8.0
	var faces := PackedVector3Array()
	var middle := area.get_center()
	var half := area.size * 0.5
	var floors: Array[DeckPlates] = [WayMap.levels[_level]]
	if _level == 0:
		floors.append_array(WayMap.quarters)
	for plates in floors:
		for i in plates.get_between(area):
			if plates is QuarterPlan and plates.kinds[i] == DeckPlates.Kind.PAD:
				continue
			var size := plates.sizes[i] * 0.5
			_add_floor(faces, plates.places[i] * Vector3(-size.x, 0.0, -size.y), plates.places[i] * Vector3(size.x, 0.0, -size.y),
					plates.places[i] * Vector3(size.x, 0.0, size.y), plates.places[i] * Vector3(-size.x, 0.0, size.y))
	for way in WayMap.WAYS:
		if way.kind != WayLine.Kind.DECK or WorldSystems.find_deck_level(way.points[0].y) != _level \
				or _level > 0 and absf(way.points[0].y - _height) > 2.0:
			continue
		var along := way.find(Vector3(middle.x, 0.0, middle.y))
		var near := way.get_point(along)
		var reach := half.length() + way.half_width
		if Vector2(near.x, near.z).distance_to(middle) > reach:
			continue
		var from := along - reach - STRETCH
		var to := along + reach + STRETCH
		if not way.is_ring:
			from = maxf(from, 0.0)
			to = minf(to, way.get_length())
		var count := ceili((to - from) / STRETCH)
		for i in count:
			var a := way.place(lerpf(from, to, float(i) / count))
			var b := way.place(lerpf(from, to, float(i + 1) / count))
			var out := Vector3(way.half_width, 0.0, 0.0)
			_add_floor(faces, b * -out, b * out, a * out, a * -out)
	return faces


## Clockwise as seen from above, from the far left.
func _add_floor(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, a, c, d])

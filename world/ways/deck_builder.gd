# =============================================================================
# deck_builder.gd — DeckBuilder: what DeckPlates look like and how solid they are.
#
# Everything near each other is one mesh and one shape: a square of the map holds a
# mesh of floors, and MultiMeshes of railings that are only drawn up close. What one
# sees from afar, by night, is the line of light along every edge.
# =============================================================================
extends RefCounted
class_name DeckBuilder

const CELL: float = 240.0
const THICKNESS: float = WayBuilder.SIDE_DEPTH
const RAILING: float = WayBuilder.RAILING
const POST_STEP: float = 2.5
const RAIL_RANGE: float = 650.0
const EDGE_FAR: float = 340.0
const POST_RANGE: float = 220.0
const DOOR_RANGE: float = 1200.0
const PILE_RADIUS: float = 0.95
## A door into a tower.
const DOOR: Vector2 = Vector2(2.2, 2.7)

const EDGE_SHADER: Shader = preload("res://vfx/shaders/edge_light.gdshader")
const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const MARK: Color = Color("edac45")
const WARM: Color = Color("ffe2b8")
## Over the clouds everything is lit colder.
const EDGE_ABOVE: Color = Color("dcebff")

var _plates: DeckPlates
## By square of the map: which plates, which rails (the first of their two points),
## which doors.
var _floors: Dictionary[Vector2i, PackedInt32Array] = {}
var _rails: Dictionary[Vector2i, PackedInt32Array] = {}
var _doors: Dictionary[Vector2i, PackedInt32Array] = {}
var _wells := TubeNetworkSystem.get_wells()


func _init(plates: DeckPlates) -> void:
	_plates = plates
	for i in plates.places.size():
		_sort_in(_floors, plates.places[i].origin, i)
	for i in range(0, plates.rails.size(), 2):
		_sort_in(_rails, plates.rails[i], i)
	for i in plates.doors.size():
		_sort_in(_doors, plates.doors[i].origin, i)


func build(parent: Node3D, material: Material) -> void:
	var floors := Node3D.new()
	floors.name = "Floors"
	parent.add_child(floors)
	for cell in _floors:
		_build_floors(floors, cell, material)
	var edges := Node3D.new()
	edges.name = "Edges"
	parent.add_child(edges)
	for cell in _rails:
		_build_rails(edges, cell)
	for cell in _doors:
		_build_doors(edges, cell)
	if _plates.piles.is_empty():
		return
	if _plates.piles[0].y < WorldSystems.STRATUM_DOGGERLAND_TOP:
		_build_piles(parent)
	else:
		_build_lifters(parent)


func _sort_in(cells: Dictionary[Vector2i, PackedInt32Array], at: Vector3, index: int) -> void:
	var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if not cells.has(cell):
		cells[cell] = PackedInt32Array()
	cells[cell].append(index)


# -- What one walks on ----------------------------------------------------

func _build_floors(parent: Node3D, cell: Vector2i, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var zones := PackedVector2Array()
	var indices := PackedInt32Array()
	for piece in _cut_wells(_floors[cell]):
		var place := _plates.places[piece[0]]
		var area: Rect2 = piece[1]
		var middle := Vector3(area.get_center().x, 0.0, area.get_center().y)
		var half := Vector3(area.size.x * 0.5, THICKNESS, area.size.y * 0.5)
		for face in 6:
			var corner := points.size()
			for turn: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at: Vector3
				match face:
					0: at = Vector3(turn.x * half.x, 0.0, turn.y * half.z)
					1: at = Vector3(-turn.x * half.x, -half.y, turn.y * half.z)
					2: at = Vector3(turn.x * half.x, -half.y * (0.5 - turn.y * 0.5), half.z)
					3: at = Vector3(-turn.x * half.x, -half.y * (0.5 - turn.y * 0.5), -half.z)
					4: at = Vector3(half.x, -half.y * (0.5 - turn.y * 0.5), -turn.x * half.z)
					5: at = Vector3(-half.x, -half.y * (0.5 - turn.y * 0.5), turn.x * half.z)
				at += middle
				points.append(place * at)
				uvs.append(Vector2(at.x, at.z) if face < 2 else Vector2(at.y, at.x + at.z))
				zones.append(Vector2(0.0 if face == 0 else 1.0, 0.0))
			var normal: Vector3 = [Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT][face]
			for _k in 4:
				normals.append(place.basis * normal)
			var is_turned := face >= 2
			for index: int in ([0, 2, 1, 0, 3, 2] if is_turned else [0, 1, 2, 0, 2, 3]):
				indices.append(corner + index)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = zones
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = "Floor_%d_%d" % [cell.x, cell.y]
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_add_body(instance, CollisionLayers.FLOOR, mesh.create_trimesh_shape())


## Every plate and what of it there is, in its own frame: round a well of the tubes four
## pieces of it are left.
func _cut_wells(plates: PackedInt32Array) -> Array[Array]:
	var pieces: Array[Array] = []
	for i in plates:
		var whole := Rect2(-_plates.sizes[i] * 0.5, _plates.sizes[i])
		var left: Array[Rect2] = [whole]
		for well in _wells:
			var at := _plates.places[i].affine_inverse() * well
			var hole := Rect2(Vector2(at.x, at.z), Vector2.ZERO).grow(TubeStation.WELL).intersection(whole)
			if absf(at.y) > 1.0 or not hole.has_area():
				continue
			var kept: Array[Rect2] = []
			for piece in left:
				kept.append_array(_take_out(piece, hole))
			left = kept
		for piece in left:
			pieces.append([i, piece])
	return pieces


static func _take_out(area: Rect2, hole: Rect2) -> Array[Rect2]:
	hole = hole.intersection(area)
	if not hole.has_area():
		return [area]
	var pieces: Array[Rect2] = []
	for piece: Rect2 in [
			Rect2(area.position, Vector2(hole.position.x - area.position.x, area.size.y)),
			Rect2(hole.end.x, area.position.y, area.end.x - hole.end.x, area.size.y),
			Rect2(hole.position.x, area.position.y, hole.size.x, hole.position.y - area.position.y),
			Rect2(hole.position.x, hole.end.y, hole.size.x, area.end.y - hole.end.y)]:
		if piece.size.x > 0.01 and piece.size.y > 0.01:
			pieces.append(piece)
	return pieces


func _add_body(parent: Node3D, layer: int, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)


# -- What keeps one from falling ------------------------------------------

func _build_rails(parent: Node3D, cell: Vector2i) -> void:
	var bars: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var faces := PackedVector3Array()
	for i in _rails[cell]:
		var from := _plates.rails[i]
		var to := _plates.rails[i + 1]
		var long := from.distance_to(to)
		var basis := Basis.looking_at(to - from, Vector3.UP)
		bars.append(Transform3D(basis * Basis.from_scale(Vector3(1.0, 1.0, long)), (from + to) * 0.5))
		var count := maxi(roundi(long / POST_STEP), 1)
		for k in count:
			posts.append(Transform3D(basis, from.lerp(to, (k + 0.5) / count)))
		var up := Vector3.UP * RAILING
		faces.append_array([from, to, to + up, from, to + up, from + up])
	var bar := MassBuilder.new()
	bar.box(Vector3(0.09, 0.08, 1.0), Vector3(0.0, RAILING, 0.0), MARK.darkened(0.25))
	bar.box(Vector3(0.04, 0.34, 1.0), Vector3(0.0, 0.62, 0.0), STEEL)
	var node := _add_copies(parent, bar, bars, RAIL_RANGE)
	node.name = "Rails_%d_%d" % [cell.x, cell.y]
	## Up close it lies on the floor. From afar the railing would be before it, so there
	## it runs along the top of that.
	_add_edge(node, bars, 0.05).visibility_range_end = EDGE_FAR
	_add_edge(node, bars, RAILING + 0.08).visibility_range_begin = EDGE_FAR
	var post := MassBuilder.new()
	post.box(Vector3(0.1, RAILING, 0.12), Vector3(0.0, RAILING * 0.5, 0.0), DARK)
	_add_copies(node, post, posts, POST_RANGE)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_add_body(node, CollisionLayers.WALL, shape)


func _add_edge(parent: Node3D, places: Array[Transform3D], height: float) -> MultiMeshInstance3D:
	var edge := MassBuilder.new()
	edge.box(Vector3(0.1, 0.1, 1.0), Vector3(0.0, height, 0.0), Color.WHITE)
	var material := ShaderMaterial.new()
	material.shader = EDGE_SHADER
	material.set_shader_parameter("height", height)
	if places[0].origin.y > WorldSystems.STRATUM_DOGGERLAND_TOP:
		material.set_shader_parameter("tint", EDGE_ABOVE)
	var instance := _add_copies(parent, edge, places, 0.0)
	instance.material_override = material
	return instance


func _add_copies(parent: Node3D, what: MassBuilder, places: Array[Transform3D], seen_from: float) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = what.multiply(places)
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = seen_from
	parent.add_child(instance)
	return instance


# -- What it stands on, and where it leads --------------------------------

func _build_piles(parent: Node3D) -> void:
	var foot := WorldSystems.SEA_LEVEL - 1.5
	var shape := CylinderShape3D.new()
	shape.radius = PILE_RADIUS
	shape.height = _plates.piles[0].y - foot
	var pile := CylinderMesh.new()
	pile.top_radius = PILE_RADIUS
	pile.bottom_radius = PILE_RADIUS * 1.15
	pile.height = shape.height
	pile.radial_segments = 8
	# Straight taper, no intermediate ring. Both caps are buried in deck and ice.
	pile.rings = 0
	pile.cap_top = false
	pile.cap_bottom = false
	var places: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "Piles"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	for i in _plates.piles.size():
		var top := TubeNetworkSystem.step_aside(_plates.piles[i], pile.bottom_radius)
		var place := Transform3D(Basis.IDENTITY, top + Vector3.DOWN * shape.height * 0.5)
		places.append(place)
		var owner_id := body.create_shape_owner(body)
		body.shape_owner_set_transform(owner_id, place)
		body.shape_owner_add_shape(owner_id, shape)
	Copies.add(body, "PileShapes", pile, places, _make_pile_material())
	parent.add_child(body)


## Nothing stands on the clouds: up there engines hang under the decks.
func _build_lifters(parent: Node3D) -> void:
	var places: Array[Transform3D] = []
	for top in _plates.piles:
		places.append(Transform3D(Basis.IDENTITY, top + Vector3.DOWN * 2.4))
	Copies.add(parent, "Lifters", HoverShapes.get_lifter().get_mesh(), places)


func _make_pile_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.17, 0.20, 0.225)
	material.roughness = 0.8
	return material


func _build_doors(parent: Node3D, cell: Vector2i) -> void:
	var places: Array[Transform3D] = []
	for i in _doors[cell]:
		places.append(_plates.doors[i])
	var door := MassBuilder.new()
	var half := DOOR.x * 0.5
	for side: float in [-1.0, 1.0]:
		door.box(Vector3(0.28, DOOR.y + 0.3, 0.34), Vector3(side * (half + 0.14), (DOOR.y + 0.3) * 0.5, 0.17), STEEL)
		door.lamp(Vector3(0.05, DOOR.y - 0.1, 0.05), Vector3(side * (half - 0.03), DOOR.y * 0.5, 0.2), WARM, 2.2)
		# Paired hangers carry the canopy, above the pedestrian envelope.
		door.box(Vector3(0.16, 0.18, 2.75), Vector3(side * 1.55, 4.12, 1.23),
				STEEL, Basis(Vector3.RIGHT, 0.46))
	door.box(Vector3(4.8, 0.26, 2.8), Vector3(0.0, 3.5, 1.4), STEEL)
	door.box(Vector3(4.9, 0.22, 0.23), Vector3(0.0, 3.43, 2.78), MARK)
	door.lamp(Vector3(3.25, 0.08, 0.21), Vector3(0.0, 3.32, 2.5), WARM, 2.5)
	door.box(Vector3(DOOR.x + 0.9, 0.36, 0.9), Vector3(0.0, DOOR.y + 0.36, 0.45), DARK)
	door.lamp(Vector3(DOOR.x + 0.3, 0.07, 0.5), Vector3(0.0, DOOR.y + 0.15, 0.55), WARM, 4.0)
	door.lamp(Vector3(DOOR.x, DOOR.y, 0.04), Vector3(0.0, DOOR.y * 0.5, 0.03), WARM.darkened(0.45), 0.55)
	for x: float in [-0.36, 0.36]:
		door.box(Vector3(0.05, DOOR.y, 0.06), Vector3(x * DOOR.x, DOOR.y * 0.5, 0.05), DARK)
	door.box(Vector3(DOOR.x + 0.2, 0.03, 0.7), Vector3(0.0, 0.02, 0.4), MARK.darkened(0.2))
	_add_copies(parent, door, places, DOOR_RANGE).name = "Doors_%d_%d" % [cell.x, cell.y]
	_build_relay(parent, places)


## The four crowd entrances on the first ice tower west of the ring.
## Fit the apparatus to the wall. Keep the deck and the doorway clear.
func _build_relay(parent: Node3D, doors: Array[Transform3D]) -> void:
	const CENTRE := Vector3(1507.721, 82.5, 285.378)
	var stations: Array[Transform3D] = []
	for door in doors:
		if (door * Vector3(0, 0, -28)).distance_to(CENTRE) < 0.1:
			stations.append(door)
	if stations.is_empty():
		return
	var kit := MassBuilder.new()
	var rust := Color("bf4924")
	var enamel := Color("9baca5")
	var black := Color("0a161b")
	# A three-bar blade faces both directions along the walk.
	kit.box(Vector3(0.24, 2.25, 1.22), Vector3(2.16, 4.85, 1.89), DARK)
	kit.box(Vector3(0.28, 2.31, 0.09), Vector3(2.16, 4.85, 2.53), rust)
	for i in 3:
		kit.lamp(Vector3(0.27, 1.31, 0.14), Vector3(2.16, 4.87, 1.61 + i * 0.28), MARK, 3.4)
	kit.box(Vector3(0.17, 0.14, 1.45), Vector3(2.16, 5.75, 0.72), STEEL)
	# Patched trunk, mismatched inspection covers and the return air bank.
	for side: float in [-1.0, 1.0]:
		var x := side * 3.82
		kit.box(Vector3(4.4, 2.52, 0.12), Vector3(x, 1.42, 0.06), black)
		kit.box(Vector3(1.11, 2.38, 0.04), Vector3(side * 2.25, 1.42, 0.14), rust if side > 0 else enamel)
		for j in 10:
			kit.box(Vector3(2.89, 0.105, 0.08), Vector3(side * 4.43, 0.69 + j * 0.18, 0.15),
					STEEL, Basis(Vector3.RIGHT, 0.36))
		for j in 3:
			kit.box(Vector3(0.57, 0.08, 0.03), Vector3(side * 2.25, 1.68 + j * 0.16, 0.17), DARK)
		kit.box(Vector3(11.7, 0.65, 0.57), Vector3(side * 7.55, 3.15, 0.31), STEEL)
		for j in 6:
			kit.box(Vector3(0.14, 0.72, 0.66), Vector3(side * (2.8 + j * 1.96), 3.15, 0.33), rust if j == 2 else DARK)
		kit.lamp(Vector3(1.72, 0.055, 0.16), Vector3(x, 2.82, 0.48), WARM, 1.85)
		# A short spare loop hung between strain reliefs above the duct.
		var previous := Vector3(side * 2.65, 5.7, 0.42)
		for j in range(1, 13):
			var t := float(j) / 12.0
			var point := Vector3(side * (2.65 + 8.1 * t), 5.7 - 6.4 * t * (1.0 - t), 0.42)
			var delta := point - previous
			kit.box(Vector3(delta.length() + 0.02, 0.09, 0.09), (point + previous) * 0.5,
					black, Basis(Vector3.BACK, atan2(delta.y, delta.x)))
			previous = point
		for end: float in [2.65, 10.75]:
			kit.box(Vector3(0.26, 0.38, 0.55), Vector3(side * end, 5.7, 0.27), rust)
	_add_copies(parent, kit, stations, 240.0).name = "RelayThree"
	for station in stations:
		for side: float in [-1.0, 1.0]:
			parent.add_child(Hum.new(&"vent", station * Vector3(side * 4.4, 1.5, 0.6), 1.0 + 0.04 * side))
		var pool := SpotLight3D.new()
		pool.transform = station * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 3.18, 1.82))
		pool.light_color = WARM
		pool.light_energy = 5.0
		pool.spot_range = 5.3
		pool.spot_angle = 43.0
		pool.distance_fade_enabled = true
		pool.distance_fade_begin = 32.0
		pool.distance_fade_length = 16.0
		parent.add_child(pool)
		if station.basis.z.x > 0.99:
			_build_windbreak(parent, station)


## Salvaged sheets on the bridge approach. In door space +X points
## towards the door's north, +Z points out over the ice.
func _build_windbreak(parent: Node3D, station: Transform3D) -> void:
	var body := StaticBody3D.new()
	body.name = "RelayWindbreak"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.transform = station
	parent.add_child(body)
	var kit := MassBuilder.new()
	var oxide := Color("b34726")
	var tin := Color("889b98")
	var petrol := Color("235057")
	# Keep the opening between the two runs real, including for sight rays.
	for run: Vector2 in [Vector2(-27.0, 3.0), Vector2(-21.5, 4.5)]:
		var left := run.x
		var count := roundi(run.y / 1.5)
		for i in count:
			var x := left + 1.5 * i
			var repaired := count == 3 and i == 1
			var finish := oxide if repaired else (petrol if i == 0 else tin)
			var h := 2.02 if repaired else 2.34
			kit.block(Vector3(1.5, h, 0.1), Vector3(x + 0.75, 0.14 + h * 0.5, 3.48), finish)
			for j in 7:
				kit.box(Vector3(0.06, h - 0.18, 0.16), Vector3(x + 0.15 + j * 0.2, 0.14 + h * 0.5, 3.48), finish)
			for y: float in [0.48, 1.86]:
				kit.box(Vector3(1.5, 0.08, 0.21), Vector3(x + 0.75, y, 3.48), STEEL)
		for i in count + 1:
			var x := left + 1.5 * i
			kit.block(Vector3(0.12, 2.64, 0.22), Vector3(x, 1.32, 3.45), DARK)
			kit.box(Vector3(0.2, 0.32, 0.25), Vector3(x, 0.3, 3.45), oxide)
			if i == 0 or i == count:
				kit.lamp(Vector3(0.14, 0.16, 0.24), Vector3(x, 2.44, 3.45), MARK, 2.3)
		kit.box(Vector3(run.y + 0.15, 0.12, 0.26), Vector3(left + run.y * 0.5, 2.62, 3.45), DARK)
	kit.furnish(body, body)

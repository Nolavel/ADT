# =============================================================================
# artery_traffic.gd — ArteryTraffic
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for the arteries: some two thousand
# hovers on their way from one tower to another, through all three strata
# (ArteryNetwork, data/ways/arteries.res).
#
# They follow a timetable, so nothing is simulated. THE WHOLE CITY is one MultiMesh whose
# shader works out from the clock where each of them is. NEAR THE PLAYER the same sum is
# done here: they get their proper shapes, they are solid, and they go over whoever
# stands in their lane.
#
# The bays they come out of and the marks along the lines are built here as well. The
# openings in the towers are part of the towers (tools/city_generator/).
# =============================================================================
class_name ArteryTraffic
extends Node3D

const NETWORK: ArteryNetwork = preload("res://data/ways/arteries.res")
const SHADER: Shader = preload("res://vfx/shaders/artery_traffic.gdshader")
const TRAIL_SHADER: Shader = preload("res://vfx/shaders/artery_trail.gdshader")
const RHYTHM: CityRhythm = preload("res://data/city_rhythm.tres")
const PAINT: ShaderMaterial = preload("res://assets/tres/painted_mass.tres")

## Within this of the player they are drawn one by one, and within that they are solid.
const NEAR: float = 170.0
const SOLID: float = 55.0
const LOOK_TICKS: int = 6
const TABLE_WIDTH: int = 512
const MOST_NEAR: int = 64
## Never quite empty, not even at four in the morning.
const LEAST_SHARE: float = 0.22
## How high they go over somebody, how far ahead they see them, metres.
const OVER: float = 5.5
const SEES: float = 60.0

const DARK: Color = Color("202d35")
const STEEL: Color = Color("384856")
const AMBER: Color = Color("edac45")
const ICE: Color = Color("8ce5df")
const WARM: Color = Color("ffe2b8")

var _player: CharacterBody3D
var _clock: GameClockSystem
## Of the hovers and of their trails. Both are told the time.
var _materials: Array[ShaderMaterial] = []
## Seconds since the city began to move.
var _now: float = 0.0
var _share: float = 1.0
## Everybody near: flight and departure to { flight, departure, kind, tint, lift, body }.
var _near: Dictionary[Vector2i, Dictionary] = {}
var _shapes: Array[MultiMesh] = []
var _spare: Array[StaticBody3D] = []


func _ready() -> void:
	name = "ArteryTraffic"
	## A city that has been going for a while.
	_now = 7200.0 + randf() * ArteryNetwork.PERIOD
	_build_stream()
	_build_near_shapes()
	_build_bays()
	_build_marks()
	print("[ArteryTraffic] Ready: %d flights, %d bays, %d ways through towers" % [
		NETWORK.flights.size(), NETWORK.bays.size(), NETWORK.portals.size()])


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem


func _physics_process(delta: float) -> void:
	_now += delta
	if _player == null:
		return
	if Engine.get_physics_frames() % LOOK_TICKS == 0:
		_share = lerpf(LEAST_SHARE, 1.0, RHYTHM.traffic.sample(_clock.get_hour_of_day()))
		_look_who_is_near()
	_make_way(delta)
	for id in _near:
		_lend_or_return(_near[id])


func _process(_delta: float) -> void:
	if _player == null:
		return
	var now := _now - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var eye := _get_eye()
	for material in _materials:
		material.set_shader_parameter("periods", int(now / ArteryNetwork.PERIOD))
		material.set_shader_parameter("phase", fmod(now, ArteryNetwork.PERIOD))
		material.set_shader_parameter("share", _share)
		material.set_shader_parameter("eye", eye)
	var drawn := PackedInt32Array([0, 0, 0])
	for id in _near:
		var hover := _near[id]
		var place := get_place(hover["flight"], now - float(hover["left"]), hover["lift"])
		if place.origin.distance_squared_to(eye) >= NEAR * NEAR:
			continue
		var kind: int = hover["kind"]
		if drawn[kind] < MOST_NEAR:
			_shapes[kind].set_instance_transform(drawn[kind], place)
			_shapes[kind].set_instance_custom_data(drawn[kind], hover["tint"])
			drawn[kind] += 1
	for kind in _shapes.size():
		_shapes[kind].visible_instance_count = drawn[kind]


## Where somebody of a flight is that many seconds after they have left, -Z ahead, as
## the shader has it.
func get_place(flight: int, since: float, lift: float = 0.0) -> Transform3D:
	const APART: float = 0.25
	var at := NETWORK.get_point(flight, since)
	var before := NETWORK.get_point(flight, since - APART)
	var after := NETWORK.get_point(flight, since + APART)
	var along := after - before
	along.y *= 0.6
	if along.length_squared() < 0.0001:
		along = Vector3.FORWARD
	var push := (after - at * 2.0 + before) / (APART * APART)
	var place := Transform3D(Basis.looking_at(along.normalized(), Vector3.UP), at + Vector3.UP * lift)
	var bank := clampf(push.dot(place.basis.x) / 9.8, -0.6, 0.6)
	place.basis = place.basis.rotated(place.basis.z.normalized(), -atan(bank))
	return place


func _get_eye() -> Vector3:
	return PlayerState.current_hover.global_position if is_instance_valid(PlayerState.current_hover) else _player.global_position


# -- Those near the player ------------------------------------------------

func _look_who_is_near() -> void:
	var eye := _get_eye()
	var seen: Dictionary[Vector2i, bool] = {}
	var cell := NETWORK.get_cell(eye)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var passing: PackedInt32Array = NETWORK.cells.get(cell + Vector3i(x, y, z), PackedInt32Array())
				for i in range(0, passing.size(), 3):
					_look_at(passing[i], passing[i + 1], passing[i + 2], eye, seen)
	for id: Vector2i in _near.keys():
		if not seen.has(id):
			_take_back(_near[id])
			_near.erase(id)


## Whoever of a flight is between two of its seconds now.
func _look_at(flight: int, from: int, to: int, eye: Vector3, seen: Dictionary[Vector2i, bool]) -> void:
	var clock := _now - NETWORK.leaves[flight]
	var first := ceili((clock - to - 1.0) / ArteryNetwork.PERIOD)
	for departure in range(first, floori((clock - from + 1.0) / ArteryNetwork.PERIOD) + 1):
		var id := Vector2i(flight, departure)
		var since := clock - departure * ArteryNetwork.PERIOD
		if seen.has(id) or since < 0.0 or since > NETWORK.lengths[flight] - 1:
			continue
		if NETWORK.get_point(flight, since).distance_squared_to(eye) > (NEAR + 25.0) * (NEAR + 25.0):
			continue
		if _near.has(id):
			seen[id] = true
		elif ArteryNetwork.roll(NETWORK.flights[flight], departure) < _share:
			seen[id] = true
			var is_high := NETWORK.points[NETWORK.flights[flight]].y > 2500.0
			var kind := ArteryNetwork.roll(departure, NETWORK.flights[flight] + 7)
			var tint: Color = HoverShapes.LIVERIES[int(ArteryNetwork.roll(departure, NETWORK.flights[flight] + 13) * HoverShapes.LIVERIES.size())]
			_near[id] = {
				"flight": flight, "left": departure * ArteryNetwork.PERIOD + NETWORK.leaves[flight],
				"kind": 0 if kind < 0.62 or is_high else (1 if kind < 0.85 else 2),
				"tint": Color(tint.srgb_to_linear(), 1.0), "lift": 0.0, "body": null,
			}


## Up and over whatever is in their way.
func _make_way(delta: float) -> void:
	var others := get_tree().get_nodes_in_group(AirTraffic.AIR_OBSTACLES)
	for id in _near:
		var hover := _near[id]
		var wanted := 0.0
		for other: Node3D in others:
			var place := get_place(hover["flight"], _now - float(hover["left"]))
			var at := place.affine_inverse() * other.global_position
			if at.z > -SEES and at.z < 9.0 and absf(at.x) < 4.5 and absf(at.y) < 4.5:
				wanted = OVER + at.y
		if wanted > 0.0 or float(hover["lift"]) > 0.0:
			hover["lift"] = move_toward(hover["lift"], wanted, (9.0 if wanted > 0.0 else 3.0) * delta)


func _lend_or_return(hover: Dictionary) -> void:
	var place := get_place(hover["flight"], _now - float(hover["left"]), hover["lift"])
	var is_close := place.origin.distance_squared_to(_get_eye()) < SOLID * SOLID
	if is_close and hover["body"] == null:
		hover["body"] = _get_body(hover["kind"])
	elif not is_close and hover["body"] != null:
		_take_back(hover)
	if hover["body"] != null:
		(hover["body"] as StaticBody3D).global_transform = place


func _get_body(kind: int) -> StaticBody3D:
	var body: StaticBody3D = _spare.pop_back() if not _spare.is_empty() else null
	if body == null:
		body = StaticBody3D.new()
		body.collision_layer = CollisionLayers.WALL
		body.collision_mask = 0
		body.add_child(CollisionShape3D.new())
		add_child(body)
	var shape := BoxShape3D.new()
	shape.size = HoverShapes.SIZES[kind]
	var collider := body.get_child(0) as CollisionShape3D
	collider.shape = shape
	collider.position.y = shape.size.y * 0.5
	body.process_mode = Node.PROCESS_MODE_INHERIT
	return body


func _take_back(hover: Dictionary) -> void:
	var body: StaticBody3D = hover["body"]
	if body != null:
		body.process_mode = Node.PROCESS_MODE_DISABLED
		body.global_position = Vector3(0.0, -700.0, 0.0)
		_spare.append(body)
		hover["body"] = null


# -- What one sees --------------------------------------------------------

func _build_stream() -> void:
	var table := NETWORK.points.duplicate()
	table.resize(ceili(float(table.size()) / TABLE_WIDTH) * TABLE_WIDTH)
	var image := Image.create_from_data(
			TABLE_WIDTH, table.size() / TABLE_WIDTH, false, Image.FORMAT_RGBF, table.to_byte_array())
	var texture := ImageTexture.create_from_image(image)
	var custom := PackedFloat32Array()
	for flight in NETWORK.flights.size():
		var several := ceili((NETWORK.lengths[flight] - 1) / ArteryNetwork.PERIOD)
		for k in several:
			custom.append_array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0,
				NETWORK.flights[flight], NETWORK.lengths[flight] - 1, NETWORK.leaves[flight], k + several * 64])
	_add_stream("Stream", _make_far_shape(), SHADER, texture, custom).set_shader_parameter("near", NEAR)
	## The trail of somebody near is still there: a light behind them and not a thing.
	_add_stream("Trails", _make_trail(), TRAIL_SHADER, texture, custom).set_shader_parameter("near", 14.0)


func _add_stream(title: String, mesh: Mesh, shader: Shader, table: Texture2D, custom: PackedFloat32Array) -> ShaderMaterial:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = custom.size() / 16
	multimesh.buffer = custom
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("table", table)
	material.set_shader_parameter("period", ArteryNetwork.PERIOD)
	_materials.append(material)
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	## Where they are only the shader knows.
	instance.custom_aabb = AABB(Vector3(-6000.0, 0.0, -6000.0), Vector3(12000.0, 4500.0, 12000.0))
	add_child(instance)
	return material


## A unit wide and a unit long, behind.
func _make_trail() -> ArrayMesh:
	const PARTS: int = 3
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PARTS + 1:
		for side: float in [0.0, 1.0]:
			surface.set_uv(Vector2(side, float(i) / PARTS))
			surface.add_vertex(Vector3(side - 0.5, 0.0, float(i) / PARTS))
	for i in PARTS:
		for index: int in [0, 1, 2, 1, 3, 2]:
			surface.add_index(i * 2 + index)
	return surface.commit()


## A hover from afar: a hull, a cabin, engines, lamps.
func _make_far_shape() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(size: Vector3, at: Vector3, what: Color) -> void:
		var box := BoxMesh.new()
		box.size = size
		var arrays := box.get_mesh_arrays()
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			surface.set_color(what)
			surface.set_uv(Vector2(at.x, at.y))
			surface.set_uv2(Vector2(at.z, 0.0))
			surface.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
			surface.add_vertex(arrays[Mesh.ARRAY_VERTEX][index] + at)
	var livery := Color(1.0, 0.0, 0.0, 0.0)
	var dark := Color(0.0, 0.0, 0.0, 0.0)
	add.call(Vector3(1.96, 0.6, 4.8), Vector3(0.0, 0.64, 0.0), livery)
	add.call(Vector3(1.6, 0.55, 2.4), Vector3(0.0, 1.18, 0.45), dark)
	for side: float in [-1.0, 1.0]:
		add.call(Vector3(0.52, 0.5, 4.3), Vector3(side * 1.32, 0.66, 0.0), livery)
		add.call(Vector3(0.2, 0.05, 3.2), Vector3(side * 1.32, 0.40, 0.0), Color(0.0, 0.0, 0.0, 0.7))
	add.call(Vector3(1.7, 0.18, 0.08), Vector3(0.0, 0.66, -2.42), Color(0.0, 1.0, 0.0, 0.0))
	add.call(Vector3(1.7, 0.15, 0.08), Vector3(0.0, 0.74, 2.42), Color(0.0, 0.0, 1.0, 0.0))
	surface.index()
	return surface.commit()


func _build_near_shapes() -> void:
	for kind: int in [HoverShapes.Kind.SEDAN, HoverShapes.Kind.VAN, HoverShapes.Kind.TRUCK]:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = HoverShapes.get_shape(kind).get_mesh()
		multimesh.instance_count = MOST_NEAR
		multimesh.visible_instance_count = 0
		var instance := MultiMeshInstance3D.new()
		instance.name = "Near%d" % kind
		instance.multimesh = multimesh
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		instance.custom_aabb = AABB(Vector3(-6000.0, 0.0, -6000.0), Vector3(12000.0, 4500.0, 12000.0))
		add_child(instance)
		_shapes.append(multimesh)


## A lit mouth in the wall with a lip before it.
func _build_bays() -> void:
	const HALF: Vector2 = Vector2(5.2, 3.0)
	var bay := MassBuilder.new()
	bay.lamp(Vector3(HALF.x * 2.0, HALF.y * 2.0, 0.06), Vector3(0.0, 0.6, 0.05), WARM.darkened(0.45), 0.6)
	for side: float in [-1.0, 1.0]:
		bay.box(Vector3(0.8, HALF.y * 2.0 + 1.6, 2.6), Vector3(side * (HALF.x + 0.4), 0.6, 1.3), STEEL)
		bay.lamp(Vector3(0.12, HALF.y * 2.0, 0.12), Vector3(side * (HALF.x - 0.1), 0.6, 2.3), AMBER, 5.0)
	bay.box(Vector3(HALF.x * 2.0 + 1.6, 0.8, 3.4), Vector3(0.0, 0.6 + HALF.y + 0.4, 1.7), STEEL)
	bay.box(Vector3(HALF.x * 2.0 + 1.6, 0.7, 5.0), Vector3(0.0, 0.6 - HALF.y - 0.35, 2.5), DARK)
	for x: float in [-3.4, -1.1, 1.1, 3.4]:
		bay.lamp(Vector3(0.24, 0.06, 4.4), Vector3(x, 0.62 - HALF.y, 2.5), ICE, 3.0)
	_add_copies("Bays", bay, NETWORK.bays)


## Two buoys to either side of a line, every so often: what holds it in the air.
func _build_marks() -> void:
	const ASIDE: float = 12.5
	var mark := MassBuilder.new()
	for side: float in [-1.0, 1.0]:
		var x := side * ASIDE
		mark.box(Vector3(0.5, 4.4, 1.5), Vector3(x, 0.8, 0.0), STEEL)
		mark.box(Vector3(1.3, 0.5, 2.4), Vector3(x, -1.5, 0.0), DARK)
		mark.lamp(Vector3(0.9, 0.08, 1.8), Vector3(x, -1.8, 0.0), ICE, 4.0)
		mark.lamp(Vector3(0.16, 3.4, 0.5), Vector3(x - side * 0.3, 1.0, 0.0), AMBER, 5.0)
	_add_copies("Marks", mark, NETWORK.marks)


func _add_copies(title: String, what: MassBuilder, places: Array[Transform3D]) -> void:
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = what.multiply(places)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(instance)

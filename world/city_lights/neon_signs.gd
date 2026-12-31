# =============================================================================
# neon_signs.gd — NeonSigns, a WORLD_SYSTEM_SCRIPTS entry (world.gd): what the walls of
# the Manifold say (docs/manifold_plan.md).
#
# No sun gets there, and the shifts never end: that city lights itself. Signs stand off the
# corners of a tower and lie over its doors, boards look at the lanes. The colour says the
# trade: work, food, a roof, the body, money, a place above.
#
# BOARDS READ WHO STANDS BEFORE THEM (docs/NPC_REACTIONS.md, 7). Whoever is hungry is shown
# a bowl. Nothing says so, and no board leads anywhere. When the shift changes all of them say so.
#
# Everything is four MultiMeshes for the whole city. What hangs low over a deck borrows a
# light from the lamps of the ways (LampLights), in its own colour.
# =============================================================================
extends Node3D
class_name NeonSigns

enum Trade { WORK, FOOD, ROOF, BODY, MONEY, ABOVE }
enum Board { WORK, BED, BOWL, EYE, AIR, ABOVE, LOAN, SHIFT, HEAT, UP, FISH, TOMORROW }

const SIGN_SHADER: Shader = preload("res://vfx/shaders/neon_sign.gdshader")
const GLOW_SHADER: Shader = preload("res://vfx/shaders/neon_glow.gdshader")
const ROWS: Texture2D = preload("res://assets/textures/signs/sign_rows.png")
const STACKS: Texture2D = preload("res://assets/textures/signs/sign_stacks.png")
const PICTURES: Texture2D = preload("res://assets/textures/signs/sign_boards.png")
const PORTALS: TowerPortals = preload("res://data/ways/portals.tres")

## Trades of the words on the sheets, in the order of tools/sign_kit/make_signs.py.
const WORDS: Array[int] = [
	Trade.WORK, Trade.WORK, Trade.WORK, Trade.WORK, Trade.ROOF, Trade.ROOF, Trade.ROOF, Trade.ROOF,
	Trade.FOOD, Trade.FOOD, Trade.FOOD, Trade.FOOD, Trade.MONEY, Trade.MONEY, Trade.MONEY, Trade.MONEY,
	Trade.BODY, Trade.BODY, Trade.BODY, Trade.BODY, Trade.WORK, Trade.WORK, Trade.WORK, Trade.WORK,
	Trade.MONEY, Trade.ROOF, Trade.BODY, Trade.MONEY, Trade.ABOVE, Trade.ABOVE, Trade.ABOVE, Trade.ABOVE,
]
const PICTURE_TRADES: Array[int] = [
	Trade.WORK, Trade.ROOF, Trade.FOOD, Trade.BODY, Trade.BODY, Trade.ABOVE, Trade.MONEY, Trade.WORK, Trade.ROOF, Trade.ABOVE, Trade.FOOD, Trade.ABOVE,
]
const COLORS: Array[Color] = [
	Color(0.10, 0.95, 0.78), Color(1.0, 0.46, 0.07), Color(0.62, 0.20, 1.0), Color(1.0, 0.12, 0.20), Color(1.0, 0.07, 0.50), Color(0.86, 0.93, 1.0),
]
## Over the heads of whoever walks there, and over the canopy of a door.
const OVER_HEADS: float = 5.6
## Up and down from the deck, metres: where it is thick with them, and where there are some.
const THICK: Vector2 = Vector2(-60.0, 105.0)
const SOME: Vector2 = Vector2(-430.0, 640.0)
## The hours a shift ends, and how long the boards say so.
const SHIFTS: Array[float] = [6.0, 14.0, 22.0]
const SHIFT_LASTS: float = 0.35
const EVERY_TICKS: int = 90
## Up to where a sign lights the deck, metres over it.
const LIGHTS_UP_TO: float = 12.0
## How long a picture is torn while it changes, seconds.
const TEAR: float = 1.2

var _stream_container: Node3D = null
var _clock: GameClockSystem = null
var _needs: NeedsComponent = null
var _records: IrisRecords = null
var _actor: StringName
var _ways: WaySystem = null
var _crowd: CrowdSystem = null
var _counters: ShopCounters = null
var _shops: Array[Transform3D] = []
var _boards: ShaderMaterial = null
var _says: int = -1
var _torn: float = 0.0
## Of what is put up: where, and which word, colour, number.
var _places: Array[Array] = [[], [], []]
var _data: Array[Array] = [[], [], []]
var _growth := WallGrowth.new()


func on_world_ready(context: WorldContext) -> void:
	_stream_container = context.stream_container
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_ways = context.get_system(WaySystem) as WaySystem
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_counters = context.get_system(ShopCounters) as ShopCounters
	_needs = context.player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	_records = context.get_system(IrisRecords) as IrisRecords
	_actor = context.player.get_actor_id()
	StreamingSystems.initialized.connect(_on_ring0_spawned)


func _physics_process(delta: float) -> void:
	if _boards == null:
		return
	if _torn > 0.0:
		_torn = maxf(_torn - delta / TEAR, 0.0)
		_boards.set_shader_parameter("torn", _torn * _torn)
	if Engine.get_physics_frames() % EVERY_TICKS != 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_boards.set_shader_parameter("listener", camera.global_position)
	var says := _choose()
	if says != _says:
		_says = says
		_boards.set_shader_parameter("says", float(says))
		_boards.set_shader_parameter("says_trade", float(PICTURE_TRADES[says]) if says >= 0 else 0.0)
		_torn = 1.0


## What the boards near the player show, -1: whatever they show everybody.
func _choose() -> int:
	var hour := _clock.get_hour_of_day() if _clock != null else 12.0
	for end in SHIFTS:
		if fposmod(hour - end, 24.0) < SHIFT_LASTS:
			return Board.SHIFT
	if _needs == null:
		return -1
	var worst := -1
	var most := NeedsComponent.Band.FINE
	for need: int in [NeedsComponent.Need.FOOD, NeedsComponent.Need.SLEEP, NeedsComponent.Need.WARMTH]:
		var band := _needs.get_band(need)
		if band > most:
			most = band
			worst = need
	## Whoever has not got the price of a bowl is shown where it is earned.
	if worst >= 0 and _records.get_credit(_actor) < IrisRecords.FARES.meal_high:
		return Board.WORK
	match worst:
		NeedsComponent.Need.FOOD: return Board.BOWL
		NeedsComponent.Need.SLEEP: return Board.BED
		NeedsComponent.Need.WARMTH: return Board.HEAT
	return -1


func _on_ring0_spawned(_cell_count: int) -> void:
	for tower: Node3D in _stream_container.get_children():
		if tower.get_meta(&"gbx_kind", "") == "silhouette":
			_dress(tower)
	_put_up(0, Vector3(8.0, 1.0, 0.16), ROWS, Vector2(2.0, 16.0), false)
	_put_up(1, Vector3(1.0, 8.0, 0.16), STACKS, Vector2(16.0, 2.0), true)
	_boards = _put_up(2, Vector3(1.0, 0.5625, 0.03), PICTURES, Vector2(4.0, 3.0), false)
	_boards.set_shader_parameter("is_board", 1.0)
	_put_up_glow()
	var grown := _growth.put_up(self)
	_crowd.open_shops(_shops)
	print("[NeonSigns] %d signs lying, %d standing, %d boards, %d things grown on the walls" % [
			_places[0].size(), _places[1].size(), _places[2].size(), grown])


# -- Where they hang ------------------------------------------------------

func _dress(tower: Node3D) -> void:
	var body := tower.get_node_or_null(^"StaticBody3D") as StaticBody3D
	if body == null:
		return
	var id := String(tower.name).trim_suffix("_silhouette")
	var dice := RandomNumberGenerator.new()
	dice.seed = id.hash()
	var deck := WorldSystems.MANIFOLD_LEVEL
	var portals := PORTALS.get_of(id)
	for q in 4:
		var facing := Basis(Vector3.UP, q * PI * 0.5)
		## What hangs there already: aside and up on this wall.
		var taken: Array[Rect2] = []
		for portal in portals:
			if bool(portal["along_x"]) == (q % 2 == 1):
				var aside: float = portal["aside"]
				var right := facing.x
				var across: float = aside * (right.z if portal["along_x"] else right.x)
				taken.append(Rect2(across - 14.0, tower.position.y + float(portal["up"]) - 11.0, 28.0, 22.0))
		for i in 16:
			var is_thick := i < 9
			var span := THICK if is_thick else SOME
			var up := deck + (OVER_HEADS + dice.randf() * dice.randf() * span.y if is_thick and i < 6 else dice.randf_range(span.x, span.y))
			var kind := 1 if i % 3 == 0 else 0 if i % 3 == 1 else 2
			_hang(tower, body, facing, kind, up, dice, taken)
		_open_shops(tower, body, facing, dice)
		var walls := _get_walls(tower, body, deck + WallGrowth.REACH.x, deck + WallGrowth.REACH.y)
		if walls > 0.0 and WayMap.levels[1].doors.any(func(door: Transform3D) -> bool:
				return Vector2(door.origin.x - tower.position.x, door.origin.z - tower.position.z).length() < 40.0):
			_growth.grow(tower, facing, walls, taken, dice)


## One on the wall, if there is room for it. `up` is where its lower edge is, world Y.
func _hang(tower: Node3D, body: StaticBody3D, facing: Basis, kind: int, up: float, dice: RandomNumberGenerator, taken: Array[Rect2]) -> void:
	const BESIDE: float = 0.8
	var size: Vector2
	match kind:
		0: size = Vector2(8.0, 1.0) * dice.randf_range(1.2, 2.6)
		1: size = Vector2(1.0, 8.0) * dice.randf_range(1.5, 3.1)
		_: size = Vector2(1.0, 0.5625) * dice.randf_range(13.0, 30.0)
	var deck := WorldSystems.MANIFOLD_LEVEL
	if up < deck + OVER_HEADS and up + size.y > deck - 2.5:
		up = deck - 3.0 - size.y
	var walls := _get_walls(tower, body, up, up + size.y)
	if walls <= 0.0 or size.x > walls - 5.0:
		return
	var most := (walls - size.x) * 0.5 - 2.4
	var aside := dice.randf_range(-most, most)
	if kind == 1:
		aside = (most - dice.randf() * 3.0) * (1.0 if dice.randf() < 0.5 else -1.0)
	var here := Rect2(aside - size.x * 0.5, up, size.x, size.y).grow(BESIDE)
	for other in taken:
		if other.intersects(here):
			return
	taken.append(here)
	var out := walls * 0.5 + 0.7
	var turn := facing
	if kind == 1:
		## Square to the wall: whoever comes along it reads it.
		turn = facing * Basis(Vector3.UP, PI * 0.5)
		out = walls * 0.5 + 0.5 + size.x * 0.5
	var at := Vector3(tower.position.x, up + size.y * 0.5, tower.position.z) + facing * Vector3(aside, 0.0, out)
	var scale_by := size.x if kind != 0 else size.y
	_places[kind].append(Transform3D(turn * Basis.from_scale(Vector3.ONE * scale_by), at))
	var which := dice.randi() % (Board.TOMORROW + 1 if kind == 2 else WORDS.size())
	var trade: int = PICTURE_TRADES[which] if kind == 2 else WORDS[which]
	_data[kind].append(Color(which, trade, dice.randf(), size.y / maxf(size.x, 0.1)))
	if up > deck and up < deck + LIGHTS_UP_TO:
		var foot := Vector3(at.x, minf(up + size.y * 0.5, up + 3.0), at.z) + facing.z * 1.2
		_ways.add_light(Transform3D(facing * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -1.05), foot), COLORS[trade].lerp(Color.WHITE, 0.3))


## What hangs there, for whoever asks whether it hangs in a lane.
func get_bounds() -> Array[AABB]:
	const SIZES: Array[Vector3] = [Vector3(8.0, 1.0, 0.16), Vector3(1.0, 8.0, 0.16), Vector3(1.0, 0.5625, 0.03)]
	var bounds: Array[AABB] = []
	for kind in 3:
		for place: Transform3D in _places[kind]:
			bounds.append(place * AABB(-SIZES[kind] * 0.5, SIZES[kind]))
	bounds.append_array(_growth.get_bounds())
	return bounds


## Along a deck that runs by the wall, one beside the other, but for where a door is.
func _open_shops(tower: Node3D, body: StaticBody3D, facing: Basis, dice: RandomNumberGenerator) -> void:
	const WIDE: float = 3.5
	const BY_A_DOOR: float = 3.4
	var deck := WorldSystems.MANIFOLD_LEVEL
	var walls := _get_walls(tower, body, deck - 1.0, deck + 4.5)
	var plates := WayMap.levels[1]
	var count := floori((walls - 4.0) / WIDE)
	for i in count:
		var foot := Transform3D(facing, Vector3(tower.position.x, deck, tower.position.z)
				+ facing * Vector3((i + 0.5 - count * 0.5) * WIDE, 0.0, walls * 0.5))
		var has_deck := true
		for aside: float in [-WIDE * 0.5, WIDE * 0.5]:
			var before := foot * Vector3(aside, 0.0, 1.0)
			has_deck = has_deck and Array(plates.get_near(before)).any(func(plate: int) -> bool:
					return plates.get_room_beside(plate, before) < 0.0)
		if not has_deck or dice.randf() < 0.18 or plates.doors.any(func(door: Transform3D) -> bool:
				return door.origin.distance_to(foot.origin) < BY_A_DOOR):
			continue
		var word := dice.randi() % WORDS.size()
		var trade: int = WORDS[word]
		_growth.open_shop(foot, trade, dice.randi() % WallGrowth.LOOKS)
		_shops.append(foot)
		_counters.add(foot, word)
		_places[0].append(foot * Transform3D(Basis.from_scale(Vector3.ONE * 0.36), Vector3(0.0, 3.35, 0.95)))
		_data[0].append(Color(word, trade, dice.randf(), 0.12))
		if dice.randf() < 0.6:
			var other := dice.randi() % WORDS.size()
			_places[1].append(foot * Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.42), Vector3(1.6, 4.75, 0.75)))
			_data[1].append(Color(other, WORDS[other], dice.randf(), 8.0))
		if i % 2 == 0:
			_ways.add_light(foot * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 2.8, 1.0)), COLORS[trade].lerp(Color.WHITE, 0.3))


## How wide the walls are between two heights, world Y, or 0 where there is a step or nothing.
func _get_walls(tower: Node3D, body: StaticBody3D, from: float, to: float) -> float:
	var walls := 0.0
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			continue
		if not (shape.name.begins_with("Col_MainMass") or shape.name.begins_with("Col_UpperMass")):
			continue
		var size := (shape.shape as BoxShape3D).size
		var middle := tower.position.y + shape.position.y
		if middle - size.y * 0.5 <= from and middle + size.y * 0.5 >= to:
			walls = maxf(walls, minf(size.x, size.z))
	## Over the old roof.
	for box: GrowthShape.Box in tower.get_meta(&"grown", []):
		var middle := tower.position.y + box.at.y
		if middle - box.size.y * 0.5 <= from and middle + box.size.y * 0.5 >= to:
			walls = maxf(walls, minf(box.size.x, box.size.z))
	return walls


# -- What they are --------------------------------------------------------

func _put_up(kind: int, size: Vector3, drawing: Texture2D, cells: Vector2, on_both_sides: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SIGN_SHADER
	material.set_shader_parameter("drawing", drawing)
	material.set_shader_parameter("cells", cells)
	var instance := _make_instance(["Rows", "Stacks", "Boards"][kind], _make_box(size, on_both_sides), _places[kind], _data[kind])
	instance.material_override = material
	return material


func _make_instance(title: String, mesh: Mesh, places: Array, data: Array) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
		multimesh.set_instance_custom_data(i, data[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(instance)
	return instance


## A box whose front, or front and back, is the sign.
func _make_box(size: Vector3, on_both_sides: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corner := 0
	for normal: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
		var burns := normal == Vector3.BACK or on_both_sides and normal == Vector3.FORWARD
		var up := Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD
		var right := up.cross(normal)
		surface.set_normal(normal)
		surface.set_uv2(Vector2(1.0 if burns else 0.0, 0.0))
		for at: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
			surface.set_uv(at)
			surface.add_vertex((normal + right * (at.x * 2.0 - 1.0) + up * (at.y * 2.0 - 1.0)) * size * 0.5)
		for index: int in [0, 1, 2, 0, 2, 3]:
			surface.add_index(corner + index)
		corner += 4
	return surface.commit()


## On the wall behind each of them, twice as large.
func _put_up_glow() -> void:
	const PER_KIND: Array[float] = [0.34, 0.30, 0.30]
	var places: Array[Transform3D] = []
	var data: Array[Color] = []
	for kind in 3:
		for i in _places[kind].size():
			var place: Transform3D = _places[kind][i]
			var entry: Color = _data[kind][i]
			var unit := place.basis.get_scale().x
			var size := Vector2(8.0, 1.0) * unit if kind == 0 else Vector2(1.0, 8.0) * unit if kind == 1 else Vector2(1.0, 0.5625) * unit
			var turn := place.basis.orthonormalized()
			var sheet := size + Vector2.ONE * minf(7.0 if kind != 2 else 14.0, size[size.min_axis_index()] * 5.0)
			if kind == 1:
				sheet.x += size.x * 2.0
			var at := place.origin
			if kind != 1:
				at -= turn.z * 0.45
			places.append(Transform3D(turn * Basis.from_scale(Vector3(sheet.x, sheet.y, 1.0)), at))
			var color := COLORS[roundi(entry.g)]
			data.append(Color(color.r, color.g, color.b, PER_KIND[kind]))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.render_priority = 1
	var instance := _make_instance("Glow", quad, places, data)
	instance.material_override = material
	instance.add_to_group(StreetView.STAND_IN)

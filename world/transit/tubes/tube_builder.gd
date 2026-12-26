# =============================================================================
# tube_builder.gd — TubeBuilder: the tubes as one sees them and runs into them.
#
# The glass follows the way of every piece (TubeWay). All of it that lies in one square of
# the map is one mesh: left out when nobody looks at it, coarser far off. A thread works it
# out (work_out) while the other systems are being built. What holds it comes from Blender
# (tools/coachwork/tube.py) and is copied along it (Copies): a ring every few metres, two
# in one joint where the two long ones run together, and now and then a hoop round both, on
# a mast, on an arm from a wall, or over the clouds on an engine.
#
# The numbers of the glass and of the bells are those of the planner (TubePlanner) and of
# the model.
# =============================================================================
extends RefCounted
class_name TubeBuilder

const MODEL: PackedScene = preload("res://assets/vehicles/tube.glb")
const GLASS: Shader = preload("res://vfx/shaders/pneumatic_tube.gdshader")
const RADIUS: float = 0.95
const RINGS_APART: float = 9.0
## The side of a square, about how long a length of glass is that lies in one, and how far
## off that is still seen, metres.
const SQUARE: float = 340.0
const LENGTH: float = 60.0
const FAR: float = 2600.0
## The glass of a way in begins in its bell, that of a way out ends in it.
const IN_THE_BELL: float = 3.5
const BEFORE_THE_MOUTH: float = 1.1
## Round the glass and along it, metres, and by how much a coarser one is off: with every
## second corner of it, with every fourth.
const SIDES: int = 16
const STEP: float = 2.0
const COARSER: Dictionary[int, float] = {2: 0.075, 4: 0.29}
## The mouth of a way out over the floor.
const MOUTH: float = 2.45
## From the line between the two long ones down to the saddle on a mast, and how far that
## reaches down from there.
const HANGS: float = 2.93
const SADDLE: float = 1.3
## Every part of the model that is copied, and how far off it is still seen, metres: from
## farther away the glass alone is the line one sees.
const SEEN: Dictionary[String, float] = {
	"Ring": 420.0, "Pair": 800.0, "Hoop": 800.0, "Saddle": 420.0, "Mast": 1300.0, "Arm": 420.0, "Bracket": 420.0,
	"Engine": 800.0}
const DARK: Color = Color("202d35")
## So many of the nearest stops stand on the board over a bell. The others are on the map.
const NAMED: int = 4
## The bells, as orange is for the lifts.
const LIVERY: Color = Color("c9962f")


## All the glass in one square of the map.
class Pane:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	## Of the finest one, and of those that take only every so many corners.
	var orders: Dictionary[int, PackedInt32Array] = {}


var _plan: TubePlan = TubeSystem.plan
var _system: TubeSystem
var _panes: Dictionary[Vector3i, Pane] = {}
var _parts: Node
var _meshes: Dictionary[String, Mesh] = {}
var _finish: ShaderMaterial


func _init(system: TubeSystem) -> void:
	_system = system


## For a thread: nothing here is in the world yet.
func work_out() -> void:
	for piece in _system.ways.size():
		var way := _system.ways[piece]
		var from := IN_THE_BELL if _plan.ways_in.has(piece) else 0.0
		var to := way.length - (BEFORE_THE_MOUTH if _plan.ways_out.has(piece) else 0.0)
		var count := maxi(roundi((to - from) / LENGTH), 1)
		for i in count:
			_blow(way, lerpf(from, to, float(i) / count), lerpf(from, to, float(i + 1) / count))


func build() -> Array[TubeBell]:
	_parts = MODEL.instantiate()
	_finish = ShaderMaterial.new()
	_finish.shader = HoverFleet.FINISH
	_put_up_glass()
	var places := _set_rings()
	_set_holders(places)
	_hang_boards()
	var bells := _stand_bells()
	_parts.free()
	return bells


# -- The glass -------------------------------------------------------------------

func _blow(way: TubeWay, from: float, to: float) -> void:
	var key := Vector3i((way.get_point((from + to) * 0.5) / SQUARE).floor())
	if not _panes.has(key):
		_panes[key] = Pane.new()
	var pane := _panes[key]
	## So many that every fourth of them is there at both ends.
	var steps := maxi(ceili((to - from) / STEP / 4.0), 1) * 4
	var first := pane.points.size()
	for i in steps + 1:
		var at := lerpf(from, to, float(i) / steps)
		var place := way.get_place(at)
		for s in SIDES + 1:
			var turn := TAU * s / SIDES
			var out := place.basis.x * cos(turn) + place.basis.y * sin(turn)
			pane.points.append(place.origin + out * RADIUS)
			pane.normals.append(out)
			pane.uvs.append(Vector2(float(s) / SIDES, at))
	for every: int in [1] + COARSER.keys():
		var order: PackedInt32Array = pane.orders.get(every, PackedInt32Array())
		for i in range(0, steps, every):
			for s in range(0, SIDES, every):
				var here := first + i * (SIDES + 1) + s
				var on := here + every * (SIDES + 1)
				order.append_array([here, on, on + every, here, on + every, here + every])
		pane.orders[every] = order


func _put_up_glass() -> void:
	var material := ShaderMaterial.new()
	material.shader = GLASS
	material.set_shader_parameter(&"clear_near", Vector2(0.4, 7.0))
	material.set_shader_parameter(&"base_alpha", 0.22)
	material.set_shader_parameter(&"rim_alpha", 0.62)
	for key in _panes:
		var pane := _panes[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pane.points
		arrays[Mesh.ARRAY_NORMAL] = pane.normals
		arrays[Mesh.ARRAY_TEX_UV] = pane.uvs
		arrays[Mesh.ARRAY_INDEX] = pane.orders[1]
		var coarser := {}
		for every in COARSER:
			coarser[COARSER[every]] = pane.orders[every]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], coarser)
		var glass := MeshInstance3D.new()
		glass.name = "Glass_%d_%d_%d" % [key.x, key.y, key.z]
		glass.mesh = mesh
		glass.material_override = material
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		## The lamp the player carries would only shine back from it.
		glass.layers = ShaftCabin.OWN_LAMPS
		glass.visibility_range_end = FAR
		_system.add_child(glass)
	_panes.clear()


# -- What holds it ------------------------------------------------------------------

## Round every tube. Returns where the two long ones lie side by side, by the point between
## them: whatever holds them wants to know.
func _set_rings() -> Dictionary[Vector3i, Transform3D]:
	var places: Dictionary[Vector3i, Transform3D] = {}
	var is_long: Dictionary[int, bool] = {}
	var pairs: Array[Transform3D] = []
	for line in _plan.lines.size():
		var row := _get_pairs(line)
		for i in range(2, row.size() - 1, roundi(RINGS_APART / TubePlan.STEP)):
			pairs.append(row[i])
		for place in row:
			places[_get_key(place.origin)] = place
		for piece in _plan.rows[2 * line] + _plan.rows[2 * line + 1]:
			is_long[piece] = true
	var rings: Array[Transform3D] = []
	for piece in _system.ways.size():
		if is_long.has(piece):
			continue
		var way := _system.ways[piece]
		var at := 5.0
		while at < way.length - 2.0:
			rings.append(_stand_up(way.get_place(at)))
			at += RINGS_APART
	_copy("Ring", rings)
	_copy("Pair", pairs)
	return places


static func _get_key(point: Vector3) -> Vector3i:
	return Vector3i((point * 4.0).round())


## The two long ones of a line, side by side: +X is where the one away from its beginning
## is, +Y ahead.
func _get_pairs(line: int) -> Array[Transform3D]:
	var both: Array[PackedVector3Array] = []
	for side in 2:
		var points := PackedVector3Array()
		for piece in _plan.rows[2 * line + side]:
			points.append_array(_plan.pieces[piece] if points.is_empty() else _plan.pieces[piece].slice(1))
		both.append(points)
	both[1].reverse()
	var row: Array[Transform3D] = []
	for i in both[0].size():
		var across := both[1][i].direction_to(both[0][i])
		var ahead := both[0][maxi(i - 1, 0)].direction_to(both[0][mini(i + 1, both[0].size() - 1)])
		ahead = (ahead - across * ahead.dot(across)).normalized()
		row.append(Transform3D(Basis(across, ahead, across.cross(ahead)), (both[0][i] + both[1][i]) * 0.5))
	return row


## A hoop round both, and under it a saddle on a mast or on an arm, or an engine.
func _set_holders(places: Dictionary[Vector3i, Transform3D]) -> void:
	const ARM_WIDE: float = 0.5
	const ARM_HIGH: float = 0.6
	var hoops: Array[Transform3D] = []
	var saddles: Array[Transform3D] = []
	var masts: Array[Transform3D] = []
	var arms: Array[Transform3D] = []
	var brackets: Array[Transform3D] = []
	var engines: Array[Transform3D] = []
	var body := _make_body("Holders")
	for i in range(0, _plan.masts.size(), 2):
		var foot := _plan.masts[i]
		var saddle := _hang(places, _plan.masts[i + 1], hoops)
		saddles.append(saddle)
		var high := saddle.origin.y - SADDLE - foot.y
		masts.append(Transform3D(saddle.basis * Basis.from_scale(Vector3(1.0, high, 1.0)), foot))
		_add_box(body, Vector3(0.8, high, 0.8), Transform3D(saddle.basis, foot + Vector3.UP * high * 0.5))
	for i in range(0, _plan.arms.size(), 2):
		var wall := _plan.arms[i]
		var saddle := _hang(places, _plan.arms[i + 1], hoops)
		saddles.append(saddle)
		var out := Vector3(saddle.origin.x - wall.x, 0.0, saddle.origin.z - wall.z)
		var long := out.length()
		var turn := Basis(Vector3.UP, atan2(out.x, out.z))
		var from := Vector3(wall.x, saddle.origin.y - SADDLE, wall.z)
		brackets.append(Transform3D(turn, from))
		arms.append(Transform3D(turn * Basis.from_scale(Vector3(1.0, 1.0, long)), from))
		_add_box(body, Vector3(ARM_WIDE, ARM_HIGH, long), Transform3D(turn, from + out * 0.5 + Vector3.DOWN * ARM_HIGH * 0.5))
	for top in _plan.floats:
		var saddle := _hang(places, top, hoops)
		engines.append(saddle)
		_add_box(body, Vector3(1.5, 1.9, 1.5), saddle.translated(Vector3.DOWN * 1.1))
	_system.add_child(body)
	_copy("Hoop", hoops)
	_copy("Saddle", saddles)
	_copy("Mast", masts, true)
	_copy("Arm", arms)
	_copy("Bracket", brackets)
	_copy("Engine", engines)


## Hangs a hoop there. Returns where what carries it begins, upright and along the tubes.
func _hang(places: Dictionary[Vector3i, Transform3D], top: Vector3, hoops: Array[Transform3D]) -> Transform3D:
	var held: Transform3D = places.get(_get_key(top), Transform3D(Basis.IDENTITY, top))
	hoops.append(held)
	return Transform3D(Basis(Vector3.UP, atan2(held.basis.y.x, held.basis.y.z)), held.origin + Vector3.DOWN * HANGS)


func _copy(title: String, places: Array[Transform3D], casts_shadow: bool = false) -> void:
	const CELL: float = 300.0
	if places.is_empty():
		return
	var copies := Copies.add(_system, title + "s", _get_mesh(title), places, _finish, casts_shadow, CELL)
	for cell: MultiMeshInstance3D in copies.get_children():
		cell.layers = ShaftCabin.OWN_LAMPS
		cell.visibility_range_end = SEEN[title] + CELL * 0.5


## A part of the model, with coarser versions of itself in it.
func _get_mesh(title: String) -> Mesh:
	if not _meshes.has(title):
		var part := _parts.get_node(title) as MeshInstance3D
		_meshes[title] = Copies.make_mesh(part.mesh.surface_get_arrays(0))
	return _meshes[title]


## From -Z ahead to +Y ahead, which is how everything round a tube is made.
func _stand_up(place: Transform3D) -> Transform3D:
	var basis := place.basis
	return Transform3D(Basis(basis.x, -basis.z, basis.y), place.origin)


# -- Where one gets in and out ----------------------------------------------------------

func _stand_bells() -> Array[TubeBell]:
	var bells: Array[TubeBell] = []
	var body := _make_body("Stands")
	for line in _plan.lines.size():
		for stop in _plan.stops[line]:
			var bell := TubeBell.new()
			bell.stop = stop
			bell.title = _plan.titles[stop]
			bell.transform = _face(_plan.pieces[_plan.ways_in[stop]][0], _plan.fronts[stop])
			for trip: TubeTrip in _system.trips[stop].slice(0, NAMED):
				bell.goes_to.append(_plan.titles[trip.to])
			bell.map = _system.papers[_plan.levels[line]]
			bell.map_at = _system.maps[_plan.levels[line]].get_place(bell.position)
			_system.add_child(bell)
			_put("WayIn", bell.transform)
			_add_lamp(bell.transform * Vector3(0.0, 2.3, 0.35))
			_add_box(body, Vector3(0.95, 3.9, 0.55), bell.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.95, -1.98)))
			_add_box(body, Vector3(TubeMap.BOARD.x + 0.1, TubeMap.BOARD.y + 0.1, 0.08),
					bell.transform * TubeBell.get_map_place().translated_local(Vector3.FORWARD * 0.045))
			bells.append(bell)
			_stand_mouth(stop, body)
	_system.add_child(body)
	return bells


func _stand_mouth(stop: int, body: StaticBody3D) -> void:
	var out := _system.ways[_plan.ways_out[stop]]
	var mouth := out.get_place(out.length)
	var stand := _face(mouth.origin + Vector3.DOWN * MOUTH, -mouth.basis.z)
	_put("WayOut", stand)
	_put("Strip", stand)
	_add_lamp(stand * Vector3(0.0, 3.4, 1.2))
	_add_box(body, Vector3(2.8, 2.9, 1.3), stand * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, -0.75)))
	for side: float in [-1.0, 1.0]:
		_add_box(body, Vector3(0.4, 1.8, 0.4), stand * Transform3D(Basis.IDENTITY, Vector3(side * 1.4, 0.9, -0.6)))
	var writing := IrisAccess.make_sign(_plan.titles[stop], 0.0056, 160.0)
	writing.modulate = TubeBell.LETTERS
	writing.transform = stand * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.40, -0.375))
	_system.add_child(writing)


func _face(at: Vector3, front: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(front.x, front.z)), at)


func _put(title: String, at: Transform3D) -> void:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = _get_mesh(title)
	part.material_override = _finish
	part.set_instance_shader_parameter(&"livery", LIVERY)
	part.transform = at
	_system.add_child(part)


func _add_lamp(at: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = ShaftCabin.WARM
	lamp.light_energy = 1.2
	lamp.omni_range = 5.5
	lamp.light_specular = 0.2
	lamp.position = at
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40.0
	lamp.distance_fade_length = 15.0
	_system.add_child(lamp)


## Before every fork, on either side of the glass: which way goes where, and a line of light
## under it in the colour of the line it goes along.
func _hang_boards() -> void:
	const SIZE: Vector2 = Vector2(4.2, 0.86)
	var to := MassBuilder.new()
	var line_of: Dictionary[int, int] = {}
	for row in _plan.rows.size():
		for piece in _plan.rows[row]:
			line_of[piece] = row >> 1
	for piece in _system.ways.size():
		var sides := _system.get_sides(piece)
		if sides.size() < 2:
			continue
		var fork := _system.ways[piece].get_place(_system.ways[piece].length - 1.0)
		for k in 2:
			var side := k * 2.0 - 1.0
			var text := _system.get_name_of(sides[k])
			var is_out := text.begins_with("OUT")
			text = "←  " + text if k == 0 else text + "  →"
			var place := Transform3D(
					Basis(fork.basis.x, fork.basis.y, fork.basis.z).orthonormalized(),
					fork.origin + fork.basis.x * side * (RADIUS + 0.35 + SIZE.x * 0.5) + fork.basis.y * 0.55)
			to.frame = place
			to.box(Vector3(SIZE.x, SIZE.y, 0.08), Vector3.ZERO, DARK)
			to.box(Vector3(SIZE.x * 0.5 + 0.4, 0.07, 0.07), Vector3(-side * SIZE.x * 0.25, -0.2, -0.08), DARK)
			var on: int = _plan.next[sides[k]][0]
			var color := TubeMap.get_color(line_of[on]) if line_of.has(on) else IrisAccess.BRASS
			to.lamp(Vector3(SIZE.x, 0.07, 0.1), Vector3(0.0, -SIZE.y * 0.5 - 0.04, 0.0), color, 2.4)
			var writing := IrisAccess.make_sign(text, ShaftGate.get_letter_size(text, SIZE.x - 0.4, 0.0062), 130.0)
			writing.modulate = IrisAccess.BRASS if is_out else TubeBell.LETTERS
			writing.transform = place.translated_local(Vector3(0.0, 0.0, 0.046))
			_system.add_child(writing)
	to.furnish(_system).name = "Boards"


# -- What is solid ----------------------------------------------------------------------

func _make_body(title: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	return body


func _add_box(body: StaticBody3D, size: Vector3, at: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = at
	body.add_child(collider)

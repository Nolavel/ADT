# =============================================================================
# tube_builder.gd — TubeBuilder: the tubes as one sees them and runs into them.
#
# The glass follows the way of every piece (TubeWay), in lengths that are left out when
# nobody looks at them, coarser far off (Copies.make_mesh). What holds it comes from Blender
# (tools/coachwork/tube.py) and is copied along it (Copies): a ring every few metres, two
# in one joint where the two long ones run together, a hoop round both on every mast.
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
## A length of glass, and how far off it is still seen, metres.
const LENGTH: float = 150.0
const FAR: float = 2600.0
## The glass of a way in begins in its bell, that of a way out ends in it.
const IN_THE_BELL: float = 3.5
const BEFORE_THE_MOUTH: float = 1.1
## The mouth of a way out over the floor.
const MOUTH: float = 2.45
## From the line between the two long ones down to the saddle on a mast, and how far that
## reaches down from there.
const HANGS: float = 2.93
const SADDLE: float = 1.3
const DARK: Color = Color("202d35")
## The bells, as orange is for the lifts.
const LIVERY: Color = Color("c9962f")

var _plan: TubePlan
var _ways: Array[TubeWay]
var _system: TubeSystem
var _parts: Node
var _glass: ShaderMaterial
var _finish: ShaderMaterial


func _init(plan: TubePlan, ways: Array[TubeWay]) -> void:
	_plan = plan
	_ways = ways


func build(system: TubeSystem) -> Array[TubeBell]:
	_system = system
	_parts = MODEL.instantiate()
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS
	_glass.set_shader_parameter(&"clear_near", Vector2(0.4, 7.0))
	_glass.set_shader_parameter(&"base_alpha", 0.22)
	_glass.set_shader_parameter(&"rim_alpha", 0.62)
	_finish = ShaderMaterial.new()
	_finish.shader = HoverFleet.FINISH
	for i in _ways.size():
		_lay_glass(i)
	_set_rings()
	_set_masts()
	_hang_boards()
	var bells := _stand_bells()
	_parts.free()
	return bells


# -- The glass -------------------------------------------------------------------

func _lay_glass(piece: int) -> void:
	var way := _ways[piece]
	var from := IN_THE_BELL if _plan.ways_in.has(piece) else 0.0
	var to := way.length - (BEFORE_THE_MOUTH if _plan.ways_out.has(piece) else 0.0)
	var count := maxi(roundi((to - from) / LENGTH), 1)
	for i in count:
		var glass := MeshInstance3D.new()
		glass.name = "Glass_%d_%d" % [piece, i]
		glass.mesh = _blow(way, lerpf(from, to, float(i) / count), lerpf(from, to, float(i + 1) / count))
		glass.material_override = _glass
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		## The lamp the player carries would only shine back from it.
		glass.layers = ShaftCabin.OWN_LAMPS
		glass.visibility_range_end = FAR
		_system.add_child(glass)


func _blow(way: TubeWay, from: float, to: float) -> ArrayMesh:
	const SIDES: int = 16
	const STEP: float = 2.0
	var steps := maxi(ceili((to - from) / STEP), 1)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for i in steps + 1:
		var at := lerpf(from, to, float(i) / steps)
		var place := way.get_place(at)
		for s in SIDES + 1:
			var turn := TAU * s / SIDES
			var out := place.basis.x * cos(turn) + place.basis.y * sin(turn)
			points.append(place.origin + out * RADIUS)
			normals.append(out)
			uvs.append(Vector2(float(s) / SIDES, at))
	for i in steps:
		for s in SIDES:
			var here := i * (SIDES + 1) + s
			var on := here + SIDES + 1
			order.append_array([here, on, on + 1, here, on + 1, here + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	return Copies.make_mesh(arrays)


# -- What holds it ------------------------------------------------------------------

func _set_rings() -> void:
	var pairs: Array[Transform3D] = []
	var line := _get_pairs()
	for i in range(2, line.size() - 1, roundi(RINGS_APART / TubePlan.STEP)):
		pairs.append(line[i])
	var rings: Array[Transform3D] = []
	for piece in _ways.size():
		if _plan.rows.any(func(row: PackedInt32Array) -> bool: return row.slice(1, -2).has(piece)):
			continue
		var way := _ways[piece]
		var at := 5.0
		while at < way.length - 2.0:
			rings.append(_stand_up(way.get_place(at)))
			at += RINGS_APART
	_copy("Ring", rings)
	_copy("Pair", pairs)


## The two long ones, side by side: +X is where the one away from Maruyama is, +Y ahead.
func _get_pairs() -> Array[Transform3D]:
	var both: Array[PackedVector3Array] = []
	for row in _plan.rows:
		var points := PackedVector3Array()
		for piece in row.slice(1, -2):
			points.append_array(_plan.pieces[piece] if points.is_empty() else _plan.pieces[piece].slice(1))
		both.append(points)
	both[1].reverse()
	var line: Array[Transform3D] = []
	for i in both[0].size():
		var across := both[1][i].direction_to(both[0][i])
		var ahead := both[0][maxi(i - 1, 0)].direction_to(both[0][mini(i + 1, both[0].size() - 1)])
		ahead = (ahead - across * ahead.dot(across)).normalized()
		line.append(Transform3D(Basis(across, ahead, across.cross(ahead)), (both[0][i] + both[1][i]) * 0.5))
	return line


func _set_masts() -> void:
	var line := _get_pairs()
	var masts: Array[Transform3D] = []
	var saddles: Array[Transform3D] = []
	var hoops: Array[Transform3D] = []
	var body := _make_body("Masts")
	for i in range(0, _plan.masts.size(), 2):
		var foot := _plan.masts[i]
		var top := _plan.masts[i + 1]
		var held := line[0]
		for place in line:
			if place.origin.distance_squared_to(top) < held.origin.distance_squared_to(top):
				held = place
		hoops.append(held)
		var turn := Basis(Vector3.UP, atan2(held.basis.y.x, held.basis.y.z))
		var saddle := held.origin + Vector3.DOWN * HANGS
		saddles.append(Transform3D(turn, saddle))
		var high := saddle.y - SADDLE - foot.y
		masts.append(Transform3D(turn * Basis.from_scale(Vector3(1.0, high, 1.0)), foot))
		_add_box(body, Vector3(0.8, high, 0.8), Transform3D(turn, foot + Vector3.UP * high * 0.5))
	_copy("Hoop", hoops)
	_copy("Saddle", saddles)
	_copy("Mast", masts, true)


func _copy(title: String, places: Array[Transform3D], casts_shadow: bool = false) -> void:
	const CELL: float = 300.0
	var arrays := (_parts.get_node(title) as MeshInstance3D).mesh.surface_get_arrays(0)
	var copies := Copies.add(_system, title + "s", Copies.make_mesh(arrays), places, _finish, casts_shadow, CELL)
	for cell: MultiMeshInstance3D in copies.get_children():
		cell.layers = ShaftCabin.OWN_LAMPS


## From -Z ahead to +Y ahead, which is how everything round a tube is made.
func _stand_up(place: Transform3D) -> Transform3D:
	var basis := place.basis
	return Transform3D(Basis(basis.x, -basis.z, basis.y), place.origin)


# -- Where one gets in and out ----------------------------------------------------------

func _stand_bells() -> Array[TubeBell]:
	var bells: Array[TubeBell] = []
	var body := _make_body("Stands")
	for stop in _plan.titles.size():
		var way_in := _plan.ways_in[stop]
		var bell := TubeBell.new()
		bell.stop = stop
		bell.title = _plan.titles[stop]
		bell.transform = _face(_ways[way_in].points[0], _plan.fronts[stop])
		bell.goes_to = _plan.titles.duplicate()
		bell.goes_to.remove_at(stop)
		_system.add_child(bell)
		_put("WayIn", bell.transform)
		_add_lamp(bell.transform * Vector3(0.0, 2.3, 0.35))
		_add_box(body, Vector3(0.95, 3.9, 0.55), bell.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.95, -1.98)))
		bells.append(bell)

		var out := _ways[_plan.ways_out[stop]]
		var mouth := out.get_place(out.length)
		var stand := _face(mouth.origin + Vector3.DOWN * MOUTH, -mouth.basis.z)
		_put("WayOut", stand)
		_put("Strip", stand)
		_add_lamp(stand * Vector3(0.0, 3.4, 1.2))
		_add_box(body, Vector3(2.8, 2.9, 1.3), stand * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, -0.75)))
		for side: float in [-1.0, 1.0]:
			_add_box(body, Vector3(0.4, 1.8, 0.4), stand * Transform3D(Basis.IDENTITY, Vector3(side * 1.4, 0.9, -0.6)))
		var writing := IrisAccess.make_sign(bell.title, 0.0056, 160.0)
		writing.modulate = TubeBell.LETTERS
		writing.transform = stand * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.40, -0.375))
		_system.add_child(writing)
	return bells


func _face(at: Vector3, front: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(front.x, front.z)), at)


func _put(title: String, at: Transform3D) -> void:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = Copies.make_mesh((_parts.get_node(title) as MeshInstance3D).mesh.surface_get_arrays(0))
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


## Before every fork, on either side of the glass: which way goes where.
func _hang_boards() -> void:
	const SIZE: Vector2 = Vector2(4.2, 0.86)
	var to := MassBuilder.new()
	for piece in _ways.size():
		var sides := _system.get_sides(piece)
		if sides.size() < 2:
			continue
		var fork := _ways[piece].get_place(_ways[piece].length - 1.0)
		for k in 2:
			var side := k * 2.0 - 1.0
			var text := _system.get_name_of(piece, sides[k])
			var is_out := text.begins_with("OUT")
			text = "←  " + text if k == 0 else text + "  →"
			var place := Transform3D(
					Basis(fork.basis.x, fork.basis.y, fork.basis.z).orthonormalized(),
					fork.origin + fork.basis.x * side * (RADIUS + 0.35 + SIZE.x * 0.5) + fork.basis.y * 0.55)
			to.frame = place
			to.box(Vector3(SIZE.x, SIZE.y, 0.08), Vector3.ZERO, DARK)
			to.box(Vector3(SIZE.x * 0.5 + 0.4, 0.07, 0.07), Vector3(-side * SIZE.x * 0.25, -0.2, -0.08), DARK)
			to.lamp(Vector3(SIZE.x, 0.05, 0.1), Vector3(0.0, -SIZE.y * 0.5 - 0.03, 0.0), IrisAccess.BRASS, 2.4)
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
	_system.add_child(body)
	return body


func _add_box(body: StaticBody3D, size: Vector3, at: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = at
	body.add_child(collider)

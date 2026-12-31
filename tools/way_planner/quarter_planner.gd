# =============================================================================
# quarter_planner.gd — QuarterPlanner: a quarter on a slope, from a table to a plan.
#
# The table says where floors lie and how high, which flights and bridges join them and
# where the houses stand (tools/way_planner/lower_doggerland_table.gd). The rest follows
# from that: a flight that has nothing under it goes on down to the ground, what a kit has
# becomes a door, a roof, a pad, a counter or a lift of the quarter, and a railing stands
# along every edge one could fall from, and nowhere else.
#
# Part of WayPlanner, which writes it to data/ways/.
# =============================================================================
extends RefCounted
class_name QuarterPlanner

## As steep as steps go that end on the ground, up for each metre ahead.
const STEEPNESS: float = 0.55
## A neighbour no farther up or down than this is walked over to, metres.
const LEVEL_WITH: float = 0.55
## Ground farther down than that beside an edge gets a railing.
const LEAST_DROP: float = 0.7
const EDGE_STEP: float = 0.25
## Shorter ends of railing than this are left out.
const LEAST_RAIL: float = 0.4

var plan := QuarterPlan.new()
var ways: Dictionary[String, WayLine] = {}
## Everything is put down in this frame: turn it for a street that runs askew.
var frame := Transform3D.IDENTITY

var _tree: SceneTree
var _ground: GroundHeight
var _others: Array[WayLine] = []
## Flights that end on the ground: { head, ahead, width }. How long they are one knows only
## when the ground has been cut to everything else.
var _descents: Array[Dictionary] = []
## Edges where something of another quarter begins: the point and how far round it.
var _left_open: Array[Vector4] = []


func _init(tree: SceneTree, title: String, others: Array[WayLine]) -> void:
	_tree = tree
	_others = others
	plan.title = title


# -- For the table --------------------------------------------------------

func add_floor(area: Rect2, height: float, kind: DeckPlates.Kind = DeckPlates.Kind.SQUARE) -> void:
	var middle := area.get_center()
	_add_plate(kind, frame * Transform3D(Basis.IDENTITY, Vector3(middle.x, height, middle.y)), area.size)


## From the foot of a flight, or of a bridge that climbs, to the head of it.
func add_flight(foot: Vector3, head: Vector3, width: float, kind: DeckPlates.Kind = DeckPlates.Kind.STEPS) -> void:
	_add_flight(frame * foot, frame * head, width, kind)


## No railing that near to a point: there a flight or a bridge of somebody else comes up.
func leave_open(at: Vector3, reach: float) -> void:
	var place := frame * at
	_left_open.append(Vector4(place.x, place.y, place.z, reach))


## Down from there to wherever the ground is.
func add_flight_down(head: Vector3, towards: Vector3, width: float) -> void:
	_descents.append({"head": frame * head, "ahead": (frame.basis * towards).normalized(), "width": width})


## `yaw` in degrees; without any, its front looks along +X. A house may stand sunk into
## what is before it, and then nobody comes out of it.
func add_house(kit: StringName, at: Vector3, yaw: float = 0.0, sunk: float = 0.0) -> void:
	var place := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at + Vector3.DOWN * sunk)
	plan.houses.append(place)
	plan.kits.append(kit)
	_open(DoggerlandKits.get_kit(kit), place, sunk > 0.0)


## A stretch of street made in Blender, the frame of it at that point: its floors, walls and
## railings, and where people sell, sit, stand and come out.
func add_piece(title: String, at: Vector3) -> void:
	var piece := StreetPiece.load_piece(title)
	var place := frame * Transform3D(Basis.IDENTITY, at)
	plan.pieces.append(title)
	plan.piece_places.append(place)
	for i in piece.floors.size():
		plan.dressed.append(plan.places.size())
		_add_plate(piece.floor_kinds[i], place * piece.floors[i], piece.floor_sizes[i])
	for i in piece.flight_widths.size():
		plan.dressed.append(plan.places.size())
		_add_flight(place * piece.flights[i * 2], place * piece.flights[i * 2 + 1], piece.flight_widths[i], DeckPlates.Kind.STEPS)
	for i in piece.walls.size():
		plan.walls.append(place * piece.walls[i])
		plan.wall_sizes.append(piece.wall_sizes[i])
	plan.guards.append_array(place * piece.rails)
	for outline in piece.openings:
		var there := PackedVector2Array()
		for point in outline:
			var on_map := place * Vector3(point.x, 0.0, point.y)
			there.append(Vector2(on_map.x, on_map.z))
		plan.openings.append(there)
	for i in piece.counters.size():
		plan.counters.append(plan.stalls.size())
		plan.trades.append(piece.trades[i])
		plan.ways_in.append(piece.ways_in[i])
		plan.stalls.append(place * piece.counters[i])
	for list: Array in [[plan.doors, piece.doors], [plan.haunts, piece.haunts], [plan.posts, piece.posts], [plan.stools, piece.stools]]:
		for spot: Transform3D in list[1]:
			list[0].append(place * spot)


func add_stall(at: Vector3, yaw: float) -> void:
	plan.stalls.append(_place(at, yaw))


func add_prop(kind: StringName, at: Vector3, yaw: float = 0.0) -> void:
	plan.props.append(_place(at, yaw))
	plan.prop_kinds.append(kind)
	if kind == &"lantern_bollard":
		_add_lamp(frame * (at + Vector3.UP * 2.6))


## A barrel with a fire in it, and places round it for whoever is cold: which way from it, degrees.
func add_fire(at: Vector3, around: Array = [20.0, 140.0, 260.0]) -> void:
	const AWAY: float = 1.05
	add_prop(&"brazier", at)
	for yaw: float in around:
		add_haunt(at + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0.0, 0.0, AWAY), yaw + 180.0)


## Somebody hangs about there and looks along +Z of it.
func add_haunt(at: Vector3, yaw: float) -> void:
	plan.haunts.append(_place(at, yaw))


## A row of the same thing on one floor: x, z, and which way it looks, degrees. Benches,
## stalls and people look along +Z.
func add_row(what: StringName, height: float, where: Array) -> void:
	for entry: Array in where:
		var at := Vector3(entry[0], height, entry[1])
		match what:
			&"stall": add_stall(at, entry[2])
			&"haunt": add_haunt(at, entry[2])
			_: add_prop(what, at, entry[2])


## Points of the frame of the moment, for a way.
func put(points: PackedVector3Array) -> PackedVector3Array:
	return frame * points


## An arch over a way in.
func add_gate(title: String, at: Vector3, yaw: float, width: float) -> void:
	plan.gates.append(_place(at, yaw))
	plan.gate_titles.append(title)
	plan.gate_widths.append(width)
	_add_lamp(frame * (at + Vector3.UP * 3.6))


## From wall to wall, high over the heads.
func add_line(from: Vector3, to: Vector3, has_washing: bool) -> void:
	plan.lines.append_array([frame * from, frame * to])
	plan.washing.append(1 if has_washing else 0)


## A way people take through the quarter. A point as high as NAN lies on the ground, wherever that is.
func add_way(name: String, title: String, points: PackedVector3Array, half_width: float) -> void:
	var way := WayLine.new()
	way.title = title
	way.kind = WayLine.Kind.PATH
	way.points = points
	way.half_width = half_width
	way.lamp_step = INF
	ways[name] = way


# -- What follows from it -------------------------------------------------

func finish() -> void:
	var quarters: Array[QuarterPlan] = [plan]
	GroundGrading.cut(_tree, _others, quarters)
	_ground = GroundHeight.new(_tree)
	for descent in _descents:
		var foot: Vector3 = descent["head"]
		for i in 400:
			foot = descent["head"] + (descent["ahead"] + Vector3.DOWN * STEEPNESS) * i * 0.05
			if foot.y <= _ground.at(Vector2(foot.x, foot.z)):
				break
		_add_flight(foot, descent["head"], descent["width"], DeckPlates.Kind.STEPS)
	for name in ways:
		for i in ways[name].points.size():
			if is_nan(ways[name].points[i].y):
				ways[name].points[i].y = _ground.at(Vector2(ways[name].points[i].x, ways[name].points[i].z))
	for plate in plan.places.size():
		if plan.kinds[plate] != DeckPlates.Kind.PAD:
			var before := plan.rails.size()
			_rail_in(plate)
			if plan.dressed.has(plate):
				_ask_the_guards(before)
	print("[QuarterPlanner] %s: %d plates, %d houses, %d doors, %d stalls, %d m of railing" % [
		plan.title, plan.places.size(), plan.houses.size(), plan.doors.size(), plan.stalls.size(), roundi(_get_rails())])


## A stretch of street brings its own railings: says where one is missing.
func _ask_the_guards(from: int) -> void:
	const NEAR: float = 0.75
	for i in range(from, plan.rails.size(), 2):
		var open := 0.0
		var where := Vector3.ZERO
		for k in 11:
			var at := plan.rails[i].lerp(plan.rails[i + 1], k / 10.0)
			var nearest := INF
			for g in range(0, plan.guards.size(), 2):
				nearest = minf(nearest, at.distance_to(Geometry3D.get_closest_point_to_segment(at, plan.guards[g], plan.guards[g + 1])))
			if nearest > NEAR and not _is_beside_a_wall(at):
				open += plan.rails[i].distance_to(plan.rails[i + 1]) / 11.0
				where = at
		if open > LEAST_RAIL:
			print("[QuarterPlanner] %s: %.1f m without a railing near %v" % [plan.title, open, where])
	plan.rails.resize(from)


func _is_beside_a_wall(at: Vector3) -> bool:
	return [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK].any(func(aside: Vector3) -> bool: return _is_built_on(at + aside * 0.3))


func _place(at: Vector3, yaw: float) -> Transform3D:
	return frame * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)


func _add_plate(kind: DeckPlates.Kind, place: Transform3D, size: Vector2) -> void:
	plan.add(kind, place, size)


func _add_flight(foot: Vector3, head: Vector3, width: float, kind: DeckPlates.Kind) -> void:
	var climb := (head - foot).normalized()
	var across := Vector3.UP.cross(climb).normalized()
	_add_plate(kind, Transform3D(Basis(across, climb.cross(across), climb), (foot + head) * 0.5),
			Vector2(width, foot.distance_to(head)))


## What the kit has, in the terms of the quarter.
func _open(kit: DoggerlandKits.Kit, house: Transform3D, is_sunk: bool) -> void:
	var out := Basis(Vector3.UP, PI * 0.5)
	if not is_sunk:
		for door in kit.doors:
			plan.doors.append(house * Transform3D(out, door))
	if kit.counter != Vector3.INF:
		plan.stalls.append(house * Transform3D(out, kit.counter))
	for job in kit.jobs:
		plan.jobs.append(house * job)
	for lamp in kit.lamps:
		_add_lamp(house * lamp)
	if kit.hover != Vector3.INF:
		plan.hovers.append(house * Transform3D(Basis(Vector3.UP, -PI * 0.5), kit.hover))
	if kit.bay.has_area():
		_add_inside(DeckPlates.Kind.SQUARE, house, kit.bay, 0.0)
	if not kit.roof.has_area():
		return
	_add_inside(DeckPlates.Kind.ROOF, house, kit.roof, kit.roof_height)
	plan.add(DeckPlates.Kind.PAD, house * Transform3D(Basis.IDENTITY, kit.pad), Vector2(5.0, 7.0))
	if kit.hoist != Vector3.INF:
		plan.hoists.append(house * Transform3D(Basis(Vector3.UP, -PI * 0.5), kit.hoist))
		plan.rises.append(kit.roof_height)
		_add_inside(DeckPlates.Kind.BRIDGE, house, kit.landing, kit.roof_height)


func _add_lamp(at: Vector3) -> void:
	plan.lamps.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at))


func _add_inside(kind: DeckPlates.Kind, house: Transform3D, area: Rect2, height: float) -> void:
	var middle := area.get_center()
	_add_plate(kind, house * Transform3D(Basis.IDENTITY, Vector3(middle.x, height, middle.y)), area.size)


# -- Railings -------------------------------------------------------------

func _rail_in(plate: int) -> void:
	var half := plan.sizes[plate] * 0.5
	var corners: Array[Vector3] = [
		Vector3(-half.x, 0.0, -half.y), Vector3(half.x, 0.0, -half.y), Vector3(half.x, 0.0, half.y), Vector3(-half.x, 0.0, half.y),
	]
	var place := plan.places[plate]
	var is_flight := place.basis.y.y < 0.9999
	for side in 4:
		## One gets onto a flight at its ends.
		if is_flight and side % 2 == 0:
			continue
		var from := place * corners[side]
		var to := place * corners[(side + 1) % 4]
		var out := (place.basis * [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][side] as Vector3).normalized()
		_rail_along(plate, from, to, out)


func _rail_along(plate: int, from: Vector3, to: Vector3, out: Vector3) -> void:
	var count := maxi(ceili(from.distance_to(to) / EDGE_STEP), 1)
	var begun := -1
	for i in count + 1:
		var is_open := i == count or not _is_a_drop(plate, from.lerp(to, (i + 0.5) / count), out)
		if is_open and begun >= 0:
			var a := from.lerp(to, float(begun) / count)
			var b := from.lerp(to, float(i) / count)
			if a.distance_to(b) > LEAST_RAIL:
				plan.rails.append_array([a, b])
			begun = -1
		elif not is_open and begun < 0:
			begun = i


func _is_a_drop(plate: int, edge: Vector3, out: Vector3) -> bool:
	const BEYOND: float = 0.4
	var point := edge + out * BEYOND
	if _is_built_on(point):
		return false
	for open in _left_open:
		if Vector3(open.x, open.y, open.z).distance_to(edge) < open.w:
			return false
	var above := false
	for other in plan.get_near(point):
		if other == plate or plan.kinds[other] == DeckPlates.Kind.PAD:
			continue
		var inside := plan.places[other].affine_inverse() * Vector3(point.x, plan.get_height(other, point), point.z)
		if absf(inside.x) > plan.sizes[other].x * 0.5 or absf(inside.z) > plan.sizes[other].y * 0.5:
			continue
		var over := plan.get_height(other, point) - edge.y
		if absf(over) < LEVEL_WITH:
			return false
		## What is solid under it is a wall: nobody falls in there.
		above = above or over > 0.0 and over < 6.0 and plan.kinds[other] in [DeckPlates.Kind.SQUARE, DeckPlates.Kind.STEPS]
	if above:
		return false
	return edge.y - _ground.at(Vector2(point.x, point.z)) > LEAST_DROP


## In the wall of a house or in the shaft of a lift.
func _is_built_on(point: Vector3) -> bool:
	const KNEE: float = 0.6
	for i in plan.houses.size():
		var inside := plan.houses[i].affine_inverse() * (point + Vector3.UP * KNEE)
		for wall in DoggerlandKits.get_kit(plan.kits[i]).walls:
			if wall.has_point(inside):
				return true
	for i in plan.walls.size():
		var inside := (plan.walls[i].affine_inverse() * (point + Vector3.UP * KNEE)).abs()
		var half := plan.wall_sizes[i] * 0.5
		if inside.x < half.x and inside.y < half.y and inside.z < half.z:
			return true
	for i in plan.hoists.size():
		var inside := plan.hoists[i].affine_inverse() * point
		if absf(inside.x) < Lift.HALF + 0.35 and absf(inside.z) < Lift.HALF + 0.35 and inside.y > -1.0 and inside.y < plan.rises[i] + 2.0:
			return true
	return false


func _get_rails() -> float:
	var long := 0.0
	for i in range(0, plan.rails.size(), 2):
		long += plan.rails[i].distance_to(plan.rails[i + 1])
	return long

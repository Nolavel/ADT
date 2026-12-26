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
## How deep the masonry of a gate of the gallery is, metres.
const GATE: float = 4.0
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
## Floors that have no railing, whatever is beside them.
var _bare: Dictionary[int, bool] = {}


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


## Houses side by side, as close as they fit. They look to the right of the way the row goes, their
## fronts on the line of it, or their backs where that is the wall of a tower. `row` names them
## in turn: a kit, or [kit, metres] for one that is sunk, or a number for metres left free.
func line_up(from: Vector3, along: Vector3, row: Array, backs_on_it: bool = false) -> void:
	var ahead := along.normalized()
	var front := ahead.cross(Vector3.UP)
	var yaw := rad_to_deg(atan2(-front.z, front.x))
	var at := from
	for entry: Variant in row:
		if entry is float or entry is int:
			at += ahead * float(entry)
			continue
		var kind: StringName = entry[0] if entry is Array else entry
		var kit := DoggerlandKits.get_kit(kind)
		at += ahead * kit.half_long
		add_house(kind, at + front * (kit.back if backs_on_it else -kit.forward), yaw, entry[1] if entry is Array else 0.0)
		at += ahead * kit.half_long


func add_stall(at: Vector3, yaw: float) -> void:
	plan.stalls.append(_upright(_place(at, yaw)))


func add_prop(kind: StringName, at: Vector3, yaw: float = 0.0) -> void:
	plan.props.append(_place(at, yaw))
	plan.prop_kinds.append(kind)
	if kind == &"lantern_bollard":
		_add_lamp(frame * (at + Vector3.UP * 2.6))


## Somebody hangs about there and looks along +Z of it.
func add_haunt(at: Vector3, yaw: float) -> void:
	plan.haunts.append(_upright(_place(at, yaw)))


## Somebody works there from morning to evening, at what is before them along +Z.
func add_job(at: Vector3, yaw: float) -> void:
	plan.jobs.append(_upright(_place(at, yaw)))


## The mouth of a tunnel: +Z of the place out of the mountain. The gate stands behind it, and
## the ground is open there (GroundOpenings).
func add_portal(title: String, at: Vector3, yaw: float) -> void:
	plan.portals.append(_place(at, yaw))
	plan.portal_titles.append(title)
	_add_gate_block(&"gallery_mouth", frame * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -GATE * 0.5)))


## Inside of the mountain, where one run of the gallery meets the next.
func add_knee(middle: Vector3, ahead: Vector3) -> void:
	_add_gate_block(&"gallery_gate", frame * Transform3D(Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z), Vector3.UP), middle))


## A run of the great gallery (Gallery) from a point on: `ahead` says where to and how steeply, the
## light comes from the left. What is in its bays comes in turn from `kinds`. In the mountain
## the ground over it stays as it is. Returns the frame of it: -Z along the walk.
func add_gallery(from: Vector3, ahead: Vector3, bays: int, kinds: Array[StringName], is_open: bool = false) -> Transform3D:
	const UNDER: float = 0.02
	var was := frame
	var run := was * Transform3D(Basis.looking_at(ahead.normalized(), Vector3.UP), from)
	var long := bays * Gallery.BAY
	frame = run
	_bare[plan.places.size()] = true
	if is_open:
		add_floor(Rect2(-10.8, -long, 19.6, long), 0.0)
	else:
		add_floor(Rect2(-6.9, -long, 14.4, long), 0.0, DeckPlates.Kind.BORE)
	for i in bays:
		add_house(kinds[i % kinds.size()], Vector3(0.0, UNDER, -(i + 0.5) * Gallery.BAY))
	plan.galleries.append(run)
	plan.gallery_bays.append(bays)
	plan.gallery_is_open.append(1 if is_open else 0)
	frame = was
	return run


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


## A board on two posts that says where to go, read from +Z and from behind: one line for each.
func add_sign(text: String, at: Vector3, yaw: float) -> void:
	plan.signs.append(_upright(_place(at, yaw)))
	plan.sign_texts.append(text)


## From wall to wall, high over the heads.
func add_line(from: Vector3, to: Vector3, has_washing: bool) -> void:
	plan.lines.append_array([frame * from, frame * to])
	plan.washing.append(1 if has_washing else 0)


## A way people take through the quarter. Where there is no floor under it it may be paved. A main
## street has a line of its own colour (StreetLines).
func add_way(name: String, title: String, points: PackedVector3Array, half_width: float, is_paved: bool = false,
		line: Color = Color.TRANSPARENT) -> void:
	var way := WayLine.new()
	way.title = title
	way.kind = WayLine.Kind.PATH
	way.points = points
	way.half_width = half_width
	way.lamp_step = INF
	way.is_paved = is_paved
	way.line = Color(0.0, 0.0, 0.0, 0.0) if line == Color.TRANSPARENT else line
	ways[name] = way


# -- What follows from it -------------------------------------------------

func finish() -> void:
	var quarters: Array[QuarterPlan] = [plan]
	GroundGrading.cut(_tree, _others, quarters)
	_ground = GroundHeight.new(_tree)
	StreetBed.lay_out_all(_ground, _others, false)
	for descent in _descents:
		var foot: Vector3 = descent["head"]
		for i in 400:
			foot = descent["head"] + (descent["ahead"] + Vector3.DOWN * STEEPNESS) * i * 0.05
			if foot.y <= _ground.at(Vector2(foot.x, foot.z)):
				break
		_add_flight(foot, descent["head"], descent["width"], DeckPlates.Kind.STEPS)
	for name in ways:
		if ways[name].is_paved:
			ways[name] = _lay_to_the_steps(ways[name])
		_space_out(ways[name])
	for plate in plan.places.size():
		if plan.kinds[plate] != DeckPlates.Kind.PAD and not _bare.has(plate):
			_rail_in(plate)
	print("[QuarterPlanner] %s: %d plates, %d houses, %d doors, %d stalls, %d m of railing" % [
		plan.title, plan.places.size(), plan.houses.size(), plan.doors.size(), plan.stalls.size(), roundi(_get_rails())])


## Metres along a way are only metres when its points lie equally far apart (WayLine).
func _space_out(way: WayLine) -> void:
	const APART: float = 3.0
	var dense := way.duplicate() as WayLine
	var line := PackedVector3Array()
	var long := PackedFloat32Array([0.0])
	var count := way.points.size() * 24
	for i in count + 1:
		line.append(dense.get_point(dense.get_length() * i / count))
		if i > 0:
			long.append(long[-1] + line[i].distance_to(line[i - 1]))
	var points := PackedVector3Array()
	var parts := maxi(roundi(long[-1] / APART), 2)
	var at := 0
	for i in parts + 1:
		var wanted := long[-1] * i / parts
		while at < count - 1 and long[at + 1] < wanted:
			at += 1
		points.append(line[at].lerp(line[at + 1], clampf((wanted - long[at]) / maxf(long[at + 1] - long[at], 1e-6), 0.0, 1.0)))
	way.points = points


## A street that comes over the hill leaves the other one as high as that is there, and climbs or
## falls evenly to the first floor of the quarter.
func _lay_to_the_steps(way: WayLine) -> WayLine:
	const POINTS_APART: float = 8.0
	var at := 0.0
	var foot := Vector3.INF
	while at < way.get_length() and foot == Vector3.INF:
		var here := way.get_point(at)
		for plate in plan.get_near(here):
			if plan.get_room_beside(plate, here) <= 0.0:
				foot = Vector3(here.x, plan.get_height(plate, here), here.z)
		at += 0.0 if foot != Vector3.INF else 0.2
	if at < POINTS_APART or foot == Vector3.INF:
		return way
	var from := way.get_point(0.0)
	from.y = _ground.at(Vector2(from.x, from.z)) - StreetBed.CROWN
	var laid := way.duplicate() as WayLine
	var points := PackedVector3Array()
	var count := roundi(at / POINTS_APART)
	for i in count:
		var point := way.get_point(at * i / count)
		points.append(Vector3(point.x, lerpf(from.y, foot.y, float(i) / count), point.z))
	points.append(foot)
	for point in way.points:
		if way.find(point) > at + 1.0:
			points.append(point)
	laid.points = points
	return laid


func _place(at: Vector3, yaw: float) -> Transform3D:
	return frame * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)


## On a floor that goes downhill people and what they use stand upright.
func _upright(place: Transform3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(place.basis.z.x, place.basis.z.z)), place.origin)


func _add_gate_block(kit: StringName, place: Transform3D) -> void:
	plan.houses.append(place)
	plan.kits.append(kit)
	_bare[plan.places.size()] = true
	_add_plate(DeckPlates.Kind.BORE, place, Vector2(17.0, GATE))


func _add_plate(kind: DeckPlates.Kind, place: Transform3D, size: Vector2) -> void:
	plan.add(kind, place, size)


func _add_flight(foot: Vector3, head: Vector3, width: float, kind: DeckPlates.Kind) -> void:
	var climb := (head - foot).normalized()
	var across := Vector3.UP.cross(climb).normalized()
	_add_plate(kind, Transform3D(Basis(across, climb.cross(across), climb), (foot + head) * 0.5),
			Vector2(width, foot.distance_to(head)))


## What the kit has, in the terms of the quarter.
func _open(kit: DoggerlandKits.Kit, house: Transform3D, is_sunk: bool) -> void:
	var out := Basis(Vector3.UP, kit.front)
	if not is_sunk:
		for door in kit.doors:
			plan.doors.append(_upright(house * Transform3D(out, door)))
	if kit.counter != Vector3.INF:
		if kit.is_in_a_wall:
			plan.walled_stalls.append(plan.stalls.size())
		plan.stalls.append(_upright(house * Transform3D(out, kit.counter)))
	for job in kit.jobs:
		plan.jobs.append(_upright(house * job))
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

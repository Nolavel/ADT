# =============================================================================
# way_checker.gd — WayChecker: does anything stand where people walk or hovers fly?
#
# Fills every way, every bridge, every track of the metro and every lane of an airway, the
# ways down to the docks included, with boxes that have to stay empty, and the tubes as well.
# Then it looks at every triangle drawn in the finished world and asks the physics as well,
# whichever system put it there. Solid things alone do not do: an arch or a sign may be
# nothing but a mesh.
#
# It follows every flight on the arteries from tower to tower. And of the decks themselves:
# is each of them joined to the others, and does no railing stand across a passage. In a
# quarter one gets to every yard and every roof, and whoever is meant to stand somewhere has
# a floor there.
#
# RUN IT AFTER MOVING A WAY, A STATION, A COLUMN OR A TOWER:
#   godot --script res://tools/way_planner/check_ways_cli.gd
# =============================================================================
extends RefCounted
class_name WayChecker

## From over a low step to over one's head, metres above a floor.
const LOWEST: float = 0.3
const HIGHEST: float = 2.6
const WALK_STEP: float = 6.0
## Half of what a hover takes in its lane, and how far below and above it.
const LANE_HALF: float = 2.6
const LANE_BELOW: float = 1.3
const LANE_ABOVE: float = 4.4
const LANE_STEP: float = 12.0
const BUS: Vector3 = Vector3(3.0, 3.6, 10.8)
const CELL: float = 40.0
## Who belongs there.
const AT_HOME: Array[String] = ["WaySystem", "AirTraffic", "CrowdSystem"]

var _world: Node3D
## What has to be empty: { place, half, what, is_ground }. `of` is the system whose own
## things may be there.
var _boxes: Array[Dictionary] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## Points of the tubes: no hover may come near one.
var _flown := PackedVector3Array()


func _init(world: Node3D) -> void:
	_world = world
	_fill_ways()
	_fill_stalls()
	_fill_airways()
	_fill_tracks()


## What is wrong, by what it is about, and where.
func look() -> Dictionary[String, Vector3]:
	var found: Dictionary[String, Vector3] = {}
	for node in _world.find_children("*", "GeometryInstance3D", true, false):
		if not _is_at_home(node) and not node.is_in_group(StreetView.STAND_IN):
			_look_at(node as GeometryInstance3D, found)
	_ask_physics(found)
	_look_at_berths(found)
	_follow_flights(found)
	for level in WayMap.levels.size():
		_look_at_decks(level, found)
	for quarter in WayMap.quarters:
		_look_at_quarter(quarter, found)
		_look_at_walls(quarter, found)
		_look_behind_counters(quarter, found)
	return found


func get_count() -> int:
	return _boxes.size()


## What has to be empty, for whoever plans something large.
func get_boxes() -> Array[Dictionary]:
	return _boxes


## Does something that has to be empty reach that close to a point? For whoever plans.
func is_wanted_empty(point: Vector3, room: float) -> bool:
	for i in _cells.get(Vector2i(floori(point.x / CELL), floori(point.z / CELL)), PackedInt32Array()):
		var out := (_boxes[i].into * point as Vector3).abs() - _boxes[i].half as Vector3
		if Vector3(maxf(out.x, 0.0), maxf(out.y, 0.0), maxf(out.z, 0.0)).length() < room:
			return true
	return false


# -- What has to be empty -------------------------------------------------

## Inside the glass. Not for whoever plans where that goes.
func fill_tubes() -> void:
	const LONG: float = 2.0
	const HALF: float = 0.86
	var plan := TubeSystem.plan
	var bore := (_world.find_children("*", "HoverMetroSystem", true, false)[0] as HoverMetroSystem).get_tubes_bore()
	var under := bore[0].origin - bore[1].origin
	for i in plan.pieces.size():
		var way := TubeWay.new(plan, i)
		## At a bell it comes down to where people stand.
		var from := 3.5 if plan.ways_in.has(i) else 0.0
		for k in floori((way.length - from) / LONG):
			var place := way.get_place(from + (k + 0.5) * LONG)
			_add_box(place, Vector3(HALF, HALF, LONG * 0.5), "a tube, piece %d" % i, false)
			_boxes[-1]["of"] = "TubeSystem"
			var part := (place.origin - bore[1].origin).dot(under) / under.length_squared()
			if part > -0.01 and part < 1.01 and place.origin.distance_to(bore[1].origin + under * part) < 3.0:
				_boxes[-1]["mask"] = CollisionLayers.WALL
			_flown.append(place.origin)


func _fill_ways() -> void:
	var up := (LOWEST + HIGHEST) * 0.5
	var half_height := (HIGHEST - LOWEST) * 0.5
	for way in WayMap.WAYS:
		var count := ceili(way.get_length() / WALK_STEP)
		var long := way.get_length() / count
		for i in count:
			_add_box(way.place((i + 0.5) * long, 0.0, up), Vector3(way.half_width - 0.1, half_height, long * 0.5 - 0.05),
					way.title, way.kind == WayLine.Kind.PATH)
	for quarter in WayMap.quarters:
		_fill_quarter(quarter)
	for plates in WayMap.levels:
		for i in plates.places.size():
			if plates.kinds[i] != DeckPlates.Kind.BRIDGE and plates.kinds[i] != DeckPlates.Kind.APRON:
				continue
			_add_box(plates.places[i].translated_local(Vector3.UP * up),
					Vector3(plates.sizes[i].x * 0.5 - 0.3, half_height, plates.sizes[i].y * 0.5 - 0.3), "plate %d" % i, false)


## Every flight and every bridge from end to end, the doorsteps, and the air over a pad.
func _fill_quarter(quarter: QuarterPlan) -> void:
	const OVER_A_PAD: float = 14.0
	var up := (LOWEST + HIGHEST) * 0.5
	var half_height := (HIGHEST - LOWEST) * 0.5
	for i in quarter.places.size():
		var half := quarter.sizes[i] * 0.5
		match quarter.kinds[i]:
			DeckPlates.Kind.STEPS, DeckPlates.Kind.BRIDGE:
				_add_box(quarter.places[i].translated_local(Vector3.UP * up),
						Vector3(half.x - 0.3, half_height, half.y - 0.3), "%s, flight %d" % [quarter.title, i], false)
			DeckPlates.Kind.PAD:
				_add_box(quarter.places[i].translated_local(Vector3.UP * (OVER_A_PAD * 0.5 + 2.2)),
						Vector3(half.x, OVER_A_PAD * 0.5, half.y), "%s, over pad %d" % [quarter.title, i], false)
	for i in quarter.doors.size():
		_add_box(quarter.doors[i] * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 1.0)), Vector3(0.45, 0.9, 0.7),
				"%s, door %d" % [quarter.title, i], false)


## Room to stand before a counter and to eat beside it.
func _fill_stalls() -> void:
	for quarter in WayMap.quarters:
		for i in quarter.stalls.size():
			## Under an arcade the columns stand two metres before it.
			if quarter.counters.has(i):
				_add_box(quarter.stalls[i] * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.17, 1.3)), Vector3(1.3, 0.83, 0.48),
						"%s, counter %d" % [quarter.title, i], false)
				continue
			_add_box(quarter.stalls[i] * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 1.45)), Vector3(1.6, 0.95, 0.7),
					"%s, stall %d" % [quarter.title, i], false)
	for plates in WayMap.levels:
		for place in plates.stalls:
			_add_box(place * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.75)),
					Vector3(4.0, 0.95, 1.5), "a stall", WorldSystems.find_deck_level(place.origin.y) < 0)


func _fill_airways() -> void:
	for airway in WayMap.AIRWAYS:
		for way in airway.lanes:
			var lane := AirLane.new(airway, way)
			var count := ceili(lane.length / LANE_STEP)
			for i in count:
				_add_box(lane.place((i + 0.5) * LANE_STEP, 0.0, (LANE_ABOVE - LANE_BELOW) * 0.5),
						Vector3(LANE_HALF, (LANE_ABOVE + LANE_BELOW) * 0.5, LANE_STEP * 0.5), airway.title, false)
			if airway.buses > 0:
				_follow_a_bus(lane)


## Where the trains fly: through hoops, along platforms, between towers. In the tunnel
## the hill is round them.
func _fill_tracks() -> void:
	const LONG: float = 4.0
	const HALF: Vector3 = Vector3(2.25, 1.9, 1.95)
	for metro: HoverMetroSystem in _world.find_children("*", "HoverMetroSystem", true, false):
		for run in metro.get_runs():
			for i in int(run.get_length() / LONG):
				_add_box(run.place((i + 0.5) * LONG).translated_local(Vector3.UP * 1.15), HALF, "a track of the metro", false)
				_boxes[-1]["mask"] = CollisionLayers.WALL


## Once round with a bus, for the ways down to the docks and up again.
func _follow_a_bus(lane: AirLane) -> void:
	const TICK: float = 0.05
	var bus := BusFlyer.new()
	bus.length = HoverBus.LENGTH
	bus.wanted_speed = 16.0
	for i in lane.airway.dock_at.size():
		if lane.airway.dock_lanes[i] == lane.way:
			bus.stops.append({
				"at": lane.get_at(lane.airway.dock_at[i]), "shift": lane.airway.dock_shift[i], "drop": lane.airway.dock_drop[i],
			})
	bus.stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	lane.add(bus)
	bus.start(0.0)
	var served := 0
	var was := bus.phase
	var last := Vector3.INF
	while served <= bus.stops.size():
		bus.tick(TICK, null)
		if bus.phase == BusFlyer.Phase.OPENING and was != bus.phase:
			served += 1
		was = bus.phase
		var place := bus.place()
		if (absf(bus.drop) > 0.4 or absf(bus.shift) > 0.4) and not place.origin.distance_to(last) < 1.6:
			last = place.origin
			## Its side is next to the dock, its floor next to that of the dock.
			_add_box(place.translated_local(Vector3(0.0, 1.35, 0.0)), Vector3(BUS.x * 0.5 - 0.05, BUS.y * 0.5, BUS.z * 0.5),
					"%s, way to a dock" % lane.airway.title, false)


func _add_box(place: Transform3D, half: Vector3, what: String, is_ground: bool) -> void:
	var index := _boxes.size()
	_boxes.append({"place": place, "into": place.affine_inverse(), "half": half, "what": what, "is_ground": is_ground})
	var reach := Vector2(half.x, half.z).length()
	_for_cells(place.origin.x - reach, place.origin.z - reach, place.origin.x + reach, place.origin.z + reach,
			func(cell: Vector2i) -> void:
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
				_cells[cell].append(index))


func _for_cells(from_x: float, from_z: float, to_x: float, to_z: float, what: Callable) -> void:
	for x in range(floori(from_x / CELL), floori(to_x / CELL) + 1):
		for z in range(floori(from_z / CELL), floori(to_z / CELL) + 1):
			what.call(Vector2i(x, z))


# -- What one sees --------------------------------------------------------

func _is_at_home(node: Node) -> bool:
	while node != _world:
		## What stands on a horseshoe is not the deck itself.
		if String(node.name) == "Horseshoes":
			return false
		if node is CharacterBody3D or node is MetroCar or String(node.name) in AT_HOME or String(node.name).ends_with("_Trains"):
			return true
		node = node.get_parent()
	return false


func _look_at(drawn: GeometryInstance3D, found: Dictionary[String, Vector3]) -> void:
	var mesh: Mesh = null
	var places: Array[Transform3D] = [drawn.global_transform]
	if drawn is MeshInstance3D:
		mesh = (drawn as MeshInstance3D).mesh
	elif drawn is MultiMeshInstance3D and (drawn as MultiMeshInstance3D).multimesh != null:
		var many := (drawn as MultiMeshInstance3D).multimesh
		mesh = many.mesh
		places.clear()
		for i in many.instance_count:
			places.append(drawn.global_transform * many.get_instance_transform(i))
	if mesh == null:
		return
	var faces := PackedVector3Array()
	for place in places:
		var bounds := place * mesh.get_aabb()
		if bounds.size.x > 1500.0:
			## The sea.
			continue
		for index in _get_boxes_in(bounds):
			if faces.is_empty():
				faces = mesh.get_faces()
			var box := _boxes[index]
			## Where the rim rises over the rails there is a tunnel, and what hangs in it
			## of the ground is not drawn (HoverMetroSystem).
			if drawn.get_parent() is GroundPicture and box.has("mask") or _is_part_of(drawn, box):
				continue
			## Steps go down into a bath, and one wades.
			if drawn.get_parent() is StreetView and String(drawn.name).contains("_water"):
				continue
			if _is_in(faces, (box["place"] as Transform3D).affine_inverse() * place, box["half"]):
				found["%s, in %s" % [_world.get_path_to(drawn), box["what"]]] = (box["place"] as Transform3D).origin
				## A stretch of street is one thing from end to end: whatever else it is in has to be said as well.
				if not drawn.get_parent() is StreetView:
					break


## The walls of a stretch of street are laid by the same hand as its floors, and yet they may stand in a way.
func _look_at_walls(quarter: QuarterPlan, found: Dictionary[String, Vector3]) -> void:
	for i in quarter.walls.size():
		var mesh := BoxMesh.new()
		mesh.size = quarter.wall_sizes[i]
		var faces := mesh.get_faces()
		var bounds := quarter.walls[i] * mesh.get_aabb()
		for box in _boxes:
			var place: Transform3D = box["place"]
			var half: Vector3 = box["half"]
			if (place * AABB(-half, half * 2.0)).intersects(bounds) and _is_in(faces, place.affine_inverse() * quarter.walls[i], half):
				found["wall %d of %s, in %s" % [i, quarter.title, box["what"]]] = place.origin


func _is_part_of(node: Node, box: Dictionary) -> bool:
	while box.has("of") and node != _world:
		if String(node.name) == box["of"]:
			return true
		node = node.get_parent()
	return false


## Boxes that may touch an upright one.
func _get_boxes_in(bounds: AABB) -> Array:
	var near: Dictionary[int, bool] = {}
	_for_cells(bounds.position.x, bounds.position.z, bounds.end.x, bounds.end.z, func(cell: Vector2i) -> void:
			for index in _cells.get(cell, PackedInt32Array()):
				if near.has(index) or _boxes[index]["is_ground"]:
					continue
				var place: Transform3D = _boxes[index]["place"]
				var half: Vector3 = _boxes[index]["half"]
				if (place * AABB(-half, half * 2.0)).intersects(bounds):
					near[index] = true)
	return near.keys()


func _is_in(faces: PackedVector3Array, into: Transform3D, half: Vector3) -> bool:
	for i in range(0, faces.size(), 3):
		if _is_cut(into * faces[i], into * faces[i + 1], into * faces[i + 2], half):
			return true
	return false


## Whether a triangle reaches into a box round the origin: no axis tells them apart
## (Akenine-Möller 2001).
static func _is_cut(a: Vector3, b: Vector3, c: Vector3, half: Vector3) -> bool:
	for i in 3:
		if minf(a[i], minf(b[i], c[i])) > half[i] or maxf(a[i], maxf(b[i], c[i])) < -half[i]:
			return false
	var normal := (b - a).cross(c - a)
	if absf(normal.dot(a)) > half.dot(normal.abs()):
		return false
	for edge: Vector3 in [b - a, c - b, a - c]:
		for side: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			var axis := side.cross(edge)
			var reach := half.dot(axis.abs())
			var on := Vector3(a.dot(axis), b.dot(axis), c.dot(axis))
			if on[on.min_axis_index()] > reach or on[on.max_axis_index()] < -reach:
				return false
	return true


# -- What one bumps into --------------------------------------------------

func _ask_physics(found: Dictionary[String, Vector3]) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	query.shape = shape
	for box in _boxes:
		shape.size = (box["half"] as Vector3) * 2.0
		query.transform = box["place"]
		query.collision_mask = box.get("mask", CollisionLayers.WALL if box["is_ground"] else CollisionLayers.WALL | CollisionLayers.FLOOR)
		for hit in _world.get_world_3d().direct_space_state.intersect_shape(query, 16):
			var body := hit["collider"] as Node
			if not _is_at_home(body) and not _is_part_of(body, box):
				found["%s, in %s" % [_world.get_path_to(body), box["what"]]] = query.transform.origin


## Every flight on the arteries, but for the seconds in which it leaves its tower and
## goes into the other.
func _follow_flights(found: Dictionary[String, Vector3]) -> void:
	const AT_HOME_FOR: float = 5.5
	const STEP: float = 0.25
	var network := ArteryTraffic.NETWORK
	var space := _world.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
	var tubes := {}
	for point in _flown:
		var cell := Vector3i((point / CELL).floor())
		if not tubes.has(cell):
			tubes[cell] = PackedVector3Array()
		(tubes[cell] as PackedVector3Array).append(point)
	## Signs and rooms on the walls are no bodies.
	var hung := {}
	for signs: NeonSigns in _world.find_children("*", "NeonSigns", true, false):
		for bounds in signs.get_bounds():
			_for_cells(bounds.position.x, bounds.position.z, bounds.end.x, bounds.end.z, func(cell: Vector2i) -> void:
					if not hung.has(cell):
						hung[cell] = []
					(hung[cell] as Array).append(bounds.grow(ball.radius)))
	for flight in network.flights.size():
		var since := AT_HOME_FOR
		var at := network.get_point(flight, since)
		while since < network.lengths[flight] - 1 - AT_HOME_FOR:
			since += STEP
			var next := network.get_point(flight, since)
			for point: Vector3 in tubes.get(Vector3i((next / CELL).floor()), PackedVector3Array()):
				if point.distance_to(next) < ball.radius + TubeBuilder.RADIUS:
					found["a tube, on flight %d" % flight] = next
			for bounds: AABB in hung.get(Vector2i(floori(next.x / CELL), floori(next.z / CELL)), []):
				if bounds.has_point(next):
					found["something on a wall, on flight %d" % flight] = next
			query.transform = Transform3D(Basis.IDENTITY, at)
			query.motion = next - at
			if space.cast_motion(query)[0] < 1.0:
				query.motion = Vector3.ZERO
				query.transform.origin = next
				for hit in space.intersect_shape(query, 4):
					var body := hit["collider"] as Node
					if not body.get_parent() is ArteryTraffic and not body.get_parent() is AirTraffic:
						found["%s, on flight %d" % [_world.get_path_to(body), flight]] = next
			at = next


# -- The decks ------------------------------------------------------------

func _look_at_decks(level: int, found: Dictionary[String, Vector3]) -> void:
	var plates := WayMap.levels[level]
	var reached: Dictionary[int, bool] = {}
	var next: Array[int] = []
	## From the ways, and from there on over every plate that lies on one already reached.
	for i in plates.places.size():
		for way in WayMap.WAYS:
			if _is_deck_of(way, level) and not reached.has(i) and _touches_way(plates, i, way):
				reached[i] = true
				next.append(i)
	while not next.is_empty():
		var plate: int = next.pop_back()
		for other in plates.get_near(plates.places[plate].origin) + _get_neighbours(plates, plate):
			if not reached.has(other) and (_touch(plates, plate, other) or _touch(plates, other, plate)):
				reached[other] = true
				next.append(other)
	for i in plates.places.size():
		if not reached.has(i):
			found["no way to plate %d on level %d" % [i, level]] = plates.places[i].origin
	for i in range(0, plates.rails.size(), 2):
		var from := plates.rails[i]
		var to := plates.rails[i + 1]
		var out := (to - from).normalized().cross(Vector3.UP) * 0.5
		## Its ends may stick out half a metre: that is how finely they are cut.
		for k in range(1, int(from.distance_to(to) / 0.5) - 1):
			var at := from.move_toward(to, (k + 0.5) * 0.5)
			if _is_floor(level, at + out) and _is_floor(level, at - out):
				found["a railing across a passage"] = at
	for door in plates.doors:
		if WorldSystems.find_deck_level(door.origin.y) == level and not _is_floor(level, door * Vector3(0.0, 0.0, 1.3)):
			found["a door over nothing"] = door.origin


## All over a plate and a hand beyond its edges.
func _get_edge_points(plates: DeckPlates, plate: int) -> PackedVector3Array:
	var half := plates.sizes[plate] * 0.5 + Vector2.ONE * 0.12
	var points := PackedVector3Array()
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			points.append(plates.places[plate] * Vector3(x * half.x, 0.0, z * half.y))
	return points


func _get_neighbours(plates: DeckPlates, plate: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for point in _get_edge_points(plates, plate):
		found.append_array(plates.get_near(point))
	return found


func _touch(plates: DeckPlates, plate: int, other: int) -> bool:
	return Array(_get_edge_points(plates, plate)).any(func(point: Vector3) -> bool:
			return plates.get_room_beside(other, point) < 0.0)


func _touches_way(plates: DeckPlates, plate: int, way: WayLine) -> bool:
	if WayMap.get_room_beside(way, plates.places[plate].origin) > plates.sizes[plate].length():
		return false
	return Array(_get_edge_points(plates, plate)).any(func(point: Vector3) -> bool:
			return WayMap.get_room_beside(way, point) < 0.0)


## A bus at its dock stands in no railing.
func _look_at_berths(found: Dictionary[String, Vector3]) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(HoverBus.HALF_WIDTH * 2.0, 2.2, HoverBus.LENGTH)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
	for airway in WayMap.AIRWAYS:
		for i in airway.dock_at.size():
			query.transform = airway.place_berth(i) * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.35, 0.0))
			for hit in _world.get_world_3d().direct_space_state.intersect_shape(query, 4):
				found["%s, in a bus at %s" % [_world.get_path_to(hit["collider"]), airway.dock_titles[i]]] = query.transform.origin


func _is_deck_of(way: WayLine, level: int) -> bool:
	return way.kind == WayLine.Kind.DECK and WorldSystems.find_deck_level(way.points[0].y) == level


func _is_floor(level: int, point: Vector3) -> bool:
	var plates := WayMap.levels[level]
	for plate in plates.get_near(point):
		if plates.get_room_beside(plate, point) < -0.1:
			return true
	return WayMap.WAYS.any(func(way: WayLine) -> bool:
			return _is_deck_of(way, level) and WayMap.get_room_beside(way, point) < -0.1)


# -- The quarters ---------------------------------------------------------

func _look_at_quarter(quarter: QuarterPlan, found: Dictionary[String, Vector3]) -> void:
	var leads_to := _join_floors(quarter)
	for plate in quarter.places.size():
		if quarter.kinds[plate] != DeckPlates.Kind.PAD and leads_to[plate] != leads_to[0] and not _is_a_kitchen(quarter, plate):
			found["%s: nothing leads to floor %d" % [quarter.title, plate]] = quarter.places[plate].origin
	var stand: Dictionary[String, Array] = {
		"a door": quarter.doors, "a stall": quarter.stalls, "a haunt": quarter.haunts, "a job": quarter.jobs, "a lift": quarter.hoists,
	}
	for what in stand:
		for place: Transform3D in stand[what]:
			## A door is in the wall: one stands before it.
			var at := place * Vector3(0.0, 0.1, 1.0 if what == "a door" else 0.0)
			var height := quarter.get_floor(at)
			if is_nan(height) or absf(height - place.origin.y) > 0.3:
				found["%s: no floor under %s" % [quarter.title, what]] = place.origin
	for i in quarter.props.size():
		if quarter.prop_kinds[i] == "plaza_bench" and _is_railed_in(quarter, quarter.props[i]):
			found["%s: no room to get up from a bench" % quarter.title] = quarter.props[i].origin
	for i in range(0, quarter.rails.size(), 2):
		var middle := quarter.rails[i].lerp(quarter.rails[i + 1], 0.5)
		for plate in quarter.get_near(middle):
			var inside := quarter.places[plate].affine_inverse() * middle
			var half := quarter.sizes[plate] * 0.5
			if quarter.kinds[plate] != DeckPlates.Kind.PAD and absf(inside.y) < 0.3 \
					and absf(inside.x) < half.x - 0.5 and absf(inside.z) < half.y - 0.5:
				found["%s: a railing across floor %d" % [quarter.title, plate]] = middle


## Whoever sells at a counter in a wall has a room behind it that nobody gets into or out of.
func _is_a_kitchen(quarter: QuarterPlan, plate: int) -> bool:
	const LARGEST: float = 8.0
	var size := quarter.sizes[plate]
	return size.x * size.y < LARGEST and Array(quarter.counters).any(func(stall: int) -> bool:
			var cook := quarter.places[plate].affine_inverse() * (quarter.stalls[stall] * Stall.COOK_AT_IN_A_WALL)
			return absf(cook.x) < size.x * 0.5 and absf(cook.z) < size.y * 0.5 and absf(cook.y) < QuarterPlan.REACH_UP)


## In a wall a body is pushed out of it, and then nobody minds the counter.
func _look_behind_counters(quarter: QuarterPlan, found: Dictionary[String, Vector3]) -> void:
	const BODY: float = 0.39
	const KNEE: float = 0.3
	const HEAD: float = 1.75
	for stall in quarter.counters:
		var cook := quarter.stalls[stall] * Stall.COOK_AT_IN_A_WALL
		cook.y = quarter.get_floor(cook)
		for i in quarter.walls.size():
			var half := quarter.wall_sizes[i] * 0.5
			var inside := quarter.walls[i].affine_inverse() * cook
			var beside := Vector2(maxf(absf(inside.x) - half.x, 0.0), maxf(absf(inside.z) - half.z, 0.0)).length()
			if beside < BODY and inside.y + HEAD > -half.y and inside.y + KNEE < half.y:
				found["%s, counter %d: a wall where somebody sells" % [quarter.title, stall]] = cook


## A bench looks along +Z, and before it one needs room to walk to the seat.
func _is_railed_in(quarter: QuarterPlan, bench: Transform3D) -> bool:
	const ROOM: float = 1.35
	for x: float in [-1.2, 0.0, 1.2]:
		var from := bench * Vector3(x, 0.5, 0.0)
		var to := bench * Vector3(x, 0.5, ROOM)
		for i in range(0, quarter.rails.size(), 2):
			if absf(quarter.rails[i].y - bench.origin.y) < 0.5 and Geometry2D.segment_intersects_segment(
					Vector2(from.x, from.z), Vector2(to.x, to.z), Vector2(quarter.rails[i].x, quarter.rails[i].z),
					Vector2(quarter.rails[i + 1].x, quarter.rails[i + 1].z)) != null:
				return true
	return false


## For every floor the first one that one gets to from it.
func _join_floors(quarter: QuarterPlan) -> PackedInt32Array:
	const STEP: float = 1.0
	const NEAR: float = 0.3
	var joined := PackedInt32Array(range(quarter.places.size()))
	var join := func(a: int, b: int) -> void:
		var from := joined[a]
		var to := joined[b]
		for i in joined.size():
			if joined[i] == maxi(from, to):
				joined[i] = mini(from, to)
	for plate in quarter.places.size():
		if quarter.kinds[plate] == DeckPlates.Kind.PAD:
			continue
		var half := quarter.sizes[plate] * 0.5
		for x in ceili(half.x * 2.0 / STEP) + 1:
			for z in ceili(half.y * 2.0 / STEP) + 1:
				var at := quarter.places[plate] * Vector3(minf(x * STEP - half.x, half.x), 0.0, minf(z * STEP - half.y, half.y))
				for other in quarter.get_near(at):
					if other > plate and quarter.kinds[other] != DeckPlates.Kind.PAD and quarter.get_room_beside(other, at) < NEAR \
							and absf(quarter.get_height(other, at) - at.y) < QuarterPlanner.LEVEL_WITH:
						join.call(plate, other)
	for i in quarter.hoists.size():
		var ends: Array[int] = []
		for level in 2:
			var before := quarter.hoists[i] * Vector3(0.0, quarter.rises[i] * level, -Lift.HALF - 0.6)
			for plate in quarter.get_near(before):
				if quarter.kinds[plate] != DeckPlates.Kind.PAD and quarter.get_room_beside(plate, before) < 0.1 \
						and absf(quarter.get_height(plate, before) - before.y) < 0.2:
					ends.append(plate)
					break
		if ends.size() == 2:
			join.call(ends[0], ends[1])
	## Where flights come down to the ground, one walks over that from one to the next.
	var on_the_ground := -1
	for plate in quarter.places.size():
		if quarter.ends_on_the_ground(plate):
			if on_the_ground >= 0:
				join.call(on_the_ground, plate)
			on_the_ground = plate
	return joined

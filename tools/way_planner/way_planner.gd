# =============================================================================
# way_planner.gd — WayPlanner: works out where people walk and hovers fly, and writes
# it to data/ways/.
#
# RUN IT AGAIN WHEN THE CITY HAS BEEN GENERATED ANEW, OR A STATION HAS MOVED:
#   godot --headless --script res://tools/way_planner/plan_ways_cli.gd
#
# In the caldera a path goes round Maruyama between the second and the third ring of
# towers, over the ground as it is. Its radius is chosen for every two degrees by
# dynamic programming: off the walls, across gentle slopes, without zigzags. Then the
# line is smoothed and pushed off the walls it got too close to. The airways of the
# caldera follow it higher up, and beside it docks lie where a bus can glide down.
# Everything over the ice is up to DeckPlanner.
# =============================================================================
extends RefCounted
class_name WayPlanner

const OUTPUT: String = "res://data/ways/%s.%s"

const ANGLES: int = 360
const COARSE: int = 2
const RADIUS_FROM: float = 320.0
const RADIUS_TO: float = 422.0
const RADIUS_STEP: float = 3.0
const RADIUS_WANTED: float = 365.0
## From the middle of the road to a wall.
const LEAST_ROOM: float = 12.0
const ROOM: float = 20.0
const POINT_STEP: float = 6.0
## Over the hill and over the first station of the metro, whose roof ends at 126.
const B1_HEIGHT: float = 137.0
const CARS_HEIGHT: float = 147.0
const DOCK_LEVELNESS: float = 2.0
## High enough for what the bus has under its floor.
const DOCK_OVER_GROUND: float = 0.75
## Farther than this from the path no door of a tower leads to it.
const DOOR_REACH: float = 46.0

## Names of the stops by the angle they are nearest to, degrees from +X to +Z.
const STOPS: Dictionary[int, String] = {
	312: "METRO CALDERA", 0: "EAST FOOT", 52: "SUMP HILL", 100: "SOUTH FOOT",
	152: "DRY DOCK", 205: "WEST FOOT", 262: "NORTH FOOT",
}

## Bottom of the feeder lane (world/doggerland/feeder_lane.gd) and the metro's
## stairs, which the way down to the ring passes.
const LANE_FOOT: Vector3 = Vector3(227.8, 123.25, -155.6)
const SQUARE_AT: float = 30.0
const SQUARE_LENGTH: float = 12.0

var _summit: Vector2
var _walls: Array[PackedVector2Array] = []
var _b1: Airway = null
var _ground: GroundHeight


func _init(ground: GroundHeight, towers: Array[Dictionary]) -> void:
	_ground = ground
	_summit = Vector2(towers[0]["position"].x, towers[0]["position"].z)
	for tower in towers:
		var middle := Vector2(tower["position"].x, tower["position"].z)
		if middle.distance_to(_summit) > 540.0:
			continue
		var half: Vector2 = tower["footprint"] * 0.5
		_walls.append(PackedVector2Array([
			middle - half, middle + Vector2(half.x, -half.y), middle + half, middle + Vector2(-half.x, half.y),
		]))


func plan(tree: SceneTree, towers: Array[Dictionary], with_arteries: bool = true) -> void:
	var path := _plan_ring()
	_save(path, "caldera_path")
	StreetBed.lay_out_all(_ground, [path] as Array[WayLine], false)
	_save(_plan_metro_walk(path), "metro_walk")
	_plan_caldera_airways(path)
	## Where the stations are does not depend on anything planned here.
	var metro := HoverMetroSystem.new()
	tree.root.add_child(metro)
	var layout := CityLayout.new()
	var arteries := ArteryPlanner.new(_ground, towers, layout)
	var low := DeckPlanner.new(towers, layout)
	low.plan_doggerland(metro.get_stations())
	_add_doors(path, low.plates)
	_add_stalls(path, low.plates)
	var middle := DeckPlanner.new(towers, layout, WorldSystems.MANIFOLD_LEVEL, arteries)
	middle.plan_manifold(metro.get_stations())
	var high := DeckPlanner.new(towers, layout, WorldSystems.GLARE_LEVEL, arteries)
	high.plan_glare()
	for decks: DeckPlanner in [low, middle, high]:
		for name in decks.ways:
			_save(decks.ways[name], name)
		for name in decks.airways:
			_save(decks.airways[name], name)
	_save(low.plates, "plates")
	_save(middle.plates, "plates_manifold")
	_save(high.plates, "plates_glare")
	metro.queue_free()
	if not with_arteries:
		return
	arteries.plan([middle, high] as Array[DeckPlanner])
	_save(arteries.portals, "portals")
	_save(arteries.network, "arteries", "res")


## The quarters on the slopes, after everything they have to keep clear of.
func plan_quarters(tree: SceneTree) -> void:
	var before: Array[WayLine] = [load(OUTPUT % ["metro_walk", "tres"]), load(OUTPUT % ["caldera_path", "tres"])]
	for table: Array in [
		[LowerDoggerlandTable.TITLE, LowerDoggerlandTable.FILE, LowerDoggerlandTable.fill],
		[WestShoreTable.TITLE, WestShoreTable.FILE, WestShoreTable.fill],
		[NarrowsTable.TITLE, NarrowsTable.FILE, NarrowsTable.fill],
		[GreatGalleryTable.TITLES[0], GreatGalleryTable.FILES[0], GreatGalleryTable.fill_west],
		[GreatGalleryTable.TITLES[1], GreatGalleryTable.FILES[1], GreatGalleryTable.fill_middle],
		[GreatGalleryTable.TITLES[2], GreatGalleryTable.FILES[2], GreatGalleryTable.fill_east],
		[ColdStairsTable.TITLE, ColdStairsTable.FILE, ColdStairsTable.fill],
	]:
		var quarter := QuarterPlanner.new(tree, table[0], before)
		(table[2] as Callable).call(quarter)
		quarter.finish()
		for name in quarter.ways:
			_save(quarter.ways[name], name)
		_save(quarter.plan, table[1])


## Into the towers of the caldera beside the path, where the ground is level enough at
## the foot of a wall.
func _add_doors(path: WayLine, plates: DeckPlates) -> void:
	var count := 0
	for wall in _walls:
		var best := Transform3D.IDENTITY
		var nearest := DOOR_REACH
		for i in 4:
			var on_wall := (wall[i] + wall[(i + 1) % 4]) * 0.5
			var out := (on_wall - (wall[0] + wall[2]) * 0.5).normalized()
			var low := INF
			var high := -INF
			for aside: float in [-1.5, 0.0, 1.5]:
				for ahead: float in [0.2, 1.6]:
					var height := _ground.at(on_wall + out * ahead + out.orthogonal() * aside)
					low = minf(low, height)
					high = maxf(high, height)
			var near := path.get_point(path.find(Vector3(on_wall.x, 0.0, on_wall.y)))
			var way := Vector2(near.x, near.z) - on_wall
			if high - low < 1.3 and way.dot(out) > 0.0 and way.length() < nearest \
					and absf(near.y - high) < way.length() * 0.45:
				nearest = way.length()
				best = Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(on_wall.x, high, on_wall.y))
		if nearest < DOOR_REACH:
			plates.doors.append(best)
			count += 1
	print("[WayPlanner] %d doors beside the path" % count)


## In bays beside the path, where that is level enough to eat on and neither a wall nor a drop is
## too high behind them, first near the docks.
func _add_stalls(path: WayLine, plates: DeckPlates) -> void:
	const APART: float = 150.0
	const LEVEL_WITHIN: float = 0.2
	const MOST_BEHIND: float = 1.9
	const HALF: float = 4.5
	var lamps := WaySystem.get_lamp_places(path)
	var found: Array[Array] = []
	for i in int(path.get_length() / 3.0):
		var level := path.get_point(i * 3.0).y
		if maxf(absf(path.get_point(i * 3.0 - HALF).y - level), absf(path.get_point(i * 3.0 + HALF).y - level)) > LEVEL_WITHIN:
			continue
		for side: float in [-1.0, 1.0]:
			var place := path.place(i * 3.0, side * (path.half_width + Stall.FRONT + 1.1))
			place.basis = Basis(Vector3.UP, place.basis.get_euler().y - side * PI * 0.5)
			place.origin.y = level + StreetBed.KERB_HIGH
			var behind := 0.0
			for x: float in [-HALF, 0.0, HALF]:
				var at := place * Vector3(x, 0.0, -Stall.BACK - 0.5)
				behind = maxf(behind, absf(_ground.get_surface(Vector2(at.x, at.z)) - level))
			if behind > MOST_BEHIND or not _is_far_from_walls(place) or WayMap.get_room_to_quarters(place.origin) < 7.0 \
					or lamps.any(func(lamp: Transform3D) -> bool: return lamp.origin.distance_to(place.origin) < HALF + 1.0) \
					or WayMap.WAYS.any(func(other: WayLine) -> bool: return other.kind != WayLine.Kind.DECK and not other.is_ring \
							and WayMap.get_room_beside(other, place.origin) < HALF + 3.0):
				continue
			var nearest := INF
			for k in _b1.dock_at.size():
				nearest = minf(nearest, _b1.place_berth(k).origin.distance_to(place.origin))
			if nearest > 17.0 and plates.doors.all(func(door: Transform3D) -> bool: return door.origin.distance_to(place.origin) > 7.0):
				found.append([nearest, place])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var before := plates.stalls.size()
	for candidate in found:
		var place: Transform3D = candidate[1]
		if plates.stalls.slice(before).all(func(other: Transform3D) -> bool: return other.origin.distance_to(place.origin) > APART):
			plates.stalls.append(place)
	print("[WayPlanner] %d stalls beside the path" % (plates.stalls.size() - before))


func _is_far_from_walls(place: Transform3D) -> bool:
	for wall in _walls:
		for x: float in [-3.9, 0.0, 3.9]:
			for z: float in [-1.3, 1.6]:
				var at := place * Vector3(x, 0.0, z)
				if Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), wall):
					return false
				for i in 4:
					var on_wall := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), wall[i], wall[(i + 1) % 4])
					if on_wall.distance_to(Vector2(at.x, at.z)) < 1.0:
						return false
	return true


## Cars over the roofs of the metro, buses below them. Each lane has docks of its own
## beside the path, on ground that is level enough and with nothing over it.
func _plan_caldera_airways(path: WayLine) -> void:
	for is_bus: bool in [false, true]:
		var air := Airway.new()
		air.title = "B1 AIR" if is_bus else "CALDERA AIR"
		air.is_ring = true
		air.kind = WayLine.Kind.DECK
		air.half_width = 7.0
		air.lane_aside = 5.0
		for point in path.points:
			air.points.append(Vector3(point.x, B1_HEIGHT if is_bus else CARS_HEIGHT, point.z))
		if not is_bus:
			air.cars = 18
			air.pace = 1.2
			_save(air, "air_caldera")
			continue
		air.bus_line = "B1  CALDERA"
		air.buses = 2
		for degree: int in STOPS:
			var near := _at(degree, RADIUS_WANTED)
			for lane: int in [1, -1]:
				var along := _find_dock(air, air.find(Vector3(near.x, 0.0, near.y)), lane)
				if is_nan(along):
					print("[WayPlanner] no room for a dock at %s, lane %d" % [STOPS[degree], lane])
					continue
				var ground := _get_dock_ground(air, along, lane)
				air.add_dock(STOPS[degree], lane, along, 0.0, B1_HEIGHT - ground.y - DOCK_OVER_GROUND - Dock.STEP)
		_save(air, "air_b1")
		_b1 = air
		print("[WayPlanner] B1: %d docks" % air.dock_at.size())


## Metres along the airway of the nearest place where a bus can come down.
func _find_dock(air: Airway, wanted: float, lane: int) -> float:
	for step in 40:
		for way: float in [1.0, -1.0]:
			var along := fposmod(wanted + way * step * 3.0, air.get_length())
			var ground := _get_dock_ground(air, along, lane)
			var middle := air.place(along, lane * (air.lane_aside + 2.0)).origin
			if ground.y - ground.x < DOCK_LEVELNESS and _room_at(Vector2(middle.x, middle.z)) > 8.5 \
					and not _is_under_the_metro(Vector2(middle.x, middle.z)) \
					and _can_glide_down(air, along, lane, ground.y + DOCK_OVER_GROUND):
				return along
	return NAN


## Whether the ground stays under a bus all the way down to a dock at that height.
func _can_glide_down(air: Airway, along: float, lane: int, height: float) -> bool:
	const UNDER_IT: float = 1.4
	var drop := B1_HEIGHT - height
	var glide := drop * BusFlyer.GLIDE
	for behind in range(4, int(glide), 4):
		var under := B1_HEIGHT - drop * smoothstep(glide, 0.0, behind) - UNDER_IT
		for part: float in [-HoverBus.HALF_LENGTH, 0.0, HoverBus.HALF_LENGTH]:
			for aside: float in [-HoverBus.HALF_WIDTH, HoverBus.HALF_WIDTH]:
				var point := air.place(along - lane * (behind + part), lane * air.lane_aside + aside).origin
				if _ground.at(Vector2(point.x, point.z)) > under:
					return false
	return true


## Lowest and highest ground under a dock and the bus beside it.
func _get_dock_ground(air: Airway, along: float, lane: int) -> Vector2:
	var low := INF
	var high := -INF
	for ahead in range(-7, 8, 2):
		for aside: float in [3.6, 6.0, 8.0, 10.0]:
			var point := air.place(along + ahead, lane * aside).origin
			var height := _ground.at(Vector2(point.x, point.z))
			low = minf(low, height)
			high = maxf(high, height)
	return Vector2(low, high)


## The line to the sea starts over the caldera, eighteen metres wide with its roofs.
func _is_under_the_metro(point: Vector2) -> bool:
	for step in 40:
		var on_axis := Vector2(237.0, -203.0) + Vector2(0.0, 60.0 - step * 6.0)
		if on_axis.distance_to(point) < 15.0:
			return true
	return false
func _plan_ring() -> WayLine:
	var radii := _smooth_radii(_choose_radii())
	var flat := PackedVector2Array()
	for degree in ANGLES:
		flat.append(_at(degree, radii[degree]))
	flat = respace(flat, POINT_STEP)

	## The ground as it is.
	var heights := PackedFloat32Array()
	for point in flat:
		heights.append(_ground.at(point))

	var way := WayLine.new()
	way.title = "CALDERA PATH"
	way.kind = WayLine.Kind.PATH
	way.half_width = 3.0
	way.is_paved = true
	way.line = StreetLines.RING
	way.is_ring = true
	for i in flat.size():
		way.points.append(Vector3(flat[i].x, heights[i], flat[i].y))
	StreetBed.settle(way, _ground)
	var least := INF
	for point in flat:
		least = minf(least, _room_at(point))
	var steepest := 0.0
	var lowest := INF
	var highest := -INF
	for i in way.points.size():
		steepest = maxf(steepest, absf(way.points[i].y - way.points[i - 1].y) / POINT_STEP)
		lowest = minf(lowest, way.points[i].y)
		highest = maxf(highest, way.points[i].y)
	print("[WayPlanner] ring: %.0f m, nearest wall %.1f m, steepest %.1f %%, y %.0f..%.0f" % [
		way.get_length(), least, steepest * 100.0, lowest, highest])
	return way


## From the foot of the feeder lane down to the ring, with a level square where the
## stairs of the metro come down.
func _plan_metro_walk(ring: WayLine) -> WayLine:
	var along := ring.find(LANE_FOOT + Vector3(26.0, 0.0, -50.0))
	var side := ring.place(along).affine_inverse() * LANE_FOOT
	## Its end lies on the slab over the ditch (StreetBed).
	const BEYOND: float = StreetBed.DITCH + StreetBed.LIP + StreetBed.BLEND + 1.4
	var to := ring.place(along, signf(side.x) * (ring.half_width + BEYOND)).origin
	to.y = ring.get_point(along).y + StreetBed.KERB_HIGH + 0.02
	var length := Vector2(to.x - LANE_FOOT.x, to.z - LANE_FOOT.z).length()
	## Equally steep above the square and below it.
	var square := lerpf(LANE_FOOT.y, to.y, SQUARE_AT / (length - SQUARE_LENGTH))
	var way := WayLine.new()
	way.title = "METRO WALK"
	way.kind = WayLine.Kind.WALK
	way.half_width = 4.0
	var count := roundi(length / 2.0)
	for i in count + 1:
		var at := length * i / count
		var point := LANE_FOOT.lerp(to, float(i) / count)
		if at < SQUARE_AT:
			point.y = lerpf(LANE_FOOT.y, square, at / SQUARE_AT)
		elif at < SQUARE_AT + SQUARE_LENGTH:
			point.y = square
		else:
			point.y = lerpf(square, to.y, (at - SQUARE_AT - SQUARE_LENGTH) / (length - SQUARE_AT - SQUARE_LENGTH))
		way.points.append(point)
	print("[WayPlanner] metro walk: %.0f m, from y %.1f over %.1f to %.1f" % [length, LANE_FOOT.y, square, to.y])
	return way


func _at(degree: float, radius: float) -> Vector2:
	return _summit + Vector2.from_angle(deg_to_rad(degree)) * radius


func _room_at(point: Vector2) -> float:
	var room := INF
	for wall in _walls:
		if wall[0].distance_squared_to(point) > 10000.0:
			continue
		var away := INF
		for i in 4:
			away = minf(away, Geometry2D.get_closest_point_to_segment(point, wall[i], wall[(i + 1) % 4]).distance_to(point))
		room = minf(room, -away if Geometry2D.is_point_in_polygon(point, wall) else away)
	return room


func _cost_at(point: Vector2, outward: Vector2, radius: float) -> float:
	var room := _room_at(point)
	var low := INF
	var high := -INF
	for aside: float in [-8.0, 0.0, 8.0]:
		var height := _ground.at(point + outward * aside)
		low = minf(low, height)
		high = maxf(high, height)
	return (10000.0 if room < LEAST_ROOM - 1.0 else 0.0) + 6.0 * maxf(ROOM - room, 0.0) \
			+ 1.6 * (high - low) * (high - low) + 0.02 * absf(radius - RADIUS_WANTED)


## Cheapest way round, tried from several radii so that it closes.
func _choose_radii() -> PackedFloat32Array:
	var rows := ANGLES / COARSE
	var columns := int((RADIUS_TO - RADIUS_FROM) / RADIUS_STEP) + 1
	var costs: Array[PackedFloat32Array] = []
	var heights: Array[PackedFloat32Array] = []
	for row in rows:
		var outward := Vector2.from_angle(deg_to_rad(row * COARSE))
		var cost := PackedFloat32Array()
		var height := PackedFloat32Array()
		for column in columns:
			var radius := RADIUS_FROM + column * RADIUS_STEP
			cost.append(_cost_at(_summit + outward * radius, outward, radius))
			height.append(_ground.at(_summit + outward * radius))
		costs.append(cost)
		heights.append(height)

	var best := INF
	var chosen := PackedInt32Array()
	for start in range(0, columns, 3):
		var total := PackedFloat32Array()
		total.resize(columns)
		total.fill(INF)
		total[start] = costs[0][start]
		var came: Array[PackedInt32Array] = []
		for row in range(1, rows + 1):
			var next := PackedFloat32Array()
			var from := PackedInt32Array()
			for column in columns:
				var least := INF
				var least_from := column
				for before in range(maxi(column - 1, 0), mini(column + 2, columns)):
					var climb := absf(heights[row % rows][column] - heights[row - 1][before]) \
							/ ((RADIUS_FROM + column * RADIUS_STEP) * deg_to_rad(COARSE))
					var cost := total[before] + 25.0 * float(before != column) + 3000.0 * maxf(climb - 0.07, 0.0)
					if cost < least:
						least = cost
						least_from = before
				next.append(least + costs[row % rows][column])
				from.append(least_from)
			came.append(from)
			total = next
		if total[start] < best:
			best = total[start]
			chosen.resize(rows)
			var column := start
			for row in range(rows, 0, -1):
				column = came[row - 1][column]
				chosen[row - 1] = column

	var radii := PackedFloat32Array()
	for degree in ANGLES:
		var row := degree / COARSE
		var part := float(degree % COARSE) / COARSE
		radii.append(RADIUS_FROM + RADIUS_STEP * lerpf(chosen[row], chosen[(row + 1) % rows], part))
	return radii


func _smooth_radii(radii: PackedFloat32Array) -> PackedFloat32Array:
	for turn in 60:
		radii = _blur(radii, 3.5)
		var is_free := true
		for degree in ANGLES:
			var room := _room_at(_at(degree, radii[degree]))
			is_free = is_free and room >= LEAST_ROOM
			if room < LEAST_ROOM + 0.5:
				var is_better_outside := _room_at(_at(degree, radii[degree] + 0.5)) > room
				radii[degree] += minf(LEAST_ROOM + 0.8 - room, 2.0) * (1.0 if is_better_outside else -1.0)
		if is_free and turn > 4:
			break
	return _blur(radii, 1.5)


## The same closed line with its points that far apart.
static func respace(line: PackedVector2Array, wanted_step: float) -> PackedVector2Array:
	var total := 0.0
	for i in line.size():
		total += line[i].distance_to(line[(i + 1) % line.size()])
	var count := roundi(total / wanted_step)
	var step := total / count
	var spaced := PackedVector2Array()
	var i := 0
	var left := 0.0
	for k in count:
		var wanted := k * step
		while left + line[i].distance_to(line[(i + 1) % line.size()]) < wanted:
			left += line[i].distance_to(line[(i + 1) % line.size()])
			i += 1
		spaced.append(line[i].move_toward(line[(i + 1) % line.size()], wanted - left))
	return spaced


## A closed row of values, each the weighted middle of its neighbours.
func _blur(values: PackedFloat32Array, width: float) -> PackedFloat32Array:
	var reach := ceili(width * 3.5)
	var result := PackedFloat32Array()
	for i in values.size():
		var sum := 0.0
		var weights := 0.0
		for k in range(-reach, reach + 1):
			var weight := exp(-k * k / (2.0 * width * width))
			sum += values[posmod(i + k, values.size())] * weight
			weights += weight
		result.append(sum / weights)
	return result


func _save(way: Resource, name: String, format: String = "tres") -> void:
	var error := ResourceSaver.save(way, OUTPUT % [name, format])
	if error != OK:
		push_error("[WayPlanner] cannot write %s: %s" % [OUTPUT % [name, format], error_string(error)])

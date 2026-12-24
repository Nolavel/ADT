# =============================================================================
# street_planner.gd — StreetPlanner: finds the streets of the caldera a way between
# the towers and writes them to data/streets/.
#
# RUN IT AGAIN WHEN THE CITY HAS BEEN GENERATED ANEW:
#   godot --headless --script res://tools/street_planner/plan_streets_cli.gd
#
# The ring goes round Maruyama between the second and the third ring of towers.
# Its radius is chosen for every two degrees by dynamic programming: off the
# walls, across gentle slopes, without zigzags. Then the line is smoothed, pushed
# off the walls it got too close to, and given a profile no steeper than a bus
# climbs. The ground is cut to the street in the game (GroundGrading).
# =============================================================================
extends RefCounted
class_name StreetPlanner

const OUTPUT: String = "res://data/streets/%s.tres"

const ANGLES: int = 360
const COARSE: int = 2
const RADIUS_FROM: float = 320.0
const RADIUS_TO: float = 422.0
const RADIUS_STEP: float = 3.0
const RADIUS_WANTED: float = 365.0
## From the middle of the road to a wall.
const LEAST_ROOM: float = 12.0
const ROOM: float = 20.0
const STEEPEST: float = 0.085
const SMOOTHING: float = 5.0
const POINT_STEP: float = 6.0
const ICE_POINT_STEP: float = 12.0
## From the axis of the ring line to the edge of the walkway beside its columns.
const BESIDE_COLUMNS: float = 2.0
## The lift comes down at one end of a station, 43 m from its middle. The stop is a
## few steps from it, under the platform.
const STOP_FROM_STATION: float = 16.0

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


func plan() -> void:
	var ring := _plan_ring()
	_save(ring, "caldera_ring")
	_save(_plan_metro_walk(ring), "metro_walk")
	_save(_plan_ice_boulevard(), "ice_boulevard")


## On the ice right under the ring line of the metro, on the inner side of its
## columns: the lifts of the stations come down beside the walkway.
func _plan_ice_boulevard() -> StreetLine:
	var street := StreetLine.new()
	street.title = "ICE BOULEVARD"
	street.is_ring = true
	street.bus_line = "B2  ICE BOULEVARD"
	street.buses = 5
	street.cars = 60
	street.parked = 18
	street.parked_side = 1
	street.lamp_step = 40.0
	street.pace = 1.6
	var radius := HoverMetroSystem.BOULEVARD_RADIUS - street.get_half_width() - BESIDE_COLUMNS
	var count := roundi(TAU * radius / ICE_POINT_STEP)
	for i in count:
		var point := _at(360.0 * i / count, radius)
		street.points.append(Vector3(point.x, WorldSystems.SEA_LEVEL + 0.02, point.y))
	for finger in HoverMetroSystem.SPOKE_COUNT:
		var angle := 360.0 * finger / HoverMetroSystem.SPOKE_COUNT - rad_to_deg(STOP_FROM_STATION / radius)
		var near := _at(angle, radius)
		street.stops.append(street.find(Vector3(near.x, 0.0, near.y)))
		street.stop_titles.append(HoverMetroSystem.FINGER_NAMES[finger])
	print("[StreetPlanner] ice boulevard: %.0f m, radius %.1f" % [street.get_length(), radius])
	return street


func _plan_ring() -> StreetLine:
	var radii := _smooth_radii(_choose_radii())
	var flat := PackedVector2Array()
	for degree in ANGLES:
		flat.append(_at(degree, radii[degree]))
	flat = _respace(flat)

	var heights := PackedFloat32Array()
	for point in flat:
		heights.append(_ground.at(point))
	heights = _limit_slope(_blur(heights, SMOOTHING * TAU * RADIUS_WANTED / ANGLES / POINT_STEP), POINT_STEP)

	var street := StreetLine.new()
	street.title = "CALDERA RING"
	street.bus_line = "B1  CALDERA RING"
	street.is_ring = true
	for i in flat.size():
		street.points.append(Vector3(flat[i].x, heights[i], flat[i].y))
	var stops: Array = []
	for degree: int in STOPS:
		var near := _at(degree, RADIUS_WANTED)
		stops.append([street.find(Vector3(near.x, 0.0, near.y)), STOPS[degree]])
	stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for stop: Array in stops:
		street.stops.append(stop[0])
		street.stop_titles.append(stop[1])

	var least := INF
	for point in flat:
		least = minf(least, _room_at(point))
	var steepest := 0.0
	for i in heights.size():
		steepest = maxf(steepest, absf(heights[i] - heights[i - 1]) / POINT_STEP)
	print("[StreetPlanner] ring: %.0f m, nearest wall %.1f m, steepest %.1f %%, y %.0f..%.0f" % [
		street.get_length(), least, steepest * 100.0, Array(heights).min(), Array(heights).max()])
	return street


## From the foot of the feeder lane down to the ring, with a level square where the
## stairs of the metro come down.
func _plan_metro_walk(ring: StreetLine) -> StreetLine:
	var along := ring.find(LANE_FOOT + Vector3(26.0, 0.0, -50.0))
	var side := ring.place(along).affine_inverse() * LANE_FOOT
	var to := ring.place(along, signf(side.x) * (ring.get_half_width() - 0.6), 0.14).origin
	var length := Vector2(to.x - LANE_FOOT.x, to.z - LANE_FOOT.z).length()
	var square := lerpf(LANE_FOOT.y, to.y, 0.5)
	var street := StreetLine.new()
	street.title = "METRO WALK"
	street.buses = 0
	street.cars = 0
	street.parked = 0
	street.road_half = 0.0
	street.walk = 4.0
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
		street.points.append(point)
	print("[StreetPlanner] metro walk: %.0f m, from y %.1f over %.1f to %.1f" % [length, LANE_FOOT.y, square, to.y])
	return street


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


## The same closed line with its points POINT_STEP apart.
func _respace(line: PackedVector2Array) -> PackedVector2Array:
	var total := 0.0
	for i in line.size():
		total += line[i].distance_to(line[(i + 1) % line.size()])
	var count := roundi(total / POINT_STEP)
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


func _limit_slope(heights: PackedFloat32Array, step: float) -> PackedFloat32Array:
	var most := STEEPEST * step
	for _turn in 400:
		for i in heights.size():
			var next := (i + 1) % heights.size()
			var over := absf(heights[next] - heights[i]) - most
			if over > 0.0:
				var way := signf(heights[next] - heights[i]) * over * 0.5
				heights[i] += way
				heights[next] -= way
	return heights


func _save(street: StreetLine, name: String) -> void:
	var error := ResourceSaver.save(street, OUTPUT % name)
	if error != OK:
		push_error("[StreetPlanner] cannot write %s: %s" % [OUTPUT % name, error_string(error)])

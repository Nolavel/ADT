# =============================================================================
# artery_planner.gd — ArteryPlanner: the arteries of all three strata and every flight
# on them, worked out beforehand and written to data/ways/.
#
# LINES. In every stratum a ring on the boulevard and a way out over every finger. Two
# or more straight across the city, which go THROUGH the towers in their way: dynamic
# programming finds the line that meets most of them square and none of them askew. And
# one pair winds up and down round Maruyama, through the clouds, from stratum to stratum.
# Lines that cross do so at different heights; ramps lead from one onto the other.
#
# FLIGHTS. A bay in a tower, a ramp, the arteries, a ramp, a bay in another tower. Every
# flight leaves every PERIOD seconds for ever. How fast one goes is up to the place on
# the lane and not to who goes there, so two that follow each other keep their distance,
# and it is enough to find every flight a time to leave at which nobody else is where it
# joins a lane. What is written down is where a flight is after every second.
#
# Part of WayPlanner. The openings it wants in the towers are cut by the city generator.
# =============================================================================
extends RefCounted
class_name ArteryPlanner

const SPEED: float = 45.0
## Off the middle of a line, to the right of whoever flies.
const LANE_ASIDE: float = 5.5
## Two lanes each way, one over the other.
const DECKS: Array[float] = [-3.4, 3.4]
const STEP: float = 10.0
## What a hover takes, with room to spare.
const ROOM: float = 3.8
const SIDE_PUSH: float = 9.0

## Over the ground, metres, or world Y for what lies above the first clouds. All lines of
## one stratum lie apart: they cross without meeting.
const OVER_GROUND: Dictionary[String, float] = {"x": 140.0, "z": 172.0, "ring": 204.0, "ring 2": 268.0, "radial": 236.0}
const MANIFOLD: Dictionary[String, float] = {"x": 1455.0, "z": 1490.0, "ring": 1625.0, "ring 2": 1692.0, "radial": 1660.0}
const GLARE: Dictionary[String, float] = {"ring": 2760.0, "radial": 2795.0}
const SMOOTH_GROUND: float = 260.0

## How many straight lines each way, and how far apart they keep.
const THROUGH_LOW: int = 3
const THROUGH_HIGH: int = 2
const LINES_APART: float = 420.0
const ROW: float = 16.0
const COLUMN: float = 4.0
const REACH_ALONG: float = 4500.0
const REACH_ASIDE: float = 3000.0
const A_PORTAL_IS_WORTH: float = 46.0
## Straight and level that far before a tower and behind it. Where somebody is is written
## down every second, 45 m apart, so a bend right at the mouth would lead into the wall.
const RUN_UP: float = 58.0

const HELIX_UP: float = 74.0
const HELIX_DOWN: float = 92.0
const HELIX_RISE: float = 0.24
## Where on its round either strand comes through the level of the Manifold, degrees.
## Turned like that it leaves the north and the south of Maruyama open there and in the
## Glare, and that is where the bridges are.
const HELIX_AT: float = 33.0

const PERIOD: float = ArteryNetwork.PERIOD
## Least time between two in one place, seconds.
const HEADWAY: float = 0.72
const MOST_FLIGHTS: int = 1000
const LONGEST_FLIGHT: float = 420.0
const SHORTEST_FLIGHT: float = 24.0

enum Stratum { DOGGERLAND, MANIFOLD, GLARE }


## One direction of a line.
class Lane:
	## Of the line, the same for all its lanes.
	var title: String
	var deck: int
	var stratum: int
	var is_ring: bool
	var points: PackedVector3Array
	var bounds: AABB
	## Metres and seconds along, by point.
	var at := PackedFloat32Array()
	var times := PackedFloat32Array()
	## { at, node }: where ramps join it and leave it.
	var joints: Array[Dictionary] = []
	## { from, to, phase }: who is on it when.
	var taken: Array[Dictionary] = []

	func _init(of_line: String, on_deck: int, of_stratum: int, line: PackedVector3Array, closed: bool) -> void:
		title = of_line
		deck = on_deck
		stratum = of_stratum
		points = line
		is_ring = closed
		if closed:
			points.append(points[0])
		var metres := 0.0
		var seconds := 0.0
		bounds = AABB(points[0], Vector3.ZERO)
		for i in points.size():
			bounds = bounds.expand(points[i])
			if i > 0:
				var long := points[i].distance_to(points[i - 1])
				metres += long
				seconds += long / _get_speed(i)
			at.append(metres)
			times.append(seconds)

	func _get_speed(i: int) -> float:
		if i < 1 or i > points.size() - 2:
			return SPEED
		var a := points[i] - points[i - 1]
		var b := points[i + 1] - points[i]
		var turn := Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))
		return minf(SPEED, sqrt(SIDE_PUSH * (a.length() + b.length()) * 0.5 / maxf(absf(turn), 0.0001)))

	func get_length() -> float:
		return at[-1]

	func find_index(metres: float) -> int:
		return clampi(at.bsearch(metres) - 1, 0, at.size() - 2)

	func get_point(metres: float) -> Vector3:
		if is_ring:
			metres = fposmod(metres, at[-1])
		var i := find_index(metres)
		return points[i].lerp(points[i + 1], clampf((metres - at[i]) / maxf(at[i + 1] - at[i], 0.001), 0.0, 1.0))

	func get_direction(metres: float) -> Vector3:
		if is_ring:
			metres = fposmod(metres, at[-1])
		var i := find_index(metres)
		return (points[i + 1] - points[i]).normalized()

	func get_time(metres: float) -> float:
		var i := find_index(metres)
		return lerpf(times[i], times[i + 1], clampf((metres - at[i]) / maxf(at[i + 1] - at[i], 0.001), 0.0, 1.0))


var lanes: Array[Lane] = []
var portals := TowerPortals.new()
var network := ArteryNetwork.new()

var _summit: Vector2
var _ground: GroundHeight
var _towers: Array[Dictionary]
var _layout: CityLayout
## Everything one flies into, and by square of the map which of it is there.
var _boxes: Array[AABB] = []
var _owners: PackedInt32Array = PackedInt32Array()
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## { from: Lane, at, to: Lane, to_at, line }
var _ramps: Array[Dictionary] = []
## { place, tower, stratum, outs: Array, ins: Array }, a ramp each.
var _bays: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()


func _init(ground: GroundHeight, towers: Array[Dictionary], layout: CityLayout) -> void:
	_ground = ground
	_towers = towers
	_layout = layout
	_summit = HoverMetroSystem.SUMMIT_XZ
	_random.seed = 2999


## `decks`: what one walks on and where buses fly in the upper strata. Nobody else flies
## there.
func plan(decks: Array[DeckPlanner] = []) -> void:
	var started := Time.get_ticks_msec()
	_plan_through_lines()
	_collect_boxes()
	for deck in decks:
		_keep_off(deck)
	_plan_rings_and_radials()
	_plan_helix()
	_say("lines", started)
	_join_lines()
	_say("ramps", started)
	_find_bays()
	_say("bays", started)
	_schedule()
	_say("flights", started)
	_write_down()


func _say(what: String, since: int) -> void:
	print("[ArteryPlanner] %s after %.1f s: %d lanes, %.0f km, %d portals, %d ramps, %d bays, %d flights" % [
		what, (Time.get_ticks_msec() - since) / 1000.0, lanes.size(),
		lanes.reduce(func(sum: float, lane: Lane) -> float: return sum + lane.get_length(), 0.0) / 1000.0,
		portals.towers.size(), _ramps.size(), _bays.size(), network.flights.size()])


# -- Straight across, through the towers -----------------------------------

func _plan_through_lines() -> void:
	for is_high: bool in [false, true]:
		for is_along_x: bool in [true, false]:
			var kept_off: Array[PackedFloat32Array] = []
			for i in (THROUGH_HIGH if is_high else THROUGH_LOW):
				var line := _find_through_line(is_along_x, is_high, kept_off)
				if line.is_empty():
					break
				kept_off.append(line["asides"])
				var points: PackedVector3Array = line["points"]
				_add_line("%s %s%d" % ["HIGH" if is_high else "LOW", "X" if is_along_x else "Z", i + 1],
						Stratum.MANIFOLD if is_high else Stratum.DOGGERLAND, points, false)


## Of a cell on the map of _find_through_line(): not to be flown over.
const SHUT: int = 2


## Conservative horizontal extent of all three authored shells, including overhangs.
const HUB_HALF := Vector2(88, 53)


func _authored_half(id: String) -> Vector2:
	if id == "landmark":
		return Vector2(44, 44)
	return HUB_HALF if CityLayout.HUBS.has(id) else Vector2.ZERO


## Row by row along the city, column by column across it. Before, in and behind a tower
## the line goes straight. What it may not do is touch a corner.
func _find_through_line(is_along_x: bool, is_high: bool, kept_off: Array[PackedFloat32Array]) -> Dictionary:
	const FREE: int = 0
	const STRAIGHT: int = 1
	var rows := int(REACH_ALONG * 2.0 / ROW)
	var columns := int(REACH_ASIDE * 2.0 / COLUMN)
	var map := PackedByteArray()
	map.resize(rows * columns)
	var worth := PackedFloat32Array()
	worth.resize(rows * columns)
	var level: float = (MANIFOLD if is_high else OVER_GROUND)["x" if is_along_x else "z"]
	var middles: Array[Dictionary] = []
	for t in _towers.size():
		var tower := _towers[t]
		var foot: Vector3 = tower["position"]
		var along := foot.x if is_along_x else foot.z
		var aside := foot.z if is_along_x else foot.x
		var height := level if is_high else _get_smooth_ground(Vector2(foot.x, foot.z)) + level
		if foot.y + float(tower["height"]) < height - 25.0:
			continue
		var half := _get_half(tower, height - foot.y)
		var full: Vector2 = tower["footprint"] * 0.5
		var authored := _authored_half(tower["id"])
		if authored != Vector2.ZERO:
			full = authored
			half = Vector2.ZERO
		var deep := full.x if is_along_x else full.y
		var open := (half.y if is_along_x else half.x) - TowerPortals.SIZE.x * 0.5 - TowerPortals.LEAST_WALL if half != Vector2.ZERO else -1.0
		var solid := (full.y if is_along_x else full.x) + TowerPortals.SIZE.x * 0.5 + 3.0
		middles.append({"tower": t, "along": along, "aside": aside, "open": open, "height": height, "deep": deep})
		for row in range(int((along - deep - RUN_UP + REACH_ALONG) / ROW), int((along + deep + RUN_UP + REACH_ALONG) / ROW) + 2):
			if row < 0 or row >= rows:
				continue
			for column in range(maxi(int((aside - solid + REACH_ASIDE) / COLUMN), 0), mini(int((aside + solid + REACH_ASIDE) / COLUMN) + 1, columns)):
				var off := absf(column * COLUMN - REACH_ASIDE - aside)
				if off <= open:
					map[row * columns + column] = maxi(map[row * columns + column], STRAIGHT)
					if row == roundi((along + REACH_ALONG) / ROW):
						worth[row * columns + column] = A_PORTAL_IS_WORTH - off
				elif absf(row * ROW - REACH_ALONG - along) < deep + 8.0:
					map[row * columns + column] = SHUT
	for line in kept_off:
		for row in rows:
			for column in range(maxi(int((line[row] - LINES_APART + REACH_ASIDE) / COLUMN), 0), mini(int((line[row] + LINES_APART + REACH_ASIDE) / COLUMN), columns)):
				map[row * columns + column] = SHUT
	_shut_shafts(map, rows, columns, is_along_x)

	var before := PackedFloat32Array()
	before.resize(columns)
	var came := PackedByteArray()
	came.resize(rows * columns)
	for row in rows:
		var next := PackedFloat32Array()
		next.resize(columns)
		var base := row * columns
		for column in columns:
			var state := map[base + column]
			if state == SHUT:
				next[column] = -INF
				continue
			var best := before[column]
			var from := 1
			if state == FREE:
				if column > 0 and before[column - 1] - 1.2 > best:
					best = before[column - 1] - 1.2
					from = 0
				if column < columns - 1 and before[column + 1] - 1.2 > best:
					best = before[column + 1] - 1.2
					from = 2
			next[column] = best + worth[base + column]
			came[base + column] = from
		before = next
	var column := 0
	for i in columns:
		if before[i] > before[column]:
			column = i
	if before[column] < A_PORTAL_IS_WORTH * 2.5:
		return {}
	var asides := PackedFloat32Array()
	var fixed := PackedByteArray()
	asides.resize(rows)
	fixed.resize(rows)
	for row in range(rows - 1, -1, -1):
		asides[row] = column * COLUMN - REACH_ASIDE
		fixed[row] = int(map[row * columns + column] == STRAIGHT)
		column += came[row * columns + column] - 1

	## Eased between the towers. Inside one nothing moves.
	for _turn in 60:
		for row in range(1, rows - 1):
			if fixed[row] == 0:
				asides[row] = (asides[row - 1] + asides[row] * 2.0 + asides[row + 1]) * 0.25
	return _raise_through_line(asides, middles, is_along_x, is_high, level)


## Gives the line its height, level in every tower, and orders the openings.
func _raise_through_line(asides: PackedFloat32Array, middles: Array[Dictionary], is_along_x: bool,
		is_high: bool, level: float) -> Dictionary:
	var rows := asides.size()
	var heights := PackedFloat32Array()
	for row in rows:
		var at := row * ROW - REACH_ALONG
		var on_map := Vector2(at, asides[row]) if is_along_x else Vector2(asides[row], at)
		heights.append(level if is_high else _get_smooth_ground(on_map) + level)
	var crossed: Array[Dictionary] = []
	for middle in middles:
		var row := clampi(roundi((float(middle["along"]) + REACH_ALONG) / ROW), 0, rows - 1)
		if absf(asides[row] - float(middle["aside"])) <= float(middle["open"]) + 1.0:
			middle["row"] = row
			middle["off"] = asides[row] - float(middle["aside"])
			crossed.append(middle)
	crossed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["row"] < b["row"])
	## Towers too near each other to change height between them share one.
	var first := 0
	for i in range(1, crossed.size() + 1):
		if i < crossed.size() and float(crossed[i]["along"]) - float(crossed[i - 1]["along"]) \
				< float(crossed[i]["deep"]) + float(crossed[i - 1]["deep"]) + RUN_UP * 2.0 + 30.0:
			continue
		var sum := 0.0
		for k in range(first, i):
			sum += float(crossed[k]["height"])
		for k in range(first, i):
			crossed[k]["height"] = sum / (i - first)
		first = i
	var wanted: Array[Dictionary] = []
	for middle in crossed:
		var reach := ceili((float(middle["deep"]) + RUN_UP) / ROW)
		wanted.append({"from": int(middle["row"]) - reach, "to": int(middle["row"]) + reach, "height": middle["height"]})
	for i in wanted.size():
		for row in range(maxi(wanted[i]["from"], 0), mini(int(wanted[i]["to"]) + 1, rows)):
			heights[row] = wanted[i]["height"]
	for _turn in 40:
		for row in range(1, rows - 1):
			if not wanted.any(func(one: Dictionary) -> bool: return row >= int(one["from"]) and row <= int(one["to"])):
				heights[row] = (heights[row - 1] + heights[row] * 2.0 + heights[row + 1]) * 0.25
	var points := PackedVector3Array()
	var total := 0.0
	for row in rows:
		var at := row * ROW - REACH_ALONG
		points.append(Vector3(at, heights[row], asides[row]) if is_along_x else Vector3(asides[row], heights[row], at))
		total += asides[row]
	for middle in crossed:
		var tower: Dictionary = _towers[middle["tower"]]
		portals.add(tower["id"], is_along_x, float(middle["height"]) - (tower["position"] as Vector3).y, middle["off"])
	print("[ArteryPlanner] straight along %s, %s: through %d towers, beside the middle by %.0f m" % [
		"X" if is_along_x else "Z", "high" if is_high else "low", crossed.size(), total / rows])
	return {"points": points, "asides": asides}


## The tubes that go straight up stand in the open.
func _shut_shafts(map: PackedByteArray, rows: int, columns: int, is_along_x: bool) -> void:
	for shaft in _get_shafts():
		var along := shaft.x if is_along_x else shaft.y
		var aside := shaft.y if is_along_x else shaft.x
		for row in range(int((along - 24.0 + REACH_ALONG) / ROW), int((along + 24.0 + REACH_ALONG) / ROW) + 1):
			for column in range(int((aside - 20.0 + REACH_ASIDE) / COLUMN), int((aside + 20.0 + REACH_ASIDE) / COLUMN) + 1):
				if row >= 0 and row < rows and column >= 0 and column < columns:
					map[row * columns + column] = SHUT


func _get_shafts() -> Array[Vector2]:
	var shafts: Array[Vector2] = [TubeNetworkSystem.HUB_SHAFT_XZ]
	for finger in TubeNetworkSystem.TRANSFER_FINGERS:
		var along := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
		shafts.append(_summit + along * TubeNetworkSystem.MANIFOLD_RING_RADIUS
				+ along.orthogonal() * TubeNetworkSystem.SHAFT_ASIDE_M)
	return shafts


## Half of what a tower measures that high above its foot, or nothing where no opening
## fits: between two masses, or too near an edge of one.
func _get_half(tower: Dictionary, up: float) -> Vector2:
	var footprint: Vector2 = tower["footprint"]
	for part: Dictionary in _layout._build_mass_parts(Vector3(footprint.x, tower["height"], footprint.y), tower["foundation"]):
		if part["name"] in ["MainMass", "UpperMass"]:
			var middle: float = (part["pos"] as Vector3).y
			var size: Vector3 = part["size"]
			if absf(up - middle) < size.y * 0.5 - TowerPortals.SIZE.y * 0.5 - 8.0:
				return Vector2(size.x, size.z) * 0.5
	return Vector2.ZERO


## The highest ground around, eased: a line over it neither dips nor jumps.
func _get_smooth_ground(on_map: Vector2) -> float:
	var sum := 0.0
	for i in 8:
		var highest := WorldSystems.SEA_LEVEL
		for k: float in [0.35, 0.7, 1.0]:
			highest = maxf(highest, _ground.at(on_map + Vector2.from_angle(TAU * i / 8.0) * SMOOTH_GROUND * k))
		sum += highest
	return maxf(sum / 8.0, _ground.at(on_map))


# -- Rings, ways out, and round Maruyama ------------------------------------

func _plan_rings_and_radials() -> void:
	for stratum: int in [Stratum.DOGGERLAND, Stratum.MANIFOLD, Stratum.GLARE]:
		var heights := OVER_GROUND if stratum == Stratum.DOGGERLAND else (MANIFOLD if stratum == Stratum.MANIFOLD else GLARE)
		var name := ["LOW", "HIGH", "TOP"][stratum] as String
		## Everybody uses the ring, so below there is one over the other.
		for deck: String in ["ring", "ring 2"]:
			if not heights.has(deck):
				continue
			var ring := PackedVector3Array()
			var count := roundi(TAU * HoverMetroSystem.BOULEVARD_RADIUS / STEP)
			for i in count:
				var on_map := _summit + Vector2.from_angle(TAU * i / count) * HoverMetroSystem.BOULEVARD_RADIUS
				ring.append(Vector3(on_map.x, heights[deck] + (WorldSystems.SEA_LEVEL if stratum == Stratum.DOGGERLAND else 0.0), on_map.y))
			_add_line("%s %s" % [name, deck.to_upper()], stratum, ring, true)
		for finger in TubeNetworkSystem.FINGER_REACH.size():
			var reach: float = TubeNetworkSystem.FINGER_REACH[finger]
			if reach <= 0.0 or stratum == Stratum.GLARE and not finger in TubeNetworkSystem.TRANSFER_FINGERS:
				continue
			if stratum == Stratum.GLARE:
				reach = HoverMetroSystem.BOULEVARD_RADIUS + 90.0
			var out := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
			var line := PackedVector3Array()
			var from := 150.0
			var steps := roundi((reach - from) / STEP)
			for i in steps + 1:
				var on_map := _summit + out * lerpf(from, reach, float(i) / steps)
				line.append(Vector3(on_map.x, heights["radial"]
						+ (_get_smooth_ground(on_map) if stratum == Stratum.DOGGERLAND else 0.0), on_map.y))
			_add_line("%s F%d" % [name, finger], stratum, line, false)


func _get_helix_foot() -> float:
	return _get_smooth_ground(_summit) + OVER_GROUND["radial"] - 40.0


## Radians round Maruyama at which a strand is that high.
func _get_helix_angle(height: float, radius: float) -> float:
	return deg_to_rad(HELIX_AT) + (height - WorldSystems.MANIFOLD_LEVEL) / (HELIX_RISE * radius)


## Whether a point is nearer than `room` to where a strand winds past it, above or below.
func is_in_helix(point: Vector3, room: float) -> bool:
	var from_summit := Vector2(point.x, point.z) - _summit
	for radius: float in [HELIX_UP, HELIX_DOWN]:
		if absf(from_summit.length() - radius) < 9.0:
			var off := angle_difference(_get_helix_angle(point.y, radius), from_summit.angle())
			if absf(off) * radius * HELIX_RISE < room:
				return true
	return false


func _plan_helix() -> void:
	var from := _get_helix_foot()
	var to: float = GLARE["radial"] + 30.0
	for is_up: bool in [true, false]:
		var radius := HELIX_UP if is_up else HELIX_DOWN
		var line := PackedVector3Array()
		var count := int((to - from) / (STEP * HELIX_RISE))
		for i in count:
			var height := from + i * STEP * HELIX_RISE
			var on_map := _summit + Vector2.from_angle(_get_helix_angle(height, radius)) * radius
			line.append(Vector3(on_map.x, height, on_map.y))
		if not is_up:
			line.reverse()
		for deck in DECKS.size():
			var on_deck := line.duplicate()
			for i in on_deck.size():
				on_deck[i].y += DECKS[deck] * 2.0
			lanes.append(Lane.new("HELIX UP" if is_up else "HELIX DOWN", deck, Stratum.MANIFOLD, on_deck, false))


## Both lanes of a line, each to the right of its middle.
func _add_line(title: String, stratum: int, middle: PackedVector3Array, is_ring: bool) -> void:
	for way: int in [1, -1]:
		for deck in DECKS.size():
			var line := PackedVector3Array()
			for i in middle.size():
				var before := middle[posmod(i - 1, middle.size())] if is_ring or i > 0 else middle[0]
				var after := middle[(i + 1) % middle.size()] if is_ring or i < middle.size() - 1 else middle[-1]
				var ahead := Vector3(after.x - before.x, 0.0, after.z - before.z).normalized() * way
				line.append(middle[i] + ahead.cross(Vector3.UP) * LANE_ASIDE + Vector3.UP * DECKS[deck])
			if way < 0:
				line.reverse()
			lanes.append(Lane.new(title, deck, stratum, line, is_ring))
	network.add_line(middle, is_ring, stratum)


# -- What stands in the way -------------------------------------------------

func _collect_boxes() -> void:
	for t in _towers.size():
		var tower := _towers[t]
		# Keep the spiral clear beneath the two elevated cantilevers.
		if tower["id"] == "landmark":
			var foot: Vector3 = tower["position"]
			_add_box(AABB(foot + Vector3(-44, -30, -44), Vector3(88, 2710, 88)), t)
			_add_box(AABB(foot + Vector3(-88, 2680, -80), Vector3(176, 420, 160)), t)
			_add_box(AABB(foot + Vector3(-248, 3100, -192), Vector3(496, 600, 384)), t)
			continue
		var authored := _authored_half(tower["id"])
		if authored != Vector2.ZERO:
			var corner := Vector3(authored.x, 30, authored.y)
			_add_box(AABB((tower["position"] as Vector3) - corner,
				Vector3(2 * authored.x, tower["height"] + 30, 2 * authored.y)), t)
			continue
		var footprint: Vector2 = tower["footprint"]
		for part: Dictionary in _layout._build_mass_parts(Vector3(footprint.x, tower["height"], footprint.y),
				tower["foundation"], portals.get_of(tower["id"])):
			for piece: Dictionary in _layout._cut_openings(part):
				_add_box(AABB((tower["position"] as Vector3) + piece["pos"] - piece["size"] * 0.5, piece["size"]), t)
	for shaft in _get_shafts():
		_add_box(AABB(Vector3(shaft.x - 4.0, 0.0, shaft.y - 4.0), Vector3(8.0, TubeNetworkSystem.GLARE_SHAFT_TOP_Y + 8.0, 8.0)), -1)


func _keep_off(deck: DeckPlanner) -> void:
	const HEADROOM: float = 7.0
	for i in deck.plates.places.size():
		var half := deck.plates.sizes[i] * 0.5
		var pieces := maxi(ceili(half.y / 6.0), 1)
		for k in pieces:
			var middle := deck.plates.places[i] * Vector3(0.0, 0.0, lerpf(-half.y, half.y, (k + 0.5) / pieces))
			var reach := maxf(half.x, half.y / pieces) + 1.0
			_add_box(AABB(middle - Vector3(reach, 3.0, reach), Vector3(reach * 2.0, HEADROOM + 3.0, reach * 2.0)), -1)
	for title in deck.ways:
		var way := deck.ways[title]
		for k in ceili(way.get_length() / 8.0):
			var reach := way.half_width + 2.0
			_add_box(AABB(way.get_point(k * 8.0) - Vector3(reach, 3.0, reach), Vector3(reach * 2.0, HEADROOM + 3.0, reach * 2.0)), -1)
	for title in deck.airways:
		var airway := deck.airways[title]
		for k in ceili(airway.get_length() / 8.0):
			_add_box(AABB(airway.get_point(k * 8.0) - Vector3(5.0, 2.0, 5.0), Vector3(10.0, 7.0, 10.0)), -1)
		for i in airway.dock_at.size():
			var berth := airway.place_berth(i).origin
			_add_box(AABB(berth - Vector3(9.0, 2.0, 9.0), Vector3(18.0, airway.dock_drop[i] + 6.0, 18.0)), -1)


func _add_box(box: AABB, owner: int) -> void:
	const CELL: float = 100.0
	var index := _boxes.size()
	_boxes.append(box)
	_owners.append(owner)
	for x in range(floori((box.position.x - 8.0) / CELL), floori((box.end.x + 8.0) / CELL) + 1):
		for z in range(floori((box.position.z - 8.0) / CELL), floori((box.end.z + 8.0) / CELL) + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				_cells[cell] = PackedInt32Array()
			_cells[cell].append(index)


func _is_free(point: Vector3, room: float, but_tower: int = -2) -> bool:
	for index in _cells.get(Vector2i(floori(point.x / 100.0), floori(point.z / 100.0)), PackedInt32Array()):
		if _owners[index] != but_tower and _boxes[index].grow(room).has_point(point):
			return false
	var from_summit := Vector2(point.x, point.z).distance_to(_summit)
	if point.y > 1000.0:
		## The metro above the clouds and the ring of the tube under it.
		if absf(from_summit - HoverMetroSystem.BOULEVARD_RADIUS) < 15.0 and absf(point.y - 1578.0) < 12.0 \
				or absf(from_summit - TubeNetworkSystem.MANIFOLD_RING_RADIUS) < 8.0 and absf(point.y - 1550.0) < 8.0:
			return false
	elif point.y < 140.0 or point.y < _ground.at(Vector2(point.x, point.z)) + 28.0:
		return false
	return true


# -- From one line onto another ---------------------------------------------

func _join_lines() -> void:
	for a in lanes.size():
		for b in lanes.size():
			if a == b or lanes[a].title == lanes[b].title or lanes[a].deck != lanes[b].deck:
				continue
			var is_helix := lanes[a].title.begins_with("HELIX") or lanes[b].title.begins_with("HELIX")
			if is_helix or lanes[a].stratum == lanes[b].stratum:
				for meeting in _find_meetings(lanes[a], lanes[b], 160.0 if is_helix else 30.0):
					_try_ramp(lanes[a], meeting.x, lanes[b], meeting.y)


## Metres along both where they pass over each other, no farther apart than `near` as
## seen from above and within reach of a ramp in height.
func _find_meetings(a: Lane, b: Lane, near: float) -> Array[Vector2]:
	const COARSE: int = 6
	var found: Array[Vector2] = []
	if not a.bounds.grow(near + 80.0).intersects(b.bounds):
		return found
	var i := 0
	while i < a.points.size():
		var best := near + COARSE * STEP * 0.5
		var at_b := -1
		for k in range(0, b.points.size(), COARSE):
			var away := a.points[i] - b.points[k]
			if absf(away.y) < 75.0 and Vector2(away.x, away.z).length() < best:
				best = Vector2(away.x, away.z).length()
				at_b = k
		if at_b >= 0:
			var fine := Vector2(a.at[i], b.at[at_b])
			if found.is_empty() or absf(found[-1].x - fine.x) > 320.0:
				found.append(fine)
			else:
				var last := found[-1]
				if a.get_point(last.x).distance_to(b.get_point(last.y)) > a.points[i].distance_to(b.points[at_b]):
					found[-1] = fine
		i += COARSE
	return found


func _try_ramp(a: Lane, at_a: float, b: Lane, at_b: float) -> void:
	var best: Dictionary = {}
	for before: float in [40.0, 80.0, 130.0, 200.0, 290.0]:
		for after: float in [40.0, 80.0, 130.0, 200.0, 290.0]:
			var from := at_a - before
			var to := at_b + after
			if not a.is_ring and from < 5.0 or not b.is_ring and to > b.get_length() - 5.0:
				continue
			from = fposmod(from, a.get_length())
			to = fposmod(to, b.get_length())
			var line := _bend(a.get_point(from), a.get_direction(from), b.get_point(to), b.get_direction(to))
			if best.is_empty() or _get_length(line) < _get_length(best["line"]):
				if _is_good_ramp(line):
					best = {"from": a, "at": from, "to": b, "to_at": to, "line": line}
	if not best.is_empty():
		_ramps.append(best)


func _bend(p: Vector3, along_p: Vector3, q: Vector3, along_q: Vector3) -> PackedVector3Array:
	var pull := p.distance_to(q) * 0.42
	var line := PackedVector3Array()
	var count := clampi(roundi(p.distance_to(q) / STEP), 6, 60)
	for i in count + 1:
		line.append(p.bezier_interpolate(p + along_p * pull, q - along_q * pull, q, float(i) / count))
	return line


func _is_good_ramp(line: PackedVector3Array, but_tower: int = -2, tightest: float = 26.0) -> bool:
	for i in line.size():
		if i > 0 and i < line.size() - 1:
			var a := line[i] - line[i - 1]
			var b := line[i + 1] - line[i]
			if absf(b.y) > Vector2(b.x, b.z).length() * 0.75:
				return false
			var turn := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))
			if turn > 0.001 and (a.length() + b.length()) * 0.5 / turn < tightest:
				return false
	for i in range(1, line.size() - 1):
		var but := but_tower if i < 2 or i > line.size() - 3 else -2
		if not _is_free(line[i], ROOM, but) or not _is_free((line[i] + line[i + 1]) * 0.5, ROOM, but):
			return false
	return true


func _get_length(line: PackedVector3Array) -> float:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i].distance_to(line[i - 1])
	return long


# -- Bays in the towers -----------------------------------------------------

func _find_bays() -> void:
	const EVERY: float = 45.0
	const APART: float = 60.0
	var wanted: Dictionary[int, int] = {Stratum.DOGGERLAND: 110, Stratum.MANIFOLD: 90, Stratum.GLARE: 16}
	var order: Array = range(lanes.size())
	var count: Dictionary[int, int] = {}
	for round_of in 12:
		for l: int in order:
			var lane := lanes[l]
			if lane.title.begins_with("HELIX"):
				continue
			var places := int(lane.get_length() / EVERY)
			for k in 26:
				if count.get(lane.stratum, 0) >= wanted[lane.stratum]:
					break
				var bay := _try_bay(lane, _random.randi_range(1, places - 1) * EVERY)
				if bay.is_empty() or _bays.any(func(other: Dictionary) -> bool:
						return (other["place"] as Transform3D).origin.distance_to((bay["place"] as Transform3D).origin) < APART):
					continue
				_bays.append(bay)
				count[lane.stratum] = count.get(lane.stratum, 0) + 1
	## Every bay looks for more lanes to go out on and to come in from.
	for bay in _bays:
		for lane in lanes:
			if lane.stratum == int(bay["stratum"]) and not lane.title.begins_with("HELIX"):
				_connect_bay(bay, lane)


## On a face of a tower beside the lane, if one can get from it onto the lane.
func _try_bay(lane: Lane, at: float) -> Dictionary:
	const FARTHEST: float = 130.0
	var beside := lane.get_point(at)
	var tried: Dictionary[int, bool] = {}
	for x in range(-1, 2):
		for z in range(-1, 2):
			for index in _cells.get(Vector2i(floori(beside.x / 100.0) + x, floori(beside.z / 100.0) + z), PackedInt32Array()):
				var tower := _owners[index]
				var box := _boxes[index]
				if tower < 0 or tried.has(tower) or box.size.y < 60.0 or minf(box.size.x, box.size.z) < 36.0:
					continue
				var up := clampf(beside.y + _random.randf_range(-14.0, 14.0), box.position.y + 14.0, box.end.y - 14.0)
				if absf(up - beside.y) > 30.0:
					continue
				tried[tower] = true
				for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
					var axis := 0 if side.x != 0.0 else 2
					var other := 2 - axis
					var on_wall := box.get_center()
					on_wall.y = up
					on_wall[axis] = box.end[axis] if side[axis] > 0.0 else box.position[axis]
					var reach := box.size[other] * 0.5 - 10.0
					on_wall[other] += clampf(beside[other] - on_wall[other], -reach, reach)
					var to := beside - on_wall
					if to.dot(side) < 18.0 or to.length() > FARTHEST or not _is_free(on_wall + side * 9.0, 6.0):
						continue
					var bay := {
						"place": Transform3D(Basis(Vector3.UP, atan2(side.x, side.z)), on_wall), "tower": tower,
						"stratum": lane.stratum, "outs": [], "ins": [],
					}
					_connect_bay(bay, lane)
					if not (bay["outs"] as Array).is_empty() or not (bay["ins"] as Array).is_empty():
						return bay
	return {}


func _connect_bay(bay: Dictionary, lane: Lane) -> void:
	var place: Transform3D = bay["place"]
	var at := _find_nearest(lane, place.origin)
	if is_nan(at) or (bay["outs"] as Array).any(func(ramp: Dictionary) -> bool: return ramp["to"] == lane) \
			or (bay["ins"] as Array).any(func(ramp: Dictionary) -> bool: return ramp["from"] == lane):
		return
	var out := place.basis.z
	var inside := place.origin - out * 5.0
	for far: float in [70.0, 110.0, 160.0]:
		var to := fposmod(at + far, lane.get_length()) if lane.is_ring else at + far
		if to < lane.get_length() - 5.0:
			var line := _bend(inside, out, lane.get_point(to), lane.get_direction(to))
			if _is_good_ramp(line, bay["tower"], 14.0):
				(bay["outs"] as Array).append({"to": lane, "to_at": to, "line": line})
				break
	for far: float in [70.0, 110.0, 160.0]:
		var from := fposmod(at - far, lane.get_length()) if lane.is_ring else at - far
		if from > 5.0:
			var line := _bend(lane.get_point(from), lane.get_direction(from), inside, -out)
			if _is_good_ramp(line, bay["tower"], 14.0):
				(bay["ins"] as Array).append({"from": lane, "at": from, "line": line})
				break


## Metres along a lane of the place nearest to a point, NAN when it is nowhere near.
func _find_nearest(lane: Lane, point: Vector3) -> float:
	var best := 170.0
	var at := NAN
	for i in range(0, lane.points.size(), 4):
		var away := lane.points[i].distance_to(point)
		if away < best:
			best = away
			at = lane.at[i]
	return at


# -- Who flies where --------------------------------------------------------

func _schedule() -> void:
	## Every joint is a node: where a ramp leaves a lane or joins it.
	var nodes: Array[Dictionary] = []
	var add_joint := func(lane: Lane, at: float) -> int:
		nodes.append({"lane": lane, "at": at, "ramps": []})
		lane.joints.append({"at": at, "node": nodes.size() - 1})
		return nodes.size() - 1
	for ramp in _ramps:
		var from: int = add_joint.call(ramp["from"], ramp["at"])
		(nodes[from]["ramps"] as Array).append({"ramp": ramp, "to": add_joint.call(ramp["to"], ramp["to_at"])})
	for b in _bays.size():
		for ramp: Dictionary in _bays[b]["outs"]:
			ramp["node"] = add_joint.call(ramp["to"], ramp["to_at"])
		for ramp: Dictionary in _bays[b]["ins"]:
			ramp["node"] = add_joint.call(ramp["from"], ramp["at"])
			nodes[ramp["node"]]["bay"] = b
			nodes[ramp["node"]]["bay_ramp"] = ramp
	for lane in lanes:
		lane.joints.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
		for i in lane.joints.size():
			nodes[lane.joints[i]["node"]]["next"] = lane.joints[(i + 1) % lane.joints.size()]["node"] \
					if lane.is_ring or i < lane.joints.size() - 1 else -1

	var sources: Array[Dictionary] = []
	for b in _bays.size():
		for ramp: Dictionary in _bays[b]["outs"]:
			sources.append({"bay": b, "ramp": ramp})
	var refused := 0
	var turn := 0
	while network.flights.size() < MOST_FLIGHTS and turn < sources.size() * 9:
		var source := sources[turn % sources.size()]
		turn += 1
		if not source.has("reach"):
			source["reach"] = _find_ways(nodes, source["ramp"]["node"])
		var goal := _choose_goal(source, nodes)
		if goal < 0:
			continue
		if not _add_flight(source, nodes, goal):
			refused += 1
	print("[ArteryPlanner] %d joints, %d sources, %d flights refused for want of room" % [nodes.size(), sources.size(), refused])


## Seconds to every node, and by which one gets there: Dijkstra with a heap.
func _find_ways(nodes: Array[Dictionary], from: int) -> Dictionary:
	var seconds := PackedFloat32Array()
	seconds.resize(nodes.size())
	seconds.fill(INF)
	var came := PackedInt32Array()
	came.resize(nodes.size())
	came.fill(-1)
	seconds[from] = 0.0
	var heap: Array[Vector2] = [Vector2(0.0, from)]
	while not heap.is_empty():
		var top := _pop(heap)
		var node := int(top.y)
		if top.x > seconds[node] + 0.001:
			continue
		var offers: Array[Vector2] = []
		var here := nodes[node]
		if here["next"] >= 0:
			offers.append(Vector2(_get_time_between(here["lane"], here["at"], nodes[here["next"]]["at"]), here["next"]))
		for ramp: Dictionary in here["ramps"]:
			offers.append(Vector2(_get_ramp_time(ramp["ramp"]["line"]), ramp["to"]))
		for offer in offers:
			var next := int(offer.y)
			if seconds[node] + offer.x < seconds[next] - 0.001:
				seconds[next] = seconds[node] + offer.x
				came[next] = node
				_push(heap, Vector2(seconds[next], next))
	return {"seconds": seconds, "came": came}


func _push(heap: Array[Vector2], entry: Vector2) -> void:
	heap.append(entry)
	var i := heap.size() - 1
	while i > 0 and heap[(i - 1) / 2].x > heap[i].x:
		var above := heap[(i - 1) / 2]
		heap[(i - 1) / 2] = heap[i]
		heap[i] = above
		i = (i - 1) / 2


func _pop(heap: Array[Vector2]) -> Vector2:
	var top := heap[0]
	var last: Vector2 = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	while true:
		var least := i
		for child: int in [i * 2 + 1, i * 2 + 2]:
			if child < heap.size() and heap[child].x < heap[least].x:
				least = child
		if least == i:
			return top
		var swapped := heap[least]
		heap[least] = heap[i]
		heap[i] = swapped
		i = least
	return top


func _get_time_between(lane: Lane, from: float, to: float) -> float:
	var seconds := lane.get_time(to) - lane.get_time(from)
	return seconds if seconds >= 0.0 else seconds + lane.times[-1]


func _get_ramp_time(line: PackedVector3Array) -> float:
	return _get_length(line) / (SPEED * 0.6)


## Mostly in the same stratum and not next door, one in three to another one. Up to a
## bay nobody goes to yet rather than to one that is full.
func _choose_goal(source: Dictionary, nodes: Array[Dictionary]) -> int:
	var seconds: PackedFloat32Array = source["reach"]["seconds"]
	var goals := PackedInt32Array()
	var weights := PackedFloat32Array()
	var home: Dictionary = _bays[source["bay"]]
	for node in nodes.size():
		if not nodes[node].has("bay") or seconds[node] > LONGEST_FLIGHT or seconds[node] < SHORTEST_FLIGHT:
			continue
		var bay: Dictionary = _bays[nodes[node]["bay"]]
		if bay["tower"] == home["tower"]:
			continue
		var weight := exp(-absf(seconds[node] - 95.0) / 90.0)
		if bay["stratum"] != home["stratum"]:
			weight = 1.4
		goals.append(node)
		weights.append(weight / (1.0 + float(bay.get("visits", 0)) * 1.5))
	return goals[_random.rand_weighted(weights)] if not goals.is_empty() else -1


func _add_flight(source: Dictionary, nodes: Array[Dictionary], goal: int) -> bool:
	var came: PackedInt32Array = source["reach"]["came"]
	var chain := PackedInt32Array([goal])
	while came[chain[0]] >= 0:
		chain.insert(0, came[chain[0]])
	## Legs: along a lane, or over a ramp.
	var path := PackedVector3Array()
	var clock := PackedFloat32Array()
	var stays: Array[Dictionary] = []
	_follow_ramp(path, clock, source["ramp"]["line"], 5.0, SPEED)
	for i in range(1, chain.size()):
		var a := nodes[chain[i - 1]]
		var b := nodes[chain[i]]
		var over: Array = (a["ramps"] as Array).filter(func(ramp: Dictionary) -> bool: return ramp["to"] == chain[i])
		if not over.is_empty():
			_follow_ramp(path, clock, over[0]["ramp"]["line"], SPEED, SPEED)
		else:
			_stay(stays, a["lane"], a["at"], b["at"], clock[-1])
			_follow_lane(path, clock, a["lane"], a["at"], b["at"])
	_follow_ramp(path, clock, nodes[goal]["bay_ramp"]["line"], SPEED, 5.0)
	if clock[-1] > LONGEST_FLIGHT:
		return false
	var leaves := _find_slot(stays)
	if is_nan(leaves):
		return false
	for stay in stays:
		(stay["lane"] as Lane).taken.append(stay)
	var bay: Dictionary = _bays[nodes[goal]["bay"]]
	bay["visits"] = int(bay.get("visits", 0)) + 1
	network.add_flight(_sample(path, clock), leaves, _bays[source["bay"]]["stratum"], bay["stratum"])
	return true


## On a lane from here to there. Over the start of a ring it is two of them: a round takes
## no whole number of periods.
func _stay(stays: Array[Dictionary], lane: Lane, from: float, to: float, enters: float) -> void:
	if to < from:
		stays.append({"lane": lane, "from": from, "to": lane.get_length(), "enters": enters})
		enters += lane.times[-1] - lane.get_time(from)
		from = 0.0
	elif not stays.is_empty() and stays[-1]["lane"] == lane and is_equal_approx(stays[-1]["to"], from):
		stays[-1]["to"] = to
		return
	stays.append({"lane": lane, "from": from, "to": to, "enters": enters})


func _follow_ramp(path: PackedVector3Array, clock: PackedFloat32Array, line: PackedVector3Array, from: float, to: float) -> void:
	var start := clock[-1] if not clock.is_empty() else 0.0
	var long := _get_length(line)
	var gone := 0.0
	var seconds := start
	for i in line.size():
		if i > 0:
			var step := line[i].distance_to(line[i - 1])
			gone += step
			## Off the pedal in the bend, and as fast as the lane where it joins it.
			var part := gone / long
			var speed := lerpf(from, to, part)
			if from > 20.0 and to > 20.0:
				speed = lerpf(SPEED, SPEED * 0.55, sin(part * PI))
			seconds += step / maxf(speed, 4.0)
		elif not path.is_empty():
			continue
		path.append(line[i])
		clock.append(seconds)


func _follow_lane(path: PackedVector3Array, clock: PackedFloat32Array, lane: Lane, from: float, to: float) -> void:
	var start := clock[-1]
	var goes_round := to < from
	var base := lane.get_time(from)
	var end := to + lane.get_length() if goes_round else to
	var metres := from
	while metres < end:
		metres = minf(metres + STEP, end)
		var wrapped := metres - lane.get_length() if metres > lane.get_length() else metres
		path.append(lane.get_point(wrapped))
		clock.append(start + lane.get_time(wrapped) - base + (lane.times[-1] if metres > lane.get_length() else 0.0))


## A time to leave at which nobody else is where this one joins a lane, or NAN.
func _find_slot(stays: Array[Dictionary]) -> float:
	const TRIES: int = 48
	var first := _random.randi_range(0, TRIES - 1)
	for k in TRIES:
		var leaves := PERIOD * ((k + first) % TRIES) / TRIES
		var is_free := true
		for stay in stays:
			var lane: Lane = stay["lane"]
			stay["phase"] = fposmod(leaves + float(stay["enters"]) - lane.get_time(stay["from"]), PERIOD)
			for other in lane.taken:
				if float(stay["from"]) > float(other["to"]) + 60.0 or float(other["from"]) > float(stay["to"]) + 60.0:
					continue
				var apart := absf(float(stay["phase"]) - float(other["phase"]))
				if minf(apart, PERIOD - apart) < HEADWAY:
					is_free = false
					break
			if not is_free:
				break
		if is_free:
			return leaves
	return NAN


## Where it is after every second.
func _sample(path: PackedVector3Array, clock: PackedFloat32Array) -> PackedVector3Array:
	var samples := PackedVector3Array()
	var i := 0
	for second in ceili(clock[-1]) + 1:
		var at := minf(second, clock[-1])
		while i < clock.size() - 2 and clock[i + 1] < at:
			i += 1
		samples.append(path[i].lerp(path[i + 1], clampf((at - clock[i]) / maxf(clock[i + 1] - clock[i], 0.001), 0.0, 1.0)))
	return samples


# -- What the game gets -----------------------------------------------------

func _write_down() -> void:
	for bay in _bays:
		if not (bay["outs"] as Array).is_empty() or int(bay.get("visits", 0)) > 0:
			network.bays.append(bay["place"])
	for i in portals.towers.size():
		for tower in _towers:
			if tower["id"] == portals.towers[i]:
				var half := _get_half(tower, portals.up[i])
				var is_along_x := portals.along_x[i] == 1
				var at: Vector3 = tower["position"] + Vector3(0.0, portals.up[i], 0.0)
				at[2 if is_along_x else 0] += portals.aside[i]
				network.portals.append(Transform3D(Basis(Vector3.UP, PI * 0.5 if is_along_x else 0.0), at))
				network.portal_depths.append((half.x if is_along_x else half.y) * 2.0)
	network.finish()

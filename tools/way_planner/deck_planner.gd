# =============================================================================
# deck_planner.gd — DeckPlanner: what one walks on over the ice, and where one flies
# there.
#
# Everything lies at WorldSystems.DECK_LEVEL: a promenade beside the ring line of the
# metro, a way out along every finger beside its tube, a square under every station,
# and from those bridges to the towers, a walk round the foot of each and on to the
# next. Straight bridges only, for the towers stand square to the map.
#
# Part of WayPlanner, which writes it all to data/ways/.
# =============================================================================
extends RefCounted
class_name DeckPlanner

const LEVEL: float = WorldSystems.DECK_LEVEL
const RING_RADIUS: float = HoverMetroSystem.BOULEVARD_RADIUS - 12.0
const RING_HALF: float = 5.0
const FINGER_HALF: float = 4.0
## Beside the tube, to the left as one goes out: the metro has the right.
const FINGER_ASIDE: float = -9.0
const FINGER_FROM: float = HoverMetroSystem.BOULEVARD_RADIUS + 17.0
const POINT_STEP: float = 12.0
const LOOP_STEP: float = 6.0
## Round the foot of a tower.
const APRON: float = 3.4
const BRIDGE: float = 4.0
const LONGEST_TO_WAY: float = 110.0
const LONGEST: float = 240.0
## Bridges this short are built even where one could walk round.
const SHORTCUT: float = 40.0
## Plates of different kinds overlap, so their tops do not lie in one plane.
const SINK: Array[float] = [0.015, 0.03, 0.045, 0.02, 0.01]

## The bus of the ring: over the metro, and down beside it to its dock.
const B2_RADIUS: float = HoverMetroSystem.BOULEVARD_RADIUS + 6.0
const B2_HEIGHT: float = 106.0
const B2_SHIFT: float = -6.5
const DOCK_BEHIND: float = 39.5
const CARS_HIGH: float = 114.0
const CARS_LOW: float = 62.0
const FINGER_CARS: float = 98.0
const FINGER_LANE: float = 12.5

var plates := DeckPlates.new()
var ways: Dictionary[String, WayLine] = {}
var airways: Dictionary[String, Airway] = {}

var _summit: Vector2
## Rect2 of the foot of every tower on the ice.
var _towers: Array[Rect2] = []


func _init(towers: Array[Dictionary]) -> void:
	_summit = HoverMetroSystem.SUMMIT_XZ
	for tower in towers:
		if not String(tower["district"]).begins_with("ICE"):
			continue
		var middle := Vector2(tower["position"].x, tower["position"].z)
		_towers.append(Rect2(middle - tower["footprint"] * 0.5, tower["footprint"]))


func plan(stations: Dictionary[MetroStation, Lift]) -> void:
	ways["ring_deck"] = _circle(WayLine.new(), RING_RADIUS, LEVEL)
	ways["ring_deck"].title = "RING PROMENADE"
	ways["ring_deck"].half_width = RING_HALF
	ways["ring_deck"].lamp_step = 34.0
	for finger in TubeNetworkSystem.FINGER_REACH.size():
		if TubeNetworkSystem.FINGER_REACH[finger] > 0.0:
			_plan_finger(finger)
	_plan_ring_airways()
	_plan_squares(stations)
	var bridged := _plan_bridges()
	_plan_pads()
	_plan_rails()
	_plan_piles()
	print("[DeckPlanner] %d plates, %d of %d towers bridged" % [plates.places.size(), bridged, _towers.size()])


# -- Ways -----------------------------------------------------------------

func _circle(line: WayLine, radius: float, height: float) -> WayLine:
	line.is_ring = true
	line.kind = WayLine.Kind.DECK
	var count := roundi(TAU * radius / POINT_STEP)
	for i in count:
		var point := _summit + Vector2.from_angle(TAU * i / count) * radius
		line.points.append(Vector3(point.x, height, point.y))
	return line


## On the map: `out` metres along a finger, `aside` to the right as one goes out.
func _on_finger(finger: int, out: float, aside: float) -> Vector2:
	var along := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
	return _summit + along * out + Vector2(-along.y, along.x) * aside


func _plan_finger(finger: int) -> void:
	var reach: float = TubeNetworkSystem.FINGER_REACH[finger]
	var way := WayLine.new()
	way.title = "%s WAY" % HoverMetroSystem.FINGER_NAMES[finger]
	way.kind = WayLine.Kind.DECK
	way.half_width = FINGER_HALF
	way.lamp_step = 30.0
	var count := roundi((reach - FINGER_FROM) / POINT_STEP)
	for i in count + 1:
		var point := _on_finger(finger, lerpf(FINGER_FROM, reach, float(i) / count), FINGER_ASIDE)
		way.points.append(Vector3(point.x, LEVEL, point.y))
	ways["finger_deck_%d" % finger] = way

	## Out on the right, back on the left, over everybody's heads.
	var air := Airway.new()
	air.title = "%s AIR" % HoverMetroSystem.FINGER_NAMES[finger]
	air.kind = WayLine.Kind.DECK
	air.is_ring = true
	air.lanes = PackedInt32Array([1])
	air.lane_aside = 0.0
	air.half_width = 2.0
	air.pace = 1.9
	var from := FINGER_FROM + 40.0
	var to := reach - 30.0
	air.cars = roundi((to - from) / 55.0)
	var straight := roundi((to - from) / POINT_STEP)
	var row := PackedVector2Array()
	for i in straight + 1:
		row.append(Vector2(lerpf(from, to, float(i) / straight), FINGER_LANE))
	for i in range(1, 6):
		row.append(Vector2(to, 0.0) + Vector2.from_angle(PI * 0.5 - PI * i / 6.0) * FINGER_LANE)
	for i in straight + 1:
		row.append(Vector2(lerpf(to, from, float(i) / straight), -FINGER_LANE))
	for i in range(1, 6):
		row.append(Vector2(from, 0.0) + Vector2.from_angle(-PI * 0.5 - PI * i / 6.0) * FINGER_LANE)
	for place in WayPlanner.respace(row, LOOP_STEP):
		var point := _on_finger(finger, place.x, place.y)
		air.points.append(Vector3(point.x, FINGER_CARS, point.y))
	airways["air_finger_%d" % finger] = air


func _plan_ring_airways() -> void:
	var b2 := _circle(Airway.new(), B2_RADIUS, B2_HEIGHT) as Airway
	b2.title = "B2 AIR"
	b2.bus_line = "B2  ICE RING"
	b2.lanes = PackedInt32Array([1])
	b2.lane_aside = 0.0
	b2.half_width = 2.0
	b2.buses = 7
	b2.pace = 1.6
	for finger in HoverMetroSystem.SPOKE_COUNT:
		var along := TAU * finger / HoverMetroSystem.SPOKE_COUNT * B2_RADIUS - DOCK_BEHIND
		b2.add_dock(HoverMetroSystem.FINGER_NAMES[finger], 1, fposmod(along, b2.get_length()), B2_SHIFT, B2_HEIGHT - LEVEL - Dock.STEP)
	airways["air_b2"] = b2
	for is_high: bool in [true, false]:
		var air := _circle(Airway.new(), HoverMetroSystem.BOULEVARD_RADIUS, CARS_HIGH if is_high else CARS_LOW) as Airway
		air.title = "RING AIR %s" % ("HIGH" if is_high else "LOW")
		air.lane_aside = 8.0 if is_high else 6.5
		air.half_width = air.lane_aside + 2.0
		air.cars = 26 if is_high else 20
		air.pace = 1.8 if is_high else 1.4
		airways["air_ring_high" if is_high else "air_ring_low"] = air


# -- Under the stations ---------------------------------------------------

func _plan_squares(stations: Dictionary[MetroStation, Lift]) -> void:
	for station in stations:
		var lift := stations[station]
		if lift == null or station.position.y > 200.0:
			continue
		if is_equal_approx(station.position.y, 92.0):
			var finger := roundi((station.position - Vector3(_summit.x, 0.0, _summit.y)).signed_angle_to(Vector3.RIGHT, Vector3.UP) / TAU * 6.0)
			finger = posmod(finger, 6)
			var is_open_bay: bool = TubeNetworkSystem.FINGER_REACH[finger] <= 0.0
			_add_rect(DeckPlates.Kind.SQUARE, station.transform, -4.0 if is_open_bay else -17.2, 9.4, -4.0, 28.4)
			_add_rect(DeckPlates.Kind.SQUARE, station.transform, -9.0, 9.4, 28.0, 47.0)
			if not is_open_bay:
				## Beside the square, not through it.
				var lift_place := station.transform * Transform3D(Basis.IDENTITY, Vector3(-14.4, 0.0, 28.4 + Lift.HALF + 0.3))
				lift_place.origin.y = LEVEL
				plates.lifts.append(lift_place)
		elif lift.rise > 30.0 and lift.position.y < 60.0 or lift.position.y > LEVEL - 1.0 and lift.position.y < LEVEL + 1.0:
			_add_rect(DeckPlates.Kind.SQUARE, station.transform, -13.4, 4.4, 36.0, 48.0)
	## Piers, square to the bus that comes down beside them.
	var b2 := airways["air_b2"]
	for i in b2.dock_at.size():
		_add_rect(DeckPlates.Kind.DOCK, b2.place_berth(i), HoverBus.HALF_WIDTH + 0.06, HoverBus.HALF_WIDTH + 6.0, -9.5, 7.5)
	## Where the tube stops farther out.
	for finger in TubeNetworkSystem.FINGER_REACH.size():
		var out := TubeNetworkSystem.STATION_FIRST_M + TubeNetworkSystem.STATION_STEP_M
		while out <= TubeNetworkSystem.FINGER_REACH[finger] - 40.0:
			var middle := _on_finger(finger, out, -1.3)
			var along := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
			_add(DeckPlates.Kind.SQUARE, middle, along, Vector2(9.4, 9.0))
			out += TubeNetworkSystem.STATION_STEP_M


## In the terms of a station: metres to its right and behind it.
func _add_rect(kind: DeckPlates.Kind, station: Transform3D, from_x: float, to_x: float, from_z: float, to_z: float) -> void:
	var place := station * Transform3D(Basis.IDENTITY, Vector3((from_x + to_x) * 0.5, 0.0, (from_z + to_z) * 0.5))
	place.origin.y = LEVEL - SINK[kind]
	plates.add(kind, place, Vector2(to_x - from_x, to_z - from_z))


## `size` is across and along `along`.
func _add(kind: DeckPlates.Kind, middle: Vector2, along: Vector2, size: Vector2) -> void:
	var basis := Basis.looking_at(Vector3(along.x, 0.0, along.y), Vector3.UP)
	plates.add(kind, Transform3D(basis, Vector3(middle.x, LEVEL - SINK[kind], middle.y)), size)


# -- To the towers --------------------------------------------------------

## The shortest net of bridges that reaches every tower it can, and a few more.
func _plan_bridges() -> int:
	var offers: Array[Dictionary] = []
	for i in _towers.size():
		var to_way := _find_way_to(i)
		if not to_way.is_empty():
			offers.append(to_way)
		for j in range(i + 1, _towers.size()):
			var between := _find_between(i, j)
			if not between.is_empty():
				offers.append(between)
	offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["long"] < b["long"])
	## Towers of one net carry the same number; 0 is the one with the ways in it.
	var net := PackedInt32Array()
	for i in _towers.size() + 1:
		net.append(i)
	var chosen: Array[Dictionary] = []
	for offer in offers:
		var a := net[offer["from"]]
		var b := net[offer["to"]]
		if a == b and offer["long"] > SHORTCUT:
			continue
		chosen.append(offer)
		if a != b:
			for i in net.size():
				if net[i] == maxi(a, b):
					net[i] = mini(a, b)
	var count := 0
	for i in _towers.size():
		if net[i + 1] == 0:
			count += 1
			_add_apron(_towers[i])
			_add_doors(_towers[i])
	for offer in chosen:
		if net[offer["to"]] == 0:
			var from: Vector2 = offer["a"]
			var to: Vector2 = offer["b"]
			_add(DeckPlates.Kind.BRIDGE, (from + to) * 0.5, (to - from).normalized(), Vector2(BRIDGE, from.distance_to(to)))
	return count


func _add_apron(tower: Rect2) -> void:
	var outer := tower.grow(APRON)
	for side: float in [-1.0, 1.0]:
		var middle := tower.get_center() + Vector2(0.0, side * (tower.size.y + APRON) * 0.5)
		_add(DeckPlates.Kind.APRON, middle, Vector2(1.0, 0.0), Vector2(APRON + 0.1, outer.size.x))
		middle = tower.get_center() + Vector2(side * (tower.size.x + APRON) * 0.5, 0.0)
		_add(DeckPlates.Kind.APRON, middle, Vector2(0.0, 1.0), Vector2(APRON + 0.1, tower.size.y))


## From the nearest point of a way to the walk round the tower.
func _find_way_to(i: int) -> Dictionary:
	var apron := _towers[i].grow(APRON - 1.0)
	var best := {}
	var least := LONGEST_TO_WAY
	for title in ways:
		var way := ways[title]
		if way.kind != WayLine.Kind.DECK or way is Airway:
			continue
		for along in range(8, int(way.get_length()) - 8, 4):
			var on_way := way.get_point(along)
			var from := Vector2(on_way.x, on_way.z)
			if absf(from.x - apron.get_center().x) > 190.0 or absf(from.y - apron.get_center().y) > 190.0:
				continue
			var to := from.clamp(apron.position, apron.end)
			var long := from.distance_to(to)
			if long < least and _is_free(from, to, i, -1) and not _is_at_a_dock(from, to):
				least = long
				best = {"from": 0, "to": i + 1, "long": long, "a": from, "b": to}
	return best


## Straight across from one tower to another where they face each other.
func _find_between(i: int, j: int) -> Dictionary:
	var a := _towers[i].grow(APRON - 1.0)
	var b := _towers[j].grow(APRON - 1.0)
	for axis in 2:
		var other := 1 - axis
		var from := maxf(a.position[other], b.position[other]) + BRIDGE * 0.5
		var to := minf(a.end[other], b.end[other]) - BRIDGE * 0.5
		if from > to:
			continue
		var is_first := a.position[axis] < b.position[axis]
		var start: float = (a if is_first else b).end[axis]
		var end: float = (b if is_first else a).position[axis]
		if end - start > LONGEST or end < start:
			continue
		var p := Vector2.ZERO
		var q := Vector2.ZERO
		p[axis] = start
		q[axis] = end
		p[other] = (from + to) * 0.5
		q[other] = p[other]
		if _is_free(p, q, i, j) and not _is_at_a_dock(p, q):
			return {"from": i + 1, "to": j + 1, "long": end - start, "a": p, "b": q}
	return {}


## Nothing but the two it joins stands in the way of a bridge.
func _is_free(from: Vector2, to: Vector2, i: int, j: int) -> bool:
	for k in _towers.size():
		if k == i or k == j:
			continue
		var tower := _towers[k].grow(BRIDGE * 0.5 + 0.5)
		for part in 25:
			if tower.has_point(from.lerp(to, part / 24.0)):
				return false
	return true


## The bus of the ring comes down there.
func _is_at_a_dock(from: Vector2, to: Vector2) -> bool:
	for finger in HoverMetroSystem.SPOKE_COUNT:
		var angle := TAU * finger / HoverMetroSystem.SPOKE_COUNT - DOCK_BEHIND / B2_RADIUS
		var berth := _summit + Vector2.from_angle(angle) * (B2_RADIUS - B2_SHIFT)
		if Geometry2D.get_closest_point_to_segment(berth, from, to).distance_to(berth) < 18.0:
			return true
	return false


# -- Where hovers stand ---------------------------------------------------

## Beside a way, on the side away from the trains, where there is room.
func _plan_pads() -> void:
	const STEP: float = 420.0
	const PAD: Vector2 = Vector2(6.4, 8.4)
	for title in ways:
		var way := ways[title]
		var side := 1.0 if way.is_ring else -1.0
		var along := 90.0
		while along < way.get_length() - 60.0:
			var place := way.place(along, side * (way.half_width + PAD.x * 0.5 - 0.2))
			var middle := Vector2(place.origin.x, place.origin.z)
			if _towers.all(func(tower: Rect2) -> bool: return not tower.grow(APRON + 4.8).has_point(middle)) \
					and _is_clear_of_plates(place.origin, 5.2):
				var ahead := -place.basis.z
				_add(DeckPlates.Kind.PAD, middle, Vector2(ahead.x, ahead.z), PAD)
				along += STEP
			else:
				along += 12.0


func _is_clear_of_plates(point: Vector3, margin: float) -> bool:
	for i in plates.places.size():
		if plates.get_room_beside(i, point) < margin:
			return false
	return true


# -- Railings, piles, doors -----------------------------------------------

func _plan_rails() -> void:
	for title in ways:
		var way := ways[title]
		if way is Airway:
			continue
		for side: float in [-1.0, 1.0]:
			_add_rail(way.get_length(), func(along: float) -> Transform3D:
					return way.place(along, side * (way.half_width - 0.06)) * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3.ZERO), way, -1)
		if not way.is_ring:
			for end: float in [0.0, way.get_length()]:
				var out := 1.0 if end > 0.0 else -1.0
				_add_rail(way.half_width * 2.0, func(along: float) -> Transform3D:
						return way.place(end, along - way.half_width) * Transform3D(Basis(Vector3.UP, 0.0 if out > 0.0 else PI), Vector3.ZERO), way, -1)
	for i in plates.places.size():
		if plates.kinds[i] == DeckPlates.Kind.PAD:
			continue
		var half := plates.sizes[i] * 0.5
		for turn in 4:
			var is_end := turn % 2 == 0
			var long := half.x * 2.0 if is_end else half.y * 2.0
			var out := half.y if is_end else half.x
			var facing := Basis(Vector3.UP, turn * PI * 0.5)
			_add_rail(long, func(along: float) -> Transform3D:
					return plates.places[i] * Transform3D(facing, facing * Vector3(along - long * 0.5, 0.0, -out + 0.06)), null, i)


## Along an edge of that length: `place` gives a point on it, -Z out over nothing.
func _add_rail(long: float, place: Callable, but: WayLine, but_plate: int) -> void:
	const GRAIN: float = 0.5
	const LONGEST_PIECE: float = 10.0
	var from := NAN
	var count := ceili(long / GRAIN)
	for i in count + 1:
		var along := minf((i + 0.5) * GRAIN, long)
		var at: Transform3D = place.call(along)
		var is_open := i == count or _is_floor(at * Vector3(0.0, 0.0, -0.4), but, but_plate) \
				or _is_berth_door(at.origin) or _is_lift_door(at.origin)
		if not is_open and is_nan(from):
			from = i * GRAIN
		if not is_nan(from) and (is_open or i * GRAIN - from >= LONGEST_PIECE):
			var to := minf(i * GRAIN, long)
			if to - from > 0.3:
				plates.rails.append((place.call(from) as Transform3D).origin)
				plates.rails.append((place.call(to) as Transform3D).origin)
			from = NAN if is_open else to


## Whether one stands on something there, or before a wall.
func _is_floor(point: Vector3, but: WayLine, but_plate: int) -> bool:
	for tower in _towers:
		if tower.has_point(Vector2(point.x, point.z)):
			return true
	for plate in plates.get_near(point):
		if plate != but_plate and plates.get_room_beside(plate, point) < 0.0:
			return true
	for title in ways:
		var way := ways[title]
		if way != but and not way is Airway and WayMap.get_room_beside(way, point) < 0.0:
			return true
	return false


## Where the doors of the bus of the ring come to stand.
func _is_berth_door(point: Vector3) -> bool:
	var b2 := airways["air_b2"]
	for i in b2.dock_at.size():
		var at := b2.place(b2.dock_at[i], b2.dock_shift[i]).affine_inverse() * point
		if absf(at.x) < 3.0 and (absf(at.z - HoverBus.DOORS[0]) < 0.95 or absf(at.z - HoverBus.DOORS[1]) < 0.95):
			return true
	return false


func _is_lift_door(point: Vector3) -> bool:
	for place in plates.lifts:
		var at := place.affine_inverse() * point
		if absf(at.x) < Lift.DOOR_WIDTH * 0.5 + 0.2 and at.z < 0.0 and at.z > -Lift.HALF - 1.0:
			return true
	return false


func _plan_piles() -> void:
	const EVERY: float = 42.0
	for title in ways:
		var way := ways[title]
		if way is Airway:
			continue
		var count := roundi(way.get_length() / EVERY)
		for i in count:
			_add_pile(way.get_point((i + 0.5) * way.get_length() / count))
	for i in plates.places.size():
		var half := plates.sizes[i] * 0.5
		match plates.kinds[i]:
			DeckPlates.Kind.SQUARE:
				for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					_add_pile(plates.places[i] * Vector3(corner.x * (half.x - 2.0), 0.0, corner.y * (half.y - 2.0)))
			DeckPlates.Kind.BRIDGE:
				var count := floori(half.y * 2.0 / EVERY)
				for k in count:
					_add_pile(plates.places[i] * Vector3(0.0, 0.0, ((k + 1.0) / (count + 1.0) - 0.5) * half.y * 2.0))


## Not in the way of those who fly below, nor under a tower.
func _add_pile(top: Vector3) -> void:
	var on_map := Vector2(top.x, top.z)
	var away := absf(on_map.distance_to(_summit) - HoverMetroSystem.BOULEVARD_RADIUS)
	if absf(away - airways["air_ring_low"].lane_aside) < 2.8:
		return
	for tower in _towers:
		if tower.grow(1.0).has_point(on_map):
			return
	plates.piles.append(Vector3(top.x, LEVEL - 1.0, top.z))


func _add_doors(tower: Rect2) -> void:
	var middle := tower.get_center()
	for turn in 4:
		var out := Vector2.from_angle(turn * PI * 0.5)
		var on_wall := middle + out * tower.size * 0.5
		plates.doors.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(on_wall.x, LEVEL, on_wall.y)))

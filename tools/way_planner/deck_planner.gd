# =============================================================================
# deck_planner.gd — DeckPlanner: what one walks on between the towers in one stratum.
#
# DOGGERLAND, over the ice, at the feet of the towers: a promenade beside the ring line
# of the metro, a way out along every finger beside its tube, a square under every
# station. THE MANIFOLD, beside the ring of the tube: a ring through the core, squares at
# the three stations of M3 and a bus from one to the other. THE GLARE, over the second
# clouds: a horseshoe that binds the towers round Maruyama, and a terrace at the head of every
# shaft.
#
# From those lead bridges to the towers, a walk round each and on to the next. Straight
# bridges only, for the towers stand square to the map, and none through the helix that
# winds round Maruyama.
#
# Part of WayPlanner, which writes it all to data/ways/.
# =============================================================================
extends RefCounted
class_name DeckPlanner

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
const LEAST_BRIDGE: float = 0.7
## Of a hall and of a balcony beside a horseshoe: along the deck, and out from it.
const HALL: Vector2 = Vector2(30.0, 10.0)
const BALCONY: Vector2 = Vector2(17.0, 7.0)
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

## In the upper strata.
const MANIFOLD_RADIUS: float = 237.0
const SKY_FINGERS: Array[int] = [0, 2, 5]
## The stops of the tube and the metro up there take that much round them.
const AT_A_STOP: float = 24.0
const SQUARE_HALF: float = 6.5
const SQUARE_LONG: float = 52.0
## Over the decks of the Manifold: under M3, over everybody's heads.
const B3_OVER: float = 23.5
## Beyond the end of a square the bus turns round, metres from Maruyama.
const B3_TURN: float = 1627.0
const B3_DOCK: float = 1611.0
## Where a tube stops: across and along the way it comes in, and how far that lies over the
## edge of what it is beside.
const PIER: Vector2 = Vector2(15.0, 12.0)
const PIER_OVERLAP: float = 0.5
## On it, across: under the bell people get in at, and before the mouth they come out of.
const PIER_BELL: float = -3.7
const PIER_MOUTH: float = 3.9
const B3_CORE_DOCKS: Dictionary[int, String] = {60: "MARUYAMA SOUTH", 180: "MARUYAMA WEST", 268: "MARUYAMA NORTH"}

var plates := DeckPlates.new()
## What stands on it, if it is a horseshoe.
var dress := HorseshoePlan.new()
var ways: Dictionary[String, WayLine] = {}
var airways: Dictionary[String, Airway] = {}

var level: float

var _summit: Vector2
## What every tower of this level measures there. Over the ice, those that stand on it.
var _towers: Array[Rect2] = []
## Those of them a horseshoe binds: the walk round them is that much wider.
var _bound: Array[Rect2] = []
## The one that hangs at this height, or nothing.
var _shoe: Dictionary = {}
## Towers of this level that have grown up to it. No deck leads to them: they are only in the way.
var _grown: Array[Rect2] = []
## Stops of the tube and landings of lifts a deck leads up to: { at, reach }. There is a
## floor there that is not in the plan.
var _stops: Array[Dictionary] = []
## Of the metro and of the tube, and its stops.
var _lift_shafts: PackedVector3Array = PackedVector3Array()
var _lamps: PackedVector3Array = PackedVector3Array()
## Null in Doggerland: the helix does not come down that far.
var _helix: ArteryPlanner = null


func _init(towers: Array[Dictionary], layout: CityLayout, at_level: float = WorldSystems.DECK_LEVEL,
		helix: ArteryPlanner = null) -> void:
	level = at_level
	_helix = helix
	_summit = HoverMetroSystem.SUMMIT_XZ
	for finger in SKY_FINGERS:
		var tube := _on_finger(finger, ShaftSystem.MANIFOLD_RING_RADIUS, -ShaftSystem.SHAFT_ASIDE_M)
		_lift_shafts.append(Vector3(tube.x, level, tube.y))
	if level == WorldSystems.DECK_LEVEL:
		for finger in ShaftSystem.FINGER_REACH.size():
			for dist in ShaftSystem.get_finger_stops(finger):
				var stop := _on_finger(finger, dist, 0.0)
				_lift_shafts.append(Vector3(stop.x, level, stop.y))
	var growth := load(TowerGrowth.PATH) as TowerGrowth
	for shoe in Horseshoe.SHOES:
		if shoe["level"] == level:
			_shoe = shoe
	for tower in towers:
		var footprint: Vector2 = tower["footprint"]
		var middle := Vector2(tower["position"].x, tower["position"].z)
		if level == WorldSystems.DECK_LEVEL:
			if String(tower["district"]).begins_with("ICE"):
				_towers.append(Rect2(middle - footprint * 0.5, footprint))
			continue
		for part: Dictionary in layout._build_mass_parts(Vector3(footprint.x, tower["height"], footprint.y), tower["foundation"]):
			var size: Vector3 = part["size"]
			var up := level - (tower["position"] as Vector3).y - (part["pos"] as Vector3).y
			var is_here := absf(up) < size.y * 0.5 - 6.0
			var is_bound: bool = not _shoe.is_empty() and (_shoe["towers"] as Dictionary).has(tower["id"]) and part["name"] == "UpperMass"
			if part["name"] in ["MainMass", "TechBand", "UpperMass"] and (is_here or is_bound):
				var walls := Rect2(middle - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z))
				_towers.append(walls)
				if is_bound:
					_bound.append(walls)
			elif part["name"] == "UpperMass" and growth.has(tower["id"]) and growth.walls[tower["id"]] > level \
					and (tower["position"] as Vector3).y + float(tower["height"]) < level:
				var wide := size.x + TowerGrowth.REACH * 2.0
				_grown.append(Rect2(middle - Vector2.ONE * wide * 0.5, Vector2.ONE * wide))


func plan_doggerland(stations: Dictionary[MetroStation, Lift]) -> void:
	ways["ring_deck"] = _circle(WayLine.new(), RING_RADIUS, level)
	ways["ring_deck"].title = "RING PROMENADE"
	ways["ring_deck"].half_width = RING_HALF
	ways["ring_deck"].lamp_step = 34.0
	for finger in ShaftSystem.FINGER_REACH.size():
		if ShaftSystem.FINGER_REACH[finger] > 0.0:
			_plan_finger(finger)
	_plan_ring_airways()
	_plan_squares(stations)
	for station in stations:
		if stations[station] != null:
			_lift_shafts.append(stations[station].transform.origin)
	_finish("Doggerland")


func plan_manifold(stations: Dictionary[MetroStation, Lift]) -> void:
	_add_ring("manifold_ring", "MANIFOLD RING", MANIFOLD_RADIUS, RING_HALF, 30.0)
	var asides: Dictionary[int, float] = {}
	for station in stations:
		if station.position.y < 1000.0:
			continue
		## In from the landing before the lift, whose far side is open there.
		var landing := stations[station].transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, HoverMetroSystem.LANDING_AT))
		_stops.append({"at": Vector2(landing.origin.x, landing.origin.z), "reach": 3.1})
		## Along the finger, as the bus beside it flies, and not a degree off with the ring.
		var finger := posmod(roundi(Vector2(landing.origin.x - _summit.x, landing.origin.z - _summit.y).angle() / TAU * 6.0), 6)
		var out := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
		var inward := Vector3(-out.x, 0.0, -out.y)
		var from := landing.origin + inward * 2.25
		_add_square("sky_square_%d" % finger, "SKY %s" % HoverMetroSystem.FINGER_NAMES[finger], from, inward)
		var middle := from + inward * SQUARE_LONG * 0.5
		asides[finger] = Vector2(middle.x - _summit.x, middle.z - _summit.y).dot(Vector2.from_angle(TAU * finger / 6.0 + PI * 0.5))
	_plan_b3(asides)
	_link_shaft()
	_finish("the Manifold")


func plan_glare() -> void:
	_add_horseshoe(24.0)
	for finger in SKY_FINGERS:
		var out := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
		var on_map := _summit + out * (ShaftSystem.MANIFOLD_RING_RADIUS - ShaftGate.PLATFORM_HALF - 0.14) \
				+ out.orthogonal() * ShaftSystem.SHAFT_ASIDE_M
		_stops.append({"at": on_map + out * (ShaftGate.PLATFORM_HALF + 0.14), "reach": 3.6})
		_add_square("glare_head_%d" % finger, "GLARE HEAD %d" % finger, Vector3(on_map.x, level, on_map.y), Vector3(-out.x, 0.0, -out.y))
	_link_shaft()
	_finish("the Glare")


## A horseshoe that hangs at a height of its own, and nothing else.
func plan_horseshoe() -> void:
	_add_horseshoe(24.0)
	_finish(_shoe["title"])


## What another planner has laid at another height belongs to this stratum as well.
func absorb(other: DeckPlanner) -> void:
	plates.absorb(other.plates)
	dress.absorb(other.dress)
	for title in other.ways:
		ways[title] = other.ways[title]


func _finish(name: String) -> void:
	var bridged := _plan_bridges()
	_plan_pads()
	_plan_rails()
	_plan_stalls()
	## Last, so that nothing else has to move for them; then the railings open there.
	_plan_piers()
	if not _shoe.is_empty():
		_plan_dress(ways[_shoe["key"]])
	plates.rails.clear()
	_plan_rails()
	_plan_piles()
	print("[DeckPlanner] %s: %d plates, %d of %d towers bridged, %d stalls" % [
		name, plates.places.size(), bridged, _towers.size(), plates.stalls.size()])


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
	var reach: float = ShaftSystem.FINGER_REACH[finger]
	var way := WayLine.new()
	way.title = "%s WAY" % HoverMetroSystem.FINGER_NAMES[finger]
	way.kind = WayLine.Kind.DECK
	way.half_width = FINGER_HALF
	way.lamp_step = 30.0
	var count := roundi((reach - FINGER_FROM) / POINT_STEP)
	for i in count + 1:
		var point := _on_finger(finger, lerpf(FINGER_FROM, reach, float(i) / count), FINGER_ASIDE)
		way.points.append(Vector3(point.x, level, point.y))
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
		b2.add_dock(HoverMetroSystem.FINGER_NAMES[finger], 1, fposmod(along, b2.get_length()), B2_SHIFT, B2_HEIGHT - level - Dock.STEP)
	airways["air_b2"] = b2
	for is_high: bool in [true, false]:
		var air := _circle(Airway.new(), HoverMetroSystem.BOULEVARD_RADIUS, CARS_HIGH if is_high else CARS_LOW) as Airway
		air.title = "RING AIR %s" % ("HIGH" if is_high else "LOW")
		air.lane_aside = 8.0 if is_high else 6.5
		air.half_width = air.lane_aside + 2.0
		air.cars = 26 if is_high else 20
		air.pace = 1.8 if is_high else 1.4
		airways["air_ring_high" if is_high else "air_ring_low"] = air


# -- In the upper strata --------------------------------------------------

func _add_ring(key: String, title: String, radius: float, half_width: float, lamp_step: float) -> void:
	ways[key] = _circle(WayLine.new(), radius, level)
	ways[key].title = title
	ways[key].half_width = half_width
	ways[key].lamp_step = lamp_step


## Along the inner side of the towers it binds, open where the gap between them is widest.
func _add_horseshoe(lamp_step: float) -> void:
	var around: Vector2 = _shoe["middle"]
	var half: float = _shoe["half"]
	var is_ring: bool = _shoe.get("is_ring", false)
	## By angle: where the wall nearest to the middle is.
	var inner: Array[Vector2] = []
	for walls in _bound:
		var nearest := around.clamp(walls.position, walls.end).distance_to(around)
		inner.append(Vector2(fposmod((walls.get_center() - around).angle(), TAU), nearest - half - 0.6))
	inner.sort()
	var mouth := 0
	var widest := 0.0
	for i in inner.size():
		var gap := fposmod(inner[(i + 1) % inner.size()].x - inner[i].x, TAU)
		if gap > widest:
			widest = gap
			mouth = i
	var line: Array[Vector2] = []
	for i in inner.size():
		var at := inner[(mouth + 1 + i) % inner.size()]
		if not line.is_empty() and at.x < line[-1].x:
			at.x += TAU
		line.append(at)
	var from := line[0].x - Horseshoe.OVERHANG / line[0].y
	var to := line[-1].x + Horseshoe.OVERHANG / line[-1].y
	if is_ring:
		line.append(line[0] + Vector2(TAU, 0.0))
		from = line[0].x
		to = line[-1].x
	var way := WayLine.new()
	way.title = _shoe["title"]
	way.kind = WayLine.Kind.DECK
	way.is_ring = is_ring
	way.half_width = half
	way.lamp_step = lamp_step
	var count := roundi((to - from) * line[0].y / POINT_STEP)
	for i in (count if is_ring else count + 1):
		var angle := lerpf(from, to, float(i) / count)
		var radius := line[0].y if angle < line[0].x else line[-1].y
		for k in line.size() - 1:
			if angle >= line[k].x and angle <= line[k + 1].x:
				radius = lerpf(line[k].y, line[k + 1].y, smoothstep(line[k].x, line[k + 1].x, angle))
		var point := around + Vector2.from_angle(angle) * radius
		way.points.append(Vector3(point.x, level, point.y))
	ways[_shoe["key"]] = way


## A short wide way, with landing pads at its far end.
func _add_square(key: String, title: String, from: Vector3, along: Vector3) -> void:
	var way := WayLine.new()
	way.title = title
	way.kind = WayLine.Kind.DECK
	way.half_width = SQUARE_HALF
	way.lamp_step = 17.0
	for i in 6:
		var point := from + along * SQUARE_LONG * i / 5.0
		way.points.append(Vector3(point.x, level, point.z))
	ways[key] = way
	var beyond := from + along * (SQUARE_LONG + 4.0)
	for side: float in [-3.3, 3.3]:
		var middle := beyond + along.cross(Vector3.UP) * side
		_add(DeckPlates.Kind.PAD, Vector2(middle.x, middle.z), Vector2(along.x, along.z), Vector2(6.4, 8.4))


## Out to one square, round behind it, back, on along the ring and out to the next. It
## keeps the squares and the ring to its right, where its doors are.
func _plan_b3(asides: Dictionary[int, float]) -> void:
	const BESIDE: float = HoverBus.HALF_WIDTH + 0.06
	const CORNER: float = 34.0
	var core := MANIFOLD_RADIUS + RING_HALF + BESIDE
	var line := PackedVector2Array()
	for k in SKY_FINGERS.size():
		var finger := SKY_FINGERS[k]
		var out_at := asides[finger] - SQUARE_HALF - BESIDE
		var in_at := asides[finger] + SQUARE_HALF + BESIDE
		var angle := TAU * finger / HoverMetroSystem.SPOKE_COUNT
		_curve(line, _summit + Vector2.from_angle(angle + (out_at - CORNER) / core) * core, _on_finger(finger, core, out_at), _on_finger(finger, core + CORNER, out_at))
		for r in range(int(core + CORNER) + 20, int(B3_TURN), 20):
			line.append(_on_finger(finger, r, out_at))
		for i in 9:
			var half_turn := Vector2.from_angle(-PI * 0.5 + PI * i / 8.0) * (in_at - out_at) * 0.5
			line.append(_on_finger(finger, B3_TURN + half_turn.x, (out_at + in_at) * 0.5 + half_turn.y))
		for r in range(int(B3_TURN) - 10, int(core + CORNER), -20):
			line.append(_on_finger(finger, r, in_at))
		_curve(line, _on_finger(finger, core + CORNER, in_at), _on_finger(finger, core, in_at), _summit + Vector2.from_angle(angle + (in_at + CORNER) / core) * core)
		var next := TAU * SKY_FINGERS[(k + 1) % 3] / HoverMetroSystem.SPOKE_COUNT + (TAU if k == 2 else 0.0)
		var from := angle + (in_at + CORNER) / core
		var to := next + (asides[SKY_FINGERS[(k + 1) % 3]] - SQUARE_HALF - BESIDE - CORNER) / core
		for i in range(1, int((to - from) * core / 12.0)):
			line.append(_summit + Vector2.from_angle(from + i * 12.0 / core) * core)
	var b3 := Airway.new()
	b3.title = "B3 AIR"
	b3.bus_line = "B3  MANIFOLD"
	b3.kind = WayLine.Kind.DECK
	b3.is_ring = true
	b3.lanes = PackedInt32Array([1])
	b3.lane_aside = 0.0
	b3.half_width = 2.0
	b3.buses = 6
	b3.pace = 2.1
	for point in WayPlanner.respace(line, LOOP_STEP):
		b3.points.append(Vector3(point.x, level + B3_OVER, point.y))
	for finger in SKY_FINGERS:
		var at := _on_finger(finger, B3_DOCK, asides[finger] - SQUARE_HALF - BESIDE)
		b3.add_dock("SKY %s" % HoverMetroSystem.FINGER_NAMES[finger], 1, b3.find(Vector3(at.x, 0.0, at.y)), 0.0, B3_OVER - Dock.STEP)
	for degree: int in B3_CORE_DOCKS:
		var at := _summit + Vector2.from_angle(deg_to_rad(degree)) * core
		b3.add_dock(B3_CORE_DOCKS[degree], 1, b3.find(Vector3(at.x, 0.0, at.y)), 0.0, B3_OVER - Dock.STEP)
	airways["air_b3"] = b3


func _curve(line: PackedVector2Array, from: Vector2, corner: Vector2, to: Vector2) -> void:
	for i in 9:
		var part := i / 8.0
		line.append(from.lerp(corner, part).lerp(corner.lerp(to, part), part))


## From the walk round Maruyama over to the stop of its shaft.
func _link_shaft() -> void:
	var tower := _towers[0]
	var from := Vector2(tower.end.x + APRON - 1.0, ShaftSystem.HUB_SHAFT_XZ.y)
	var to := Vector2(ShaftSystem.HUB_SHAFT_XZ.x - ShaftGate.PLATFORM_HALF + 0.1, from.y)
	_add(DeckPlates.Kind.BRIDGE, (from + to) * 0.5, Vector2(1.0, 0.0), Vector2(BRIDGE, from.distance_to(to)))
	_stops.append({"at": ShaftSystem.HUB_SHAFT_XZ, "reach": 3.8})


# -- Under the stations ---------------------------------------------------

func _plan_squares(stations: Dictionary[MetroStation, Lift]) -> void:
	for station in stations:
		var lift := stations[station]
		if lift == null or station.position.y > 200.0:
			continue
		if is_equal_approx(station.position.y, 92.0):
			var finger := roundi((station.position - Vector3(_summit.x, 0.0, _summit.y)).signed_angle_to(Vector3.RIGHT, Vector3.UP) / TAU * 6.0)
			finger = posmod(finger, 6)
			var is_open_bay: bool = ShaftSystem.FINGER_REACH[finger] <= 0.0
			_add_rect(DeckPlates.Kind.SQUARE, station.transform, -4.0 if is_open_bay else -17.2, 9.4, -4.0, 28.4)
			_add_rect(DeckPlates.Kind.SQUARE, station.transform, -9.0, 9.4, 28.0, 47.0)
			if not is_open_bay:
				## Beside the square, not through it.
				var lift_place := station.transform * Transform3D(Basis.IDENTITY, Vector3(-14.4, 0.0, 28.4 + Lift.HALF + 0.3))
				lift_place.origin.y = level
				plates.lifts.append(lift_place)
		elif lift.rise > 30.0 and lift.position.y < 60.0 or lift.position.y > level - 1.0 and lift.position.y < level + 1.0:
			_add_rect(DeckPlates.Kind.SQUARE, station.transform, -13.4, 4.4, 36.0, 48.0)
	## Piers, square to the bus that comes down beside them.
	var b2 := airways["air_b2"]
	for i in b2.dock_at.size():
		_add_rect(DeckPlates.Kind.DOCK, b2.place_berth(i), HoverBus.HALF_WIDTH + 0.06, HoverBus.HALF_WIDTH + 6.0, -9.5, 7.5)
	## Where the tube stops farther out.
	for finger in ShaftSystem.FINGER_REACH.size():
		var out := ShaftSystem.STATION_FIRST_M + ShaftSystem.STATION_STEP_M
		while out <= ShaftSystem.FINGER_REACH[finger] - 40.0:
			var middle := _on_finger(finger, out, -1.3)
			var along := Vector2.from_angle(TAU * finger / HoverMetroSystem.SPOKE_COUNT)
			_add(DeckPlates.Kind.SQUARE, middle, along, Vector2(9.4, 9.0))
			out += ShaftSystem.STATION_STEP_M


## In the terms of a station: metres to its right and behind it.
func _add_rect(kind: DeckPlates.Kind, station: Transform3D, from_x: float, to_x: float, from_z: float, to_z: float) -> void:
	var place := station * Transform3D(Basis.IDENTITY, Vector3((from_x + to_x) * 0.5, 0.0, (from_z + to_z) * 0.5))
	place.origin.y = level - SINK[kind]
	plates.add(kind, place, Vector2(to_x - from_x, to_z - from_z))


## `size` is across and along `along`.
func _add(kind: DeckPlates.Kind, middle: Vector2, along: Vector2, size: Vector2) -> void:
	var basis := Basis.looking_at(Vector3(along.x, 0.0, along.y), Vector3.UP)
	plates.add(kind, Transform3D(basis, Vector3(middle.x, level - SINK[kind], middle.y)), size)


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
		## The walk round a bound tower lies on the deck already: nothing to bridge.
		if net[offer["to"]] == 0 and offer["long"] > LEAST_BRIDGE:
			var from: Vector2 = offer["a"]
			var to: Vector2 = offer["b"]
			_add(DeckPlates.Kind.BRIDGE, (from + to) * 0.5, (to - from).normalized(), Vector2(BRIDGE, from.distance_to(to)))
	return count


func _get_apron(tower: Rect2) -> float:
	return Horseshoe.APRON if _bound.has(tower) else APRON


func _add_apron(tower: Rect2) -> void:
	var apron := _get_apron(tower)
	var outer := tower.grow(apron)
	for side: float in [-1.0, 1.0]:
		var middle := tower.get_center() + Vector2(0.0, side * (tower.size.y + apron) * 0.5)
		_add(DeckPlates.Kind.APRON, middle, Vector2(1.0, 0.0), Vector2(apron + 0.1, outer.size.x))
		middle = tower.get_center() + Vector2(side * (tower.size.x + apron) * 0.5, 0.0)
		_add(DeckPlates.Kind.APRON, middle, Vector2(0.0, 1.0), Vector2(apron + 0.1, tower.size.y))


## From the nearest point of a way to the walk round the tower.
func _find_way_to(i: int) -> Dictionary:
	var apron := _towers[i].grow(_get_apron(_towers[i]) - 1.0)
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
	var a := _towers[i].grow(_get_apron(_towers[i]) - 1.0)
	var b := _towers[j].grow(_get_apron(_towers[j]) - 1.0)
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
	if _helix != null:
		for part in 41:
			var on_map := from.lerp(to, part / 40.0)
			if _helix.is_in_helix(Vector3(on_map.x, level + 1.0, on_map.y), 12.5):
				return false
			for finger in SKY_FINGERS:
				if on_map.distance_to(_on_finger(finger, ShaftSystem.MANIFOLD_RING_RADIUS - 6.0, -6.0)) < AT_A_STOP:
					return false
	for k in _towers.size():
		if k == i or k == j:
			continue
		var tower := _towers[k].grow(BRIDGE * 0.5 + 0.5)
		for part in 25:
			if tower.has_point(from.lerp(to, part / 24.0)):
				return false
	return true


## A bus comes down there.
func _is_at_a_dock(from: Vector2, to: Vector2) -> bool:
	for title in airways:
		var airway := airways[title]
		for i in airway.dock_at.size():
			var at := airway.place_berth(i).origin
			var berth := Vector2(at.x, at.z)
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
		if _helix != null and way.get_length() > 1000.0:
			along = 40.0
		while along < way.get_length() - 60.0:
			var place := way.place(along, side * (way.half_width + PAD.x * 0.5 - 0.2))
			var middle := Vector2(place.origin.x, place.origin.z)
			if _towers.all(func(tower: Rect2) -> bool: return not tower.grow(_get_apron(tower) + 4.8).has_point(middle)) \
					and _grown.all(func(tower: Rect2) -> bool: return not tower.grow(9.0).has_point(middle)) \
					and _is_clear_of_plates(place.origin, 5.2):
				var ahead := -place.basis.z
				_add(DeckPlates.Kind.PAD, middle, Vector2(ahead.x, ahead.z), PAD)
				along += STEP
			else:
				along += 12.0


# -- Where the tubes stop -------------------------------------------------

## A pier for every stop that has no place by hand, as near as can be to where it is
## wanted: beside what one walks on, over nothing, with the air before it free.
func _plan_piers() -> void:
	const FARTHEST: float = 240.0
	## A way with people on it is worth going that much farther for.
	const RATHER_A_WAY: float = 25.0
	var stratum := WorldSystems.find_deck_level(level)
	var stops := TubeLines.get_stops(stratum)
	for title in stops:
		if TubeLines.BY_HAND.has(title):
			continue
		## That of a horseshoe is planned with it.
		if not Horseshoe.find_by_title(title).is_empty() if level == WorldSystems.GLARE_LEVEL else not _shoe.is_empty() and title != _shoe["title"]:
			continue
		var wanted: Vector2 = stops[title]
		var neighbours := TubeLines.get_neighbours(stratum, title)
		var best := Transform3D.IDENTITY
		var least := FARTHEST
		var edges := _get_edges_of_ways(wanted, FARTHEST)
		var count := edges.size()
		edges.append_array(_get_edges_of_plates(wanted, FARTHEST))
		for i in edges.size():
			var pier := edges[i] * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, PIER_OVERLAP - PIER.y * 0.5))
			var away := Vector2(pier.origin.x, pier.origin.z).distance_to(wanted) + (0.0 if i < count else RATHER_A_WAY) \
					+ _get_detour(pier, neighbours[0], neighbours[1])
			if away < least and _has_room_for_a_pier(pier, neighbours.has(Vector2.INF)):
				least = away
				best = pier
		if best == Transform3D.IDENTITY:
			push_error("[DeckPlanner] no pier for %s" % title)
			continue
		var out := -best.basis.z
		_add(DeckPlates.Kind.SQUARE, Vector2(best.origin.x, best.origin.z), Vector2(out.x, out.z), PIER)
		plates.tubes.append(best)
		plates.tube_titles.append(title)
		print("[DeckPlanner] %s stops at %s, %.0f m from where it was wanted" % [title, best.origin.round(), least])


## What it costs a line to turn to a pier, metres: it passes along the edge of it, and at an
## end it comes straight at it.
func _get_detour(pier: Transform3D, before: Vector2, after: Vector2) -> float:
	const TURNS: float = 70.0
	var out := Vector2(-pier.basis.z.x, -pier.basis.z.z)
	var by := Vector2(pier.origin.x, pier.origin.z) + out * TubePlanner.REACH
	if not before.is_finite() or not after.is_finite():
		return TURNS * pow(out.angle_to(by.direction_to(before if before.is_finite() else after)), 2.0)
	var along := out.orthogonal()
	if along.dot(after - before) < 0.0:
		along = -along
	return TURNS * (pow(along.angle_to(before.direction_to(by)), 2.0) + pow(along.angle_to(by.direction_to(after)), 2.0))


## Points along the edges near a place, -Z out over nothing.
func _get_edges_of_ways(near: Vector2, reach: float) -> Array[Transform3D]:
	const STEP: float = 3.0
	var edges: Array[Transform3D] = []
	for title in ways:
		var way := ways[title]
		if way.kind != WayLine.Kind.DECK or way is Airway:
			continue
		for i in int(way.get_length() / STEP):
			var at := way.get_point(i * STEP)
			if Vector2(at.x, at.z).distance_to(near) > reach:
				continue
			for side: float in [-1.0, 1.0]:
				edges.append(way.place(i * STEP, side * way.half_width) * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3.ZERO))
	return edges


func _get_edges_of_plates(near: Vector2, reach: float) -> Array[Transform3D]:
	const STEP: float = 3.0
	var edges: Array[Transform3D] = []
	for i in plates.places.size():
		if plates.kinds[i] == DeckPlates.Kind.PAD or plates.kinds[i] == DeckPlates.Kind.DOCK \
				or Vector2(plates.places[i].origin.x, plates.places[i].origin.z).distance_to(near) > reach:
			continue
		var half := plates.sizes[i] * 0.5
		for k in range(ceili(-half.y / STEP), floori(half.y / STEP) + 1):
			for side: float in [-1.0, 1.0]:
				var edge := plates.places[i] * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * half.x, 0.0, k * STEP))
				edge.origin.y = level
				edges.append(edge)
	return edges


func _has_room_for_a_pier(pier: Transform3D, is_at_an_end: bool) -> bool:
	const FREE: float = 1.4
	## Up to the line, and up to where the tubes begin to climb to it.
	const HIGHEST: float = 21.0
	const LOW: float = 13.5
	const LOW_FOR: float = 14.0
	## Of the air before it: as far aside, and out over the edge.
	var air := Vector2(18.0, 100.0) if is_at_an_end else Vector2(60.0, 50.0)
	var half := PIER * 0.5
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for z: float in [-1.0, -0.4, 0.2]:
			var at := pier * Vector3(x * (half.x + FREE), 0.0, z * (half.y + FREE))
			if _is_on_any_floor(at):
				return false
		## And all along its foot there is something to step on to.
		if not _has_floor(pier * Vector3(x * (half.x - 0.4), 0.0, half.y + 0.6)):
			return false
	for x in range(-int(air.x), int(air.x) + 1, 10):
		for z in range(-int(air.y), int(half.y) + 1, 8):
			var at := pier * Vector3(x, 0.0, z)
			var is_by_the_pier := absf(x) < half.x + 3.0
			for tower in _towers + _grown:
				if tower.grow(4.5 if z < -half.y else 1.5).has_point(Vector2(at.x, at.z)) and (z < -half.y or is_by_the_pier):
					return false
	var middle := Vector2(pier.origin.x, pier.origin.z)
	for shaft in _lift_shafts:
		if middle.distance_to(Vector2(shaft.x, shaft.z)) < 17.0:
			return false
	for stop in _stops:
		if middle.distance_to(stop["at"]) < float(stop["reach"]) + 12.0:
			return false
	for place in plates.lifts:
		if place.origin.distance_to(pier.origin) < 14.0:
			return false
	for stall in plates.stalls:
		var at := (pier.affine_inverse() * stall.origin).abs()
		if at.x < half.x + 3.0 and at.z < half.y + 7.0:
			return false
	## A post beside the way may stay, but not where people line up or land.
	for lamp in _get_lamps():
		var at := pier.affine_inverse() * lamp
		if absf(at.z) < half.y + 5.0 and (absf(at.x - PIER_MOUTH) < 2.0 or absf(at.x - PIER_BELL) < 1.5):
			return false
	## Nobody flies there who would have to go through the glass.
	for title in airways:
		var airway := airways[title]
		if airway.points[0].y < level or airway.points[0].y > level + HIGHEST:
			continue
		for at in airway.points:
			var off := pier.affine_inverse() * at
			if absf(off.x) < air.x and off.z < half.y and off.z > -air.y \
					and (off.y < LOW or off.z < -half.y - LOW_FOR):
				return false
	for title in airways:
		for i in airways[title].dock_at.size():
			var at := pier.affine_inverse() * airways[title].place_berth(i).origin
			if absf(at.x) < half.x + HoverBus.LENGTH * 0.5 + 5.0 and at.z < half.y + 3.0 and at.z > -air.y:
				return false
	if level == WorldSystems.DECK_LEVEL:
		for z: float in [-air.y, -half.y, half.y]:
			var at := pier * Vector3(0.0, 0.0, z)
			if absf(Vector2(at.x, at.z).distance_to(_summit) - HoverMetroSystem.BOULEVARD_RADIUS) < 14.0 - 3.0 * float(z > 0.0):
				return false
	return true


func _is_on_any_floor(point: Vector3) -> bool:
	for title in ways:
		if not ways[title] is Airway and WayMap.get_room_beside(ways[title], point) < 0.0:
			return true
	for i in plates.get_near(point):
		if plates.get_room_beside(i, point) < 0.0:
			return true
	return false


func _is_clear_of_plates(point: Vector3, margin: float) -> bool:
	for i in plates.places.size():
		if plates.get_room_beside(i, point) < margin:
			return false
	return true


# -- What stands on a horseshoe -------------------------------------------

## Halls of glass along the outer side where no tower stands, balconies over what it embraces, and at the
## towers a roof on ribs that reaches over the deck. A gate of light at every door that looks at it, and
## bridges from tower to tower over all of that.
func _plan_dress(way: WayLine) -> void:
	const GAP_FOR_TWO: float = 92.0
	const RIB_STEP: float = 6.0
	const NEAR_A_TUBE: float = 28.0
	const RIBS_AT_A_TOWER: int = 4
	var middle: Vector2 = _shoe["middle"]
	var long := way.get_length()
	var inner := 1.0 if _distance(way.place(0.0, 1.0).origin, middle) < _distance(way.place(0.0, -1.0).origin, middle) else -1.0
	var at_towers: Array[Vector2] = []
	for i in _bound.size():
		var on_map := _bound[i].get_center()
		at_towers.append(Vector2(way.find(Vector3(on_map.x, level, on_map.y)), i))
	at_towers.sort()
	var pairs := at_towers.size() if way.is_ring else at_towers.size() - 1
	for i in pairs:
		var from := at_towers[i].x
		var to := at_towers[(i + 1) % at_towers.size()].x
		if to < from:
			to += long
		var parts: Array[float] = [0.5]
		if to - from > GAP_FOR_TWO:
			parts = [0.36, 0.64]
		for part in parts:
			_try_floor(way, lerpf(from, to, part), -inner, HALL, dress.halls)
		_try_floor(way, lerpf(from, to, 0.5), inner, BALCONY, dress.balconies)
		_add_gallery(_bound[int(at_towers[i].y)], _bound[int(at_towers[(i + 1) % at_towers.size()].y)], 36.0 if i % 2 == 0 else 52.0)
	for at in at_towers:
		for k in range(-RIBS_AT_A_TOWER, RIBS_AT_A_TOWER + 1):
			var along := at.x + k * RIB_STEP
			if not way.is_ring and (along < 10.0 or along > long - 10.0):
				continue
			var foot := way.place(along, inner * (way.half_width + 0.55))
			## Nor where people fly in and out of a tube.
			if not _is_clear_of_plates(foot.origin, 2.4) \
					or plates.tubes.any(func(pier: Transform3D) -> bool: return pier.origin.distance_to(foot.origin) < NEAR_A_TUBE):
				continue
			dress.ribs.append(foot * Transform3D(Basis(Vector3.UP, -inner * PI * 0.5), Vector3.ZERO))
			dress.rib_spans.append(way.half_width * 2.0)
	for door in plates.doors:
		var on_map := Vector2(door.origin.x, door.origin.z)
		if _bound.any(func(tower: Rect2) -> bool: return tower.grow(1.0).has_point(on_map)) \
				and Vector2(door.basis.z.x, door.basis.z.z).dot(on_map.direction_to(middle)) > 0.35:
			dress.lit_doors.append(door)


static func _distance(point: Vector3, on_map: Vector2) -> float:
	return Vector2(point.x, point.z).distance_to(on_map)


## A floor beside the deck, if there is room for one near there. `side`: which side of the way.
func _try_floor(way: WayLine, along: float, side: float, size: Vector2, kept: Array[Transform3D]) -> void:
	const OVER_THE_EDGE: float = 1.7
	for off: float in [0.0, 6.0, -6.0, 12.0, -12.0, 18.0, -18.0, 24.0, -24.0]:
		if not way.is_ring and (along + off < size.x * 0.5 + 6.0 or along + off > way.get_length() - size.x * 0.5 - 6.0):
			continue
		var place := way.place(along + off, side * (way.half_width + size.y * 0.5 - OVER_THE_EDGE)) * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3.ZERO)
		if _has_room_for_a_floor(place, size):
			## Its long side lies across, as that of every plate.
			var out := -place.basis.z
			_add(DeckPlates.Kind.SQUARE, Vector2(place.origin.x, place.origin.z), Vector2(out.x, out.z), size)
			kept.append(Transform3D(place.basis, Vector3(place.origin.x, level, place.origin.z)))
			return


func _has_room_for_a_floor(place: Transform3D, size: Vector2) -> bool:
	const BESIDE_A_TUBE: float = 42.0
	for x in range(-3, 4):
		for z in range(-1, 2):
			var at := place * Vector3(size.x * 0.5 * x / 3.0, 0.0, size.y * 0.5 * z)
			var on_map := Vector2(at.x, at.z)
			if not _is_clear_of_plates(at, 1.0) or _bound.any(func(tower: Rect2) -> bool: return tower.grow(Horseshoe.APRON + 0.6).has_point(on_map)) \
					or (_towers + _grown).any(func(tower: Rect2) -> bool: return tower.grow(3.0).has_point(on_map)):
				return false
			if _helix != null and _helix.is_in_helix(Vector3(at.x, level + 2.0, at.z), 9.0):
				return false
	for pier in plates.tubes:
		var at := pier.affine_inverse() * place.origin
		if absf(at.x) < BESIDE_A_TUBE and at.z < 6.0:
			return false
	for stall in plates.stalls:
		if stall.origin.distance_to(place.origin) < size.x * 0.5 + 6.0:
			return false
	return _stops.all(func(stop: Dictionary) -> bool:
			return _distance(place.origin, stop["at"]) > float(stop["reach"]) + size.x * 0.5 + 4.0)


## From wall to wall, straight.
func _add_gallery(a: Rect2, b: Rect2, up: float) -> void:
	const LONGEST_GALLERY: float = 150.0
	const INTO_THE_WALL: float = 1.5
	var from := a.get_center()
	var to := b.get_center()
	var along := from.direction_to(to)
	var start := from + along * (_get_way_out(a, along) - INTO_THE_WALL)
	var end := to - along * (_get_way_out(b, along) - INTO_THE_WALL)
	if start.distance_to(end) > LONGEST_GALLERY or start.distance_to(end) < 12.0:
		return
	dress.galleries.append(Vector3(start.x, level + up, start.y))
	dress.galleries.append(Vector3(end.x, level + up, end.y))


## From the middle of a tower to its wall.
static func _get_way_out(tower: Rect2, along: Vector2) -> float:
	return minf(tower.size.x * 0.5 / maxf(absf(along.x), 0.001), tower.size.y * 0.5 / maxf(absf(along.y), 0.001))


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
	for stop in _stops:
		if Vector2(point.x, point.z).distance_to(stop["at"]) < float(stop["reach"]):
			return true
	for plate in plates.get_near(point):
		if plate != but_plate and plates.get_room_beside(plate, point) < 0.0:
			return true
	for title in ways:
		var way := ways[title]
		if way != but and not way is Airway and WayMap.get_room_beside(way, point) < 0.0:
			return true
	return false


## Where the doors of a bus come to stand.
func _is_berth_door(point: Vector3) -> bool:
	for title in airways:
		var airway := airways[title]
		for i in airway.dock_at.size():
			var at := airway.place_berth(i).affine_inverse() * point
			if absf(at.x) < 3.0 and HoverBus.DOORS.any(func(door: float) -> bool: return absf(at.z - door) < 0.95):
				return true
	return false


func _is_lift_door(point: Vector3) -> bool:
	for place in plates.lifts:
		var at := place.affine_inverse() * point
		if absf(at.x) < Lift.DOOR_WIDTH * 0.5 + 0.2 and at.z < 0.0 and at.z > -Lift.HALF - 1.0:
			return true
	return false


# -- Food -----------------------------------------------------------------

## With its back to a railing, where the floor before it is deep enough for the others to
## get past. First where people arrive, then along the ways.
func _plan_stalls() -> void:
	const NEAR_A_STOP: float = 75.0
	const APART: Vector2 = Vector2(42.0, 210.0)
	var arrivals: Array[Vector2] = []
	for stop in _stops:
		arrivals.append(stop["at"])
	for i in plates.places.size():
		if plates.kinds[i] == DeckPlates.Kind.SQUARE:
			arrivals.append(Vector2(plates.places[i].origin.x, plates.places[i].origin.z))
	for title in airways:
		for i in airways[title].dock_at.size():
			var berth := airways[title].place_berth(i).origin
			arrivals.append(Vector2(berth.x, berth.z))
	var found: Array[Array] = []
	for i in range(0, plates.rails.size(), 2):
		var from := plates.rails[i]
		var to := plates.rails[i + 1]
		for k in floori(from.distance_to(to) / Stall.SIZE.x):
			var at := from.lerp(to, (k + 0.5) * Stall.SIZE.x / from.distance_to(to))
			for side: float in [-1.0, 1.0]:
				var inward := (to - from).normalized().cross(Vector3.UP) * side
				var place := Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.z)), at + inward * (Stall.BACK + 0.12))
				place.origin.y = level
				if _has_room_for_a_stall(place):
					var here := Vector2(at.x, at.z)
					var nearest := INF
					for arrival in arrivals:
						nearest = minf(nearest, arrival.distance_to(here))
					found.append([nearest, place])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for candidate in found:
		var place: Transform3D = candidate[1]
		var apart := APART.x if float(candidate[0]) < NEAR_A_STOP else APART.y
		if plates.stalls.all(func(other: Transform3D) -> bool: return other.origin.distance_to(place.origin) > apart):
			plates.stalls.append(place)


func _has_room_for_a_stall(place: Transform3D) -> bool:
	const PAST_IT: float = 5.6
	const BESIDE_IT: float = 4.1
	for at: Vector3 in [
		Vector3(0.0, 0.0, PAST_IT), Vector3(-1.6, 0.0, PAST_IT), Vector3(1.6, 0.0, PAST_IT), Vector3(-BESIDE_IT, 0.0, 0.2),
		Vector3(BESIDE_IT, 0.0, 0.2), Vector3(-BESIDE_IT, 0.0, 2.4), Vector3(BESIDE_IT, 0.0, 2.4), Vector3(0.0, 0.0, 2.4),
	]:
		if not _has_floor(place * at):
			return false
	var here := Vector2(place.origin.x, place.origin.z)
	for tower in _towers:
		if tower.grow(APRON + 2.0).has_point(here):
			return false
	for stop in _stops:
		if here.distance_to(stop["at"]) < float(stop["reach"]) + 6.0:
			return false
	for shaft in _lift_shafts:
		if here.distance_to(Vector2(shaft.x, shaft.z)) < 9.5:
			return false
	for door in plates.doors + plates.lifts:
		if door.origin.distance_to(place.origin) < 7.0:
			return false
	for i in plates.places.size():
		if plates.kinds[i] == DeckPlates.Kind.PAD and plates.get_room_beside(i, place.origin) < 4.5:
			return false
	for title in airways:
		for i in airways[title].dock_at.size():
			if airways[title].place_berth(i).origin.distance_to(place.origin) < 14.0:
				return false
	if dress.halls.any(func(hall: Transform3D) -> bool: return hall.origin.distance_to(place.origin) < HALL.x * 0.5 + 6.0):
		return false
	for lamp in _get_lamps():
		if absf((place.affine_inverse() * lamp).z) < 2.0 and absf((place.affine_inverse() * lamp).x) < 2.6:
			return false
	return true


## A floor of the plan, not the wall of a tower and not a stop.
func _has_floor(point: Vector3) -> bool:
	for title in ways:
		if WayMap.get_room_beside(ways[title], point) < -0.15:
			return true
	for i in plates.get_near(point):
		if plates.kinds[i] != DeckPlates.Kind.PAD and plates.get_room_beside(i, point) < -0.15:
			return true
	return false


## Where WaySystem puts up the posts.
func _get_lamps() -> PackedVector3Array:
	if _lamps.is_empty():
		for title in ways:
			for place in WaySystem.get_lamp_places(ways[title]):
				_lamps.append(place.origin)
	return _lamps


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
	if airways.has("air_ring_low") and absf(away - airways["air_ring_low"].lane_aside) < 2.8:
		return
	for tower in _towers:
		if tower.grow(1.0).has_point(on_map):
			return
	plates.piles.append(Vector3(top.x, level - 1.0, top.z))


func _add_doors(tower: Rect2) -> void:
	var middle := tower.get_center()
	for turn in 4:
		var out := Vector2.from_angle(turn * PI * 0.5)
		var on_wall := middle + out * tower.size * 0.5
		plates.doors.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(on_wall.x, level, on_wall.y)))

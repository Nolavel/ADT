# =============================================================================
# tube_planner.gd — TubePlanner: finds the ways of the tubes through the finished world.
#
# One network in every stratum (TubeLines): a line from end to end, and others that leave it
# on the way. A line is two tubes, one each way, that wind round each other and from house to
# house past every stop. Beside a stop they lie one over the other: the lower one sends a
# branch down to the way out, the upper one takes in what comes up from the way in, so no
# branch crosses another. Where a line leaves another one they do as well, and four branches
# lead from either way of the one to either way of the other.
#
# First comes the line between the two, from cell to cell (A*) round the towers on its way,
# then it is bent into wide sweeps, then every branch is looked for among many. What they
# keep clear of is asked of the world itself: whatever is solid, the ground, everything
# WayChecker wants empty (people, lanes, tracks), who flies on the arteries, the shafts, and
# the tubes there are already.
#
#   godot --headless --script res://tools/way_planner/plan_tubes_cli.gd
#
# Run it again after the city, the decks or a stop have moved.
# =============================================================================
extends RefCounted
class_name TubePlanner

## Of one tube, from its middle to its glass, and of either from the line between them.
const RADIUS: float = 0.95
const APART: float = 1.45
## Free round a tube, metres.
const ROOM: float = 1.0
## The line keeps that far from walls, and rather goes along one than through the open.
const FROM_WALLS: float = 5.5
const ALONG_WALLS: float = 16.0
## So high over the ground or the decks it likes to be.
const HIGH: float = 11.0
const CELL: float = 6.0
## Between two points of a finished piece, and between two that lead the line.
const STEP: float = TubePlan.STEP
const LED_STEP: float = 24.0
## A bend like that is worth going a little farther for, metres.
const WIDE: float = 32.0
const MAST_STEP: float = 42.0
## Over the clouds a hoop hangs on an engine, or on a wall if one is that near.
const FLOAT_STEP: float = 60.0
const ARM: float = 24.0
const IN_THE_WAY: float = 200.0
## Where nothing stands a line swings from side to side: as far as that, once in so many metres.
const SWINGS: Vector3 = Vector3(42.0, 5.0, 330.0)

## A stop: from the mouth of its way out to the line, and to where the line ends at the first
## and the last one, how far before and behind a stop the branches are, and how far the line is
## straight.
const REACH: float = 40.0
const LAST_REACH: float = 64.0
const BRANCHES: float = 39.0
const STRAIGHT: float = 48.0
## Where a line leaves another one: from there to where its own two tubes begin, and how far
## before and behind it the branches are.
const LEAVES: float = 80.0
const SPREAD: float = 57.0
## Nobody leaves a line nearer than that before a stop, behind one, beside another who does.
const BEFORE_A_STOP: float = 215.0
const BEHIND_A_STOP: float = 125.0
const FROM_ANOTHER: float = 128.0
## The mouth of a way out over the floor, and how it comes down to that.
const MOUTH: float = 2.45
const TAIL: float = 16.0
const TAIL_DROP: float = 4.0
## A way in turns level so high over the floor, in such a bend.
const TRUNK: float = 10.5
const TRUNK_BEND: float = 6.5

## Of one stratum, by WorldSystems.DECK_LEVELS.
var _level: int
var _deck: float
var _space: PhysicsDirectSpaceState3D
var _ground: GroundHeight
var _checker: WayChecker
var _bore: Array[Transform3D] = []
var _towers: Array[Rect2] = []
var _growth := load(TowerGrowth.PATH) as TowerGrowth
var _query := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
## The towers near a cell of the map: farther ones do not matter to it.
var _near_towers: Dictionary[Vector2i, Array] = {}
## Points of the tubes there are and which they belong to, by cell of 8 m: twice the number
## of a line there, one more back, BRANCH those between.
var _laid: Dictionary[Vector3i, PackedVector4Array] = {}
## Points of the lines that are drawn, by cell of 8 m, and of those who fly by on the arteries.
var _drawn: Dictionary[Vector3i, PackedVector3Array] = {}
var _flown: Dictionary[Vector3i, PackedVector3Array] = {}
## The branch it looks for: its ends, and the long ones it must not touch even there.
var _ends := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _strangers := PackedInt32Array()
## Lines keep off each other. The branches between them cannot.
var _is_drawing: bool = false

const BRANCH: int = -1


## A place people get in and out at.
class Stop:
	var title: String
	## On the floor below the bell one is sucked into, where people come from, and where
	## they line up: not where the others land.
	var way_in: Vector3
	var front: Vector3
	var queue: Vector3
	## The mouth one is spat out of, and which way.
	var mouth: Vector3
	var lands: Vector3
	## The way people come and go where no other one is near (TubePlan.homes).
	var home := PackedVector3Array()
	## How high the line is over the floor. It goes by here, and that way.
	var over: float
	var passes: Vector3
	var along: Vector3

	func _init(called: String, high: float, from: Vector3, faces: Vector2, waits: Vector2, to: Vector2,
			ahead: Vector2, by := PackedVector3Array()) -> void:
		title = called
		over = high
		way_in = from
		front = Vector3(faces.x, 0.0, faces.y).normalized()
		queue = Vector3(waits.x, 0.0, waits.y).normalized()
		home = by
		mouth = Vector3(to.x, from.y + MOUTH, to.y)
		lands = Vector3(ahead.x, 0.0, ahead.y).normalized()

	## The line comes straight at the first and the last one and passes the others.
	func find_line(comes_from: Vector3, goes_to: Vector3) -> void:
		var is_last := not comes_from.is_finite() or not goes_to.is_finite()
		passes = mouth - lands * (LAST_REACH if is_last else REACH) + Vector3.UP * (over - MOUTH)
		if is_last:
			along = lands if not goes_to.is_finite() else -lands
			return
		along = lands.cross(Vector3.UP)
		if along.dot(goes_to - comes_from) < 0.0:
			along = -along


## Two tubes from end to end.
class Line:
	var title: String
	var number: int
	var stops: Array[Stop] = []
	## The one it leaves, where on that, where its own two tubes begin and which way.
	var trunk: Line = null
	var leaves_at: int
	var begins: Vector3
	var ahead: Vector3
	## Those that leave this one.
	var leavers: Array[Line] = []
	## Between its two tubes, a point every STEP, and which of them are beside a stop.
	var middle: PackedVector3Array
	var marks: PackedInt32Array
	## Both ways, and the numbers of their pieces.
	var tubes: Array[PackedVector3Array] = []
	var rows: Array[PackedInt32Array] = []


## Those that stand on decks there were before the tubes (TubeLines.BY_HAND).
static func _get_stops_by_hand() -> Array[Stop]:
	return [
		Stop.new("MARUYAMA", 18.0, Vector3(58.0, HubDeck.LEVEL, 45.5), Vector2(-1.0, 0.0), Vector2(-1.0, 0.0),
				Vector2(64.9, 38.0), Vector2(-1.0, 0.0),
				## Over the ridge and along the foot of the tower.
				[Vector3(53.0, HubDeck.LEVEL, 36.0), Vector3(52.5, 214.0, 27.0), Vector3(54.0, 218.0, 10.0),
				Vector3(58.0, 216.0, -14.0), Vector3(64.0, 214.0, -46.0)]),
		Stop.new("CALDERA", 18.0, Vector3(203.0, 138.74, -106.85), Vector2(0.447, -0.894), Vector2(0.894, 0.447),
				Vector2(209.75, -108.05), Vector2(-0.894, -0.447)),
		Stop.new("AXIS GATE", 11.5, Vector3(806.1, WorldSystems.DECK_LEVEL, -1411.2), Vector2(-0.5, 0.87),
				Vector2(-0.5, 0.87), Vector2(813.55, -1415.1), Vector2(-0.5, 0.87)),
		Stop.new("TANGE", 18.0, Vector3(1105.2, WorldSystems.DECK_LEVEL, -1876.6), Vector2(-0.87, -0.5),
				Vector2(-0.5, 0.87), Vector2(1098.65, -1874.2), Vector2(0.5, -0.87)),
	]


func _init(world: Node3D, layout: CityLayout, level: int) -> void:
	_level = level
	_deck = WorldSystems.DECK_LEVELS[level]
	## What is there of the last plan is not in the way.
	for system in world.find_children("*", "TubeSystem", true, false):
		for body: StaticBody3D in system.find_children("*", "StaticBody3D", true, false):
			body.collision_layer = 0
	_space = world.get_world_3d().direct_space_state
	_ground = GroundHeight.new(world.get_tree())
	_checker = WayChecker.new(world)
	_bore = (world.find_children("*", "HoverMetroSystem", true, false)[0] as HoverMetroSystem).get_tubes_bore()
	_query.shape = _ball
	_query.collision_mask = CollisionLayers.FLOOR | CollisionLayers.WALL
	for tower in layout.compute_layout():
		_add_tower(layout, tower)
	_remember_flights()


## What it measures up there. Over the ground and the ice it is all of it.
func _add_tower(layout: CityLayout, tower: Dictionary) -> void:
	## In the Glare from the lowest horseshoe to the line over the highest.
	var reaches := Vector2(-70.0, 130.0) if _level == 2 else Vector2(-30.0, 30.0)
	var size: Vector2 = tower["footprint"]
	var at: Vector3 = tower["position"]
	if _level > 0:
		var widest := Vector2.ZERO
		for part: Dictionary in layout._build_mass_parts(Vector3(size.x, tower["height"], size.y), tower["foundation"]):
			var half: Vector3 = (part["size"] as Vector3) * 0.5
			var up := at.y + (part["pos"] as Vector3).y - _deck
			if up - half.y < reaches.y and up + half.y > reaches.x:
				widest = widest.max(Vector2(half.x, half.z) * 2.0)
		## What has gone on over its old roof.
		var id: String = tower["id"]
		var walls := Horseshoe.get_walls(id) if Horseshoe.binds(id) else _growth.walls.get(id, 0.0) as float
		if walls > _deck + reaches.x and at.y + float(tower["height"]) < _deck + reaches.y:
			widest = widest.max(size * TowerGrowth.UPPER + Vector2.ONE * TowerGrowth.REACH * 2.0)
		if widest == Vector2.ZERO:
			return
		size = widest
	_towers.append(Rect2(Vector2(at.x, at.z) - size * 0.5, size))


## Every few metres of those near this level.
func _remember_flights() -> void:
	var near := 150.0 if _level == 2 else 45.0
	var network := ArteryTraffic.NETWORK
	for flight in network.flights.size():
		for second in network.lengths[flight] - 1:
			if absf(network.points[network.flights[flight] + second].y - _deck) > near + 40.0:
				continue
			for part in 20:
				var at := network.get_point(flight, second + part / 20.0)
				var cell := Vector3i((at / 8.0).floor())
				if absf(at.y - _deck) > near:
					continue
				if not _flown.has(cell):
					_flown[cell] = PackedVector3Array()
				_flown[cell].append(at)


func plan() -> TubePlan:
	var lines := _make_lines()
	_is_drawing = true
	for line in lines:
		if line.trunk != null and not _find_junction(line) or not _draw(line):
			return null
	_is_drawing = false
	for line in lines:
		for aside: float in [APART, -APART]:
			var tube := _lay_beside(line, aside)
			if aside < 0.0:
				tube.reverse()
			_remember(tube, line.number * 2 + line.tubes.size())
			line.tubes.append(tube)
	var plan := TubePlan.new()
	for line in lines:
		_add_stops(plan, line)
	for line in lines:
		_cut(plan, line)
	for line in lines:
		_join_stops(plan, line)
		if line.trunk != null:
			_join_lines(plan, line)
		_set_holders(plan, line)
	plan.settle()
	return plan


func _make_lines() -> Array[Line]:
	var by_hand := _get_stops_by_hand()
	var plates := WayMap.levels[_level]
	var lines: Array[Line] = []
	for entry: Dictionary in TubeLines.NETWORKS[_level]:
		var line := Line.new()
		line.title = entry["title"]
		line.number = lines.size()
		for other in lines:
			if other.title == entry.get("leaves", ""):
				line.trunk = other
				other.leavers.append(line)
		for title: String in entry["stops"]:
			if TubeLines.BY_HAND.has(title):
				line.stops.append(by_hand[TubeLines.BY_HAND.find(title)])
			else:
				line.stops.append(_make_stop_on_a_pier(title, plates.tubes[plates.tube_titles.find(title)]))
		lines.append(line)
	return lines


## The bell on one side of it, the mouth on the other, both over the edge they come in by.
func _make_stop_on_a_pier(title: String, pier: Transform3D) -> Stop:
	const HIGH_OVER_IT: float = 18.0
	const BELL: float = 2.6 - DeckPlanner.PIER.y * 0.5
	const OUTLET: float = 1.8 - DeckPlanner.PIER.y * 0.5
	var bell := pier * Vector3(DeckPlanner.PIER_BELL, 0.0, BELL)
	var outlet := pier * Vector3(DeckPlanner.PIER_MOUTH, 0.0, OUTLET)
	var inward := Vector2(pier.basis.z.x, pier.basis.z.z)
	return Stop.new(title, HIGH_OVER_IT, bell, inward, inward, Vector2(outlet.x, outlet.z), inward)


## The line between the two tubes: past every stop, or from where it leaves another one.
func _draw(line: Line) -> bool:
	var last := line.stops.size() - 1
	for i in line.stops.size():
		var before := Vector3.INF
		if i > 0:
			before = line.stops[i - 1].mouth
		elif line.trunk != null:
			before = line.begins
		line.stops[i].find_line(before, line.stops[i + 1].mouth if i < last else Vector3.INF)
	var led := PackedVector3Array()
	if line.trunk != null:
		led.append_array([line.begins, line.begins + line.ahead * STRAIGHT])
	for i in line.stops.size():
		var stop := line.stops[i]
		var comes := stop.passes - stop.along * (STRAIGHT if not led.is_empty() else 0.0)
		if not led.is_empty():
			var bend := _bend_towards(comes, -stop.along, led[-1])
			led.append_array(_bend_towards(led[-1], led[-2].direction_to(led[-1]), bend[-1] if not bend.is_empty() else comes))
			if not _wind(led, bend[-1] if not bend.is_empty() else comes):
				push_error("[TubePlanner] no way to %s" % stop.title)
				return false
			bend.reverse()
			led.append_array(bend.slice(1))
		led.append_array([comes, stop.passes + stop.along * (STRAIGHT if i < last else 0.0)])
	line.middle = _sweep(led, line.stops)
	for stop in line.stops:
		line.marks.append(_find(line.middle, stop.passes))
	_keep_free(line)
	print("[TubePlanner] %s: %d m, the narrowest bend %.0f m" % [
			line.title, line.middle.size() * STEP, _get_narrowest(line.middle)])
	return true


## For the lines after it: where it goes, and where its branches will be.
func _keep_free(line: Line) -> void:
	var taken := line.middle.duplicate()
	var spans: Array[Array] = []
	for i in line.stops.size():
		for side: float in [-1.0, 0.0, 1.0]:
			spans.append([line.stops[i].mouth + Vector3.UP * 3.0, line.stops[i].passes + line.stops[i].along * side * BRANCHES])
	if line.trunk != null:
		for side: int in [-1, 0, 1]:
			spans.append([line.begins, line.trunk.middle[line.leaves_at + side * roundi(SPREAD / STEP)]])
	for span in spans:
		for part in 25:
			taken.append((span[0] as Vector3).lerp(span[1], part / 24.0))
	for point in taken:
		var cell := Vector3i((point / 8.0).floor())
		if not _drawn.has(cell):
			_drawn[cell] = PackedVector3Array()
		_drawn[cell].append(point)


# -- Where a line leaves another one ----------------------------------------------

## The place on the trunk from which it is nearest to the first stop, with room beside it for
## the branches.
func _find_junction(line: Line) -> bool:
	const TURNS: Array[float] = [0.0, -0.45, 0.45]
	const FLAT: float = 0.16
	var trunk := line.trunk
	var to := line.stops[0].mouth
	var least := INF
	for i in range(1, trunk.middle.size() - 1, 2):
		if not _may_be_left_at(trunk, i):
			continue
		var ahead := _get_heading(trunk.middle, i)
		if absf(ahead.y) > FLAT:
			continue
		for side: float in [-1.0, 1.0]:
			var out := ahead.cross(Vector3.UP).normalized() * side
			var begins := trunk.middle[i] + out * LEAVES
			for turn in TURNS:
				var way := out.rotated(Vector3.UP, turn)
				var on := begins + way * STRAIGHT
				var left := Vector2(to.x - on.x, to.z - on.z)
				var off := absf(left.angle_to(Vector2(way.x, way.z)))
				var costs := left.length() + off * 90.0
				if costs < least and _has_room_to_leave(trunk, i, begins, on):
					least = costs
					line.leaves_at = i
					line.begins = begins
					line.ahead = way
	if least == INF:
		push_error("[TubePlanner] %s cannot leave %s anywhere" % [line.title, trunk.title])
		return false
	print("[TubePlanner] %s leaves %s at %s" % [line.title, trunk.title, trunk.middle[line.leaves_at].round()])
	return true


func _may_be_left_at(trunk: Line, i: int) -> bool:
	const FROM_THE_BORE: float = 70.0
	for k in trunk.marks.size():
		var off := (i - trunk.marks[k]) * STEP
		if off > -BEFORE_A_STOP and off < BEHIND_A_STOP:
			return false
	for other in trunk.leavers:
		if other.leaves_at > 0 and absf(i - other.leaves_at) * STEP < FROM_ANOTHER:
			return false
	if trunk.trunk != null and i * STEP < BEHIND_A_STOP:
		return false
	return not _is_in_the_bore(trunk.middle[i], FROM_THE_BORE + SPREAD)


func _has_room_to_leave(trunk: Line, i: int, begins: Vector3, on: Vector3) -> bool:
	const PARTS: int = 5
	const WIDE: float = RADIUS + APART + 0.9
	for k in PARTS + 1:
		if not _is_free(begins.lerp(on, float(k) / PARTS), WIDE):
			return false
	for from: int in [i, i - roundi(SPREAD * 0.6 / STEP), i + roundi(SPREAD * 0.6 / STEP)]:
		for k in range(1, PARTS):
			if not _is_free(trunk.middle[from].lerp(begins, float(k) / PARTS), WIDE):
				return false
	return true


# -- The two of them ------------------------------------------------------------

## They wind round the line. Beside a stop the one people get out of is the lower one: that
## is the one there before it and the one back behind it. Where another line leaves they lie
## as at an end of their own.
func _lay_beside(line: Line, aside: float) -> PackedVector3Array:
	const HOLDS: float = 14.0
	const TURNS: float = 62.0
	const HELD: float = SPREAD + 9.0
	var middle := line.middle
	var whole := (middle.size() - 1) * STEP
	var out := PackedVector3Array()
	for i in middle.size():
		var at := i * STEP
		var quarters := 1.0 - smoothstep(HOLDS, HOLDS + TURNS, at) - smoothstep(whole - HOLDS - TURNS, whole - HOLDS, at)
		for k in line.marks.size():
			if k == line.marks.size() - 1 or k == 0 and line.trunk == null:
				continue
			var from_stop := at - line.marks[k] * STEP
			var hold := BRANCHES - HOLDS
			quarters -= smoothstep(-BRANCHES - HOLDS - TURNS, -BRANCHES - HOLDS, from_stop) \
					+ 2.0 * smoothstep(-hold, hold, from_stop) \
					+ smoothstep(BRANCHES + HOLDS, BRANCHES + HOLDS + TURNS, from_stop)
		var turned := 0.0
		for leaver in line.leavers:
			turned = maxf(turned, 1.0 - smoothstep(HELD, HELD + TURNS, absf(at - leaver.leaves_at * STEP)))
		var ahead := middle[maxi(i - 1, 0)].direction_to(middle[mini(i + 1, middle.size() - 1)])
		var right := ahead.cross(Vector3.UP).normalized()
		out.append(middle[i] + right.rotated(ahead, (quarters + turned) * PI * 0.5) * aside)
	return out


func _add_stops(plan: TubePlan, line: Line) -> void:
	var numbers := PackedInt32Array()
	for stop in line.stops:
		numbers.append(plan.titles.size())
		plan.titles.append(stop.title)
		plan.fronts.append(stop.front)
		plan.queues.append(stop.queue)
		plan.homes.append(stop.home)
		plan.ways_in.append(plan.add(_make_way_in(stop), Vector3.UP, -stop.lands))
		plan.ways_out.append(plan.add(_make_way_out(stop),
				(stop.lands * TAIL + Vector3.DOWN * TAIL_DROP * 2.0).normalized(), stop.lands))
		for piece in plan.pieces.slice(-2):
			_remember(piece, BRANCH)
			for point in piece:
				if point.y > stop.way_in.y + 4.0 and not _is_free(point, RADIUS + 0.4):
					push_error("[TubePlanner] %s is not free at %s" % [stop.title, point.round()])
	plan.lines.append(line.title)
	plan.stops.append(numbers)


## Every place where one goes on another way ends a piece: so far before and behind every
## stop it passes and every other line that leaves it. By turns the piece up to such a place
## and the one past it.
func _cut(plan: TubePlan, line: Line) -> void:
	var places := _get_places(line)
	for side in 2:
		var points := line.tubes[side]
		var cuts := PackedInt32Array([0])
		for place in places:
			cuts.append_array([place.x - place.y, place.x + place.y])
		cuts.append(points.size() - 1)
		if side == 1:
			for i in cuts.size():
				cuts[i] = points.size() - 1 - cuts[i]
			cuts.reverse()
		var row := PackedInt32Array()
		for i in cuts.size() - 1:
			row.append(plan.add(points.slice(cuts[i], cuts[i + 1] + 1),
					_get_heading(points, cuts[i]), _get_heading(points, cuts[i + 1])))
			if i > 0:
				_go_on(plan, row[i - 1], row[i])
		line.rows.append(row)
		plan.rows.append(row)


## On the line, in their order: which point of it, and how many before and behind.
func _get_places(line: Line) -> Array[Vector2i]:
	var places: Array[Vector2i] = []
	for i in line.marks.size():
		if i < line.marks.size() - 1 and (i > 0 or line.trunk != null):
			places.append(Vector2i(line.marks[i], int(BRANCHES / STEP)))
	for leaver in line.leavers:
		places.append(Vector2i(leaver.leaves_at, int(SPREAD / STEP)))
	places.sort()
	return places


## The pieces of a line that lead up to a place on it and on from there.
func _get_ends_at(line: Line, side: int, at: int) -> Vector2i:
	var places := _get_places(line)
	var k := 0
	while places[k].x != at:
		k += 1
	if side == 1:
		k = places.size() - 1 - k
	return Vector2i(line.rows[side][2 * k], line.rows[side][2 * k + 2])


func _join_stops(plan: TubePlan, line: Line) -> void:
	var numbers := plan.stops[line.number]
	for side in 2:
		_strangers = PackedInt32Array([line.number * 2 + 1 - side])
		for i in line.stops.size():
			var is_first := i == 0 and line.trunk == null
			var is_last := i == line.stops.size() - 1
			var way_in := plan.ways_in[numbers[i]]
			var way_out := plan.ways_out[numbers[i]]
			if is_first or is_last:
				if is_first == (side == 0):
					_join(plan, way_in, line.rows[side][0])
				else:
					_join(plan, line.rows[side][-1], way_out)
				continue
			var ends := _get_ends_at(line, side, line.marks[i])
			_join(plan, ends.x, way_out)
			_join(plan, way_in, ends.y)


## From either way of the trunk to the one there, and from the one back to either: rather
## back to where the trunk begins.
func _join_lines(plan: TubePlan, line: Line) -> void:
	var trunk := line.trunk
	for side: int in [1, 0]:
		var ends := _get_ends_at(trunk, side, line.leaves_at)
		_strangers = PackedInt32Array([trunk.number * 2 + 1 - side, line.number * 2 + 1])
		_join(plan, ends.x, line.rows[0][0])
		_strangers = PackedInt32Array([trunk.number * 2 + 1 - side, line.number * 2])
		_join(plan, line.rows[1][-1], ends.y)


static func _get_heading(points: PackedVector3Array, i: int) -> Vector3:
	return points[maxi(i - 1, 0)].direction_to(points[mini(i + 1, points.size() - 1)])


## Straight up, over in a bend and on level towards the line.
func _make_way_in(stop: Stop) -> PackedVector3Array:
	var points := PackedVector3Array([stop.way_in, stop.way_in + Vector3.UP * (TRUNK - TRUNK_BEND) * 0.5])
	var centre := stop.way_in + Vector3.UP * (TRUNK - TRUNK_BEND) - stop.lands * TRUNK_BEND
	for i in 7:
		var turn := i / 6.0 * PI * 0.5
		points.append(centre + (stop.lands * cos(turn) + Vector3.UP * sin(turn)) * TRUNK_BEND)
	var level := (points[-1] - stop.mouth).dot(-stop.lands)
	var steps := maxi(ceili((TAIL + 2.0 - level) / STEP), 1)
	for i in steps:
		points.append(points[8] - stop.lands * (TAIL + 2.0 - level) * (i + 1) / steps)
	return points


## Down in a bend and out level.
func _make_way_out(stop: Stop) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 7:
		var left := 1.0 - i / 6.0
		points.append(stop.mouth - stop.lands * TAIL * left + Vector3.UP * TAIL_DROP * left * left)
	return points


func _go_on(plan: TubePlan, from: int, to: int) -> void:
	plan.next[from] = plan.next[from] + PackedInt32Array([to])


func _join(plan: TubePlan, from: int, to: int) -> int:
	var leaves := plan.headings[2 * from + 1]
	var comes := plan.headings[2 * to]
	var branch := plan.add(_find_branch(plan.pieces[from][-1], leaves, plan.pieces[to][0], comes), leaves, comes)
	_go_on(plan, from, branch)
	_go_on(plan, branch, to)
	return branch


# -- A branch -------------------------------------------------------------------

## From the end of one piece to the beginning of another, leaving and coming in straight:
## of a great many a short one in wide bends.
func _find_branch(start: Vector3, leaves: Vector3, goal: Vector3, comes: Vector3) -> PackedVector3Array:
	const TRIES: int = 2600
	const FINER: int = 900
	var side := (goal - start).cross(Vector3.UP).normalized()
	_ends = PackedVector3Array([start, goal])
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var best := PackedVector3Array()
	var least := INF
	## How far it leaves and comes in straight, and twice how far it goes aside and up.
	var kept := PackedFloat32Array([24.0, 24.0, 0.0, 0.0, 0.0, 0.0])
	const WIDTH: Array[float] = [22.0, 22.0, 26.0, 9.0, 26.0, 9.0]
	for i in TRIES + FINER:
		var tried := kept.duplicate()
		var reach := 1.0 if i < TRIES else 0.25 * (1.0 - float(i - TRIES) / FINER)
		for k in tried.size() if i > 0 else 0:
			var from := tried[k] if i >= TRIES else (24.0 if k < 2 else 0.0)
			tried[k] = from + random.randf_range(-1.0, 1.0) * WIDTH[k] * reach
		var a := start + leaves * maxf(tried[0], 3.0)
		var b := goal - comes * maxf(tried[1], 3.0)
		var c := a.lerp(b, 0.33) + side * tried[2] + Vector3.UP * tried[3]
		var d := a.lerp(b, 0.67) + side * tried[4] + Vector3.UP * tried[5]
		var points := _bend(start, a, c, d, b, goal)
		var costs := _measure(points) + _get_bending(points) + _get_bend_at_an_end(start, a, c) \
				+ _get_bend_at_an_end(goal, b, d)
		if costs < least and _is_free_all_along(points):
			least = costs
			best = points
			kept = tried
	if best.is_empty():
		push_error("[TubePlanner] no branch from %s to %s" % [start.round(), goal.round()])
		return PackedVector3Array([start, goal])
	best = _even(best, STEP)
	print("[TubePlanner]   a branch of %d m, the narrowest bend %.0f m" % [best.size() * STEP, _get_narrowest(best)])
	_remember(best, BRANCH)
	return best


static func _bend(a: Vector3, b: Vector3, c: Vector3, d: Vector3, e: Vector3, f: Vector3) -> PackedVector3Array:
	const PARTS: int = 24
	var points := PackedVector3Array()
	for i in PARTS + 1:
		var t := float(i) / PARTS
		var u := 1.0 - t
		points.append(a * u * u * u * u * u + b * 5.0 * u * u * u * u * t + c * 10.0 * u * u * u * t * t
				+ d * 10.0 * u * u * t * t * t + e * 5.0 * u * t * t * t * t + f * t * t * t * t * t)
	return points


## How it bends where it begins, from its first three points. Whoever goes straight on there
## is no faster than those who turn off, so it counts as if it bent like that for a while.
static func _get_bend_at_an_end(a: Vector3, b: Vector3, c: Vector3) -> float:
	const LASTS: float = 9.0
	var bend := 0.8 * (b - a).cross(c - b).length() / pow(maxf(a.distance_to(b), 0.1), 3.0)
	return bend * bend * LASTS * WIDE * WIDE


func _is_free_all_along(points: PackedVector3Array) -> bool:
	var fine := _even(points, STEP * 0.6)
	for i in range(1, fine.size() - 1):
		if not _is_free(fine[i], RADIUS + 0.4) or _is_by_a_tube(fine[i]):
			return false
	return true


## Tubes flow together at their ends and nowhere else.
func _is_by_a_tube(point: Vector3) -> bool:
	const BESIDE: float = 2.0 * RADIUS + 0.35
	const FLOWS: float = 20.0
	var is_at_an_end := point.distance_to(_ends[0]) < FLOWS or point.distance_to(_ends[1]) < FLOWS
	var cell := Vector3i((point / 8.0).floor())
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for dz in range(-1, 2):
				for other: Vector4 in _laid.get(cell + Vector3i(dx, dy, dz), PackedVector4Array()):
					if is_at_an_end and not _strangers.has(int(other.w)):
						continue
					if Vector3(other.x, other.y, other.z).distance_to(point) < BESIDE:
						return true
	return false


func _remember(points: PackedVector3Array, which: int) -> void:
	for point in _even(points, 1.0):
		var cell := Vector3i((point / 8.0).floor())
		if not _laid.has(cell):
			_laid[cell] = PackedVector4Array()
		_laid[cell].append(Vector4(point.x, point.y, point.z, which))


# -- From house to house ----------------------------------------------------------

## Out of one way round into that to a place farther off, as wide as there is room for: a
## line that turned on the spot could not be swept wide any more. Nothing if it is nearly
## there already.
func _bend_towards(at: Vector3, along: Vector3, to: Vector3) -> PackedVector3Array:
	const RADII: Array[float] = [75.0, 58.0, 44.0, 32.0]
	const TURNS_FROM: float = 1.14
	const STEP_ROUND: float = 0.3
	var ahead := Vector3(along.x, 0.0, along.z).normalized()
	var turns := ahead.signed_angle_to(Vector3(to.x - at.x, 0.0, to.z - at.z), Vector3.UP)
	if absf(turns) < TURNS_FROM:
		return PackedVector3Array()
	for radius in RADII:
		var centre := at + ahead.rotated(Vector3.UP, signf(turns) * PI * 0.5) * radius
		var bend := PackedVector3Array()
		var turned := 0.0
		while turned < PI:
			turned += STEP_ROUND
			var here := centre + (at - centre).rotated(Vector3.UP, signf(turns) * turned)
			if not _is_free(here, RADIUS + APART + 0.9):
				bend.clear()
				break
			bend.append(here)
			var left := ahead.rotated(Vector3.UP, signf(turns) * turned).signed_angle_to(
					Vector3(to.x - here.x, 0.0, to.z - here.z), Vector3.UP)
			if left * signf(turns) < STEP_ROUND:
				break
		if not bend.is_empty():
			return bend
	return PackedVector3Array()


## On from where the line has come to.
func _wind(line: PackedVector3Array, to: Vector3) -> bool:
	const COMES_IN: float = 78.0
	var from := line[-1]
	## Under the rim, over the tracks of the metro.
	if _level == 0 and _is_in_the_caldera(from) and not _is_in_the_caldera(to):
		var ahead := _bore[0].origin.direction_to(_bore[1].origin)
		if not _lead(line, _bore[0].origin - ahead * COMES_IN):
			return false
		line.append_array([_bore[0].origin, _bore[1].origin, _bore[1].origin + ahead * COMES_IN])
	return _lead(line, to)


func _is_in_the_caldera(point: Vector3) -> bool:
	const PAST_IT: float = 20.0
	var summit := Vector3(HoverMetroSystem.SUMMIT_XZ.x, 0.0, HoverMetroSystem.SUMMIT_XZ.y)
	var flat := Vector3(1.0, 0.0, 1.0)
	return (point * flat).distance_to(summit) < (_bore[0].origin * flat).distance_to(summit) + PAST_IT


## Round the towers on the way, on one side and on the other. One it cannot get round it
## leaves out.
func _lead(line: PackedVector3Array, to: Vector3) -> bool:
	var from := line[-1]
	for by in _swing(from, _get_towers_between(from, to), to):
		var at := Vector2(by.x, by.z)
		var part := clampf(from.distance_to(Vector3(at.x, from.y, at.y)) / maxf(from.distance_to(to), 1.0), 0.0, 1.0)
		## In the Glare the floor itself climbs from one horseshoe to the next.
		var high := _get_floor(at) + HIGH if _level == 2 else maxf(lerpf(from.y, to.y, part), _get_floor(at) + HIGH)
		var place := _settle(Vector3(at.x, high + by.y, at.y))
		if not _is_closed_in(place):
			line.append_array(_find_way(line[-1], place).slice(1))
	var last := _find_way(line[-1], to)
	line.append_array(last.slice(1))
	return not last.is_empty()


func _get_towers_between(from: Vector3, to: Vector3) -> PackedVector2Array:
	const WIDE: float = 105.0
	const FAR: float = 110.0
	const FROM_THE_ENDS: float = 60.0
	var start := Vector2(from.x, from.z)
	var way := Vector2(to.x, to.z) - start
	var along := way.normalized()
	var ahead: Array[Array] = []
	for tower in _towers:
		var out := tower.get_center() - start
		var on := out.dot(along)
		if on > FROM_THE_ENDS and on < way.length() - FROM_THE_ENDS and absf(out.dot(along.orthogonal())) < WIDE:
			ahead.append([on, out.dot(along.orthogonal()), tower])
	ahead.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var by := PackedVector2Array()
	var side := 1.0
	var last := -INF
	for each in ahead:
		if each[0] - last < FAR or signf(each[1]) != side and absf(each[1]) > 12.0:
			continue
		var tower: Rect2 = each[2]
		by.append(tower.get_center() + along.orthogonal() * side * (tower.size.x * 0.5 + 11.0))
		last = each[0]
		side = -side
	return by


## Between two places far from each other it swings from side to side, and a little up and
## down. Y is how much that is.
func _swing(from: Vector3, by: PackedVector2Array, to: Vector3) -> PackedVector3Array:
	var way := PackedVector2Array([Vector2(from.x, from.z)]) + by + PackedVector2Array([Vector2(to.x, to.z)])
	var swung := PackedVector3Array()
	var side := 1.0
	for i in range(1, way.size()):
		var aside := way[i - 1].direction_to(way[i]).orthogonal()
		var count := floori(way[i].distance_to(way[i - 1]) / SWINGS.z)
		for k in range(1, count):
			var at := way[i - 1].lerp(way[i], float(k) / count) + aside * side * SWINGS.x
			swung.append(Vector3(at.x, side * SWINGS.y, at.y))
			side = -side
		if i < way.size() - 1:
			swung.append(Vector3(way[i].x, 0.0, way[i].y))
	return swung


## A pocket no line comes out of again.
func _is_closed_in(point: Vector3) -> bool:
	const ENOUGH: int = 900
	var seen: Dictionary[Vector3i, bool] = {Vector3i.ZERO: true}
	var open: Array[Vector3i] = [Vector3i.ZERO]
	while not open.is_empty() and seen.size() < ENOUGH:
		var here: Vector3i = open.pop_front()
		for step: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			var there := here + step
			if not seen.has(there) and _weigh(point + Vector3(there) * CELL) > 0.0:
				seen[there] = true
				open.append(there)
	return seen.size() < ENOUGH


## The nearest place to that where the line can go.
func _settle(point: Vector3) -> Vector3:
	for out in range(0, 64, 4):
		for turn in (16 if out > 0 else 1):
			for up: float in [0.0, 5.0, 10.0, -4.0, 16.0, 24.0]:
				var at := point + Vector3(out, up, 0.0).rotated(Vector3.UP, TAU * turn / 16.0)
				if _weigh(at) > 0.0:
					return at
	push_error("[TubePlanner] nothing free round %s" % point.round())
	return point


## A* from cell to cell. Going up or down costs more than going round.
func _find_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	const MOST: int = 160000
	const CLIMBS: float = 1.8
	if _level > 0 and _is_open_sky(from, to):
		return PackedVector3Array([from, to])
	var start := Vector3i.ZERO
	var goal := Vector3i(((to - from) / CELL).round())
	var cost: Dictionary[Vector3i, float] = {start: 0.0}
	var came: Dictionary[Vector3i, Vector3i] = {}
	var free: Dictionary[Vector3i, float] = {start: 1.0, goal: 1.0}
	var heap: Array[Array] = [[0.0, start]]
	var tried := 0
	while not heap.is_empty() and tried < MOST:
		var here: Vector3i = _pop(heap)[1]
		if here == goal:
			break
		tried += 1
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var step := Vector3i(dx, dy, dz)
					if dx == 0 and dz == 0:
						continue
					var there := here + step
					if not free.has(there):
						free[there] = _weigh(from + Vector3(there) * CELL)
					if free[there] < 0.0:
						continue
					var sum := cost[here] + Vector3(step).length() * free[there] + absf(dy) * CLIMBS
					if sum < cost.get(there, INF):
						cost[there] = sum
						came[there] = here
						_push(heap, [sum + Vector3(goal - there).length() + absi(goal.y - there.y) * CLIMBS, there])
	if not came.has(goal):
		print("[TubePlanner] gave up after %d cells from %s to %s" % [tried, from.round(), to.round()])
		return PackedVector3Array()
	var way := PackedVector3Array([to])
	var at := goal
	while came.has(at):
		at = came[at]
		way.append(from + Vector3(at) * CELL)
	way.reverse()
	return way


## Nothing to go round.
func _is_open_sky(from: Vector3, to: Vector3) -> bool:
	var count := ceili(from.distance_to(to) / CELL)
	for i in range(1, count):
		if _weigh(from.lerp(to, float(i) / count)) < 0.0:
			return false
	return true


# -- What is free -------------------------------------------------------------------

## What a place costs, or below 0 where no line can go.
func _weigh(point: Vector3) -> float:
	if not _is_free(point, FROM_WALLS - 1.2):
		return -1.0
	var on_map := Vector2(point.x, point.z)
	return 1.0 + absf(point.y - _get_floor(on_map) - HIGH) * 0.018 \
			+ clampf((_get_wall(on_map) - ALONG_WALLS) * 0.006, 0.0, 0.35)


func _is_free(point: Vector3, room: float) -> bool:
	var on_map := Vector2(point.x, point.z)
	if point.y < _get_ground(on_map) + room + ROOM or _get_wall(on_map) < room + ROOM:
		return false
	for finger: int in ShaftSystem.NAMES:
		if on_map.distance_to(ShaftSystem.get_place(finger)) < ShaftSystem.RADIUS + room + 0.4:
			return false
	## Whoever flies by takes two metres round them.
	if _is_near(_flown, point, room + 2.6) or _is_drawing and _is_near(_drawn, point, room + APART + RADIUS + 0.8):
		return false
	if _checker.is_wanted_empty(point, room):
		return false
	_ball.radius = room
	_query.transform.origin = point
	return _space.intersect_shape(_query, 1).is_empty()


## Is any of those points nearer than that? Not farther than a cell, metres.
static func _is_near(points: Dictionary[Vector3i, PackedVector3Array], point: Vector3, room: float) -> bool:
	if points.is_empty():
		return false
	var from := Vector3i(((point - Vector3.ONE * room) / 8.0).floor())
	var to := Vector3i(((point + Vector3.ONE * room) / 8.0).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				for other in points.get(Vector3i(x, y, z), PackedVector3Array()):
					if other.distance_squared_to(point) < room * room:
						return true
	return false


## Or so far before it, on the line that leads there.
func _is_in_the_bore(point: Vector3, before: float = 4.0) -> bool:
	if _level > 0:
		return false
	var to := _bore[1].origin - _bore[0].origin
	var along := (point - _bore[0].origin).dot(to.normalized())
	return along > -before and along < to.length() + before \
			and point.distance_to(_bore[0].origin + to.normalized() * along) < 3.0


## What one stands on there: the ground, or over the ice and the clouds the level of the decks.
func _get_floor(at: Vector2) -> float:
	if _level < 2:
		return maxf(_ground.at(at), _deck) if _level == 0 else _deck
	## Between two horseshoes it climbs from one to the other.
	const NEAR_IT: Vector2 = Vector2(150.0, 330.0)
	var height := _deck
	for shoe in Horseshoe.SHOES:
		height = lerpf(height, shoe["level"], smoothstep(NEAR_IT.y, NEAR_IT.x, at.distance_to(shoe["middle"])))
	return height


## Over the clouds there is none, but no tube goes far below the decks.
func _get_ground(at: Vector2) -> float:
	const BELOW: float = 26.0
	return maxf(_ground.at(at), WorldSystems.SEA_LEVEL) if _level == 0 else _get_floor(at) - BELOW


## Metres to the nearest tower, as far as that matters.
func _get_wall(at: Vector2) -> float:
	const SQUARE: float = 40.0
	const FAR: float = 90.0
	var key := Vector2i((at / SQUARE).floor())
	if not _near_towers.has(key):
		_near_towers[key] = _towers.filter(func(tower: Rect2) -> bool:
			return tower.grow(FAR).intersects(Rect2(Vector2(key) * SQUARE, Vector2.ONE * SQUARE)))
	var least := FAR
	for tower: Rect2 in _near_towers[key]:
		var out := (at - tower.get_center()).abs() - tower.size * 0.5
		least = minf(least, Vector2(maxf(out.x, 0.0), maxf(out.y, 0.0)).length() + minf(maxf(out.x, out.y), 0.0))
	return least


# -- Shapes -------------------------------------------------------------------------

## Wide sweeps close to a line that goes from cell to cell: a spline, and what leads it gives
## way for as long as that makes the bends wider or gets it out of something. Beside the
## stops it stays as it is.
func _sweep(line: PackedVector3Array, stops: Array[Stop]) -> PackedVector3Array:
	const TURNS: int = 90
	const AT_MOST: int = 260
	const FEELERS: int = 9
	const FEELS_ABOUT: int = 3
	var led := _even(line, LED_STEP)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for turn in AT_MOST:
		var is_clear := true
		for i in range(2, led.size() - 2):
			var here := led[i]
			var is_at_a_stop := stops.any(func(stop: Stop) -> bool: return here.distance_to(stop.passes) < STRAIGHT)
			if is_at_a_stop or _is_in_the_bore(here, 75.0):
				continue
			var least := _get_strain(led, i)
			var even := (4.0 * (led[i - 1] + led[i + 1]) - led[i - 2] - led[i + 2]) / 6.0
			var tries := PackedVector3Array([here.lerp(even, 0.6)])
			for feeler in (FEELERS if least > IN_THE_WAY else FEELS_ABOUT):
				var off := Vector3(random.randfn(), random.randfn() * 0.6, random.randfn())
				tries.append(here + off * random.randf_range(0.5, 9.0))
			var kept := here
			for tried in tries:
				led[i] = tried
				var strain := _get_strain(led, i)
				if strain < least:
					least = strain
					kept = tried
			led[i] = kept
			is_clear = is_clear and least < IN_THE_WAY
		if is_clear and turn >= TURNS:
			break
	var swept := _even(_spline(led, 1, led.size() - 1), STEP)
	for point in swept:
		if not _is_in_the_bore(point) and not _is_free(point, RADIUS + APART + 0.3):
			push_error("[TubePlanner] the line is not free at %s" % point.round())
	return swept


## Of the spline round a point that leads it: how it bends, and above all what is in its way.
func _get_strain(led: PackedVector3Array, i: int) -> float:
	var points := _spline(led, maxi(i - 2, 1), mini(i + 2, led.size() - 1))
	var sum := _get_bending(points)
	for point in points:
		if not _is_in_the_bore(point) and not _is_free(point, RADIUS + APART + 0.9):
			sum += IN_THE_WAY
	return sum


static func _get_bending(points: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, points.size() - 1):
		var on := points[i].distance_to(points[i + 1])
		var bend := points[i - 1].direction_to(points[i]).angle_to(points[i].direction_to(points[i + 1])) / maxf(on, 0.01)
		sum += bend * bend * on * WIDE * WIDE
	return sum


## A cubic B-spline from one of the leading points to another. It goes through the first and
## the last of all and close by the others.
static func _spline(led: PackedVector3Array, from: int, to: int) -> PackedVector3Array:
	const PARTS: int = 8
	var points := PackedVector3Array()
	for i in range(from - 1, to):
		var a := led[i - 1] if i > 0 else led[0] * 2.0 - led[1]
		var d := led[i + 2] if i + 2 < led.size() else led[-1] * 2.0 - led[-2]
		for k in PARTS:
			var t := float(k) / PARTS
			var u := 1.0 - t
			points.append((a * u * u * u + led[i] * (3.0 * t * t * t - 6.0 * t * t + 4.0)
					+ led[i + 1] * (-3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0) + d * t * t * t) / 6.0)
	if to == led.size() - 1:
		points.append(led[-1])
	return points


static func _even(points: PackedVector3Array, step: float) -> PackedVector3Array:
	var curve := Curve3D.new()
	curve.up_vector_enabled = false
	curve.bake_interval = 0.5
	for point in points:
		curve.add_point(point)
	var count := maxi(roundi(curve.get_baked_length() / step), 1)
	var out := PackedVector3Array()
	for i in count + 1:
		out.append(curve.sample_baked(curve.get_baked_length() * i / count))
	return out


static func _measure(points: PackedVector3Array) -> float:
	var sum := 0.0
	for i in points.size() - 1:
		sum += points[i].distance_to(points[i + 1])
	return sum


static func _find(points: PackedVector3Array, near: Vector3) -> int:
	var best := 0
	for i in points.size():
		if points[i].distance_squared_to(near) < points[best].distance_squared_to(near):
			best = i
	return best


static func _get_narrowest(points: PackedVector3Array) -> float:
	var least := INF
	for i in range(1, points.size() - 1):
		var turn := points[i - 1].direction_to(points[i]).angle_to(points[i].direction_to(points[i + 1]))
		least = minf(least, points[i].distance_to(points[i + 1]) / maxf(turn, 0.0001))
	return least


func _set_holders(plan: TubePlan, line: Line) -> void:
	if _level == 0:
		_set_masts(plan, line.middle)
	else:
		_set_arms_and_engines(plan, line.middle)


## A mast from the ground or the ice wherever nothing is between.
func _set_masts(plan: TubePlan, line: PackedVector3Array) -> void:
	var last := -INF
	for i in line.size():
		if i * STEP - last < MAST_STEP or _is_in_the_bore(line[i]):
			continue
		var foot := Vector3(line[i].x, _get_ground(Vector2(line[i].x, line[i].z)) - 1.5, line[i].z)
		if _is_open(foot, line[i]):
			plan.masts.append_array([foot, line[i]])
			last = i * STEP


func _set_arms_and_engines(plan: TubePlan, line: PackedVector3Array) -> void:
	var last := -INF
	for i in range(2, line.size() - 2):
		if i * STEP - last < FLOAT_STEP:
			continue
		var wall := _find_wall(line[i])
		if wall.is_finite():
			plan.arms.append_array([wall, line[i]])
		elif _is_free_below(line[i]):
			plan.floats.append(line[i])
		else:
			continue
		last = i * STEP


## Straight across from the place under a hoop to the nearest wall, or nothing.
func _find_wall(top: Vector3) -> Vector3:
	const NEAREST: float = 4.0
	const FROM_A_CORNER: float = 2.5
	const THICK: float = 0.7
	var from := top + Vector3.DOWN * TubePlan.ARM_HANGS
	var on_map := Vector2(top.x, top.z)
	for tower in _towers:
		var on := on_map.clamp(tower.position + Vector2.ONE * FROM_A_CORNER, tower.end - Vector2.ONE * FROM_A_CORNER)
		var to := on - on_map
		## Square to the wall, or it would lean on it.
		if to.length() > ARM or minf(absf(to.x), absf(to.y)) > 0.05:
			continue
		var ahead := Vector3(to.x, 0.0, to.y).normalized()
		var ray := PhysicsRayQueryParameters3D.create(from, from + ahead * (ARM + 4.0), CollisionLayers.WALL)
		var hit := _space.intersect_ray(ray)
		if hit.is_empty() or from.distance_to(hit.position) < NEAREST or from.distance_to(hit.position) > ARM \
				or (hit.normal as Vector3).dot(-ahead) < 0.99:
			continue
		var long := from.distance_to(hit.position)
		var is_open := true
		for k in range(1, ceili(long)):
			is_open = is_open and not _checker.is_wanted_empty(from + ahead * k, THICK) \
					and not _is_near(_flown, from + ahead * k, 2.6 + THICK)
		if is_open:
			return hit.position
	return Vector3.INF


func _is_free_below(top: Vector3) -> bool:
	const ENGINE: float = 1.4
	for down: float in [2.0, 4.0]:
		if _is_near(_flown, top + Vector3.DOWN * down, 2.6 + ENGINE):
			return false
	for down: float in [4.0, 6.0]:
		var at := top + Vector3.DOWN * down
		_ball.radius = ENGINE
		_query.transform.origin = at
		if _checker.is_wanted_empty(at, ENGINE) or not _space.intersect_shape(_query, 1).is_empty():
			return false
		for other: Vector4 in _laid.get(Vector3i((at / 8.0).floor()), PackedVector4Array()):
			if Vector3(other.x, other.y, other.z).distance_to(at) < RADIUS + ENGINE:
				return false
	return true


func _is_open(foot: Vector3, top: Vector3) -> bool:
	const THICK: float = 1.4
	_ball.radius = THICK
	var height := foot.y + 1.5 + THICK * 1.5
	while height < top.y - RADIUS - APART:
		var at := Vector3(top.x, height, top.z)
		_query.transform.origin = at
		if _checker.is_wanted_empty(at, 1.0) or not _space.intersect_shape(_query, 1).is_empty():
			return false
		for other: Vector4 in _laid.get(Vector3i((at / 8.0).floor()), PackedVector4Array()):
			if Vector3(other.x, other.y, other.z).distance_to(at) < RADIUS + THICK * 0.7:
				return false
		height += 1.6
	return true


# -- A heap ---------------------------------------------------------------------------

static func _push(heap: Array[Array], entry: Array) -> void:
	heap.append(entry)
	var i := heap.size() - 1
	while i > 0:
		var above := (i - 1) >> 1
		if heap[above][0] <= heap[i][0]:
			break
		var kept := heap[above]
		heap[above] = heap[i]
		heap[i] = kept
		i = above


static func _pop(heap: Array[Array]) -> Array:
	var top := heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	while true:
		var least := i
		for below: int in [2 * i + 1, 2 * i + 2]:
			if below < heap.size() and heap[below][0] < heap[least][0]:
				least = below
		if least == i:
			return top
		var kept := heap[least]
		heap[least] = heap[i]
		heap[i] = kept
		i = least
	return top

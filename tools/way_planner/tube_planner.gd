# =============================================================================
# tube_planner.gd — TubePlanner: finds the way of the tubes through the finished world.
#
# Two tubes, one each way, wind round each other and from house to house past every stop.
# Beside a stop they lie one over the other: the lower one sends a branch down to the way
# out, the upper one takes in what comes up from the way in, so no branch crosses another.
#
# First comes the line between the two, from cell to cell (A*) round the towers on its way,
# then it is bent into wide sweeps, then every branch is looked for among many. What they
# keep clear of is asked of the world itself: whatever is solid, the ground, everything
# WayChecker wants empty (people, lanes, tracks), the shafts, and the tubes there are already.
#
#   godot --headless --script res://tools/way_planner/plan_tubes_cli.gd
#
# Run it again after the city, the decks or a stop have moved.
# =============================================================================
extends RefCounted
class_name TubePlanner

const PATH: String = "res://data/ways/tubes.tres"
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
const IN_THE_WAY: float = 200.0

## A stop: from the mouth of its way out to the line, and to where the line ends at the first
## and the last one, how far before and behind a stop the branches are, and how far the line is
## straight.
const REACH: float = 40.0
const LAST_REACH: float = 64.0
const BRANCHES: float = 39.0
const STRAIGHT: float = 48.0
## The mouth of a way out over the floor, and how it comes down to that.
const MOUTH: float = 2.45
const TAIL: float = 16.0
const TAIL_DROP: float = 4.0
## A way in turns level so high over the floor, in such a bend.
const TRUNK: float = 10.5
const TRUNK_BEND: float = 6.5

var _space: PhysicsDirectSpaceState3D
var _ground: GroundHeight
var _checker: WayChecker
var _bore: Array[Transform3D] = []
var _towers: Array[Rect2] = []
var _query := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
## The towers near a cell of the map: farther ones do not matter to it.
var _near_towers: Dictionary[Vector2i, Array] = {}
## Points of the tubes there are and which they belong to, by cell of 8 m: 0 and 1 are the
## long ones, 2 the branches.
var _laid: Dictionary[Vector3i, PackedVector4Array] = {}
## The branch it looks for: its ends, and the long one it touches there.
var _ends := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _own: int = 0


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
	func find_line(before: Stop, after: Stop) -> void:
		var is_last := before == null or after == null
		passes = mouth - lands * (LAST_REACH if is_last else REACH) + Vector3.UP * (over - MOUTH)
		if is_last:
			along = lands if after == null else -lands
			return
		along = lands.cross(Vector3.UP)
		if along.dot(after.mouth - before.mouth) < 0.0:
			along = -along


## The first line: from the foot of Maruyama past the start of the game and out over the ice.
static func get_stops() -> Array[Stop]:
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


func _init(world: Node3D, towers: Array[Dictionary]) -> void:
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
	for tower in towers:
		var size: Vector2 = tower.footprint
		_towers.append(Rect2(Vector2(tower.position.x, tower.position.z) - size * 0.5, size))


func plan(stops: Array[Stop]) -> TubePlan:
	var last := stops.size() - 1
	for i in stops.size():
		stops[i].find_line(stops[i - 1] if i > 0 else null, stops[i + 1] if i < last else null)
	var line := PackedVector3Array()
	for i in stops.size():
		var stop := stops[i]
		var comes := stop.passes - stop.along * (STRAIGHT if i > 0 else 0.0)
		if i > 0 and not _wind(line, comes):
			push_error("[TubePlanner] no way from %s to %s" % [stops[i - 1].title, stop.title])
			return null
		line.append_array([comes, stop.passes + stop.along * (STRAIGHT if i < last else 0.0)])
	line = _sweep(line, stops)
	var marks := PackedInt32Array()
	for stop in stops:
		marks.append(_find(line, stop.passes))
	print("[TubePlanner] %d m, the narrowest bend %.0f m" % [line.size() * STEP, _get_narrowest(line)])
	var there := _lay_beside(line, marks, APART)
	var back := _lay_beside(line, marks, -APART)
	back.reverse()
	_remember(there, 0)
	_remember(back, 1)
	var plan := TubePlan.new()
	_cut(plan, stops, [there, back], marks)
	_set_masts(plan, line)
	return plan


# -- The two of them ------------------------------------------------------------

## They wind round the line. Beside a stop the one people get out of is the lower one: that
## is the one from Maruyama before it and the one to Maruyama behind it.
func _lay_beside(line: PackedVector3Array, marks: PackedInt32Array, aside: float) -> PackedVector3Array:
	const HOLDS: float = 14.0
	const TURNS: float = 62.0
	var whole := (line.size() - 1) * STEP
	var out := PackedVector3Array()
	for i in line.size():
		var at := i * STEP
		var quarters := 1.0 - smoothstep(HOLDS, HOLDS + TURNS, at) - smoothstep(whole - HOLDS - TURNS, whole - HOLDS, at)
		for mark in marks.slice(1, -1):
			var from_stop := at - mark * STEP
			var hold := BRANCHES - HOLDS
			quarters -= smoothstep(-BRANCHES - HOLDS - TURNS, -BRANCHES - HOLDS, from_stop) \
					+ 2.0 * smoothstep(-hold, hold, from_stop) \
					+ smoothstep(BRANCHES + HOLDS, BRANCHES + HOLDS + TURNS, from_stop)
		var ahead := line[maxi(i - 1, 0)].direction_to(line[mini(i + 1, line.size() - 1)])
		var right := ahead.cross(Vector3.UP).normalized()
		out.append(line[i] + right.rotated(ahead, quarters * PI * 0.5) * aside)
	return out


## Every place where one goes on another way ends a piece.
func _cut(plan: TubePlan, stops: Array[Stop], long: Array[PackedVector3Array], marks: PackedInt32Array) -> void:
	for stop in stops:
		plan.titles.append(stop.title)
		plan.fronts.append(stop.front)
		plan.queues.append(stop.queue)
		plan.homes.append(stop.home)
		plan.ways_in.append(plan.add(_make_way_in(stop), Vector3.UP, -stop.lands))
		plan.ways_out.append(plan.add(_make_way_out(stop),
				(stop.lands * TAIL + Vector3.DOWN * TAIL_DROP * 2.0).normalized(), stop.lands))
		for piece in plan.pieces.slice(-2):
			_remember(piece, 2)
			for point in piece:
				if point.y > stop.way_in.y + 4.0 and not _is_free(point, RADIUS + 0.4):
					push_error("[TubePlanner] %s is not free at %s" % [stop.title, point.round()])
	const FAR: int = int(BRANCHES / STEP)
	for side in 2:
		var points := long[side]
		var order := range(stops.size()) if side == 0 else range(stops.size() - 1, -1, -1)
		var cuts := PackedInt32Array([0])
		for i: int in order.slice(1, -1):
			var at := marks[i] if side == 0 else points.size() - 1 - marks[i]
			cuts.append_array([at - FAR, at + FAR])
		cuts.append(points.size() - 1)
		var main := PackedInt32Array()
		for i in cuts.size() - 1:
			main.append(plan.add(points.slice(cuts[i], cuts[i + 1] + 1),
					_get_heading(points, cuts[i]), _get_heading(points, cuts[i + 1])))
			if i > 0:
				_go_on(plan, main[i - 1], main[i])
		_own = side
		var first := _join(plan, plan.ways_in[order[0]], main[0])
		for k in range(1, order.size() - 1):
			_join(plan, main[2 * k - 2], plan.ways_out[order[k]])
			_join(plan, plan.ways_in[order[k]], main[2 * k])
		var last := _join(plan, main[-1], plan.ways_out[order[-1]])
		plan.rows.append(PackedInt32Array([first]) + main + PackedInt32Array([last, plan.ways_out[order[-1]]]))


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
		var points := _bend(start, a, a.lerp(b, 0.33) + side * tried[2] + Vector3.UP * tried[3],
				a.lerp(b, 0.67) + side * tried[4] + Vector3.UP * tried[5], b, goal)
		var costs := _measure(points) + _get_bending(points)
		if costs < least and _is_free_all_along(points):
			least = costs
			best = points
			kept = tried
	if best.is_empty():
		push_error("[TubePlanner] no branch from %s to %s" % [start.round(), goal.round()])
		return PackedVector3Array([start, goal])
	best = _even(best, STEP)
	print("[TubePlanner]   a branch of %d m, the narrowest bend %.0f m" % [best.size() * STEP, _get_narrowest(best)])
	_remember(best, 2)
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
					if is_at_an_end and int(other.w) != 1 - _own:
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

## On from where the line has come to.
func _wind(line: PackedVector3Array, to: Vector3) -> bool:
	const COMES_IN: float = 78.0
	var from := line[-1]
	## Under the rim, over the tracks of the metro.
	if (_bore[0].origin - from).dot(_bore[0].origin - to) < 0.0:
		var ahead := _bore[0].origin.direction_to(_bore[1].origin)
		if not _lead(line, _bore[0].origin - ahead * COMES_IN):
			return false
		line.append_array([_bore[0].origin, _bore[1].origin, _bore[1].origin + ahead * COMES_IN])
	return _lead(line, to)


## Round the towers on the way, on one side and on the other. One it cannot get round it
## leaves out.
func _lead(line: PackedVector3Array, to: Vector3) -> bool:
	var from := line[-1]
	for at in _get_towers_between(from, to):
		var part := clampf(from.distance_to(Vector3(at.x, from.y, at.y)) / maxf(from.distance_to(to), 1.0), 0.0, 1.0)
		var place := _settle(Vector3(at.x, maxf(lerpf(from.y, to.y, part), _get_floor(at) + HIGH), at.y))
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
		return PackedVector3Array()
	var way := PackedVector3Array([to])
	var at := goal
	while came.has(at):
		at = came[at]
		way.append(from + Vector3(at) * CELL)
	way.reverse()
	return way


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
	if _checker.is_wanted_empty(point, room):
		return false
	_ball.radius = room
	_query.transform.origin = point
	return _space.intersect_shape(_query, 1).is_empty()


## Or so far before it, on the line that leads there.
func _is_in_the_bore(point: Vector3, before: float = 4.0) -> bool:
	var to := _bore[1].origin - _bore[0].origin
	var along := (point - _bore[0].origin).dot(to.normalized())
	return along > -before and along < to.length() + before \
			and point.distance_to(_bore[0].origin + to.normalized() * along) < 3.0


## What one stands on there: the ground, or over the ice the level of the decks.
func _get_floor(at: Vector2) -> float:
	return maxf(_ground.at(at), WorldSystems.DECK_LEVEL)


func _get_ground(at: Vector2) -> float:
	return maxf(_ground.at(at), WorldSystems.SEA_LEVEL)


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

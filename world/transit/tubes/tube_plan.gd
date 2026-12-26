# =============================================================================
# tube_plan.gd — TubePlan: where the tubes of a stratum go, as data. TubePlanner writes it
# (tools/way_planner/plan_tubes_cli.gd), TubeSystem joins those of all strata, builds them
# and lets people fly in them.
#
# It is made of pieces, one way each. Where one ends another goes on, or two do, and there it
# forks; two that end where a third begins flow together. Of those that go on the first one
# is straight ahead.
# =============================================================================
extends Resource
class_name TubePlan

## Between two points of the long ones, metres: both have as many.
const STEP: float = 3.0
## As fast as it goes, and in the narrowest bend, metres a second.
const FASTEST: float = 56.0
const SLOWEST: float = 11.0
## What a bend may press with, metres a second squared.
const PRESSES: float = 38.0
## As slow as whoever is just being picked up, and whoever is spat out. And up to the first
## fork: one has to read where it goes.
const FIRST_SPEED: float = 3.0
const LAST_SPEED: float = 11.0
const SPEED_UP_THERE: float = 15.0
## An arm reaches that far below the middle of the two tubes it holds.
const ARM_HANGS: float = 3.5

## Every piece, its middle from end to end, which way it goes at either end, by turns, and
## which ones go on from there.
@export var pieces: Array[PackedVector3Array] = []
@export var headings: PackedVector3Array = PackedVector3Array()
@export var next: Array[PackedInt32Array] = []
## How fast everybody is at either end of every piece, so that it fits those before and
## behind it.
@export var paces: PackedVector2Array = PackedVector2Array()
## Of every stop its name, the way the board over its bell looks, the way people line up from
## there, the piece that begins there and the one that ends at its way out.
@export var titles: PackedStringArray = PackedStringArray()
@export var fronts: PackedVector3Array = PackedVector3Array()
@export var queues: PackedVector3Array = PackedVector3Array()
@export var ways_in: PackedInt32Array = PackedInt32Array()
@export var ways_out: PackedInt32Array = PackedInt32Array()
## Where no way with people on it is near: how they come to a stop and leave it, from the
## bell outwards. Nothing where there is one.
@export var homes: Array[PackedVector3Array] = []
## Every line: its name, its stops in a row, and the pieces of its two long ones, by turns
## the way there and the way back.
@export var lines: PackedStringArray = PackedStringArray()
@export var stops: Array[PackedInt32Array] = []
@export var rows: Array[PackedInt32Array] = []
## What holds them: by turns the foot of a mast, or where an arm comes out of a wall, and the
## point between the two tubes there. Over the clouds engines hang under the others.
@export var masts: PackedVector3Array = PackedVector3Array()
@export var arms: PackedVector3Array = PackedVector3Array()
@export var floats: PackedVector3Array = PackedVector3Array()

## Of every line in which stratum it is. Only where several plans have been joined.
var levels: PackedInt32Array = PackedInt32Array()


## All of them in one, in the same order.
static func join(plans: Array[TubePlan]) -> TubePlan:
	var all := TubePlan.new()
	for level in plans.size():
		var plan := plans[level]
		var piece := all.pieces.size()
		var stop := all.titles.size()
		all.pieces.append_array(plan.pieces)
		all.headings.append_array(plan.headings)
		all.paces.append_array(plan.paces)
		all.titles.append_array(plan.titles)
		all.fronts.append_array(plan.fronts)
		all.queues.append_array(plan.queues)
		all.homes.append_array(plan.homes)
		all.lines.append_array(plan.lines)
		all.masts.append_array(plan.masts)
		all.arms.append_array(plan.arms)
		all.floats.append_array(plan.floats)
		all.ways_in.append_array(_move(plan.ways_in, piece))
		all.ways_out.append_array(_move(plan.ways_out, piece))
		for numbers in plan.next:
			all.next.append(_move(numbers, piece))
		for numbers in plan.rows:
			all.rows.append(_move(numbers, piece))
		for numbers in plan.stops:
			all.stops.append(_move(numbers, stop))
			all.levels.append(level)
	return all


static func _move(numbers: PackedInt32Array, by: int) -> PackedInt32Array:
	var moved := numbers.duplicate()
	for i in moved.size():
		moved[i] += by
	return moved


func add(points: PackedVector3Array, begins: Vector3, ends: Vector3) -> int:
	pieces.append(points)
	headings.append_array([begins, ends])
	next.append(PackedInt32Array())
	return pieces.size() - 1


## Where pieces meet everybody is as fast as the slowest of them allows. For the planner,
## when it has them all.
func settle() -> void:
	const TURNS: int = 12
	paces.resize(pieces.size())
	paces.fill(Vector2(FASTEST, FASTEST))
	var ways: Array[TubeWay] = []
	for i in pieces.size():
		ways.append(TubeWay.new(self, i))
	for turn in TURNS:
		for i in ways.size():
			ways[i].keep_pace()
			for on in next[i]:
				var both := minf(ways[i].speeds[-1], ways[on].speeds[0])
				ways[i].speeds[-1] = both
				ways[on].speeds[0] = both
	for i in ways.size():
		ways[i].keep_pace()
		paces[i] = Vector2(ways[i].speeds[0], ways[i].speeds[-1])


## How fast one flies where it bends that much, a part of a turn in radians for every metre.
static func get_speed(bend: float) -> float:
	return clampf(sqrt(PRESSES / maxf(bend, 0.0001)), SLOWEST, FASTEST)

# =============================================================================
# tube_plan.gd — TubePlan: where the tubes go, as data. TubePlanner writes it
# (tools/way_planner/plan_tubes_cli.gd), TubeSystem builds it and lets people fly in it.
#
# It is made of pieces, one way each. Where one ends another goes on, or two do, and there it
# forks; two that end where a third begins flow together.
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

## Every piece, its middle from end to end, which way it goes at either end, by turns, and
## which ones go on from there.
@export var pieces: Array[PackedVector3Array] = []
@export var headings: PackedVector3Array = PackedVector3Array()
@export var next: Array[PackedInt32Array] = []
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
## The two long ones, away from Maruyama and back: their pieces in a row, past every stop.
@export var rows: Array[PackedInt32Array] = []
## What holds them: by turns the foot of a mast and the point between the tubes over it.
@export var masts: PackedVector3Array = PackedVector3Array()


func add(points: PackedVector3Array, begins: Vector3, ends: Vector3) -> int:
	pieces.append(points)
	headings.append_array([begins, ends])
	next.append(PackedInt32Array())
	return pieces.size() - 1


## How fast one flies where it bends that much, a part of a turn in radians for every metre.
static func get_speed(bend: float) -> float:
	return clampf(sqrt(PRESSES / maxf(bend, 0.0001)), SLOWEST, FASTEST)

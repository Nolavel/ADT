# =============================================================================
# chutes_table.gd — ChutesTable: the first gap between the western four, low houses pressed
# against two towers (docs/tower_feet_plan.md). How to plan it anew: LowerDoggerlandTable.
#
# A rough draft. Everything in it is drawn in Blender (tools/street_kit/chutes.py): here is only
# where it lies, and the ways through it, a loop round the southern tower from ring to ring.
# =============================================================================
extends RefCounted
class_name ChutesTable

const TITLE: String = "The Chutes"
const FILE: String = "quarter_chutes"
const PIECE: String = "chutes"
## The frame of the piece, on the level of its street.
const PLACE := Vector3(-336.2, 112.0, 252.0)
const FIRES: Array[Vector2] = [Vector2(61.4, 9.4), Vector2(44.0, -9.8), Vector2(98.6, -7.4), Vector2(2.0, -9.6)]


static func fill(to: QuarterPlanner) -> void:
	to.add_piece(PIECE, PLACE)
	## Their light on the walls is in the drawing (chutes.py, FIRES).
	for fire: Vector2 in FIRES:
		to.add_fire(_put(fire.x, fire.y), [200.0, 270.0, 340.0] if fire.y > 0.0 else [20.0, 90.0, 160.0])
	to.add_way("chutes", "THE CHUTES", PackedVector3Array([
		_put(-11.6, 36.0, -0.9), _put(-8.1, 22.0, -0.4), _put(-5.2, 10.6), _put(-2.4, 6.6), _put(3.0, 4.9), _put(24.0, 4.9), _put(45.0, 4.9),
		_put(54.0, 4.9), _put(75.0, 4.9), _put(96.0, 4.9), _put(101.0, 4.9), _put(103.4, 4.9, 0.8), _put(107.0, 4.9, 2.1), _put(110.5, 6.4, NAN),
		_put(115.0, 16.0, NAN), _put(116.4, 40.0, NAN), _put(113.0, 68.0, NAN), _put(98.0, 88.5, NAN), _put(82.0, 106.5, NAN), _put(78.3, 112.3, NAN),
	]), 1.3)
	to.add_way("chutes_lane", "BEHIND THE CHUTES", PackedVector3Array([
		_put(2.6, 4.0), _put(2.8, -1.5), _put(5.0, -4.2), _put(24.0, -4.2), _put(45.0, -4.2), _put(54.0, -4.2), _put(75.0, -4.2), _put(90.5, -4.1),
		_put(94.6, -2.4), _put(96.4, 0.6), _put(96.6, 4.0),
	]), 0.8)


## `along` the street towards the south, `east` across it, as in the drawing.
static func _put(along: float, east: float, up: float = 0.0) -> Vector3:
	return PLACE + Vector3(east, up, along)

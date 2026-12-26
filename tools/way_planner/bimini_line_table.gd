# =============================================================================
# bimini_line_table.gd — BiminiLineTable: one of the main streets of the city, from Panama Circle
# towards Darwin's Gate. How to plan it anew: LowerDoggerlandTable.
#
# Of it stands the first piece, the slot at the foot of a tower (docs/island_streets_plan.md).
# All there is in it has been drawn in Blender (tools/street_kit/bimini_line.py), its floors,
# walls and railings as well: here is only where it lies, and how one gets on from its ends.
# =============================================================================
extends RefCounted
class_name BiminiLineTable

const TITLE: String = "Bimini Line"
const FILE: String = "quarter_bimini_line"
const PIECE: String = "bimini_line"

const STREET: float = 110.0
## The frame of the piece: X along the street, -Z towards the market.
const PLACE := Vector3(322.0, STREET, -175.5)
## Where the steps from the market come down, and as wide as they are.
const MARKET_STEPS := Vector3(351.3, 0.0, -200.0)
const SECOND_WALK: float = 7.0


static func fill(to: QuarterPlanner) -> void:
	to.add_piece(PIECE, PLACE)
	## Down to the hollow beside the hoarding.
	to.add_flight_down(PLACE + Vector3(90.0, 0.0, -5.4), Vector3.RIGHT, 3.6)
	_lay_ways(to)


## `x` and `y` as in the drawing: along the street, and across it towards the market.
static func _put(x: float, y: float, z: float = 0.0) -> Vector3:
	return PLACE + Vector3(x, z, -y)


static func _lay_ways(to: QuarterPlanner) -> void:
	to.add_way("bimini_line", "BIMINI LINE", PackedVector3Array([
		_put(-46.0, 1.5, 0.45), _put(-42.0, 1.5, 0.45), _put(-28.0, 1.5, 0.2), _put(-14.0, 1.5), _put(-6.0, 1.2), _put(2.0, 1.2), _put(8.0, 0.5), _put(12.0, -0.5),
		_put(17.0, -0.65), _put(21.0, -0.2), _put(26.0, 1.6), _put(34.0, 1.2), _put(46.0, -2.6), _put(57.0, -6.0), _put(66.0, -6.5),
		_put(78.0, -6.5), _put(85.0, -4.8), _put(87.2, 0.2), _put(87.8, 3.6), _put(90.0, 5.4), _put(96.0, 5.6, NAN), _put(103.0, 11.0, NAN),
		_put(106.0, 22.0, NAN), _put(103.0, 34.0, NAN), _put(94.0, 41.0, NAN), _put(89.4, 43.2, NAN), _put(83.0, 43.2, -2.0), _put(80.4, 43.2, -2.0),
	]), 1.5)
	to.add_way("market_steps", "MARKET STEPS", PackedVector3Array([
		_put(30.2, 2.6), _put(29.8, 8.0), _put(29.4, 13.0), _put(29.3, 17.4), _put(29.3, 24.6, 3.6), _put(28.8, 30.0, 3.6), _put(25.6, 37.0, 3.6),
	]), 0.8)

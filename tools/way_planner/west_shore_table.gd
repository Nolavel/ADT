# =============================================================================
# west_shore_table.gd — WestShoreTable: the houses round the greenhouse, across the caldera
# from Lower Doggerland. How to plan it anew: LowerDoggerlandTable.
#
# The path round Maruyama is its street. Everything stands beside that and nothing on it. On
# the west side the greenhouse with a counter before it, and lower down the pump house that
# feeds it. On the east side the produce hall on a court over the hollow, down from there the
# taxis, up from there a house on the hill. One comes from the bus stop West Foot, through
# the arch.
# =============================================================================
extends RefCounted
class_name WestShoreTable

const TITLE: String = "West Shore"
const FILE: String = "quarter_west_shore"

## The street runs along Z of this, north is -Z of it as well, and it lies at 110.5.
const STREET := Vector3(-361.8, 0.0, -82.0)
const STREET_YAW: float = -13.4
const COURT: float = 111.0
const TAXI_YARD: float = 109.8
const HILL: float = 112.6
const PUMP_YARD: float = 109.2


static func fill(to: QuarterPlanner) -> void:
	to.frame = Transform3D(Basis(Vector3.UP, deg_to_rad(STREET_YAW)), STREET)
	to.add_gate("WEST SHORE", Vector3(0.55, 109.95, -14.5), 0.0, 7.6)
	_lay_west_side(to)
	_lay_east_side(to)
	## From side to side, high over the street.
	to.add_line(Vector3(-14.9, COURT + 9.0, -5.0), Vector3(15.6, COURT + 6.2, -3.0), false)
	to.add_line(Vector3(-14.9, COURT + 12.4, 5.4), Vector3(15.6, HILL + 9.2, 13.6), false)
	_lay_ways(to)


static func _lay_west_side(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(-17.0, -9.0, 12.0, 18.0), COURT)
	to.add_flight_down(Vector3(-5.0, COURT, -4.2), Vector3.RIGHT, 6.4)
	to.add_house(&"hydroponic_stack", Vector3(-20.0, COURT, 0.0))
	to.add_stall(Vector3(-9.4, COURT, -7.9), 0.0)
	to.add_row(&"drain_channel", COURT, [[-12.9, -4.0, 0], [-12.9, 0.0, 0], [-12.9, 4.0, 0]])
	to.add_row(&"plaza_bench", COURT, [[-7.0, 2.6, 90], [-7.0, 6.6, 90]])
	to.add_row(&"lantern_bollard", COURT, [[-5.6, 0.0, 0], [-5.6, 8.4, 0], [-5.6, -8.4, 0], [-14.5, 8.5, 0]])
	## Two of them wait at the window for their ration.
	to.add_row(&"haunt", COURT, [[-13.2, 3.3, -90], [-11.6, 3.8, -96], [-8.6, 8.5, 10], [-5.6, -7.6, 100]])

	to.add_flight(Vector3(-12.5, PUMP_YARD, 12.3), Vector3(-12.5, COURT, 9.0), 2.6)
	to.add_floor(Rect2(-17.0, 12.3, 9.0, 14.0), PUMP_YARD)
	to.add_house(&"utility_pump_house", Vector3(-21.25, PUMP_YARD, 19.5))
	## Its water goes over to the greenhouse.
	to.add_row(&"pipe_bridge", PUMP_YARD + 4.9, [[-21.5, 10.2, 90], [-23.7, 10.2, 90]])
	to.add_row(&"drain_channel", PUMP_YARD, [[-14.3, 16.5, 0], [-14.3, 20.5, 0], [-14.3, 24.0, 0]])
	to.add_row(&"lantern_bollard", PUMP_YARD, [[-8.6, 13.0, 0], [-8.6, 25.6, 0]])
	to.add_fire(Vector3(-9.3, PUMP_YARD, 23.4), [200.0, 270.0, 330.0])
	to.add_row(&"haunt", PUMP_YARD, [[-8.7, 20.4, 90], [-11.6, 25.5, 10]])


static func _lay_east_side(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(5.0, -9.0, 10.5, 18.0), COURT)
	to.add_flight_down(Vector3(5.0, COURT, 0.0), Vector3.LEFT, 7.0)
	to.add_house(&"market_arcade", Vector3(19.9, COURT, 0.0), 180.0)
	to.add_stall(Vector3(8.8, COURT, 7.9), 180.0)
	to.add_row(&"drain_channel", COURT, [[13.0, -6.0, 0], [13.0, -2.0, 0], [13.0, 2.0, 0]])
	to.add_row(&"plaza_bench", COURT, [[7.0, -6.3, -90]])
	to.add_row(&"lantern_bollard", COURT, [[5.6, -4.2, 0], [5.6, 4.2, 0], [5.6, 8.4, 0], [14.9, -8.4, 0]])
	to.add_row(&"haunt", COURT, [[13.9, -4.0, -80], [5.7, 6.2, -80], [12.6, -8.4, 170], [14.2, 6.8, -100]])

	to.add_flight(Vector3(9.5, TAXI_YARD, -11.2), Vector3(9.5, COURT, -9.0), 3.0)
	to.add_floor(Rect2(6.0, -26.4, 7.5, 15.2), TAXI_YARD)
	## Before the lift to the pad.
	to.add_floor(Rect2(13.5, -15.9, 6.0, 3.0), TAXI_YARD)
	to.add_house(&"freight_taxi_transfer", Vector3(18.2, TAXI_YARD, -19.3), 180.0)
	to.add_row(&"plaza_bench", TAXI_YARD, [[9.4, -25.4, 0]])
	to.add_row(&"lantern_bollard", TAXI_YARD, [[6.6, -19.4, 0], [12.9, -25.8, 0], [12.8, -12.0, 0]])
	to.add_row(&"haunt", TAXI_YARD, [[6.7, -23.4, -90], [7.0, -17.0, -70]])

	to.add_flight(Vector3(13.2, COURT, 9.0), Vector3(13.2, HILL, 11.9), 2.8)
	to.add_floor(Rect2(6.0, 11.9, 9.5, 14.0), HILL)
	to.add_house(&"tenement_hive", Vector3(19.9, HILL, 19.0), 180.0)
	to.add_row(&"plaza_bench", HILL, [[8.4, 13.9, 180]])
	to.add_row(&"lantern_bollard", HILL, [[6.6, 12.5, 0], [6.6, 25.3, 0], [14.9, 25.3, 0]])
	to.add_row(&"haunt", HILL, [[6.7, 18.4, -90], [10.8, 12.6, 170]])
	to.add_line(Vector3(17.6, HILL + 5.6, 12.7), Vector3(17.6, COURT + 5.9, 6.5), true)
	to.add_line(Vector3(20.6, HILL + 4.4, 12.7), Vector3(20.6, COURT + 5.2, 6.5), true)


## Each of them leaves the street and comes back to it.
static func _lay_ways(to: QuarterPlanner) -> void:
	to.add_way("west_shore", "WEST SHORE", to.put(PackedVector3Array([
		Vector3(0.0, 110.5, -4.2), Vector3(-3.8, 110.4, -4.2), Vector3(-5.0, COURT, -4.2), Vector3(-9.2, COURT, -3.4),
		Vector3(-9.8, COURT, 3.0), Vector3(-12.5, COURT, 8.8), Vector3(-12.5, PUMP_YARD, 12.4),
		Vector3(-11.8, PUMP_YARD, 15.0), Vector3(-8.0, PUMP_YARD, 16.0),
		Vector3(-5.6, 109.8, 16.0), Vector3(-3.0, 110.4, 16.0), Vector3(0.2, 110.7, 16.0),
	])), 1.2)
	to.add_way("west_court", "PRODUCE COURT", to.put(PackedVector3Array([
		Vector3(0.3, 110.5, 0.0), Vector3(4.0, 110.5, 0.0), Vector3(5.0, COURT, 0.0), Vector3(9.6, COURT, -1.6),
		Vector3(9.5, COURT, -8.8), Vector3(9.5, TAXI_YARD, -11.4), Vector3(8.6, TAXI_YARD, -12.7),
		Vector3(6.0, TAXI_YARD, -12.7), Vector3(3.8, 110.3, -12.6), Vector3(0.6, 110.4, -12.4),
	])), 1.2)
	to.add_way("west_hill", "HILL STEPS", to.put(PackedVector3Array([
		Vector3(9.6, COURT, 0.6), Vector3(12.2, COURT, 4.0), Vector3(13.2, COURT, 8.8), Vector3(13.2, HILL, 12.0),
		Vector3(11.4, HILL, 17.0), Vector3(9.0, HILL, 21.6), Vector3(6.0, HILL, 22.4),
		Vector3(3.0, 111.9, 22.4), Vector3(0.4, 111.1, 22.4),
	])), 1.2)

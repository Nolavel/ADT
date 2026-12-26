# =============================================================================
# narrows_table.gd — NarrowsTable: the street between the towers, from the bus stop Metro
# Caldera to the gate of the great gallery. How to plan it anew: LowerDoggerlandTable.
#
# It is one of the main streets of the island (docs/island_streets_plan.md), and the
# narrowest: two rows of houses with their backs to towers a mile high, and behind each row
# a lane along the foot of the tower. It climbs in two flights to the forecourt of the gate.
# From the market of Lower Doggerland steps come down into it.
# =============================================================================
extends RefCounted
class_name NarrowsTable

const TITLE: String = "The Narrows"
const FILE: String = "quarter_narrows"

const LOW: float = 110.0
const MIDDLE: float = 114.0
const HIGH: float = 118.0
## The middle of the street, and where the fronts of its houses stand.
const STREET: float = -175.5
const NORTH: float = -179.0
const SOUTH: float = -172.0
## From the front of a house to its middle.
const DEEP: float = 4.4


static func fill(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(322.0, -193.0, 86.0, 32.8), LOW)
	to.add_flight_down(Vector3(322.0, LOW, STREET), Vector3.LEFT, 7.0)
	to.add_flight(Vector3(408.0, LOW, STREET), Vector3(415.3, MIDDLE, STREET), 7.0)
	to.add_floor(Rect2(415.3, -193.0, 31.0, 33.3), MIDDLE)
	to.add_flight(Vector3(446.3, MIDDLE, STREET), Vector3(453.6, HIGH, STREET), 7.0)
	## The last of it is the forecourt.
	to.add_floor(Rect2(453.6, -190.2, 54.4, 41.0), HIGH)
	to.add_gate("THE NARROWS", Vector3(325.0, LOW, STREET), -90.0, 7.6)
	## Down from the market of Lower Doggerland.
	to.add_flight(Vector3(350.6, LOW, -193.4), Vector3(350.6, LowerDoggerlandTable.MARKET, -200.0), 2.6)
	_line_up(to)
	_furnish(to)
	_lay_ways(to)


static func _line_up(to: QuarterPlanner) -> void:
	for house: Array in [
		[&"tenement_hive", 341.0, LOW, 0.0], [&"market_arcade", 360.6, LOW, 0.0], [&"tenement_hive", 374.0, LOW, 2.8],
		[&"market_arcade", 389.3, LOW, 0.0], [&"tenement_hive", 401.6, LOW, 0.0],
		[&"market_arcade", 422.6, MIDDLE, 0.0], [&"tenement_hive", 438.2, MIDDLE, 0.0],
		[&"market_arcade", 460.6, HIGH, 0.0], [&"tenement_hive", 474.0, HIGH, 0.0],
	]:
		to.add_house(house[0], Vector3(house[1], house[2], NORTH - DEEP), -90.0, house[3])
	for house: Array in [
		[&"market_arcade", 341.6, LOW, 0.0], [&"tenement_hive", 355.0, LOW, 0.0], [&"tenement_hive", 368.2, LOW, 2.8],
		[&"market_arcade", 383.2, LOW, 0.0], [&"tenement_hive", 396.6, LOW, 0.0],
		[&"tenement_hive", 422.4, MIDDLE, 0.0], [&"market_arcade", 437.4, MIDDLE, 0.0],
		[&"tenement_hive", 460.6, HIGH, 0.0], [&"market_arcade", 474.0, HIGH, 0.0],
	]:
		to.add_house(house[0], Vector3(house[1], house[2], SOUTH + DEEP), 90.0, house[3])


static func _furnish(to: QuarterPlanner) -> void:
	for x in range(338, 404, 8):
		to.add_prop(&"drain_channel", Vector3(x, LOW, STREET), 90.0)
	to.add_row(&"lantern_bollard", LOW, [[330.0, -178.6, 0], [330.0, -172.4, 0], [350.6, -186.0, 0], [404.6, -172.6, 0]])
	to.add_row(&"lantern_bollard", MIDDLE, [[430.4, -178.4, 0], [430.2, -172.6, 0]])
	to.add_row(&"lantern_bollard", HIGH, [[483.0, -178.6, 0], [483.0, -172.4, 0], [505.0, -187.0, 0], [505.0, -152.4, 0], [488.0, -152.4, 0]])
	to.add_row(&"plaza_bench", HIGH, [[492.0, -187.6, 0], [499.0, -187.6, 0], [494.0, -151.4, 180]])
	to.add_row(&"stall", HIGH, [[485.2, -159.0, 90]])
	to.add_row(&"haunt", LOW, [[331.0, -177.6, -70], [349.6, -177.6, 180], [381.4, -177.8, 170], [390.2, -173.0, 0]])
	to.add_row(&"haunt", MIDDLE, [[430.6, -177.4, 180], [429.8, -173.4, 10]])
	to.add_row(&"haunt", HIGH, [[486.0, -184.0, 90], [503.0, -186.0, -40], [490.0, -154.0, 150], [502.0, -156.0, -160]])
	for line: Array in [
		[345.0, 6.4, 345.6, 5.0, true], [358.0, 5.6, 357.0, 7.4, true], [371.0, 5.2, 366.0, 5.4, false], [386.0, 5.6, 387.0, 5.4, true],
		[398.0, 7.6, 395.0, 7.8, true], [404.0, 5.2, 399.0, 5.0, false],
	]:
		to.add_line(Vector3(line[0], LOW + line[1], NORTH), Vector3(line[2], LOW + line[3], SOUTH), line[4])
	to.add_line(Vector3(424.0, MIDDLE + 5.6, NORTH), Vector3(420.0, MIDDLE + 7.2, SOUTH), true)
	to.add_line(Vector3(440.0, MIDDLE + 7.4, NORTH), Vector3(436.0, MIDDLE + 5.8, SOUTH), true)
	to.add_line(Vector3(464.0, HIGH + 5.8, NORTH), Vector3(462.0, HIGH + 7.6, SOUTH), true)
	to.add_line(Vector3(472.0, HIGH + 7.2, NORTH), Vector3(476.0, HIGH + 5.8, SOUTH), false)


## One street all the way, from the ring round Maruyama to the bridge over the ice.
static func _lay_ways(to: QuarterPlanner) -> void:
	var points := PackedVector3Array([
		Vector3(286.6, 112.2, -163.0), Vector3(296.0, 110.6, -168.5), Vector3(308.0, 109.4, -173.6), Vector3(320.0, 109.1, STREET),
		Vector3(322.4, LOW, STREET),
	])
	for x in range(334, 407, 12):
		points.append(Vector3(x, LOW, STREET))
	points.append_array([
		Vector3(407.6, LOW, STREET), Vector3(415.4, MIDDLE, STREET), Vector3(430.0, MIDDLE, STREET), Vector3(446.0, MIDDLE, STREET),
		Vector3(453.8, HIGH, STREET), Vector3(468.0, HIGH, STREET), Vector3(482.0, HIGH, STREET + 0.6), Vector3(496.0, HIGH, -171.6),
		GreatGalleryTable.WEST_GATE, GreatGalleryTable.get_start(0),
	])
	for run in GreatGalleryTable.RUNS.size():
		var from := GreatGalleryTable.get_start(run)
		var long: float = GreatGalleryTable.RUNS[run].y * Gallery.BAY
		for i in range(1, 18):
			points.append(from + GreatGalleryTable.get_ahead(run) * long * i / 18.0)
		points.append(from + GreatGalleryTable.get_ahead(run) * long)
		if run < GreatGalleryTable.RUNS.size() - 1:
			points.append(GreatGalleryTable.get_start(run + 1))
	points.append(GreatGalleryTable.EAST_GATE)
	points.append_array(ColdStairsTable.get_way_down())
	to.add_way("east_street", "EAST STREET", points, 2.6)
	to.add_way("narrows_steps", "MARKET STEPS", PackedVector3Array([
		Vector3(350.4, LOW, -176.4), Vector3(350.6, LOW, -184.0), Vector3(350.6, LOW, -193.2), Vector3(350.6, LowerDoggerlandTable.MARKET, -200.2),
		Vector3(349.8, LowerDoggerlandTable.MARKET, -206.0), Vector3(347.0, LowerDoggerlandTable.MARKET, -212.6),
	]), 1.0)

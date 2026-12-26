# =============================================================================
# narrows_table.gd — NarrowsTable: the street between the towers, from the bus stop Metro
# Caldera to the gate of the great gallery. How to plan it anew: LowerDoggerlandTable.
#
# It is one of the main streets of the island (docs/island_streets_plan.md), and the
# narrowest: two rows of houses with their backs to towers a mile high, houses across the
# street, nests on the walls of the towers over the roofs, and behind each row a lane as wide
# as one's shoulders. It climbs in two flights to the forecourt of the gate. From the market of
# Lower Doggerland steps come down into it.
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
## The walls of the towers on both sides.
const NORTH_TOWER: float = -190.4
const SOUTH_TOWER: float = -160.1


static func fill(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(322.0, -193.0, 86.0, 32.8), LOW)
	## The street from the ring comes in level, on a wall of its own (StreetBed).
	to.leave_open(Vector3(322.0, LOW, STREET), 3.6)
	to.add_flight(Vector3(408.0, LOW, STREET), Vector3(415.3, MIDDLE, STREET), 7.0)
	to.add_floor(Rect2(415.3, -193.0, 31.0, 33.3), MIDDLE)
	to.add_flight(Vector3(446.3, MIDDLE, STREET), Vector3(453.6, HIGH, STREET), 7.0)
	## The last of it is the forecourt.
	to.add_floor(Rect2(453.6, -190.2, 54.4, 41.0), HIGH)
	to.add_gate("THE NARROWS", Vector3(325.0, LOW, STREET), -90.0, 7.6)
	## Down from the market of Lower Doggerland.
	to.add_flight(Vector3(350.6, LOW, -193.0), Vector3(350.6, LowerDoggerlandTable.MARKET, -200.0), 2.6)
	_line_up(to)
	_furnish(to)
	to.add_sign("EAST STREET\nTHE LONG LIGHT  220 M\nEAST ICE  1300 M", Vector3(302.4, 109.4, -164.4), -112.0)
	to.add_sign("LOWER DOGGERLAND\nMARKET  30 M UP", Vector3(353.6, LOW, -179.6), 180.0)
	to.add_sign("CALDERA RING\nMETRO  230 M", Vector3(488.0, HIGH, -181.6), 78.0)
	_lay_ways(to)


static func _line_up(to: QuarterPlanner) -> void:
	## On the north side from west to east, on the south side back again.
	to.line_up(Vector3(333.0, LOW, NORTH), Vector3.RIGHT, [
		&"cell_stack", &"row_house_shut", 7.6, &"market_arcade", &"row_house", &"row_house_shut", 0.3, &"tenement_hive", 2.6,
		&"cell_stack", &"row_house",
	])
	to.line_up(Vector3(415.6, MIDDLE, NORTH), Vector3.RIGHT, [&"market_arcade", 0.2, &"row_house", &"cell_stack", &"row_house_shut"])
	to.line_up(Vector3(453.8, HIGH, NORTH), Vector3.RIGHT, [&"tenement_hive", 0.2, &"row_house", &"cell_stack", &"row_house_shut"])
	to.line_up(Vector3(484.6, HIGH, SOUTH), Vector3.LEFT, [&"cell_stack", &"row_house", &"row_house_shut", 0.2, &"market_arcade"])
	to.line_up(Vector3(446.2, MIDDLE, SOUTH), Vector3.LEFT, [&"row_house_shut", &"row_house", &"cell_stack", 0.2, &"tenement_hive"])
	to.line_up(Vector3(404.4, LOW, SOUTH), Vector3.LEFT, [
		&"cell_stack", 0.2, &"market_arcade", &"row_house", &"row_house_shut", 2.6, [&"tenement_hive", 2.8], 0.2, &"cell_stack",
		&"row_house", 0.2, &"market_arcade",
	])
	## Round the forecourt, their backs to the tower and to the hill.
	to.line_up(Vector3(485.6, HIGH, NORTH_TOWER + 0.1), Vector3.RIGHT, [&"cell_stack"], true)
	to.line_up(Vector3(498.6, HIGH, -149.4), Vector3.LEFT, [&"row_house", &"row_house_shut"], true)
	for over: Array in [[359.5, LOW], [421.6, MIDDLE], [462.0, HIGH]]:
		to.add_house(&"over_street", Vector3(over[0], over[1], STREET), 90.0)
	## Up on the walls of the towers, over the roofs of the rows.
	for nest: Array in [[466.0, 7.4], [478.0, 9.8], [500.4, 0.0]]:
		to.add_house(&"tower_cling", Vector3(nest[0], HIGH + nest[1], NORTH_TOWER + 2.0), -90.0)
	for nest: Array in [[366.0, 3.0], [378.0, 8.6], [392.0, 8.0], [404.0, 10.4]]:
		to.add_house(&"tower_cling", Vector3(nest[0], LOW + nest[1], SOUTH_TOWER - 2.0), 90.0)


static func _furnish(to: QuarterPlanner) -> void:
	for x in range(338, 404, 8):
		to.add_prop(&"drain_channel", Vector3(x, LOW, STREET), 90.0)
	to.add_row(&"lantern_bollard", LOW, [[329.6, -178.6, 0], [329.6, -172.4, 0], [353.3, -190.6, 0], [406.2, -179.6, 0], [406.2, -171.4, 0]])
	to.add_row(&"lantern_bollard", HIGH, [[486.0, -181.0, 0], [486.0, -169.2, 0], [506.0, -187.6, 0], [506.0, -152.4, 0]])
	to.add_row(&"plaza_bench", LOW, [[348.0, -190.6, 0]])
	to.add_row(&"plaza_bench", HIGH, [[498.0, -187.8, 0], [502.6, -187.8, 0], [503.4, -151.4, 180]])
	to.add_row(&"stall", LOW, [[325.6, -184.6, 90]])
	to.add_row(&"haunt", LOW, [[331.0, -177.6, -70], [347.2, -181.4, 160], [392.0, -180.6, 170], [372.4, -169.6, 0], [327.0, -168.0, 40], [345.8, -186.0, 90]])
	to.add_row(&"haunt", MIDDLE, [[416.8, -177.8, 160], [445.6, -173.0, 20]])
	to.add_row(&"haunt", HIGH, [[494.6, -184.6, 30], [505.0, -184.6, -30], [490.0, -161.0, 170], [501.0, -156.0, -160]])
	for line: Array in [
		[342.0, 6.6, 341.0, 5.0, true], [353.0, 5.4, 351.0, 7.4, false], [368.6, 7.4, 367.0, 5.6, true], [376.0, 5.4, 375.2, 8.0, true],
		[384.0, 7.6, 386.0, 5.4, true], [401.6, 7.6, 402.0, 5.2, false],
	]:
		to.add_line(Vector3(line[0], LOW + line[1], NORTH), Vector3(line[2], LOW + line[3], SOUTH), line[4])
	to.add_line(Vector3(430.0, MIDDLE + 5.6, NORTH), Vector3(431.4, MIDDLE + 7.4, SOUTH), true)
	to.add_line(Vector3(440.0, MIDDLE + 7.4, NORTH), Vector3(438.0, MIDDLE + 5.6, SOUTH), true)
	to.add_line(Vector3(470.0, HIGH + 5.6, NORTH), Vector3(471.0, HIGH + 7.6, SOUTH), true)
	to.add_line(Vector3(479.0, HIGH + 7.4, NORTH), Vector3(477.0, HIGH + 5.6, SOUTH), true)


## One street all the way, from the ring round Maruyama to the bridge over the ice.
static func _lay_ways(to: QuarterPlanner) -> void:
	var points := PackedVector3Array([
		Vector3(286.6, 112.2, -163.0), Vector3(296.0, 111.4, -168.5), Vector3(308.0, 110.6, -173.6), Vector3(320.0, LOW, STREET),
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
	to.add_way("east_street", "EAST STREET", points, 2.6, true, StreetLines.EAST)
	to.add_way("narrows_steps", "MARKET STEPS", PackedVector3Array([
		Vector3(350.4, LOW, -176.4), Vector3(350.6, LOW, -184.0), Vector3(350.6, LOW, -193.2), Vector3(350.6, LowerDoggerlandTable.MARKET, -200.2),
		Vector3(349.8, LowerDoggerlandTable.MARKET, -206.0), Vector3(347.0, LowerDoggerlandTable.MARKET, -212.6),
	]), 1.0)

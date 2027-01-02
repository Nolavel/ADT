# =============================================================================
# lower_doggerland_table.gd — LowerDoggerlandTable: what stands where in Lower Doggerland,
# on the slope between the first station of the metro and the ridge.
#
# The design is docs/doggerland_lower_district_plan.md. Change something here, then
#   godot --headless --script res://tools/way_planner/plan_ways_cli.gd -- quarters
# and look at it with check_ways_cli.gd. North is -Z.
#
# From the metro one comes up the west steps into the market. North of it, over the hollow,
# lies the pump yard, and from there the alley climbs in two flights to the third tier. A
# bridge leads on to the bench, the highest of the yards. East of the market it goes down to
# the swale, from there up to one more house, or back through the hollow.
# =============================================================================
extends RefCounted
class_name LowerDoggerlandTable

const TITLE: String = "Lower Doggerland"
const FILE: String = "quarter_lower_doggerland"

const MARKET: float = 113.6
const PUMP_YARD: float = 111.4
const TIER_2: float = 115.2
const TIER_3: float = 119.0
const BENCH: float = 123.4
const SWALE: float = 108.0
const UPPER_SWALE: float = 112.4
## The alley climbs along -Z of this, its middle over the origin.
const ALLEY := Vector3(368.0, 0.0, -274.0)
const ALLEY_YAW: float = -50.43
## Half as wide as the flights of the alley.
const FLIGHT: float = 1.9


static func fill(to: QuarterPlanner) -> void:
	_lay_market(to)
	_lay_alley(to)
	_lay_bench(to)
	_lay_swale(to)
	_lay_ways(to)


static func _lay_market(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(307.0, -228.0, 50.0, 28.0), MARKET)
	## The terrace one sees from the metro, and the way in beside it.
	to.add_floor(Rect2(289.5, -214.5, 17.5, 7.0), MARKET)
	to.add_floor(Rect2(289.5, -207.5, 10.1, 13.5), MARKET)
	to.add_flight_down(Vector3(289.5, MARKET, -211.0), Vector3.LEFT, 5.0)
	to.add_gate("LOWER DOGGERLAND", Vector3(289.8, MARKET, -211.0), -90.0, 5.6)
	## Up the side of the dock to its pad.
	to.add_flight(Vector3(297.0, MARKET, -213.75), Vector3(307.2, MARKET + 5.8, -213.75), 1.4)
	to.add_floor(Rect2(307.2, -214.5, 1.6, 1.5), MARKET + 5.8, DeckPlates.Kind.BRIDGE)

	to.add_house(&"market_arcade", Vector3(304.0, MARKET, -201.0), 180.0)
	to.add_house(&"hover_repair_dock", Vector3(304.0, MARKET, -221.0))
	to.add_house(&"market_arcade", Vector3(328.0, MARKET, -198.0), 90.0)
	to.add_house(&"freight_taxi_transfer", Vector3(342.0, MARKET, -223.4), 180.0)
	## Beside its house, free of where people stand, and nothing over it.
	to.plan.taxis.append(Transform3D(Basis.IDENTITY, Vector3(332.9, MARKET, -219.3)))
	to.add_house(&"tenement_hive", Vector3(358.0, MARKET, -205.3), 180.0)
	to.add_house(&"tenement_hive", Vector3(358.0, MARKET, -222.0), 180.0, 2.8)
	to.add_row(&"stall", MARKET, [[341.0, -201.1, 180], [347.6, -201.1, 180], [317.0, -226.9, 0], [326.0, -226.9, 0]])
	for i in 8:
		to.add_prop(&"drain_channel", Vector3(314.0 + i * 4.0, MARKET, -213.5), 90.0)
	to.add_row(&"plaza_bench", MARKET, [[291.0, -204.2, -90], [291.0, -198.4, -90], [320.0, -210.6, 180],
			[334.0, -210.6, 180], [329.0, -219.0, 0]])
	to.add_row(&"lantern_bollard", MARKET, [
		[290.4, -201.3, 0], [290.4, -195.0, 0], [308.6, -207.0, 0], [313.0, -218.5, 0], [327.0, -210.6, 0],
		[322.0, -219.0, 0], [336.0, -218.6, 0], [344.0, -208.0, 0]])
	to.add_row(&"haunt", MARKET, [
		[290.5, -206.8, -90], [290.5, -196.4, -90], [298.4, -207.0, 180], [310.0, -223.5, 90], [309.4, -205.6, 90],
		[312.0, -200.9, 180],
		[319.6, -203.6, 160], [336.6, -203.2, 200], [338.4, -214.6, -90], [352.2, -209.6, -90],
		[352.0, -214.9, -60], [331.6, -227.0, 0], [321.6, -227.0, 20]])
	to.add_fire(Vector3(338.6, MARKET, -206.6))
	to.add_fire(Vector3(296.4, MARKET, -203.6))
	to.add_line(Vector3(308.4, MARKET + 6.0, -205.0), Vector3(322.0, MARKET + 6.0, -201.8), false)
	to.add_line(Vector3(334.0, MARKET + 6.1, -201.9), Vector3(353.6, MARKET + 7.4, -207.0), true)
	to.add_line(Vector3(337.4, MARKET + 5.4, -224.0), Vector3(308.8, MARKET + 5.6, -218.0), false)
	to.add_line(Vector3(353.6, MARKET + 6.4, -211.0), Vector3(353.6, MARKET + 5.4, -217.0), true)

	## Steps go down there to the Bimini Line.
	to.leave_open(Vector3(BiminiLineTable.MARKET_STEPS.x, MARKET, BiminiLineTable.MARKET_STEPS.z), 1.4)

	## North of it a yard over the hollow, and steps down to the next.
	to.add_floor(Rect2(346.8, -247.5, 10.2, 19.5), MARKET)
	to.add_row(&"stall", MARKET, [[347.9, -238.5, 90]])
	to.add_row(&"plaza_bench", MARKET, [[355.9, -240.0, -90]])
	to.add_row(&"lantern_bollard", MARKET, [[356.2, -236.6, 0], [347.6, -230.0, 0]])
	to.add_row(&"haunt", MARKET, [[352.6, -229.4, 10], [356.0, -245.6, -90], [347.8, -245.6, 40]])
	to.add_flight(Vector3(350.0, PUMP_YARD, -251.9), Vector3(350.0, MARKET, -247.5), 4.0)


static func _lay_alley(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(341.0, -266.0, 20.0, 14.5), PUMP_YARD)
	to.add_flight_down(Vector3(359.2, PUMP_YARD, -251.5), Vector3.BACK, 3.0)
	to.add_row(&"plaza_bench", PUMP_YARD, [[342.4, -256.0, 90]])
	to.add_row(&"lantern_bollard", PUMP_YARD, [[347.0, -252.4, 0], [342.0, -260.0, 0], [355.4, -252.2, 0]])
	to.add_row(&"haunt", PUMP_YARD, [[342.2, -263.4, 90], [345.4, -252.8, 200], [353.8, -252.6, 180],
			[349.0, -264.9, 180]])
	to.add_fire(Vector3(357.6, PUMP_YARD, -261.8))

	to.frame = Transform3D(Basis(Vector3.UP, deg_to_rad(ALLEY_YAW)), ALLEY)
	to.add_floor(Rect2(-3.5, 4.0, 7.0, 14.5), PUMP_YARD)
	to.add_flight(Vector3(0.0, PUMP_YARD, 4.3), Vector3(0.0, TIER_2, -5.8), FLIGHT * 2.0)
	to.add_floor(Rect2(-3.5, -18.2, 7.0, 12.4), TIER_2)
	to.add_flight(Vector3(0.0, TIER_2, -16.9), Vector3(0.0, TIER_3, -25.0), FLIGHT * 2.0)
	to.add_floor(Rect2(-3.5, -40.8, 7.0, 15.8), TIER_3)
	## Beside the head of the second flight it opens up to both sides.
	to.add_floor(Rect2(-15.0, -28.1, 13.1, 5.8), TIER_3)
	to.add_floor(Rect2(1.9, -28.1, 10.1, 5.8), TIER_3)
	to.add_floor(Rect2(-8.6, -40.8, 5.2, 3.0), TIER_3)
	to.add_flight(Vector3(3.6, TIER_3, -23.0), Vector3(3.6, TIER_2 + 5.8, -18.3), 1.5)

	to.add_house(&"utility_pump_house", Vector3(-7.75, PUMP_YARD, 11.0))
	to.add_house(&"market_arcade", Vector3(7.2, PUMP_YARD, 11.0), 180.0)
	to.add_house(&"tenement_hive", Vector3(-7.2, TIER_2, -11.4))
	to.add_house(&"hover_repair_dock", Vector3(7.4, TIER_2, -11.8), 180.0)
	to.add_house(&"freight_taxi_transfer", Vector3(-7.3, TIER_3, -34.4))
	to.add_house(&"tenement_hive", Vector3(7.2, TIER_3, -34.4), 180.0, 2.8)
	to.add_row(&"plaza_bench", TIER_3, [[-8.4, -24.0, 0]])
	to.add_row(&"lantern_bollard", TIER_3, [[-3.0, -22.8, 0], [-14.4, -27.4, 0], [6.4, -22.9, 0], [2.6, -40.2, 0]])
	to.add_row(&"lantern_bollard", PUMP_YARD, [[2.9, 4.7, 0]])
	to.add_row(&"lantern_bollard", TIER_2, [[-2.4, -6.5, 0]])
	to.add_row(&"haunt", PUMP_YARD, [[-2.5, 6.0, 80]])
	to.add_row(&"haunt", TIER_2, [[-2.1, -8.6, 90], [1.9, -15.4, -100]])
	to.add_row(&"haunt", TIER_3, [[-14.2, -23.6, -20], [-5.0, -23.0, 0], [9.0, -23.2, 0], [11.0, -26.6, -80],
			[2.0, -37.6, -90]])
	## From house to house over the alley.
	to.add_line(Vector3(-3.15, PUMP_YARD + 5.6, 15.4), Vector3(2.8, PUMP_YARD + 5.8, 14.6), false)
	to.add_line(Vector3(-3.15, PUMP_YARD + 5.4, 7.2), Vector3(2.8, PUMP_YARD + 5.9, 6.4), true)
	to.add_line(Vector3(-3.0, TIER_2 + 6.4, -6.4), Vector3(2.8, PUMP_YARD + 6.2, 5.0), false)
	to.add_line(Vector3(-2.8, TIER_2 + 6.1, -8.0), Vector3(2.6, TIER_2 + 5.5, -7.4), true)
	to.add_line(Vector3(-2.8, TIER_2 + 7.8, -13.6), Vector3(2.6, TIER_2 + 5.6, -14.4), true)
	to.add_line(Vector3(-2.6, TIER_3 + 5.4, -29.2), Vector3(2.8, TIER_3 + 6.2, -30.4), true)
	to.add_line(Vector3(-2.6, TIER_3 + 5.3, -36.0), Vector3(2.8, TIER_3 + 5.6, -35.0), false)
	to.frame = Transform3D.IDENTITY


static func _lay_bench(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(335.0, -335.0, 30.0, 28.0), BENCH)
	to.add_floor(Rect2(343.0, -307.0, 11.0, 7.0), BENCH)
	to.add_flight(_in_alley(Vector3(-13.6, TIER_3, -25.2)),
			Vector3(353.6, BENCH, -303.6), 3.0, DeckPlates.Kind.BRIDGE)
	to.add_house(&"freight_taxi_transfer", Vector3(338.0, BENCH, -312.0))
	to.add_house(&"market_arcade", Vector3(358.0, BENCH, -312.0), 180.0)
	to.add_house(&"tenement_hive", Vector3(340.0, BENCH, -330.0))
	to.add_house(&"tenement_hive", Vector3(361.0, BENCH, -330.0), 180.0, 2.8)
	to.add_row(&"stall", BENCH, [[350.6, -333.9, 0]])
	for i in 4:
		to.add_prop(&"drain_channel", Vector3(349.0, BENCH, -311.5 - i * 4.0))
	to.add_row(&"plaza_bench", BENCH, [[345.6, -301.6, 0], [350.4, -301.6, 0], [346.6, -321.6, 90]])
	to.add_row(&"lantern_bollard", BENCH, [[348.0, -300.8, 0], [345.8, -318.6, 0], [352.4, -321.5, 0],
			[345.6, -328.0, 0]])
	to.add_row(&"haunt", BENCH, [[353.0, -301.0, 0], [343.8, -300.9, 0], [344.4, -317.8, 90], [355.2, -321.0, -90],
			[347.0, -334.0, 0], [354.6, -333.8, -30]])
	to.add_fire(Vector3(346.4, BENCH, -331.2), [100.0, 180.0, 260.0])
	to.add_line(Vector3(344.4, BENCH + 6.2, -325.0), Vector3(356.6, BENCH + 5.0, -325.6), true)
	to.add_line(Vector3(342.7, BENCH + 5.3, -309.0), Vector3(353.6, BENCH + 6.0, -310.6), false)


static func _lay_swale(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(355.0, -218.0, 12.0, 8.7), MARKET)
	to.add_floor(Rect2(362.6, -230.0, 4.4, 12.0), MARKET)
	to.add_flight(Vector3(379.4, SWALE, -226.0), Vector3(367.0, MARKET, -226.0), 3.6)
	to.add_floor(Rect2(379.0, -238.0, 26.0, 22.0), SWALE)
	## Out over the hollow to the far end of the Bimini Line.
	to.add_flight_down(Vector3(405.0, SWALE, -218.7), Vector3.RIGHT, 2.8)
	## Level with the market lies the pad of the dock down there.
	to.add_flight(Vector3(367.0, MARKET, -218.9), Vector3(377.6, SWALE + 5.8, -218.9), 1.8, DeckPlates.Kind.BRIDGE)
	to.add_house(&"utility_pump_house", Vector3(404.0, SWALE, -228.0), 180.0)
	to.add_house(&"hover_repair_dock", Vector3(384.0, SWALE, -215.0), 90.0)
	to.add_floor(Rect2(389.0, -254.0, 11.0, 13.5), UPPER_SWALE)
	to.add_flight(Vector3(391.5, SWALE, -232.2), Vector3(391.5, UPPER_SWALE, -240.5), 3.0)
	to.add_house(&"tenement_hive", Vector3(404.0, UPPER_SWALE, -247.0), 180.0)
	to.add_row(&"stall", SWALE, [[396.6, -236.9, 0]])
	for i in 5:
		to.add_prop(&"drain_channel", Vector3(382.0 + i * 4.0, SWALE, -228.0), 90.0)
	to.add_prop(&"pipe_bridge", Vector3(403.0, SWALE + 6.4, -238.0), 90.0)
	to.add_row(&"plaza_bench", UPPER_SWALE, [[394.6, -253.0, 0]])
	to.add_row(&"plaza_bench", SWALE, [[396.4, -219.6, 180]])
	to.add_row(&"lantern_bollard", SWALE, [[381.0, -222.5, 0], [388.4, -231.8, 0], [398.4, -220.4, 0]])
	to.add_row(&"lantern_bollard", UPPER_SWALE, [[390.0, -252.6, 0]])
	to.add_row(&"lantern_bollard", MARKET, [[366.2, -210.2, 0], [363.4, -229.4, 0]])
	to.add_row(&"haunt", SWALE, [[380.0, -231.4, 90], [398.2, -232.4, -90], [403.6, -236.8, -100],
			[402.6, -217.2, -120]])
	to.add_row(&"haunt", UPPER_SWALE, [[390.2, -246.4, 90]])
	to.add_row(&"haunt", MARKET, [[365.6, -211.4, -90], [364.0, -228.8, 180]])
	to.add_line(Vector3(399.4, SWALE + 5.6, -226.0), Vector3(388.0, SWALE + 5.4, -219.8), false)


static func _lay_ways(to: QuarterPlanner) -> void:
	to.add_way("lower_row", "LOWER ROW", PackedVector3Array([
		Vector3(258.0, 112.4, -208.5), Vector3(270.0, 112.0, -210.6), Vector3(284.0, 110.6, -211.0),
		Vector3(289.5, MARKET, -211.0),
		Vector3(303.0, MARKET, -210.8), Vector3(317.0, MARKET, -213.0), Vector3(333.0, MARKET, -213.4),
		Vector3(344.0, MARKET, -213.6),
		Vector3(349.6, MARKET, -217.4), Vector3(350.2, MARKET, -225.0), Vector3(350.0, MARKET, -237.0),
		Vector3(350.0, MARKET, -247.0), Vector3(350.0, PUMP_YARD, -252.4),
		_in_alley(Vector3(0.0, PUMP_YARD, 20.0)), _in_alley(Vector3(0.0, PUMP_YARD, 12.0)),
		_in_alley(Vector3(0.0, PUMP_YARD, 4.3)),
		_in_alley(Vector3(0.0, TIER_2, -5.8)), _in_alley(Vector3(0.0, TIER_2, -11.0)),
		_in_alley(Vector3(0.0, TIER_2, -16.9)),
		_in_alley(Vector3(0.0, TIER_3, -25.0)), _in_alley(Vector3(-4.0, TIER_3, -26.2)),
		_in_alley(Vector3(-12.0, TIER_3, -25.2)),
		Vector3(366.0, 121.2, -302.6), Vector3(353.6, BENCH, -303.6), Vector3(348.8, BENCH, -307.0),
		Vector3(348.8, BENCH, -317.0), Vector3(350.0, BENCH, -329.0),
	]), 1.5)
	to.add_way("swale_row", "SWALE ROW", PackedVector3Array([
		Vector3(346.0, MARKET, -213.9), Vector3(354.0, MARKET, -214.0), Vector3(359.0, MARKET, -214.0),
		Vector3(364.0, MARKET, -214.3),
		Vector3(365.6, MARKET, -217.4), Vector3(365.4, MARKET, -222.8), Vector3(367.4, MARKET, -226.0),
		Vector3(379.0, SWALE, -226.0), Vector3(386.0, SWALE, -227.4), Vector3(391.3, SWALE, -231.5),
		Vector3(391.5, UPPER_SWALE, -240.5), Vector3(394.4, UPPER_SWALE, -247.0),
	]), 1.2)
	to.add_way("hollow_path", "THE HOLLOW", PackedVector3Array([
		Vector3(385.0, SWALE, -231.6), Vector3(377.6, 107.8, -234.0), Vector3(369.0, 108.6, -237.6),
		Vector3(361.6, 108.6, -241.4),
		Vector3(359.2, 108.6, -245.6), Vector3(359.2, PUMP_YARD, -251.5), Vector3(357.0, PUMP_YARD, -255.6),
		Vector3(351.6, PUMP_YARD, -258.0),
	]), 1.3)


static func _in_alley(at: Vector3) -> Vector3:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(ALLEY_YAW)), ALLEY) * at

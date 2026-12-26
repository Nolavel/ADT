# =============================================================================
# cold_stairs_table.gd — ColdStairsTable: where the great gallery comes out of the mountain, and
# the stairs from there down to the decks over the ice. How to plan it anew:
# LowerDoggerlandTable.
#
# A terrace before the gate with the whole frozen sea under it. From it a flight as wide as a
# street goes down in two steps to the landing, and from there a bridge leads to the walk round
# the nearest tower (DeckPlanner.ASHORE). To the south the gallery goes on along the slope, open
# to the sea: the first piece of the street round the island (docs/island_streets_plan.md).
# =============================================================================
extends RefCounted
class_name ColdStairsTable

const TITLE: String = "Cold Stairs"
const FILE: String = "quarter_cold_stairs"

const TERRACE: float = 100.0
const LEDGE: float = 91.0
const LANE: float = 104.0
const LANDING: float = WorldSystems.DECK_LEVEL
const MIDDLE: float = -132.0
const EDGE: float = 1183.0
## The wall of the tower north of the gate.
const TOWER: float = 1156.6
## Where the bridge from the decks comes ashore.
const ASHORE := Vector3(1244.0, LANDING, -100.0)
const SEA_BAYS: int = 12


static func fill(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(GreatGalleryTable.EAST_GATE.x, -154.0, EDGE - GreatGalleryTable.EAST_GATE.x, 44.0), TERRACE)
	to.add_flight(Vector3(1199.4, LEDGE, MIDDLE), Vector3(EDGE, TERRACE, MIDDLE), 8.0)
	to.add_floor(Rect2(1199.4, -172.0, 7.0, 78.0), LEDGE)
	to.add_floor(Rect2(1186.0, -172.0, 13.4, 36.0), LEDGE)
	to.add_floor(Rect2(1186.0, -128.0, 13.4, 34.0), LEDGE)
	to.add_flight(Vector3(1221.9, LANDING, MIDDLE), Vector3(1206.4, LEDGE, MIDDLE), 8.0)
	to.add_floor(Rect2(1221.9, -152.0, 22.1, 62.0), LANDING)
	to.leave_open(ASHORE, 4.2)

	to.add_gallery(Vector3(1175.0, TERRACE, -110.0), Vector3.BACK, SEA_BAYS, [&"gallery_bay_sea"], true)
	var end := -110.0 + SEA_BAYS * Gallery.BAY
	to.add_floor(Rect2(1164.0, end, 24.0, 14.0), TERRACE)
	## Along the foot of the tower beside the gate, a little higher up.
	to.add_flight(Vector3(1164.6, TERRACE, -154.0), Vector3(1164.6, LANE, -161.3), 4.0)
	to.add_floor(Rect2(TOWER, -204.0, 13.0, 42.7), LANE)

	_line_up(to)
	_furnish(to, end)
	to.add_sign("CALDERA  700 M\nMETRO  M2", Vector3(1168.0, TERRACE, -118.6), 70.0)
	to.add_sign("SEA WALK", Vector3(1167.0, TERRACE, -112.4), 0.0)
	to.add_sign("EAST ICE\nMETRO M1  400 M", Vector3(1241.6, LANDING, -106.4), -90.0)


static func _line_up(to: QuarterPlanner) -> void:
	## Low before the terrace, or nobody would see the ice from there.
	to.line_up(Vector3(1186.1, LEDGE, -138.6), Vector3.FORWARD, [&"market_arcade", 0.2, &"row_house_shut", &"row_house", &"cell_stack"], true)
	to.line_up(Vector3(1186.1, LEDGE, -95.4), Vector3.FORWARD, [5.0, [&"tenement_hive", 2.8], 0.4, &"market_arcade"], true)
	to.line_up(Vector3(TOWER + 0.1, LANE, -169.0), Vector3.FORWARD, [
		&"row_house_shut", &"row_house", &"cell_stack", &"row_house_shut", &"row_house", &"cell_stack",
	], true)
	for nest: Array in [[-177.6, 8.2], [-192.6, 9.4]]:
		to.add_house(&"tower_cling", Vector3(TOWER + 2.0, LANE + nest[1], nest[0]))
	to.add_house(&"freight_taxi_transfer", Vector3(1228.0, LANDING, -144.0))
	## Not farther than this, or it hides the gate from whoever comes over the bridge.
	to.line_up(Vector3(1222.1, LANDING, -90.4), Vector3.FORWARD, [&"row_house_shut", &"row_house", &"cell_stack"], true)


static func _furnish(to: QuarterPlanner, end: float) -> void:
	to.add_row(&"plaza_bench", TERRACE, [[1179.4, -148.6, 90], [1179.4, -142.4, 90], [1179.4, -121.6, 90]])
	to.add_row(&"lantern_bollard", TERRACE, [[1182.2, -152.8, 0], [1182.2, -137.2, 0], [1182.2, -126.8, 0], [1164.0, -152.8, 0], [1164.0, -112.0, 0]])
	to.add_row(&"haunt", TERRACE, [[1181.4, -139.4, 90], [1181.6, -125.0, 80], [1170.0, -152.0, 160], [1167.0, -114.0, 60]])
	to.add_row(&"stall", TERRACE, [[1173.0, -152.6, 0]])
	to.add_row(&"haunt", LANE, [[1168.8, -176.0, 90], [1168.6, -190.0, 80], [1166.0, -202.8, 20]])
	to.add_row(&"lantern_bollard", LANE, [[1169.0, -162.6, 0], [1169.0, -183.0, 0], [1169.0, -203.4, 0]])
	to.add_row(&"plaza_bench", LEDGE, [[1204.0, -148.0, 90], [1204.0, -114.0, 90], [1196.0, -96.0, 180]])
	to.add_row(&"lantern_bollard", LEDGE, [[1205.6, -137.0, 0], [1205.6, -127.0, 0], [1205.6, -171.0, 0], [1205.6, -95.0, 0]])
	to.add_row(&"haunt", LEDGE, [[1205.4, -156.0, 90], [1205.4, -106.0, 90], [1198.0, -139.0, 150]])
	to.add_row(&"stall", LANDING, [[1239.0, -91.4, 180], [1239.0, -150.6, 0]])
	to.add_row(&"plaza_bench", LANDING, [[1240.0, -124.0, 90], [1240.0, -116.0, 90]])
	to.add_row(&"lantern_bollard", LANDING, [[1223.4, -137.4, 0], [1223.4, -126.6, 0], [1243.2, -105.0, 0], [1243.2, -95.0, 0], [1243.2, -140.0, 0]])
	to.add_row(&"haunt", LANDING, [[1242.6, -130.0, 90], [1242.6, -110.0, 90], [1233.4, -121.0, -80]])
	to.add_row(&"plaza_bench", TERRACE, [[1183.6, end + 6.0, 90]])
	to.add_row(&"lantern_bollard", TERRACE, [[1187.2, end + 1.0, 0], [1187.2, end + 13.2, 0], [1165.0, end + 13.2, 0]])
	to.add_row(&"haunt", TERRACE, [[1186.6, end + 10.4, 80], [1178.0, end + 13.0, 0]])


## The end of the East Street, from the gate down to the bridge.
static func get_way_down() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(1172.0, TERRACE, MIDDLE), Vector3(EDGE, TERRACE, MIDDLE), Vector3(1199.4, LEDGE, MIDDLE), Vector3(1206.4, LEDGE, MIDDLE),
		Vector3(1221.9, LANDING, MIDDLE), Vector3(1230.0, LANDING, -130.6), Vector3(1235.6, LANDING, -123.0), Vector3(1236.6, LANDING, -112.0),
		Vector3(1239.0, LANDING, -103.4),
		ASHORE,
	])

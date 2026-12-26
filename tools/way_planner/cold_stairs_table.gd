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
const LANDING: float = WorldSystems.DECK_LEVEL
const MIDDLE: float = -132.0
const EDGE: float = 1183.0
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

	_line_up(to)
	_furnish(to, end)


static func _line_up(to: QuarterPlanner) -> void:
	## Their roofs reach up to the terrace.
	to.add_house(&"tenement_hive", Vector3(1190.4, LEDGE, -144.0))
	to.add_house(&"market_arcade", Vector3(1190.4, LEDGE, -160.0))
	to.add_house(&"market_arcade", Vector3(1190.4, LEDGE, -119.6))
	to.add_house(&"tenement_hive", Vector3(1190.4, LEDGE, -104.4))
	to.add_house(&"freight_taxi_transfer", Vector3(1228.0, LANDING, -144.0))


static func _furnish(to: QuarterPlanner, end: float) -> void:
	to.add_row(&"plaza_bench", TERRACE, [[1179.4, -148.6, 90], [1179.4, -142.4, 90], [1179.4, -121.6, 90]])
	to.add_row(&"lantern_bollard", TERRACE, [[1182.2, -152.8, 0], [1182.2, -137.2, 0], [1182.2, -126.8, 0], [1164.0, -152.8, 0], [1164.0, -112.0, 0]])
	to.add_row(&"haunt", TERRACE, [[1181.4, -139.4, 90], [1181.6, -125.0, 80], [1166.0, -150.0, 120], [1167.0, -114.0, 60]])
	to.add_row(&"stall", TERRACE, [[1168.0, -152.6, 0]])
	to.add_row(&"plaza_bench", LEDGE, [[1204.0, -148.0, 90], [1204.0, -114.0, 90]])
	to.add_row(&"lantern_bollard", LEDGE, [[1205.6, -137.0, 0], [1205.6, -127.0, 0], [1205.6, -171.0, 0], [1205.6, -95.0, 0]])
	to.add_row(&"haunt", LEDGE, [[1205.4, -156.0, 90], [1205.4, -106.0, 90], [1198.0, -139.0, 150]])
	to.add_row(&"stall", LANDING, [[1226.0, -92.0, 180], [1239.0, -150.6, 0]])
	to.add_row(&"plaza_bench", LANDING, [[1240.0, -124.0, 90], [1240.0, -116.0, 90]])
	to.add_row(&"lantern_bollard", LANDING, [[1223.4, -137.4, 0], [1223.4, -126.6, 0], [1243.2, -105.0, 0], [1243.2, -95.0, 0], [1243.2, -140.0, 0]])
	to.add_row(&"haunt", LANDING, [[1242.6, -130.0, 90], [1242.6, -110.0, 90], [1232.0, -92.4, 10]])
	to.add_row(&"plaza_bench", TERRACE, [[1183.6, end + 6.0, 90]])
	to.add_row(&"lantern_bollard", TERRACE, [[1187.2, end + 1.0, 0], [1187.2, end + 13.2, 0], [1165.0, end + 13.2, 0]])
	to.add_row(&"haunt", TERRACE, [[1186.6, end + 10.4, 80], [1178.0, end + 13.0, 0]])


## The end of the East Street, from the gate down to the bridge.
static func get_way_down() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(1172.0, TERRACE, MIDDLE), Vector3(EDGE, TERRACE, MIDDLE), Vector3(1199.4, LEDGE, MIDDLE), Vector3(1206.4, LEDGE, MIDDLE),
		Vector3(1221.9, LANDING, MIDDLE), Vector3(1229.0, LANDING, -128.0), Vector3(1234.0, LANDING, -114.0), Vector3(1238.0, LANDING, -103.0),
		ASHORE,
	])

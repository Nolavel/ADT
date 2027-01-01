# =============================================================================
# tube_lines.gd — TubeLines: which tubes there are to be, as a table.
#
# Every stratum has a network of its own: one line from end to end, and others that leave
# it on the way. A stop is a name and about where it lies. DeckPlanner puts a pier beside
# the decks there (DeckPlates.tubes), unless TubePlanner knows a place for it by hand, and
# TubePlanner finds the way from one to the next.
#
# For another stop write it down here, then run both again:
#   godot --headless --script res://tools/way_planner/plan_ways_cli.gd -- decks
#   godot --headless --script res://tools/way_planner/plan_tubes_cli.gd
# =============================================================================
extends RefCounted
class_name TubeLines

## These have a place on decks that were there before, see TubePlanner.
const BY_HAND: Array[String] = ["MARUYAMA", "CALDERA", "AXIS GATE", "TANGE"]
## By WorldSystems.DECK_LEVELS. A line that `leaves` another one is written down after it.
const NETWORKS: Array[Array] = [
	[
		{"title": "AXIS", "stops": {
			"MARUYAMA": Vector2(58.0, 45.0), "CALDERA": Vector2(203.0, -107.0),
			"AXIS GATE": Vector2(806.0, -1411.0), "TANGE": Vector2(1105.0, -1877.0)}},
		{"title": "EAST", "leaves": "AXIS", "stops": {
			"EAST ICE": Vector2(1760.0, 10.0), "EAST END": Vector2(2640.0, 28.0)}},
		{"title": "NORTH", "leaves": "AXIS", "stops": {
			"NORTH SHORE": Vector2(270.0, -1580.0), "NORTH-WEST": Vector2(-880.0, -1480.0),
			"NORTH-WEST END": Vector2(-1130.0, -1910.0)}},
		{"title": "SOUTH", "stops": {
			"SOUTH-EAST": Vector2(790.0, 1450.0), "WALLED CITY": Vector2(-68.0, 1660.0),
			"SOUTH-WEST": Vector2(-850.0, 1540.0), "SALT ROW": Vector2(-1095.0, 1950.0),
			"LOW WATER": Vector2(-1385.0, 2440.0), "SOUTH END": Vector2(-1670.0, 2930.0)}},
	],
	[
		{"title": "SKY", "stops": {
			"SKY AXIS GATE": Vector2(806.0, -1375.0), "NORTH ROWS": Vector2(110.0, -440.0),
			"MARUYAMA EAST": Vector2(240.0, -30.0), "SOUTH ROWS": Vector2(80.0, 460.0),
			"SKY SOUTH-WEST": Vector2(-806.0, 1441.0)}},
		{"title": "ROWS", "leaves": "SKY", "stops": {
			"EAST ROWS": Vector2(560.0, 210.0), "SKY EAST ICE": Vector2(1615.0, 31.0)}},
	],
	[
		{"title": "CROWN", "stops": {
			"AXIS HEAD": Vector2(805.0, -1385.0), "NORTH ARC": Vector2(60.0, -400.0), "CROWN": Vector2(85.0, -48.0),
			"WEST ARC": Vector2(-330.0, 270.0), "SOUTH-WEST HEAD": Vector2(-810.0, 1460.0)}},
		{"title": "EAST HEAD", "leaves": "CROWN", "stops": {
			"SOUTH RING": Vector2(330.0, 340.0), "EAST ARC": Vector2(580.0, 215.0), "EAST HEAD": Vector2(1630.0, 25.0)}},
	],
]


## Every stop of a stratum and about where it lies.
static func get_stops(level: int) -> Dictionary[String, Vector2]:
	var stops: Dictionary[String, Vector2] = {}
	for line: Dictionary in NETWORKS[level]:
		stops.merge(line["stops"])
	return stops


## About where a line comes from to a stop, and where it goes on to. At either end of it one
## of them is not there.
static func get_neighbours(level: int, title: String) -> PackedVector2Array:
	for line: Dictionary in NETWORKS[level]:
		var titles: Array = line["stops"].keys()
		var i := titles.find(title)
		if i < 0:
			continue
		var before := Vector2.INF
		if i > 0:
			before = line["stops"][titles[i - 1]]
		elif line.has("leaves"):
			before = _get_nearest_on(level, line["leaves"], line["stops"][title])
		return PackedVector2Array([before, line["stops"][titles[i + 1]] if i < titles.size() - 1 else Vector2.INF])
	return PackedVector2Array([Vector2.INF, Vector2.INF])


static func _get_nearest_on(level: int, title: String, to: Vector2) -> Vector2:
	var nearest := Vector2.INF
	for line: Dictionary in NETWORKS[level]:
		if line["title"] == title:
			for at: Vector2 in line["stops"].values():
				if at.distance_to(to) < nearest.distance_to(to):
					nearest = at
	return nearest

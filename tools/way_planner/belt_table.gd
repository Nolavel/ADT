# =============================================================================
# belt_table.gd — BeltTable: the belt round the island (docs/island_belt_plan.md), a quarter for
# each of its pieces, so that nobody walks there but where the player is.
#
# Everything in it is drawn in Blender (tools/street_kit/belt.py); where it runs, how high and
# what its pieces are both read from tools/street_kit/belt_line.json (belt_fit.py).
# =============================================================================
extends RefCounted
class_name BeltTable

const LINE: String = "res://tools/street_kit/belt_line.json"
const LANE: String = "res://tools/street_kit/belt_lane.json"
const CARRIAGES: int = 8
const PACE: float = 1.4
const TITLE: String = "The Belt, %s"
const FILE: String = "quarter_%s"
## Height the pieces are drawn at.
const LEVEL: float = 100.0


static func get_line() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LINE))


static func fill(to: QuarterPlanner, line: Dictionary, piece: String) -> void:
	var nodes: Array = line["nodes"]
	var from: int = line["pieces"][piece][0]
	var last: int = line["pieces"][piece][1]
	to.add_piece(piece, Vector3(nodes[from][0], LEVEL, nodes[from][1]))
	var way := PackedVector3Array()
	for i in range(from, last + 1):
		way.append(Vector3(nodes[i][0], line["levels"][i], nodes[i][1]))
	to.add_way(piece, "THE BELT", way, 1.4)


## The carriage outside of the parapet, once round the island (tools/street_kit/belt_lane.py). Its docks are measured
## along the line as the game draws it, a little longer than the one of the drawing.
static func make_airway() -> Airway:
	var drawn: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LANE))
	var air := Airway.new()
	air.title = "BELT AIR"
	air.bus_line = "BELT  ISLAND RING"
	air.coach = Airway.Coach.BELT
	air.is_ring = true
	air.lanes = PackedInt32Array([1])
	air.lane_aside = 0.0
	air.half_width = 2.0
	air.buses = CARRIAGES
	air.pace = PACE
	air.docks_on_street = true
	for point: Array in drawn["points"]:
		air.points.append(Vector3(point[0], point[1], point[2]))
	for dock: Dictionary in drawn["docks"]:
		var wall := Vector3(dock["origin"][0], dock["level"], dock["origin"][1])
		var along := air.find(wall)
		var berth := wall
		for _pass in 4:
			berth = wall - air.place(along).basis.x * Dock.FROM_BUS
			along = air.find(berth)
		var lane := air.place(along)
		air.add_dock(dock["title"], 1, along, (berth - lane.origin).dot(lane.basis.x), lane.origin.y - wall.y - Dock.STEP)
	print("[BeltTable] %s: %d m, %d docks, %d carriages" % [air.title, roundi(air.get_length()), air.dock_at.size(), air.buses])
	return air

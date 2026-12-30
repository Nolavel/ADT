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


## The carriages outside of the parapet, once round the island and once back (tools/street_kit/belt_lane.py). At every stop
## both have their dock on one island, back to back. The docks are measured along the line as the game draws it.
static func make_airway(is_back: bool) -> Airway:
	const WALLS_APART: float = 0.1
	## In the frame of an island: along the clockwise way, and out to the sea.
	const BRIDGE_AT: float = -8.2
	const LANDING: float = -2.2
	const FRONT: float = 1.65
	var drawn: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LANE))
	var air := Airway.new()
	air.title = "BELT AIR BACK" if is_back else "BELT AIR"
	air.bus_line = "BELT  BACK" if is_back else "BELT  CLOCKWISE"
	air.coach = Airway.Coach.BELT_BACK if is_back else Airway.Coach.BELT
	air.is_ring = true
	air.lanes = PackedInt32Array([1])
	air.lane_aside = 0.0
	air.half_width = 2.0
	air.buses = CARRIAGES
	air.pace = PACE
	air.docks_on_street = true
	for point: Array in drawn["lanes"]["back" if is_back else "clockwise"]:
		air.points.append(Vector3(point[0], point[1], point[2]))
	for stop: Dictionary in drawn["stops"]:
		var middle := Vector3(stop["middle"][0], stop["level"], stop["middle"][1])
		var ahead := Vector3(stop["ahead"][0], 0.0, stop["ahead"][1])
		var sea := -ahead.cross(Vector3.UP)
		var side := -1.0 if is_back else 1.0
		var berth := middle + sea * side * (WALLS_APART + Dock.FROM_BUS)
		var along := air.find(berth)
		var lane := air.place(along)
		air.add_dock(stop["title"], 1, along, (berth - lane.origin).dot(lane.basis.x), lane.origin.y - middle.y - Dock.STEP)
		## Off the street, over the bridge, and to the side where this one stops.
		var bridge := middle + ahead * BRIDGE_AT
		air.dock_ways.append_array([bridge - sea * (float(stop["inner"]) + 1.5), bridge + sea * LANDING, bridge + sea * side * FRONT])
	print("[BeltTable] %s: %d m, %d docks, %d carriages" % [air.title, roundi(air.get_length()), air.dock_at.size(), air.buses])
	return air

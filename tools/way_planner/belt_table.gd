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

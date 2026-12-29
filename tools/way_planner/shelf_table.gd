# =============================================================================
# shelf_table.gd — ShelfTable: the street along the outer slope, from the terrace of Darwin's Gate
# northwards. How to plan it anew: LowerDoggerlandTable.
#
# A rough draft of its first 240 m (docs/island_streets_plan.md). Everything in it is drawn in
# Blender (tools/street_kit/shelf.py); where the middle of the street lies and how high both
# read from tools/street_kit/shelf_line.json.
# =============================================================================
extends RefCounted
class_name ShelfTable

const TITLE: String = "The Shelf"
const FILE: String = "quarter_shelf"
const LINE: String = "res://tools/street_kit/shelf_line.json"
## Of both pieces.
const PLACE := Vector3(1160.0, 100.0, -240.0)
## Along a stretch the steps lie between these two, metres.
const STEPS_FROM: float = 3.0
const STEPS_TO: float = 4.7
## A way that climbs steps lies a little over their noses, and it bends before and after them.
const OVER_STEPS: float = 0.35
const BEND: float = 2.6
## The walk on the wall, up the hill from the middle of the street.
const WALK_ASIDE: float = 6.35


static func fill(to: QuarterPlanner) -> void:
	to.add_piece("shelf_south", PLACE)
	to.add_piece("shelf_north", PLACE)
	var line: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINE))
	var nodes: Array = line["nodes"]
	var street := PackedVector3Array()
	var walk := PackedVector3Array()
	for i in nodes.size() - 1:
		var from := Vector3(nodes[i][0], 0.0, nodes[i][1])
		var to_next := Vector3(nodes[i + 1][0], 0.0, nodes[i + 1][1])
		var ahead := from.direction_to(to_next)
		var up_hill := ahead.cross(Vector3.UP) * -1.0
		var before := Vector3.UP * (float(line["levels"][i]) + OVER_STEPS)
		var after := Vector3.UP * (float(line["levels"][i + 1]) + OVER_STEPS)
		street.append(from + ahead * (STEPS_FROM - BEND) + before)
		street.append(from + ahead * (STEPS_TO + BEND) + after)
		street.append(from + ahead * 16.0 + after)
		walk.append(from + ahead * (2.0 if i == 0 else 12.0) + up_hill * WALK_ASIDE + Vector3.UP * float(line["walk"]))
	to.add_way("shelf", "THE SHELF", street, 1.4)
	to.add_way("shelf_walk", "OVER THE WALL", walk, 1.0)

# =============================================================================
# shelf_table.gd — ShelfTable: the street along the outer slope, from the terrace of Darwin's Gate
# northwards. How to plan it anew: LowerDoggerlandTable.
#
# A rough draft of its first 500 m (docs/island_streets_plan.md). Everything in it is drawn in
# Blender (tools/street_kit/shelf.py); where the middle of the street lies and how high both
# read from tools/street_kit/shelf_line.json.
# =============================================================================
extends RefCounted
class_name ShelfTable

const LINE: String = "res://tools/street_kit/shelf_line.json"
## Of every piece.
const PLACE := Vector3(1160.0, 100.0, -240.0)
## Along a stretch the steps lie between these two, metres.
const STEPS_FROM: float = 3.0
const STEPS_TO: float = 4.7
## A way that climbs steps lies a little over their noses, and it bends before and after them.
const OVER_STEPS: float = 0.35
const BEND: float = 2.6
## The walk on the wall, up the hill from the middle of the street.
const WALK_ASIDE: float = 6.35


class South extends RefCounted:
	const TITLE: String = "The Shelf"
	const FILE: String = "quarter_shelf"

	static func fill(to: QuarterPlanner) -> void:
		ShelfTable.lay(to, ["shelf_south", "shelf_north"], "shelf")


## Under the roof, and on to the square.
class North extends RefCounted:
	const TITLE: String = "The Shelf, under the roof"
	const FILE: String = "quarter_shelf_square"

	static func fill(to: QuarterPlanner) -> void:
		ShelfTable.lay(to, ["shelf_gallery", "shelf_rooms", "shelf_square"], "shelf_roof")


## Some pieces that follow each other, and the ways through them.
static func lay(to: QuarterPlanner, pieces: Array[String], way: String) -> void:
	var line: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINE))
	var nodes: Array = line["nodes"]
	var street := PackedVector3Array()
	var walk := PackedVector3Array()
	for piece in pieces:
		to.add_piece(piece, PLACE)
		for i in range(int(line["pieces"][piece][0]), int(line["pieces"][piece][1])):
			var from := Vector3(nodes[i][0], 0.0, nodes[i][1])
			var ahead := from.direction_to(Vector3(nodes[i + 1][0], 0.0, nodes[i + 1][1]))
			var up_hill := ahead.cross(Vector3.UP) * -1.0
			var before := Vector3.UP * (float(line["levels"][i]) + OVER_STEPS)
			var after := Vector3.UP * (float(line["levels"][i + 1]) + OVER_STEPS)
			street.append(from + ahead * (STEPS_FROM - BEND) + before)
			street.append(from + ahead * (STEPS_TO + BEND) + after)
			street.append(from + ahead * 16.0 + after)
			walk.append(from + ahead * (2.0 if i == 0 else 12.0) + up_hill * WALK_ASIDE + Vector3.UP * float(line["walk"]))
	to.add_way(way, "THE SHELF", street, 1.4)
	to.add_way(way + "_walk", "OVER THE WALL", walk, 1.0)

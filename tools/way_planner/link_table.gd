# =============================================================================
# link_table.gd — LinkTable: the three ways from the belt into the caldera
# (docs/island_belt_plan.md, The links), a quarter for each of their pieces.
#
# Everything in them is drawn in Blender (tools/street_kit/links.py); where they run, how high and
# what their pieces are both read from tools/street_kit/link_line.json (link_fit.py).
# =============================================================================
extends RefCounted
class_name LinkTable

const LINE: String = "res://tools/street_kit/link_line.json"
const FILE: String = "quarter_%s"
const TITLES: Dictionary[String, String] = {
	"north": "The Warm River", "west": "Last Light", "south": "The Red Steps",
}
## Height the pieces are drawn at.
const LEVEL: float = 100.0
## A way that climbs steps lies a little over their noses.
const OVER_STEPS: float = 0.4
## Of a stretch with a flight in it, how long the landings at its ends are.
const LANDING: float = 1.3
## Beside the river, not in it.
const BANK: float = 3.3
## Where the river comes out of the ground one goes round it: how much of that stretch.
const ROUND_THE_SPRING: float = 0.76


static func get_line() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LINE))


static func get_title(line: Dictionary, piece: String) -> String:
	return "%s, %s" % [TITLES[line["pieces"][piece][0]], piece.right(1)]


static func fill(to: QuarterPlanner, line: Dictionary, piece: String) -> void:
	var link: String = line["pieces"][piece][0]
	var from: int = line["pieces"][piece][1]
	var last: int = line["pieces"][piece][2]
	var nodes: Array = line["links"][link]["nodes"]
	var levels: Array = line["links"][link]["levels"]
	var kinds: Array = line["links"][link]["kinds"]
	to.add_piece(piece, Vector3(nodes[from][0], LEVEL, nodes[from][1]))
	var way := PackedVector3Array()
	## Off the head of the stair of the market one turns on the spot, and a way does not.
	for i in range(2 if link == "south" and from == 0 else from, last + 1):
		var here := Vector3(nodes[i][0], levels[i], nodes[i][1])
		var kind: String = kinds[mini(i, kinds.size() - 1)]
		var before: String = kinds[maxi(i - 1, 0)]
		if link == "north" and (kind in ["tube", "cut"]) and before in ["tube", "cut"]:
			var a := Vector3(nodes[maxi(i - 1, 0)][0], 0.0, nodes[maxi(i - 1, 0)][1])
			var b := Vector3(nodes[mini(i + 1, nodes.size() - 1)][0], 0.0, nodes[mini(i + 1, nodes.size() - 1)][1])
			here += a.direction_to(b).cross(Vector3.UP) * BANK
		if link == "north" and kind == "lane" and before == "cut":
			var was := Vector3(nodes[i - 1][0], levels[i - 1], nodes[i - 1][1])
			way.append(was.lerp(here, ROUND_THE_SPRING) + was.direction_to(here).cross(Vector3.UP).normalized() * BANK)
		var climbs := kind == "steps" or kind == "pit"
		## Between two flights it goes round the corner of the landing, not to it.
		if not (kind == "steps" and before == "steps" and i > from and i < last):
			way.append(here + Vector3.UP * (OVER_STEPS if climbs or before == "steps" else 0.0))
		if kind == "steps" and i < last:
			var next := Vector3(nodes[i + 1][0], levels[i + 1], nodes[i + 1][1])
			var flat := Vector3(next.x - here.x, 0.0, next.z - here.z).normalized() * LANDING
			way.append(here + flat + Vector3.UP * OVER_STEPS)
			way.append(next - flat + Vector3.UP * OVER_STEPS)
	to.add_way(piece, TITLES[link].to_upper(), way, 0.8)

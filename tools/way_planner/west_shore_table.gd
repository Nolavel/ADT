# =============================================================================
# west_shore_table.gd — WestShoreTable: the greenhouse across the caldera from Lower
# Doggerland, beside the path round Maruyama. How to plan it anew: LowerDoggerlandTable.
#
# Its front looks east over the path and the bowl. One comes for food at the counter or for
# a ration at the window.
# =============================================================================
extends RefCounted
class_name WestShoreTable

const TITLE: String = "West Shore"
const FILE: String = "quarter_west_shore"

const APRON: float = 111.0


static func fill(to: QuarterPlanner) -> void:
	to.add_floor(Rect2(-379.0, -91.0, 12.0, 18.6), APRON)
	to.add_flight_down(Vector3(-367.0, APRON, -81.0), Vector3.RIGHT, 6.0)
	to.add_house(&"hydroponic_stack", Vector3(-382.0, APRON, -82.0))
	to.add_stall(Vector3(-373.6, APRON, -89.9), 0.0)
	for i in 3:
		to.add_prop(&"drain_channel", Vector3(-374.9, APRON, -86.0 + i * 4.0))
	for at: Vector3 in [Vector3(-369.0, -90.0, -76.0), Vector3(-369.0, -90.0, -86.4)]:
		to.add_prop(&"plaza_bench", Vector3(at.x, APRON, at.z), -at.y)
	for at: Vector2 in [Vector2(-367.7, -84.5), Vector2(-367.7, -77.6), Vector2(-367.7, -73.2), Vector2(-375.6, -73.2)]:
		to.add_prop(&"lantern_bollard", Vector3(at.x, APRON, at.y))
	for at: Vector3 in [Vector3(-375.2, -90.0, -78.7), Vector3(-373.6, -96.0, -78.2), Vector3(-370.0, 20.0, -73.4), Vector3(-368.2, -50.0, -90.2)]:
		to.add_haunt(Vector3(at.x, APRON, at.z), at.y)
	to.add_way("west_shore", "WEST SHORE", PackedVector3Array([
		Vector3(-363.6, 110.4, -81.0), Vector3(-367.0, APRON, -81.0), Vector3(-371.0, APRON, -81.6), Vector3(-371.6, APRON, -85.6),
	]), 1.3)

# =============================================================================
# darwins_gate_table.gd — DarwinsGateTable: from the end of the Bimini Line through the rim of the
# caldera to the sea. A rough draft of all of it (docs/island_streets_plan.md, Darwin's Gate). How to
# plan it anew: LowerDoggerlandTable.
#
# Drawn in Blender (tools/street_kit/darwins_gate.py), here is only where it lies. Three quarters,
# for only the one round the player is peopled.
# =============================================================================
extends RefCounted
class_name DarwinsGateTable

## On the floor in the mouth, and where the Bimini Line ends.
const GATE := Vector3(508.0, 118.0, -170.0)
const STREET := Vector3(412.0, 110.0, -169.0)
## Which way the gallery goes, from east towards south, and how far down in how many metres, degrees.
const TURN: float = -3.338
const FALLS: float = -1.553
const PITCH: float = 9.0
## A way that climbs steps lies a little over their noses.
const OVER_STEPS: float = 0.45
## Along the gallery, metres from the gate: where the pieces begin, and where the last one ends.
const GARDEN_ENDS: float = 199.0
const QUARRY_ENDS: float = GARDEN_ENDS + 11.0 * PITCH + 52.0
const ROW_ENDS: float = QUARRY_ENDS + 31.0 * PITCH
const SEA_ENDS: float = ROW_ENDS + 4.0 * PITCH


class West extends RefCounted:
	const TITLE: String = "Darwin's Gate"
	const FILE: String = "quarter_darwins_west"

	static func fill(to: QuarterPlanner) -> void:
		to.frame = Transform3D(Basis(Vector3.UP, atan2(GATE.z - STREET.z, GATE.x - STREET.x) * -1.0), STREET)
		to.add_piece("darwins_street", Vector3.ZERO)
		var way := PackedVector3Array()
		way.append(to.frame * Vector3(-10.0, OVER_STEPS, 0.0))
		## It begins to climb before the steps and stops after them: a line has no corners.
		for i in 6:
			way.append(to.frame * Vector3(i * 16.0 - 3.0, i * 8.0 / 6.0 + OVER_STEPS, 0.0))
			way.append(to.frame * Vector3(i * 16.0 + 5.8, (i + 1) * 8.0 / 6.0 + OVER_STEPS, 0.0))
		to.frame = DarwinsGateTable.get_frame()
		to.add_piece("darwins_garden", Vector3.ZERO)
		DarwinsGateTable._go_on(way, to, -2.0, GARDEN_ENDS)
		to.add_way("darwins_garden", "DARWIN'S GATE", way, 1.4)


class Middle extends RefCounted:
	const TITLE: String = "Darwin's Gate, the quarry"
	const FILE: String = "quarter_darwins_middle"

	static func fill(to: QuarterPlanner) -> void:
		to.frame = DarwinsGateTable.get_frame()
		to.add_piece("darwins_quarry", Vector3(GARDEN_ENDS, 0.0, 0.0))
		var way := PackedVector3Array()
		DarwinsGateTable._go_on(way, to, GARDEN_ENDS, QUARRY_ENDS)
		to.add_way("darwins_quarry", "THE QUARRY", way, 1.4)


class East extends RefCounted:
	const TITLE: String = "Darwin's Gate, to the ice"
	const FILE: String = "quarter_darwins_east"

	static func fill(to: QuarterPlanner) -> void:
		to.frame = DarwinsGateTable.get_frame()
		to.add_piece("darwins_row", Vector3(QUARRY_ENDS, 0.0, 0.0))
		to.add_piece("darwins_sea", Vector3(ROW_ENDS, 0.0, 0.0))
		var way := PackedVector3Array()
		DarwinsGateTable._go_on(way, to, QUARRY_ENDS, SEA_ENDS + 6.0)
		to.add_way("darwins_row", "DARWIN'S GATE", way, 1.4)


## X along the gallery and down with it, -Z towards the rift.
static func get_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(TURN)) * Basis(Vector3.BACK, deg_to_rad(FALLS)), GATE)


static func _go_on(way: PackedVector3Array, to: QuarterPlanner, from: float, till: float) -> void:
	var steps := ceili((till - from) / 25.0)
	for i in steps + 1:
		way.append(to.frame * Vector3(lerpf(from, till, float(i) / steps), 0.0, 0.0))

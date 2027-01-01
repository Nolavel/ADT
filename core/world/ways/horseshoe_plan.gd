# =============================================================================
# horseshoe_plan.gd — HorseshoePlan: what stands on the horseshoes of the Glare, as data.
# DeckPlanner writes it, HorseshoeBuilder puts it up, CrowdSystem sends people there.
# =============================================================================
extends Resource
class_name HorseshoePlan

const PATH: String = "res://data/ways/horseshoes.tres"

## Halls of glass on a floor beside the deck, and balconies over what it embraces: the
## middle of the floor, +Z towards the deck.
@export var halls: Array[Transform3D] = []
@export var balconies: Array[Transform3D] = []
## Feet of the ribs that reach over the deck, +Z towards it, and how far each reaches.
@export var ribs: Array[Transform3D] = []
@export var rib_spans: PackedFloat32Array = PackedFloat32Array()
## Doors with a gate of light over them.
@export var lit_doors: Array[Transform3D] = []
## Closed bridges from tower to tower, from one point to the next, two by two.
@export var galleries: PackedVector3Array = PackedVector3Array()


func absorb(other: HorseshoePlan) -> void:
	halls.append_array(other.halls)
	balconies.append_array(other.balconies)
	ribs.append_array(other.ribs)
	rib_spans.append_array(other.rib_spans)
	lit_doors.append_array(other.lit_doors)
	galleries.append_array(other.galleries)

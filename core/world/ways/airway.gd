# =============================================================================
# airway.gd — Airway: a line in the air that hovers keep to, and who flies there.
#
# One lane each way or a single one, all of it between the towers. Buses leave their
# lane at a dock: they come to a halt over it and sink.
# =============================================================================
extends WayLine
class_name Airway

## What its buses look like (HoverBus).
enum Coach { CITY, BELT, BELT_BACK }

## 1 along it, -1 against it.
@export var lanes: PackedInt32Array = PackedInt32Array([1, -1])
## From the middle of the airway to a lane, to the right of whoever flies.
@export var lane_aside: float = 5.0
## In every lane: cars at the busiest hour, and buses.
@export var cars: int = 0
@export var buses: int = 0
## What the buses have over the windscreen.
@export var bus_line: String = ""
@export var coach: Coach = Coach.CITY
## How fast one flies here, as a part of the ordinary.
@export var pace: float = 1.0

@export_group("Docks")
## They stand on the floor of a street, as others do on a deck. One lower down brings a floor of its own.
@export var docks_on_street: bool = false
## The way to every dock of a street from the street, LEGS points each, the last one before the dock. Empty: straight on from ahead.
@export var dock_ways: PackedVector3Array = PackedVector3Array()
const LEGS: int = 3
@export var dock_titles: PackedStringArray = PackedStringArray()
## Which lane it serves, metres along the airway, how far to the right of that lane the
## bus stands and how far below it.
@export var dock_lanes: PackedInt32Array = PackedInt32Array()
@export var dock_at: PackedFloat32Array = PackedFloat32Array()
@export var dock_shift: PackedFloat32Array = PackedFloat32Array()
@export var dock_drop: PackedFloat32Array = PackedFloat32Array()


## Where a bus stands at a dock: the middle of its floor, -Z the way it goes. The dock
## is on its right.
func place_berth(dock: int) -> Transform3D:
	var lane := dock_lanes[dock]
	var berth := place(dock_at[dock], lane * (lane_aside + dock_shift[dock]), -dock_drop[dock])
	if lane < 0:
		berth.basis = Basis(-berth.basis.x, berth.basis.y, -berth.basis.z)
	return berth


func add_dock(dock_title: String, lane: int, along: float, shift: float, drop: float) -> void:
	dock_titles.append(dock_title)
	dock_lanes.append(lane)
	dock_at.append(along)
	dock_shift.append(shift)
	dock_drop.append(drop)

# =============================================================================
# tower_portals.gd — TowerPortals: where arteries go through towers, as data.
#
# ArteryPlanner writes it, CityLayout cuts the openings into the towers and
# ArteryBuilder lights them. One entry is one way through one tower.
# =============================================================================
extends Resource
class_name TowerPortals

## Clear inside.
const SIZE: Vector2 = Vector2(22.0, 16.0)
## What has to be left of a wall beside the opening.
const LEAST_WALL: float = 4.5

@export var towers: PackedStringArray = PackedStringArray()
## 1 for a way along X, 0 for one along Z.
@export var along_x: PackedByteArray = PackedByteArray()
## Middle of the opening: over the foot of the tower, and off its middle.
@export var up: PackedFloat32Array = PackedFloat32Array()
@export var aside: PackedFloat32Array = PackedFloat32Array()


func add(tower: String, is_along_x: bool, height: float, off_middle: float) -> void:
	towers.append(tower)
	along_x.append(int(is_along_x))
	up.append(height)
	aside.append(off_middle)


## { along_x, up, aside } of one tower, from the bottom up.
func get_of(tower: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for i in towers.size():
		if towers[i] == tower:
			found.append({"along_x": along_x[i] == 1, "up": up[i], "aside": aside[i]})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["up"] < b["up"])
	return found

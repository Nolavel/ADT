# =============================================================================
# deck_plates.gd — DeckPlates: the floors over the ice that are not a way, as data.
#
# Squares under the stations, bridges, what runs round the foot of a tower, landing
# pads. Rectangles, each with the middle of its top and its size; they overlap where
# one walks from one to the next. WayPlanner writes them.
# =============================================================================
extends Resource
class_name DeckPlates

## The last two only in a QuarterPlan: a flight of steps, and a roof somebody else draws.
enum Kind { SQUARE, APRON, BRIDGE, PAD, DOCK, STEPS, ROOF, WATER }

const CELL: float = 60.0

@export var places: Array[Transform3D] = []
@export var sizes: PackedVector2Array = PackedVector2Array()
@export var kinds: PackedInt32Array = PackedInt32Array()
## Railings of plates and ways both, from one point to the next, two by two. None where
## one floor meets another.
@export var rails: PackedVector3Array = PackedVector3Array()
## Tops of the piles that carry it all. In the upper strata engines hang there.
@export var piles: PackedVector3Array = PackedVector3Array()
## Ways into the towers: on the floor before the wall, +Z out of it.
@export var doors: Array[Transform3D] = []
## Lifts down to the ice: on the floor, the door at -Z.
@export var lifts: Array[Transform3D] = []

## Where somebody cooks: on the floor, +Z out over the counter (Stall).
@export var stalls: Array[Transform3D] = []
## The piers the tubes stop at: the middle of the floor, +Z towards the way people come by.
@export var tubes: Array[Transform3D] = []
@export var tube_titles: PackedStringArray = PackedStringArray()
## The middle of the floor the cell of the BRPD stands on, +Z towards the way (plan_precinct_cli.gd).
@export var precinct: Transform3D = Transform3D.IDENTITY

## Which plates reach into a square of the map.
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


## Everything another one has as well. For planners.
func absorb(other: DeckPlates) -> void:
	places.append_array(other.places)
	sizes.append_array(other.sizes)
	kinds.append_array(other.kinds)
	rails.append_array(other.rails)
	piles.append_array(other.piles)
	doors.append_array(other.doors)
	lifts.append_array(other.lifts)
	stalls.append_array(other.stalls)
	tubes.append_array(other.tubes)
	tube_titles.append_array(other.tube_titles)
	_cells.clear()


func add(kind: Kind, place: Transform3D, size: Vector2) -> void:
	places.append(place)
	sizes.append(size)
	kinds.append(kind)
	_cells.clear()


## Metres from the edge of a plate, seen from above. Below zero on it.
func get_room_beside(plate: int, point: Vector3) -> float:
	var at := places[plate].affine_inverse() * point
	var out := Vector2(absf(at.x), absf(at.z)) - sizes[plate] * 0.5
	return Vector2(maxf(out.x, 0.0), maxf(out.y, 0.0)).length() + minf(maxf(out.x, out.y), 0.0)


func get_near(point: Vector3) -> PackedInt32Array:
	if _cells.is_empty():
		_sort()
	return _cells.get(Vector2i(floori(point.x / CELL), floori(point.z / CELL)), PackedInt32Array())


## Every plate that may reach into an area of the map.
func get_between(area: Rect2) -> PackedInt32Array:
	if _cells.is_empty():
		_sort()
	var found: Dictionary[int, bool] = {}
	for x in range(floori(area.position.x / CELL), floori(area.end.x / CELL) + 1):
		for z in range(floori(area.position.y / CELL), floori(area.end.y / CELL) + 1):
			for plate in _cells.get(Vector2i(x, z), PackedInt32Array()):
				found[plate] = true
	return PackedInt32Array(found.keys())


func _sort() -> void:
	for i in places.size():
		var reach := sizes[i].length() * 0.5 + 4.0
		var middle := places[i].origin
		for x in range(floori((middle.x - reach) / CELL), floori((middle.x + reach) / CELL) + 1):
			for z in range(floori((middle.z - reach) / CELL), floori((middle.z + reach) / CELL) + 1):
				var cell := Vector2i(x, z)
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
				_cells[cell].append(i)

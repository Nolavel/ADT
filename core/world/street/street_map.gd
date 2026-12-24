# =============================================================================
# street_map.gd — StreetMap: where the streets are, for whoever must not stand on
# them. Pure data, there before any system is.
# =============================================================================
extends RefCounted
class_name StreetMap

const STREETS: Array[StreetLine] = [
	preload("res://data/streets/caldera_ring.tres"),
	preload("res://data/streets/metro_walk.tres"),
	preload("res://data/streets/ice_boulevard.tres"),

]


## Metres to the edge of the nearest street, below zero on it.
static func get_room(point: Vector3) -> float:
	var room := INF
	for street in STREETS:
		room = minf(room, get_room_beside(street, point))
	return room


static func get_room_beside(street: StreetLine, point: Vector3) -> float:
	var on_street := street.get_point(street.find(point))
	return Vector2(on_street.x - point.x, on_street.z - point.z).length() - street.get_half_width()


## Moves a place along its own line until no street is nearer than `margin`:
## `place_at` gives the point for a distance, `from` is the wanted one.
static func keep_off(place_at: Callable, from: float, margin: float) -> float:
	for step in 40:
		for way: float in [1.0, -1.0]:
			var at := from + way * step * 2.0
			if get_room(place_at.call(at)) >= margin:
				return at
	return from

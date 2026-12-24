# =============================================================================
# street_line.gd — StreetLine: a street as a line with a width.
#
# Points of the middle of the road, evenly apart, and what lies beside it. Planned
# by tools/street_planner/ and stored in data/streets/. The mesh, the traffic and
# the stops are all placed by metres along it and aside of it, like everything on
# the metro is on a MetroAxis.
# =============================================================================
extends Resource
class_name StreetLine

@export var title: String = ""
@export var is_ring: bool = false
@export var points: PackedVector3Array = PackedVector3Array()
## Half of the road between the kerbs; 0 for a way one only walks on.
@export var road_half: float = 4.6
## Width of the walkway, on each side of a road.
@export var walk: float = 3.0
## Where buses stop, metres along.
@export var stops: PackedFloat32Array = PackedFloat32Array()
@export var stop_titles: PackedStringArray = PackedStringArray()

@export_group("Life")
## What the buses here have over the windscreen.
@export var bus_line: String = ""
## Each way: buses, and cars at the busiest hour.
@export var buses: int = 2
@export var cars: int = 20
## Cars somebody left beside it, and on which side: 0 for both, 1 right, -1 left.
@export var parked: int = 14
@export var parked_side: int = 0
@export var lamp_step: float = 27.0
## How fast one drives here, as a part of what one drives in the caldera.
@export var pace: float = 1.0

## A zebra crossing lies this far before and behind every stop, so that a bus never
## stands on one.
const CROSSING_FROM_STOP: float = 16.0

## The line worked out every metre, for the traffic asks all the time.
var _way: PackedVector3Array = PackedVector3Array()
var _length: float = 0.0
var _metre: float = 1.0


## Laid on the frozen sea: level, with nothing to cut and nothing to hold back.
func is_on_ice() -> bool:
	return points[0].y < WorldSystems.SEA_LEVEL + 1.0


## Metres along of every zebra crossing.
func get_crossings() -> PackedFloat32Array:
	var crossings := PackedFloat32Array()
	for stop in stops:
		for way: float in [-1.0, 1.0]:
			crossings.append(fposmod(stop + way * CROSSING_FROM_STOP, get_length()))
	return crossings


func get_length() -> float:
	if _way.is_empty():
		_work_out()
	return _length


func get_half_width() -> float:
	return road_half + walk


func get_point(along: float) -> Vector3:
	if _way.is_empty():
		_work_out()
	var at := (fposmod(along, _length) if is_ring else clampf(along, 0.0, _length)) / _metre
	var i := int(at)
	return _way[i].lerp(_way[mini(i + 1, _way.size() - 1)], at - i)


## Where the street goes there, uphill and downhill included.
func get_direction(along: float) -> Vector3:
	var reach := minf(1.0, get_length() * 0.25)
	if is_ring:
		return (get_point(along + reach) - get_point(along - reach)).normalized()
	var at := clampf(along, reach, _length - reach)
	return (get_point(at + reach) - get_point(at - reach)).normalized()


## A place on the street: -Z looks along it, +X is its right, level across.
func place(along: float, aside: float = 0.0, up: float = 0.0) -> Transform3D:
	var basis := Basis.looking_at(get_direction(along), Vector3.UP)
	return Transform3D(basis, get_point(along) + basis.x * aside + basis.y * up)


## How far along the street its nearest point to `point` is, seen from above. First
## every LEAP-th point, then those round the best of them.
func find(point: Vector3) -> float:
	const LEAP: int = 8
	var rough := _find_nearest(point, 0, points.size(), LEAP)
	var best := posmod(_find_nearest(point, rough - LEAP, rough + LEAP + 1, 1), points.size())
	var at := best * get_length() / (points.size() if is_ring else points.size() - 1)
	var flat := Vector3(point.x, 0.0, point.z)
	for _pass in 3:
		var here := get_point(at)
		var direction := get_direction(at)
		at += (flat - Vector3(here.x, 0.0, here.z)).dot(Vector3(direction.x, 0.0, direction.z))
	return fposmod(at, _length) if is_ring else clampf(at, 0.0, _length)


func _find_nearest(point: Vector3, from: int, to: int, step: int) -> int:
	var best := from
	var nearest := INF
	for i in range(from, to, step):
		if not is_ring and (i < 0 or i >= points.size()):
			continue
		var at := points[posmod(i, points.size())]
		var away := Vector2(at.x - point.x, at.z - point.z).length_squared()
		if away < nearest:
			nearest = away
			best = i
	return best


func _corner(i: int) -> Vector3:
	return points[posmod(i, points.size())] if is_ring else points[clampi(i, 0, points.size() - 1)]


func _work_out() -> void:
	const PARTS: int = 6
	var spans := points.size() if is_ring else points.size() - 1
	for i in spans:
		for k in PARTS:
			_way.append(_corner(i).cubic_interpolate(
					_corner(i + 1), _corner(i - 1), _corner(i + 2), float(k) / PARTS))
	_way.append(_corner(spans))
	for i in _way.size() - 1:
		_length += _way[i].distance_to(_way[i + 1])
	_metre = _length / (_way.size() - 1)

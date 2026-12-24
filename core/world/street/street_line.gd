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

var _step: float = 0.0


func get_length() -> float:
	return _get_step() * (points.size() if is_ring else points.size() - 1)


func get_half_width() -> float:
	return road_half + walk


func get_point(along: float) -> Vector3:
	var at := _wrap(along) / _get_step()
	var i := floori(at)
	return _corner(i).cubic_interpolate(_corner(i + 1), _corner(i - 1), _corner(i + 2), at - i)


## Where the street goes there, uphill and downhill included.
func get_direction(along: float) -> Vector3:
	return (get_point(along + 0.5) - get_point(along - 0.5)).normalized()


## A place on the street: -Z looks along it, +X is its right, level across.
func place(along: float, aside: float = 0.0, up: float = 0.0) -> Transform3D:
	var basis := Basis.looking_at(get_direction(along), Vector3.UP)
	return Transform3D(basis, get_point(along) + basis.x * aside + basis.y * up)


## How far along the street its nearest point to `point` is, seen from above.
func find(point: Vector3) -> float:
	var best := 0
	var nearest := INF
	for i in points.size():
		var away := Vector2(points[i].x - point.x, points[i].z - point.z).length_squared()
		if away < nearest:
			nearest = away
			best = i
	var at := best * _get_step()
	var flat := Vector3(point.x, 0.0, point.z)
	for _pass in 3:
		var here := get_point(at)
		var direction := get_direction(at)
		at += (flat - Vector3(here.x, 0.0, here.z)).dot(Vector3(direction.x, 0.0, direction.z))
	return _wrap(at) if is_ring else clampf(at, 0.0, get_length())


func _wrap(along: float) -> float:
	return fposmod(along, get_length()) if is_ring else along


func _corner(i: int) -> Vector3:
	return points[posmod(i, points.size())] if is_ring else points[clampi(i, 0, points.size() - 1)]


func _get_step() -> float:
	if _step == 0.0 and points.size() > 1:
		var total := 0.0
		for i in points.size() - 1:
			total += points[i].distance_to(points[i + 1])
		_step = total / (points.size() - 1)
	return _step

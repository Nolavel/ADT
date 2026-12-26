# =============================================================================
# way_line.gd — WayLine: a line through the city, as data.
#
# A way people walk, on the ground or on a deck between the towers. An Airway, which
# hovers keep to, is one too. None of them is a road: there are no wheels here.
#
# A row of points with a smooth curve through them, measured in metres along it.
# =============================================================================
extends Resource
class_name WayLine

enum Kind {
	## People walk there and nothing is built: the ground is as it is.
	PATH,
	## Paved, and the ground cut to it.
	WALK,
	## Hangs between the towers.
	DECK,
}

@export var title: String = ""
@export var kind: Kind = Kind.PATH
@export var is_ring: bool = false
@export var points: PackedVector3Array = PackedVector3Array()
@export var half_width: float = 3.0
@export var lamp_step: float = 27.0
## Slabs on the ground as it is, for a PATH (Paving).
@export var is_paved: bool = false
## A main street has a line of light of its own colour along it. None without an alpha.
@export var line: Color = Color(0.0, 0.0, 0.0, 0.0)

## The line worked out every metre, for the traffic asks all the time.
var _way: PackedVector3Array = PackedVector3Array()
var _length: float = 0.0
var _metre: float = 1.0


func get_length() -> float:
	if _way.is_empty():
		_work_out()
	return _length


func get_point(along: float) -> Vector3:
	if _way.is_empty():
		_work_out()
	var at := (fposmod(along, _length) if is_ring else clampf(along, 0.0, _length)) / _metre
	var i := int(at)
	return _way[i].lerp(_way[mini(i + 1, _way.size() - 1)], at - i)


## Where the way goes there, uphill and downhill included.
func get_direction(along: float) -> Vector3:
	var reach := minf(1.0, get_length() * 0.25)
	if is_ring:
		return (get_point(along + reach) - get_point(along - reach)).normalized()
	var at := clampf(along, reach, _length - reach)
	return (get_point(at + reach) - get_point(at - reach)).normalized()


## A place on the way: -Z looks along it, +X is its right, level across.
func place(along: float, aside: float = 0.0, up: float = 0.0) -> Transform3D:
	var basis := Basis.looking_at(get_direction(along), Vector3.UP)
	return Transform3D(basis, get_point(along) + basis.x * aside + basis.y * up)


## How far along the way its nearest point to `point` is, seen from above. First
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


## Past an end it goes straight on, or the metres near it would be shorter than others.
func _corner(i: int) -> Vector3:
	if is_ring:
		return points[posmod(i, points.size())]
	if i < 0:
		return points[0] * 2.0 - points[1]
	return points[i] if i < points.size() else points[-1] * 2.0 - points[-2]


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

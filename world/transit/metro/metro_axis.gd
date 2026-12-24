# =============================================================================
# metro_axis.gd — MetroAxis: the middle line of a metro line, seen from above.
#
# Straights and arcs, worked out exactly wherever they are asked for. A baked
# curve would turn a train in little jerks, and at 45 m/s everybody standing in
# it sees each of them in the window. The whole line lies at one height.
#
# Tracks, platforms and trains are all placed by how far along the axis they are
# and how far to its side (MetroRun, MetroStation).
# =============================================================================
extends RefCounted
class_name MetroAxis

## Sideways acceleration that people standing in a car put up with, m/s².
const COMFORTABLE: float = 1.3

var height: float
var length: float = 0.0
var is_ring: bool = false

## { from, length, start: Vector2, heading, bend }. `bend` is 1 / radius, positive
## to the right. A heading grows to the right as well: 0 is +X, a quarter is +Z.
var _parts: Array[Dictionary] = []


func _init(start: Vector2, heading: float, at_height: float) -> void:
	height = at_height
	_parts.append({"from": 0.0, "length": 0.0, "start": start, "heading": heading, "bend": 0.0})


static func ring(centre: Vector2, radius: float, at_height: float) -> MetroAxis:
	var axis := MetroAxis.new(centre + Vector2(radius, 0.0), PI * 0.5, at_height)
	axis.arc(radius, TAU)
	axis.is_ring = true
	return axis


func straight(distance: float) -> void:
	_append(distance, 0.0)


## Turns by `angle`, to the right when it is positive.
func arc(radius: float, angle: float) -> void:
	_append(radius * absf(angle), signf(angle) / radius)


## Goes over to a parallel line `aside` metres to the right within `distance`.
func shift(aside: float, distance: float) -> void:
	var radius := (distance * distance + aside * aside) / (4.0 * absf(aside))
	var angle := asin(distance * 0.5 / radius) * signf(aside)
	arc(radius, angle)
	arc(radius, -angle)


func get_end() -> Vector2:
	return get_point(length)


## How far along the axis its nearest point to `point` is.
func find(point: Vector2) -> float:
	var best := 0.0
	var step := 20.0
	for i in ceili(length / step) + 1:
		if get_point(i * step).distance_squared_to(point) < get_point(best).distance_squared_to(point):
			best = i * step
	while step > 0.001:
		step *= 0.5
		for at: float in [best - step, best + step]:
			if get_point(at).distance_squared_to(point) < get_point(best).distance_squared_to(point):
				best = at
	return best


func get_point(along: float) -> Vector2:
	var part := _part_at(along)
	var s := _wrap(along) - float(part["from"])
	var heading: float = part["heading"]
	var bend: float = part["bend"]
	var start: Vector2 = part["start"]
	if bend == 0.0:
		return start + Vector2.from_angle(heading) * s
	var turned := heading + bend * s
	return start + Vector2(sin(turned) - sin(heading), cos(heading) - cos(turned)) / bend


func get_heading(along: float) -> float:
	var part := _part_at(along)
	return float(part["heading"]) + float(part["bend"]) * (_wrap(along) - float(part["from"]))


## A place beside the axis: -Z looks along it, +X is its right.
func place(along: float, aside: float = 0.0, up: float = 0.0) -> Transform3D:
	var heading := get_heading(along)
	var forward := Vector2.from_angle(heading)
	var point := get_point(along) + Vector2(-forward.y, forward.x) * aside
	return Transform3D(Basis(Vector3.UP, -heading - PI * 0.5), Vector3(point.x, height + up, point.y))


## How fast one may go there without people falling over.
func get_speed_limit(along: float) -> float:
	var bend: float = _part_at(along)["bend"]
	return INF if bend == 0.0 else sqrt(COMFORTABLE / absf(bend))


func _append(distance: float, bend: float) -> void:
	var start := get_point(length)
	var heading := get_heading(length)
	if length == 0.0:
		_parts.clear()
	_parts.append({
		"from": length, "length": distance, "start": start, "heading": heading, "bend": bend,
	})
	length += distance


func _wrap(along: float) -> float:
	return fposmod(along, length) if is_ring else along


func _part_at(along: float) -> Dictionary:
	var s := _wrap(along)
	var i := _parts.size() - 1
	while i > 0 and float(_parts[i]["from"]) > s:
		i -= 1
	return _parts[i]

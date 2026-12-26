# =============================================================================
# tube_path.gd — TubePath: a way through the tubes in straight pieces.
#
# A line of the network is one, and so is a ride: out of the gate by its leg, along the
# line, into the next gate by its. Where one is after so many metres is exact, corners
# and all.
# =============================================================================
extends RefCounted
class_name TubePath

## A pod takes a bend like that at full speed, radians, and looks that far to either side
## to see how much it turns in all, metres.
const EASY_BEND: float = 0.35
const BEND_REACH: float = 3.0

var length: float = 0.0
var points := PackedVector3Array()
## Of every point, metres from the start.
var marks := PackedFloat32Array()


func _init(through: PackedVector3Array) -> void:
	for point in through:
		if not points.is_empty():
			var step := point.distance_to(points[-1])
			if step < 0.01:
				continue
			length += step
		points.append(point)
		marks.append(length)


func get_point(along: float) -> Vector3:
	var i := _find(along)
	return points[i].lerp(points[i + 1], (along - marks[i]) / (marks[i + 1] - marks[i]))


func get_direction(along: float) -> Vector3:
	var i := _find(along)
	return points[i].direction_to(points[i + 1])


## Where one has to go slowly, metres from the start.
func get_bends() -> PackedFloat32Array:
	var bends := PackedFloat32Array()
	for i in range(1, points.size() - 1):
		var before := get_direction(maxf(marks[i] - BEND_REACH, 0.0))
		if before.angle_to(get_direction(minf(marks[i] + BEND_REACH, length))) > EASY_BEND:
			bends.append(marks[i])
	return bends


## What is left of it from there on up to that point, without either end.
func get_points(from: float, to: float) -> PackedVector3Array:
	var between := PackedVector3Array()
	for i in points.size():
		if marks[i] > from + 0.01 and marks[i] < to - 0.01:
			between.append(points[i])
	return between


func _find(along: float) -> int:
	return clampi(marks.bsearch(along, false) - 1, 0, points.size() - 2)

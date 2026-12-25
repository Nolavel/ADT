# =============================================================================
# metro_run.gd — MetroRun: the way trains take along an axis in one direction.
#
# Trains keep to the right of the axis, so the platforms, which stand on it, are
# on their left. A ring has two runs, one each way round, and every train stays
# on its own. A line with two ends has two runs that lead into each other: a
# train stops at the last platform, leaves it backwards and goes over to the
# right-hand side only after that. So the first platform of such a run is on
# the right.
#
# Everything is measured along the axis, in the direction of the run.
# =============================================================================
extends RefCounted
class_name MetroRun

## From the middle of a terminal platform to the end of its track.
const END: float = 42.0
## Going over from one side to the other after a terminal.
const CROSSING: float = 150.0
const CROSSING_LIMIT: float = 17.0
## Bogies are this far from the middle of a car.
const BOGIE: float = 6.2
const PROFILE_STEP: float = 10.0

var axis: MetroAxis
var is_backwards: bool
## From the axis to the middle of the track.
var gauge: float
var top_speed: float
## Where a train goes on from the end. Null on a ring.
var next: MetroRun = null
## { at, station, is_platform_right }, in the order they are passed.
var stops: Array[Dictionary] = []
var trains: Array[MetroTrain] = []

## Fastest one may be every PROFILE_STEP, braking for what comes included.
var _profile := PackedFloat32Array()


func _init(on_axis: MetroAxis, backwards: bool, from_axis: float, speed: float) -> void:
	axis = on_axis
	is_backwards = backwards
	gauge = from_axis
	top_speed = speed


func get_length() -> float:
	return axis.length


func add_stop(along_axis: float, station: MetroStation) -> void:
	var at := axis.length - along_axis if is_backwards else along_axis
	stops.append({
		"at": at, "station": station,
		"is_platform_right": not axis.is_ring and at < END + 1.0,
	})
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])


## A place on the track: -Z is the way the train goes.
func place(at: float) -> Transform3D:
	if not is_backwards:
		return axis.place(at, _aside(at))
	var turned := axis.place(axis.length - at, -_aside(at))
	turned.basis = turned.basis.rotated(Vector3.UP, PI)
	return turned


## A car is carried by two points of the track, which cuts the corners for it.
func place_car(at: float) -> Transform3D:
	var front := place(at + BOGIE).origin
	var rear := place(at - BOGIE).origin
	return Transform3D(
			Basis.looking_at(front - rear, Vector3.UP), (front + rear) * 0.5)


func get_speed_limit(at: float) -> float:
	if _profile.is_empty():
		_work_out_profile()
	var i := clampi(int(at / PROFILE_STEP), 0, _profile.size() - 1)
	return _profile[i]


## From `at` to `to` the way the trains go; round and round on a ring.
func get_distance(at: float, to: float) -> float:
	return fposmod(to - at, axis.length) if axis.is_ring else to - at


## Whether trains go over from one side to the other there.
func is_crossing(along_axis: float) -> bool:
	var at := axis.length - along_axis if is_backwards else along_axis
	return absf(absf(_aside(at)) - gauge) > 0.05


func _aside(at: float) -> float:
	if axis.is_ring:
		return gauge
	return lerpf(-gauge, gauge, smoothstep(0.0, 1.0, (at - END * 2.0) / CROSSING))


func _work_out_profile() -> void:
	var count := ceili(axis.length / PROFILE_STEP)
	_profile.resize(count)
	var allowed := INF
	for i in range(count - 1, -1, -1):
		var at := i * PROFILE_STEP
		var limit := minf(top_speed, axis.get_speed_limit(axis.length - at if is_backwards else at))
		if not axis.is_ring and at > END * 2.0 - PROFILE_STEP and at < END * 2.0 + CROSSING:
			limit = minf(limit, CROSSING_LIMIT)
		if allowed < INF:
			allowed = sqrt(allowed * allowed + 2.0 * MetroTrain.BRAKING * PROFILE_STEP)
		allowed = minf(allowed, limit)
		_profile[i] = allowed

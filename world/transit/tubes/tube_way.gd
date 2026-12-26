# =============================================================================
# tube_way.gd — TubeWay: a piece of a tube for whoever flies through it.
#
# Every metre of it: where that is, which way it goes, what is up there, how fast one is
# and when. Everybody goes by the same table, the player as well as the crowd, so nobody
# ever runs into anybody: whoever got in half a second later stays half a second behind.
# =============================================================================
extends RefCounted
class_name TubeWay

const STEP: float = 1.0
## Metres a second squared: the air pushes, and it brakes a little harder.
const PUSHES: float = 22.0
const BRAKES: float = 26.0
## So steep nobody can say any more what is up, as a part of straight up.
const STEEP: float = 0.97

var length: float
## How long one takes for all of it.
var seconds: float
var points := PackedVector3Array()
var speeds := PackedFloat32Array()
## Seconds since the beginning of it, for every point.
var times := PackedFloat32Array()

var _step: float
var _ahead := PackedVector3Array()
var _up := PackedVector3Array()
## How it bends aside at every point, a part of a turn a metre, to the right above 0.
var _sways := PackedFloat32Array()


func _init(plan: TubePlan, piece: int) -> void:
	var through := plan.pieces[piece]
	var begins := plan.headings[2 * piece]
	var ends := plan.headings[2 * piece + 1]
	var curve := Curve3D.new()
	curve.up_vector_enabled = false
	curve.bake_interval = 0.25
	for i in through.size():
		var back := through[i].distance_to(through[maxi(i - 1, 0)])
		var on := through[i].distance_to(through[mini(i + 1, through.size() - 1)])
		var along := through[maxi(i - 1, 0)].direction_to(through[mini(i + 1, through.size() - 1)])
		if i == 0 or i == through.size() - 1:
			along = begins if i == 0 else ends
		curve.add_point(through[i], -along * back / 3.0, along * on / 3.0)
	length = curve.get_baked_length()
	var count := maxi(roundi(length / STEP), 4)
	_step = length / count
	for i in count + 1:
		points.append(curve.sample_baked(_step * i, true))
	for i in count + 1:
		_ahead.append(points[maxi(i - 1, 0)].direction_to(points[mini(i + 1, count)]))
	_ahead[0] = begins
	_ahead[count] = ends
	_find_up()
	for i in count + 1:
		var bend := (_ahead[mini(i + 1, count)] - _ahead[maxi(i - 1, 0)]) / (_step * (mini(i + 1, count) - maxi(i - 1, 0)))
		speeds.append(TubePlan.get_speed(bend.length()))
		_sways.append(bend.dot(_ahead[i].cross(_up[i])))
	if plan.ways_in.has(piece):
		for i in count + 1:
			speeds[i] = minf(speeds[i], TubePlan.SPEED_UP_THERE)
		speeds[0] = TubePlan.FIRST_SPEED
	elif plan.ways_out.has(piece):
		speeds[count] = TubePlan.LAST_SPEED
	speeds[0] = minf(speeds[0], plan.paces[piece].x)
	speeds[count] = minf(speeds[count], plan.paces[piece].y)
	keep_pace()


## Where it goes straight up it is up what was up before, turned over as far as the tube.
func _find_up() -> void:
	_up.resize(_ahead.size())
	var known := PackedInt32Array()
	for i in _ahead.size():
		if absf(_ahead[i].y) < STEEP:
			_up[i] = (Vector3.UP - _ahead[i] * _ahead[i].y).normalized()
			known.append(i)
	assert(not known.is_empty())
	for i in range(known[0] - 1, -1, -1):
		_up[i] = (_up[i + 1] - _ahead[i] * _up[i + 1].dot(_ahead[i])).normalized()
	for i in range(known[0] + 1, _ahead.size()):
		if absf(_ahead[i].y) >= STEEP:
			_up[i] = (_up[i - 1] - _ahead[i] * _up[i - 1].dot(_ahead[i])).normalized()


## Nobody is faster than the push or the brakes allow. TubePlan calls it again when the
## speed at either end of it has become less.
func keep_pace() -> void:
	for i in range(1, speeds.size()):
		speeds[i] = minf(speeds[i], sqrt(speeds[i - 1] * speeds[i - 1] + 2.0 * PUSHES * _step))
	for i in range(speeds.size() - 2, -1, -1):
		speeds[i] = minf(speeds[i], sqrt(speeds[i + 1] * speeds[i + 1] + 2.0 * BRAKES * _step))
	times.resize(speeds.size())
	seconds = 0.0
	for i in range(1, speeds.size()):
		seconds += _step * 2.0 / (speeds[i - 1] + speeds[i])
		times[i] = seconds


## How far one is after so many seconds, metres.
func get_at(after: float) -> float:
	if after <= 0.0:
		return 0.0
	if after >= seconds:
		return length
	var i := clampi(times.bsearch(after) - 1, 0, times.size() - 2)
	return _step * (i + (after - times[i]) / (times[i + 1] - times[i]))


## When one is there.
func get_time(at: float) -> float:
	var i := _find(at)
	return lerpf(times[i], times[i + 1], at / _step - i)


func get_speed(at: float) -> float:
	var i := _find(at)
	return lerpf(speeds[i], speeds[i + 1], at / _step - i)


func get_sway(at: float) -> float:
	var i := _find(at)
	return lerpf(_sways[i], _sways[i + 1], at / _step - i)


func get_point(at: float) -> Vector3:
	var i := _find(at)
	return points[i].lerp(points[i + 1], at / _step - i)


## The middle of the tube there: -Z is ahead and +Y is up.
func get_place(at: float) -> Transform3D:
	var i := _find(at)
	var part := at / _step - i
	var ahead := _ahead[i].lerp(_ahead[i + 1], part).normalized()
	var right := ahead.cross(_up[i].lerp(_up[i + 1], part)).normalized()
	return Transform3D(Basis(right, right.cross(ahead), -ahead), points[i].lerp(points[i + 1], part))


func _find(at: float) -> int:
	return clampi(int(at / _step), 0, points.size() - 2)

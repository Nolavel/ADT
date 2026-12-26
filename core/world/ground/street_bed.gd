# =============================================================================
# street_bed.gd — StreetBed: the shape of a paved street in the ground.
#
# Level across and evenly sloped along, with a kerb and a ditch on either side. Where the
# hill stands higher a wall holds it back, where it falls away the street stands on masonry.
# The terrain is far too coarse for that, seven metres from corner to corner: it is cut out
# along the street (GroundOpenings), and StreetBuilder fills the gap with what this says.
#
# Outside of the lip of the ditch nothing changes, so whatever stands beside a path stays where
# it was planned. GroundHeight asks here first, so whoever walks is put on the street and
# not on the hill that was there.
#
# Across, from the middle (`half` is half the width of the way): slabs up to the kerb, the kerb,
# the ditch, its lip, the hill.
# =============================================================================
extends RefCounted
class_name StreetBed

const STEP: float = 2.5
const KERB: float = 0.45
const KERB_HIGH: float = 0.08
const DITCH: float = 0.66
## Not deeper than somebody can step out of (StepClimber.MAX_STEP).
const DEEP: float = 0.42
const LIP: float = 0.44
const BLEND: float = 0.16
const CROWN: float = 0.05
## Steeper than this it does not get along, metres up for each ahead.
const STEEPEST: float = 0.23
const CELL: float = 10.0

## Of all paved ways, once the ground has been cut for everything else (GroundGrading).
static var all: Array[StreetBed] = []

var way: WayLine
var half: float
## From the middle to where the hill begins.
var reach: float
## Every STEP metres: a place on the way, level across, -Z along it, its height that of the street.
var places: Array[Transform3D] = []
var along: PackedFloat32Array = PackedFloat32Array()
## How high the hill stands at the left and the right end of a section.
var left: PackedFloat32Array = PackedFloat32Array()
var right: PackedFloat32Array = PackedFloat32Array()
## Where the ditch is covered, for whoever goes that way: { from, to, side, is_block }, metres along.
var covers: Array[Dictionary] = []

var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


func _init(of_way: WayLine, ground: GroundHeight) -> void:
	way = of_way
	half = way.half_width
	reach = half + DITCH + LIP + BLEND
	_lay_out(ground)
	_find_covers()


## Lays out the beds of all paved ways, those round the caldera first: the others begin on them.
static func lay_out_all(ground: GroundHeight) -> void:
	all.clear()
	for is_ring: bool in [true, false]:
		for of_way in WayMap.WAYS:
			if of_way.is_paved and of_way.is_ring == is_ring:
				var bed := StreetBed.new(of_way, ground)
				if bed.places.size() > 1:
					all.append(bed)


## The height of the street at a point of the map, NAN beside it.
static func find_height(point: Vector2) -> float:
	for bed in all:
		var height := bed.get_height(point)
		if not is_nan(height):
			return height
	return NAN


func get_height(point: Vector2) -> float:
	var at := find(point)
	if is_nan(at.y) or absf(at.y) > reach:
		return NAN
	var i := int(at.x)
	var part := at.x - i
	var level := lerpf(places[i].origin.y, places[i + 1].origin.y, part)
	var aside := absf(at.y)
	if aside < half - KERB:
		return level + CROWN * (1.0 - aside / (half - KERB))
	if aside < half:
		return level + KERB_HIGH
	var hill := lerpf(_get_hill(i, at.y), _get_hill(i + 1, at.y), part)
	## Nobody goes along in the ditch: one steps over it.
	return lerpf(level + KERB_HIGH, get_lip(level, hill), minf((aside - half) / DITCH, 1.0)) if aside < half + DITCH + LIP else hill


## Which section a point lies on, as a number with the part of it behind the point, and how far to
## the right of the middle. y is NAN where the street does not go.
func find(point: Vector2) -> Vector2:
	var best := Vector2(0.0, NAN)
	for i in _cells.get(Vector2i(floori(point.x / CELL), floori(point.y / CELL)), PackedInt32Array()):
		var place := places[i]
		var next := places[i + 1]
		var from := point - Vector2(place.origin.x, place.origin.z)
		var ahead := Vector2(next.origin.x - place.origin.x, next.origin.z - place.origin.z)
		var part := from.dot(ahead) / ahead.length_squared()
		if part < -0.12 or part > 1.12:
			continue
		var side := Vector2(-ahead.y, ahead.x).normalized()
		var aside := from.dot(side)
		if absf(aside) < reach + 0.4 and (is_nan(best.y) or absf(aside) < absf(best.y)):
			best = Vector2(i + clampf(part, 0.0, 0.999), aside)
	return best


## The upper edge of the ditch on the side of the hill.
static func get_lip(level: float, hill: float) -> float:
	return maxf(hill + 0.07, level + 0.02)


## Four corners of the gap in the terrain between a section and the next, seen from above.
func get_gap(i: int) -> PackedVector2Array:
	var a := places[i] * Vector3(-reach, 0.0, 0.0)
	var b := places[i] * Vector3(reach, 0.0, 0.0)
	var c := places[i + 1] * Vector3(reach, 0.0, 0.0)
	var d := places[i + 1] * Vector3(-reach, 0.0, 0.0)
	return PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z)])


## Sections that may reach into a part of the map.
func get_near(low: Vector2, high: Vector2) -> Array:
	var found: Dictionary[int, bool] = {}
	for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
		for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
			for i in _cells.get(Vector2i(x, y), PackedInt32Array()):
				found[i] = true
	return found.keys()


func is_covered(at: float, side: float) -> bool:
	for cover in covers:
		if cover["side"] == side and _is_between(at, cover["from"], cover["to"]):
			return true
	return false


func _is_between(at: float, from: float, to: float) -> bool:
	if not way.is_ring:
		return at > from and at < to
	var long := way.get_length()
	return fposmod(at - from, long) < to - from


func _get_hill(i: int, aside: float) -> float:
	return left[i] if aside < 0.0 else right[i]


# -- Laying it out --------------------------------------------------------

func _lay_out(ground: GroundHeight) -> void:
	var long := way.get_length()
	var count := roundi(long / STEP)
	var levels := PackedFloat32Array()
	var kept: Array[Transform3D] = []
	for i in count + 1:
		var at := long * i / count
		var place := way.place(at)
		var ahead := way.get_direction(at)
		place.basis = Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z), Vector3.UP)
		## Where a quarter has its floors, and on a street that was there first, there is no bed.
		if WayMap.get_room_to_quarters(place.origin) < 1.0 or not is_nan(find_height(Vector2(place.origin.x, place.origin.z))):
			if not kept.is_empty():
				break
			continue
		var sum := 0.0
		for aside: float in [-0.66, 0.0, 0.66]:
			var point := place * Vector3(aside * half, 0.0, 0.0)
			sum += ground.at(Vector2(point.x, point.z)) / 3.0
		levels.append(sum)
		along.append(at)
		kept.append(place)
	if kept.size() < 3:
		return
	levels = _smooth(levels)
	for i in kept.size():
		var place := kept[i]
		place.origin.y = levels[i]
		places.append(place)
		var a := place * Vector3(-reach, 0.0, 0.0)
		var b := place * Vector3(reach, 0.0, 0.0)
		left.append(ground.get_surface(Vector2(a.x, a.z)))
		right.append(ground.get_surface(Vector2(b.x, b.z)))
	for i in places.size() - 1:
		var gap := get_gap(i)
		var low := gap[0].min(gap[1]).min(gap[2]).min(gap[3])
		var high := gap[0].max(gap[1]).max(gap[2]).max(gap[3])
		for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
			for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
				var cell := Vector2i(x, y)
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
				_cells[cell].append(i)


## Bumps go, and what is too steep is spread out. A street that begins or ends somewhere keeps to
## the height it has there.
func _smooth(levels: PackedFloat32Array) -> PackedFloat32Array:
	const WIDE: float = 3.4
	const REACH: int = 10
	var count := levels.size()
	## The last place of a ring is its first.
	var around := count - 1 if way.is_ring else count
	var result := PackedFloat32Array()
	for i in count:
		var sum := 0.0
		var weights := 0.0
		for k in range(-REACH, REACH + 1):
			if not way.is_ring and (i + k < 0 or i + k >= count):
				continue
			var weight := exp(-k * k / (2.0 * WIDE * WIDE))
			sum += levels[posmod(i + k, around)] * weight
			weights += weight
		result.append(sum / weights)
	if not way.is_ring:
		for i in count:
			result[i] = lerpf(levels[0], result[i], minf(i / 5.0, 1.0))
			result[-1 - i] = lerpf(levels[-1], result[-1 - i], minf(i / 5.0, 1.0))
	for turn in 220:
		var is_done := true
		for i in around if way.is_ring else around - 1:
			var next := posmod(i + 1, around)
			var over := absf(result[next] - result[i]) - STEEPEST * STEP
			if over > 0.004:
				var move := signf(result[next] - result[i]) * over * 0.5
				result[i] += move
				result[next] -= move
				is_done = false
		if is_done:
			break
	if way.is_ring:
		result[-1] = result[0]
	return result


## Whoever leaves the street on foot goes over the ditch: to a dock, a counter, a door, a flight
## of steps, another way. And a lamp stands on a block in it.
func _find_covers() -> void:
	if places.is_empty():
		return
	for airway in WayMap.AIRWAYS:
		for i in airway.dock_at.size():
			var berth := airway.place_berth(i)
			_cover(berth * Vector3(4.0, 0.0, 0.0), 6.4, 16.0)
	var plates := WayMap.levels[0]
	for stall in plates.stalls:
		_cover(stall.origin, 5.6, 9.0)
	for door in plates.doors:
		_cover(door.origin, 2.6, 60.0)
	for quarter in WayMap.quarters:
		for plate in quarter.places.size():
			if quarter.ends_on_the_ground(plate):
				var size := quarter.sizes[plate]
				_cover(quarter.places[plate] * Vector3(0.0, 0.0, -size.y * 0.5), size.x + 0.8, 9.0)
	for other in WayMap.WAYS:
		if other == way or other.is_ring:
			continue
		for end: float in [0.0, other.get_length()]:
			var at := other.get_point(end)
			if other.kind != WayLine.Kind.DECK and find_from(at) < 7.0:
				## Where it leaves, not where it begins.
				_cover(other.get_point(7.0 if end == 0.0 else end - 7.0), other.half_width * 2.0 + 2.4, 14.0)
	for lamp in WaySystem.get_lamp_places(way):
		var at := way.find(lamp.origin)
		var side := signf((way.place(at).affine_inverse() * lamp.origin).x)
		if not is_covered(at, side):
			covers.append({"from": at - 0.42, "to": at + 0.42, "side": side, "is_block": true})


## Metres from the middle of the way, seen from above.
func find_from(point: Vector3) -> float:
	var on_way := way.get_point(way.find(point))
	return Vector2(on_way.x - point.x, on_way.z - point.z).length()


func _cover(point: Vector3, wide: float, farthest: float) -> void:
	var at := way.find(point)
	var place := way.place(at)
	var inside := place.affine_inverse() * point
	if absf(inside.x) > farthest or absf(inside.z) > 3.0 or absf(inside.y) > 40.0:
		return
	covers.append({"from": at - wide * 0.5, "to": at + wide * 0.5, "side": signf(inside.x), "is_block": false})

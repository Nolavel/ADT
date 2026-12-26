# =============================================================================
# street_bed.gd — StreetBed: the shape of a paved street in the ground.
#
# Level across and evenly sloped along, with a kerb and a ditch on either side. Where the
# hill stands higher a wall holds it back, where it falls away the street stands on masonry.
# The terrain is far too coarse for that, seven metres from corner to corner: it is cut out
# along the street (GroundOpenings), and StreetBuilder fills the gap with what this says.
#
# Outside of the lip of the ditch nothing changes, so whatever stands beside a street stays where
# it was planned. GroundHeight asks here first, so whoever walks is put on the street and
# not on the hill that was there.
#
# Across, from the middle (`half` is half the width of the way): slabs up to the kerb, the kerb,
# the ditch, its lip, the hill. How high the street lies the way itself says: settle() works that
# out for the planners.
#
# One leaves it over a Crossing: a slab over the ditch and steps up or down to the hill, wherever
# something lies beside the street, and now and then where nothing does.
# =============================================================================
extends RefCounted
class_name StreetBed

const STEP: float = 2.5
const KERB: float = 0.45
const KERB_HIGH: float = 0.08
## Narrower than a body: nobody falls in.
const DITCH: float = 0.66
const DEEP: float = 0.38
const LIP: float = 0.44
const BLEND: float = 0.16
const CROWN: float = 0.05
## The lip that much over the kerb or under it: one simply steps over the ditch.
const STEPS_OVER: float = 0.34
## Falls the hill away by more, there is a railing.
const LEAST_DROP: float = 0.8
const CELL: float = 10.0
## Metres along the street from one way off it to the next, on either side, at the most.
const APART: float = 64.0
## Half the length of a street a bus takes that stands beside it at a dock.
const BESIDE_A_BUS: float = 8.0

## Of all paved ways, once the ground has been cut for everything else (GroundGrading).
static var all: Array[StreetBed] = []

var way: WayLine
var half: float
## From the middle to where the hill begins.
var reach: float
## Every STEP metres: a place on the way, level across, -Z along it.
var places: Array[Transform3D] = []
var along: PackedFloat32Array = PackedFloat32Array()
## How high the hill stands at the left and the right end of a section.
var left: PackedFloat32Array = PackedFloat32Array()
var right: PackedFloat32Array = PackedFloat32Array()
var crossings: Array[Crossing] = []
## What is cut out of the terrain, convex and seen from above: between every section and the next,
## then where the crossings go into the hill.
var gaps: Array[PackedVector2Array] = []

## Where a bus stands beside it: metres along, and on which side.
var _berths: Array[Vector2] = []
var _sections_in: Dictionary[Vector2i, PackedInt32Array] = {}
var _gaps_in: Dictionary[Vector2i, PackedInt32Array] = {}
var _crossings_in: Dictionary[Vector2i, Array] = {}


## Where one leaves the street.
class Crossing extends RefCounted:
	const CHEEK: float = 0.24
	## Metres up for each ahead.
	const STEEPNESS: float = 0.7
	const LONGEST: float = 7.0

	## On the middle of the street, as high as the kerb: +X out to its side, level.
	var at: Transform3D
	var along: float
	var side: float
	## Of what one walks on. Beside it stand its cheeks.
	var half_wide: float
	## From the middle of the street to the end of the slab, and to where the steps end.
	var deep: float
	var end: float
	## How much higher than the slab that is.
	var rise: float = 0.0
	## Something stands on it, and it leads nowhere.
	var is_bay: bool = false
	## Another way or a flight of steps begins on it.
	var goes_on: bool = false
	## And that has a bed of its own.
	var is_street: bool = false
	## The steps end on the floor of a quarter and not on the hill.
	var meets_a_floor: bool = false
	var into: Transform3D

	func get_height(out: float) -> float:
		return at.origin.y if out <= deep else at.origin.y + rise * minf((out - deep) / (end - deep), 1.0)

	func get_hill(ground: GroundHeight, out: float, aside: float = 0.0) -> float:
		var point := at * Vector3(out, 0.0, aside)
		return ground.get_surface(Vector2(point.x, point.z))

	## From the slabs of the street over it, for whoever leaves.
	func get_way_out() -> PackedVector3Array:
		return PackedVector3Array([at * Vector3(deep - 1.7, 0.0, 0.0), at * Vector3(deep, 0.0, 0.0), at * Vector3(end + 0.3, rise, 0.0)])

	## Where the steps meet the hill, or the floor of a quarter that lies there. False when it is too
	## steep for any.
	func lead_out(ground: GroundHeight) -> bool:
		const BESIDE: float = 1.8
		var way_there := signf(get_hill(ground, deep) - at.origin.y)
		var on_hill := NAN
		for i in range(1, int(LONGEST * 10.0)):
			var out := deep + i * 0.1
			var floor_there := WayMap.get_floor(at * Vector3(out, 0.8, 0.0))
			if not is_nan(floor_there) and absf(floor_there - at.origin.y) <= i * 0.1 * STEEPNESS * 1.1:
				end = out
				rise = floor_there - at.origin.y
				meets_a_floor = true
				return true
			if is_nan(on_hill) and (get_hill(ground, out) - at.origin.y) * way_there <= i * 0.1 * STEEPNESS:
				on_hill = out
			if not is_nan(on_hill) and out > on_hill + BESIDE:
				break
		if is_nan(on_hill):
			return false
		end = on_hill
		rise = get_hill(ground, end) - at.origin.y
		return true


func _init(of_way: WayLine, ground: GroundHeight, with_crossings: bool = true) -> void:
	way = of_way
	half = way.half_width
	reach = half + DITCH + LIP + BLEND
	_lay_out(ground)
	if places.size() > 1 and with_crossings:
		_find_berths()
		_find_crossings(ground)


## The beds of all paved ways, those round the caldera first: the others begin on them. Planners ask
## without the crossings: what lies beside the street is what they are about to say.
static func lay_out_all(ground: GroundHeight, ways: Array[WayLine] = WayMap.WAYS, with_crossings: bool = true) -> void:
	all.clear()
	for is_ring: bool in [true, false]:
		for of_way in ways:
			if of_way.is_paved and of_way.is_ring == is_ring:
				var bed := StreetBed.new(of_way, ground, with_crossings)
				if bed.places.size() > 1:
					all.append(bed)


## For planners: gives the points of a way the height of a street there. Bumps go, and what is too
## steep is spread out. A way that begins or ends somewhere keeps the height it has there.
static func settle(of_way: WayLine, ground: GroundHeight) -> void:
	const WIDE: float = 1.5
	const REACH: int = 5
	const STEEPEST: float = 0.2
	var points := of_way.points
	var count := points.size()
	var levels := PackedFloat32Array()
	for i in count:
		var next := points[posmod(i + 1, count) if of_way.is_ring else mini(i + 1, count - 1)]
		var before := points[posmod(i - 1, count) if of_way.is_ring else maxi(i - 1, 0)]
		var aside := Vector2(before.z - next.z, next.x - before.x).normalized() * of_way.half_width * 0.66
		var here := Vector2(points[i].x, points[i].z)
		levels.append((ground.get_surface(here - aside) + ground.get_surface(here) + ground.get_surface(here + aside)) / 3.0)
	var smooth := PackedFloat32Array()
	for i in count:
		var sum := 0.0
		var weights := 0.0
		for k in range(-REACH, REACH + 1):
			if of_way.is_ring or i + k >= 0 and i + k < count:
				var weight := exp(-k * k / (2.0 * WIDE * WIDE))
				sum += levels[posmod(i + k, count)] * weight
				weights += weight
		smooth.append(sum / weights)
	if not of_way.is_ring:
		smooth[0] = points[0].y
		smooth[-1] = points[-1].y
	for turn in 400:
		var is_done := true
		for i in count if of_way.is_ring else count - 1:
			var next := posmod(i + 1, count)
			var climb := smooth[next] - smooth[i]
			var over := absf(climb) - STEEPEST * Vector2(points[next].x - points[i].x, points[next].z - points[i].z).length()
			if over > 0.004:
				var is_first := not of_way.is_ring and i == 0
				var is_last := not of_way.is_ring and next == count - 1
				smooth[i] += 0.0 if is_first else signf(climb) * over * (1.0 if is_last else 0.5)
				smooth[next] -= 0.0 if is_last else signf(climb) * over * (1.0 if is_first else 0.5)
				is_done = false
		if is_done:
			break
	for i in count:
		points[i].y = smooth[i]
	of_way.points = points


## The height of whatever street lies at a point of the map, NAN beside them all.
static func find_height(point: Vector2) -> float:
	for bed in all:
		var height := bed.get_height(point)
		if not is_nan(height):
			return height
	return NAN


## The way off a street nearest to a point beside it, or null when none is that near.
static func find_crossing(point: Vector3, farthest: float) -> Crossing:
	var best: Crossing = null
	for bed in all:
		for crossing in bed.crossings:
			var foot := crossing.at * Vector3(crossing.end, crossing.rise, 0.0)
			var away := Vector2(foot.x - point.x, foot.z - point.z).length()
			if away < farthest:
				farthest = away
				best = crossing
	return best


func get_height(point: Vector2) -> float:
	for crossing: Crossing in _crossings_in.get(_get_cell(point), []):
		var inside := crossing.into * Vector3(point.x, 0.0, point.y)
		if absf(inside.z) < crossing.half_wide and inside.x > half and inside.x < crossing.end:
			return crossing.get_height(inside.x)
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
	var hill := lerpf(get_hill(i, at.y), get_hill(i + 1, at.y), part)
	## Nobody goes along in the ditch: one steps over it.
	return lerpf(level + KERB_HIGH, get_lip(level, hill), minf((aside - half) / DITCH, 1.0)) if aside < half + DITCH + LIP else hill


## Which section a point lies on, as a number with the part of it behind the point, and how far to
## the right of the middle. y is NAN where the street does not go.
func find(point: Vector2) -> Vector2:
	var best := Vector2(0.0, NAN)
	for i in _sections_in.get(_get_cell(point), PackedInt32Array()):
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


func get_hill(i: int, side: float) -> float:
	return left[i] if side < 0.0 else right[i]


func is_beside_a_bus(at: float, side: float) -> bool:
	return _berths.any(func(berth: Vector2) -> bool: return berth.y == side and absf(get_between(berth.x, at)) < BESIDE_A_BUS)


## Metres from one place along it to another, the short way round.
func get_between(from: float, to: float) -> float:
	if not way.is_ring:
		return to - from
	var long := way.get_length()
	return fposmod(to - from + long * 0.5, long) - long * 0.5


func find_crossing_at(at: float, side: float, margin: float = 0.0) -> Crossing:
	for crossing in crossings:
		if crossing.side == side and absf(get_between(crossing.along, at)) < crossing.half_wide + Crossing.CHEEK + margin:
			return crossing
	return null


## Those that may reach into a part of the map.
func get_gaps_near(low: Vector2, high: Vector2) -> Array:
	var found: Dictionary[int, bool] = {}
	for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
		for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
			for i in _gaps_in.get(Vector2i(x, y), PackedInt32Array()):
				found[i] = true
	return found.keys()


## What one walks on in a part of the map, three points to a triangle, for the navmesh.
func get_floors(area: Rect2) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for i: int in get_gaps_near(area.position, area.end):
		if i >= places.size() - 1:
			continue
		var a := places[i]
		var b := places[i + 1]
		var out := Vector3(half, KERB_HIGH, 0.0)
		_add_floor(faces, b * Vector3(-half, KERB_HIGH, 0.0), b * out, a * out, a * Vector3(-half, KERB_HIGH, 0.0))
		for side: float in [-1.0, 1.0]:
			## Now and then, or people would go along in the ditch.
			if i % 6 > 1 or not (_steps_over(i, side) and _steps_over(i + 1, side)):
				continue
			var near := a * Vector3(side * half, KERB_HIGH, 0.0)
			var far := b * Vector3(side * half, KERB_HIGH, 0.0)
			var near_out := a * Vector3(side * reach, 0.0, 0.0)
			var far_out := b * Vector3(side * reach, 0.0, 0.0)
			near_out.y = get_hill(i, side)
			far_out.y = get_hill(i + 1, side)
			if side > 0.0:
				_add_floor(faces, far, far_out, near_out, near)
			else:
				_add_floor(faces, far_out, far, near, near_out)
	for crossing in crossings:
		if not area.grow(crossing.end + crossing.half_wide).has_point(Vector2(crossing.at.origin.x, crossing.at.origin.z)):
			continue
		for part: Vector2 in [Vector2(half - 0.2, crossing.deep), Vector2(crossing.deep, crossing.end)]:
			if part.y - part.x < 0.05:
				continue
			var from := crossing.get_height(part.x) - crossing.at.origin.y
			var to := crossing.get_height(part.y) - crossing.at.origin.y
			## Clockwise as seen from above, +Z being to the right of +X.
			_add_floor(faces, crossing.at * Vector3(part.y, to, -crossing.half_wide), crossing.at * Vector3(part.y, to, crossing.half_wide),
					crossing.at * Vector3(part.x, from, crossing.half_wide), crossing.at * Vector3(part.x, from, -crossing.half_wide))
	return faces


static func _add_floor(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, a, c, d])


func _steps_over(i: int, side: float) -> bool:
	var level := places[i].origin.y
	return absf(get_lip(level, get_hill(i, side)) - level - KERB_HIGH) < STEPS_OVER and level - get_hill(i, side) < STEPS_OVER


# -- Laying it out --------------------------------------------------------

func _lay_out(ground: GroundHeight) -> void:
	var count := roundi(way.get_length() / STEP)
	for i in count + 1:
		var at := way.get_length() * i / count
		var place := way.place(at)
		var ahead := way.get_direction(at)
		place.basis = Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z), Vector3.UP)
		## Where a quarter has its floors, and on a street that was there first, there is no bed.
		if WayMap.get_room_to_quarters(place.origin) < 0.02 or not is_nan(find_height(Vector2(place.origin.x, place.origin.z))):
			if not places.is_empty():
				break
			continue
		places.append(place)
		along.append(at)
		var a := place * Vector3(-reach, 0.0, 0.0)
		var b := place * Vector3(reach, 0.0, 0.0)
		left.append(ground.get_surface(Vector2(a.x, a.z)))
		right.append(ground.get_surface(Vector2(b.x, b.z)))
	for i in places.size() - 1:
		_add_gap(places[i], places[i + 1], Vector2(-reach, reach))
		for cell in _get_cells(gaps[i]):
			if not _sections_in.has(cell):
				_sections_in[cell] = PackedInt32Array()
			_sections_in[cell].append(i)


## From one place to another, both cut across from the one end to the other.
func _add_gap(near: Transform3D, far: Transform3D, across: Vector2) -> void:
	var gap := PackedVector2Array()
	for corner: Vector3 in [near * Vector3(across.x, 0.0, 0.0), near * Vector3(across.y, 0.0, 0.0),
			far * Vector3(across.y, 0.0, 0.0), far * Vector3(across.x, 0.0, 0.0)]:
		gap.append(Vector2(corner.x, corner.z))
	for cell in _get_cells(gap):
		if not _gaps_in.has(cell):
			_gaps_in[cell] = PackedInt32Array()
		_gaps_in[cell].append(gaps.size())
	gaps.append(gap)


static func _get_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))


static func _get_cells(outline: PackedVector2Array) -> Array[Vector2i]:
	var low := outline[0]
	var high := outline[0]
	for point in outline:
		low = low.min(point)
		high = high.max(point)
	var cells: Array[Vector2i] = []
	for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
		for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
			cells.append(Vector2i(x, y))
	return cells


func _find_berths() -> void:
	for airway in WayMap.AIRWAYS:
		for i in airway.dock_at.size():
			var berth := airway.place_berth(i).origin
			var inside := _look_from(way.find(berth), berth)
			if absf(inside.x) < reach + 6.0 and absf(inside.y) < 12.0:
				_berths.append(Vector2(way.find(berth), signf(inside.x)))


## A point as seen from a place on the street, level.
func _look_from(at: float, point: Vector3) -> Vector3:
	var ahead := way.get_direction(at)
	return Transform3D(Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z), Vector3.UP), way.get_point(at)).affine_inverse() * point


# -- Ways off it ----------------------------------------------------------

## The first who comes has the place: what is built, then who only walks there.
func _find_crossings(ground: GroundHeight) -> void:
	for quarter in WayMap.quarters:
		for plate in quarter.places.size():
			if quarter.ends_on_the_ground(plate):
				var foot := quarter.places[plate] * Vector3(0.0, 0.0, -quarter.sizes[plate].y * 0.5)
				var inside := _look_from(way.find(foot), foot)
				if absf(inside.x) < reach + 4.0 and absf(inside.y) < 3.0:
					_add_crossing(way.find(foot), signf(inside.x), quarter.sizes[plate].x * 0.5 + 0.1,
							maxf(reach, absf(inside.x) + 0.3), ground, true)
	for other in WayMap.WAYS:
		if other != way and other.kind != WayLine.Kind.DECK and not other.is_ring:
			_lead_onto(other, false, ground)
			_lead_onto(other, true, ground)
	for stall in WayMap.levels[0].stalls:
		var inside := _look_from(way.find(stall.origin), stall.origin)
		if absf(inside.x) < reach + 3.0 and absf(inside.y) < 3.0:
			var bay := _add_crossing(way.find(stall.origin), signf(inside.x), 4.5, absf(inside.x) + Stall.BACK + 0.45, ground, true)
			if bay != null:
				bay.is_bay = true
				bay.goes_on = false
	for airway in WayMap.AIRWAYS:
		for i in airway.dock_at.size():
			var approach := (airway.place_berth(i) * Transform3D(Basis.IDENTITY, Vector3(Dock.FROM_BUS, -Dock.STEP, 0.0))) * Dock.APPROACH
			var inside := _look_from(way.find(approach), approach)
			if absf(inside.x) < reach + 8.0 and absf(inside.y) < 8.0:
				_add_nearby(way.find(approach), signf(inside.x), ground)
	for side: float in [-1.0, 1.0]:
		_fill_up(side, ground)
	for crossing in crossings:
		if crossing.end > reach:
			var frame := crossing.at * Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3.ZERO)
			var wide := crossing.half_wide + Crossing.CHEEK
			_add_gap(frame.translated_local(Vector3(0.0, 0.0, -reach + 0.3)), frame.translated_local(Vector3(0.0, 0.0, -crossing.end)), Vector2(-wide, wide))
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for out: float in [0.0, crossing.end]:
			for aside: float in [-crossing.half_wide, crossing.half_wide]:
				var corner := crossing.at * Vector3(out, 0.0, aside)
				low = low.min(Vector2(corner.x, corner.z))
				high = high.max(Vector2(corner.x, corner.z))
		for cell in _get_cells(PackedVector2Array([low, high])):
			if not _crossings_in.has(cell):
				_crossings_in[cell] = []
			_crossings_in[cell].append(crossing)


## Another way begins or ends on the street or right beside it.
func _lead_onto(other: WayLine, by_its_end: bool, ground: GroundHeight) -> void:
	const LONG: float = 14.0
	const FARTHEST: float = 11.0
	for i in int(LONG * 2.0):
		var point := other.get_point(other.get_length() - i * 0.5 if by_its_end else i * 0.5)
		var at := way.find(point)
		var inside := _look_from(at, point)
		if absf(inside.x) > FARTHEST or absf(inside.y) > 4.0:
			return
		if absf(inside.x) > half + 0.4:
			var deep := half + DITCH + 0.24
			if other.is_paved:
				deep = reach + 0.4
			elif other.kind == WayLine.Kind.WALK:
				deep = maxf(reach, absf(inside.x)) + 1.5
			var crossing := _add_crossing(at, signf(inside.x), other.half_width + 0.4, deep, ground, other.is_paved or other.kind == WayLine.Kind.WALK)
			if crossing != null:
				crossing.is_street = other.is_paved
			return


## Where there is room for it, as near as can be.
func _add_nearby(at: float, side: float, ground: GroundHeight) -> void:
	const WIDE: float = 1.5
	for i in 7:
		for turn: float in [1.0, -1.0]:
			if _add_crossing(at + turn * i, side, WIDE, half + DITCH + 0.24, ground, false) != null:
				return


## `goes_on`: whoever asks says where it ends. Null where there is no room for one or the hill is too
## steep.
func _add_crossing(at: float, side: float, half_wide: float, deep: float, ground: GroundHeight, goes_on: bool) -> Crossing:
	for other in crossings:
		if other.side == side and absf(get_between(other.along, at)) < other.half_wide + half_wide + Crossing.CHEEK * 2.0 + 0.3:
			return null
	if not way.is_ring and (at < along[0] + half_wide + 0.5 or at > along[-1] - half_wide - 0.5):
		return null
	var ahead := way.get_direction(at)
	var out := Vector3(-ahead.z, 0.0, ahead.x).normalized() * side
	var crossing := Crossing.new()
	crossing.at = Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), way.get_point(at) + Vector3.UP * KERB_HIGH)
	crossing.into = crossing.at.affine_inverse()
	crossing.along = fposmod(at, way.get_length()) if way.is_ring else at
	crossing.side = side
	crossing.half_wide = half_wide
	crossing.deep = deep
	crossing.end = deep
	crossing.goes_on = goes_on
	if not goes_on and (is_beside_a_bus(at, side) or not crossing.lead_out(ground)):
		return null
	crossings.append(crossing)
	return crossing


## Steps where nothing lies beside the street, so that nobody is shut in between two walls.
func _fill_up(side: float, ground: GroundHeight) -> void:
	const MOST: int = 40
	const LOOK_ROUND: int = 6
	var count := places.size() - 1
	var is_hopeless: Dictionary[int, bool] = {}
	for turn in MOST:
		## How far it is from every section to the next way off.
		var away := PackedFloat32Array()
		away.resize(count)
		for i in count:
			away[i] = 0.0 if is_hopeless.has(i) or _steps_over(i, side) and _steps_over(i + 1, side) \
					or find_crossing_at(along[i], side) != null else 1e6
		for pass_by: int in [1, -1]:
			for k in count * 2:
				var i := posmod(k * pass_by, count)
				var before := posmod(i - pass_by, count)
				if way.is_ring or absi(i - before) == 1:
					away[i] = minf(away[i], away[before] + STEP)
		var worst := 0
		for i in count:
			if away[i] > away[worst]:
				worst = i
		if away[worst] < APART * 0.5:
			return
		## Where the steps are shortest.
		var best := NAN
		var least := INF
		for k in range(-LOOK_ROUND, LOOK_ROUND + 1):
			var i := posmod(worst + k, count) if way.is_ring else clampi(worst + k, 0, count - 1)
			var level := places[i].origin.y
			var cost := absf(get_hill(i, side) - level) + 6.0 * absf(places[i + 1].origin.y - level) / STEP
			if cost < least:
				var crossing := _add_crossing(along[i], side, 1.5, half + DITCH + 0.24, ground, false)
				if crossing != null:
					crossings.erase(crossing)
					least = cost
					best = along[i]
		if is_nan(best):
			for k in range(-LOOK_ROUND, LOOK_ROUND + 1):
				is_hopeless[posmod(worst + k, count)] = true
		else:
			_add_crossing(best, side, 1.5, half + DITCH + 0.24, ground, false)

# =============================================================================
# street_builder.gd — StreetBuilder: what a StreetBed looks like and how solid it is.
#
# Slabs, kerbs, ditches with water in them, the walls that hold the hill back and those the
# street stands on, and the ways off it: slabs and gratings over the ditch, steps, bays for
# the stalls. A strip of the street is a mesh for the stone, one for the water, one for whatever is
# put together of boxes, and two bodies. What the stone looks like is up to
# vfx/shaders/street.gdshader, which is told the metres.
# =============================================================================
extends RefCounted
class_name StreetBuilder

const STONE: Shader = preload("res://vfx/shaders/street.gdshader")
const WATER: Shader = preload("res://vfx/shaders/ditch_water.gdshader")
const STRIP: float = 95.0
const WATER_DEEP: float = 0.08
## A wall leans against the hill, metres back for each up, and no more than that.
const LEAN: float = 0.05
const MOST_LEAN: float = 0.2
const UNDER_THE_GRASS: float = 0.35
const RAILING: float = WayBuilder.RAILING
const RAIL_RANGE: float = 240.0
const RISER: float = 0.18
## Walls higher than this have ribs, and pipes come out of them.
const HIGH_WALL: float = 1.1
const RIB_STEP: float = 5.0

const CONCRETE: Color = Color("4b5358")
const CONCRETE_DARK: Color = Color("363d42")
const TREAD: Color = Color("5b6468")
const STEEL: Color = Color("384856")
const RUST: Color = Color("864a32")
const RUST_DARK: Color = Color("522d20")
const MARK: Color = Color("edac45")

enum Zone { SLAB, KERB, DITCH, WALL, COPING, EARTH, GRATING }

static var _stone: ShaderMaterial = null
static var _water: ShaderMaterial = null

var _bed: StreetBed
var _ground: GroundHeight
var _lamps: Array[Vector2] = []
var _strips: Array[Strip] = []

## A stretch of the street while it is being put together.
class Strip extends RefCounted:
	var from: int
	var to: int
	var stone := SurfaceTool.new()
	var water := SurfaceTool.new()
	## What one walks on, what one runs into, and what keeps one from falling.
	var floors := PackedVector3Array()
	var walls := PackedVector3Array()
	var rails := PackedVector3Array()
	## What one only sees.
	var unfelt := PackedVector3Array()
	var masses := MassBuilder.new()
	var railing := MassBuilder.new()

	func _init(first: int, last: int) -> void:
		from = first
		to = last
		stone.begin(Mesh.PRIMITIVE_TRIANGLES)
		water.begin(Mesh.PRIMITIVE_TRIANGLES)


## The street cut across somewhere: its middle, one metre to the right, and how high the hill stands.
class Cut extends RefCounted:
	var along: float
	var middle: Vector3
	var aside: Vector3
	var left: float
	var right: float

	func get_point(out: float, height: float) -> Vector3:
		return Vector3(middle.x + aside.x * out, height, middle.z + aside.z * out)


func _init(bed: StreetBed, ground: GroundHeight) -> void:
	_bed = bed
	_ground = ground


func build(parent: Node3D) -> void:
	for lamp in WaySystem.get_lamp_places(_bed.way):
		var at := _bed.way.find(lamp.origin)
		_lamps.append(Vector2(at, signf((_bed.way.place(at).affine_inverse() * lamp.origin).x)))
	var sections := _bed.places.size() - 1
	var count := maxi(roundi(sections * StreetBed.STEP / STRIP), 1)
	@warning_ignore("integer_division")
	for i in count:
		_strips.append(Strip.new(sections * i / count, sections * (i + 1) / count))
	WorkerThreadPool.wait_for_group_task_completion(
			WorkerThreadPool.add_group_task(_put_together, count, -1, true, "street"))
	if _stone == null:
		_stone = ShaderMaterial.new()
		_stone.shader = STONE
		_water = ShaderMaterial.new()
		_water.shader = WATER
	for i in count:
		_put_up(parent, i)
	_strips.clear()


## On a thread of its own: nothing here touches the tree.
func _put_together(index: int) -> void:
	var strip := _strips[index]
	var cuts := _get_cuts(strip)
	for i in cuts.size() - 1:
		_add_section(strip, cuts[i], cuts[i + 1])
	for crossing in _bed.crossings:
		if crossing.along >= _bed.along[strip.from] and crossing.along < _bed.along[strip.to]:
			_add_crossing(strip, crossing)
	for lamp in _lamps:
		if lamp.x >= _bed.along[strip.from] and lamp.x < _bed.along[strip.to]:
			_stand_lamp(strip, lamp)
	if not _bed.way.is_ring:
		if strip.from == 0:
			_close_end(strip, cuts[0], false)
		if strip.to == _bed.places.size() - 1:
			_close_end(strip, cuts[-1], true)


func _put_up(parent: Node3D, index: int) -> void:
	var strip := _strips[index]
	_add_mesh(parent, "Stone%d" % index, strip.stone.commit(), _stone).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add_mesh(parent, "Water%d" % index, strip.water.commit(), _water)
	strip.masses.furnish(parent).name = "Masses%d" % index
	var railing := strip.railing.furnish(parent)
	railing.name = "Railing%d" % index
	railing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	railing.visibility_range_end = RAIL_RANGE
	_add_body(parent, "Floor%d" % index, CollisionLayers.FLOOR, strip.floors, false).set_meta(Underfoot.META, Underfoot.STONE)
	_add_body(parent, "Walls%d" % index, CollisionLayers.WALL, strip.walls, false)
	_add_body(parent, "Rails%d" % index, CollisionLayers.WALL, strip.rails, true)


func _add_mesh(parent: Node3D, title: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _add_body(parent: Node3D, title: String, layer: int, faces: PackedVector3Array, from_both_sides: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	parent.add_child(body)
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = from_both_sides
		shape.set_faces(faces)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
	return body


# -- The street itself ----------------------------------------------------

## Where a section begins, and where a way off it does.
func _get_cuts(strip: Strip) -> Array[Cut]:
	var at := PackedFloat32Array()
	for i in range(strip.from, strip.to + 1):
		at.append(_bed.along[i])
	for crossing in _bed.crossings:
		for edge: float in [-1.0, 1.0]:
			var along := crossing.along + edge * (crossing.half_wide + StreetBed.Crossing.CHEEK)
			if _bed.way.is_ring:
				along = fposmod(along, _bed.way.get_length())
			if along > _bed.along[strip.from] + 0.02 and along < _bed.along[strip.to] - 0.02:
				at.append(along)
	at.sort()
	var cuts: Array[Cut] = []
	var i := strip.from
	for along in at:
		if not cuts.is_empty() and along - cuts[-1].along < 0.02:
			continue
		while i < strip.to - 1 and _bed.along[i + 1] <= along:
			i += 1
		var part := clampf((along - _bed.along[i]) / (_bed.along[i + 1] - _bed.along[i]), 0.0, 1.0)
		var cut := Cut.new()
		cut.along = along
		cut.middle = _bed.places[i].origin.lerp(_bed.places[i + 1].origin, part)
		cut.aside = _bed.places[i].basis.x.lerp(_bed.places[i + 1].basis.x, part)
		cut.left = lerpf(_bed.left[i], _bed.left[i + 1], part)
		cut.right = lerpf(_bed.right[i], _bed.right[i + 1], part)
		cuts.append(cut)
	return cuts


func _add_section(strip: Strip, a: Cut, b: Cut) -> void:
	var walk := _bed.half - StreetBed.KERB
	for side: float in [-1.0, 1.0]:
		## Down a little from the ridge in the middle.
		_add_band(strip, strip.floors, Zone.SLAB, side, a, b, Vector2(0.0, a.middle.y + StreetBed.CROWN), Vector2(walk, a.middle.y),
				Vector2(0.0, b.middle.y + StreetBed.CROWN), Vector2(walk, b.middle.y), Vector2(0.0, walk), walk)
		var crossing := _bed.find_crossing_at((a.along + b.along) * 0.5, side)
		var near := _get_outline(a, side, crossing)
		var far := _get_outline(b, side, crossing)
		_add_band(strip, strip.floors, Zone.KERB, side, a, b, near[0], near[1], far[0], far[1], Vector2(-StreetBed.KERB_HIGH, 0.0))
		_add_band(strip, strip.floors, Zone.KERB, side, a, b, near[1], near[2], far[1], far[2], Vector2(0.0, StreetBed.KERB))
		_add_band(strip, strip.floors, Zone.DITCH, side, a, b, near[2], near[3], far[2], far[3], Vector2(StreetBed.DEEP + StreetBed.KERB_HIGH, 0.0))
		_add_band(strip, strip.floors, Zone.DITCH, side, a, b, near[3], near[4], far[3], far[4], Vector2(0.0, 0.0))
		_add_water(strip, side, a, b)
		var tall := near[5].y - near[4].y
		_add_band(strip, strip.walls, Zone.WALL, side, a, b, near[4], near[5], far[4], far[5], Vector2(0.0, tall), tall)
		if crossing != null:
			continue
		_add_band(strip, strip.floors, Zone.COPING, side, a, b, near[5], near[6], far[5], far[6], Vector2(0.0, StreetBed.LIP))
		var drop := near[6].y - near[7].y
		_add_band(strip, strip.walls, Zone.WALL, side, a, b, near[6], near[7], far[6], far[7], Vector2(drop, 0.0), drop)
		_add_band(strip, strip.floors, Zone.EARTH, side, a, b, near[8], near[9], far[8], far[9], Vector2(0.0, StreetBed.BLEND))
		## On under the hill, which is not quite straight from section to section.
		var under := Vector2(0.4, -0.35)
		_add_band(strip, strip.unfelt, Zone.EARTH, side, a, b, near[9], near[9] + under, far[9], far[9] + under, Vector2(0.0, 0.5))
		_dress_wall(strip, side, a, b, near, far)
		_rail_in(strip, side, a, b, near, far)


## From the foot of the kerb out to the hill, metres from the middle and how high.
func _get_outline(cut: Cut, side: float, crossing: StreetBed.Crossing) -> PackedVector2Array:
	var level := cut.middle.y
	var hill := cut.left if side < 0.0 else cut.right
	var lip := StreetBed.get_lip(level, hill)
	var bottom := level - StreetBed.DEEP
	var outside := _bed.half + StreetBed.DITCH
	if crossing != null:
		lip = minf(lip, crossing.at.origin.y - 0.1)
	var top := outside + minf((lip - bottom) * LEAN, MOST_LEAN)
	return PackedVector2Array([
		Vector2(_bed.half - StreetBed.KERB, level), Vector2(_bed.half - StreetBed.KERB, level + StreetBed.KERB_HIGH),
		Vector2(_bed.half, level + StreetBed.KERB_HIGH), Vector2(_bed.half, bottom), Vector2(outside, bottom),
		Vector2(top, lip), Vector2(outside + StreetBed.LIP, lip), Vector2(outside + StreetBed.LIP, hill - UNDER_THE_GRASS),
		Vector2(outside + StreetBed.LIP - 0.05, hill), Vector2(_bed.reach, hill),
	])


## A strip of stone between two cuts, on one side of the street: from the one line to the other,
## as one comes by them going outward. `u` is what the shader is told across it.
func _add_band(strip: Strip, solid: PackedVector3Array, zone: Zone, side: float, a: Cut, b: Cut,
		near_in: Vector2, near_out: Vector2, far_in: Vector2, far_out: Vector2, u: Vector2, more: float = 0.0) -> void:
	var corners: Array[Vector3] = [
		a.get_point(side * near_in.x, near_in.y), a.get_point(side * near_out.x, near_out.y),
		b.get_point(side * far_out.x, far_out.y), b.get_point(side * far_in.x, far_in.y),
	]
	var uvs: Array[Vector2] = [Vector2(u.x, a.along), Vector2(u.y, a.along), Vector2(u.y, b.along), Vector2(u.x, b.along)]
	## Clockwise as seen from its open side.
	var order := PackedInt32Array([0, 3, 2, 0, 2, 1] if side > 0.0 else [0, 2, 3, 0, 1, 2])
	_add_faces(strip, solid, zone, corners, uvs, order, more)


func _add_faces(strip: Strip, solid: PackedVector3Array, zone: Zone, corners: Array[Vector3], uvs: Array[Vector2],
		order: PackedInt32Array, more: float) -> void:
	for i in range(0, order.size(), 3):
		var a := corners[order[i]]
		var b := corners[order[i + 1]]
		var c := corners[order[i + 2]]
		var normal := (c - a).cross(b - a)
		if normal.length_squared() < 1e-8:
			continue
		strip.stone.set_normal(normal.normalized())
		strip.stone.set_uv2(Vector2(zone, more))
		for k in 3:
			strip.stone.set_uv(uvs[order[i + k]])
			strip.stone.add_vertex(corners[order[i + k]])
		solid.append_array([a, b, c])


## Downhill, whichever way that is.
func _add_water(strip: Strip, side: float, a: Cut, b: Cut) -> void:
	var fall := (b.middle.y - a.middle.y) / maxf(b.along - a.along, 0.01)
	strip.water.set_uv2(Vector2(-signf(fall) * clampf(absf(fall) * 8.0, 0.25, 1.0), 0.0))
	strip.water.set_normal(Vector3.UP)
	var down := -StreetBed.DEEP + WATER_DEEP
	var corners: Array[Vector3] = [
		a.get_point(side * _bed.half, a.middle.y + down), a.get_point(side * (_bed.half + StreetBed.DITCH + 0.01), a.middle.y + down),
		b.get_point(side * (_bed.half + StreetBed.DITCH + 0.01), b.middle.y + down), b.get_point(side * _bed.half, b.middle.y + down),
	]
	var uvs: Array[Vector2] = [Vector2(0.0, a.along), Vector2(StreetBed.DITCH, a.along), Vector2(StreetBed.DITCH, b.along), Vector2(0.0, b.along)]
	for i: int in ([0, 3, 2, 0, 2, 1] if side > 0.0 else [0, 2, 3, 0, 1, 2]):
		strip.water.set_uv(uvs[i])
		strip.water.add_vertex(corners[i])


## Where the street begins or ends: the ditches are closed, and what lies higher or lower than the
## ground there has a face.
func _close_end(strip: Strip, cut: Cut, is_last: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var line := _get_outline(cut, side, null)
		var inner := cut.get_point(side * line[2].x, line[2].y)
		var outer := cut.get_point(side * line[4].x, maxf(line[2].y, line[5].y))
		var corners: Array[Vector3] = [
			inner, outer, cut.get_point(side * line[4].x, line[4].y), cut.get_point(side * line[3].x, line[3].y),
		]
		var uvs: Array[Vector2] = [Vector2(0.5, 0.0), Vector2(0.5, StreetBed.DITCH), Vector2(0.0, StreetBed.DITCH), Vector2.ZERO]
		_add_faces(strip, strip.walls, Zone.DITCH, corners, uvs, PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]), 0.0)
	var ahead := cut.aside.cross(Vector3.UP).normalized() * (-0.06 if is_last else 0.06)
	strip.masses.frame = Transform3D(Basis(cut.aside.normalized(), Vector3.UP, cut.aside.normalized().cross(Vector3.UP)), cut.middle + ahead)
	strip.masses.box(Vector3(_bed.half * 2.0, 0.6, 0.2), Vector3(0.0, -0.29, 0.0), CONCRETE_DARK)
	strip.masses.frame = Transform3D.IDENTITY


# -- What stands along it -------------------------------------------------

## Ribs on a high wall, and the pipes the hill drains through.
func _dress_wall(strip: Strip, side: float, a: Cut, b: Cut, near: PackedVector2Array, far: PackedVector2Array) -> void:
	var from := floori(a.along / RIB_STEP)
	if floori(b.along / RIB_STEP) == from:
		return
	var part := ((from + 1) * RIB_STEP - a.along) / (b.along - a.along)
	var level := lerpf(a.middle.y, b.middle.y, part)
	var hill := lerpf(near[8].y, far[8].y, part)
	var out := (a.aside.lerp(b.aside, part) * side).normalized()
	var at := a.middle.lerp(b.middle, part)
	strip.masses.frame = Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), Vector3(at.x, level, at.z))
	var outside := _bed.half + StreetBed.DITCH
	if hill - level > HIGH_WALL:
		var top := hill - level
		strip.masses.prism(PackedVector2Array([
			Vector2(outside - 0.16, -StreetBed.DEEP), Vector2(outside - 0.1, top - 0.22), Vector2(outside + 0.3, top - 0.02), Vector2(outside + 0.3, -StreetBed.DEEP),
		]), -0.24, 0.24, CONCRETE)
		if _bed.find_crossing_at((from + 1.5) * RIB_STEP, side, 0.3) == null:
			_add_pipe(strip, (from + 1.5) * RIB_STEP, side)
	elif level - hill > HIGH_WALL:
		var drop := level - hill
		strip.masses.prism(PackedVector2Array([
			Vector2(outside + StreetBed.LIP - 0.1, -0.14), Vector2(outside + StreetBed.LIP + 0.2, -0.34),
			Vector2(outside + StreetBed.LIP + 0.3 + drop * 0.12, -drop - 0.6), Vector2(outside + StreetBed.LIP - 0.1, -drop - 0.6),
		]), -0.3, 0.3, CONCRETE)
	strip.masses.frame = Transform3D.IDENTITY


## Half a rib farther on: the hill drains into the ditch.
func _add_pipe(strip: Strip, along: float, side: float) -> void:
	var ahead := _bed.way.get_direction(along)
	var out := Vector3(-ahead.z, 0.0, ahead.x).normalized() * side
	## Its axis across the street.
	strip.masses.frame = Transform3D(Basis(Vector3.UP.cross(-out), Vector3.UP, -out),
			_bed.way.get_point(along) + out * (_bed.half + StreetBed.DITCH) + Vector3.UP * 0.3)
	strip.masses.prism(MassBuilder.get_ring(0.075), -0.1, 0.13, RUST_DARK)
	strip.masses.prism(MassBuilder.get_ring(0.105), -0.1, 0.02, RUST_DARK.darkened(0.25))
	strip.masses.prism(MassBuilder.get_ring(0.05), 0.12, 0.134, Color("06080a"))
	strip.masses.frame = Transform3D.IDENTITY


func _rail_in(strip: Strip, side: float, a: Cut, b: Cut, near: PackedVector2Array, far: PackedVector2Array) -> void:
	var at := (a.along + b.along) * 0.5
	var level := (a.middle.y + b.middle.y) * 0.5
	if level - (near[8].y + far[8].y) * 0.5 < StreetBed.LEAST_DROP or _bed.is_beside_a_bus(at, side):
		return
	_add_rail(strip, a.get_point(side * (near[6].x - 0.1), near[6].y), b.get_point(side * (far[6].x - 0.1), far[6].y))


func _add_rail(strip: Strip, from: Vector3, to: Vector3) -> void:
	var long := from.distance_to(to)
	if long < 0.05:
		return
	var up := Vector3.UP * RAILING
	strip.rails.append_array([from, to, to + up, from, to + up, from + up])
	strip.railing.frame = Transform3D(Basis.looking_at(to - from, Vector3.UP), (from + to) * 0.5)
	strip.railing.box(Vector3(0.08, 0.07, long + 0.05), Vector3(0.0, RAILING, 0.0), MARK.darkened(0.12))
	strip.railing.box(Vector3(0.04, 0.04, long), Vector3(0.0, RAILING * 0.66, 0.0), STEEL)
	strip.railing.box(Vector3(0.04, 0.04, long), Vector3(0.0, RAILING * 0.33, 0.0), STEEL)
	strip.railing.frame = Transform3D.IDENTITY
	var posts := maxi(roundi(long / 1.4), 1)
	for i in posts:
		strip.railing.box(Vector3(0.08, RAILING, 0.08), from.lerp(to, float(i) / posts) + up * 0.5, STEEL)


## A block across the ditch, and the post on it.
func _stand_lamp(strip: Strip, lamp: Vector2) -> void:
	var ahead := _bed.way.get_direction(lamp.x)
	var out := Vector3(-ahead.z, 0.0, ahead.x).normalized() * lamp.y
	strip.masses.frame = Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), _bed.way.get_point(lamp.x))
	var high := StreetBed.DEEP + StreetBed.KERB_HIGH
	strip.masses.box(Vector3(StreetBed.DITCH + 0.04, high, 0.8), Vector3(_bed.half + StreetBed.DITCH * 0.5, high * 0.5 - StreetBed.DEEP, 0.0), CONCRETE)
	strip.masses.frame = Transform3D.IDENTITY


# -- Ways off it ----------------------------------------------------------

func _add_crossing(strip: Strip, crossing: StreetBed.Crossing) -> void:
	var is_grating := not crossing.is_bay and not crossing.goes_on
	var wide := crossing.half_wide + StreetBed.Crossing.CHEEK
	var from := _bed.half - 0.02
	_add_flat(strip, crossing, Vector2(from, crossing.deep), Zone.GRATING if is_grating else Zone.KERB)
	## Its edge over the water.
	strip.masses.frame = crossing.at
	var middle := (from + crossing.deep) * 0.5
	strip.masses.box(Vector3(crossing.deep - from, 0.12, crossing.half_wide * 2.0), Vector3(middle, -0.064, 0.0), STEEL if is_grating else CONCRETE)
	var outside := _bed.half + StreetBed.DITCH
	if crossing.deep > outside + 0.05:
		strip.masses.box(Vector3(crossing.deep - outside, 1.0, crossing.half_wide * 2.0), Vector3((outside + crossing.deep) * 0.5, -0.56, 0.0), CONCRETE_DARK)
	if crossing.end > crossing.deep + 0.05:
		_add_steps(strip, crossing)
	_add_cheeks(strip, crossing, minf(crossing.end, _bed.reach) if crossing.is_street else crossing.end)
	if crossing.is_bay:
		_close_bay(strip, crossing, wide)
	strip.masses.frame = Transform3D.IDENTITY


## Level floor from one distance to another.
func _add_flat(strip: Strip, crossing: StreetBed.Crossing, across: Vector2, zone: Zone) -> void:
	var half := crossing.half_wide
	var corners: Array[Vector3] = [
		crossing.at * Vector3(across.x, 0.0, -half), crossing.at * Vector3(across.y, 0.0, -half),
		crossing.at * Vector3(across.y, 0.0, half), crossing.at * Vector3(across.x, 0.0, half),
	]
	var uvs: Array[Vector2] = [Vector2(across.x, -half), Vector2(across.y, -half), Vector2(across.y, half), Vector2(across.x, half)]
	_add_faces(strip, strip.floors, zone, corners, uvs, PackedInt32Array([0, 1, 2, 0, 2, 3]), 0.0)


## Steps to look at, and a ramp through the middle of every tread to walk on.
func _add_steps(strip: Strip, crossing: StreetBed.Crossing) -> void:
	var run := crossing.end - crossing.deep
	var half := crossing.half_wide
	var foot := crossing.at * Vector3(crossing.deep, 0.0, 0.0)
	var head := crossing.at * Vector3(crossing.end, crossing.rise, 0.0)
	var aside := crossing.at.basis.z * half
	strip.floors.append_array([foot - aside, head - aside, head + aside, foot - aside, head + aside, foot + aside])
	var count := maxi(roundi(absf(crossing.rise) / RISER), 1)
	var riser := crossing.rise / count
	var tread := run / count
	for i in count:
		var at := Vector3(crossing.deep + (i + 0.5) * tread, (i + 0.5) * riser, 0.0)
		var thick := absf(riser) + 0.5
		strip.masses.box(Vector3(tread + 0.01, thick, half * 2.0), at + Vector3.DOWN * thick * 0.5, CONCRETE)
		strip.masses.box(Vector3(0.08, 0.03, half * 2.0 - 0.1), at + Vector3(-signf(riser) * (tread * 0.5 - 0.045), 0.004, 0.0), TREAD)
	## The last stone, half in the grass.
	if not crossing.meets_a_floor:
		strip.masses.box(Vector3(0.5, 0.8, (half + StreetBed.Crossing.CHEEK) * 2.0), Vector3(crossing.end + 0.2, crossing.rise - 0.385, 0.0), CONCRETE)
	if absf(crossing.rise) < 0.75:
		return
	## Something to hold on to.
	for side: float in [-1.0, 1.0]:
		var over := Vector3(0.0, 0.92, side * (half + StreetBed.Crossing.CHEEK * 0.5))
		var a := crossing.at * (Vector3(crossing.deep + 0.1, 0.0, 0.0) + over)
		var b := crossing.at * (Vector3(crossing.end, crossing.rise, 0.0) + over)
		strip.railing.frame = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5)
		strip.railing.box(Vector3(0.07, 0.06, a.distance_to(b) + 0.2), Vector3.ZERO, RUST)
		strip.railing.frame = Transform3D.IDENTITY
		var posts := maxi(roundi(run / 1.5), 1)
		for i in posts + 1:
			strip.railing.box(Vector3(0.06, 0.95, 0.06), a.lerp(b, float(i) / posts) + Vector3.DOWN * 0.47, RUST_DARK)


## Low walls on both sides, as high as what stands beside them: the wall of the street, then the hill.
func _add_cheeks(strip: Strip, crossing: StreetBed.Crossing, end: float) -> void:
	const PART: float = 0.5
	var from := _bed.half + StreetBed.DITCH
	var count := maxi(ceili((end - from) / PART), 1)
	for side: float in [-1.0, 1.0]:
		var inner := side * crossing.half_wide
		var outer := side * (crossing.half_wide + StreetBed.Crossing.CHEEK)
		var lines: Array[PackedVector3Array] = []
		for i in count + 1:
			var out := lerpf(from, end, float(i) / count)
			var floor_there := crossing.get_height(out)
			var hill := crossing.get_hill(_ground, maxf(out, _bed.reach), outer)
			if out < _bed.reach:
				hill = maxf(hill + 0.07, crossing.at.origin.y - StreetBed.KERB_HIGH + 0.02)
			var top := maxf(hill, floor_there) + 0.1 - crossing.at.origin.y
			var bottom := minf(hill, floor_there) - 0.5 - crossing.at.origin.y
			lines.append(PackedVector3Array([
				crossing.at * Vector3(out, bottom, inner), crossing.at * Vector3(out, top, inner),
				crossing.at * Vector3(out, top, outer), crossing.at * Vector3(out, bottom, outer),
			]))
		_add_wall(strip, lines, side < 0.0, from)


## A wall with its top, from line to line: four points to each, up the one face and down the other.
func _add_wall(strip: Strip, lines: Array[PackedVector3Array], is_turned: bool, from: float) -> void:
	var order := PackedInt32Array([0, 2, 3, 0, 1, 2] if is_turned else [0, 3, 2, 0, 2, 1])
	for i in lines.size() - 1:
		var a := lines[i]
		var b := lines[i + 1]
		var long := Vector2(b[0].x - a[0].x, b[0].z - a[0].z).length()
		for face in 3:
			var corners: Array[Vector3] = [a[face], a[face + 1], b[face + 1], b[face]]
			var tall := a[1].y - a[0].y
			var u := [Vector2(0.0, tall), Vector2(0.0, StreetBed.Crossing.CHEEK), Vector2(tall, 0.0)][face] as Vector2
			var v := from + i * long
			var uvs: Array[Vector2] = [Vector2(u.x, v), Vector2(u.y, v), Vector2(u.y, v + long), Vector2(u.x, v + long)]
			_add_faces(strip, strip.walls, Zone.COPING if face == 1 else Zone.WALL, corners, uvs, order, tall)
	for end: int in [0, lines.size() - 1]:
		var line := lines[end]
		var uvs: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.24), Vector2(0.0, 0.24)]
		_add_faces(strip, strip.walls, Zone.WALL, [line[0], line[1], line[2], line[3]] as Array[Vector3], uvs,
				PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]), 0.0)


## The back of a bay: a wall against the hill, or a railing over the drop.
func _close_bay(strip: Strip, crossing: StreetBed.Crossing, wide: float) -> void:
	const PARTS: int = 8
	const THICK: float = 0.3
	var lines: Array[PackedVector3Array] = []
	var lowest := INF
	for i in PARTS + 1:
		var aside := lerpf(wide, -wide, float(i) / PARTS)
		var hill := crossing.get_hill(_ground, crossing.end, aside)
		var top := maxf(hill, crossing.at.origin.y) + 0.1 - crossing.at.origin.y
		var bottom := minf(hill, crossing.at.origin.y) - 0.5 - crossing.at.origin.y
		lowest = minf(lowest, hill)
		lines.append(PackedVector3Array([
			crossing.at * Vector3(crossing.end - THICK, bottom, aside), crossing.at * Vector3(crossing.end - THICK, top, aside),
			crossing.at * Vector3(crossing.end, top, aside), crossing.at * Vector3(crossing.end, bottom, aside),
		]))
	_add_wall(strip, lines, false, 0.0)
	if crossing.at.origin.y - lowest > StreetBed.LEAST_DROP:
		_add_rail(strip, crossing.at * Vector3(crossing.end - 0.12, 0.08, -wide + 0.1), crossing.at * Vector3(crossing.end - 0.12, 0.08, wide - 0.1))
		for side: float in [-1.0, 1.0]:
			_add_rail(strip, crossing.at * Vector3(_bed.half + StreetBed.DITCH + 0.2, 0.08, side * (wide - 0.12)),
					crossing.at * Vector3(crossing.end - 0.12, 0.08, side * (wide - 0.12)))

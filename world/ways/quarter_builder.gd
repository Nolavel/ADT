# =============================================================================
# quarter_builder.gd — QuarterBuilder: what the floors of a QuarterPlan look like and how
# solid they are.
#
# A yard is a slab on a block of concrete that goes down into the slope, with buttresses
# where it stands high. A flight has steps to look at and a ramp to walk on. A bridge is
# steel, on posts. The whole quarter is a handful of meshes. The houses are up to
# LowerDoggerland, here is only what they stand on.
# =============================================================================
extends RefCounted
class_name QuarterBuilder

const SLAB: float = DoggerlandKits.ROOF_SLAB
const RAILING: float = WayBuilder.RAILING
const RISER: float = 0.172
## Flights narrower than this are of steel and hang on a wall.
const NARROW: float = 2.0
## Buttresses stand that far apart, under edges higher than this.
const BUTTRESS_STEP: float = 6.0
const HIGH_EDGE: float = 1.7
const POST_STEP: float = 1.6
const RAIL_RANGE: float = 260.0
const PROP_STEP: float = 7.0

const CONCRETE: Color = Color("4b5358")
const CONCRETE_DARK: Color = Color("363d42")
const TREAD: Color = Color("5b6468")
const STEEL: Color = Color("384856")
const RUST: Color = Color("864a32")
const RUST_DARK: Color = Color("522d20")
## Worn darker and wetter than the walk down from the lane.
const FLOOR: Color = Color(0.335, 0.35, 0.36)

var _plan: QuarterPlan
var _ground: GroundHeight
var _masses := MassBuilder.new()
var _rails := MassBuilder.new()
var _floors := {}


func _init(plan: QuarterPlan, ground: GroundHeight) -> void:
	_plan = plan
	_ground = ground


func build(parent: Node3D) -> void:
	var floor_body := _make_body("Floors", CollisionLayers.FLOOR)
	floor_body.set_meta(Underfoot.META, Underfoot.STONE)
	var steel_body := _make_body("SteelFloors", CollisionLayers.FLOOR)
	steel_body.set_meta(Underfoot.META, Underfoot.METAL)
	var wet_body := _make_body("Shallows", CollisionLayers.FLOOR)
	wet_body.set_meta(Underfoot.META, Underfoot.WATER)
	var wall_body := _make_body("Plinths", CollisionLayers.WALL)
	wall_body.add_to_group(&"wall")
	for plate in _plan.places.size():
		var is_tilted := _plan.places[plate].basis.y.y < 0.9999
		match -1 if _plan.dressed.has(plate) else _plan.kinds[plate]:
			DeckPlates.Kind.SQUARE:
				_add_floor(plate, SLAB, false)
				_stand_on(_plan.places[plate], _plan.sizes[plate], SLAB, wall_body)
			DeckPlates.Kind.STEPS:
				_add_steps(plate, wall_body)
			DeckPlates.Kind.BRIDGE:
				_add_floor(plate, 0.22, true)
				_add_bridge(plate, is_tilted)
			DeckPlates.Kind.PAD:
				continue
		var is_steel := _plan.kinds[plate] == DeckPlates.Kind.BRIDGE or is_tilted and _plan.sizes[plate].x < NARROW
		var thick := 0.3 if is_tilted or is_steel else SLAB
		var body := wet_body if _plan.kinds[plate] == DeckPlates.Kind.WATER else steel_body if is_steel else floor_body
		DoggerlandKits.add_box(body, _plan.places[plate].translated_local(Vector3.DOWN * thick * 0.5),
				Vector3(_plan.sizes[plate].x, thick, _plan.sizes[plate].y))
	for i in _plan.houses.size():
		_stand_house(i, wall_body)
	for i in _plan.walls.size():
		DoggerlandKits.add_box(wall_body, _plan.walls[i], _plan.wall_sizes[i])
	_add_buttresses()
	parent.add_child(floor_body)
	parent.add_child(steel_body)
	parent.add_child(wet_body)
	parent.add_child(wall_body)
	for is_steel: bool in _floors:
		var instance := MeshInstance3D.new()
		instance.name = "Steel" if is_steel else "Slabs"
		instance.mesh = (_floors[is_steel] as SurfaceTool).commit()
		instance.material_override = _make_material(is_steel)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
	_masses.frame = Transform3D.IDENTITY
	_masses.furnish(parent).name = "Masses"
	_build_rails(parent)


func _make_material(is_steel: bool) -> ShaderMaterial:
	var material := WaySystem.make_material(is_steel)
	material.set_shader_parameter("slab", FLOOR)
	return material


func _make_body(title: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	return body


# -- What one walks on ----------------------------------------------------

## A slab with its measures in the UVs, as way.gdshader wants them.
func _add_floor(plate: int, thick: float, is_steel: bool) -> void:
	if not _floors.has(is_steel):
		_floors[is_steel] = SurfaceTool.new()
		_floors[is_steel].begin(Mesh.PRIMITIVE_TRIANGLES)
	var to := _floors[is_steel] as SurfaceTool
	var place := _plan.places[plate]
	var half := Vector3(_plan.sizes[plate].x * 0.5, thick * 0.5, _plan.sizes[plate].y * 0.5)
	place = place.translated_local(Vector3.DOWN * half.y)
	for face: Vector3 in MassBuilder.FACES:
		var across := Vector3(face.y, face.z, face.x).abs()
		var up := face.cross(across)
		var middle := face * half
		var corners: Array[Vector3] = [
			middle - across * half + up * half, middle + across * half + up * half,
			middle + across * half - up * half, middle - across * half - up * half,
		]
		to.set_normal(place.basis * face)
		to.set_uv2(Vector2(0.0 if face == Vector3.UP else 1.0, 0.0))
		for i: int in [0, 1, 2, 0, 2, 3]:
			var at := corners[i]
			to.set_uv(Vector2(at.x, at.z) if absf(face.y) > 0.5 else Vector2(at.y, at.x + at.z))
			to.add_vertex(place * at)


## Down into the slope, farther than its lowest corner.
func _stand_on(place: Transform3D, size: Vector2, from: float, body: StaticBody3D) -> void:
	var deep := place.origin.y - from - _get_lowest(place, size) + 1.2
	if deep < 0.5:
		return
	var block := Vector3(size.x - 0.16, deep, size.y - 0.16)
	_masses.frame = place
	_masses.box(block, Vector3(0.0, -from - deep * 0.5 + 0.02, 0.0), CONCRETE_DARK)
	DoggerlandKits.add_box(body, place.translated_local(Vector3(0.0, -from - 0.05 - deep * 0.5, 0.0)), block)


func _stand_house(house: int, body: StaticBody3D) -> void:
	var walls := DoggerlandKits.get_kit(_plan.kits[house]).walls
	var all := walls[0]
	for wall in walls:
		if wall.position.y < 0.1:
			all = all.merge(wall)
	var middle := all.get_center()
	_stand_on(_plan.houses[house] * Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.z)),
			Vector2(all.size.x + 0.5, all.size.z + 0.5), 0.03, body)


func _get_lowest(place: Transform3D, size: Vector2) -> float:
	const PARTS: int = 6
	var lowest := INF
	for x in PARTS + 1:
		for z in PARTS + 1:
			var at := place * Vector3(size.x * (float(x) / PARTS - 0.5), 0.0, size.y * (float(z) / PARTS - 0.5))
			lowest = minf(lowest, _ground.at(Vector2(at.x, at.z)))
	return lowest


## Under high edges, where a railing stands.
func _add_buttresses() -> void:
	for i in range(0, _plan.rails.size(), 2):
		var from := _plan.rails[i]
		var to := _plan.rails[i + 1]
		if absf(from.y - to.y) > 0.05 or not _is_edge_of_a_yard(from.lerp(to, 0.5)):
			continue
		var long := from.distance_to(to)
		var out := Vector3.UP.cross(to - from).normalized()
		for k in roundi(long / BUTTRESS_STEP):
			var at := from.lerp(to, (k + 0.5) / roundi(long / BUTTRESS_STEP))
			var drop := at.y - _ground.at(Vector2(at.x + out.x, at.z + out.z))
			if drop < HIGH_EDGE:
				continue
			_masses.frame = Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), at)
			_masses.prism(PackedVector2Array([
				Vector2(-0.1, -0.62), Vector2(0.34, -0.8), Vector2(0.44 + drop * 0.12, -drop - 0.8), Vector2(-0.1, -drop - 0.8),
			]), -0.42, 0.42, CONCRETE)


func _is_edge_of_a_yard(at: Vector3) -> bool:
	for plate in _plan.get_near(at):
		if _plan.kinds[plate] == DeckPlates.Kind.SQUARE and absf(_plan.places[plate].origin.y - at.y) < 0.05 \
				and absf(_plan.get_room_beside(plate, at)) < 0.1:
			return true
	return false


# -- Up and down ----------------------------------------------------------

## The ramp one walks on goes through the middle of every tread.
func _add_steps(plate: int, body: StaticBody3D) -> void:
	var place := _plan.places[plate]
	var width := _plan.sizes[plate].x
	var climb := place.basis.z * _plan.sizes[plate].y
	var foot := place.origin - climb * 0.5
	var run := Vector2(climb.x, climb.z).length()
	var ahead := Vector3(climb.x, 0.0, climb.z).normalized()
	var count := maxi(roundi(climb.y / RISER), 1)
	var riser := climb.y / count
	var tread := run / count
	var is_steel := width < NARROW
	## +X uphill, +Z across.
	_masses.frame = Transform3D(Basis(ahead, Vector3.UP, ahead.cross(Vector3.UP)), foot)
	for i in count:
		var at := Vector3((i + 0.5) * tread, (i + 0.5) * riser, 0.0)
		if is_steel:
			_masses.box(Vector3(tread + 0.03, 0.05, width - 0.12), at + Vector3.DOWN * 0.025, STEEL)
			continue
		_masses.box(Vector3(tread + 0.01, riser + 0.12, width), at + Vector3.DOWN * (riser + 0.12) * 0.5, CONCRETE)
		_masses.box(Vector3(0.09, 0.03, width - 0.1), at + Vector3(-tread * 0.5 + 0.05, 0.004, 0.0), TREAD)
	if is_steel:
		var slope := Basis(Vector3.BACK, atan2(climb.y, run))
		for side: float in [-1.0, 1.0]:
			_masses.box(Vector3(climb.length(), 0.3, 0.07), Vector3(run * 0.5, climb.y * 0.5 - 0.1, side * width * 0.5), RUST_DARK, slope)
		for part: float in [0.3, 0.95]:
			var under := foot + climb * part
			var deep := under.y - _get_floor_under(under) + 0.1
			for side: float in [-1.0, 1.0]:
				_masses.box(Vector3(0.12, deep, 0.12), Vector3(run * part, climb.y * part - deep * 0.5 - 0.1, side * (width * 0.5 - 0.02)), RUST_DARK)
		return
	## Solid down to the ground.
	var deep := foot.y - _get_lowest(place, _plan.sizes[plate]) + 1.0
	_masses.prism(PackedVector2Array([
		Vector2(0.0, -0.14), Vector2(run, climb.y - 0.14), Vector2(run, -deep), Vector2(0.0, -deep),
	]), -width * 0.5 + 0.02, width * 0.5 - 0.02, CONCRETE_DARK)
	var walls := 3
	for i in walls:
		var top := climb.y * i / walls - 0.35
		if top + deep > 0.4:
			DoggerlandKits.add_box(body, _masses.frame * Transform3D(Basis.IDENTITY,
					Vector3(run * (i + 0.5) / walls, (top - deep) * 0.5, 0.0)), Vector3(run / walls, top + deep, width - 0.1))


## Beams along its edges, and posts where it hangs high.
func _add_bridge(plate: int, is_tilted: bool) -> void:
	var place := _plan.places[plate]
	var half := _plan.sizes[plate] * 0.5
	_masses.frame = place
	var beam := RUST_DARK if is_tilted else STEEL
	for side: float in [-1.0, 1.0]:
		_masses.box(Vector3(0.14, 0.42, half.y * 2.0), Vector3(side * half.x, -0.2, 0.0), beam)
	for i in maxi(roundi(half.y * 2.0 / 2.0), 1) + 1:
		var z := lerpf(-half.y + 0.1, half.y - 0.1, float(i) / maxi(roundi(half.y), 1))
		_masses.box(Vector3(half.x * 2.0, 0.2, 0.12), Vector3(0.0, -0.32, z), STEEL)
	if half.y * 2.0 < PROP_STEP:
		return
	var count := roundi(half.y * 2.0 / PROP_STEP)
	for i in range(1, count):
		var z := -half.y + half.y * 2.0 * i / count
		var top := place * Vector3(0.0, -0.4, z)
		var deep := top.y - _get_floor_under(top) + 0.6
		if deep < 1.6:
			continue
		_masses.frame = Transform3D(Basis(place.basis.x, Vector3.UP, place.basis.x.cross(Vector3.UP)), top)
		for side: float in [-1.0, 1.0]:
			_masses.box(Vector3(0.24, deep, 0.24), Vector3(side * (half.x - 0.25), -deep * 0.5, 0.0), RUST_DARK)
			_masses.box(Vector3(0.5, 0.3, 0.5), Vector3(side * (half.x - 0.25), -deep + 0.75, 0.0), CONCRETE)
		_masses.box(Vector3(half.x * 2.0, 0.26, 0.2), Vector3(0.0, -0.12, 0.0), RUST)
		if deep > 2.6:
			var brace := Vector2(half.x * 2.0 - 0.5, deep - 1.4)
			for side: float in [-1.0, 1.0]:
				_masses.box(Vector3(0.1, brace.length(), 0.08), Vector3(0.0, -deep * 0.5, 0.0), RUST_DARK,
						Basis(Vector3.BACK, side * atan2(brace.x, brace.y)))


func _get_floor_under(at: Vector3) -> float:
	var lower := _plan.get_floor(at + Vector3.DOWN * (QuarterPlan.REACH_UP + 0.5))
	var ground := _ground.at(Vector2(at.x, at.z))
	return ground if is_nan(lower) else maxf(ground, lower)


# -- What keeps one from falling ------------------------------------------

func _build_rails(parent: Node3D) -> void:
	var faces := PackedVector3Array()
	for i in range(0, _plan.rails.size(), 2):
		var from := _plan.rails[i]
		var to := _plan.rails[i + 1]
		var up := Vector3.UP * RAILING
		faces.append_array([from, to, to + up, from, to + up, from + up])
		var long := from.distance_to(to)
		_rails.frame = Transform3D(Basis.looking_at(to - from, Vector3.UP), (from + to) * 0.5)
		_rails.box(Vector3(0.08, 0.07, long + 0.06), Vector3(0.0, RAILING, 0.0), RUST)
		_rails.box(Vector3(0.05, 0.05, long), Vector3(0.0, RAILING * 0.55, 0.0), RUST_DARK)
		_rails.frame = Transform3D.IDENTITY
		var count := maxi(roundi(long / POST_STEP), 1)
		for k in count + 1:
			_rails.box(Vector3(0.07, RAILING, 0.07), from.lerp(to, float(k) / count) + up * 0.5, RUST_DARK)
	if not _plan.rails.is_empty():
		var instance := _rails.furnish(parent)
		instance.name = "Rails"
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = RAIL_RANGE
	for i in range(0, _plan.guards.size(), 2):
		var up := Vector3.UP * RAILING
		faces.append_array([_plan.guards[i], _plan.guards[i + 1], _plan.guards[i + 1] + up, _plan.guards[i], _plan.guards[i + 1] + up, _plan.guards[i] + up])
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := _make_body("Railings", CollisionLayers.WALL)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

# =============================================================================
# gallery.gd — Gallery: a run of the great gallery, through the rim of the caldera or along
# the slope outside, and all of it that is not in the models of its bays.
#
# Leaning pillars on one side, light between them, a heavy leaning wall on the other
# (tools/doggerland_kits/build_gallery.py, the picture it goes back to is Stan's). Here is
# what one bumps into, what keeps the sun and the sky out inside of the mountain, the
# daylight that comes down the wells, and the banners under the ridge. The lamps that
# light people in it are lent out by WellLights.
#
# The origin is on the floor in the middle of the walk where it begins, -Z along it. The
# pillars are on the left. QuarterPlan.galleries has the runs.
# =============================================================================
extends Node3D
class_name Gallery

const BAY: float = 9.0
## The leaning faces, across and up: at the foot and at the ridge.
const WALL: Array[Vector2] = [Vector2(7.4, 0.5), Vector2(0.5, 17.3)]
const PILLARS: Array[Vector2] = [Vector2(-8.6, 1.5), Vector2(-0.5, 17.3)]
## Where the pillar of a bay ends and the gap begins, from the middle of the bay.
const GAP_FROM: float = -0.9
## Which way the light of a well falls.
const LIGHT: Vector3 = Vector3(16.0, -13.5, -4.0)
## What it lights of the floor: from here to there across, half as wide along the walk, and
## where that is in the middle.
const LIT_FROM: float = -6.5
const LIT_TO: float = 6.9
const LIT_HALF: float = 2.3
const LIT_AT: float = -0.4

const WELL: Shader = preload("res://vfx/shaders/light_well.gdshader")
const SHAFT: Shader = preload("res://vfx/shaders/light_shaft.gdshader")
const BANNER: Shader = preload("res://vfx/shaders/banner.gdshader")
const SEEN: float = 420.0

var bays: int
var is_open: bool

static var _well: ArrayMesh = null
static var _shaft: ArrayMesh = null
static var _patch: ArrayMesh = null
static var _banner: ArrayMesh = null


func _init(of_bays: int, along_the_slope: bool) -> void:
	bays = of_bays
	is_open = along_the_slope


func _ready() -> void:
	_build_solids()
	if not is_open:
		_keep_the_sky_out()
		_add_copies(_get_well(), 1)
		_add_copies(_get_shaft(), 1)
		_add_copies(_get_patch(), 1)
	_add_copies(_get_banner(), 2)


## Where the light of a bay's well comes from, -Z along it. From the middle of the bay.
static func get_lamp() -> Transform3D:
	var to := Vector3((LIT_FROM + LIT_TO) * 0.5, 0.0, LIT_AT)
	var from := to - LIGHT.normalized() * 17.5
	return Transform3D(Basis.looking_at(to - from, Vector3.UP), from)


## Metres along the walk from the middle of a bay to the middle of what is lit, that far across.
static func get_lit(across: float) -> float:
	return LIT_AT + (across - (LIT_FROM + LIT_TO) * 0.5) * LIGHT.z / LIGHT.x


## The middle of a bay, on the floor.
func get_bay(i: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -(i + 0.5) * BAY))


# -- What one bumps into --------------------------------------------------

func _build_solids() -> void:
	var long := bays * BAY
	## The leaning faces are over one's head: nobody has to walk round them.
	var faces := _make_body("Faces")
	_add_slab(faces, WALL, 1.0, 0.0, long)
	if is_open:
		for i in bays:
			_add_slab(faces, PILLARS, 1.8, (i + 0.5) * BAY - GAP_FROM - (BAY * 0.5 + GAP_FROM), BAY * 0.5 + GAP_FROM)
	else:
		_add_slab(faces, PILLARS, 1.8, 0.0, long)
	var foot := _make_body("Foot")
	foot.add_to_group(&"wall")
	var middle := -long * 0.5
	## Higher than one steps: a seat, not a stair.
	DoggerlandKits.add_box(foot, Transform3D(Basis.IDENTITY, Vector3(7.7, 0.31, middle)), Vector3(2.4, 0.62, long))
	DoggerlandKits.add_box(foot, Transform3D(Basis.IDENTITY, Vector3(-8.1, 0.6, middle)), Vector3(2.4, 1.2, long))
	DoggerlandKits.add_box(foot, Transform3D(Basis.IDENTITY, Vector3(-9.8, 1.35, middle)), Vector3(2.0, 2.7, long))
	for i in bays:
		DoggerlandKits.add_box(foot, get_bay(i).translated_local(Vector3(-7.1, 0.42, 1.75)), Vector3(1.76, 0.84, 4.36))


func _make_body(title: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	add_child(body)
	return body


## Leaning along a line, that thick to the outside.
func _add_slab(body: StaticBody3D, line: Array[Vector2], thick: float, from: float, long: float) -> void:
	var up := (line[1] - line[0]).normalized()
	var out := Vector2(up.y, -up.x) * signf(line[0].x)
	var height := line[0].distance_to(line[1]) + 2.0
	var at := (line[0] + line[1]) * 0.5 + out * thick * 0.5
	var side := Vector3(out.x, out.y, 0.0).cross(Vector3(up.x, up.y, 0.0))
	DoggerlandKits.add_box(body, Transform3D(Basis(Vector3(out.x, out.y, 0.0), Vector3(up.x, up.y, 0.0), side),
			Vector3(at.x, at.y, -from - long * 0.5)), Vector3(thick, height, long))


# -- Inside of the mountain -----------------------------------------------

## The sun would shine through the hill, the sky light the floor, and the engine draw the
## city behind the wall.
func _keep_the_sky_out() -> void:
	const FROM: Vector3 = Vector3(-15.3, -0.6, 0.0)
	const TO: Vector3 = Vector3(9.6, 18.9, 0.0)
	var long := bays * BAY
	var middle := (FROM + TO) * 0.5 + Vector3(0.0, 0.0, -long * 0.5)
	var size := Vector3(TO.x - FROM.x, TO.y - FROM.y, long + 3.0)
	var shell := MeshInstance3D.new()
	shell.name = "Rock"
	var box := BoxMesh.new()
	box.size = size
	shell.mesh = box
	shell.position = middle
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shell)

	var probe := ReflectionProbe.new()
	probe.name = "Dusk"
	probe.position = middle
	probe.size = size + Vector3(2.0, 2.0, 2.0)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color("8f959c")
	probe.ambient_color_energy = 0.46
	probe.intensity = 0.0
	probe.blend_distance = 3.0
	add_child(probe)

	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	for quad: Array in [
		[Vector2(8.4, -0.5), Vector2(1.2, 18.0)], [Vector2(1.2, 18.0), Vector2(-15.0, 16.0)],
		[Vector2(-15.0, 16.0), Vector2(-15.0, -0.5)], [Vector2(-15.0, -0.5), Vector2(8.4, -0.5)],
	]:
		var first := points.size()
		for z: float in [0.0, -long]:
			for at: Vector2 in quad:
				points.append(Vector3(at.x, at.y, z))
		for corner: int in [0, 1, 3, 0, 3, 2]:
			corners.append(first + corner)
	var hides := ArrayOccluder3D.new()
	hides.set_arrays(points, corners)
	var occluder := OccluderInstance3D.new()
	occluder.name = "Hides"
	occluder.occluder = hides
	add_child(occluder)


# -- What is the same in every bay ----------------------------------------

func _add_copies(mesh: Mesh, every: int) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	@warning_ignore("integer_division")
	many.instance_count = (bays + every - 1) / every
	for i in many.instance_count:
		many.set_instance_transform(i, get_bay(i * every))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = SEEN + bays * BAY * 0.5
	add_child(instance)


## The sky at the end of the well, and as much of it on the walls beside that: between two
## pillars one looks at those from most places.
static func _get_well() -> ArrayMesh:
	if _well == null:
		const BACK: float = -14.5
		const NEAR: float = -7.6
		var from := GAP_FROM + 0.08
		var to := BAY * 0.5 - 0.32
		_well = _make_sheet(WELL, [
			[Vector3(BACK, 13.4, from), Vector3(BACK, 13.4, to), Vector3(BACK, 2.4, to), Vector3(BACK, 2.4, from)],
			[Vector3(NEAR, 14.4, from), Vector3(BACK, 13.4, from), Vector3(BACK, 2.4, from), Vector3(NEAR, 2.4, from)],
			[Vector3(BACK, 13.4, to), Vector3(NEAR, 14.4, to), Vector3(NEAR, 2.4, to), Vector3(BACK, 2.4, to)],
			[Vector3(BACK, 13.3, from), Vector3(NEAR, 14.3, from), Vector3(NEAR, 14.3, to), Vector3(BACK, 13.3, to)],
		])
	return _well


## Four sheets along the light, one behind the other as one looks down the gallery.
static func _get_shaft() -> ArrayMesh:
	if _shaft == null:
		const FROM: float = -8.0
		var falls := LIGHT.y / LIGHT.x
		var sheets: Array[Array] = []
		for aside: float in [-1.75, -0.6, 0.6, 1.75]:
			var place := func(across: float, up: float) -> Vector3:
				return Vector3(across, up, get_lit(across) + aside - up * LIGHT.z / LIGHT.y)
			sheets.append([
				place.call(FROM, (FROM - LIT_TO) * falls), place.call(LIT_TO, 0.04), place.call(LIT_FROM, 0.04), place.call(FROM, (FROM - LIT_FROM) * falls + 1.2),
			])
		_shaft = _make_sheet(SHAFT, sheets)
	return _shaft


## The same light on the floor, for bays too far off to have a lamp.
static func _get_patch() -> ArrayMesh:
	if _patch == null:
		var place := func(across: float, aside: float) -> Vector3:
			return Vector3(across, 0.06, get_lit(across) + aside)
		_patch = _make_sheet(SHAFT, [
			[place.call(LIT_FROM, -LIT_HALF), place.call(LIT_TO, -LIT_HALF), place.call(LIT_TO, LIT_HALF), place.call(LIT_FROM, LIT_HALF)],
		])
		(_patch.surface_get_material(0) as ShaderMaterial).set_shader_parameter("on_the_floor", true)
	return _patch


## Hung up at the ridge, and the wind is in it.
static func _get_banner() -> ArrayMesh:
	if _banner == null:
		const PARTS: int = 16
		var cloth := SurfaceTool.new()
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
		for hang: Vector3 in [Vector3(-1.5, 15.6, -2.9), Vector3(1.4, 15.9, 1.2)]:
			var long := 6.4 if hang.x < 0.0 else 4.2
			for i in PARTS:
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var down := (i + corner.y) / PARTS
					cloth.set_uv(Vector2(corner.x, down))
					cloth.set_uv2(Vector2(long, hang.x))
					cloth.set_normal(Vector3.BACK)
					cloth.add_vertex(hang + Vector3((corner.x - 0.5) * 0.95, -down * long, 0.0))
		_banner = cloth.commit()
		var material := ShaderMaterial.new()
		material.shader = BANNER
		_banner.surface_set_material(0, material)
		_banner.custom_aabb = AABB(Vector3(-4.0, 8.0, -5.0), Vector3(8.0, 9.0, 9.0))
	return _banner


## Quads from their upper left corner on, clockwise.
static func _make_sheet(shader: Shader, quads: Array) -> ArrayMesh:
	const CORNERS: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad: Array in quads:
		for i: int in [0, 1, 2, 0, 2, 3]:
			surface.set_uv(CORNERS[i])
			surface.add_vertex(quad[i])
	surface.generate_normals()
	var mesh := surface.commit()
	var material := ShaderMaterial.new()
	material.shader = shader
	mesh.surface_set_material(0, material)
	return mesh

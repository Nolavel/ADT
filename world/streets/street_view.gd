# =============================================================================
# street_view.gd — StreetView: a stretch of street as one sees it (StreetPiece).
#
# Its groups at three levels of detail, steam, and the shafts of light of its floodlights. The
# light of everything that never moves is baked into the corners of the meshes: nothing here is
# lit twice. What moves there is lit by StreetLights, and that is why
# houses and ground have layers of their own.
#
# What one stands on and bumps into is up to QuarterBuilder.
# =============================================================================
extends Node3D
class_name StreetView

const SHADER: Shader = preload("res://vfx/shaders/street_kit.gdshader")
const GRAIN: Texture2D = preload("res://assets/textures/streets/street_grain.png")
const CELLS: Texture2D = preload("res://assets/textures/streets/street_cells.png")
const CONE: Shader = preload("res://vfx/shaders/light_cone.gdshader")

## Group of what only stands in for something else, from afar or in the light of the sun, or is nothing
## but light: whoever asks what is in the way need not look at it.
const STAND_IN: StringName = &"stand_in"
const HOUSES: int = 1 << 2
const GROUND: int = 1 << 3
## Seen up to here from the nearest end of a group, metres, nearest first.
const RANGES: Array[float] = [28.0, 90.0, 1100.0]
## A group whose name begins so is a line of light along a street: from the sea one sees where it runs.
const LINE: String = "line_"
const LINE_RANGE: float = 9000.0
## The coarsest of them throws the shadow of all three, up to there.
const SHADOW_RANGE: float = 180.0
## What is no higher than this throws none that anybody would miss.
const THROWS_A_SHADOW: float = 3.0
## The sun as mirrors bring it down.
const BROUGHT_SUN: Vector3 = Vector3(1.0, 0.70, 0.38)
const STEAM: Color = Color(0.52, 0.56, 0.58)
const WARM_STEAM: Color = Color(1.0, 0.72, 0.46)

var piece: StreetPiece

var _material := ShaderMaterial.new()


func _init(of_piece: StreetPiece) -> void:
	piece = of_piece


func _ready() -> void:
	_material.shader = SHADER
	for entry: Array in [["paints", piece.paints], ["finish", piece.finish], ["warm_top", piece.warm_top], ["cold_top", piece.cold_top],
			["shines", piece.shines], ["grain", GRAIN], ["cells", CELLS]]:
		_material.set_shader_parameter(entry[0], entry[1])
	if piece.is_sunny:
		_material.set_shader_parameter("brought_sun", BROUGHT_SUN)
	for group in piece.groups.size():
		_put_up(group)
	for i in piece.steams.size():
		var size := piece.steam_sizes[i]
		var steam := Steam.new(Vector2(size.x, size.y), 0.6, 0.55, Vector2(46.0, 84.0), WARM_STEAM if size.z > 0.5 else STEAM)
		steam.position = piece.steams[i]
		add_child(steam)
	for i in piece.hums.size():
		add_child(Hum.new(piece.hums[i], piece.hum_places[i], piece.hum_pitches[i]))
	for i in piece.shafts.size():
		_put_up_shaft(piece.shafts[i], piece.shaft_sizes[i])


func _put_up(group: int) -> void:
	var mirrored := _find_shines(piece.meshes[group * 3].get_aabb())
	## The engine measures from the middle of what is seen: with one middle for all three none leaves before the next has come.
	## No margins either: whoever arrives within one, by tube or by loading, would see neither of the two.
	var bounds := piece.meshes[group * 3].get_aabb().merge(piece.meshes[group * 3 + 1].get_aabb()) if piece.meshes[group * 3 + 1].get_surface_count() > 0 \
			else piece.meshes[group * 3].get_aabb()
	var reach := bounds.size.length() * 0.5
	for detail in 3:
		var mesh := piece.meshes[group * 3 + detail]
		if mesh.get_surface_count() == 0:
			continue
		var part := _show("%s_%d" % [piece.groups[group], detail], mesh, GROUND if piece.lit.has(group) else HOUSES)
		part.custom_aabb = bounds
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_instance_shader_parameter("mirrored", mirrored[0])
		part.set_instance_shader_parameter("mirrored_too", mirrored[1])
		if detail > 0:
			part.visibility_range_begin = RANGES[detail - 1] + reach
			part.add_to_group(STAND_IN)
		part.visibility_range_end = (LINE_RANGE if detail == 2 and piece.groups[group].begins_with(LINE) else RANGES[detail]) + reach
		if detail == 2 and mesh.get_aabb().size.y > THROWS_A_SHADOW:
			var shade := _show("%s_shade" % piece.groups[group], mesh, HOUSES)
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_end = SHADOW_RANGE + reach
			shade.add_to_group(STAND_IN)


func _show(title: String, mesh: Mesh, on: int) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = _material
	part.layers = on
	add_child(part)
	return part


## What it lights of the dust in the air: -Z along it, (how long, how wide at the lamp, at its foot).
func _put_up_shaft(place: Transform3D, size: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.height = size.x
	cone.top_radius = size.y
	cone.bottom_radius = size.z
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 32
	cone.rings = 1
	var material := ShaderMaterial.new()
	material.shader = CONE
	material.set_shader_parameter("long", size.x)
	material.set_shader_parameter("is_sunny", piece.is_sunny)
	cone.material = material
	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	shaft.mesh = cone
	## A cylinder stands along Y, its top at the lamp.
	shaft.transform = place * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -size.x * 0.5))
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.visibility_range_end = 260.0
	shaft.add_to_group(STAND_IN)
	add_child(shaft)


## The eight lit rectangles that count for most on the stones of a group: bright, large and near ones, by number, -1 for none.
func _find_shines(bounds: AABB) -> Array[Vector4i]:
	const STEPS: int = 4
	const CLOSEST: float = 3.0
	var found: Array[Vector2] = []
	for i in range(0, piece.shines.size(), 4):
		var middle := _get_vector(i)
		var along := _get_vector(i + 1)
		var up := _get_vector(i + 2)
		var away := INF
		for step in STEPS + 1:
			var point := middle + along / along.length_squared() * (step * 2.0 / STEPS - 1.0)
			away = minf(away, point.distance_to(point.clamp(bounds.position, bounds.end)))
		var light := _get_vector(i + 3)
		found.append(Vector2(light.dot(Vector3(0.3, 0.6, 0.1)) / (along.length() * up.length() * pow(away + CLOSEST, 2.0)), i / 4.0))
	found.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
	var most := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1])
	for i in mini(most.size(), found.size()):
		most[i] = roundi(found[i].y)
	return [Vector4i(most[0], most[1], most[2], most[3]), Vector4i(most[4], most[5], most[6], most[7])]


func _get_vector(entry: int) -> Vector3:
	var four := piece.shines[entry]
	return Vector3(four.x, four.y, four.z)

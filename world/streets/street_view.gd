# =============================================================================
# street_view.gd — StreetView: a stretch of street as one sees it (StreetPiece).
#
# Its groups at three levels of detail, steam, the shafts of light of its floodlights, and what
# wet stone mirrors. The light of everything that never moves is baked into the corners of the
# meshes: nothing here is lit twice. What moves there is lit by StreetLights, and that is why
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
const PANEL: Shader = preload("res://vfx/shaders/mirrored_panel.gdshader")

## Group of what only stands in for something else, from afar or in the light of the sun, or is nothing
## but light: whoever asks what is in the way need not look at it.
const STAND_IN: StringName = &"stand_in"
const HOUSES: int = 1 << 2
const GROUND: int = 1 << 3
## Seen up to here from the nearest end of a group, metres, nearest first.
const RANGES: Array[float] = [34.0, 105.0, 1100.0]
## The coarsest of them throws the shadow of all three, up to there.
const SHADOW_RANGE: float = 220.0
## The mirrors look anew when the city has got that much brighter or darker.
const STALE: float = 0.14
const MIRROR_RANGE: float = 170.0
const STEAM: Color = Color(0.52, 0.56, 0.58)
const WARM_STEAM: Color = Color(1.0, 0.72, 0.46)

var piece: StreetPiece

var _material := ShaderMaterial.new()
var _mirrors: Array[ReflectionProbe] = []
var _brightness: float = 0.0
var _mirrored: float = NAN


func _init(of_piece: StreetPiece) -> void:
	piece = of_piece


func _ready() -> void:
	_material.shader = SHADER
	for entry: Array in [["paints", piece.paints], ["finish", piece.finish], ["warm_top", piece.warm_top], ["cold_top", piece.cold_top],
			["grain", GRAIN], ["cells", CELLS]]:
		_material.set_shader_parameter(entry[0], entry[1])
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
	for i in piece.panels.size():
		_hang_panel(piece.panels[i], piece.panel_widths[i], piece.panel_lights[i])
	for i in piece.mirrors.size():
		_hang_mirror(piece.mirrors[i], piece.mirror_sizes[i], piece.mirror_eyes[i])


## How much of the city is awake (EnvironmentLightingSystem).
func set_brightness(city_lights: float) -> void:
	_brightness = city_lights
	## The first time they look by themselves.
	if is_nan(_mirrored):
		_mirrored = city_lights


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % 30 != 0 or absf(_brightness - _mirrored) < STALE:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or _mirrors.is_empty() or camera.global_position.distance_to(_mirrors[0].global_position) > MIRROR_RANGE:
		return
	_mirrored = _brightness
	for mirror in _mirrors:
		## One that is made once is made again when it has moved.
		mirror.position.y += 0.002 if Engine.get_physics_frames() % 60 == 0 else -0.002


func _put_up(group: int) -> void:
	for detail in 3:
		var mesh := piece.meshes[group * 3 + detail]
		if mesh.get_surface_count() == 0:
			continue
		var reach := mesh.get_aabb().size.length() * 0.5
		var part := _show("%s_%d" % [piece.groups[group], detail], mesh, GROUND if piece.lit.has(group) else HOUSES)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if detail > 0:
			part.visibility_range_begin = RANGES[detail - 1] + reach
			part.visibility_range_begin_margin = 3.0
			part.add_to_group(STAND_IN)
		part.visibility_range_end = RANGES[detail] + reach
		part.visibility_range_end_margin = 3.0
		if detail == 2:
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


## The sky over a narrow street, as wet stone sees it. Nobody else does.
func _hang_panel(place: Transform3D, wide: float, light: Vector3) -> void:
	var material := ShaderMaterial.new()
	material.shader = PANEL
	material.set_shader_parameter("light", light)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide
	quad.material = material
	var panel := MeshInstance3D.new()
	panel.name = "Panel"
	panel.mesh = quad
	panel.transform = place
	panel.layers = HOUSES
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.add_to_group(STAND_IN)
	add_child(panel)


func _hang_mirror(place: Transform3D, size: Vector3, eye: Vector3) -> void:
	## What lies exactly on the bottom of its box is not in it.
	const UNDER: float = 0.6
	var mirror := ReflectionProbe.new()
	mirror.name = "Mirror%d" % _mirrors.size()
	mirror.transform = place.translated_local(Vector3.UP * (size.y - UNDER) * 0.5)
	mirror.size = size + Vector3.UP * UNDER
	mirror.origin_offset = eye - Vector3.UP * (size.y - UNDER) * 0.5
	mirror.box_projection = true
	mirror.max_distance = 70.0
	mirror.blend_distance = 2.0
	mirror.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	mirror.update_mode = ReflectionProbe.UPDATE_ONCE
	mirror.cull_mask = HOUSES | GROUND
	add_child(mirror)
	_mirrors.append(mirror)

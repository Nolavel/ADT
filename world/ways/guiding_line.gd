# =============================================================================
# guiding_line.gd — GuidingLine: the line of light that leads along a main street.
#
# It has the colour of its street (WayLine.line), and a pulse runs along it, away from the
# caldera. It lies on whatever floor there is, and leaves out the flights of steps.
# =============================================================================
extends RefCounted
class_name GuidingLine

const LINE: Shader = preload("res://vfx/shaders/street_line.gdshader")
## One mesh for so many metres of way.
const STRIP: float = 96.0
const STEP: float = 1.5
const HALF_WIDTH: float = 0.07
const OVER: float = 0.022
## Steeper than this is a flight of steps.
const STEEPEST: float = 0.3

var _way: WayLine
var _ground: GroundHeight


func _init(way: WayLine, ground: GroundHeight) -> void:
	_way = way
	_ground = ground


func build(parent: Node3D) -> void:
	var light := ShaderMaterial.new()
	light.shader = LINE
	light.set_shader_parameter("tint", _way.line)
	light.set_shader_parameter("half_width", HALF_WIDTH)
	var strips := maxi(roundi(_way.get_length() / STRIP), 1)
	for i in strips:
		var mesh := _draw(i, strips).commit()
		if mesh.get_surface_count() == 0:
			continue
		var instance := MeshInstance3D.new()
		instance.name = "Line%d" % i
		instance.mesh = mesh
		instance.material_override = light
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)


func _draw(strip: int, strips: int) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := _way.get_length()
	var count := maxi(roundi(long / strips / STEP), 1)
	var last := Transform3D.IDENTITY
	var last_along := -INF
	for i in count + 1:
		var along := long * (strip + float(i) / count) / strips
		var place := _way.place(along)
		var height := WayMap.get_floor(place.origin + Vector3.UP * 0.3)
		place.origin.y = (_ground.at(Vector2(place.origin.x, place.origin.z)) if is_nan(height) else height) + OVER
		if along - last_along < STEP * 1.6 and absf(place.origin.y - last.origin.y) < STEEPEST * STEP:
			for corner: Array in [[last, -1.0, last_along], [last, 1.0, last_along], [place, 1.0, along], [last, -1.0, last_along], [place, 1.0, along], [place, -1.0, along]]:
				var at: Transform3D = corner[0]
				var side: float = corner[1]
				surface.set_uv(Vector2(side, corner[2]))
				## Which way it grows when it is far off.
				surface.set_normal(at.basis.x * side)
				surface.add_vertex(at.origin + at.basis.x * side * HALF_WIDTH)
		last = place
		last_along = along
	return surface

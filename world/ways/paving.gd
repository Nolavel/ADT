# =============================================================================
# paving.gd — Paving: what makes a street of a path. Slabs that lie on the ground as it is,
# and the line of light that leads along a main street.
#
# The slabs are the triangles of the terrain itself, cut to the width of the way and lifted
# by the thickness of a stone, so nothing of the ground comes up between them and nobody
# walks on anything but the terrain. The line has the colour of its street (WayLine.line), and
# a pulse runs along it, away from the caldera. It lies on whatever floor there is, and
# leaves out the flights of steps.
# =============================================================================
extends RefCounted
class_name Paving

const SLABS: Shader = preload("res://vfx/shaders/paving.gdshader")
const LINE: Shader = preload("res://vfx/shaders/street_line.gdshader")
## Over the collider, metres. A sole sinks in that far.
const LIFT: float = 0.03
const SECTION: float = 3.0
## One mesh for so many metres of way.
const STRIP: float = 96.0
const LINE_STEP: float = 1.5
const LINE_HALF: float = 0.07
const LINE_OVER: float = 0.022
## Steeper than this is a flight of steps.
const STEEPEST: float = 0.3

static var _slabs: ShaderMaterial = null

var _way: WayLine
var _ground: GroundHeight


func _init(way: WayLine, ground: GroundHeight) -> void:
	_way = way
	_ground = ground


func build(parent: Node3D) -> void:
	var strips := maxi(roundi(_way.get_length() / STRIP), 1)
	if _way.is_paved:
		## The quarters sort their floors when somebody first asks: not on several threads at once.
		WayMap.get_room_to_quarters(_way.points[0])
		var made: Array[SurfaceTool] = []
		made.resize(strips)
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(
				func(i: int) -> void: made[i] = _pave(i, strips), strips, -1, true, "paving"))
		if _slabs == null:
			_slabs = ShaderMaterial.new()
			_slabs.shader = SLABS
		for i in strips:
			_put_down(parent, "Slabs%d" % i, made[i], _slabs)
	if _way.line.a > 0.0:
		var light := ShaderMaterial.new()
		light.shader = LINE
		light.set_shader_parameter("tint", _way.line)
		light.set_shader_parameter("half_width", LINE_HALF)
		for i in strips:
			_put_down(parent, "Line%d" % i, _draw_line(i, strips), light)


func _put_down(parent: Node3D, title: String, surface: SurfaceTool, material: Material) -> void:
	var mesh := surface.commit()
	if mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


## Quad after quad of the way, each cut along the triangles of the ground.
func _pave(strip: int, strips: int) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := _way.get_length()
	var from := long * strip / strips
	var to := long * (strip + 1) / strips
	var count := maxi(roundi((to - from) / SECTION), 1)
	## A stone higher where it runs into a street round the caldera, which was there first.
	var lift := LIFT if _way.is_ring else LIFT + 0.012
	for i in count:
		var near := lerpf(from, to, float(i) / count)
		var far := lerpf(from, to, float(i + 1) / count)
		var a := _way.place(near)
		var b := _way.place(far)
		if WayMap.get_room_to_quarters(a.origin.lerp(b.origin, 0.5)) < -_way.half_width:
			continue
		var out := Vector3(_way.half_width, 0.0, 0.0)
		var corners: Array[Vector3] = [a * -out, a * out, b * out, b * -out]
		var quad := PackedVector2Array()
		for corner in corners:
			quad.append(Vector2(corner.x, corner.z))
		var middle := Vector2(a.origin.x, a.origin.z)
		var ahead := (Vector2(b.origin.x, b.origin.z) - middle).normalized()
		var aside := Vector2(-ahead.y, ahead.x)
		for triangle in _ground.get_triangles(quad):
			for piece in Geometry2D.intersect_polygons(quad, triangle):
				for k in range(2, piece.size()):
					var three := [piece[0], piece[k - 1], piece[k]]
					if Geometry2D.is_polygon_clockwise(PackedVector2Array(three)):
						three.reverse()
					## Clockwise as seen from above, where Z points down the map.
					for at: Vector2 in [three[0], three[1], three[2]]:
						surface.set_uv(Vector2((at - middle).dot(aside), near + (at - middle).dot(ahead)))
						surface.set_uv2(Vector2(_way.half_width, 0.0))
						surface.set_normal(_ground.get_normal(at))
						surface.add_vertex(Vector3(at.x, _ground.get_surface(at) + lift, at.y))
	return surface


func _draw_line(strip: int, strips: int) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := _way.get_length()
	var count := maxi(roundi(long / strips / LINE_STEP), 1)
	var last := Transform3D.IDENTITY
	var last_along := -INF
	for i in count + 1:
		var along := long * (strip + float(i) / count) / strips
		var place := _way.place(along)
		var height := WayMap.get_floor(place.origin + Vector3.UP * 0.3)
		place.origin.y = (_ground.get_surface(Vector2(place.origin.x, place.origin.z)) + LIFT if is_nan(height) else height) + LINE_OVER
		if along - last_along < LINE_STEP * 1.6 and absf(place.origin.y - last.origin.y) < STEEPEST * LINE_STEP:
			for corner: Array in [[last, -1.0, last_along], [last, 1.0, last_along], [place, 1.0, along], [last, -1.0, last_along], [place, 1.0, along], [place, -1.0, along]]:
				var at: Transform3D = corner[0]
				var side: float = corner[1]
				surface.set_uv(Vector2(side, corner[2]))
				## Which way it grows when it is far off.
				surface.set_normal(at.basis.x * side)
				surface.add_vertex(at.origin + at.basis.x * side * LINE_HALF)
		last = place
		last_along = along
	return surface

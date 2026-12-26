# =============================================================================
# steam.gd — Steam: over a pot, over a grate in the floor, over a stack on a roof.
#
# One sheet turned towards the eye, all of it in vfx/shaders/steam.gdshader. The origin is
# where it comes from.
# =============================================================================
extends MeshInstance3D
class_name Steam

const SHADER: Shader = preload("res://vfx/shaders/steam.gdshader")

## By size, for all of them alike.
static var _sheets: Dictionary[Vector2, QuadMesh] = {}


func _init(size: Vector2, thickness: float = 0.9, speed: float = 0.42, seen: Vector2 = Vector2(26.0, 44.0),
		tint: Color = Color(0.86, 0.85, 0.82)) -> void:
	if not _sheets.has(size):
		var sheet := QuadMesh.new()
		sheet.size = size
		sheet.center_offset = Vector3(0.0, size.y * 0.5, 0.0)
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("thickness", thickness)
		material.set_shader_parameter("speed", speed / size.y * 1.5)
		material.set_shader_parameter("seen", seen)
		material.set_shader_parameter("tint", tint)
		sheet.material = material
		## It turns, so it needs room all round.
		sheet.custom_aabb = AABB(Vector3(-size.x, 0.0, -size.x) * 0.5, Vector3(size.x, size.y, size.x))
		_sheets[size] = sheet
	mesh = _sheets[size]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = seen.y

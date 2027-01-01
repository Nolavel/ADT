# =============================================================================
# blood_drops.gd — BloodDrops: what somebody with an open wound leaves behind them on the ground.
# The last few of it, one MultiMesh.
# =============================================================================
extends MultiMeshInstance3D
class_name BloodDrops

const MOST: int = 64
const OVER_THE_FLOOR: float = 0.02
const SIZE: Vector2 = Vector2(0.1, 0.26)
const ASIDE: float = 0.22
const SHADER: Shader = preload("res://vfx/shaders/blood_drop.gdshader")

var _next: int = 0


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	## No visibility range: that is measured from the middle of all of it, and it lies anywhere.
	custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var look := ShaderMaterial.new()
	look.shader = SHADER
	quad.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	hide()


func drop(at: Vector3) -> void:
	show()
	var place := at + Vector3(randf_range(-ASIDE, ASIDE), OVER_THE_FLOOR, randf_range(-ASIDE, ASIDE))
	multimesh.set_instance_transform(_next, Transform3D(
			Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3.ONE * randf_range(SIZE.x, SIZE.y)), place))
	multimesh.set_instance_custom_data(_next, Color(randf(), 0.0, 0.0))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next + 1)
	_next = (_next + 1) % MOST

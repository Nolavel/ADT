# =============================================================================
# searchlight_beam.gd — SearchlightBeam: what one sees in the air of a searchlight.
#
# It starts in the lens and goes along -Z, the way a SpotLight3D shines, so it can hang on
# one as it is. Scale it to make it longer or wider. Its light fades out along it
# (searchlight_cone.gdshader), so it has no lid: that would be a pale disc in the sky.
# =============================================================================
extends MeshInstance3D
class_name SearchlightBeam

const FINISH: Shader = preload("res://vfx/shaders/searchlight_cone.gdshader")
const SIDES: int = 16

## How well one sees it. 0 for not at all.
var haze: float = -1.0:
	set(value):
		if value == haze:
			return
		haze = value
		visible = haze > 0.0
		set_instance_shader_parameter(&"intensity", haze)

static var _finish: ShaderMaterial = null


## How wide it is in the lens and at its end, and how long, metres.
func _init(lens: float, mouth: float, reach: float) -> void:
	if _finish == null:
		_finish = ShaderMaterial.new()
		_finish.shader = FINISH
	var cone := CylinderMesh.new()
	cone.top_radius = lens
	cone.bottom_radius = mouth
	cone.height = reach
	cone.radial_segments = SIDES
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var shaft := SurfaceTool.new()
	shaft.append_from(cone, 0, Transform3D(
			Basis(Vector3.RIGHT, PI * 0.5), Vector3.FORWARD * reach * 0.5))
	mesh = shaft.commit()
	material_override = _finish
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze = 0.0

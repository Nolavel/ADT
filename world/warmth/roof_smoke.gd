# =============================================================================
# roof_smoke.gd — RoofSmoke, a WORLD_SYSTEM_SCRIPTS entry (world.gd): the towers that never got
# out of the smog burn what they have, and that is what the smog is.
#
# One MultiMesh, one draw call. All of it is in vfx/shaders/roof_smoke.gdshader.
# =============================================================================
extends MultiMeshInstance3D
class_name RoofSmoke

const SHADER: Shader = preload("res://vfx/shaders/roof_smoke.gdshader")
## Of the towers that end below the smog, one in so many.
const ONE_IN: int = 2
## Under the lid there has to be room for it, metres.
const HIGHEST: float = 940.0
const SIZE: Vector2 = Vector2(130.0, 320.0)

var _stream_container: Node3D = null


func on_world_ready(context: WorldContext) -> void:
	_stream_container = context.stream_container
	StreamingSystems.initialized.connect(_on_ring0_spawned)


func _on_ring0_spawned(_cell_count: int) -> void:
	var roofs: Array[Transform3D] = []
	var nth := 0
	for tower: Node3D in _stream_container.get_children():
		if tower.get_meta(&"gbx_kind", "") != "silhouette":
			continue
		var size: Vector3 = tower.get_meta(&"gbx_size")
		var roof := tower.global_position + (tower.get_meta(&"beacon_offset", Vector3.ZERO) as Vector3) + Vector3.UP * size.y
		if roof.y > HIGHEST:
			continue
		nth += 1
		if nth % ONE_IN == 0:
			var scale_by := 0.7 + 0.6 * fposmod(roof.x * 0.0137 + roof.z * 0.0291, 1.0)
			roofs.append(Transform3D(Basis.from_scale(Vector3(SIZE.x, SIZE.y, SIZE.x) * scale_by), roof))
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	## After the cloud decks, which are transparent too and would be painted over it.
	material.render_priority = 1
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = roofs.size()
	for i in roofs.size():
		multimesh.set_instance_transform(i, roofs[i])
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	extra_cull_margin = SIZE.y
	print("[RoofSmoke] %d roofs smoke" % roofs.size())

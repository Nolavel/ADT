# =============================================================================
# roof_beacons.gd — RoofBeacons, a WORLD_SYSTEM_SCRIPTS entry (world.gd): a light
# on every roof, so that at night a tower can be told from the fog behind it.
#
# One MultiMesh, one draw call, no light sources. When and how they shine is all
# in vfx/shaders/roof_beacon.gdshader.
# =============================================================================
extends MultiMeshInstance3D
class_name RoofBeacons

const BEACON_SHADER: Shader = preload("res://vfx/shaders/roof_beacon.gdshader")
## The billboard grows with distance beyond the quad the engine knows of, metres.
const CULL_MARGIN: float = 100.0
## Height of the mast, or the roof would cut the glow in half.
const MAST_HEIGHT: float = 5.0

var _stream_container: Node3D = null


func on_world_ready(context: WorldContext) -> void:
	_stream_container = context.stream_container
	StreamingSystems.initialized.connect(_on_ring0_spawned)


## The silhouettes stand for good from here on (StreamingSystems, Ring 0).
func _on_ring0_spawned(_cell_count: int) -> void:
	var roofs := PackedVector3Array()
	for tower: Node3D in _stream_container.get_children():
		if tower.get_meta(&"gbx_kind", "") == "silhouette":
			var size: Vector3 = tower.get_meta(&"gbx_size")
			var offset: Vector3 = tower.get_meta(&"beacon_offset", Vector3.ZERO)
			roofs.append(tower.global_position + offset + Vector3.UP * (size.y + MAST_HEIGHT))

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = roofs.size()
	for i in roofs.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, roofs[i]))

	var material := ShaderMaterial.new()
	material.shader = BEACON_SHADER
	## After the cloud decks, which are transparent too: the lights shine through.
	material.render_priority = 1
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	extra_cull_margin = CULL_MARGIN

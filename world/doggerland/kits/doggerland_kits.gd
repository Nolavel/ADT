# =============================================================================
# doggerland_kits.gd — DoggerlandKits
#
# Runtime catalog and LOD configurator for the FIVE Blender-authored Lower
# Doggerland architectural kits (tools/doggerland_kits/ -> assets/buildings/doggerland/*.glb).
#
# Each GLB carries three single-surface meshes (LOD0, LOD1, LOD2) with UVMap and
# linear vertex Paint (COLOR_0), shaded by res://assets/tres/doggerland_kit.tres:
#   - LOD0:   0 -   90 m (hero details, bevels, I-beam brackets, baluster rails)
#   - LOD1:  90 -  240 m (primary silhouettes, recessed bays, cisterns, towers)
#   - LOD2: 240 - 1200 m (clean low-tri skyline mass)
#
# Authoring convention: local origin at base Y=0, active street facade faces +X.
# =============================================================================
class_name DoggerlandKits
extends RefCounted

const KIT_MAT: Material = preload("res://assets/tres/doggerland_kit.tres")

const LOD0_END: float = 90.0
const LOD1_END: float = 240.0
const LOD2_END: float = 1200.0

const CATALOG: Dictionary = {
	"tenement_hive": {
		"scene": preload("res://assets/buildings/doggerland/tenement_hive.glb"),
		"wall_size": Vector3(8.8, 9.6, 12.6),
		"wall_offset": Vector3(0.0, 4.8, 0.0),
		"pads": [],
	},
	"market_arcade": {
		"scene": preload("res://assets/buildings/doggerland/market_arcade.glb"),
		"wall_size": Vector3(8.3, 6.4, 13.0),
		"wall_offset": Vector3(-0.25, 3.2, 0.0),
		"pads": [],
	},
	"hover_repair_dock": {
		"scene": preload("res://assets/buildings/doggerland/hover_repair_dock.glb"),
		"wall_size": Vector3(9.6, 5.8, 13.0),
		"wall_offset": Vector3(0.0, 2.9, 0.0),
		"pads": [Vector3(0.4, 6.38, 1.2)],
	},
	"utility_pump_house": {
		"scene": preload("res://assets/buildings/doggerland/utility_pump_house.glb"),
		"wall_size": Vector3(9.2, 6.2, 12.6),
		"wall_offset": Vector3(0.0, 3.1, 0.0),
		"pads": [],
	},
	"freight_taxi_transfer": {
		"scene": preload("res://assets/buildings/doggerland/freight_taxi_transfer.glb"),
		"wall_size": Vector3(9.4, 5.6, 9.6),
		"wall_offset": Vector3(0.0, 2.8, 1.5),
		"pads": [Vector3(-0.2, 6.18, 1.6)],
	},
}


## Instantiate a Blender kit GLB under `parent` at `local_xf`, wire LOD visibility
## ranges + painterly material, and return collision/pad metadata.
static func spawn_kit(parent: Node3D, kit_id: String, local_xf: Transform3D,
		node_name: String = "") -> Dictionary:
	var spec: Dictionary = CATALOG[kit_id]
	var scene: PackedScene = spec["scene"]
	var inst := scene.instantiate() as Node3D
	inst.name = node_name if not node_name.is_empty() else kit_id.capitalize()
	inst.transform = local_xf
	_configure_lods(inst)
	parent.add_child(inst)

	var pads: Array[Transform3D] = []
	for p: Vector3 in spec["pads"]:
		pads.append(local_xf * Transform3D(Basis.IDENTITY, p))
	return {
		"node": inst,
		"wall_size": spec["wall_size"],
		"wall_offset": spec["wall_offset"],
		"pads": pads,
	}


static func _configure_lods(root: Node) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			mi.material_override = KIT_MAT
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			match mi.name:
				"LOD0":
					mi.visibility_range_begin = 0.0
					mi.visibility_range_end = LOD0_END
					mi.visibility_range_end_margin = 6.0
				"LOD1":
					mi.visibility_range_begin = LOD0_END
					mi.visibility_range_begin_margin = 6.0
					mi.visibility_range_end = LOD1_END
					mi.visibility_range_end_margin = 12.0
				"LOD2":
					mi.visibility_range_begin = LOD1_END
					mi.visibility_range_begin_margin = 12.0
					mi.visibility_range_end = LOD2_END
					mi.visibility_range_end_margin = 24.0
		_configure_lods(child)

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
	"hydroponic_stack": {
		"scene": preload("res://assets/buildings/doggerland/hydroponic_stack.glb"),
		"wall_size": Vector3(9.6, 15.2, 13.8),
		"wall_offset": Vector3(0.0, 7.6, 0.0),
		"pads": [],
	},
	"heavy_repair_bay": {
		"scene": preload("res://assets/buildings/doggerland/heavy_repair_bay.glb"),
		"wall_size": Vector3(12.6, 8.4, 16.4),
		"wall_offset": Vector3(0.0, 4.2, 0.0),
		"pads": [],
	},
	"med_clinic": {
		"scene": preload("res://assets/buildings/doggerland/med_clinic.glb"),
		"wall_size": Vector3(10.2, 9.2, 13.8),
		"wall_offset": Vector3(0.0, 4.6, 0.0),
		"pads": [Vector3(0.4, 9.78, -0.8)],
	},
	"capsule_hotel": {
		"scene": preload("res://assets/buildings/doggerland/capsule_hotel.glb"),
		"wall_size": Vector3(9.2, 16.4, 13.6),
		"wall_offset": Vector3(-0.4, 8.2, 0.0),
		"pads": [],
	},
}


const PROP_CATALOG: Dictionary = {
	"drain_channel": preload("res://assets/buildings/doggerland/drain_channel.glb"),
	"lantern_bollard": preload("res://assets/buildings/doggerland/lantern_bollard.glb"),
	"plaza_bench": preload("res://assets/buildings/doggerland/plaza_bench.glb"),
	"pipe_bridge": preload("res://assets/buildings/doggerland/pipe_bridge.glb"),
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
	_configure_lods(inst, LOD0_END, LOD1_END, LOD2_END)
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


## Instantiate a Blender landscape/utility prop GLB under `parent` with tighter prop LODs.
static func spawn_prop(parent: Node3D, prop_id: String, local_xf: Transform3D,
		node_name: String = "") -> Node3D:
	var scene: PackedScene = PROP_CATALOG[prop_id]
	var inst := scene.instantiate() as Node3D
	inst.name = node_name if not node_name.is_empty() else prop_id.capitalize()
	inst.transform = local_xf
	_configure_lods(inst, 55.0, 140.0, 420.0)
	parent.add_child(inst)
	return inst


static func _configure_lods(root: Node, l0_end: float, l1_end: float, l2_end: float) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			mi.material_override = KIT_MAT
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			match mi.name:
				"LOD0":
					mi.visibility_range_begin = 0.0
					mi.visibility_range_end = l0_end
					mi.visibility_range_end_margin = 6.0
				"LOD1":
					mi.visibility_range_begin = l0_end
					mi.visibility_range_begin_margin = 6.0
					mi.visibility_range_end = l1_end
					mi.visibility_range_end_margin = 12.0
				"LOD2":
					mi.visibility_range_begin = l1_end
					mi.visibility_range_begin_margin = 12.0
					mi.visibility_range_end = l2_end
					mi.visibility_range_end_margin = 24.0
		_configure_lods(child, l0_end, l1_end, l2_end)

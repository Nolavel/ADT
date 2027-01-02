# =============================================================================
# diegetic_item_meshes.gd — Physical 3D showcase mesh builder for the diegetic
# [I] inventory array. Uses real ItemResource.held_mesh when present, and exact
# Doggerland VendingMachine / transit-coupon tactile miniatures for provisions.
# =============================================================================
class_name DiegeticItemMeshes
extends RefCounted

const UDON_BOX := Color(0.90, 0.85, 0.73)
const KELP_BAR := Color(0.32, 0.42, 0.28)
const SYRUP_CAN := Color(0.78, 0.21, 0.14)
const VOLT_CAN := Color(0.86, 0.67, 0.18)
const TUNA_TIN := Color(0.60, 0.66, 0.70)
const CHEW_PACK := Color(0.24, 0.56, 0.64)
const BRASS_MET := Color(0.82, 0.66, 0.32)
const SOOT_MET := Color(0.14, 0.15, 0.17)
const PARCEL_TAN := Color(0.62, 0.56, 0.45)

static var _mat_cache: Dictionary = {}


static func build_mesh_node(item: ItemResource) -> Node3D:
	var root := Node3D.new()
	if item == null:
		_add_box(root, Vector3(0.10, 0.10, 0.10), Vector3.ZERO, PARCEL_TAN, 0.72, 0.08)
		return root

	# 1. Real authored 3D held_mesh (weapons, tools, future props)
	if item.held_mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = item.held_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var aabb: AABB = item.held_mesh.get_aabb()
		var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		var target_span: float = 0.29 if item.ranged_damage > 0.0 else 0.18
		var s: float = target_span / maxf(max_dim, 0.05)
		mi.scale = Vector3(s, s, s)
		mi.position = -aabb.get_center() * s
		root.add_child(mi)
		return root

	# 2. Authentic 30th-century Doggerland items matching VendingMachine 1:1
	match item.id:
		&"thermo_udon":
			_add_box(root, Vector3(0.11, 0.135, 0.098), Vector3.ZERO, UDON_BOX, 0.62, 0.04)
			_add_box(root, Vector3(0.115, 0.036, 0.103), Vector3(0.0, 0.032, 0.0), SYRUP_CAN, 0.45, 0.08)
			_add_box(root, Vector3(0.011, 0.175, 0.011), Vector3(0.038, 0.050, 0.022), BRASS_MET, 0.35, 0.72)
			_add_box(root, Vector3(0.011, 0.165, 0.011), Vector3(0.020, 0.046, 0.022), BRASS_MET.darkened(0.18), 0.35, 0.72)
		&"kelp_crumb":
			_add_box(root, Vector3(0.096, 0.145, 0.068), Vector3.ZERO, KELP_BAR, 0.70, 0.06)
			_add_box(root, Vector3(0.100, 0.028, 0.072), Vector3(0.0, 0.002, 0.0), BRASS_MET.darkened(0.12), 0.38, 0.65)
			_add_box(root, Vector3(0.098, 0.022, 0.070), Vector3(0.0, 0.058, 0.0), UDON_BOX, 0.68, 0.04)
		&"vermilion_syrup":
			_add_cyl(root, 0.036, 0.155, Vector3.ZERO, SYRUP_CAN, 0.26, 0.35)
			_add_cyl(root, 0.038, 0.042, Vector3(0.0, 0.008, 0.0), UDON_BOX, 0.72, 0.04)
			_add_cyl(root, 0.024, 0.026, Vector3(0.0, 0.088, 0.0), BRASS_MET, 0.26, 0.85)
		&"volt_sludge":
			_add_cyl(root, 0.042, 0.136, Vector3.ZERO, VOLT_CAN, 0.34, 0.55)
			_add_cyl(root, 0.0435, 0.034, Vector3(0.0, -0.024, 0.0), SOOT_MET, 0.60, 0.25)
			_add_cyl(root, 0.036, 0.012, Vector3(0.0, 0.070, 0.0), BRASS_MET, 0.28, 0.85)
		&"abyssal_tuna":
			_add_cyl(root, 0.054, 0.052, Vector3.ZERO, TUNA_TIN, 0.38, 0.78)
			_add_cyl(root, 0.056, 0.014, Vector3.ZERO, Color(0.18, 0.32, 0.38), 0.65, 0.12)
			_add_box(root, Vector3(0.022, 0.006, 0.014), Vector3(0.016, 0.028, 0.0), BRASS_MET, 0.28, 0.85)
		&"work_jacket", &"hoodie":
			var cloth := Color("785b39") if item.id == &"work_jacket" else Color("404750")
			for layer in 3:
				_add_box(root, Vector3(0.26, 0.035, 0.19), Vector3(0, layer * 0.036, 0), cloth, 0.94, 0.0)
			_add_box(root, Vector3(0.02, 0.118, 0.196), Vector3(0.06, 0.036, 0), BRASS_MET, 0.6, 0.2)
		&"seal_kit":
			_add_box(root, Vector3(0.08, 0.15, 0.07), Vector3.ZERO, UDON_BOX, 0.5, 0.1)
			_add_box(root, Vector3(0.084, 0.032, 0.073), Vector3.ZERO, Color("cf3d2d"), 0.6, 0.0)
			_add_box(root, Vector3(0.05, 0.033, 0.05), Vector3.UP * 0.09, BRASS_MET, 0.4, 0.6)
		&"carbine_pack", &"pistol_pack":
			_add_box(root, Vector3(0.095, 0.125, 0.07), Vector3.ZERO, Color("374043"), 0.4, 0.5)
			_add_box(root, Vector3(0.098, 0.026, 0.073), Vector3.ZERO, BRASS_MET if item.id == &"carbine_pack" else UDON_BOX, 0.32, 0.78)
		&"spark_chew":
			_add_box(root, Vector3(0.115, 0.074, 0.024), Vector3.ZERO, CHEW_PACK, 0.38, 0.25)
			_add_box(root, Vector3(0.118, 0.020, 0.027), Vector3(0.0, -0.016, 0.0), BRASS_MET, 0.32, 0.78)
			_add_box(root, Vector3(0.088, 0.016, 0.027), Vector3(0.0, 0.018, 0.0), UDON_BOX, 0.65, 0.05)
		&"coupon":
			## Printed on card, cut off a sheet, with a stamp across it.
			_add_box(root, Vector3(0.105, 0.066, 0.005), Vector3.ZERO, Color(0.74, 0.63, 0.42), 0.92, 0.0)
			_add_box(root, Vector3(0.105, 0.010, 0.0056), Vector3(0.0, 0.022, 0.0), Color(0.46, 0.17, 0.12), 0.9, 0.0)
			_add_box(root, Vector3(0.060, 0.016, 0.0056), Vector3(-0.012, -0.004, 0.0), Color(0.24, 0.20, 0.16), 0.9, 0.0)
			var stamp := _add_cyl(root, 0.014, 0.0062, Vector3(0.034, -0.014, 0.0), Color(0.46, 0.17, 0.12), 0.9, 0.0)
			stamp.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_:
			var verb: String = item.consume_verb.to_upper()
			if verb == "DRINK":
				_add_cyl(root, 0.040, 0.145, Vector3.ZERO, VOLT_CAN, 0.36, 0.50)
				_add_cyl(root, 0.032, 0.014, Vector3(0.0, 0.076, 0.0), BRASS_MET, 0.28, 0.82)
			elif verb == "EAT" or verb == "CHEW":
				_add_box(root, Vector3(0.11, 0.125, 0.085), Vector3.ZERO, UDON_BOX, 0.66, 0.06)
				_add_box(root, Vector3(0.114, 0.028, 0.089), Vector3(0.0, 0.018, 0.0), BRASS_MET, 0.38, 0.68)
			else:
				_add_box(root, Vector3(0.115, 0.095, 0.095), Vector3.ZERO, PARCEL_TAN, 0.72, 0.10)
				_add_box(root, Vector3(0.119, 0.020, 0.099), Vector3.ZERO, BRASS_MET, 0.38, 0.65)
	return root


static func _get_mat(col: Color, rough: float, met: float) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [col.to_html(false), rough, met]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	_mat_cache[key] = m
	return m


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, col: Color, rough: float, met: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = _get_mat(col, rough, met)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, rad: float, h: float, pos: Vector3, col: Color, rough: float, met: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = rad
	c.bottom_radius = rad
	c.height = h
	c.radial_segments = 20
	mi.mesh = c
	mi.material_override = _get_mat(col, rough, met)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi

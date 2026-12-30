## Offline bake for Weta Workshop 2016 tower (`ice_164`).
## Run after Godot has imported assets/buildings/towers/weta_ice_164.glb:
##   godot --headless -s res://tools/weta_tower/bake_weta_ice_164.gd
extends SceneTree

const GLB_PATH := "res://assets/buildings/towers/weta_ice_164.glb"
const SILHOUETTE_PATH := "res://world/silhouettes/blocks/city/weta_ice_164_silhouette.tscn"
const CONTENT_PATH := "res://world/content/blocks/city/weta_ice_164.tscn"

const KIT_MAT_PATH := "res://assets/tres/doggerland_kit.tres"
const NIGHT_MAT_PATH := "res://assets/tres/doggerland_kit_night.tres"
const GLASS_MAT_PATH := "res://assets/tres/cabin_glass.tres"
const COACHWORK_SHADER_PATH := "res://vfx/shaders/coachwork.gdshader"


func _initialize() -> void:
	var packed: PackedScene = load(GLB_PATH)
	if packed == null:
		push_error("bake_weta_ice_164: failed to load %s" % GLB_PATH)
		quit(1)
		return

	var glb_root: Node = packed.instantiate()
	var lod0 := glb_root.find_child("*LOD0", true, false) as MeshInstance3D
	var lod1 := glb_root.find_child("*LOD1", true, false) as MeshInstance3D
	var lod2 := glb_root.find_child("*LOD2", true, false) as MeshInstance3D
	if lod0 == null or lod1 == null or lod2 == null:
		push_error("bake_weta_ice_164: missing LOD0/LOD1/LOD2 in %s" % GLB_PATH)
		glb_root.free()
		quit(1)
		return

	print("[WetaBake] LOD0 AABB=", lod0.mesh.get_aabb(), " surfaces=", lod0.mesh.get_surface_count())
	print("[WetaBake] LOD1 AABB=", lod1.mesh.get_aabb(), " surfaces=", lod1.mesh.get_surface_count())
	print("[WetaBake] LOD2 AABB=", lod2.mesh.get_aabb(), " surfaces=", lod2.mesh.get_surface_count())

	var kit_mat: Material = load(KIT_MAT_PATH)
	var night_mat: Material = load(NIGHT_MAT_PATH)
	var glass_mat: Material = load(GLASS_MAT_PATH)
	assert(kit_mat != null and night_mat != null and glass_mat != null, "Missing repo shared materials")

	var m0 := _prepare_mesh(lod0.mesh, kit_mat, night_mat, glass_mat, true)
	var m1 := _prepare_mesh(lod1.mesh, kit_mat, night_mat, glass_mat, false)
	var m2 := _prepare_mesh(lod2.mesh, kit_mat, night_mat, glass_mat, false)

	_bake_silhouette(m2)
	_bake_content(m0, m1)

	glb_root.free()
	print("[WetaBake] Baked silhouette + content scenes with repo shaders and Blackrock cars cleanly.")
	quit(0)


func _prepare_mesh(src_mesh: Mesh, kit_mat: Material, night_mat: Material, glass_mat: Material, log_debug: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s_idx in src_mesh.get_surface_count():
		var arrays := src_mesh.surface_get_arrays(s_idx)
		var orig_mat := src_mesh.surface_get_material(s_idx)
		var mname: String = orig_mat.resource_name if orig_mat else "surface_%d" % s_idx
		if log_debug:
			var cols = arrays[Mesh.ARRAY_COLOR]
			print("[WetaBake] surf=%d name=%s has_color=%s sample=%s" % [
				s_idx, mname, cols != null, str(cols[0]) if cols != null and cols.size() > 0 else "none"])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mname.begins_with("WetaKit"):
			out.surface_set_material(s_idx, kit_mat)
		elif mname.begins_with("WetaNight"):
			out.surface_set_material(s_idx, night_mat)
		elif mname.begins_with("WetaGlass"):
			out.surface_set_material(s_idx, glass_mat)
		else:
			out.surface_set_material(s_idx, orig_mat)
	return out


func _bake_silhouette(mesh_lod2: Mesh) -> void:
	var root := Node3D.new()
	root.name = "WetaIce164"
	root.set_meta(&"gbx_size", Vector3(56.0, 300.0, 56.0))
	root.set_meta(&"gbx_kind", "silhouette")
	root.set_meta(&"gbx_foundation", "ice")
	root.set_meta(&"beacon_offset", Vector3(-14.5, 0.0, -12.5))

	var body := StaticBody3D.new()
	_attach(root, root, body, "StaticBody3D")
	body.add_to_group("wall", true)
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0

	# 4 corner ice-breaker pilings (-20..+36 m) for FrozenSea._bind_contacts()
	var piling_idx := 0
	for sx in [-20.5, 20.5]:
		for sz in [-20.5, 20.5]:
			_add_box(root, body, "Col_Piling%d" % piling_idx, Vector3(9.6, 56.0, 9.6), Vector3(sx, 8.0, sz))
			piling_idx += 1
	_add_box(root, body, "Col_PilingCenter", Vector3(14.5, 56.0, 14.5), Vector3(0.0, 8.0, 0.0))

	# Elevated WaySystem DECK_LEVEL (+37.5 m) Transfer Podium & SW Hover-Drop Bay ('P')
	_add_box(root, body, "Col_PodiumDeck", Vector3(55.8, 2.5, 55.8), Vector3(0.0, 36.25, 0.0))
	_add_box(root, body, "Col_DropBay", Vector3(14.2, 1.1, 8.6), Vector3(-21.5, 36.95, 36.0))
	_add_box(root, body, "Col_Canopy", Vector3(14.4, 1.15, 6.2), Vector3(7.9, 45.1, 26.4))

	# Main shaft mass (+37.5 .. +282.0 m) for TowerCores occluder + wall collision
	_add_box(root, body, "Col_MainMass", Vector3(44.0, 244.5, 44.0), Vector3(0.0, 159.75, 0.0))

	# Landable Rooftop Hover-Parking Deck (top at Y = +284.2 m, SE approach kept open)
	_add_box(root, body, "Col_RoofDeck", Vector3(49.5, 2.0, 49.5), Vector3(0.0, 283.2, 0.0))
	_add_box(root, body, "Col_Penthouse", Vector3(27.0, 15.6, 21.0), Vector3(-7.5, 289.8, -8.5))
	_add_box(root, body, "Col_PenthouseWing", Vector3(13.0, 14.0, 12.0), Vector3(-14.5, 289.0, -1.5))
	_add_box(root, body, "Col_RoofAirlock", Vector3(10.5, 5.4, 5.2), Vector3(-6.5, 287.2, 2.5))
	_add_box(root, body, "Col_CrownNorth", Vector3(42.0, 16.0, 4.0), Vector3(0.0, 291.0, -24.0))
	_add_box(root, body, "Col_CrownWest", Vector3(4.0, 16.0, 42.0), Vector3(-24.0, 291.0, 0.0))

	var mi := MeshInstance3D.new()
	_attach(root, root, mi, "Mesh")
	mi.mesh = mesh_lod2

	_save_scene(root, SILHOUETTE_PATH)
	root.free()


func _bake_content(mesh_lod0: Mesh, mesh_lod1: Mesh) -> void:
	var root := Node3D.new()
	root.name = "WetaIce164"
	root.set_meta(&"gbx_size", Vector3(56.0, 300.0, 56.0))
	root.set_meta(&"gbx_kind", "content")
	root.set_meta(&"gbx_foundation", "ice")

	# Warm fixture lighting at +37.5 m Transfer Podium (marquee + kiosk) and rooftop airlock
	_add_bay_light(root, "BayLight0", Vector3(7.9, 44.1, 26.4), 68.0, 11.0, 14.0)
	_add_bay_light(root, "BayLight1", Vector3(-15.0, 40.4, 26.8), 64.0, 7.5, 10.0)
	_add_bay_light(root, "BayLight2", Vector3(-6.5, 289.0, 5.8), 67.0, 9.0, 12.0)

	var shared := Node3D.new()
	_attach(root, root, shared, "Shared")

	var mi0 := MeshInstance3D.new()
	_attach(root, shared, mi0, "LOD0")
	mi0.mesh = mesh_lod0
	mi0.visibility_range_begin = 0.0
	mi0.visibility_range_end = 390.0
	mi0.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

	var mi1 := MeshInstance3D.new()
	_attach(root, shared, mi1, "LOD1")
	mi1.mesh = mesh_lod1
	mi1.visibility_range_begin = 390.0
	mi1.visibility_range_end = 600.0
	mi1.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

	# Real Blackrock HoverCars (HoverShapes Cruise mesh + coachwork.gdshader) parked on 'P' pads
	var car_mesh := HoverShapes.get_mesh(HoverShapes.Kind.CAR, false)
	var coach_mat := ShaderMaterial.new()
	coach_mat.shader = load(COACHWORK_SHADER_PATH)
	var parked_specs := [
		{"name": "ParkedHoverRoof0", "pos": Vector3(13.5, 284.42, -9.6), "yaw": 93.0, "livery": Color("35525a"), "checks": false},
		{"name": "ParkedHoverRoof1", "pos": Vector3(13.5, 284.42, -15.4), "yaw": 87.0, "livery": Color("7d3b2c"), "checks": false},
		{"name": "ParkedHoverDeck0", "pos": Vector3(-19.5, 37.65, 36.0), "yaw": -78.0, "livery": Color("b98a1e"), "checks": true},
	]
	for spec in parked_specs:
		var car := MeshInstance3D.new()
		_attach(root, root, car, spec["name"])
		car.mesh = car_mesh
		car.material_override = coach_mat
		car.position = spec["pos"]
		car.rotation_degrees.y = spec["yaw"]
		car.visibility_range_end = 260.0
		car.set_instance_shader_parameter(&"livery", spec["livery"])
		car.set_instance_shader_parameter(&"checks", spec["checks"])
		car.set_instance_shader_parameter(&"cruise", true)

	_save_scene(root, CONTENT_PATH)
	root.free()


func _add_box(root: Node, parent: Node, node_name: String, box_size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	_attach(root, parent, col, node_name)
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = pos


func _add_bay_light(root: Node, node_name: String, pos: Vector3, angle_deg: float, range_m: float, energy: float) -> void:
	var lamp := SpotLight3D.new()
	_attach(root, root, lamp, node_name)
	lamp.position = pos
	lamp.rotation_degrees.x = -90.0
	lamp.spot_angle = angle_deg
	lamp.spot_range = range_m
	lamp.light_color = Color(1.0, 0.77, 0.49)
	lamp.light_energy = energy
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 48.0
	lamp.distance_fade_length = 32.0


func _attach(root: Node, parent: Node, child: Node, title: String) -> void:
	parent.add_child(child)
	child.name = title
	child.owner = root


func _save_scene(root: Node, path: String) -> void:
	var scene := PackedScene.new()
	var pack_err := scene.pack(root)
	assert(pack_err == OK, "pack failed for %s" % path)
	var save_err := ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_CHANGE_PATH)
	assert(save_err == OK, "save failed for %s" % path)

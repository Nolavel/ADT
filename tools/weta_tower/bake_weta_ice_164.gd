## Offline bake for Weta Workshop 2016 tower (`ice_164`).
## Run after Godot has imported assets/buildings/towers/weta_ice_164.glb:
##   godot --headless -s res://tools/weta_tower/bake_weta_ice_164.gd
extends SceneTree

const GLB_PATH := "res://assets/buildings/towers/weta_ice_164.glb"
const SILHOUETTE_PATH := "res://world/silhouettes/blocks/city/weta_ice_164_silhouette.tscn"
const CONTENT_PATH := "res://world/content/blocks/city/weta_ice_164.tscn"


func _initialize() -> void:
	var packed: PackedScene = load(GLB_PATH)
	if packed == null:
		push_error("bake_weta_ice_164: failed to load %s" % GLB_PATH)
		quit(1)
		return

	var glb_root: Node = packed.instantiate()
	var lod0 := glb_root.find_child("LOD0", true, false) as MeshInstance3D
	var lod1 := glb_root.find_child("LOD1", true, false) as MeshInstance3D
	var lod2 := glb_root.find_child("LOD2", true, false) as MeshInstance3D
	if lod0 == null or lod1 == null or lod2 == null:
		push_error("bake_weta_ice_164: missing LOD0/LOD1/LOD2 in %s" % GLB_PATH)
		glb_root.free()
		quit(1)
		return

	print("[WetaBake] LOD0 AABB=", lod0.mesh.get_aabb(), " surfaces=", lod0.mesh.get_surface_count())
	print("[WetaBake] LOD1 AABB=", lod1.mesh.get_aabb(), " surfaces=", lod1.mesh.get_surface_count())
	print("[WetaBake] LOD2 AABB=", lod2.mesh.get_aabb(), " surfaces=", lod2.mesh.get_surface_count())

	for s_idx in lod0.mesh.get_surface_count():
		var mat := lod0.mesh.surface_get_material(s_idx) as BaseMaterial3D
		if mat == null:
			continue
		if mat.resource_name.begins_with("MeshCut") or mat.resource_name.begins_with("Glow") or mat.resource_name in ["LobbyWarm", "LobbyGlass", "BeaconRed"]:
			print("[WetaBake] mat=", mat.resource_name,
				" transp=", mat.transparency,
				" scissor=", mat.alpha_scissor_threshold,
				" cull=", mat.cull_mode,
				" tex=", mat.albedo_texture != null,
				" emit=", mat.emission_enabled,
				" emit_energy=", mat.emission_energy_multiplier)

	_bake_silhouette(lod2.mesh)
	_bake_content(lod0.mesh, lod1.mesh)

	glb_root.free()
	print("[WetaBake] Baked silhouette + content scenes cleanly.")
	quit(0)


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

	# 4 corner ice pilings for FrozenSea._bind_contacts() ice ridge stamping
	var piling_idx := 0
	for sx in [-21.0, 21.0]:
		for sz in [-21.0, 21.0]:
			_add_box(root, body, "Col_Piling%d" % piling_idx, Vector3(8.0, 22.0, 8.0), Vector3(sx, 9.0, sz))
			piling_idx += 1

	# Main core mass (feeds TowerCores occluder + shaft collision)
	_add_box(root, body, "Col_MainMass", Vector3(44.0, 262.0, 44.0), Vector3(0.0, 151.0, 0.0))

	# Walkable street apron, SW hover-drop pad, lobby deck & entrance canopy
	_add_box(root, body, "Col_Apron", Vector3(58.0, 0.7, 63.0), Vector3(0.0, 0.35, 2.5))
	_add_box(root, body, "Col_DropBay", Vector3(12.5, 0.3, 6.8), Vector3(-21.5, 0.15, 35.0))
	_add_box(root, body, "Col_LobbyFloor", Vector3(54.0, 1.0, 54.0), Vector3(0.0, 20.1, 0.0))
	_add_box(root, body, "Col_Canopy", Vector3(14.4, 1.25, 8.2), Vector3(7.9, 8.2, 27.2))

	# Landable Rooftop Hover-Parking Deck (top at Y = +284.2 m, SE flight approach kept open)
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

	_add_bay_light(root, "BayLight0", Vector3(7.9, 7.2, 27.2), 68.0, 11.0, 14.0)
	_add_bay_light(root, "BayLight1", Vector3(-14.5, 3.2, 27.8), 64.0, 7.5, 10.0)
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

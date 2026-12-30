# Offline contact fixtures for Blender. Run with --script from the Godot project.
extends SceneTree

const SLOTS := { "B1_DryDock7": 0.95, "B2_OpenBay3": 0.95, "B3_MaruyamaSouth3": -3.70 }
const BOX := [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1,
	2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3]


func _initialize() -> void:
	_probe.call_deferred()


func _probe() -> void:
	change_scene_to_file("res://world/world.tscn")
	await scene_changed
	# Let the ways, plates and their static physics shapes enter the space.
	for frame in 150:
		await physics_frame
	var dock_script := load("res://world/ways/dock.gd")
	var sites := {}
	for node: Node3D in root.find_children("*", "Node3D", true, false):
		if node.name in SLOTS and node.get_script() == dock_script:
			sites[node.name] = _capture(node, SLOTS[node.name])
	assert(sites.size() == SLOTS.size())
	var file := FileAccess.open(OS.get_environment("OUT").path_join("landings.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(sites))
	file.close()
	quit()


func _capture(dock: Node3D, slot: float) -> Dictionary:
	var space := dock.get_world_3d().direct_space_state
	var base := dock.global_transform.translated_local(Vector3(0, 0, slot))
	var test := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.5, 3.6, 5.6)
	test.shape = box
	test.transform = base.translated_local(Vector3(-3.4, 1.4, 0))
	test.collision_mask = CollisionLayers.FLOOR | CollisionLayers.WALL
	var hits := space.intersect_shape(test, 256)
	assert(hits.size() < 256)
	var items := []
	for hit in hits:
		var body: CollisionObject3D = hit.collider
		if not body is StaticBody3D:
			continue
		var owner := body.shape_find_owner(hit.shape)
		var shape: Shape3D
		for index in body.shape_owner_get_shape_count(owner):
			if body.shape_owner_get_shape_index(owner, index) == hit.shape:
				shape = body.shape_owner_get_shape(owner, index)
				break
		var local := base.affine_inverse() * body.global_transform * body.shape_owner_get_transform(owner)
		var faces := _triangles(shape, local)
		if not faces.is_empty():
			var kind := "gates" if body.name == &"Gates" else "solid"
			items.append([kind, faces])
	# Do not assume the walking surface coincides with the nominal stop height.
	var point := base * Vector3(-2.25, 0, -0.4)
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.35,
			point - Vector3.UP * 0.35, CollisionLayers.FLOOR)
	var floor_hit := space.intersect_ray(ray)
	assert(not floor_hit.is_empty())
	var floor_y: float = floor_hit.position.y
	print(dock.name, "  floor ", floor_y, "  shapes ", items.size())
	return {"level": floor_y, "offset": floor_y - point.y, "slot": slot, "items": items}


func _triangles(shape: Shape3D, local: Transform3D) -> Array:
	var faces := PackedVector3Array()
	if shape is BoxShape3D:
		for i: int in BOX:
			var corner := Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * 0.5
			faces.append(corner * shape.size)
	elif shape is ConcavePolygonShape3D:
		faces = shape.get_faces()
	else:
		assert(false, "Check new landing collider %s" % shape.get_class())
	var bounds := AABB(Vector3(-6.7, -0.5, -2.9), Vector3(6.7, 3.8, 5.8))
	var result := []
	for i in range(0, faces.size(), 3):
		var a := local * faces[i]
		var b := local * faces[i + 1]
		var c := local * faces[i + 2]
		if bounds.intersects(AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.001)):
			result.append_array([a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z])
	return result

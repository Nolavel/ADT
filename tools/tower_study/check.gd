## Run headless after a bake to verify runtime placements and Gate clearance.
extends SceneTree


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var found := 0
	for block in load("res://data/world_data.tres").blocks:
		if block.id != "landmark" and not CityLayout.HUBS.has(block.id):
			continue
		var key: String = CityLayout.HUBS.get(block.id, "twr_72x72_h3700_rock")
		assert(block.silhouette_scene_path.ends_with("/" + key + "_silhouette.tscn"))
		var shell: Node3D = load(block.silhouette_scene_path).instantiate()
		var detail: Node3D = load(block.content_scene_path).instantiate()
		assert(shell.get_node("Mesh").mesh == detail.get_node("Shared/Mesh").mesh)
		assert(is_equal_approx(shell.get_node("Mesh").mesh.get_aabb().size.y, block.height))
		if block.id == "landmark":
			assert(shell.find_children("*", "Light3D", true, false).is_empty())
			var lamps := detail.find_children("BayLight*", "SpotLight3D", true, false)
			assert(lamps.size() == 4)
			var locations := {}
			for lamp: SpotLight3D in lamps:
				assert(lamp.distance_fade_enabled and not lamp.shadow_enabled)
				assert(lamp.distance_fade_begin + lamp.distance_fade_length <= 80)
				assert((-lamp.basis.z).dot(Vector3.DOWN) > 0.99)
				locations[Vector2(signf(lamp.position.x), signf(lamp.position.z))] = true
			assert(locations.size() == 4)
		detail.free()
		if block.id == "landmark":
			shell.position.x = 200
			root.add_child(shell)
		elif key == "gate":
			root.add_child(shell)
		else:
			shell.free()
		found += 1
	assert(found == 4)
	await physics_frame
	await physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 1.8, 5)
	query.shape = box
	query.collision_mask = CollisionLayers.WALL
	query.motion = Vector3(0, 0, -150)
	for point in [Vector3(0,295,75), Vector3(32.68,295,75), Vector3(0,227,75)]:
		query.transform = Transform3D(Basis.IDENTITY, point)
		var safe := root.world_3d.direct_space_state.cast_motion(query)[0]
		print(point, " safe fraction ", safe)
		assert((safe == 1.0) == (point.y == 295 and point.x == 0))
	# Manifold slot, adjacent ward, exchange hall, furnace and upper bearing.
	for point in [Vector3(200,1100,75), Vector3(223,1100,75), Vector3(200,1240,75),
			Vector3(200,300,75), Vector3(200,2790,75)]:
		query.transform = Transform3D(Basis.IDENTITY, point)
		var clear := root.world_3d.direct_space_state.cast_motion(query)[0] == 1.0
		assert(clear == (point == Vector3(200,1100,75)))
	# Sweep through the entire crown. The portal stays open between the
	# jambs, while the two side wings, lintel and projecting cornice are solid.
	query.motion = Vector3(0, 0, -460)
	for point in [Vector3(200, 3490, 230), Vector3(240, 3490, 230),
			Vector3(160, 3490, 230), Vector3(200, 3614, 230), Vector3(420, 3356, 230)]:
		query.transform = Transform3D(Basis.IDENTITY, point)
		var clear := root.world_3d.direct_space_state.cast_motion(query)[0] == 1.0
		assert(clear == (point == Vector3(200, 3490, 230)))
	print("Hub checks passed")
	quit()

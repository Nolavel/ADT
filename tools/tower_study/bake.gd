## Run from the project root after export.py. All runtime geometry is pre-baked.
extends SceneTree

const CITY := "res://world/%s/blocks/city/"
const ASSETS := "res://world/city_lights/hubs/"
const MAT := "res://assets/tres/tower_facade_%s.tres"
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var extent := PackedVector2Array()
var paint := PackedColorArray()
var lod := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var solid := PackedVector3Array()


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(".godot/tower_faces.tmp"))
	DirAccess.make_dir_recursive_absolute(ASSETS)
	for key: String in data:
		bake(key, data[key])
	quit()


func face(points: PackedVector3Array, finish: int, detail: int, collision: bool) -> void:
	var first := vertices.size()
	var n := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var axis := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.99 else Vector3.RIGHT
	var up := n.cross(axis)
	var coords := PackedVector2Array()
	for point in points:
		coords.append(Vector2(point.dot(axis), point.dot(up)))
	var rect := Rect2(coords[0], Vector2.ZERO)
	for p in coords:
		rect = rect.expand(p)
	for i in points.size():
		vertices.append(points[i])
		normals.append(n)
		uv.append(coords[i] - rect.position)
		extent.append(rect.size)
		paint.append(Color8(4 if n.y < -0.9 and finish != 16 else finish, 0, 0))
	for i in range(1, points.size() - 1):
		for index: int in [0, i + 1, i]:
			for layer in detail + 1:
				lod[layer].append(first + index)
			if collision:
				solid.append(points[index])


func bake(key: String, parts: Array) -> void:
	vertices.clear()
	normals.clear()
	uv.clear()
	extent.clear()
	paint.clear()
	solid.clear()
	for layer: PackedInt32Array in lod:
		layer.clear()
	var fixtures: Array[Vector3] = []
	var piles: Array[AABB] = []
	var navigation: Array[AABB] = []
	for part: Array in parts:
		var points := PackedVector3Array()
		for v: Array in part[3]:
			points.append(Vector3(v[0], v[1], v[2]))
		if part[0] == "Diffuser":
			fixtures.append((points[0] + points[6]) * 0.5)
		var pile: bool = part[0] == "Ice footing"
		if pile or int(part[2]) == 2:
			var box := AABB(points[0],Vector3.ZERO)
			for point in points:
				box = box.expand(point)
			if pile:
				piles.append(box)
			elif box.position.y < 50.0:
				navigation.append(box)
		for indices: Array in part[4]:
			var polygon := PackedVector3Array()
			for i: int in indices:
				polygon.append(points[i])
			face(polygon, int(part[1]), int(part[2]), not pile and (part.size() < 6 or part[5]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = extent
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_INDEX] = lod[0]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.8:lod[1], 3.0:lod[2]})
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(solid)
	shape.backface_collision = true
	save(mesh, ASSETS + key + ".res")
	save(shape, ASSETS + key + "_wall.res")
	mesh = load(ASSETS + key + ".res")
	shape = load(ASSETS + key + "_wall.res")
	print(key, " ", mesh.get_aabb(), " triangles ", lod[0].size()/3, " ", lod[1].size()/3, " ", lod[2].size()/3)
	for ring in ["silhouette", "content"]:
		var root := Node3D.new()
		root.name = key.capitalize()
		if key == "relay":
			root.set_meta(&"beacon_offset", Vector3(-23.52, 0, -5.88))
		elif key == "gate":
			root.set_meta(&"beacon_offset", Vector3(-37.24, 0, 0))
		var bounds := mesh.get_aabb().size
		var summit := key == "twr_72x72_h3700_rock"
		bounds.y -= 30 if summit else 20
		root.set_meta("gbx_size", bounds)
		root.set_meta("gbx_kind", ring)
		root.set_meta("gbx_foundation", "rock" if summit else "ice")
		var parent := root
		if ring == "silhouette":
			var body := StaticBody3D.new()
			attach(root, root, body, "StaticBody3D")
			body.add_to_group("wall", true)
			body.collision_layer = CollisionLayers.WALL
			body.collision_mask = 0
			var collision := CollisionShape3D.new()
			attach(root, body, collision, "Col_Shell")
			collision.shape = shape
			collision.set_meta(&"navigation_boxes", navigation)
			for i in piles.size():
				var pile := CollisionShape3D.new()
				attach(root, body, pile, "Col_Piling%d" % i)
				var box := BoxShape3D.new()
				box.size = piles[i].size
				pile.position = piles[i].get_center()
				pile.shape = box
		else:
			# Streaming hides the silhouette while content is active.
			for i in fixtures.size():
				var lamp := SpotLight3D.new()
				attach(root, root, lamp, "BayLight%d" % i)
				lamp.position = fixtures[i] - Vector3.UP * 0.08
				lamp.rotation_degrees.x = -90
				lamp.spot_angle = 67
				lamp.spot_range = 7
				lamp.light_color = Color(1, 0.77, 0.49)
				lamp.light_energy = 15
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 48
				lamp.distance_fade_length = 32
			parent = Node3D.new()
			attach(root, root, parent, "Shared")
		var front := MeshInstance3D.new()
		attach(root, parent, front, "Mesh")
		front.mesh = mesh
		front.material_override = load(MAT % ring)
		var scene := PackedScene.new()
		var result := scene.pack(root)
		assert(result == OK)
		var path := CITY % "content" + key + ".tscn" if ring == "content" else CITY % "silhouettes" + key + "_silhouette.tscn"
		save(scene, path)
		root.free()


func attach(root: Node, parent: Node, child: Node, title: String) -> void:
	parent.add_child(child)
	child.name = title
	child.owner = root


func save(resource: Resource, path: String) -> void:
	var result := ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_CHANGE_PATH)
	assert(result == OK, path)

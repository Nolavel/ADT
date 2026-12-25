# =============================================================================
# tower_shell.gd — one opaque skin shared by both streaming states of a tower.
# The baked mesh owns the cut-throughs. Only add relief in the setbacks and on
# the blind strips at the corners. Keep the planned flight openings intact.
# =============================================================================
extends RefCounted

const STEEL: int = 7
const OXIDE: int = 8
const SCREEN: int = 9
const GLASS: int = 10
const TRANSFER: int = 11

var _points: PackedVector3Array
var _normals: PackedVector3Array
var _uv: PackedVector2Array
var _extent: PackedVector2Array
var _colors: PackedColorArray
var _indices: PackedInt32Array
var _cache: Dictionary[String, ArrayMesh] = {}
var _crowns: Dictionary[String, Array] = {}
var _walks: Array[float] = []
var _unit: Array = BoxMesh.new().get_mesh_arrays()


## Ring 0 already has a closed, collision-tested mass behind each skin. Use
## its actual setbacks instead of reproducing the city generator's ratios.
func fit(tower: Node3D, id: String, base_y: float) -> void:
	if tower.get_meta(&"gbx_kind", "") != "silhouette":
		return
	var body := tower.get_node_or_null("StaticBody3D") as StaticBody3D
	var front := tower.get_node_or_null("Mesh") as MeshInstance3D
	if body == null or front == null or not body.has_node("Col_TechBand"):
		return
	var family := 3 if id == "landmark" else int(id.hash() % 3)
	var key := "%s/%d" % [tower.scene_file_path, family]
	var size: Vector3 = tower.get_meta(&"gbx_size")
	_walks.clear()
	for level: float in [WorldSystems.MANIFOLD_LEVEL, WorldSystems.GLARE_LEVEL]:
		var local_y := level - base_y
		if local_y > 0.0 and local_y < size.y:
			_walks.append(local_y)
			key += "/%.4f" % local_y
	if not _cache.has(key):
		var band := body.get_node("Col_TechBand") as CollisionShape3D
		var spire := body.get_node_or_null("Col_CrownSpire") as CollisionShape3D
		var roof := size.y
		if spire != null:
			roof -= (spire.shape as BoxShape3D).size.y
		var half := (band.shape as BoxShape3D).size.y * 0.5
		var deck := body.get_node_or_null("Col_TransferDeck") as CollisionShape3D
		var foot := 0.0
		if deck != null:
			foot = deck.position.y + (deck.shape as BoxShape3D).size.y * 0.5
		_crowns[key] = []
		_cache[key] = _skin(front.mesh, size, band.position.y - half,
				band.position.y + half, roof, family, foot, _crowns[key])
	# Hovers can reach the roofs. The big fins stay solid even in the
	# cheapest LOD, using the tower's existing body and shared shapes.
	for solid: Dictionary in _crowns[key]:
		var owner_id := body.create_shape_owner(body)
		body.shape_owner_set_transform(owner_id, solid.at)
		body.shape_owner_add_shape(owner_id, solid.shape)
	front.mesh = _cache[key]
	front.set_meta(&"fitted_skin", true)


func _skin(source: Mesh, size: Vector3, low: float, high: float, roof: float,
		family: int, foot: float, crown: Array) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	_points = arrays[Mesh.ARRAY_VERTEX]
	_normals = arrays[Mesh.ARRAY_NORMAL]
	_uv = arrays[Mesh.ARRAY_TEX_UV]
	_extent = arrays[Mesh.ARRAY_TEX_UV2]
	_colors = arrays[Mesh.ARRAY_COLOR]
	_indices = arrays[Mesh.ARRAY_INDEX]
	# Transfer deck sides were unclassified in the baked mesh. Tag only the
	# vertical faces below the wall. Leave the underside lights and piles alone.
	if foot > 0.0:
		for i: int in _points.size():
			if _colors[i].r8 == 0 and absf(_normals[i].y) < 0.1 and _points[i].y <= foot + 0.01:
				_colors[i] = Color8(TRANSFER, 0, 0)
	var width := size.x
	var rise := high - low
	var top := size.y - roof
	var landmark := family == 3
	# Different roof lines against the fog. The centreline of the beacon
	# remains clear. Caps are inside the width and height of this tower.
	if top > 0.0:
		var count := family + 1
		for i: int in count:
			var t := float(i) / count
			var yaw := Basis(Vector3.UP, TAU * t + PI * 0.5 * family)
			var h := top * (0.76 - 0.18 * i if not landmark else 0.84)
			var radius := width * 0.225
			_fin(crown, Vector3(width * 0.16, h, width * 0.19),
					yaw * Vector3(0, roof + h * 0.5, radius), STEEL, yaw)
			_fin(crown, Vector3(width * 0.165, h * 0.46, width * 0.075),
					yaw * Vector3(0, roof + h * 0.23, width * 0.35), SCREEN, yaw)
		# Occupied roof plant sits against the central spire. Keep the
		# outer corner on the supporting slab and the beacon unobstructed.
		if not landmark:
			var turn := Basis(Vector3.UP, PI * 0.5 * family)
			var step_height := top * (0.26 + 0.12 * family)
			_fin(crown, Vector3(width * 0.50, step_height, width * 0.265),
					turn * Vector3(width * 0.08, roof + step_height * 0.5, -width * 0.24),
					SCREEN, turn)
			if family != 0:
				_fin(crown, Vector3(width * 0.26, step_height * 0.42, width * 0.21),
						turn * Vector3(width * 0.18, roof + step_height * 1.21, -width * 0.22),
						STEEL, turn)
	var skyline := _indices.duplicate()
	# Transfer floors. Opposing uprights carry the upper mass through the
	# machinery storeys. The centre is left open for the dark louvre bank.
	for q: int in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		var count := 2 if family == 0 or landmark else 1
		for i: int in count:
			var x := (0.28 if i == 0 else -0.28) * width
			var depth := 0.05 * width
			var h := rise * (0.88 if family == 2 else 1.0)
			_box(Vector3(width * 0.155, h, depth),
					turn * Vector3(x, low + h * 0.5, width * 0.462),
					OXIDE if family == 1 else STEEL, turn)
	# Service bands wrap the return at a setback but never enter a portal.
	for t: float in [0.09, 0.89]:
		var h := clampf(rise * 0.085, 1.5, 6.0)
		_box(Vector3(width * 0.98, h, width * 0.98),
				Vector3(0, low + rise * t, 0), SCREEN if t < 0.5 else STEEL)
	for q: int in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		var side := -1.0 if (family + q) % 2 == 0 else 1.0
		# TowerPortals leaves 4.5 m of solid corner, including its 1.5 m frame.
		var upper := (roof - high) * (0.88 if family == 0 else 0.55)
		_box(Vector3(2.35, upper, 1.75),
				turn * Vector3(side * (0.39 * width - 1.4), high + upper * 0.5,
				width * 0.39 + 0.8), GLASS, turn)
		# The Manifold apron runs along the main wall. Keep all lower
		# cladding within 18 cm of it, including the return at the foot.
		var mast := (low - foot) * (0.90 if family == 1 else 0.64)
		_box(Vector3(2.55, mast, 0.18),
				turn * Vector3(side * (0.5 * width - 1.5), low - mast * 0.5,
				width * 0.5 + 0.06), STEEL if family == 0 else OXIDE, turn)
	var middle := _indices.duplicate()
	# Narrow reveals belong only to the close mesh.
	for q: int in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		for end: float in [-1.0, 1.0]:
			var x := end * (width * 0.5 - 1.38)
			var h := minf(86.0, (low - foot) * 0.45)
			_box(Vector3(1.86, h, 0.14),
					turn * Vector3(x, foot + 7.0 + h * 0.5, width * 0.5 + 0.04), SCREEN, turn)
			_box(Vector3(2.24, 1.6, 0.22),
					turn * Vector3(x, foot + 8.0, width * 0.5 + 0.07), OXIDE, turn)
	arrays[Mesh.ARRAY_VERTEX] = _points
	# Baked tangents only cover the original vertices. This shader samples no normal map.
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _extent
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.42: middle, 1.8: skyline})
	return mesh


func _fin(crown: Array, size: Vector3, at: Vector3, finish: int, turn: Basis) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	crown.append({"shape": shape, "at": Transform3D(turn, at)})
	_emit_box(size, at, finish, turn)


func _box(size: Vector3, at: Vector3, finish: int, basis: Basis = Basis.IDENTITY) -> void:
	# The walk follows the actual wall at each altitude, including setbacks.
	# Stop the upright below the slab and resume above the door canopy.
	var bottom := at.y - size.y * 0.5
	var top := at.y + size.y * 0.5
	for walk: float in _walks:
		if bottom >= walk + 5.0 or top <= walk - 1.5:
			continue
		var cut := walk - 1.5
		if cut - bottom > 0.01:
			_emit_box(Vector3(size.x, cut - bottom, size.z),
					Vector3(at.x, (bottom + cut) * 0.5, at.z), finish, basis)
		bottom = walk + 5.0
	if top - bottom > 0.01:
		_emit_box(Vector3(size.x, top - bottom, size.z),
				Vector3(at.x, (bottom + top) * 0.5, at.z), finish, basis)


func _emit_box(size: Vector3, at: Vector3, finish: int, basis: Basis) -> void:
	var first := _points.size()
	var corners: PackedVector3Array = _unit[Mesh.ARRAY_VERTEX]
	var directions: PackedVector3Array = _unit[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = _unit[Mesh.ARRAY_INDEX]
	for i: int in corners.size():
		var n := directions[i]
		var v := corners[i] * size
		var p := v + size * 0.5
		_points.append(at + basis * v)
		_normals.append(basis * n)
		_colors.append(Color8(finish, 0, 0))
		if absf(n.y) > 0.5:
			_uv.append(Vector2(p.x, p.z))
			_extent.append(Vector2(size.x, size.z))
		elif absf(n.x) > 0.5:
			_uv.append(Vector2(p.z, p.y))
			_extent.append(Vector2(size.z, size.y))
		else:
			_uv.append(Vector2(p.x, p.y))
			_extent.append(Vector2(size.x, size.y))
	for i: int in indices:
		_indices.append(first + i)


## One stationary occluder for all opaque tower cores. The collider baker
## already split each wall at every flight portal. Leave those openings,
## everything below an ice deck and the space above a roof entirely empty.
## Inset the proxy to keep it behind the visible surface at grazing angles.
func make_occluder(parent: Node3D) -> OccluderInstance3D:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var unit: PackedVector3Array = _unit[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = _unit[Mesh.ARRAY_INDEX]
	for tower: Node in parent.get_children():
		if tower.get_meta(&"gbx_kind", "") != "silhouette":
			continue
		var body := tower.get_node_or_null("StaticBody3D") as StaticBody3D
		if body == null:
			continue
		for child: Node in body.get_children():
			var shape := child as CollisionShape3D
			if shape == null or not shape.shape is BoxShape3D:
				continue
			if not (shape.name.begins_with("Col_MainMass") or shape.name.begins_with("Col_UpperMass")):
				continue
			var size := (shape.shape as BoxShape3D).size - Vector3.ONE * 0.8
			if minf(size.x, minf(size.y, size.z)) < 2.0:
				continue
			var first := vertices.size()
			var relative := parent.global_transform.affine_inverse() * shape.global_transform
			for point in unit:
				vertices.append(relative * (point * size))
			for i in order:
				indices.append(first + i)
	if indices.is_empty():
		return null
	var solid := ArrayOccluder3D.new()
	solid.set_arrays(vertices, indices)
	var instance := OccluderInstance3D.new()
	instance.name = "TowerCores"
	instance.occluder = solid
	parent.add_child(instance)
	return instance

extends Node3D

# Caldera's last climb. Local +Z follows the feeder, +X is the lodging side.
# Two slopes meet at a level door landing. The pump divides the upper street
# into a public approach and a narrow, sight-blocked path by the shutters.
# Batch the masonry by finish. Keep the collision volumes independent of trim.

const INK := Color("202d35")
const IRON := Color("384856")
const TEAL := Color("386064")
const CHALK := Color("c7baa1")
const RUST := Color("a44531")
const PAINT := Color("edac45")
const AMBER := Color("ffba67")
const ICE := Color("8ce5df")
const LANDING: float = 133.9
const PLATFORM: float = 138.7722
const WIDTH: float = 12.0

var _batches: Dictionary[Color, SurfaceTool] = {}
var _walls := StaticBody3D.new()
var _floor := StaticBody3D.new()


func _ready() -> void:
	_walls.name = "StreetWalls"
	_walls.collision_layer = CollisionLayers.WALL
	_walls.collision_mask = 0
	_walls.add_to_group(&"wall")
	add_child(_walls)
	_floor.name = "Walkway"
	_floor.collision_layer = CollisionLayers.FLOOR
	_floor.collision_mask = 0
	_floor.add_to_group(&"floor")
	add_child(_floor)
	# Both ends run into the hill. Short of it the slab is a ledge: one can step
	# off it but not back on, and neither can a patrol called to the street.
	_grade(-17.5, 123.3, 9.0, LANDING)
	_grade(9.0, LANDING, 13.0, LANDING)
	_grade(13.0, LANDING, 32.0, PLATFORM)
	# A little under the station's platform, or the two tops flicker.
	_grade(32.0, PLATFORM - 0.03, 40.5, PLATFORM - 0.03)
	# Where no building closes the side. A navmesh takes a kerb of half a metre
	# for a step, and whoever follows it walks against the slab for good. Outside
	# the slab: beside the station there is just room to pass.
	_barrier(-6.15, -17.5, 123.3, -7.5, 127.3)
	_barrier(6.15, -17.5, 123.3, -6.5, 127.7)
	_barrier(-6.15, 33.4, PLATFORM, 39.5, PLATFORM)
	_barrier(6.15, 30.4, 138.36, 32.0, PLATFORM)
	_barrier(6.15, 32.0, PLATFORM, 39.5, PLATFORM)
	_rooms()
	_works()
	_pump()
	_crossing()
	for color: Color in _batches:
		var mesh := MeshInstance3D.new()
		mesh.name = "Finish_" + color.to_html(false)
		mesh.mesh = _batches[color].commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.86 if color == CHALK else 0.65
		if color == AMBER or color == ICE:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = 2.3
		mesh.material_override = mat
		mesh.visibility_range_end = 480.0
		add_child(mesh)
	_batches.clear()


func _grade(z0: float, y0: float, z1: float, y1: float) -> void:
	var slope := Basis(Vector3.RIGHT, -atan2(y1 - y0, z1 - z0))
	var length := Vector2(y1 - y0, z1 - z0).length()
	var centre := Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var slab := Vector3(WIDTH, 0.6, length)
	_box(centre - slope.y * 0.3, slab, IRON, slope, _floor)
	# Flush seams and a worn ochre boarding stripe follow the walking surface.
	for x: float in [-4.8, -4.4, 3.8, 4.2]:
		_box(centre + Vector3(x, 0, 0), Vector3(0.09, 0.025, length), INK, slope)
	var count := maxi(1, roundi(length / 2.0))
	for i: int in count:
		var at := centre + slope.z * length * ((float(i) + 0.5) / count - 0.5)
		_box(at, Vector3(WIDTH, 0.014, 0.035), INK, slope)
		_box(at + Vector3(1.65, 0, 0), Vector3(0.13, 0.025, 1.3), PAINT, slope)
		for x: float in [-4.6, 4.0]:
			for j: int in 4:
				_box(at + Vector3(x, 0, 0) + slope.z * (j * 0.14),
						Vector3(0.36, 0.02, 0.065), INK, slope)


func _barrier(x: float, z0: float, y0: float, z1: float, y1: float) -> void:
	var slope := Basis(Vector3.RIGHT, -atan2(y1 - y0, z1 - z0))
	var length := Vector2(y1 - y0, z1 - z0).length()
	var foot := Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	_box(foot + slope.y * 0.45, Vector3(0.3, 1.0, length), IRON, slope, _walls)
	_box(foot + slope.y * 0.98, Vector3(0.38, 0.07, length), PAINT, slope)


func _rooms() -> void:
	# Room 1 is a real LodgingRoom, centre (10, LANDING, 11), door facing -X.
	_box(Vector3(10, 129.8, 11), Vector3(8, 7.8, 8), TEAL, Basis.IDENTITY, _walls)
	_box(Vector3(10, 143.7, 11), Vector3(8.4, 13.6, 9), RUST, Basis.IDENTITY, _walls)
	_box(Vector3(10, 139.5, 0), Vector3(8, 29, 13), TEAL, Basis.IDENTITY, _walls)
	_box(Vector3(11, 145, 23), Vector3(10, 39, 15), INK, Basis.IDENTITY, _walls)
	for storey: int in 4:
		var h := 137.1 + 3.3 * storey
		_box(Vector3(5.6, h, 10.9), Vector3(1.3, 0.28, 9.4), IRON)
		_box(Vector3(5.66, h + 1.64, 11), Vector3(0.35, 1.86, 8.8), CHALK)
		for pane: int in 7:
			var z := 7.5 + 1.16 * pane
			_box(Vector3(5.43, h + 1.67, z), Vector3(0.16, 1.38, 1.02), INK)
			if (pane + storey * 3) % 5 == 1:
				_box(Vector3(5.34, h + 1.6, z), Vector3(0.04, 0.93, 0.91), AMBER)
		for i: int in 5:
			_box(Vector3(5.03, h + 0.59, 7 + i * 2), Vector3(0.09, 1.1, 0.09), INK)
		_box(Vector3(5.03, h + 1.1, 11), Vector3(0.09, 0.1, 8.3), INK)
	for z: float in [6.5, 15.6, 20.0, 27.0]:
		_box(Vector3(5.8, 142, z), Vector3(0.72, 23, 0.6), IRON)
		_box(Vector3(5.38, 143, z), Vector3(0.18, 18, 0.28), RUST)
	for z: float in [9.88, 12.12]:
		_box(Vector3(5.86, 135.3, z), Vector3(0.36, 2.8, 0.2), RUST)
	_box(Vector3(5.1, 136.83, 11), Vector3(2.7, 0.28, 6.2), TEAL)
	_box(Vector3(3.8, 136.82, 11), Vector3(0.15, 0.14, 6.16), PAINT)
	_box(Vector3(4.27, 136.66, 11), Vector3(0.22, 0.07, 3.1), AMBER)
	for h: float in [137.3, 141.1]:
		_box(Vector3(5, h, 8.96), Vector3(2.1, 0.17, 0.25), IRON)
	# Heat exchanger on the blank return of the lodging block.
	_box(Vector3(5.92, 133.2, 2.35), Vector3(0.24, 3.4, 4.7), IRON)
	_box(Vector3(5.76, 133.4, 2.35), Vector3(0.12, 2.12, 4.36), INK)
	for i: int in 10:
		_box(Vector3(5.66, 132.5 + i * 0.19, 2.35), Vector3(0.19, 0.075, 4.2), TEAL)
	for z: float in [0.22, 1.64, 4.48]:
		_box(Vector3(5.55, 133.4, z), Vector3(0.1, 2.15, 0.08), IRON)
	_box(Vector3(5.6, 134.79, 2.35), Vector3(0.78, 0.2, 4.78), RUST)
	_box(Vector3(5.32, 134.65, 2.35), Vector3(0.14, 0.08, 2.55), ICE)
	_light(Vector3(4.85, 134.24, 2.35), ICE, 5.8, 2.2)
	_box(Vector3(4.0, 139.1, 8.8), Vector3(1.78, 4.6, 0.36), INK)
	_box(Vector3(4.0, 139.1, 8.59), Vector3(1.57, 4.39, 0.1), RUST)
	_sign("R\nO\nO\nM\nS", Vector3(4.0, 139.1, 8.52), 0.011, AMBER)
	_light(Vector3(4.6, 135.97, 11), AMBER, 5.4, 3.6)
	_light(Vector3(10, 136.35, 11), AMBER, 6.0, 2.6)
	# The bed mesh coincides with the existing sleep interaction target.
	_box(Vector3(12.5, 134.15, 8.5), Vector3(1.1, 0.48, 2.2), INK)
	_box(Vector3(12.5, 134.5, 8.5), Vector3(1.08, 0.22, 2.17), TEAL)
	_box(Vector3(12.5, 134.7, 7.8), Vector3(0.89, 0.18, 0.46), CHALK)


func _works() -> void:
	for bay: int in 3:
		var z := 0.0 if bay == 0 else 20.0 + 9.0 * (bay - 1)
		var top := 150.0 + 6.3 * bay
		var lip := 134.7 if bay == 0 else 139.3 + 1.9 * (bay - 1)
		var depth := 15.0 if bay == 0 else 8.9
		_box(Vector3(-11, (top + 124) / 2, z), Vector3(10, top - 124, depth),
				TEAL if bay != 1 else RUST, Basis.IDENTITY, _walls)
		_box(Vector3(-5.91, lip - 2.2, z), Vector3(0.28, 4.4, depth - 0.7), INK)
		for rib: int in 14:
			_box(Vector3(-5.73, lip - 4.2 + 0.29 * rib, z),
					Vector3(0.1, 0.205, depth - 1.1), IRON)
		_box(Vector3(-5.34, lip, z), Vector3(2, 0.34, depth), INK)
		_box(Vector3(-4.31, lip, z), Vector3(0.08, 0.19, depth), RUST)
		_box(Vector3(-4.72, lip - 0.2, z), Vector3(0.25, 0.09, depth * 0.57), ICE)
		for j: int in 3:
			var h := lip + 2.1 + 3.7 * j
			_box(Vector3(-5.8, h, z), Vector3(0.68, 2.35, depth - 1.1), IRON)
			_box(Vector3(-5.4, h, z), Vector3(0.15, 1.76, depth - 1.5), INK)
			for n: int in 5:
				_box(Vector3(-5.25, h - 0.7 + n * 0.32, z),
						Vector3(0.4, 0.12, depth - 1.5), TEAL, Basis(Vector3.BACK, -0.4))
		for side: float in [-1.0, 1.0]:
			var post := Vector3(-5.87, lip + 3.5, z + side * (depth / 2.0 - 0.32))
			_box(post, Vector3(0.69, 17, 0.51), INK)
			_box(post + Vector3(0.36, -4.7, 0), Vector3(0.12, 1.75, 0.53), PAINT)
	_light(Vector3(-4.1, 138.32, 19.2), ICE, 6.2, 3.3)
	# Power and water cross the lane at different heights.
	for i: int in 4:
		var a := Vector3(-6, 139.0 + i * 0.36, 6.0 + i * 0.18)
		var b := Vector3(6, 141.0, 4.4 + i * 0.37)
		var last := a
		for k: int in range(1, 13):
			var t := float(k) / 12.0
			var next := a.lerp(b, t) - Vector3.UP * t * (1.0 - t) * (6.1 - 0.74 * i)
			_beam(last, next, 0.062 if i > 0 else 0.12, INK)
			last = next


func _pump() -> void:
	# This enclosure actually blocks sight rays. Both routes remain open.
	_box(Vector3(-1.85, 135.43, 21.0), Vector3(2.3, 5, 6.3), TEAL, Basis.IDENTITY, _walls)
	_box(Vector3(-1.85, 138, 21.0), Vector3(2.62, 0.25, 6.6), INK)
	_box(Vector3(-1.85, 137.55, 21.0), Vector3(2.36, 0.37, 6.38), PAINT)
	_box(Vector3(-1.85, 136.58, 17.8), Vector3(1.87, 1.31, 0.12), INK)
	for i: int in 6:
		_box(Vector3(-1.85, 136.05 + i * 0.19, 17.69), Vector3(1.72, 0.083, 0.18), IRON)
	for z: float in [18.1, 20.1, 22.1, 23.9]:
		_box(Vector3(-1.85, 136.4, z), Vector3(2.43, 3.2, 0.12), INK)
	_box(Vector3(-1.9, 138.36, 21), Vector3(1.63, 0.53, 4.1), IRON)


func _crossing() -> void:
	_box(Vector3(0, 144.1, 25), Vector3(14.0, 2.8, 3.8), TEAL, Basis.IDENTITY, _walls)
	_box(Vector3(0, 144.2, 23), Vector3(12.4, 1.53, 0.2), INK)
	for pane: int in 14:
		_box(Vector3(-5.52 + 0.85 * pane, 144.22, 22.87),
				Vector3(0.73, 1.17, 0.09), AMBER if pane in [1, 2, 6, 7, 8, 12] else IRON)
	for h: float in [142.57, 145.56]:
		_box(Vector3(0, h, 25), Vector3(13, 0.36, 4.27), INK)
	for x: float in [-5.3, 5.3]:
		_beam(Vector3(x, 140.12, 24), Vector3(x * 0.52, 142.63, 24), 0.47, RUST)
	_box(Vector3(0.7, 141.62, 23.1), Vector3(7.4, 1.55, 0.32), INK)
	_box(Vector3(-2.04, 141.62, 22.92), Vector3(1.84, 1.44, 0.06), TEAL)
	_sign("01", Vector3(-2.04, 141.62, 22.86), 0.016, ICE)
	_sign("CALDERA", Vector3(1.62, 141.62, 22.9), 0.015, CHALK)
	_box(Vector3(0, 142.29, 25), Vector3(6, 0.14, 0.41), AMBER)
	_light(Vector3(0, 141.4, 25), AMBER, 8.4, 5.5)


func _sign(text: String, at: Vector3, scale_m: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = scale_m
	label.outline_size = 0
	label.line_spacing = -10
	label.modulate = tint
	label.position = at
	label.rotation.y = PI
	label.visibility_range_end = 120
	add_child(label)


func _light(at: Vector3, tint: Color, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 65
	lamp.distance_fade_length = 15
	add_child(lamp)


func _beam(a: Vector3, b: Vector3, w: float, color: Color) -> void:
	var basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
	_box((a + b) * 0.5, Vector3(w, w, a.distance_to(b)), color, basis)


func _box(at: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY,
		body: StaticBody3D = null) -> void:
	if not _batches.has(color):
		_batches[color] = SurfaceTool.new()
	var box := BoxMesh.new()
	box.size = size
	var placement := Transform3D(basis, at)
	_batches[color].append_from(box, 0, placement)
	if body != null:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		collider.transform = placement
		body.add_child(collider)

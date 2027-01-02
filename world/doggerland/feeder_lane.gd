extends Node3D

# Caldera's last climb. Local +Z follows the feeder, +X is the lodging side.
# Two slopes meet at a level door landing. The pump divides the upper street
# into a public approach and a narrow, sight-blocked path by the shutters.
# Batch the masonry by finish. Keep the collision volumes independent of trim.

const PAINT_SHADER := preload("res://vfx/shaders/caldera_paint.gdshader")
const DECK := Color("56626b")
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
## Metres from the middle of the lane. The shader keeps it wet there.
const DRAIN: float = 5.35
const ARROWS: float = 1.65

var _batches: Dictionary[Color, SurfaceTool] = {}
var _walls := StaticBody3D.new()
var _floor := StaticBody3D.new()


func _ready() -> void:
	set_meta(Underfoot.META, Underfoot.STONE)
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
	_join_the_road()
	_rooms()
	_reception()
	_service_lines()
	_works()
	_pump()
	_crossing()
	var vending := VendingMachine.new()
	vending.position = Vector3(5.30, LANDING, 9.25)
	vending.rotation.y = -PI * 0.5
	add_child(vending)
	for color: Color in _batches:
		var mesh := MeshInstance3D.new()
		mesh.name = "Finish_" + color.to_html(false)
		mesh.mesh = _batches[color].commit()
		if color == AMBER or color == ICE:
			var light_strip := StandardMaterial3D.new()
			light_strip.albedo_color = color
			light_strip.emission_enabled = true
			light_strip.emission = color
			light_strip.emission_energy_multiplier = 2.3
			mesh.material_override = light_strip
		else:
			var mat := ShaderMaterial.new()
			mat.shader = PAINT_SHADER
			mat.set_shader_parameter("tint", color)
			mat.set_shader_parameter("pavement", color == DECK)
			mat.set_shader_parameter("enamel", color == PAINT or color == RUST)
			mesh.material_override = mat
		mesh.visibility_range_end = 480.0
		add_child(mesh)
	_batches.clear()


## Face the street past bridge 01. Clear the tube stand behind the chase camera.
func coupe_berth() -> Transform3D:
	var apron := global_transform.translated_local(Vector3(-2.96, PLATFORM - 0.03, 34.80))
	return apron.rotated_local(Vector3.UP, deg_to_rad(-11.0))


func _grade(z0: float, y0: float, z1: float, y1: float) -> void:
	var slope := Basis(Vector3.RIGHT, -atan2(y1 - y0, z1 - z0))
	var length := Vector2(y1 - y0, z1 - z0).length()
	var centre := Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var slab := Vector3(WIDTH, 0.6, length)
	_box(centre - slope.y * 0.3, slab, DECK, slope, _floor)
	# People walk here and nothing drives: gutters at the foot of the walls, with a
	# grating now and then, and worn ochre arrows up to the station.
	for x: float in [-DRAIN, DRAIN]:
		_box(centre + Vector3(x, 0, 0), Vector3(0.24, 0.025, length), INK, slope)
	var count := maxi(1, roundi(length / 4.0))
	for i: int in count:
		var at := centre + slope.z * length * ((float(i) + 0.5) / count - 0.5)
		for side: float in [-1.0, 1.0]:
			_box(at + Vector3(ARROWS + side * 0.24, 0, 0), Vector3(0.15, 0.025, 0.78), PAINT,
					slope * Basis(Vector3.UP, -side * 0.72))
			for j: int in 5:
				_box(at + Vector3(side * DRAIN, 0, 0) + slope.z * (j * 0.16),
						Vector3(0.42, 0.03, 0.07), IRON, slope)


## At the lower end one walks from the slab onto the road. The navmesh has a step of more than a body climbs there, and
## whoever ran after somebody went the other way round the hill.
func _join_the_road() -> void:
	var link := NavigationLink3D.new()
	link.name = "DownTheRoad"
	link.start_position = Vector3(0.0, 124.2, -15.2)
	link.end_position = Vector3(0.0, 122.4, -20.8)
	add_child(link)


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


func _reception() -> void:
	# The public face of the night desk. Leave the two-metre entry clear.
	for z: float in [8.52, 13.48]:
		_box(Vector3(5.84, 134.31, z), Vector3(0.15, 0.79, 2.56), TEAL)
		_box(Vector3(5.75, 134.7, z), Vector3(0.18, 0.06, 2.58), RUST)
	_box(Vector3(5.82, 135.38, 13.47), Vector3(0.24, 1.28, 2.12), INK)
	_box(Vector3(5.68, 135.4, 13.46), Vector3(0.08, 0.92, 1.83), TEAL)
	for i: int in 8:
		var z := 12.7 + i * 0.214
		_box(Vector3(5.62, 135.4, z), Vector3(0.08, 0.89, 0.028), IRON)
	_box(Vector3(5.54, 134.92, 13.45), Vector3(0.67, 0.105, 2.15), RUST)
	_box(Vector3(5.51, 135.93, 13.45), Vector3(0.12, 0.055, 1.87), AMBER)
	# Paper notices layered under the house number.
	_box(Vector3(5.76, 135.36, 8.52), Vector3(0.19, 1.28, 1.45), IRON)
	for i: int in 5:
		var h := 135.34 + 0.22 * sin(i * 1.9)
		_box(Vector3(5.648 - 0.012 * i, h, 8.06 + 0.23 * i), Vector3(0.012, 0.47, 0.32),
				CHALK if i % 3 != 1 else PAINT, Basis(Vector3.RIGHT, 0.2 * sin(i * 2.6)))
	# The back of the room is visible all the way from the opposite shutter.
	_box(Vector3(13.86, 134.44, 11), Vector3(0.11, 1.05, 7.75), TEAL)
	_box(Vector3(13.77, 134.96, 11), Vector3(0.15, 0.08, 7.75), RUST)
	_box(Vector3(13.76, 135.67, 10.96), Vector3(0.19, 1.02, 2.8), INK)
	for i: int in 6:
		_box(Vector3(13.6, 135.32 + i * 0.145, 10.96), Vector3(0.14, 0.08, 2.55),
				IRON, Basis(Vector3.BACK, -0.42))
	_box(Vector3(13.54, 136.23, 10.96), Vector3(0.13, 0.09, 2.55), AMBER)
	_box(Vector3(12.5, 134.63, 9.08), Vector3(1.12, 0.13, 0.82), RUST)
	_box(Vector3(12.5, 134.7, 8.77), Vector3(1.12, 0.045, 0.12), PAINT)


func _service_lines() -> void:
	# Feed and return risers fixed to the two gate piers.
	for side: float in [-1.0, 1.0]:
		var x := 5.12 * side
		var z := 6.27 if side > 0 else 7.01
		for j: int in 2:
			var pipe_x := x - side * 0.29 * j
			var r := 0.22 if j == 0 else 0.12
			_box(Vector3(pipe_x, 140.3, z), Vector3(r, 16, r), RUST if j == 0 else IRON)
		for h: float in [133.41, 133.69, 135.62, 138.2, 141.5, 144.9]:
			_box(Vector3(x + 0.21 * side, h, z), Vector3(0.98, 0.14, 0.32), IRON)
		_box(Vector3(x, 133.01, z), Vector3(0.29, 0.47, 0.3), PAINT)
	# Worn safety band on the shutter, terminating above the ramp.
	for i: int in 3:
		_box(Vector3(-5.665, 133.11 + i * 0.29, 2.1), Vector3(0.045, 0.19, 8.4),
				RUST if i == 0 else PAINT)
	_box(Vector3(-5.49, 133.52, 5.31), Vector3(0.32, 1.6, 0.81), INK)
	_box(Vector3(-5.28, 133.52, 5.31), Vector3(0.13, 1.44, 0.71), TEAL)
	_box(Vector3(-5.2, 133.93, 5.31), Vector3(0.055, 0.1, 0.45), ICE)
	# One oblique pool gives people crossing the street a moving ground shadow.
	var lamp := SpotLight3D.new()
	lamp.name = "ShutterLight"
	add_child(lamp)
	lamp.position = Vector3(-4.52, 134.37, 2.25)
	lamp.look_at(to_global(Vector3(0.4, 130.5, 0.1)))
	lamp.light_color = ICE
	lamp.light_energy = 4.8
	lamp.spot_range = 11.5
	lamp.spot_angle = 51.0
	lamp.shadow_enabled = true
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 26.0
	lamp.distance_fade_shadow = 19.0
	lamp.distance_fade_length = 6.0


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
	# A lit notice case faces the open side opposite the pump.
	_box(Vector3(5.89, 136.89, 18.2), Vector3(0.26, 1.86, 2.78), TEAL)
	_box(Vector3(5.71, 136.89, 18.2), Vector3(0.13, 1.55, 2.46), INK)
	for i: int in 4:
		_box(Vector3(5.62, 137.26 - i * 0.25, 18.2), Vector3(0.04, 0.07, 1.9),
				CHALK if i > 0 else PAINT)
	_box(Vector3(5.6, 137.67, 18.2), Vector3(0.26, 0.1, 2.38), AMBER)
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
	add_child(Hum.new(&"pump", Vector3(-1.85, 136.5, 17.6)))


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

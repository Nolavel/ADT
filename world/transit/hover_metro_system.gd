# =============================================================================
# hover_metro_system.gd — HoverMetroSystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for Blackrock's levitating
# public transit metro across the 10 x 10 x 4 km city.
#
# Three lines aligned with Claude Code's transit-finger layout (city_layout.gd):
#   - Line 1 (Ice Ring, Y = 92 m, r = 1650 m): 2 counter-rotating trains linking
#     the 5 active finger gateways and Kowloon walled quarter.
#   - Line 2 (Axis Express, Y = 115 m, NE Finger 5, r = 650..4350 m): 2 shuttle
#     trains running the Kenzo Tange spine out to the sea skyline.
#   - Line 3 (Manifold Sky Ring, Y = 1650 m, r = 1150 m): 2 trains sweeping
#     between skyscrapers above the lower fog deck.
#
# All trains are lightweight kinematic 4-car articulated meshes (steel hull,
# ochre transit stripe, cyan thrust nacelles — docs/3D_ART_BIBLE.md §4) with
# zero per-car OmniLight3D nodes. Guideway pylon markers render in ONE MultiMesh.
# =============================================================================
class_name HoverMetroSystem
extends Node3D

const SUMMIT_XZ: Vector2 = Vector2(-2.426, 37.574)
const SPOKE_COUNT: int = 6
const AXIS_FINGER: int = 5

const CARS_PER_TRAIN: int = 4
const CAR_SPACING: float = 19.5
const STATION_DWELL_SEC: float = 4.0
## Least height of a track over the ground: above the tubes, which keep 10 m.
const TRACK_CLEARANCE: float = 30.0
## Beyond this a car is its hull, windows and lamps; every part is a draw call.
const DETAIL_RANGE: float = 500.0
const STATION_STOP_WINDOW: float = 14.0

var _lines: Array[Dictionary] = []
var _trains: Array[Dictionary] = []


func _ready() -> void:
	name = "HoverMetroSystem"
	_define_lines()
	_build_guideway_pylons()
	_build_trains()
	print("[HoverMetroSystem] Ready: %d lines, %d trains" % [_lines.size(), _trains.size()])


func _process(delta: float) -> void:
	for tr: Dictionary in _trains:
		_update_train(tr, delta)


# ── Line & Visual Builders ────────────────────────────────────────────────────

func _define_lines() -> void:
	# Line 1: Ice Ring at Y = 92 m, radius 1650 m (6 stops around the island edge):
	# the ring boulevard tools/city_generator/city_layout.gd leaves open.
	var ice_curve := Curve3D.new()
	var ice_stops := PackedFloat32Array()
	var ring_pts: int = 36
	for i: int in ring_pts:
		var a: float = TAU * float(i) / float(ring_pts)
		ice_curve.add_point(Vector3(SUMMIT_XZ.x + cos(a) * 1650.0, 92.0, SUMMIT_XZ.y + sin(a) * 1650.0))
	ice_curve.add_point(ice_curve.get_point_position(0))
	var ice_len: float = ice_curve.get_baked_length()
	for s: int in SPOKE_COUNT:
		ice_stops.append(ice_len * (float(s) / float(SPOKE_COUNT)))
	_lines.append({
		"id": "ice_ring",
		"curve": ice_curve,
		"length": ice_len,
		"is_loop": true,
		"speed": 48.0,
		"stops": ice_stops,
		"stripe": Color(0.92, 0.62, 0.16, 1.0),
		"pylon_step": 140.0,
	})

	# Line 2: Axis Express shuttle along NE Finger 5 (r = 650..4350 m, Y = 115 m,
	# higher where it crosses the caldera rim).
	var axis_dir := Vector2.from_angle(TAU * float(AXIS_FINGER) / float(SPOKE_COUNT))
	var axis_curve := Curve3D.new()
	var axis_radii: Array[float] = [650.0, 1650.0, 2210.0, 2770.0, 3330.0, 3890.0, 4350.0]
	var axis_line := PackedVector3Array()
	for r: float in axis_radii:
		axis_line.append(Vector3(SUMMIT_XZ.x + axis_dir.x * r, 115.0, SUMMIT_XZ.y + axis_dir.y * r))
	var stop_points := PackedInt32Array()
	axis_line = GroundHeight.new(get_tree()).lay_over(axis_line, TRACK_CLEARANCE, stop_points)
	for point: Vector3 in axis_line:
		axis_curve.add_point(point)
	var axis_len: float = axis_curve.get_baked_length()
	var axis_stops := PackedFloat32Array()
	for i: int in stop_points:
		axis_stops.append(axis_curve.get_closest_offset(axis_line[i]))
	_lines.append({
		"id": "axis_express",
		"curve": axis_curve,
		"length": axis_len,
		"is_loop": false,
		"speed": 62.0,
		"stops": axis_stops,
		"stripe": Color(0.94, 0.42, 0.20, 1.0),
		"pylon_step": 180.0,
	})

	# Line 3: Manifold Sky Ring at Y = 1650 m, radius 1150 m.
	var sky_curve := Curve3D.new()
	var sky_stops := PackedFloat32Array()
	for i: int in ring_pts:
		var a: float = TAU * float(i) / float(ring_pts)
		sky_curve.add_point(Vector3(SUMMIT_XZ.x + cos(a) * 1150.0, 1650.0, SUMMIT_XZ.y + sin(a) * 1150.0))
	sky_curve.add_point(sky_curve.get_point_position(0))
	var sky_len: float = sky_curve.get_baked_length()
	for s: int in 4:
		sky_stops.append(sky_len * (float(s) / 4.0))
	_lines.append({
		"id": "manifold_sky_ring",
		"curve": sky_curve,
		"length": sky_len,
		"is_loop": true,
		"speed": 58.0,
		"stops": sky_stops,
		"stripe": Color(0.24, 0.78, 0.88, 1.0),
		"pylon_step": 160.0,
	})


func _build_guideway_pylons() -> void:
	var marker_transforms: Array[Transform3D] = []
	var pier_transforms: Array[Transform3D] = []
	var canopy_transforms: Array[Transform3D] = []
	const ICE_BASE_Y: float = 42.0

	for line: Dictionary in _lines:
		var line_id: String = line["id"]
		var curve: Curve3D = line["curve"]
		var length: float = line["length"]
		var step: float = line["pylon_step"]
		var count: int = int(floor(length / step))
		for i: int in count:
			var d: float = float(i) * step
			var pos: Vector3 = curve.sample_baked(d)
			var tangent: Vector3 = _sample_tangent(curve, d, length)
			var side: Vector3 = tangent.cross(Vector3.UP).normalized()
			var up_vec: Vector3 = side.cross(tangent).normalized()
			var basis := Basis(side, up_vec, -tangent)
			marker_transforms.append(Transform3D(basis, pos + Vector3(0.0, -3.2, 0.0)))

			if line_id != "manifold_sky_ring" and pos.y > ICE_BASE_Y + 6.0:
				var pier_h: float = (pos.y - 3.6) - ICE_BASE_Y
				var pier_basis := Basis(side, up_vec, -tangent).scaled_local(Vector3(1.0, pier_h, 1.0))
				pier_transforms.append(Transform3D(pier_basis,
						Vector3(pos.x, ICE_BASE_Y + pier_h * 0.5, pos.z)))

		if line_id == "ice_ring" or line_id == "axis_express":
			var stops: PackedFloat32Array = line["stops"]
			for s_off: float in stops:
				var sp: Vector3 = curve.sample_baked(s_off)
				var st: Vector3 = _sample_tangent(curve, s_off, length)
				var s_side: Vector3 = st.cross(Vector3.UP).normalized()
				var s_up: Vector3 = s_side.cross(st).normalized()
				canopy_transforms.append(Transform3D(Basis(s_side, s_up, -st), sp + Vector3(0.0, 4.4, 0.0)))

	var mat_concrete := StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.20, 0.22, 0.25, 1.0)
	mat_concrete.metallic = 0.35
	mat_concrete.roughness = 0.72

	if not marker_transforms.is_empty():
		var mesh := BoxMesh.new()
		mesh.size = Vector3(4.8, 1.6, 12.0)
		_spawn_static_multimesh("MetroGuidewayMarkers", mesh, mat_concrete, marker_transforms)

	if not pier_transforms.is_empty():
		var pier_mesh := BoxMesh.new()
		pier_mesh.size = Vector3(3.2, 1.0, 3.2)
		_spawn_static_multimesh("MetroViaductPiers", pier_mesh, mat_concrete, pier_transforms)

	if not canopy_transforms.is_empty():
		var canopy_mesh := BoxMesh.new()
		canopy_mesh.size = Vector3(11.5, 1.4, 42.0)
		var mat_canopy := StandardMaterial3D.new()
		mat_canopy.albedo_color = Color(0.28, 0.30, 0.32, 1.0)
		mat_canopy.metallic = 0.45
		mat_canopy.roughness = 0.56
		_spawn_static_multimesh("MetroStationCanopies", canopy_mesh, mat_canopy, canopy_transforms)


func _spawn_static_multimesh(node_name: String, mesh: Mesh, mat: Material,
		transforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)


func _build_trains() -> void:
	var mat_hull := StandardMaterial3D.new()
	mat_hull.albedo_color = Color(0.24, 0.27, 0.31, 1.0)
	mat_hull.metallic = 0.46
	mat_hull.roughness = 0.46

	var mat_window := StandardMaterial3D.new()
	mat_window.albedo_color = Color(0.08, 0.14, 0.20, 1.0)
	mat_window.emission_enabled = true
	mat_window.emission = Color(0.95, 0.80, 0.52, 1.0)
	mat_window.emission_energy_multiplier = 0.42
	mat_window.roughness = 0.22

	var mat_glow := StandardMaterial3D.new()
	mat_glow.albedo_color = Color(0.18, 0.86, 0.98, 1.0)
	mat_glow.emission_enabled = true
	mat_glow.emission = Color(0.18, 0.86, 0.98, 1.0)
	mat_glow.emission_energy_multiplier = 1.9

	var mat_tail := StandardMaterial3D.new()
	mat_tail.albedo_color = Color(1.0, 0.22, 0.18, 1.0)
	mat_tail.emission_enabled = true
	mat_tail.emission = Color(1.0, 0.22, 0.18, 1.0)
	mat_tail.emission_energy_multiplier = 2.0

	var mat_head := StandardMaterial3D.new()
	mat_head.albedo_color = Color(1.0, 0.95, 0.80, 1.0)
	mat_head.emission_enabled = true
	mat_head.emission = Color(1.0, 0.95, 0.80, 1.0)
	mat_head.emission_energy_multiplier = 2.4

	var car_mesh := BoxMesh.new()
	car_mesh.size = Vector3(4.6, 4.0, 16.6)
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(4.0, 0.55, 15.8)
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3(4.72, 1.05, 14.2)
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(4.78, 0.52, 16.2)
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.45, 0.32, 14.6)
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(4.2, 2.8, 2.8)
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(3.6, 0.42, 0.35)

	for line_idx: int in _lines.size():
		var line: Dictionary = _lines[line_idx]
		var line_id: String = line["id"]
		var badge: String = "M1 ICE RING" if line_id == "ice_ring" else ("M2 AXIS EXP" if line_id == "axis_express" else "M3 MANIFOLD")
		var length: float = line["length"]
		var is_loop: bool = line["is_loop"]
		var mat_stripe := StandardMaterial3D.new()
		mat_stripe.albedo_color = line["stripe"]
		mat_stripe.emission_enabled = true
		mat_stripe.emission = line["stripe"]
		mat_stripe.emission_energy_multiplier = 0.72
		mat_stripe.roughness = 0.36

		for t_i: int in 2:
			var cars: Array[Node3D] = []
			for c_i: int in CARS_PER_TRAIN:
				var car := Node3D.new()
				car.name = "Metro_%s_%d_Car%d" % [line_id, t_i, c_i]

				_add_car_part(car, car_mesh, mat_hull, Vector3.ZERO)
				_add_car_part(car, roof_mesh, mat_hull, Vector3(0.0, 2.25, 0.0), DETAIL_RANGE)
				_add_car_part(car, window_mesh, mat_window, Vector3(0.0, 0.55, 0.0))
				_add_car_part(car, stripe_mesh, mat_stripe, Vector3(0.0, -0.45, 0.0))
				_add_car_part(car, rail_mesh, mat_glow, Vector3(-1.85, -2.05, 0.0), DETAIL_RANGE)
				_add_car_part(car, rail_mesh, mat_glow, Vector3(1.85, -2.05, 0.0), DETAIL_RANGE)

				if c_i == 0:
					var nose: MeshInstance3D = _add_car_part(car, nose_mesh, mat_hull, Vector3(0.0, -0.35, -9.1), DETAIL_RANGE)
					nose.rotation_degrees.x = 16.0
					_add_car_part(car, lamp_mesh, mat_head, Vector3(0.0, -0.65, -10.55))
					var label := Label3D.new()
					label.text = badge
					label.font_size = 32
					label.pixel_size = 0.025
					label.modulate = line["stripe"]
					label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
					label.position = Vector3(0.0, 3.1, -6.5)
					label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					label.visibility_range_end = TubeStation.SIGN_RANGE
					label.double_sided = false
					car.add_child(label)
				elif c_i == CARS_PER_TRAIN - 1:
					_add_car_part(car, lamp_mesh, mat_tail, Vector3(0.0, -0.3, 8.4))

				add_child(car)
				cars.append(car)

			var start_off: float = length * (0.15 + float(t_i) * 0.5)
			var dir: float = 1.0 if (not is_loop or t_i == 0) else -1.0
			_trains.append({
				"line": line,
				"cars": cars,
				"offset": fmod(start_off, length),
				"dir": dir,
				"dwell": 0.0,
				"last_stop_idx": -1,
			})


## `seen_from` is how far away the part is still drawn, 0 for always.
func _add_car_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3,
		seen_from: float = 0.0) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.visibility_range_end = seen_from
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


# ── Kinematic Update ──────────────────────────────────────────────────────────

func _update_train(tr: Dictionary, delta: float) -> void:
	var line: Dictionary = tr["line"]
	var curve: Curve3D = line["curve"]
	var length: float = line["length"]
	var is_loop: bool = line["is_loop"]
	var speed: float = line["speed"]
	var stops: PackedFloat32Array = line["stops"]
	var cars: Array = tr["cars"]

	var dwell: float = float(tr["dwell"])
	if dwell > 0.0:
		tr["dwell"] = dwell - delta
		_place_cars(cars, curve, length, is_loop, float(tr["offset"]), float(tr["dir"]))
		return

	var offset: float = float(tr["offset"])
	var dir: float = float(tr["dir"])
	offset += dir * speed * delta

	if is_loop:
		offset = fposmod(offset, length)
	else:
		if offset >= length:
			offset = length
			dir = -1.0
			tr["dwell"] = STATION_DWELL_SEC
		elif offset <= 0.0:
			offset = 0.0
			dir = 1.0
			tr["dwell"] = STATION_DWELL_SEC

	var last_stop: int = int(tr["last_stop_idx"])
	var near_stop: int = -1
	for s_i: int in stops.size():
		if absf(offset - stops[s_i]) <= STATION_STOP_WINDOW:
			near_stop = s_i
			break

	if near_stop != -1 and near_stop != last_stop:
		tr["dwell"] = STATION_DWELL_SEC
		tr["last_stop_idx"] = near_stop
	elif near_stop == -1:
		tr["last_stop_idx"] = -1

	tr["offset"] = offset
	tr["dir"] = dir
	_place_cars(cars, curve, length, is_loop, offset, dir)


func _place_cars(cars: Array, curve: Curve3D, length: float, is_loop: bool,
		head_offset: float, dir: float) -> void:
	for i: int in cars.size():
		var car_off: float = head_offset - dir * float(i) * CAR_SPACING
		if is_loop:
			car_off = fposmod(car_off, length)
		else:
			car_off = clampf(car_off, 0.0, length)
		var pos: Vector3 = curve.sample_baked(car_off)
		var tangent: Vector3 = _sample_tangent(curve, car_off, length) * dir
		var side: Vector3 = tangent.cross(Vector3.UP).normalized()
		var up_vec: Vector3 = side.cross(tangent).normalized()
		var car := cars[i] as Node3D
		car.global_transform = Transform3D(Basis(side, up_vec, -tangent), pos)


func _sample_tangent(curve: Curve3D, offset: float, length: float) -> Vector3:
	var a: float = clampf(offset - 2.0, 0.0, length)
	var b: float = clampf(offset + 2.0, 0.0, length)
	var dir: Vector3 = curve.sample_baked(b) - curve.sample_baked(a)
	if dir.length_squared() < 0.0001:
		return Vector3.FORWARD
	return dir.normalized()

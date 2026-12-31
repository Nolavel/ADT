extends RefCounted

# The imported pivots are in hull coordinates, including 31 degrees of toe baked
# into each duct and impeller. Drive the three siblings from a common rotation.
const FINISH := preload("res://vfx/shaders/ordinata.gdshader")
const GLASS := preload("res://vfx/shaders/ordinata_glass.gdshader")
const INSIDE := preload("res://vfx/shaders/ordinata_glass_inside.gdshader")
const DISPLAY := preload("res://vfx/shaders/ordinata_instruments.gdshader")
const SIDES := [-1.0, 1.0]
const STROKE := 0.302
const ARM_SWING := deg_to_rad(180.0 - 18.45)
const DOOR_SWING := deg_to_rad(102.0)

const TOE := deg_to_rad(31.0)
const STOW := 0.304
const BLADE := 0.800
const DROP := 0.319
const PIN := 0.395

var _keel: Node3D
var _scissors: Array[Node3D] = []
var _shields: Array[Node3D] = []
var _yoke: Node3D
var _column: Node3D
var _horizon: ShaderMaterial
var _status: ShaderMaterial
var _advance := 0.0
var _pitch := 0.0
var _cant := Vector4.ZERO
var _rpm := 0.0
var _previous_rate := 0.0
var _forks: Array[Node3D] = []
var _ducts: Array[Node3D] = []
var _spin := 0.0
var _travel := [0.0, 0.0]
var _leaves: Array[Node3D] = []
var _treads: Array[Node3D] = []
var _links: Array[Array] = [[], []]
var _rotors: Array[Node3D] = []


func _init(model: Node3D) -> void:
	_keel = model.get_node("Keel")
	for i in range(1, 5):
		_shields.append(model.get_node("Shield" + str(i)))
	for end in ["Front", "Rear"]:
		for blade in ["Inner", "Outer"]:
			_scissors.append(model.get_node(end + blade))
	_yoke = model.get_node("Yoke")
	_column = model.get_node("Column")
	var coat := ShaderMaterial.new()
	coat.shader = FINISH
	var trim := coat.duplicate() as ShaderMaterial
	trim.set_shader_parameter(&"cabin", true)
	var alloy := coat.duplicate() as ShaderMaterial
	alloy.set_shader_parameter(&"machinery", true)
	var pane := ShaderMaterial.new()
	pane.shader = GLASS
	# The windscreen and backlight share one surface. Object sorting alone
	# can put the far pane on top of the near one. Draw inside faces first.
	var cabin := ShaderMaterial.new()
	cabin.shader = INSIDE
	cabin.render_priority = -1
	cabin.next_pass = pane
	for part: MeshInstance3D in model.get_children():
		var finish := alloy
		if part in _scissors or part in _shields:
			part.visibility_range_end = 38.0
		if part.name in [&"Interior", &"Yoke", &"Column"]:
			finish = trim
		elif part.mesh.get_surface_count() > 1:
			finish = coat
		part.set_surface_override_material(0, finish)
		if part.mesh.get_surface_count() > 1:
			# Delay simplification at the roof, glass and both curved door reveals.
			part.lod_bias = 4.0
			part.set_surface_override_material(1, cabin)
	for i in 2:
		var letter := "L" if i == 0 else "R"
		_leaves.append(model.get_node("Leaf" + letter))
		_treads.append(model.get_node("Step" + letter))
		_links[i] = model.find_children("Link" + letter + "*", "MeshInstance3D", false, false)
		for end in ["F", "R"]:
			_forks.append(model.get_node("Trunnion" + end + letter))
			_ducts.append(model.get_node("Duct" + end + letter))
			_rotors.append(model.get_node("Impeller" + end + letter))
	# Measured in instruments.py. Only the two glass faces need a live material.
	_horizon = _tube(model, Vector3(-0.352, 0.915, -0.583), Vector2(0.31, 0.131), -0.329, 0.0)
	_status = _tube(model, Vector3(-0.019, 0.894, -0.533), Vector2(0.16, 0.178), -0.326, -0.354)
	_status.set_shader_parameter(&"secondary", true)
	cassette(0.0)
	vector_thrust(0.0, Vector3.UP, 0.0, false, 0.0)


func sealed() -> bool:
	return _travel[0] == 0.0 and _travel[1] == 0.0


func open_left() -> bool:
	return _travel[0] == 1.0


func instruments(hull: Transform3D, speed: float) -> void:
	var roll := atan2(hull.basis.x.y, hull.basis.y.y)
	var pitch := asin(clampf(-hull.basis.z.y, -1.0, 1.0))
	_horizon.set_shader_parameter(&"flight", Vector4(roll, pitch, roundf(speed * 3.6),
			maxf(0.0, roundf(hull.origin.y))))


## A door only closes after its pedestrian has cleared the threshold.
func doors(side: float, delta: float) -> void:
	for i in 2:
		var next := move_toward(_travel[i], 1.0 if side == SIDES[i] else 0.0, delta / 1.17)
		if next != _travel[i]:
			_travel[i] = next
			_pose(i, next)


func controls(seat: Seats, occupied: bool, turn: float, climb: float, delta: float) -> void:
	_advance = move_toward(_advance, 1.0 if occupied else 0.0, delta * 2.6)
	var t := smoothstep(0.0, 1.0, _advance)
	_yoke.position.z = -0.447 + 0.179 * t
	_column.position = Vector3(0.0, 0.02455, 0.12562) * t
	_yoke.basis = _yoke.basis.slerp(Basis.from_euler(Vector3(-climb * 0.09, 0, -turn * 0.25)),
			Smoothing.damp_factor(9.0, delta))
	if occupied:
		# Centres of the two padded grips in the imported crossbar frame.
		seat.hands.resize(2)
		for i in 2:
			var palm := _yoke.transform * Vector3(SIDES[i] * 0.121, 0.092, -0.030)
			seat.hands[i] = seat.places[0].affine_inverse() * palm
	else:
		seat.hands.clear()


## One pan, fixed inner pins and outer pins travelling in slots. The axle is
## the midpoint of both rigid blades, including while a takeoff is cancelled.
func cassette(height: float) -> void:
	_keel.position.y = height
	for i in _shields.size():
		_shields[i].position.y = height * (4 - i) / 5.0
	var drop := DROP - height
	var reach := sqrt(BLADE * BLADE - drop * drop)
	var fold := asin(DROP / BLADE) - asin(drop / BLADE)
	for i in _scissors.size():
		var end := -1.0 if i < 2 else 1.0
		var link := _scissors[i]
		link.position.y = 0.078 - drop * 0.5
		link.position.z = end * (PIN + reach * 0.5)
		link.rotation.x = (end if i % 2 else -end) * fold
	_status.set_shader_parameter(&"gear", height / STOW)


## Lift acts along the local +Y axis. Exhaust and the trail roots are on -Y.
## Fore and aft take opposite yaw moments in addition to the lateral load.
func vector_thrust(stowed: float, thrust: Vector3, yaw_rate: float, airborne: bool, delta: float) -> void:
	var ramp := smoothstep(0.0, 1.0, stowed)
	var response := 1.0 if stowed == 0.0 else Smoothing.damp_factor(11.0, delta)
	var pitch := clampf(atan2(thrust.z, maxf(0.1, thrust.y)), -0.50, 0.50)
	var sway := clampf(atan2(thrust.x, Vector2(thrust.y, thrust.z).length()), -0.26, 0.26)
	var yaw_accel := (yaw_rate - _previous_rate) / maxf(delta, 0.001)
	_previous_rate = yaw_rate if stowed > 0.0 else 0.0
	var yaw := clampf(0.044 * yaw_rate + 0.011 * yaw_accel, -0.21, 0.21)
	var toe := 0.15 if airborne else 0.10
	_pitch = lerpf(_pitch, pitch * ramp, response)
	var rpm := clampf(17.0 * sqrt(thrust.length() / 9.81), 10.0, 33.0)
	_rpm = move_toward(_rpm, rpm * ramp, 44.0 * delta) if stowed > 0.0 else 0.0
	_spin = fposmod(_spin + delta * _rpm, TAU)
	var fork := Basis(Vector3.RIGHT, _pitch)
	for i in _ducts.size():
		var side := signf(_ducts[i].position.x)
		var fore := _ducts[i].position.z < 0.0
		var bias := sway + (yaw if fore else -yaw)
		# Hard stops match the signed limits in check_ordinata_export.py.
		var cant := side * clampf(toe - side * bias, -0.25, 0.60)
		_cant[i] = lerpf(_cant[i], cant * ramp, response)
		var tilt := fork * Basis(Vector3.BACK, _cant[i])
		var unbake := Basis(Vector3.BACK, -side * TOE)
		_forks[i].basis = fork
		_ducts[i].basis = tilt * unbake
		_rotors[i].basis = tilt * Basis(Vector3.UP, side * _spin) * unbake
	_status.set_shader_parameter(&"cant", _cant)
	_status.set_shader_parameter(&"pitch", _pitch)


## Same interpolated transforms as the drawn engines. Array order is FL, RL, FR, RR.
func place_outlets(engines: Array[Vector3], pose: Transform3D) -> void:
	var inverse := pose.affine_inverse()
	for i in 2:
		var rear := _ducts[2 * i + 1].get_global_transform_interpolated()
		var outlet := Vector3.DOWN.rotated(Vector3.BACK, SIDES[i] * TOE) * 0.165
		engines[i] = inverse * (rear * outlet)


func _tube(model: Node3D, origin: Vector3, size: Vector2, pitch: float, yaw: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = DISPLAY
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = material
	face.mesh = quad
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end = 12.0
	face.rotation = Vector3(pitch, yaw, 0.0)
	face.position = origin + face.basis.z * 0.030
	model.add_child(face)
	return material


func _pose(index: int, travel: float) -> void:
	var side: float = SIDES[index]
	_leaves[index].rotation.z = side * DOOR_SWING * smoothstep(0.0, 1.0, travel)
	var angle := side * ARM_SWING * smoothstep(0.32, 1.0, travel)
	for arm: Node3D in _links[index]:
		arm.rotation.z = angle
	var hinge := Vector3(side * 0.877, 0.076, 0.06)
	var folded := Vector3(-side * STROKE, 0.0, 0.0)
	_treads[index].position = hinge + folded.rotated(Vector3.BACK, angle)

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
const STOW := 0.386

var _shoes: Node3D
var _sleeves: Node3D
var _yoke: Node3D
var _column: Node3D
var _horizon: ShaderMaterial
var _status: ShaderMaterial
var _advance := 0.0
var _pitch := 0.0
var _toe := 0.0
var _rpm := 0.0
var _steer := 0.0
var _forks: Array[Node3D] = []
var _ducts: Array[Node3D] = []
var _spin := 0.0
var _travel := [0.0, 0.0]
var _leaves: Array[Node3D] = []
var _treads: Array[Node3D] = []
var _links: Array[Array] = [[], []]
var _rotors: Array[Node3D] = []


func _init(model: Node3D) -> void:
	_shoes = model.get_node("Shoes")
	_sleeves = model.get_node("Sleeves")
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
	vector_thrust(0.0, Vector3.ZERO, false, 0.0)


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


## Pitch about the transverse bearing, differential cant for yaw, then blade spin.
func vector_thrust(stowed: float, demand: Vector3, airborne: bool, delta: float) -> void:
	_shoes.position.y = STOW * stowed
	_sleeves.position.y = STOW * 0.5 * stowed
	_status.set_shader_parameter(&"gear", stowed)
	var ramp := smoothstep(0.0, 1.0, stowed)
	var response := 1.0 if stowed == 0.0 else Smoothing.damp_factor(6.5, delta)
	_pitch = lerpf(_pitch, -demand.z * 0.29 * ramp, response)
	_steer = lerpf(_steer, demand.x * 0.13 * ramp, response)
	_toe = lerpf(_toe, (0.32 if airborne else 0.16) * ramp, response)
	_rpm = move_toward(_rpm, ramp * (17.0 + 7.0 * demand.y + 5.0 * absf(demand.z)), 38.0 * delta)
	_spin = fposmod(_spin + delta * _rpm, TAU)
	var fork := Basis(Vector3.RIGHT, _pitch)
	for i in _ducts.size():
		var side := signf(_ducts[i].position.x)
		var fore := _ducts[i].position.z < 0.0
		var cant := side * _toe + (-_steer if fore else _steer)
		var tilt := fork * Basis(Vector3.BACK, cant)
		var unbake := Basis(Vector3.BACK, -side * TOE)
		_forks[i].basis = fork
		_ducts[i].basis = tilt * unbake
		_rotors[i].basis = tilt * Basis(Vector3.UP, side * _spin) * unbake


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

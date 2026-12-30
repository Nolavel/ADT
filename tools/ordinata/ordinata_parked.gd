extends StaticBody3D

# Visual test of the parked two-seater. The pivots and the folded tread in the GLB
# are already at their PO-22 rest pose. Proximity is only for inspecting door travel.
const FINISH := preload("res://vfx/shaders/ordinata.gdshader")
const GLASS := preload("res://vfx/shaders/ordinata_glass.gdshader")
const INSIDE := preload("res://vfx/shaders/ordinata_glass_inside.gdshader")
const SIDES := [-1.0, 1.0]
const STROKE := 0.302
const ARM_SWING := deg_to_rad(180.0 - 18.45)
const DOOR_SWING := deg_to_rad(102.0)

var visitor: CharacterBody3D
var _spin := 0.0
var _travel := [0.0, 0.0]
var _leaves: Array[Node3D] = []
var _treads: Array[Node3D] = []
var _links: Array[Array] = [[], []]
var _rotors: Array[Node3D] = []

@onready var _model: Node3D = $Model


func _ready() -> void:
	collision_layer = CollisionLayers.WALL
	collision_mask = 0
	_box(Vector3(0, 0.50, 0), Vector3(1.96, 1.01, 4.33))
	var coat := ShaderMaterial.new()
	coat.shader = FINISH
	var pane := ShaderMaterial.new()
	pane.shader = GLASS
	# The windscreen and backlight share one surface. Object sorting alone
	# can put the far pane on top of the near one. Draw inside faces first.
	var cabin := ShaderMaterial.new()
	cabin.shader = INSIDE
	cabin.render_priority = -1
	cabin.next_pass = pane
	for part: MeshInstance3D in _model.get_children():
		part.set_surface_override_material(0, coat)
		if part.mesh.get_surface_count() > 1:
			# Delay simplification at the roof, glass and both curved door reveals.
			part.lod_bias = 4.0
			part.set_surface_override_material(1, cabin)
		if part.name.begins_with("Impeller"):
			_rotors.append(part)
	for i in 2:
		var letter := "L" if i == 0 else "R"
		_leaves.append(_model.get_node("Leaf" + letter))
		_treads.append(_model.get_node("Step" + letter))
		_links[i] = _model.find_children("Link" + letter + "*", "MeshInstance3D", false, false)
		for end in ["F", "R"]:
			var axis: Node3D = _model.get_node("Duct" + end + letter)
			_box(axis.position, Vector3(0.69, 0.57, 0.74))


func _physics_process(delta: float) -> void:
	if visitor == null:
		return
	var at := to_local(visitor.global_position)
	if at.length_squared() > 60.0 * 60.0:
		return
	for i in 2:
		var gap: float = at.x * SIDES[i]
		var near := gap > 0.0 and gap < 2.75 and absf(at.z) < 1.12 and absf(at.y) < 1.3
		var next := move_toward(_travel[i], 1.0 if near else 0.0, delta / 1.17)
		if next != _travel[i]:
			_travel[i] = next
			_pose(i, next)
	_spin = fposmod(_spin + delta * 2.9, TAU)
	for rotor in _rotors:
		var sign_x := signf(rotor.position.x)
		var tilt := Basis(Vector3.BACK, sign_x * deg_to_rad(31.0))
		var spin := Basis(Vector3.UP, sign_x * _spin)
		rotor.basis = tilt * spin * tilt.inverse()


func _pose(index: int, travel: float) -> void:
	var side: float = SIDES[index]
	_leaves[index].rotation.z = side * DOOR_SWING * smoothstep(0.0, 1.0, travel)
	var angle := side * ARM_SWING * smoothstep(0.32, 1.0, travel)
	for arm: Node3D in _links[index]:
		arm.rotation.z = angle
	var hinge := Vector3(side * 0.877, 0.076, 0.06)
	var folded := Vector3(-side * STROKE, 0.0, 0.0)
	_treads[index].position = hinge + folded.rotated(Vector3.BACK, angle)


func _box(at: Vector3, extent: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = extent
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	add_child(collision)

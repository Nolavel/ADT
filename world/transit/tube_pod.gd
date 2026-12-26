# =============================================================================
# tube_pod.gd — TubePod: the room one goes through the tubes in.
#
# A Carriage like a lift: one walks in, stands, looks round and walks out. Always upright,
# whichever way the tube goes. What turns with the tube is the cage round it. The model
# comes from Blender (tools/coachwork/tube.py) and follows the numbers here.
#
# TubeService sends it. Here is what it is: walls, doors, the desk that reads eyes, the
# board over it, a lamp. The way in is at +Z.
# =============================================================================
extends Carriage
class_name TubePod

const MODEL: PackedScene = preload("res://assets/vehicles/tube.glb")
## Inside, metres.
const RADIUS: float = 1.34
const CEILING: float = 2.07
## The middle of the tube runs that far over the floor.
const MIDDLE: float = 1.07
## Half of the way in, degrees round the pod, and how far a leaf goes round to open.
const WAY_IN: float = 30.0
const LEAF_TURNS: float = 29.0
## Open enough to walk through.
const PASSABLE: float = 0.7
## Whoever stands farther from the middle stands in the door.
const CLEAR_OF_DOOR: float = 0.98
## As wide as may be written on it, metres.
const BOARD: float = 0.98
## The render layer of rooms with lamps of their own. The one that hangs over the player does
## not light it: it burns a hole into a low ceiling and stands in every pane.
const OWN_LAMPS: int = 1 << 1
const WARM: Color = Color("ffe2b8")
const WRITING: Color = Color("f5f0e0")

var reader := IrisAccess.new()
## At the desk: F to go.
var spot := HoldSpot.new()

var _cage: MeshInstance3D
var _leaves: Array[MeshInstance3D] = []
var _shutters: Array[CollisionShape3D] = []
var _parts: Array[MeshInstance3D] = []
var _board: Label3D
var _lamp: OmniLight3D


func _init() -> void:
	name = "TubePod"
	room = AABB(Vector3(-1.3, 0.0, -1.3), Vector3(2.6, CEILING, 2.6))
	keeps_camera = true
	set_meta(Underfoot.META, Underfoot.METAL)


func _ready() -> void:
	super()
	var model := MODEL.instantiate()
	for title: String in ["Pod", "PodLeft", "PodRight", "Cage"]:
		var part := MeshInstance3D.new()
		part.name = title
		part.mesh = (model.get_node(title) as MeshInstance3D).mesh
		part.layers = OWN_LAMPS
		add_child(part)
		_parts.append(part)
	model.free()
	_leaves = [_parts[1], _parts[2]]
	_cage = _parts[3]
	_cage.position.y = MIDDLE
	_add_walls()
	_add_desk()
	set_livery(Color.WHITE)
	set_doors(0.0)


func set_livery(color: Color) -> void:
	for part in _parts:
		HoverFleet.dress(part, color, 160.0, AABB())


## 0 shut, 1 open. Nobody slips out any more once the pod is told to go.
func set_doors(open: float, is_going: bool = false) -> void:
	var turn := deg_to_rad(smoothstep(0.0, 1.0, open) * LEAF_TURNS)
	_leaves[0].rotation.y = -turn
	_leaves[1].rotation.y = turn
	is_open = open > PASSABLE and not is_going
	for shutter in _shutters:
		shutter.disabled = is_open


## The way the tube goes here, and a level line across it that the yokes of the cage are on.
func turn_cage(along: Vector3, across: Vector3, part: float) -> void:
	var goal := Basis(across, along, across.cross(along)).orthonormalized()
	_cage.global_basis = _cage.global_basis.orthonormalized().slerp(goal, part)


func write(text: String) -> void:
	if _board.text != text:
		_board.text = text
		_board.pixel_size = TubeStation.get_letter_size(text, BOARD, 0.0014)


## In here and not in the door.
func holds(body: Node3D) -> bool:
	var at := global_transform.affine_inverse() * body.global_position
	return carrying(body) == self and Vector2(at.x, at.z).length() < CLEAR_OF_DOOR


func _add_walls() -> void:
	const SIDES: int = 12
	const THICK: float = 0.12
	for level: float in [-THICK * 0.5, CEILING + THICK * 0.5]:
		var lid := CylinderShape3D.new()
		lid.radius = RADIUS + THICK
		lid.height = THICK
		_add_shape(lid, Transform3D(Basis.IDENTITY, Vector3.UP * level))
	for i in SIDES:
		var side := BoxShape3D.new()
		var from_middle := RADIUS + THICK * 0.5
		side.size = Vector3(2.0 * from_middle * tan(PI / SIDES) + 0.03, CEILING, THICK)
		var turn := Basis(Vector3.UP, TAU * (i + 0.5) / SIDES)
		var wall := _add_shape(side, Transform3D(turn, turn * Vector3(0.0, CEILING * 0.5, from_middle)))
		if i == 0 or i == SIDES - 1:
			_shutters.append(wall)
	## The desk: nobody walks into it.
	var desk := BoxShape3D.new()
	desk.size = Vector3(0.5, 0.95, 0.3)
	_add_shape(desk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.48, -1.18)))


func _add_shape(shape: Shape3D, at: Transform3D) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = at
	add_child(collider)
	return collider


func _add_desk() -> void:
	_board = IrisAccess.make_sign("", 0.00125, 40.0)
	_board.modulate = WRITING
	_board.line_spacing = -8.0
	_board.position = Vector3(0.0, 1.86, -1.236)
	add_child(_board)
	reader.label = IrisAccess.make_sign("", 0.0006, 12.0)
	## Flat on the top of the desk, which leans.
	reader.label.position = Vector3(0.0, 0.99, -1.12)
	reader.label.rotation.x = -1.04
	reader.add_child(reader.label)
	add_child(reader)
	spot.reach = CLEAR_OF_DOOR + 1.2
	## The key comes up between the eye and the board.
	spot.position = Vector3(0.0, 0.76, -1.05)
	add_child(spot)
	_lamp = OmniLight3D.new()
	_lamp.light_color = WARM
	_lamp.light_energy = 0.7
	_lamp.omni_range = 3.2
	_lamp.light_specular = 0.15
	_lamp.position.y = CEILING - 0.25
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 30.0
	_lamp.distance_fade_length = 12.0
	add_child(_lamp)

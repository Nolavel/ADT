# =============================================================================
# door_mark.gd — DoorMark: what whoever told him of a door has left beside it: a bead that winks.
# Anybody can see it, and nobody asks. Seen from across a street and not from across the city.
# =============================================================================
extends Node3D
class_name DoorMark

const AT: Vector3 = Vector3(1.72, 1.6, 0.04)
const SEEN_FROM: float = 70.0
const EVERY: float = 1.6
## No lamp down there has it.
const GREEN: Color = Color("9dff5c")

var _bead := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _door: RoomDoor = null
var _age: float = 0.0


func _ready() -> void:
	name = "DoorMark"
	var bead := BoxMesh.new()
	bead.size = Vector3(0.09, 0.34, 0.06)
	_bead.mesh = bead
	_bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bead.visibility_range_end = SEEN_FROM
	add_child(_bead)
	_light.omni_range = 3.0
	_light.position.z = 0.25
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = SEEN_FROM * 0.6
	_light.distance_fade_length = 10.0
	add_child(_light)
	put(null)


func put(door: RoomDoor, color: Color = GREEN) -> void:
	if door != null and door != _door:
		global_transform = door.place * Transform3D(Basis.IDENTITY, AT)
	_door = door
	visible = door != null
	set_process(visible)
	if visible:
		_bead.material_override = IrisAccess.get_light(color)
		_light.light_color = color


func _process(delta: float) -> void:
	_age += delta
	var beat := fposmod(_age, EVERY)
	var is_lit := beat < 0.16 or beat > 0.3 and beat < 0.46
	_bead.scale = Vector3.ONE * (1.0 if is_lit else 0.6)
	_light.light_energy = 1.6 if is_lit else 0.0

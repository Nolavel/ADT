# =============================================================================
# room_look.gd — RoomLook: how it looks to go through a door, and to be behind it.
#
# A blink, and one is somewhere else. In there the camera has an air of its own, without the fog and the sky of
# the city, and sees no farther than the walls: so the city is not drawn while nobody can see it.
# =============================================================================
extends CanvasLayer
class_name RoomLook

const SHUTS: float = 0.14
const STAYS: float = 0.08
const OPENS: float = 0.26
const LAYER: int = 88
const SEES: float = 32.0
const AMBIENT: float = 0.5

var _lid := ColorRect.new()
var _camera: Camera3D = null
var _far: float = 0.0
var _air: Environment = null


func _ready() -> void:
	layer = LAYER
	_lid.color = Color(0.0, 0.0, 0.0, 0.0)
	_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lid.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_lid)
	_lid.hide()


## Calls `what` in between.
func cut(player: CharacterBody3D, what: Callable) -> void:
	player.set_movement_enabled(false)
	_lid.show()
	SoundSystems.play_at(&"doors_open", player.global_position + Vector3.UP, 4.0)
	var tween := create_tween()
	tween.tween_property(_lid, ^"color:a", 1.0, SHUTS)
	tween.tween_callback(what)
	tween.tween_interval(STAYS)
	tween.tween_callback(func() -> void:
		if is_instance_valid(player) and not player.is_dead():
			player.set_movement_enabled(true))
	tween.tween_property(_lid, ^"color:a", 0.0, OPENS)
	tween.tween_callback(_lid.hide)


func go_inside(room: Room) -> void:
	go_outside()
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		return
	var city := _camera.get_world_3d().environment
	_air = (city.duplicate() if city != null else Environment.new()) as Environment
	_air.background_mode = Environment.BG_COLOR
	_air.background_color = Color.BLACK
	_air.fog_enabled = false
	_air.volumetric_fog_enabled = false
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.ambient_light_color = room.plan.glow.lerp(room.plan.walls, 0.6)
	_air.ambient_light_energy = AMBIENT
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_far = _camera.far
	_camera.far = SEES
	_camera.environment = _air


func go_outside() -> void:
	if _air == null:
		return
	if is_instance_valid(_camera):
		_camera.far = _far
		_camera.environment = null
	_air = null

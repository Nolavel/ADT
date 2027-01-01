# =============================================================================
# air_screens.gd — AirScreens: the few pictures in the air near the player that say whom the
# city is looking for (OnAir). Whatever people stand before has a place for one: a stall, the
# gates of a station or of a quarter, a dock, a bell of the tubes, a hall of the Glare. It hands in
# where and how large, and a screen comes while there is something to show.
# =============================================================================
extends Node3D
class_name AirScreens

const GROUP: StringName = &"air_spot"
const SHADER: Shader = preload("res://vfx/shaders/air_screen.gdshader")
const SCREENS: int = 8
const NEAR: float = 130.0
const SIZE: Vector2 = Vector2(1.9, 1.07)

var _screens: Array[MeshInstance3D] = []


func _ready() -> void:
	name = "AirScreens"
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.subdivide_width = 8
	var material := ShaderMaterial.new()
	material.shader = SHADER
	quad.material = material
	for i in SCREENS:
		var screen := MeshInstance3D.new()
		screen.mesh = quad
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		screen.hide()
		add_child(screen)
		_screens.append(screen)


## There is room for one over this, `at` in its own terms, looking the way its +Z does or turned from there.
static func offer(beside: Node3D, at: Vector3, size: float = 1.0, turn: float = 0.0) -> void:
	var spot := Marker3D.new()
	spot.name = "AirSpot"
	spot.transform = Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * size), at)
	spot.add_to_group(GROUP)
	beside.add_child(spot)


func show_near(player: Node3D, is_something_on: bool) -> void:
	var spots: Array[Node] = []
	if is_something_on and player != null:
		var here := player.global_position
		spots = get_tree().get_nodes_in_group(GROUP).filter(func(spot: Node) -> bool:
				return (spot as Marker3D).global_position.distance_squared_to(here) < NEAR * NEAR)
		spots.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
				return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	for i in _screens.size():
		_screens[i].visible = i < spots.size()
		if i < spots.size():
			_screens[i].global_transform = (spots[i] as Marker3D).global_transform

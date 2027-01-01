# =============================================================================
# lamp_lights.gd — LampLights: the light under the lamps of the ways.
#
# A lamp that shines costs nothing, a light does. So there are a few lights, lent to
# the lamps nearest to the eye. Each grows dim towards the end of its reach, and one
# that changes lamps does so in the dark.
# =============================================================================
extends Node3D
class_name LampLights

const LIGHTS: int = 20
const REACH: float = 92.0
const DIM_FROM: float = 60.0
const CELL: float = 100.0
const EVERY_TICKS: int = 10
const DUSK: float = 0.25
const ENERGY: float = 14.0
const COLOR: Color = Color("ffc27a")

## Under the bulb, -Z down where it shines.
var _places: Array[Transform3D] = []
## Which of them burn by day as well: under an arcade, in a yard the sun never sees.
var _is_always_on: PackedByteArray = PackedByteArray()
var _colors: PackedColorArray = PackedColorArray()
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _lights: Array[SpotLight3D] = []
## Which lamp a light is at, -1 for none.
var _at: PackedInt32Array = PackedInt32Array()
var _brightness: float = 0.0


func _ready() -> void:
	name = "LampLights"
	for i in LIGHTS:
		var light := SpotLight3D.new()
		light.light_color = COLOR
		light.spot_range = 15.5
		light.spot_angle = 66.0
		light.spot_attenuation = 0.8
		light.spot_angle_attenuation = 0.7
		light.visible = false
		light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(light)
		_lights.append(light)
		_at.append(-1)


func add(place: Transform3D, is_always_on: bool = false, color: Color = COLOR) -> void:
	var cell := _get_cell(place.origin)
	if not _cells.has(cell):
		_cells[cell] = PackedInt32Array()
	_cells[cell].append(_places.size())
	_places.append(place)
	_is_always_on.append(1 if is_always_on else 0)
	_colors.append(color)


func get_count() -> int:
	return _places.size()


## `city_lights` is how much of the city is awake. Lamps do not wait for people to come
## home, and nobody puts them out at three in the morning: DUSK of it is all they need,
## as in painted_mass.gdshader and edge_light.gdshader.
func set_brightness(city_lights: float) -> void:
	_brightness = smoothstep(0.0, DUSK, city_lights)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % EVERY_TICKS != 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var near := _find_near(eye)
	for i in LIGHTS:
		if _at[i] >= 0 and not near.has(_at[i]):
			_at[i] = -1
	for lamp: int in near:
		if not _at.has(lamp):
			var free := _at.find(-1)
			if free < 0:
				break
			_at[free] = lamp
			_lights[free].transform = _places[lamp]
			_lights[free].light_color = _colors[lamp]
	for i in LIGHTS:
		_lights[i].visible = _at[i] >= 0
		if _at[i] >= 0:
			_lights[i].light_energy = ENERGY * (1.0 if _is_always_on[_at[i]] > 0 else _brightness) \
					* smoothstep(REACH, DIM_FROM, eye.distance_to(_places[_at[i]].origin))


## The nearest lamps to the eye that burn, no more than there are lights.
func _find_near(eye: Vector3) -> Array:
	var is_dark := _brightness >= 0.02
	var found: Array[Array] = []
	var here := _get_cell(eye)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for lamp in _cells.get(here + Vector2i(x, y), PackedInt32Array()):
				var away := eye.distance_squared_to(_places[lamp].origin)
				if away < REACH * REACH and (is_dark or _is_always_on[lamp] > 0):
					found.append([away, lamp])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found.slice(0, LIGHTS).map(func(entry: Array) -> int: return entry[1])


func _get_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

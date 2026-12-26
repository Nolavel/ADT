# =============================================================================
# well_lights.gd — WellLights: the light that falls between the pillars of the great gallery
# onto whoever walks there.
#
# Like LampLights a few lights, lent to the wells nearest to the eye. By day it is daylight
# from the surface, after dusk lamps in the wells. The nearest throw shadows. How wide a
# stripe is says a picture in the light, so the others need none. Farther off a sheet on the
# floor stands in for all of it (Gallery).
# =============================================================================
extends Node3D
class_name WellLights

const LIGHTS: int = 8
const WITH_SHADOWS: int = 3
const REACH: float = 66.0
const DIM_FROM: float = 44.0
const EVERY_TICKS: int = 6
const DAY: Color = Color("ffe6bf")
const NIGHT: Color = Color("ffa860")
const DAY_ENERGY: float = 26.0
const NIGHT_ENERGY: float = 9.0
const ANGLE: float = 27.0

var _places: Array[Transform3D] = []
var _lights: Array[SpotLight3D] = []
var _at: PackedInt32Array = PackedInt32Array()
var _dusk: float = 0.0


func _ready() -> void:
	name = "WellLights"
	var stripe := _make_stripe()
	for i in LIGHTS:
		var light := SpotLight3D.new()
		light.spot_range = 27.0
		light.spot_angle = ANGLE
		light.spot_attenuation = 0.35
		light.spot_angle_attenuation = 0.2
		light.light_projector = stripe
		light.light_specular = 0.25
		light.shadow_blur = 1.6
		light.visible = false
		light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(light)
		_lights.append(light)
		_at.append(-1)


## The middle of a bay on the floor, as in Gallery.
func add(bay: Transform3D) -> void:
	_places.append(bay * Gallery.get_lamp())


## How much of the city is awake: by day nothing (EnvironmentLightingSystem).
func set_brightness(city_lights: float) -> void:
	_dusk = smoothstep(0.0, LampLights.DUSK, city_lights)


func _physics_process(_delta: float) -> void:
	if _places.is_empty() or Engine.get_physics_frames() % EVERY_TICKS != 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var near: Array[Array] = []
	for i in _places.size():
		var away := eye.distance_to(_places[i].origin)
		if away < REACH:
			near.append([away, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), LIGHTS))
	var wanted := near.map(func(entry: Array) -> int: return entry[1])
	for i in LIGHTS:
		if _at[i] >= 0 and not wanted.has(_at[i]):
			_at[i] = -1
	for well: int in wanted:
		if not _at.has(well):
			var free := _at.find(-1)
			_at[free] = well
			_lights[free].transform = _places[well]
	for i in LIGHTS:
		var light := _lights[i]
		light.visible = _at[i] >= 0
		if _at[i] < 0:
			continue
		var place := wanted.find(_at[i])
		light.light_color = DAY.lerp(NIGHT, _dusk)
		light.light_energy = lerpf(DAY_ENERGY, NIGHT_ENERGY, _dusk) * smoothstep(REACH, DIM_FROM, near[place][0])
		light.shadow_enabled = place < WITH_SHADOWS


## What the pillars leave of the light: a stripe across the floor, seen from the lamp.
static func _make_stripe() -> ImageTexture:
	const SIZE: int = 128
	const SOFT: float = 0.3
	var lamp := Gallery.get_lamp()
	var wide := tan(deg_to_rad(ANGLE))
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var ray := lamp.basis * Vector3(((x + 0.5) / SIZE * 2.0 - 1.0) * wide, (1.0 - (y + 0.5) / SIZE * 2.0) * wide, -1.0)
			var light := 0.0
			if ray.y < -0.05:
				var on_floor := lamp.origin - ray * lamp.origin.y / ray.y
				var aside := absf(on_floor.z - Gallery.get_lit(on_floor.x))
				light = smoothstep(Gallery.LIT_HALF + SOFT, Gallery.LIT_HALF - SOFT, aside) \
						* smoothstep(-11.0, -10.0, on_floor.x) * smoothstep(Gallery.LIT_TO + 1.6, Gallery.LIT_TO, on_floor.x)
			image.set_pixel(x, y, Color(light, light, light))
	return ImageTexture.create_from_image(image)

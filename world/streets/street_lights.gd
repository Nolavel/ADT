# =============================================================================
# street_lights.gd — StreetLights: what lights people in a street whose own light is baked.
#
# A few lights, lent to the places nearest to the eye, as LampLights does. Those on posts light
# the ground as well and throw the shadows of whoever walks under them, and of nobody else: the
# houses are not asked. Under canopies and before shops it is only a glow on whoever is there.
# Whoever walks through the beam of a floodlight turns cold in it.
# =============================================================================
extends Node3D
class_name StreetLights

const POSTS: int = 4
const GLOWS: int = 10
const EVERY_TICKS: int = 8
const POST_REACH: float = 62.0
const GLOW_REACH: float = 34.0
const POST_ENERGY: float = 36.0
const GLOW_ENERGY: float = 3.2
const BEAM_ENERGY: float = 1.5
const BEAM_RANGE: float = 150.0
const POST_COLOR: Color = Color(1.0, 0.66, 0.32)
const GLOW_COLOR: Color = Color(1.0, 0.64, 0.34)
const BEAM_COLOR: Color = Color(0.71, 0.92, 0.96)
## What mirrors bring down by day, and how much of a floodlight is left there by night.
const SUN_ENERGY: float = 3.0
const SUN_COLOR: Color = Color(1.0, 0.80, 0.52)
const NIGHT_SHARE: float = 0.35
## Whoever moves, and everything else that is not part of a street.
const PEOPLE: int = 0xFFFFF & ~(StreetView.HOUSES | StreetView.GROUND)

var _posts: Array[Transform3D] = []
var _glows: Array[Transform3D] = []
var _post_lights: Array[Light3D] = []
var _glow_lights: Array[Light3D] = []
var _beams: Array[SpotLight3D] = []
## Those of them that are the sun by day.
var _sunbeams: Array[SpotLight3D] = []
var _post_at: PackedInt32Array = PackedInt32Array()
var _glow_at: PackedInt32Array = PackedInt32Array()
var _brightness: float = 1.0


func _ready() -> void:
	name = "StreetLights"
	for i in POSTS:
		var light := SpotLight3D.new()
		light.spot_range = 15.0
		light.spot_angle = 54.0
		light.spot_attenuation = 2.0
		light.spot_angle_attenuation = 0.8
		light.light_color = POST_COLOR
		light.light_cull_mask = PEOPLE | StreetView.GROUND
		light.shadow_enabled = true
		light.shadow_caster_mask = PEOPLE
		light.shadow_blur = 1.6
		light.light_size = 0.2
		_add(light, _post_lights, _post_at)
	for i in GLOWS:
		var light := OmniLight3D.new()
		light.omni_range = 5.6
		light.omni_attenuation = 1.2
		light.light_color = GLOW_COLOR
		light.light_cull_mask = PEOPLE
		light.light_specular = 0.4
		_add(light, _glow_lights, _glow_at)


func add(view: StreetView) -> void:
	for lamp in view.piece.lamps:
		_posts.append(view.global_transform * lamp)
	for glow in view.piece.glows:
		_glows.append(view.global_transform.translated_local(glow))
	for i in view.piece.shafts.size():
		_add_beam(view.global_transform * view.piece.shafts[i], view.piece.shaft_sizes[i], view.piece.is_sunny)


## How much of the city is awake (EnvironmentLightingSystem). Between the houses they burn all day.
func set_brightness(city_lights: float) -> void:
	var dusk := smoothstep(0.0, LampLights.DUSK, city_lights)
	_brightness = lerpf(0.7, 1.0, dusk)
	for beam in _beams:
		beam.light_energy = BEAM_ENERGY * dusk
		beam.visible = dusk > 0.0
	for beam in _sunbeams:
		beam.light_energy = lerpf(SUN_ENERGY, BEAM_ENERGY * NIGHT_SHARE, dusk)
		beam.light_color = SUN_COLOR.lerp(BEAM_COLOR, dusk)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % EVERY_TICKS != 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_lend(_posts, _post_lights, _post_at, POST_REACH, POST_ENERGY * _brightness, camera.global_position)
	_lend(_glows, _glow_lights, _glow_at, GLOW_REACH, GLOW_ENERGY * _brightness, camera.global_position)


func _add(light: Light3D, to: Array[Light3D], at: PackedInt32Array) -> void:
	light.visible = false
	light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(light)
	to.append(light)
	at.append(-1)


## As bright at its foot as at the lamp: the bake has it that way too. -Z along it, (how long, how wide at the lamp, at its foot).
func _add_beam(place: Transform3D, size: Vector3, is_sunny: bool) -> void:
	var beam := SpotLight3D.new()
	beam.spot_range = size.x * 1.3
	beam.spot_angle = rad_to_deg(atan(size.z / size.x))
	beam.spot_attenuation = 0.0
	beam.light_color = BEAM_COLOR
	beam.light_cull_mask = PEOPLE
	beam.light_specular = 0.6
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = BEAM_RANGE
	beam.distance_fade_length = 20.0
	beam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(beam)
	beam.global_transform = place
	(_sunbeams if is_sunny else _beams).append(beam)


## Each to one of the nearest places; it grows dim towards the end of its reach, and changes places in the dark.
func _lend(places: Array[Transform3D], lights: Array[Light3D], at: PackedInt32Array, reach: float, energy: float, eye: Vector3) -> void:
	var near: Array[Array] = []
	for i in places.size():
		var away := eye.distance_to(places[i].origin)
		if away < reach:
			near.append([away, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), lights.size()))
	var wanted := near.map(func(entry: Array) -> int: return entry[1])
	## With all of them lent the farthest is dark before another takes over from it.
	var end: float = near[-1][0] + 0.5 if near.size() == lights.size() else reach
	for i in lights.size():
		if at[i] >= 0 and not wanted.has(at[i]):
			at[i] = -1
	for place: int in wanted:
		if not at.has(place):
			var free := at.find(-1)
			at[free] = place
			lights[free].global_transform = places[place]
	for i in lights.size():
		lights[i].visible = at[i] >= 0
		if at[i] >= 0:
			lights[i].light_energy = energy * smoothstep(end, end * 0.72, near[wanted.find(at[i])][0])

# =============================================================================
# brpd_cruiser.gd — BrpdCruiser: what the police fly, with its lamps and its searchlight.
#
# Its AIHoverController steers it, CityTrafficAndPatrolSystem sends it. What one sees comes
# from Blender (tools/coachwork/cruiser.py), people see most of it from below.
#
# On its round the red and the blue lamps burn low and the searchlight strays over what is
# ahead. On a call they flash and throw their colours down. A cruiser stops near the place,
# not right above it (AIHoverController.arrival_radius), so the searchlight has to find it.
# It lights the PLACE it has been told, never somebody: docs/blackrock_authorities.md.
# =============================================================================
extends HoverBase
class_name BrpdCruiser

const HULL: Vector3 = Vector3(2.6, 1.6, 5.6)
const COAT: Color = Color("2a3442")
const MODEL: PackedScene = preload("res://assets/vehicles/cruiser.glb")
const BEAM: Shader = preload("res://vfx/shaders/searchlight_cone.gdshader")
## Up to here it has its lines, farther off its outline will do, metres.
const LINES: float = 130.0
## How high its bars of light are, and the middle of the blue lamp on its flank
## (HoverFleet.make_outline_finish).
const BARS_AT: Vector2 = Vector2(-0.205, 0.02)
const BEACON_AT: Vector3 = Vector3(2.11, -0.08, 1.52)

const EYE_AT: Vector3 = Vector3(0.0, -0.74, -1.72)
## Of the searchlight, metres.
const REACH: float = 95.0
const MOUTH: float = 18.0
## It turns no farther from straight down than this, radians.
const EYE_TURNS: float = 1.15
## On the way to a place it looks for it from here on, metres.
const LOOKS_FROM: float = 140.0
## It goes round the place, metres and seconds.
const CIRCLE: float = 2.2
const ROUND_TIME: float = 6.0
## How well one sees it in the air on a round, and over a place by day and by night.
const HAZE: float = 0.22
const HAZE_THERE: Vector2 = Vector2(0.30, 0.55)

## On a round, and between two flashes.
const LOW: float = 0.35
const OUT: float = 0.06
## How often red and blue take turns, a second. What they throw on a whole deck swells and
## fades: that much light must not flicker.
const TURNS: float = 1.0
## In the sun nobody sees the colours, and less of the searchlight.
const COLOURS: float = 60.0
const SEARCH: float = 140.0
const SEARCH_BY_DAY: float = 0.4
const RED: Color = Color("ff2a22")
const BLUE: Color = Color("2f86ff")
## Farther than this from the camera its lights are not worth their price, metres, and
## before that their shadows.
const LIGHTS_RANGE: float = 220.0
const SHADOWS_RANGE: float = 90.0
const FADE: float = 40.0

var controller := AIHoverController.new()
var stratum: WorldSystems.Stratum
var hailer := Speaker.new(&"hailer")
## 1 when the lamps of the ways burn, 0 by day.
var night: float = 0.0

var _scene: Vector3 = Vector3.INF
## Seconds, with a start of its own.
var _age: float = randf() * 60.0
## What has red and blue lamps, from near and from afar.
var _lamps: Array[MeshInstance3D] = []
var _shown: Vector2 = Vector2.ZERO
## The drum under its chin. What shines out of it hangs on it.
var _eye: MeshInstance3D
## The searchlight as one sees it in the air, from the lamp down.
var _beam: Node3D
var _air: MeshInstance3D
var _haze: float = HAZE
var _spot: SpotLight3D
var _colours: Array[SpotLight3D] = []

static var _outline: ShaderMaterial = null
static var _shade: StandardMaterial3D = null
static var _light: ShaderMaterial = null


func _init(on_stratum: WorldSystems.Stratum, waypoints: PackedVector3Array) -> void:
	stratum = on_stratum
	position = waypoints[0]
	collision_layer = 0
	collision_mask = CollisionLayers.FLOOR | CollisionLayers.WALL
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	max_speed = 58.0
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = HULL
	solid.shape = box
	add_child(solid)
	_add_model()
	controller.name = "AIHoverController"
	controller.waypoints = waypoints
	controller.cruise_speed_ratio = 0.75
	controller.dwell_duration = 0.0
	controller.active_radius = 2200.0
	controller.reached_the_scene.connect(func() -> void:
			hailer.say([SoundSystems.pick_line("hailer")], 1.5))
	add_child(controller)
	add_child(hailer)
	add_to_group(BrpdRadio.GROUP)


## Goes there along the route, stays that many seconds and comes back.
func answer(place: Vector3, route: PackedVector3Array, duration: float) -> void:
	_scene = place
	controller.set_dispatch_route(route, duration)


func _physics_process(delta: float) -> void:
	super(delta)
	_age += delta
	_turn_eye(delta)


func _process(_delta: float) -> void:
	var is_answering := controller.is_answering()
	var flash := _get_flash() if is_answering else Vector2(LOW, LOW)
	if flash != _shown:
		_shown = flash
		for part in _lamps:
			part.set_instance_shader_parameter(&"beacons", flash)
	var camera := get_viewport().get_camera_3d()
	var is_lit := is_answering and camera != null \
			and camera.global_position.distance_to(global_position) < LIGHTS_RANGE
	_spot.visible = is_lit
	_spot.light_energy = SEARCH * lerpf(SEARCH_BY_DAY, 1.0, night)
	var swell := sin(_age * TAU * TURNS) * night
	for i in 2:
		var bright := swell if i == 0 else -swell
		## One of them at a time, and with it one shadow.
		_colours[i].visible = is_lit and bright > 0.01
		_colours[i].light_energy = COLOURS * bright


## Red, then blue, two short ones each.
func _get_flash() -> Vector2:
	var turn := fposmod(_age * TURNS, 1.0) * 2.0
	var part := fposmod(turn, 1.0)
	var is_on := part < 0.28 or part > 0.42 and part < 0.70
	var bright := 1.0 if is_on else OUT
	return Vector2(bright, OUT) if turn < 1.0 else Vector2(OUT, bright)


func _turn_eye(delta: float) -> void:
	var goal := Quaternion.from_euler(Vector3(
			deg_to_rad(24.0 + sin(_age * 0.85) * 14.0), 0.0, deg_to_rad(cos(_age * 0.62) * 16.0)))
	var reach := REACH
	var haze := HAZE
	if controller.is_answering() and _eye.global_position.distance_to(_scene) < LOOKS_FROM:
		var turn := _age * TAU / ROUND_TIME
		var to := _scene + Vector3(cos(turn), 0.0, sin(turn)) * CIRCLE - _eye.global_position
		var look := ((_eye.get_parent() as Node3D).global_basis.inverse() * to).normalized()
		var angle := Vector3.DOWN.angle_to(look)
		if angle > 0.001:
			goal = Quaternion(Vector3.DOWN.cross(look).normalized(), minf(angle, EYE_TURNS))
		## It fades towards its end, so that lies well below the ground.
		reach = minf(to.length() * 1.7, REACH)
		haze = lerpf(HAZE_THERE.x, HAZE_THERE.y, night)
	var part := 1.0 - exp(-3.0 * delta)
	_eye.quaternion = _eye.quaternion.slerp(goal, part)
	_beam.scale = _beam.scale.lerp(Vector3.ONE * reach / REACH, part)
	if absf(_haze - haze) > 0.001:
		_haze = lerpf(_haze, haze, part)
		_air.set_instance_shader_parameter(&"intensity", _haze)


func _add_model() -> void:
	if _outline == null:
		_outline = HoverFleet.make_outline_finish(BARS_AT, BEACON_AT)
		## By its far side, seen from the sun, as in HoverFleet.
		_shade = StandardMaterial3D.new()
		_shade.cull_mode = BaseMaterial3D.CULL_FRONT
		_light = ShaderMaterial.new()
		_light.shader = BEAM
	var model := MODEL.instantiate() as Node3D
	model.name = "BodyMesh"
	add_child(model)
	body_mesh_path = NodePath("BodyMesh")
	var body := model.get_node(^"Body") as MeshInstance3D
	var far := model.get_node(^"Far") as MeshInstance3D
	var shade := MeshInstance3D.new()
	shade.mesh = far.mesh
	shade.material_override = _shade
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	model.add_child(shade)
	_eye = model.get_node(^"Eye")
	_eye.position = EYE_AT
	for part: MeshInstance3D in [body, _eye, far]:
		HoverFleet.dress(part, COAT, LINES, AABB())
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.visibility_range_end = LINES
	_eye.visibility_range_end = LINES
	far.visibility_range_begin = LINES
	far.material_override = _outline
	_lamps = [body, far]
	_add_lights(model)


func _add_lights(model: Node3D) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.22
	cone.bottom_radius = MOUTH
	cone.height = REACH
	cone.radial_segments = 14
	cone.rings = 1
	_air = MeshInstance3D.new()
	_air.mesh = cone
	_air.position.y = -REACH * 0.5
	_air.material_override = _light
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam = Node3D.new()
	_beam.position.y = -0.24
	_beam.add_child(_air)
	_eye.add_child(_beam)
	_spot = _make_light(Color(0.84, 0.92, 1.0), REACH, rad_to_deg(atan(MOUTH / REACH)))
	_spot.position.y = -0.3
	_eye.add_child(_spot)
	for side: float in [-1.0, 1.0]:
		var colour := _make_light(RED if side < 0.0 else BLUE, 70.0, 62.0)
		colour.position = Vector3(side * 2.2, -0.5, 1.5)
		model.add_child(colour)
		_colours.append(colour)


## Looks down.
static func _make_light(color: Color, reach: float, angle: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.rotation.x = -PI * 0.5
	light.light_color = color
	light.spot_range = reach
	light.spot_angle = angle
	## Or it would flash in every room under a roof.
	light.shadow_enabled = true
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHTS_RANGE - FADE
	light.distance_fade_shadow = SHADOWS_RANGE
	light.distance_fade_length = FADE
	light.visible = false
	return light

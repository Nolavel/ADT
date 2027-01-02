# =============================================================================
# votive_projector.gd — VotiveProjector, the visible half of the Votive
# (docs/attribution.md §6): a physical temple-mounted optical capsule ("таблетка")
# worn at the right temple, projecting a translucent, curved 16:10 holographic
# display in front of the face via a delicate optical fan.
#
# Performance & Rendering Architecture (Forward+):
# - ALL live Votives (~25-35 bodies in CrowdSystem + Player) share ONE
#   ShaderMaterial for the screen (votive_screen.gdshader + 16-channel 1024x1024
#   votive_atlas.png) and ONE ShaderMaterial for the optical beam
#   (votive_beam.gdshader), plus shared capsule meshes & materials.
# - Per-person variety (living crowd unfurl/collapse rhythm ~54% duty cycle,
#   periodic 7.5-12.5 s content channel flips, live text scroll & audio pulse)
#   runs 100% on GPU via GeometryInstance3D.set_instance_shader_parameter()
#   with ZERO SubViewports and ZERO per-frame GDScript cost while IDLE.
# - Synthetic/robot owners allocate zero geometry/materials (no-op).
# - Canonical witness broadcast (TRANSMITTING) immediately forces 100% deploy
#   onto crimson Slot 15 and runs the exact 3-flash -> solid-red countdown
#   (RED · off · RED · off · RED · SOLID) readable across 40+ m.
# - Player sets auto_cycle = false so the screen stays collapsed on the temple
#   while walking and diegetically unfurls when [I] Inventory or [M] Map opens.
# =============================================================================
extends Node3D
class_name VotiveProjector

enum State { IDLE, TRANSMITTING, DARK }

const SCREEN_SHADER: Shader = preload("res://vfx/shaders/votive_screen.gdshader")
const BEAM_SHADER: Shader = preload("res://vfx/shaders/votive_beam.gdshader")
const CONTENT_ATLAS: Texture2D = preload("res://assets/textures/votive/votive_atlas.png")

## Aspect ratio of the curved holographic display (16:10 -> 16 x 10 cm at projection_size = 0.1).
const SCREEN_ASPECT: float = 1.60
const SCREEN_CURVE_SEGMENTS: int = 6
const SCREEN_CURVE_DEPTH: float = 0.016

## Shared static GPU resources — allocated once across all Votives in the scene.
static var _shared_screen_mat: ShaderMaterial = null
static var _shared_beam_mat: ShaderMaterial = null
static var _shared_capsule_body_mat: StandardMaterial3D = null
static var _shared_capsule_rim_mat: StandardMaterial3D = null
static var _shared_lens_calm_mat: StandardMaterial3D = null
static var _shared_lens_alert_mat: StandardMaterial3D = null
static var _shared_lens_dark_mat: StandardMaterial3D = null
static var _shared_body_mesh: CylinderMesh = null
static var _shared_rim_mesh: CylinderMesh = null
static var _shared_lens_mesh: CylinderMesh = null
static var _star_look: StandardMaterial3D = null
## Long enough for the picture to be drawn in its light (VotiveCamera).
const FLASHES_FOR: float = 0.09
## How wide the light at the temple is just before that, metres, and how much larger a notice is than what one reads oneself.
const AIMS_WITH: float = 0.34
const NOTICE_GROWS: float = 1.7

@export_group("Placement")
## Local offset from the Head bone origin to the center of the floating screen.
@export var bone_local_offset: Vector3 = Vector3(0.0, 0.0, 0.45)
## Local offset from the Head bone origin to the right-temple capsule ("таблетка"),
## seated at the forward temple just beside the outer eye corner.
@export var temple_local_offset: Vector3 = Vector3(-0.079, 0.103, 0.068)
## For a rig whose head bone lies otherwise than the humanoid profile.
@export var bone_rotation_compensation_deg: Vector3 = Vector3.ZERO

@export_group("Projection")
## Vertical height of the curved 16:10 display in metres (0.078 m -> ~12.5 x 7.8 cm).
@export var projection_size: float = 0.078
## Flips the curved screen 180° around its own vertical axis if needed.
@export var flip_facing: bool = false

@export_group("Transmission")
## Number of red/off flashes before holding solid crimson at the end of PENDING.
@export var flash_count: int = 3
## Fraction of the transmission window spent solid crimson after the flashes.
@export_range(0.05, 0.9) var solid_hold_ratio: float = 0.25

@export_group("Visual")
@export var idle_color: Color = Color(0.24, 0.56, 0.68)
@export var alert_color: Color = Color(1.0, 0.14, 0.08)
@export var emission_energy: float = 3.2

var _state: State = State.IDLE
var _transmit_duration: float = 3.0
var _transmit_timer: float = 0.0
var _configured: bool = false
var _available: bool = false
var _auto_cycle: bool = true
var _manual_deploy: float = 0.0
var _seed: float = 0.0

var _screen_mesh: MeshInstance3D = null
var _beam_mesh: MeshInstance3D = null
var _temple_root: Node3D = null
var _lens_mesh: MeshInstance3D = null
var _deploy_tween: Tween = null
var _lamp_light: SpotLight3D = null
var _lamp_cone: MeshInstance3D = null
var _lamp_enabled: bool = false
var _is_on_air: bool = false
var _air_glow: Node3D = null
var _aim: MeshInstance3D = null
var _notice_tween: Tween = null


func _ready() -> void:
	position = bone_local_offset
	rotation_degrees = bone_rotation_compensation_deg


func _exit_tree() -> void:
	if _deploy_tween != null and _deploy_tween.is_valid():
		_deploy_tween.kill()


## Configures whether the owner has a Votive. One-time ownership decision:
## synthetic/robot owners allocate no geometry or materials (no-op).
func configure_available(is_available: bool) -> void:
	if _configured:
		if _available != is_available:
			push_warning("[VotiveProjector] availability cannot change after configuration")
		return
	_configured = true
	_available = is_available
	if not _available:
		_state = State.DARK
		return
	_seed = randf_range(0.5, 999.5)
	_ensure_shared_resources()
	_build_projection()
	_apply_idle_visual()


## Controls whether IDLE uses autonomous GPU crowd rhythm (true, default for NPCs)
## or explicit manual deployment via set_screen_deployed() (false, used by Player).
func set_auto_cycle(enabled: bool) -> void:
	_auto_cycle = enabled
	if _available and _state == State.IDLE:
		_apply_idle_visual()


## Smoothly unfurls or collapses the holographic screen when auto_cycle is false.
func set_screen_deployed(deployed: bool, instant: bool = false) -> void:
	if not _available:
		return
	var target: float = 1.0 if deployed else 0.0
	if _deploy_tween != null and _deploy_tween.is_valid():
		_deploy_tween.kill()
	if instant:
		_set_manual_deploy(target)
		return
	var dur: float = 0.36 if deployed else 0.24
	_deploy_tween = create_tween()
	_deploy_tween.set_ease(Tween.EASE_OUT if deployed else Tween.EASE_IN)
	_deploy_tween.set_trans(Tween.TRANS_CUBIC if deployed else Tween.TRANS_QUAD)
	_deploy_tween.tween_method(_set_manual_deploy, _manual_deploy, target, dur)


## Toggles the restrained practical light beam emitted directly from the right-
## temple Votive capsule. Lazily allocated only on callers that use it (player),
## adding zero lights or meshes to crowd NPCs.
func set_lamp_enabled(enabled: bool) -> void:
	if not _available:
		return
	_lamp_enabled = enabled
	if enabled:
		_ensure_lamp()
	if _lamp_light != null:
		_lamp_light.visible = enabled
	if _lamp_cone != null:
		_lamp_cone.visible = enabled


func toggle_lamp() -> bool:
	set_lamp_enabled(not _lamp_enabled)
	return _lamp_enabled


func is_lamp_enabled() -> bool:
	return _lamp_enabled


func _ensure_lamp() -> void:
	if _lamp_light != null:
		return
	var temple_rel: Vector3 = temple_local_offset - bone_local_offset
	var origin: Vector3 = temple_rel + Vector3(-0.004, 0.0, 0.008)

	# Restrained practical alley light: warm-pale diode tint, soft feathered cone,
	# shadowless so it stays cheap and never flickers against the hood/head.
	_lamp_light = SpotLight3D.new()
	_lamp_light.name = "VotiveLamp"
	_lamp_light.position = origin
	_lamp_light.rotation_degrees = Vector3(-5.0, 180.0, 0.0)
	_lamp_light.light_color = Color(0.95, 0.91, 0.82)
	_lamp_light.light_energy = 1.65
	_lamp_light.light_specular = 0.25
	_lamp_light.spot_range = 13.5
	_lamp_light.spot_attenuation = 1.4
	_lamp_light.spot_angle = 32.0
	_lamp_light.spot_angle_attenuation = 1.8
	_lamp_light.shadow_enabled = false
	_lamp_light.visible = false
	add_child(_lamp_light)

	# Subtle 0.72 m feathered volumetric optical mist cone radiating from the temple lens.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.004
	cone.bottom_radius = 0.19
	cone.height = 0.72
	cone.radial_segments = 24
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = load("res://vfx/shaders/votive_lamp_beam.gdshader") as Shader
	cone_mat.set_shader_parameter(&"beam_color", Color(0.95, 0.90, 0.78, 1.0))
	cone_mat.set_shader_parameter(&"intensity", 0.15)
	_lamp_cone = MeshInstance3D.new()
	_lamp_cone.name = "VotiveLampCone"
	_lamp_cone.mesh = cone
	_lamp_cone.material_override = cone_mat
	_lamp_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_cone.position = Vector3(0.0, 0.0, -0.36)
	_lamp_cone.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_lamp_cone.visible = false
	_lamp_light.add_child(_lamp_cone)


## Called once per physics frame by owning body. No-op outside TRANSMITTING.
func update_projection(delta: float) -> void:
	if not _available or _state != State.TRANSMITTING:
		return
	_transmit_timer = minf(_transmit_timer + delta, _transmit_duration)
	_update_transmit_visual()


func start_transmitting(duration: float) -> void:
	if not _available:
		return
	_end_aim()
	_end_notice()
	_state = State.TRANSMITTING
	_transmit_duration = maxf(duration, 0.01)
	_transmit_timer = 0.0
	_set_instance_param(&"alert_level", 1.0)
	_set_instance_param(&"alert_flash", 1.0)
	_set_lens_material(_shared_lens_alert_mat)


func go_idle() -> void:
	if not _available:
		return
	_state = State.IDLE
	_transmit_timer = 0.0
	_apply_idle_visual()


## It is being pointed at somebody: a light at the temple that grows until it takes him.
func take_aim(seconds: float) -> void:
	if not _available:
		return
	_end_aim()
	_aim = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _get_star_look()
	_aim.mesh = quad
	_aim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim.position = temple_local_offset - bone_local_offset + Vector3(-0.05, 0.01, 0.05)
	_aim.scale = Vector3.ONE * 0.04
	add_child(_aim)
	_aim.create_tween().tween_property(_aim, ^"scale", Vector3.ONE * AIMS_WITH, maxf(seconds, 0.05))


func _end_aim() -> void:
	if is_instance_valid(_aim):
		_aim.queue_free()
	_aim = null


## The one the city looks for, before the eyes of whoever wears it: they hold somebody against it. It folds by itself.
func show_notice(seconds: float) -> void:
	if not _available or _state != State.IDLE:
		return
	_end_notice()
	_set_instance_param(&"votive_mode", 2.0)
	_notice_tween = create_tween()
	_notice_tween.tween_method(_unfold_notice, 0.0, 1.0, 0.22)
	_notice_tween.tween_interval(maxf(seconds - 0.4, 0.1))
	_notice_tween.tween_method(_unfold_notice, 1.0, 0.0, 0.18)
	_notice_tween.tween_callback(_apply_idle_visual)


func _unfold_notice(how_far: float) -> void:
	_set_instance_param(&"manual_deploy", how_far)
	_screen_mesh.scale = Vector3.ONE * lerpf(1.0, NOTICE_GROWS, how_far)


func _end_notice() -> void:
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = null
	if _screen_mesh != null:
		_screen_mesh.scale = Vector3.ONE


## It has taken a picture. One sees from across the street who did, and he stands in that light.
func flash() -> void:
	if not _available:
		return
	var light := OmniLight3D.new()
	light.light_color = Color(0.86, 0.94, 1.0)
	light.light_energy = 5.0
	light.omni_range = 11.0
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.position = temple_local_offset - bone_local_offset + Vector3(-0.06, 0.02, 0.10)
	add_child(light)
	var star := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.95
	quad.material = _get_star_look()
	star.mesh = quad
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_child(star)
	var tween := light.create_tween()
	tween.tween_interval(FLASHES_FOR)
	tween.tween_property(light, ^"light_energy", 0.0, 0.16)
	tween.parallel().tween_property(star, ^"scale", Vector3.ONE * 0.05, 0.16)
	tween.tween_callback(light.queue_free)


static func _get_star_look() -> StandardMaterial3D:
	if _star_look == null:
		_star_look = _make_glow(Color(1.0, 1.0, 1.0), Color(0.45, 0.62, 0.85))
	return _star_look


## A round spot of light that turns to whoever looks.
static func _make_glow(middle: Color, around: Color) -> StandardMaterial3D:
	var gradient := Gradient.new()
	gradient.set_color(0, middle)
	gradient.set_color(1, Color.BLACK)
	gradient.add_point(0.18, around)
	var spot := GradientTexture2D.new()
	spot.gradient = gradient
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = spot
	look.disable_fog = true
	return look


## Whoever wears it is being looked for: the lens burns red, and one sees that from behind as well.
func set_on_air(is_on_air: bool) -> void:
	_is_on_air = is_on_air
	if not _available:
		return
	if is_on_air and _air_glow == null:
		_make_air_glow()
	if _air_glow != null:
		_air_glow.visible = is_on_air and _state != State.DARK
	if _state == State.IDLE:
		_set_lens_material(_shared_lens_alert_mat if is_on_air else _shared_lens_calm_mat)


func get_lens_position() -> Vector3:
	return to_global(temple_local_offset - bone_local_offset)


func _make_air_glow() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.17
	quad.material = _make_glow(Color(1.0, 0.42, 0.28), Color(0.85, 0.12, 0.06))
	_air_glow = Node3D.new()
	_air_glow.name = "AirGlow"
	_air_glow.position = temple_local_offset - bone_local_offset + Vector3(-0.045, 0.0, -0.01)
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_air_glow.add_child(halo)
	## On his cheek and his shoulder.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.16, 0.08)
	light.light_energy = 0.9
	light.light_specular = 0.2
	light.omni_range = 0.75
	light.shadow_enabled = false
	_air_glow.add_child(light)
	add_child(_air_glow)


func go_dark() -> void:
	if not _available:
		return
	_state = State.DARK
	_transmit_timer = 0.0
	set_lamp_enabled(false)
	_apply_dark_visual()


func get_state() -> State:
	return _state


static func _ensure_shared_resources() -> void:
	if _shared_screen_mat == null:
		_shared_screen_mat = ShaderMaterial.new()
		_shared_screen_mat.shader = SCREEN_SHADER
		_shared_screen_mat.set_shader_parameter(&"content_atlas", CONTENT_ATLAS)

	if _shared_beam_mat == null:
		_shared_beam_mat = ShaderMaterial.new()
		_shared_beam_mat.shader = BEAM_SHADER

	if _shared_capsule_body_mat == null:
		_shared_capsule_body_mat = StandardMaterial3D.new()
		_shared_capsule_body_mat.albedo_color = Color(0.10, 0.11, 0.13, 1.0)
		_shared_capsule_body_mat.metallic = 0.65
		_shared_capsule_body_mat.roughness = 0.36
		Lens.keep_clear(_shared_capsule_body_mat)

	if _shared_capsule_rim_mat == null:
		_shared_capsule_rim_mat = StandardMaterial3D.new()
		_shared_capsule_rim_mat.albedo_color = Color(0.82, 0.68, 0.38, 1.0)
		_shared_capsule_rim_mat.metallic = 0.85
		_shared_capsule_rim_mat.roughness = 0.28
		Lens.keep_clear(_shared_capsule_rim_mat)

	if _shared_lens_calm_mat == null:
		_shared_lens_calm_mat = StandardMaterial3D.new()
		_shared_lens_calm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_lens_calm_mat.albedo_color = Color(0.55, 0.86, 0.96, 1.0)
		_shared_lens_calm_mat.emission_enabled = true
		_shared_lens_calm_mat.emission = Color(0.45, 0.82, 0.94, 1.0)
		_shared_lens_calm_mat.emission_energy_multiplier = 2.2
		Lens.keep_clear(_shared_lens_calm_mat)

	if _shared_lens_alert_mat == null:
		_shared_lens_alert_mat = StandardMaterial3D.new()
		_shared_lens_alert_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_lens_alert_mat.albedo_color = Color(1.0, 0.22, 0.14, 1.0)
		_shared_lens_alert_mat.emission_enabled = true
		_shared_lens_alert_mat.emission = Color(1.0, 0.16, 0.08, 1.0)
		_shared_lens_alert_mat.emission_energy_multiplier = 4.0
		Lens.keep_clear(_shared_lens_alert_mat)

	if _shared_lens_dark_mat == null:
		_shared_lens_dark_mat = StandardMaterial3D.new()
		_shared_lens_dark_mat.albedo_color = Color(0.05, 0.06, 0.07, 1.0)
		_shared_lens_dark_mat.roughness = 0.25
		Lens.keep_clear(_shared_lens_dark_mat)

	if _shared_body_mesh == null:
		_shared_body_mesh = CylinderMesh.new()
		_shared_body_mesh.top_radius = 0.0075
		_shared_body_mesh.bottom_radius = 0.0080
		_shared_body_mesh.height = 0.0032
		_shared_body_mesh.radial_segments = 14
		_shared_body_mesh.rings = 1

	if _shared_rim_mesh == null:
		_shared_rim_mesh = CylinderMesh.new()
		_shared_rim_mesh.top_radius = 0.0084
		_shared_rim_mesh.bottom_radius = 0.0084
		_shared_rim_mesh.height = 0.0014
		_shared_rim_mesh.radial_segments = 14
		_shared_rim_mesh.rings = 1

	if _shared_lens_mesh == null:
		_shared_lens_mesh = CylinderMesh.new()
		_shared_lens_mesh.top_radius = 0.0024
		_shared_lens_mesh.bottom_radius = 0.0026
		_shared_lens_mesh.height = 0.0018
		_shared_lens_mesh.radial_segments = 10
		_shared_lens_mesh.rings = 1


func _build_projection() -> void:
	var h: float = maxf(projection_size, 0.04)
	var w: float = h * SCREEN_ASPECT
	var curve_d: float = SCREEN_CURVE_DEPTH * (h / 0.10)

	# 1. Slightly curved 16:10 holographic display
	_screen_mesh = MeshInstance3D.new()
	_screen_mesh.name = "VotiveScreen"
	_screen_mesh.mesh = _build_curved_screen_mesh(w, h, curve_d)
	_screen_mesh.material_override = _shared_screen_mat
	_screen_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen_mesh.rotation_degrees.y = 180.0 if flip_facing else 0.0
	add_child(_screen_mesh)

	# 2. Physical right-temple capsule ("таблетка") in VotiveProjector local space
	var temple_rel: Vector3 = temple_local_offset - bone_local_offset
	_temple_root = Node3D.new()
	_temple_root.name = "TempleCapsule"
	_temple_root.position = temple_rel
	# Flat against the right temple (-X outward normal), tilted slightly forward toward the screen
	_temple_root.rotation_degrees = Vector3(0.0, 14.0, 90.0)
	add_child(_temple_root)

	var body_mi := MeshInstance3D.new()
	body_mi.mesh = _shared_body_mesh
	body_mi.material_override = _shared_capsule_body_mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_temple_root.add_child(body_mi)

	var rim_mi := MeshInstance3D.new()
	rim_mi.mesh = _shared_rim_mesh
	rim_mi.material_override = _shared_capsule_rim_mat
	rim_mi.position = Vector3(0.0, 0.0004, 0.0)
	rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_temple_root.add_child(rim_mi)

	_lens_mesh = MeshInstance3D.new()
	_lens_mesh.mesh = _shared_lens_mesh
	_lens_mesh.material_override = _shared_lens_calm_mat
	_lens_mesh.position = Vector3(0.0, 0.0014, 0.0)
	_lens_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_temple_root.add_child(_lens_mesh)

	# 3. Delicate translucent optical projection fan from temple lens to screen corners
	var lens_origin: Vector3 = temple_rel + Vector3(-0.002, 0.0, 0.004)
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "ProjectionBeam"
	_beam_mesh.mesh = _build_beam_fan_mesh(lens_origin, w, h, curve_d)
	_beam_mesh.material_override = _shared_beam_mat
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_mesh)

	_set_instance_param(&"votive_seed", _seed)
	_set_instance_param(&"manual_deploy", _manual_deploy)
	_set_instance_param(&"alert_level", 0.0)
	_set_instance_param(&"alert_flash", 1.0)


func _build_curved_screen_mesh(w: float, h: float, curve_depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w: float = w * 0.5
	var half_h: float = h * 0.5
	var segs: int = SCREEN_CURVE_SEGMENTS

	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var x0: float = lerpf(-half_w, half_w, u0)
		var x1: float = lerpf(-half_w, half_w, u1)
		# Gentle concave bow curving slightly back toward the viewer's eyes (-Z)
		var t0: float = (u0 - 0.5) * 2.0
		var t1: float = (u1 - 0.5) * 2.0
		var z0: float = -curve_depth * (t0 * t0)
		var z1: float = -curve_depth * (t1 * t1)

		var tl := Vector3(x0, half_h, z0)
		var tr := Vector3(x1, half_h, z1)
		var bl := Vector3(x0, -half_h, z0)
		var br := Vector3(x1, -half_h, z1)

		# Triangle 1
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(tl)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(tr)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(br)
		# Triangle 2
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(tl)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(br)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(bl)

	st.generate_normals()
	return st.commit()


func _build_beam_fan_mesh(origin: Vector3, w: float, h: float, curve_depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.46
	var hh: float = h * 0.44
	var z_edge: float = -curve_depth * 0.85

	var tl := Vector3(-hw, hh, z_edge)
	var tr := Vector3(hw, hh, z_edge)
	var br := Vector3(hw, -hh, z_edge)
	var bl := Vector3(-hw, -hh, z_edge)

	# 4 feathered pyramid faces from temple lens origin to screen corners
	var edges: Array[Array] = [
		[tl, tr],
		[tr, br],
		[br, bl],
		[bl, tl],
	]
	for pair: Array in edges:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(origin)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(b)

	return st.commit()


func _apply_idle_visual() -> void:
	_end_aim()
	_end_notice()
	_set_instance_param(&"alert_level", 0.0)
	_set_instance_param(&"alert_flash", 1.0)
	_set_instance_param(&"votive_mode", 0.0 if _auto_cycle else 1.0)
	_set_instance_param(&"manual_deploy", _manual_deploy)
	_set_lens_material(_shared_lens_alert_mat if _is_on_air else _shared_lens_calm_mat)
	if _air_glow != null:
		_air_glow.visible = _is_on_air


func _apply_dark_visual() -> void:
	_end_aim()
	_end_notice()
	_set_instance_param(&"alert_level", 0.0)
	_set_instance_param(&"alert_flash", 0.0)
	_set_instance_param(&"votive_mode", -1.0)
	_set_lens_material(_shared_lens_dark_mat)
	if _air_glow != null:
		_air_glow.hide()


## Exact canonical RED · off · RED · off · RED · SOLID countdown (docs/attribution.md §6).
func _update_transmit_visual() -> void:
	var solid_start: float = _transmit_duration * (1.0 - solid_hold_ratio)
	var flash_on: bool = true
	if _transmit_timer < solid_start:
		var blink_period: float = solid_start / maxf(float(flash_count), 1.0)
		var phase: float = fmod(_transmit_timer, blink_period)
		flash_on = phase < blink_period * 0.55
	_set_instance_param(&"alert_level", 1.0)
	_set_instance_param(&"alert_flash", 1.0 if flash_on else 0.08)
	_set_lens_material(_shared_lens_alert_mat if flash_on else _shared_lens_dark_mat)


func _set_manual_deploy(val: float) -> void:
	_manual_deploy = clampf(val, 0.0, 1.0)
	_set_instance_param(&"manual_deploy", _manual_deploy)


func _set_instance_param(param: StringName, val: Variant) -> void:
	if _screen_mesh != null:
		_screen_mesh.set_instance_shader_parameter(param, val)
	if _beam_mesh != null:
		_beam_mesh.set_instance_shader_parameter(param, val)


func _set_lens_material(mat: StandardMaterial3D) -> void:
	if _lens_mesh != null and mat != null:
		_lens_mesh.material_override = mat

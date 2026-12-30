# =============================================================================
# iris_scan_effect_system.gd — IrisScanEffectSystem: 1.0 s visual optical ray
# from any IrisAccess scanner lens to a character's EyeAnchor (player or NPC).
#
# Not an autoload: registered once in world.gd's WORLD_SYSTEM_SCRIPTS and
# resolved by group (GROUP_IRIS_SCAN_SYSTEM), mirroring ShotEffectSystem and
# ComicEffectSystem.
#
# Design invariants:
# - Fixed pre-allocated pool (POOL_SIZE = 12): zero per-scan allocations, zero
#   Tweens, sleeps (`set_process(false)`) whenever idle (0.00 ms).
# - Live tracking across the full 1.0 s lifetime: re-reads scanner world pos
#   and target's `PersonRig.eye_anchor` every frame so turning the head or
#   stepping through a turnstile keeps the beam locked cleanly onto the eyes.
# - Safety cutoff: cleanly fades out early if target moves > MAX_SCAN_DIST or
#   turns head away > MAX_HEAD_ANGLE_DEG (never rubber-bands through skulls).
# - Crowd culling: skips spawning NPC scans beyond NPC_CULL_DIST from camera.
# =============================================================================
class_name IrisScanEffectSystem
extends Node3D

const GROUP_IRIS_SCAN_SYSTEM: StringName = &"iris_scan_system"

const POOL_SIZE: int = 12
const SCAN_DURATION: float = 1.0
const MIN_BEAM_LEN: float = 0.12
const MAX_SCAN_DIST: float = 4.6
const NPC_CULL_DIST: float = 26.0
const BREAK_FADE_RATE: float = 6.5

## Tapered optical beam radius at EyeAnchor end (top_radius = 1.0 -> ~1.1 cm, ~2.2 cm diameter across eyes).
const BEAM_RADIUS: float = 0.011
## Scanner aperture glint diameter & EyeAnchor reticle width (metres).
const LENS_GLINT_SIZE: float = 0.052
const EYE_GLINT_SIZE: float = 0.082
## Pull eye glint slightly toward scanner so it sits crisply in front of the eyes.
const EYE_PULL_FORWARD: float = 0.018
## Soft diffused light illuminating the face (eyes, nose bridge, cheeks, hood rim).
## Shadowless & capped to MAX_FACE_LIGHTS slots so crowd turnstiles stay cheap.
const MAX_FACE_LIGHTS: int = 2
const FACE_LIGHT_OFFSET: float = 0.22
const FACE_LIGHT_RANGE: float = 0.78
const FACE_LIGHT_ENERGY: float = 0.48

const BEAM_SHADER: Shader = preload("res://vfx/shaders/iris_scan_beam.gdshader")
const GLINT_SHADER: Shader = preload("res://vfx/shaders/iris_scan_glint.gdshader")

var _slots: Array[Dictionary] = []
var _beam_mesh: CylinderMesh = null
var _quad_mesh: QuadMesh = null
var _active_count: int = 0


func _ready() -> void:
	name = "IrisScanEffectSystem"
	add_to_group(GROUP_IRIS_SCAN_SYSTEM)
	_build_shared_meshes()
	for i: int in range(POOL_SIZE):
		_slots.append(_build_slot(i))
	set_process(false)


## Fires a 1.0 s optical iris-scan beam from `origin_node` (+ `origin_local`)
## directly to `target_body`'s EyeAnchor.
func fire(
		origin_node: Node3D,
		origin_local: Vector3,
		target_body: Node3D,
		verdict_color: Color = IrisAccess.GOOD,
		scan_color: Color = IrisAccess.EYE
	) -> void:
	if not is_instance_valid(origin_node) or not is_instance_valid(target_body):
		return

	var origin_world: Vector3 = origin_node.to_global(origin_local)
	var is_player: bool = target_body.is_in_group(&"player")
	if not is_player:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_squared_to(origin_world) > NPC_CULL_DIST * NPC_CULL_DIST:
			return

	var eye_anchor: Marker3D = resolve_eye_anchor(target_body)
	var eye_world: Vector3 = _read_eye_pos(target_body, eye_anchor)
	var dist: float = origin_world.distance_to(eye_world)
	if dist < MIN_BEAM_LEN or dist > MAX_SCAN_DIST:
		return

	var slot: Dictionary = _acquire_slot(origin_node, target_body, is_player)
	slot["active"] = true
	slot["elapsed"] = 0.0
	slot["fade"] = 1.0
	slot["breaking"] = false
	slot["origin_node"] = origin_node
	slot["origin_local"] = origin_local
	slot["last_origin"] = origin_world
	slot["target_body"] = target_body
	slot["eye_anchor"] = eye_anchor
	slot["last_eye"] = eye_world
	slot["scan_color"] = scan_color
	slot["verdict_color"] = verdict_color

	var beam_mat: ShaderMaterial = slot["beam_mat"] as ShaderMaterial
	var lens_mat: ShaderMaterial = slot["lens_mat"] as ShaderMaterial
	var eye_mat: ShaderMaterial = slot["eye_mat"] as ShaderMaterial
	for m: ShaderMaterial in [beam_mat, lens_mat, eye_mat]:
		m.set_shader_parameter(&"scan_color", scan_color)
		m.set_shader_parameter(&"verdict_color", verdict_color)
		m.set_shader_parameter(&"progress", 0.0)
		m.set_shader_parameter(&"fade_mul", 1.0)

	var face_light := slot["face_light"] as OmniLight3D
	if face_light != null:
		face_light.light_color = scan_color
		face_light.light_energy = 0.0
		face_light.visible = true

	_apply_slot_geometry(slot, origin_world, eye_world)
	(slot["root"] as Node3D).visible = true

	_recount_active()
	set_process(true)


static func resolve_eye_anchor(body: Node3D) -> Marker3D:
	if not is_instance_valid(body):
		return null
	var rig := body.get_node_or_null(^"Rig") as PersonRig
	if rig != null and is_instance_valid(rig.eye_anchor):
		return rig.eye_anchor
	return null


func _process(delta: float) -> void:
	var any_alive: bool = false
	for slot: Dictionary in _slots:
		if not bool(slot["active"]):
			continue
		var elapsed: float = float(slot["elapsed"]) + delta
		slot["elapsed"] = elapsed
		var progress: float = clampf(elapsed / SCAN_DURATION, 0.0, 1.0)

		var origin_node := slot["origin_node"] as Node3D
		var target_body := slot["target_body"] as Node3D
		var eye_anchor := slot["eye_anchor"] as Marker3D

		var origin_world: Vector3 = origin_node.to_global(slot["origin_local"] as Vector3) if is_instance_valid(origin_node) else (slot["last_origin"] as Vector3)
		var eye_world: Vector3 = _read_eye_pos(target_body, eye_anchor) if is_instance_valid(target_body) else (slot["last_eye"] as Vector3)
		slot["last_origin"] = origin_world
		slot["last_eye"] = eye_world

		var dist: float = origin_world.distance_to(eye_world)
		var invalid_endpoints: bool = (not is_instance_valid(origin_node)) or (not is_instance_valid(target_body))
		if invalid_endpoints or dist < MIN_BEAM_LEN or dist > MAX_SCAN_DIST:
			slot["breaking"] = true
		elif is_instance_valid(eye_anchor):
			var head_fwd: Vector3 = eye_anchor.global_transform.basis.z.normalized()
			var to_scanner: Vector3 = (origin_world - eye_world).normalized()
			if head_fwd.dot(to_scanner) < -0.35:
				slot["breaking"] = true

		var fade: float = float(slot["fade"])
		if bool(slot["breaking"]):
			fade = maxf(0.0, fade - BREAK_FADE_RATE * delta)
			slot["fade"] = fade

		if elapsed >= SCAN_DURATION or fade <= 0.01:
			slot["active"] = false
			(slot["root"] as Node3D).visible = false
			var fl_off := slot["face_light"] as OmniLight3D
			if fl_off != null:
				fl_off.visible = false
				fl_off.light_energy = 0.0
			continue

		any_alive = true
		_apply_slot_geometry(slot, origin_world, eye_world)
		(slot["beam_mat"] as ShaderMaterial).set_shader_parameter(&"progress", progress)
		(slot["beam_mat"] as ShaderMaterial).set_shader_parameter(&"fade_mul", fade)
		(slot["lens_mat"] as ShaderMaterial).set_shader_parameter(&"progress", progress)
		(slot["lens_mat"] as ShaderMaterial).set_shader_parameter(&"fade_mul", fade)
		(slot["eye_mat"] as ShaderMaterial).set_shader_parameter(&"progress", progress)
		(slot["eye_mat"] as ShaderMaterial).set_shader_parameter(&"fade_mul", fade)

		var face_light := slot["face_light"] as OmniLight3D
		if face_light != null:
			var arrive: float = smoothstep(0.11, 0.18, progress)
			var collapse: float = 1.0 - smoothstep(0.82, 1.0, progress)
			var verdict_mix: float = smoothstep(0.70, 0.79, progress)
			var read_shimmer: float = 0.92 + 0.08 * sin(progress * 32.0)
			var verdict_boost: float = 1.0 + exp(-pow((progress - 0.78) * 13.0, 2.0)) * 0.18
			var sc: Color = slot["scan_color"] as Color
			var vc: Color = slot["verdict_color"] as Color
			face_light.light_color = sc.lerp(vc, verdict_mix)
			face_light.light_energy = FACE_LIGHT_ENERGY * arrive * collapse * read_shimmer * verdict_boost * fade

	if not any_alive:
		_active_count = 0
		set_process(false)


func _read_eye_pos(body: Node3D, anchor: Marker3D) -> Vector3:
	if is_instance_valid(anchor):
		return anchor.global_position
	if is_instance_valid(body):
		return body.global_position + Vector3(0.0, 1.56, 0.0)
	return Vector3.ZERO


func _apply_slot_geometry(slot: Dictionary, origin_world: Vector3, eye_world: Vector3) -> void:
	var delta_v: Vector3 = eye_world - origin_world
	var length: float = maxf(delta_v.length(), MIN_BEAM_LEN)
	var dir: Vector3 = delta_v / length

	# Orient tapered cylinder so -Y sits at origin_world and +Y sits at eye_world
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.FORWARD
	var x_axis: Vector3 = up_ref.cross(dir).normalized()
	var z_axis: Vector3 = x_axis.cross(dir).normalized()
	var basis := Basis(x_axis * BEAM_RADIUS, dir * length, z_axis * BEAM_RADIUS)

	var beam := slot["beam"] as MeshInstance3D
	beam.global_transform = Transform3D(basis, origin_world + delta_v * 0.5)

	var lens_glint := slot["lens_glint"] as MeshInstance3D
	lens_glint.global_position = origin_world + dir * 0.012

	var eye_glint := slot["eye_glint"] as MeshInstance3D
	eye_glint.global_position = eye_world - dir * minf(EYE_PULL_FORWARD, length * 0.25)

	var face_light := slot["face_light"] as OmniLight3D
	if face_light != null:
		face_light.global_position = eye_world - dir * minf(FACE_LIGHT_OFFSET, length * 0.35)


func _acquire_slot(origin_node: Node3D, target_body: Node3D, prefer_light: bool) -> Dictionary:
	# Reuse existing slot if the same scanner is re-scanning the same person
	for s: Dictionary in _slots:
		if bool(s["active"]) and s["origin_node"] == origin_node and s["target_body"] == target_body:
			return s
	# Player scans always prefer a slot equipped with diffused FaceLight
	if prefer_light:
		for i: int in range(mini(MAX_FACE_LIGHTS, _slots.size())):
			if not bool(_slots[i]["active"]):
				return _slots[i]
		return _slots[0]
	# First free slot
	for s: Dictionary in _slots:
		if not bool(s["active"]):
			return s
	# Evict oldest slot
	var oldest: Dictionary = _slots[0]
	var max_t: float = float(oldest["elapsed"])
	for s: Dictionary in _slots:
		if float(s["elapsed"]) > max_t:
			oldest = s
			max_t = float(s["elapsed"])
	return oldest


func _recount_active() -> void:
	var n: int = 0
	for s: Dictionary in _slots:
		if bool(s["active"]):
			n += 1
	_active_count = n


func _build_shared_meshes() -> void:
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.bottom_radius = 0.22
	_beam_mesh.top_radius = 1.0
	_beam_mesh.height = 1.0
	_beam_mesh.radial_segments = 16
	_beam_mesh.rings = 1
	_beam_mesh.cap_top = false
	_beam_mesh.cap_bottom = false

	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2.ONE


func _build_slot(idx: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "IrisScan_%d" % idx
	root.visible = false
	add_child(root)

	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = BEAM_SHADER
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = _beam_mesh
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.extra_cull_margin = 2.0
	root.add_child(beam)

	var lens_mat := ShaderMaterial.new()
	lens_mat.shader = GLINT_SHADER
	lens_mat.set_shader_parameter(&"glint_mode", 0.0)
	var lens_glint := MeshInstance3D.new()
	lens_glint.name = "LensGlint"
	lens_glint.mesh = _quad_mesh
	lens_glint.scale = Vector3.ONE * LENS_GLINT_SIZE
	lens_glint.material_override = lens_mat
	lens_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lens_glint)

	var eye_mat := ShaderMaterial.new()
	eye_mat.shader = GLINT_SHADER
	eye_mat.set_shader_parameter(&"glint_mode", 1.0)
	var eye_glint := MeshInstance3D.new()
	eye_glint.name = "EyeGlint"
	eye_glint.mesh = _quad_mesh
	eye_glint.scale = Vector3(EYE_GLINT_SIZE, EYE_GLINT_SIZE * 0.72, EYE_GLINT_SIZE)
	eye_glint.material_override = eye_mat
	eye_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(eye_glint)

	var face_light: OmniLight3D = null
	if idx < MAX_FACE_LIGHTS:
		face_light = OmniLight3D.new()
		face_light.name = "FaceLight"
		face_light.shadow_enabled = false
		face_light.omni_range = FACE_LIGHT_RANGE
		face_light.omni_attenuation = 1.35
		face_light.light_specular = 0.08
		face_light.light_energy = 0.0
		face_light.visible = false
		root.add_child(face_light)

	return {
		"root": root,
		"beam": beam,
		"beam_mat": beam_mat,
		"lens_glint": lens_glint,
		"lens_mat": lens_mat,
		"eye_glint": eye_glint,
		"eye_mat": eye_mat,
		"face_light": face_light,
		"active": false,
		"elapsed": 0.0,
		"fade": 1.0,
		"breaking": false,
		"origin_node": null,
		"origin_local": Vector3.ZERO,
		"last_origin": Vector3.ZERO,
		"target_body": null,
		"eye_anchor": null,
		"last_eye": Vector3.ZERO,
		"scan_color": IrisAccess.EYE,
		"verdict_color": IrisAccess.GOOD,
	}

# =============================================================================
# weather_system.gd — WeatherSystem, a WORLD_SYSTEM_SCRIPTS entry (world.gd):
# altitude-driven dynamic weather across Blackrock's inverted thermal strata.
#
# Higher = warmer (docs/three_strata_plan.md & core/world/warmth.gd):
#   - Doggerland (y < 1000 m): coldest layer — cycles smoothly across CALM,
#     SNOW, and driving BLIZZARD; boosts Warmth chill, thickens winter haze,
#     and raises open-air wind.
#   - Manifold (1000..2500 m): industrial draughts & light frost-mist squalls
#     (22% precipitation scale, mild chill boost, brisk gusts).
#   - Glare (y >= 2500 m): heated, warm, sunlit clear air — strictly ZERO snow,
#     ZERO fog thickening, ZERO cold penalty, calm gentle breeze, and subtle
#     rising golden thermal dust motes.
#
# Visuals use ONE MultiMeshInstance3D (1 draw call, GPU-wrapped around the
# camera, 0 per-particle CPU work) and duck cleanly near sheltered roofs/cabins.
# Persists cleanly through SaveSystem ("weather").
# =============================================================================
class_name WeatherSystem
extends Node3D

signal weather_changed(storm_intensity: float)

enum State { CLEAR, FLURRY, SNOW, BLIZZARD, DRAUGHT, WARM }

const GROUP: StringName = &"weather_system"
const PRECIP_SHADER: Shader = preload("res://vfx/shaders/weather_precip.gdshader")
const PARTICLE_COUNT: int = 2600
const BLEND_HALF_HEIGHT: float = 220.0
const SHELTER_CHECK_INTERVAL: float = 0.25
const SHELTER_RAY_HEIGHT: float = 7.5

## Current global lower-atmosphere storm front intensity [0.0..1.0].
## Never causes precipitation in Glare (y >= 2500 m).
var storm_intensity: float = 0.42
var wind_direction: Vector2 = Vector2(0.86, 0.51)

var _clock: GameClockSystem = null
var _player: Node3D = null
var _mmi: MultiMeshInstance3D = null
var _mat: ShaderMaterial = null
var _seed_offset: float = 17.3
var _now: float = 0.0
var _shelter_timer: float = 0.0
var _sheltered: float = 0.0
var _last_emitted_intensity: float = -1.0

var _override_active: bool = false
var _override_intensity: float = 0.0


func _ready() -> void:
	name = "WeatherSystem"
	add_to_group(GROUP)
	_build_particle_field()
	set_process(true)


func on_world_ready(context: WorldContext) -> void:
	if context == null:
		return
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_evaluate_front()


func _build_particle_field() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_mat = ShaderMaterial.new()
	_mat.shader = PRECIP_SHADER
	quad.material = _mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = PARTICLE_COUNT

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5B17C4E1
	for i: int in range(PARTICLE_COUNT):
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(
			rng.randf(),
			rng.randf(),
			rng.randf(),
			float(i) / float(PARTICLE_COUNT)
		))

	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "WeatherParticles"
	_mmi.multimesh = mm
	_mmi.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_mmi)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_now += delta
	_evaluate_front()

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _mat == null or _mmi == null:
		return

	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var anchor: Vector3 = cam_pos + cam_fwd * 6.5
	var in_cabin: bool = (SoundSystems.cabin != null)
	if in_cabin:
		_mmi.visible = false
		return

	_shelter_timer -= delta
	if _shelter_timer <= 0.0:
		_shelter_timer = SHELTER_CHECK_INTERVAL
		_update_shelter(cam_pos)

	var sample: Dictionary = get_weather_at(cam_pos)
	var precip: float = float(sample["precipitation"])
	var motes: float = float(sample["warm_motes"])
	var active: bool = precip > 0.01 or motes > 0.01
	_mmi.visible = active
	if not active:
		return

	var wind_mag: float = float(sample["wind"])
	var streak: float = clampf((precip - 0.35) / 0.65, 0.0, 1.0)
	var fall_speed: float = lerpf(2.4, 8.6, streak)
	var horiz_speed: float = lerpf(1.6, 11.5, wind_mag * maxf(precip, 0.35))
	var wind_vel := Vector3(wind_direction.x * horiz_speed, -fall_speed, wind_direction.y * horiz_speed)

	# Keep flakes clear of the lens; widen clearance under low roofs so street snow remains visible outside.
	var near_clear: float = lerpf(1.35, 4.8, _sheltered)

	# Subtle warm lamp catch at night vs crisp overcast white by day in Doggerland.
	var hour: float = _clock.get_hour_of_day() if _clock != null else 17.0
	var night: float = 1.0 - _smoothstep01(5.5, 7.5, hour) + _smoothstep01(19.0, 21.0, hour)
	night = clampf(night, 0.0, 1.0)
	var flake_col: Color = Color(0.92, 0.94, 0.97, 1.0).lerp(Color(0.86, 0.80, 0.70, 1.0), night * 0.55)

	_mat.set_shader_parameter(&"anchor_pos", anchor)
	_mat.set_shader_parameter(&"cam_pos", cam_pos)
	_mat.set_shader_parameter(&"now", _now)
	_mat.set_shader_parameter(&"precip_amount", precip)
	_mat.set_shader_parameter(&"warm_mote_amount", motes)
	_mat.set_shader_parameter(&"streak_factor", streak)
	_mat.set_shader_parameter(&"wind_velocity", wind_vel)
	_mat.set_shader_parameter(&"flake_color", flake_col)
	_mat.set_shader_parameter(&"near_clear", near_clear)


func _update_shelter(_from: Vector3) -> void:
	if _player == null or not is_instance_valid(_player):
		_sheltered = 0.0
		return
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	if space == null:
		return
	var probe_origin: Vector3 = _player.global_position + Vector3.UP * 1.4
	var query := PhysicsRayQueryParameters3D.create(
		probe_origin,
		probe_origin + Vector3.UP * SHELTER_RAY_HEIGHT,
		CollisionLayers.CAMERA_OCCLUSION
	)
	var hit: Dictionary = space.intersect_ray(query)
	var target: float = 1.0 if not hit.is_empty() else 0.0
	_sheltered = lerpf(_sheltered, target, 0.45)


func _evaluate_front() -> void:
	var next_intensity: float = _override_intensity
	if not _override_active:
		var hours: float = _clock.total_game_hours if _clock != null else 17.0
		# Layered slow waves (~3–7 game hours per front) so Doggerland drifts naturally
		# between crisp calm, steady snow, and occasional harsh blizzards.
		var w1: float = sin((hours + _seed_offset) * 0.58)
		var w2: float = sin((hours * 1.37 + _seed_offset * 2.13) * 0.52)
		var w3: float = cos((hours * 0.29 + _seed_offset * 0.71) * 0.91)
		var raw: float = clampf(0.46 + 0.34 * w1 + 0.16 * w2 + 0.12 * w3, 0.0, 1.0)
		next_intensity = raw
		var dir_angle: float = 0.55 + 0.42 * sin((hours + _seed_offset) * 0.22)
		wind_direction = Vector2(cos(dir_angle), sin(dir_angle)).normalized()

	storm_intensity = clampf(next_intensity, 0.0, 1.0)
	if absf(storm_intensity - _last_emitted_intensity) >= 0.025:
		_last_emitted_intensity = storm_intensity
		weather_changed.emit(storm_intensity)


# ── Public Query API ─────────────────────────────────────────────────────────

func set_weather_override(intensity: float, wind_dir: Vector2 = Vector2.ZERO) -> void:
	_override_active = true
	_override_intensity = clampf(intensity, 0.0, 1.0)
	if wind_dir.length_squared() > 0.001:
		wind_direction = wind_dir.normalized()
	_evaluate_front()


func clear_weather_override() -> void:
	_override_active = false
	_evaluate_front()


## Returns altitude-resolved atmospheric conditions at world position `at`:
##   Doggerland -> cold snow / blizzard
##   Manifold   -> industrial draughts / light frost-mist
##   Glare      -> ALWAYS warm, clear, sunlit, zero precipitation, zero cold
func get_weather_at(at: Vector3) -> Dictionary:
	var y: float = at.y
	var w_to_manifold: float = _smoothstep01(
		WorldSystems.STRATUM_DOGGERLAND_TOP - BLEND_HALF_HEIGHT,
		WorldSystems.STRATUM_DOGGERLAND_TOP + BLEND_HALF_HEIGHT,
		y
	)
	var w_to_glare: float = _smoothstep01(
		WorldSystems.STRATUM_MANIFOLD_TOP - BLEND_HALF_HEIGHT,
		WorldSystems.STRATUM_MANIFOLD_TOP + BLEND_HALF_HEIGHT,
		y
	)

	var s: float = storm_intensity

	# Doggerland (y < 1000 m): full winter front
	var dog_precip: float = _smoothstep01(0.18, 0.95, s)
	var dog_wind: float = lerpf(0.35, 1.0, s)
	var dog_fog: float = 0.0022 * dog_precip
	var dog_chill: float = 1.0 + 0.65 * dog_precip

	# Manifold (1000..2500 m): draughts & light spindrift
	var man_precip: float = 0.28 * _smoothstep01(0.30, 1.0, s)
	var man_wind: float = lerpf(0.55, 0.95, s)
	var man_fog: float = 0.0005 * s
	var man_chill: float = 1.0 + 0.25 * s

	# Glare (y >= 2500 m): heated, warm, clear air — NEVER snows, NEVER chills
	var glr_precip: float = 0.0
	var glr_wind: float = 0.28
	var glr_fog: float = 0.0
	var glr_chill: float = 0.0

	var precip: float = lerpf(lerpf(dog_precip, man_precip, w_to_manifold), glr_precip, w_to_glare)
	var wind: float = lerpf(lerpf(dog_wind, man_wind, w_to_manifold), glr_wind, w_to_glare)
	var fog_boost: float = lerpf(lerpf(dog_fog, man_fog, w_to_manifold), glr_fog, w_to_glare)
	var chill_mult: float = lerpf(lerpf(dog_chill, man_chill, w_to_manifold), glr_chill, w_to_glare)
	var warm_motes: float = w_to_glare

	# Hard clamp strictly above the Glare transition band so Glare guarantees exact zeros.
	if y >= WorldSystems.STRATUM_MANIFOLD_TOP + BLEND_HALF_HEIGHT:
		precip = 0.0
		fog_boost = 0.0
		chill_mult = 0.0
		warm_motes = 1.0

	var state: State = _classify_state(y, s)
	return {
		"state": state,
		"state_name": state_label(state),
		"storm_intensity": s,
		"precipitation": precip,
		"warm_motes": warm_motes,
		"wind": wind,
		"fog_boost": fog_boost,
		"sun_dim": lerpf(lerpf(lerpf(1.0, 0.74, dog_precip), lerpf(1.0, 0.90, s), w_to_manifold), 1.0, w_to_glare),
		"chill_multiplier": chill_mult,
		"is_warm_glare": y >= WorldSystems.STRATUM_MANIFOLD_TOP,
	}


func get_stratum_label(stratum: int) -> String:
	var sample_y: float = 120.0 if stratum == 0 else (1550.0 if stratum == 1 else 2720.0)
	return state_label(_classify_state(sample_y, storm_intensity))


func get_wind_audio_scale(at: Vector3) -> float:
	var w: Dictionary = get_weather_at(at)
	if bool(w["is_warm_glare"]):
		return 0.48
	return lerpf(0.72, 1.65, float(w["wind"]))


static func state_label(state: State) -> String:
	match state:
		State.CLEAR:
			return "CLEAR"
		State.FLURRY:
			return "FLURRY"
		State.SNOW:
			return "SNOW"
		State.BLIZZARD:
			return "BLIZZARD"
		State.DRAUGHT:
			return "DRAUGHT"
		State.WARM:
			return "WARM"
	return "CLEAR"


## Passive static lookup used by Warmth.get_chill() without adding an autoload.
static func get_chill_multiplier(at: Vector3, tree: SceneTree) -> float:
	if tree == null:
		return 1.0
	var ws := tree.get_first_node_in_group(GROUP) as WeatherSystem
	if ws == null:
		return 1.0
	return float(ws.get_weather_at(at)["chill_multiplier"])


func _classify_state(y: float, s: float) -> State:
	if y >= WorldSystems.STRATUM_MANIFOLD_TOP:
		return State.WARM
	if y >= WorldSystems.STRATUM_DOGGERLAND_TOP:
		return State.DRAUGHT if s >= 0.35 else State.CLEAR
	if s >= 0.72:
		return State.BLIZZARD
	if s >= 0.36:
		return State.SNOW
	if s >= 0.18:
		return State.FLURRY
	return State.CLEAR


func _smoothstep01(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ── SaveSystem contract ──────────────────────────────────────────────────────

func get_save_key() -> StringName:
	return &"weather"


func get_save_data() -> Dictionary:
	return {
		"seed_offset": _seed_offset,
		"storm_intensity": storm_intensity,
		"wind_x": wind_direction.x,
		"wind_y": wind_direction.y,
	}


func load_save_data(data: Dictionary) -> void:
	_seed_offset = float(data.get("seed_offset", _seed_offset))
	storm_intensity = clampf(float(data.get("storm_intensity", storm_intensity)), 0.0, 1.0)
	var wd := Vector2(float(data.get("wind_x", wind_direction.x)), float(data.get("wind_y", wind_direction.y)))
	if wd.length_squared() > 0.001:
		wind_direction = wd.normalized()
	_override_active = false
	_evaluate_front()

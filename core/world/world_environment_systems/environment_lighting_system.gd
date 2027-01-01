# =============================================================================
# environment_lighting_system.gd — EnvironmentLightingSystem
#
# Drives dynamic atmosphere across the 10 x 10 x 4 km stratified world:
#   - True astronomical Sun + opposing inclined Moon arcs with STRICT single
#     shadow caster invariant (SunLight drops to 0.0 below horizon; MoonLight
#     takes over shadow casting smoothly after sunset).
#   - Custom Forward+ `strata_sky.gdshader` with Rayleigh/Mie glow, crisp sun
#     and lunar-maria moon discs, and altitude-aware starfield.
#   - Altitude-blended stratum lighting profiles + inter-stratum fog bands.
#   - `CinematicLUTBank` blending 6 standard `.cube` 3D LUTs across stratum,
#     golden hour, moonlit night, and combat/BRPD tension states.
#   - AgX tonemapping + restrained Forward+ bloom for beacons/tubes/headlights.
#   - The air of the streets (StreetAir): thick between their houses, gone beside them.
# =============================================================================
class_name EnvironmentLightingSystem
extends Node3D

const SETTINGS_PATH := "res://data/environment_lighting_settings.tres"
const DOGGERLAND_SETTINGS_PATH := "res://data/environment/lighting_doggerland.tres"
const MANIFOLD_SETTINGS_PATH := "res://data/environment/lighting_manifold.tres"
const GLARE_SETTINGS_PATH := "res://data/environment/lighting_glare.tres"
const SKY_SHADER_PATH := "res://vfx/shaders/strata_sky.gdshader"

## Half-width of the smooth lighting blend across each stratum boundary (metres).
const STRATUM_BLEND_HALF_HEIGHT: float = 220.0
## Minimum altitude delta before recomputing lighting (keeps flat walking free).
const ALTITUDE_UPDATE_THRESHOLD: float = 2.0

## Peak depth-fog density while flying directly through either fog deck.
const LOWER_BAND_FOG_DENSITY: float = 0.0038
const UPPER_BAND_FOG_DENSITY: float = 0.0028
const LOWER_BAND_FOG_COLOR_DAY: Color = Color(0.40, 0.36, 0.29, 1.0)
const LOWER_BAND_FOG_COLOR_NIGHT: Color = Color(0.15, 0.10, 0.06, 1.0)
const UPPER_BAND_FOG_COLOR_DAY: Color = Color(0.88, 0.91, 0.95, 1.0)
const UPPER_BAND_FOG_COLOR_NIGHT: Color = Color(0.17, 0.20, 0.29, 1.0)

## What the night leaves of the sky: lamps on soot, steel, the moon.
const NIGHT_DOGGERLAND: Color = Color(0.36, 0.27, 0.18, 1.0)
const NIGHT_MANIFOLD: Color = Color(0.21, 0.31, 0.40, 1.0)
const NIGHT_GLARE: Color = Color(0.36, 0.44, 0.62, 1.0)
## Of the look of a stratum the evening and the night take no more than this.
const GOLDEN_SHARE: float = 0.45
const NOCTURNE_SHARE: float = 0.25
const MOON_COLOR: Color = Color(0.66, 0.78, 0.98, 1.0)
const INCIDENT_TENSION_DURATION: float = 30.0

## Global uniform of vfx/shaders/tower_facade.gdshader (project.godot).
const CITY_LIGHTS_UNIFORM: StringName = &"city_lights"
## What the lit city throws back onto the ground, and it does not reach above the
## first cloud deck. The later the hour, the fewer windows, the darker the street.
const CITY_GLOW: Color = Color(0.48, 0.41, 0.33, 1.0)

## For whatever has to know besides the shaders: lamps that light something, crowds.
signal city_lights_changed(brightness: float)

## 0 by day, 1 when most people are at home.
var city_lights: float = 0.0

var _settings: EnvironmentLightingSettings
var _doggerland_settings: EnvironmentLightingSettings
var _manifold_settings: EnvironmentLightingSettings
var _glare_settings: EnvironmentLightingSettings

var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_material: ShaderMaterial
var _lut_bank: CinematicLUTBank

var _player: Node3D = null
var _clock: GameClockSystem = null
var _weather: WeatherSystem = null
var _current_hour: float = 16.0
var _last_applied_y: float = INF
var _incident_tension_timer: float = 0.0
var _tension_weight: float = 0.0
var _last_sun_alt: float = 0.0
var _last_moon_alt: float = 0.0

var _airs: Array[StreetAir] = []
## How much of the air round the camera is that of a street, and what stood there before it.
var _air_share: float = 0.0
var _fog_color: Color
var _fog_density: float = 0.0
var _fog_night: float = 0.0
## What the colours are graded with outside of any street.
var _grading: Dictionary = {}

var _preview_active: bool = false
var _preview_hour: float = 12.0
var _preview_y: float = NAN


func _ready() -> void:
	name = "EnvironmentLightingSystem"
	_load_settings()
	_lut_bank = CinematicLUTBank.new()
	_create_celestial_lights()
	_create_environment()
	set_process(true)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	if _clock == null:
		push_error("[EnvironmentLighting] GameClockSystem not found in WORLD_SYSTEM_SCRIPTS")
		return
	_clock.minute_passed.connect(_on_minute_passed)

	_weather = context.get_system(WeatherSystem) as WeatherSystem
	if _weather != null:
		_weather.weather_changed.connect(_on_weather_changed)

	var registry := context.get_system(IncidentRegistry) as IncidentRegistry
	if registry != null:
		registry.incident_reported.connect(_on_incident_reported)

	GameSettings.subscribe(_on_game_settings_changed)
	get_window().size_changed.connect(_apply_picture)
	_apply_picture()
	_current_hour = _clock.get_hour_of_day()
	_last_applied_y = _get_anchor_y()
	_apply_lighting(_current_hour, _last_applied_y)


func _exit_tree() -> void:
	GameSettings.unsubscribe(_on_game_settings_changed)


func _on_game_settings_changed() -> void:
	_apply_picture()
	_apply_lighting(_current_hour, _last_applied_y)


func _apply_picture() -> void:
	GameSettings.apply_display_settings()
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if GameSettings.ssaa_enabled else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_scale = GameSettings.get_render_scale(get_window().size.y)
		vp.mesh_lod_threshold = GameSettings.get_mesh_lod_threshold()
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.glow_enabled = GameSettings.glow_enabled


func _process(delta: float) -> void:
	_breathe()
	var needs_update: bool = false

	# Smoothly track combat/incident tension for LUT grading.
	if _incident_tension_timer > 0.0:
		_incident_tension_timer = maxf(_incident_tension_timer - delta, 0.0)
	var target_tension: float = 0.0
	if PlayerState.stance == PlayerState.Stance.COMBAT:
		target_tension = 0.55
	elif _incident_tension_timer > 0.0:
		target_tension = 0.42 * clampf(_incident_tension_timer / 8.0, 0.0, 1.0)
	var new_tension: float = lerpf(_tension_weight, target_tension, clampf(delta * 2.5, 0.0, 1.0))
	if absf(new_tension - _tension_weight) > 0.015:
		_tension_weight = new_tension
		needs_update = true

	if _preview_active:
		if needs_update:
			_apply_lighting(_preview_hour, _get_effective_y())
		return

	if is_instance_valid(_player):
		var anchor_y: float = _get_anchor_y()
		if absf(anchor_y - _last_applied_y) >= ALTITUDE_UPDATE_THRESHOLD:
			_last_applied_y = anchor_y
			needs_update = true

	if needs_update:
		_apply_lighting(_current_hour, _last_applied_y)


# ── Public API ───────────────────────────────────────────────────────────────

func add_air(air: StreetAir) -> void:
	_airs.append(air)


func set_shadows_enabled(enabled: bool) -> void:
	_settings.shadows_enabled = enabled
	_apply_lighting(_get_effective_hour(), _get_effective_y())


## Locks lighting preview to a specific hour (and optional altitude) for probes.
func set_preview_override(hour: float, y_override: float = NAN) -> void:
	_preview_active = true
	_preview_hour = fposmod(hour, 24.0)
	_preview_y = y_override
	_apply_lighting(_preview_hour, _get_effective_y())


func clear_preview_override() -> void:
	_preview_active = false
	_preview_y = NAN
	_apply_lighting(_current_hour, _get_anchor_y())


func get_lighting_snapshot() -> Dictionary:
	return {
		"hour": _get_effective_hour(),
		"anchor_y": _get_effective_y(),
		"sun_alt": _last_sun_alt,
		"sun_energy": _sun.light_energy if _sun else 0.0,
		"sun_shadow": _sun.shadow_enabled if _sun else false,
		"sun_visible": _sun.visible if _sun else false,
		"moon_alt": _last_moon_alt,
		"moon_energy": _moon.light_energy if _moon else 0.0,
		"moon_shadow": _moon.shadow_enabled if _moon else false,
		"moon_visible": _moon.visible if _moon else false,
		"lut_loaded": _lut_bank.get_loaded_count() if _lut_bank else 0,
		"lut_weights": _lut_bank.get_active_weights() if _lut_bank else {},
		"adjustment_enabled": _world_env.environment.adjustment_enabled if _world_env else false,
	}


# ── Initialization ───────────────────────────────────────────────────────────

func _load_settings() -> void:
	_settings = _load_profile(SETTINGS_PATH, null)
	if _settings == null:
		push_warning("[EnvironmentLighting] Settings not found (%s), using defaults" % SETTINGS_PATH)
		_settings = EnvironmentLightingSettings.new()

	_doggerland_settings = _load_profile(DOGGERLAND_SETTINGS_PATH, _settings)
	_manifold_settings = _load_profile(MANIFOLD_SETTINGS_PATH, _settings)
	_glare_settings = _load_profile(GLARE_SETTINGS_PATH, _settings)


func _load_profile(path: String, fallback: EnvironmentLightingSettings) -> EnvironmentLightingSettings:
	if ResourceLoader.exists(path):
		var loaded := load(path) as EnvironmentLightingSettings
		if loaded != null:
			return loaded
	return fallback


func _create_celestial_lights() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.shadow_enabled = _settings.shadows_enabled
	_sun.directional_shadow_max_distance = _settings.shadow_max_distance
	_sun.directional_shadow_blend_splits = false
	if _settings.shadow_orthogonal:
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)

	_moon = DirectionalLight3D.new()
	_moon.name = "MoonLight"
	_moon.shadow_enabled = false
	_moon.light_color = MOON_COLOR
	_moon.light_energy = 0.0
	_moon.visible = false
	_moon.directional_shadow_max_distance = _settings.shadow_max_distance
	_moon.directional_shadow_blend_splits = false
	if _settings.shadow_orthogonal:
		_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_moon)


func _create_environment() -> void:
	var sky_shader := load(SKY_SHADER_PATH) as Shader
	_sky_material = ShaderMaterial.new()
	if sky_shader != null:
		_sky_material.shader = sky_shader

	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

	# Cinematic AgX tonemapping + restrained bloom for tubes/beacons/searchlights.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_strength = 0.75
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.15

	# Real 3D `.cube` LUT color grading blended dynamically per map state.
	env.adjustment_enabled = true
	env.adjustment_color_correction = _lut_bank.get_texture()

	env.fog_enabled = _settings.fog_enabled
	env.fog_sky_affect = _settings.fog_sky_affect

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = env
	add_child(_world_env)


# ── Signal Callbacks ─────────────────────────────────────────────────────────

func _on_minute_passed(hour_of_day: float) -> void:
	_current_hour = hour_of_day
	if _preview_active:
		return
	_last_applied_y = _get_anchor_y()
	_apply_lighting(_current_hour, _last_applied_y)


func _on_weather_changed(_storm_intensity: float) -> void:
	if _preview_active:
		return
	_last_applied_y = _get_anchor_y()
	_apply_lighting(_current_hour, _last_applied_y)


func _on_incident_reported(incident: Incident) -> void:
	if incident == null or not is_instance_valid(_player):
		return
	if _player.global_position.distance_to(incident.position) <= 650.0:
		_incident_tension_timer = INCIDENT_TENSION_DURATION


func _get_anchor_y() -> float:
	if is_instance_valid(PlayerState.current_hover):
		return PlayerState.current_hover.global_position.y
	if is_instance_valid(_player):
		return _player.global_position.y
	return WorldSystems.SEA_LEVEL


func _get_effective_hour() -> float:
	return _preview_hour if _preview_active else _current_hour


func _get_effective_y() -> float:
	if _preview_active and not is_nan(_preview_y):
		return _preview_y
	return _get_anchor_y()


func _smoothstep01(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _direction_from_alt_azi(alt_deg: float, azi_deg: float) -> Vector3:
	var alt: float = deg_to_rad(alt_deg)
	var azi: float = deg_to_rad(azi_deg)
	return Vector3(cos(alt) * sin(azi), sin(alt), cos(alt) * cos(azi)).normalized()


func _aim_light_from_sky(light: DirectionalLight3D, sky_dir: Vector3) -> void:
	var ray_dir: Vector3 = -sky_dir.normalized()
	var up_ref: Vector3 = Vector3.RIGHT if absf(ray_dir.dot(Vector3.UP)) > 0.96 else Vector3.UP
	light.basis = Basis.looking_at(ray_dir, up_ref)


# ── Core Atmosphere & LUT Evaluation ─────────────────────────────────────────

func _apply_lighting(hour_of_day: float, anchor_y: float) -> void:
	var t: float = fposmod(hour_of_day, 24.0) / 24.0
	var w_to_manifold: float = _smoothstep01(
			WorldSystems.STRATUM_DOGGERLAND_TOP - STRATUM_BLEND_HALF_HEIGHT,
			WorldSystems.STRATUM_DOGGERLAND_TOP + STRATUM_BLEND_HALF_HEIGHT,
			anchor_y)
	var w_to_glare: float = _smoothstep01(
			WorldSystems.STRATUM_MANIFOLD_TOP - STRATUM_BLEND_HALF_HEIGHT,
			WorldSystems.STRATUM_MANIFOLD_TOP + STRATUM_BLEND_HALF_HEIGHT,
			anchor_y)

	var weather_sun_dim: float = 1.0
	var weather_fog_boost: float = 0.0
	var weather_precip: float = 0.0
	if _weather != null:
		var w_sample: Dictionary = _weather.get_weather_at(Vector3(0.0, anchor_y, 0.0))
		weather_sun_dim = float(w_sample["sun_dim"])
		weather_fog_boost = float(w_sample["fog_boost"])
		weather_precip = float(w_sample["precipitation"])

	# — Astronomical Sun & opposing inclined Moon arcs —
	var phase: float = (hour_of_day - 6.0) / 24.0 * TAU
	var sun_alt: float = lerpf(-34.0, 62.0, (sin(phase) + 1.0) * 0.5)
	var sun_azi: float = fposmod(90.0 + (hour_of_day - 6.0) * 15.0, 360.0)
	var moon_phase: float = phase + PI + 0.14
	var moon_alt: float = lerpf(-40.0, 46.0, (sin(moon_phase) + 1.0) * 0.5)
	var moon_azi: float = fposmod(sun_azi + 168.0, 360.0)

	_last_sun_alt = sun_alt
	_last_moon_alt = moon_alt

	var sun_dir: Vector3 = _direction_from_alt_azi(sun_alt, sun_azi)
	var moon_dir: Vector3 = _direction_from_alt_azi(moon_alt, moon_azi)
	_aim_light_from_sky(_sun, sun_dir)
	_aim_light_from_sky(_moon, moon_dir)

	var sun_col: Color = _doggerland_settings.sun_color_gradient.sample(t) \
			.lerp(_manifold_settings.sun_color_gradient.sample(t), w_to_manifold) \
			.lerp(_glare_settings.sun_color_gradient.sample(t), w_to_glare)
	var sun_base_energy: float = lerpf(
			lerpf(_doggerland_settings.sun_energy_curve.sample(t),
					_manifold_settings.sun_energy_curve.sample(t), w_to_manifold),
			_glare_settings.sun_energy_curve.sample(t), w_to_glare)

	# Sun smoothly fades to true 0.0 below horizon (never lights ground from beneath).
	var sun_horizon_fade: float = _smoothstep01(-4.0, 6.0, sun_alt)
	var sun_energy: float = sun_base_energy * sun_horizon_fade * weather_sun_dim
	_sun.light_color = sun_col
	_sun.light_energy = sun_energy
	_sun.visible = sun_energy > 0.005

	# Moon takes over gently once the sun dips near/below the horizon.
	var night_factor: float = 1.0 - _smoothstep01(-6.0, 6.0, sun_alt)
	var moon_horizon_fade: float = _smoothstep01(-2.0, 10.0, moon_alt)
	var moon_peak: float = lerpf(lerpf(0.28, 0.32, w_to_manifold), 0.36, w_to_glare)
	var moon_energy: float = moon_peak * night_factor * moon_horizon_fade
	_moon.light_color = MOON_COLOR
	_moon.light_energy = moon_energy
	_moon.visible = moon_energy > 0.005

	# Strict SINGLE shadow caster invariant across sunset/moonrise handoff.
	var shadow_scale: float = GameSettings.get_shadow_distance_scale()
	var shadow_dist: float = _settings.shadow_max_distance * maxf(shadow_scale, 0.25)
	_sun.directional_shadow_max_distance = shadow_dist
	_moon.directional_shadow_max_distance = shadow_dist
	if _settings.shadows_enabled and shadow_scale > 0.0:
		if sun_alt >= -1.0:
			_sun.shadow_enabled = true
			_sun.shadow_opacity = _smoothstep01(-1.0, 3.0, sun_alt)
			_moon.shadow_enabled = false
		else:
			_sun.shadow_enabled = false
			var moon_cast: bool = moon_alt > 3.0 and _moon.visible
			_moon.shadow_enabled = moon_cast
			_moon.shadow_opacity = _smoothstep01(3.0, 8.0, moon_alt) if moon_cast else 0.0
	else:
		_sun.shadow_enabled = false
		_moon.shadow_enabled = false

	# — Sky Shader (Sun, Moon, Rayleigh/Mie glow, Stars) —
	var sky_top: Color = _doggerland_settings.sky_top_gradient.sample(t) \
			.lerp(_manifold_settings.sky_top_gradient.sample(t), w_to_manifold) \
			.lerp(_glare_settings.sky_top_gradient.sample(t), w_to_glare)
	var sky_horizon: Color = _doggerland_settings.sky_horizon_gradient.sample(t) \
			.lerp(_manifold_settings.sky_horizon_gradient.sample(t), w_to_manifold) \
			.lerp(_glare_settings.sky_horizon_gradient.sample(t), w_to_glare)
	var sky_energy: float = lerpf(
			lerpf(_doggerland_settings.sky_energy_curve.sample(t),
					_manifold_settings.sky_energy_curve.sample(t), w_to_manifold),
			_glare_settings.sky_energy_curve.sample(t), w_to_glare)

	# Warm sunset/sunrise scatter boost near horizon.
	var golden_w: float = _smoothstep01(-5.0, 4.0, sun_alt) * (1.0 - _smoothstep01(10.0, 22.0, sun_alt))
	sky_horizon = sky_horizon.lerp(Color(0.95, 0.48, 0.28, 1.0), golden_w * 0.52)

	var haze_amount: float = lerpf(lerpf(0.68, 0.42, w_to_manifold), 0.18, w_to_glare)
	var star_alt_boost: float = lerpf(lerpf(0.55, 0.90, w_to_manifold), 1.25, w_to_glare)
	var star_intensity: float = clampf(night_factor * star_alt_boost, 0.0, 1.2)

	if _sky_material != null and _sky_material.shader != null:
		_sky_material.set_shader_parameter("sky_top_color", sky_top)
		_sky_material.set_shader_parameter("sky_horizon_color", sky_horizon)
		_sky_material.set_shader_parameter("ground_bottom_color", sky_top.darkened(0.55))
		_sky_material.set_shader_parameter("sky_energy", sky_energy)
		_sky_material.set_shader_parameter("sun_dir", sun_dir)
		_sky_material.set_shader_parameter("sun_color", sun_col)
		_sky_material.set_shader_parameter("sun_visibility", _smoothstep01(-2.5, 4.0, sun_alt))
		_sky_material.set_shader_parameter("moon_dir", moon_dir)
		_sky_material.set_shader_parameter("moon_color", MOON_COLOR)
		_sky_material.set_shader_parameter("moon_visibility", moon_horizon_fade * clampf(night_factor * 1.15 + 0.25, 0.0, 1.0))
		_sky_material.set_shader_parameter("star_intensity", star_intensity)
		_sky_material.set_shader_parameter("haze_amount", haze_amount)

	# — Ambient (cinematic fill so dusk & moonlit night stay readable) —
	var env: Environment = _world_env.environment
	var amb_col: Color = _doggerland_settings.ambient_color_gradient.sample(t) \
			.lerp(_manifold_settings.ambient_color_gradient.sample(t), w_to_manifold) \
			.lerp(_glare_settings.ambient_color_gradient.sample(t), w_to_glare)
	var amb_energy: float = lerpf(
			lerpf(_doggerland_settings.ambient_energy_curve.sample(t),
					_manifold_settings.ambient_energy_curve.sample(t), w_to_manifold),
			_glare_settings.ambient_energy_curve.sample(t), w_to_glare)
	amb_col = amb_col.lerp(Color(0.56, 0.39, 0.42, 1.0), golden_w * 0.45)
	var night_air: Color = NIGHT_DOGGERLAND.lerp(NIGHT_MANIFOLD, w_to_manifold).lerp(NIGHT_GLARE, w_to_glare)
	amb_col = amb_col.lerp(night_air, night_factor * 0.65)
	amb_energy = maxf(amb_energy, lerpf(0.58, 0.48, night_factor) * (0.65 + 0.35 * maxf(golden_w, night_factor)))

	var brightness: float = _settings.city_lights_curve.sample(t)
	RenderingServer.global_shader_parameter_set(CITY_LIGHTS_UNIFORM, brightness)
	if not is_equal_approx(brightness, city_lights):
		city_lights = brightness
		city_lights_changed.emit(brightness)
	## Light adds up in linear space, and the environment takes one colour.
	var ambient: Color = amb_col.srgb_to_linear() * amb_energy \
			+ CITY_GLOW.srgb_to_linear() * brightness * (1.0 - w_to_manifold)
	env.ambient_light_color = ambient.linear_to_srgb()
	env.ambient_light_energy = 1.0

	# — Depth Fog + Inter-Stratum Fog Bands —
	if _settings.fog_enabled:
		var fog_col: Color = _doggerland_settings.fog_color_gradient.sample(t) \
				.lerp(_manifold_settings.fog_color_gradient.sample(t), w_to_manifold) \
				.lerp(_glare_settings.fog_color_gradient.sample(t), w_to_glare)
		fog_col = fog_col.lerp(Color(0.76, 0.44, 0.30, 1.0), golden_w * 0.35)
		var fog_density: float = lerpf(
				lerpf(_doggerland_settings.fog_density_curve.sample(t),
						_manifold_settings.fog_density_curve.sample(t), w_to_manifold),
				_glare_settings.fog_density_curve.sample(t), w_to_glare)
		var fog_sky_affect: float = lerpf(
				lerpf(_doggerland_settings.fog_sky_affect,
						_manifold_settings.fog_sky_affect, w_to_manifold),
				_glare_settings.fog_sky_affect, w_to_glare)
		fog_sky_affect *= lerpf(1.0, 0.52, maxf(golden_w, night_factor))

		if weather_fog_boost > 0.00001:
			var snow_haze: Color = Color(0.64, 0.68, 0.72, 1.0).lerp(Color(0.24, 0.22, 0.20, 1.0), night_factor)
			fog_col = fog_col.lerp(snow_haze, weather_precip * 0.28)
			fog_density += weather_fog_boost

		var band_factor: float = WorldSystems.get_fog_band_factor(anchor_y)
		if band_factor > 0.001:
			var is_lower: bool = absf(anchor_y - WorldSystems.STRATUM_DOGGERLAND_TOP) \
					<= absf(anchor_y - WorldSystems.STRATUM_MANIFOLD_TOP)
			var day_factor: float = 1.0 - night_factor
			var band_col: Color = LOWER_BAND_FOG_COLOR_NIGHT.lerp(LOWER_BAND_FOG_COLOR_DAY, day_factor) \
					if is_lower else UPPER_BAND_FOG_COLOR_NIGHT.lerp(UPPER_BAND_FOG_COLOR_DAY, day_factor)
			var band_density: float = LOWER_BAND_FOG_DENSITY if is_lower else UPPER_BAND_FOG_DENSITY
			fog_col = fog_col.lerp(band_col, band_factor * 0.85)
			fog_density = lerpf(fog_density, band_density, band_factor)
			fog_sky_affect = lerpf(fog_sky_affect, 1.0, band_factor * 0.7)

		_lay_lids(anchor_y, w_to_manifold, w_to_glare)
		_fog_color = fog_col
		_fog_density = fog_density * GameSettings.fog_density_multiplier()
		_fog_night = night_factor
		env.fog_sky_affect = fog_sky_affect
		_lay_fog()

	# — Dynamic Cinematic 3D LUT Blending —
	var w_dog: float = (1.0 - w_to_manifold) * (1.0 - w_to_glare)
	var w_man: float = w_to_manifold * (1.0 - w_to_glare)
	var w_glr: float = w_to_glare
	## Whatever the hour, most of the look is that of the stratum: it says how high one is.
	var golden: float = golden_w * GOLDEN_SHARE
	var by_day: float = (1.0 - night_factor) * (1.0 - golden)
	var by_night: float = night_factor * (1.0 - golden) * (1.0 - NOCTURNE_SHARE)
	_grading = {
		&"doggerland_day": w_dog * by_day,
		&"manifold_day": w_man * by_day,
		&"glare_day": w_glr * by_day,
		&"doggerland_night": w_dog * by_night,
		&"manifold_night": w_man * by_night,
		&"glare_night": w_glr * by_night,
		&"golden_hour": golden,
		&"nocturne_moon": night_factor * (1.0 - golden) * NOCTURNE_SHARE,
		&"incident_tension": _tension_weight,
	}
	_grade()


## Every stratum ends where one can see it. From Doggerland the towers go up into the soot, from above they
## come out of it: the fog of the engine that knows how high a thing is does both, by the sign of its density.
## It does not ask how far away a thing is, so its edge keeps off the eye.
func _lay_lids(anchor_y: float, w_to_manifold: float, w_to_glare: float) -> void:
	const OFF_THE_EYE: float = 60.0
	const SOOT_BEGINS: float = 260.0
	const SOOT: float = -0.0034
	const LID: float = 0.0075
	## Over the second clouds one makes out the city below, paler the deeper it lies (docs/glare_plan.md).
	const WHITE_LID: float = 0.0009
	var env := _world_env.environment
	var under := maxf(SOOT_BEGINS, anchor_y + OFF_THE_EYE)
	var over := minf(lerpf(WorldSystems.STRATUM_DOGGERLAND_TOP, WorldSystems.STRATUM_MANIFOLD_TOP, w_to_glare), anchor_y - OFF_THE_EYE)
	var amount := lerpf(lerpf(SOOT, LID, w_to_manifold), WHITE_LID, w_to_glare)
	env.fog_height = under if amount < 0.0 else over
	env.fog_height_density = amount


# ── The air of the streets ───────────────────────────────────────────────────

## Asks where the eye is, not the player: one looks into a street from outside as well.
func _breathe() -> void:
	const SOONER: float = 0.004
	if _airs.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var share := 0.0
	for air in _airs:
		share = maxf(share, air.get_share(camera.global_position))
	if absf(share - _air_share) > SOONER or share != _air_share and (share == 0.0 or share == 1.0):
		_air_share = share
		_lay_fog()
		_grade()


## Out in the open it thickens evenly with the distance. In a street what is near stays clear, and that is
## the other kind of fog. The first of its numbers lie where both look alike, so nobody sees it change.
func _lay_fog() -> void:
	const ALIKE_DENSITY: float = 0.85
	const ALIKE_CURVE: float = 0.5
	var env := _world_env.environment
	if _air_share <= 0.0:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = _fog_color
		env.fog_density = _fog_density
		return
	var far := sqrt(3.0) * ALIKE_DENSITY / maxf(_fog_density, 0.00001)
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = StreetAir.BEGINS * _air_share
	env.fog_depth_end = 1.0 / lerpf(1.0 / far, 1.0 / StreetAir.ENDS, _air_share)
	env.fog_depth_curve = lerpf(ALIKE_CURVE, StreetAir.CURVE, _air_share)
	env.fog_density = lerpf(ALIKE_DENSITY, StreetAir.DENSITY, _air_share)
	env.fog_light_color = _fog_color.lerp(StreetAir.NIGHT.linear_to_srgb(), _air_share * _fog_night)


## Under so many lamps the night is not blue: a street has a grading of its own. In steps, for with each the
## whole table is worked out anew.
func _grade() -> void:
	const STEPS: float = 5.0
	const MOST: float = 0.5
	if _lut_bank == null or _grading.is_empty():
		return
	var street := roundf(_air_share * _fog_night * STEPS) / STEPS * MOST
	var weights := _grading.duplicate()
	var total := 0.0
	for key: StringName in weights:
		total += weights[key]
		weights[key] *= 1.0 - street
	weights[&"street"] = total * street
	_world_env.environment.adjustment_color_correction = _lut_bank.update_blended_lut(weights)

# =============================================================================
# environment_lighting_system.gd — EnvironmentLightingSystem
#
# Динамическое освещение мира: солнце (DirectionalLight3D), небо, ambient,
# depth-fog. ТОЛЬКО подписчик: время не считает, каждую игровую минуту
# получает minute_passed(hour) от GameClockSystem и применяет визуал
# выборкой из Curve/Gradient настроек (см. environment_lighting_settings.gd).
#
# ПОДКЛЮЧЕНИЕ: одна строка в WORLD_SYSTEM_SCRIPTS (world.gd), ПОСЛЕ
# GameClockSystem (для читаемости; технически порядок не важен — все
# системы создаются до первого on_world_ready()).
#
# DirectionalLight3D и WorldEnvironment создаются кодом в _ready() —
# тот же паттерн, что компоненты камеры в camera_follow.gd. В world.tscn
# НЕ должно быть другого WorldEnvironment (активен только один на viewport).
#
# ПРОФИЛИ ПОД ЗОНЫ: сейчас намеренно один профиль на весь остров —
# естественное затенение даёт плотная застройка. Если понадобится
# надстройка (дно кальдеры против внешнего склона): бленд между двумя
# .tres по высоте или зоне. Архитектура это допускает без переделки.
#
# РЕНДЕР: рассчитано на mobile-рендер. Volumetric fog не используется
# (требует Forward+). Тени — самое дорогое: settings.shadows_enabled.
# =============================================================================
class_name EnvironmentLightingSystem
extends Node3D

const SETTINGS_PATH := "res://data/environment_lighting_settings.tres"
const DOGGERLAND_SETTINGS_PATH := "res://data/environment/lighting_doggerland.tres"
const MANIFOLD_SETTINGS_PATH := "res://data/environment/lighting_manifold.tres"
const GLARE_SETTINGS_PATH := "res://data/environment/lighting_glare.tres"

## Half-width of the smooth lighting blend across each stratum boundary (metres).
const STRATUM_BLEND_HALF_HEIGHT: float = 220.0
## Minimum altitude delta before recomputing lighting (keeps flat walking free).
const ALTITUDE_UPDATE_THRESHOLD: float = 2.0

## Peak depth-fog density while flying directly through either fog deck.
const LOWER_BAND_FOG_DENSITY: float = 0.0038
const UPPER_BAND_FOG_DENSITY: float = 0.0028
const LOWER_BAND_FOG_COLOR_DAY: Color = Color(0.32, 0.42, 0.47, 1.0)
const LOWER_BAND_FOG_COLOR_NIGHT: Color = Color(0.06, 0.09, 0.14, 1.0)
const UPPER_BAND_FOG_COLOR_DAY: Color = Color(0.76, 0.74, 0.68, 1.0)
const UPPER_BAND_FOG_COLOR_NIGHT: Color = Color(0.14, 0.13, 0.20, 1.0)

## Global uniform of vfx/shaders/tower_facade.gdshader (project.godot).
const CITY_LIGHTS_UNIFORM: StringName = &"city_lights"
## What the lit city throws back onto the ground, and it does not reach above the
## first cloud deck. The later the hour, the fewer windows, the darker the street.
const CITY_GLOW: Color = Color(0.36, 0.31, 0.25, 1.0)
## The sun or the moon this low has no light left, degrees.
const HORIZON_FADE_DEG: float = 6.0
## From this height of the sun on the fog decks have their day colour, degrees.
const FULL_DAY_DEG: float = 22.0

var _settings: EnvironmentLightingSettings
var _doggerland_settings: EnvironmentLightingSettings
var _manifold_settings: EnvironmentLightingSettings
var _glare_settings: EnvironmentLightingSettings

var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_material: ProceduralSkyMaterial

var _player: Node3D = null
var _clock: GameClockSystem = null
var _current_hour: float = 12.0
var _last_applied_y: float = INF


func _ready() -> void:
	_load_settings()
	_create_sun()
	_create_environment()
	set_process(true)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	if _clock == null:
		push_error("[EnvironmentLighting] GameClockSystem не найден в WORLD_SYSTEM_SCRIPTS")
		return
	_clock.minute_passed.connect(_on_minute_passed)
	_current_hour = _clock.get_hour_of_day()
	_last_applied_y = _get_anchor_y()
	_apply_lighting(_current_hour, _last_applied_y)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var anchor_y: float = _get_anchor_y()
	if absf(anchor_y - _last_applied_y) < ALTITUDE_UPDATE_THRESHOLD:
		return
	_last_applied_y = anchor_y
	_apply_lighting(_current_hour, anchor_y)


# ── Публичный API ────────────────────────────────────────────────────────────

## Включение/выключение теней на лету (для перф-тестов и настроек графики).
func set_shadows_enabled(enabled: bool) -> void:
	if _sun:
		_sun.shadow_enabled = enabled


# ── Инициализация ────────────────────────────────────────────────────────────

func _load_settings() -> void:
	_settings = _load_profile(SETTINGS_PATH, null)
	if _settings == null:
		push_warning("[EnvironmentLighting] Settings не найдены (%s), использую дефолты" % SETTINGS_PATH)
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


func _create_sun() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.shadow_enabled = _settings.shadows_enabled
	_sun.directional_shadow_max_distance = _settings.shadow_max_distance
	_sun.directional_shadow_blend_splits = false
	if _settings.shadow_orthogonal:
		# Один сплит: геометрия рисуется в shadow-атлас 1 раз вместо 4.
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)


func _create_environment() -> void:
	_sky_material = ProceduralSkyMaterial.new()

	var sky := Sky.new()
	sky.sky_material = _sky_material
	# Минимальная radiance-карта: мы меняем цвета неба каждую игровую минуту,
	# и каждое изменение заставляет Godot перегенерировать radiance. Отражения
	# от неба мы не используем (см. reflected_light_source ниже), поэтому
	# держим её минимальной — иначе периодические спайки на iGPU.
	sky.radiance_size = Sky.RADIANCE_SIZE_64

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Явный цвет ambient (не небо): детерминированный контроль на mobile-рендере.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Отражения неба отключены: экономия на HD-класса iGPU. Если появятся
	# металлические/зеркальные материалы и будут выглядеть мёртво — вернуть
	# REFLECTION_SOURCE_BG и замерить цену.
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = _settings.fog_enabled
	env.fog_sky_affect = _settings.fog_sky_affect

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = env
	add_child(_world_env)


# ── Применение времени суток и высоты ────────────────────────────────────────

func _on_minute_passed(hour_of_day: float) -> void:
	_current_hour = hour_of_day
	_last_applied_y = _get_anchor_y()
	_apply_lighting(_current_hour, _last_applied_y)


func _get_anchor_y() -> float:
	if is_instance_valid(PlayerState.current_hover):
		return PlayerState.current_hover.global_position.y
	if is_instance_valid(_player):
		return _player.global_position.y
	return WorldSystems.SEA_LEVEL


func _smoothstep01(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _apply_lighting(hour_of_day: float, anchor_y: float) -> void:
	var t: float = hour_of_day / 24.0
	var w_to_manifold: float = _smoothstep01(
			WorldSystems.STRATUM_DOGGERLAND_TOP - STRATUM_BLEND_HALF_HEIGHT,
			WorldSystems.STRATUM_DOGGERLAND_TOP + STRATUM_BLEND_HALF_HEIGHT,
			anchor_y)
	var w_to_glare: float = _smoothstep01(
			WorldSystems.STRATUM_MANIFOLD_TOP - STRATUM_BLEND_HALF_HEIGHT,
			WorldSystems.STRATUM_MANIFOLD_TOP + STRATUM_BLEND_HALF_HEIGHT,
			anchor_y)

	# — Солнце —
	var sun_alt: float = lerpf(
			lerpf(_doggerland_settings.sun_altitude_curve.sample(t),
					_manifold_settings.sun_altitude_curve.sample(t), w_to_manifold),
			_glare_settings.sun_altitude_curve.sample(t), w_to_glare)
	var sun_azi: float = _manifold_settings.sun_azimuth_curve.sample(t)
	var sun_col: Color = _doggerland_settings.sun_color_gradient.sample(t) \
			.lerp(_manifold_settings.sun_color_gradient.sample(t), w_to_manifold) \
			.lerp(_glare_settings.sun_color_gradient.sample(t), w_to_glare)
	var sun_energy: float = lerpf(
			lerpf(_doggerland_settings.sun_energy_curve.sample(t),
					_manifold_settings.sun_energy_curve.sample(t), w_to_manifold),
			_glare_settings.sun_energy_curve.sample(t), w_to_glare)

	## Below the horizon the sun hands over to the moon on the other side of the
	## sky, or the light would shine up through the ground. Neither has any light
	## left on the horizon itself, where the direction turns round.
	var day_factor: float = _smoothstep01(0.0, FULL_DAY_DEG, sun_alt)
	if sun_alt < 0.0:
		sun_alt = -sun_alt
		sun_azi += 180.0
	sun_energy *= _smoothstep01(0.0, HORIZON_FADE_DEG, sun_alt)

	_sun.rotation_degrees.x = -sun_alt
	_sun.rotation_degrees.y = sun_azi
	_sun.light_color = sun_col
	_sun.light_energy = sun_energy

	# — Небо —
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

	_sky_material.sky_top_color = sky_top
	_sky_material.sky_horizon_color = sky_horizon
	_sky_material.ground_horizon_color = sky_horizon
	_sky_material.sky_energy_multiplier = sky_energy

	# — Ambient —
	var env: Environment = _world_env.environment
	var city_lights: float = _settings.city_lights_curve.sample(t)
	RenderingServer.global_shader_parameter_set(CITY_LIGHTS_UNIFORM, city_lights)
	var ambient_color: Color = _doggerland_settings.ambient_color_gradient.sample(t) \
			.lerp(_manifold_settings.ambient_color_gradient.sample(t), w_to_manifold) \
			.lerp(_glare_settings.ambient_color_gradient.sample(t), w_to_glare)
	var ambient_energy: float = lerpf(
			lerpf(_doggerland_settings.ambient_energy_curve.sample(t),
					_manifold_settings.ambient_energy_curve.sample(t), w_to_manifold),
			_glare_settings.ambient_energy_curve.sample(t), w_to_glare)

	## Light adds up in linear space, and the environment takes one colour.
	var ambient: Color = ambient_color.srgb_to_linear() * ambient_energy \
			+ CITY_GLOW.srgb_to_linear() * city_lights * (1.0 - w_to_manifold)
	env.ambient_light_color = ambient.linear_to_srgb()
	env.ambient_light_energy = 1.0

	# — Туман + плотный пояс при пролёте через границу страт —
	if _settings.fog_enabled:
		var fog_col: Color = _doggerland_settings.fog_color_gradient.sample(t) \
				.lerp(_manifold_settings.fog_color_gradient.sample(t), w_to_manifold) \
				.lerp(_glare_settings.fog_color_gradient.sample(t), w_to_glare)
		var fog_density: float = lerpf(
				lerpf(_doggerland_settings.fog_density_curve.sample(t),
						_manifold_settings.fog_density_curve.sample(t), w_to_manifold),
				_glare_settings.fog_density_curve.sample(t), w_to_glare)
		var fog_sky_affect: float = lerpf(
				lerpf(_doggerland_settings.fog_sky_affect,
						_manifold_settings.fog_sky_affect, w_to_manifold),
				_glare_settings.fog_sky_affect, w_to_glare)

		var band_factor: float = WorldSystems.get_fog_band_factor(anchor_y)
		if band_factor > 0.001:
			var is_lower: bool = absf(anchor_y - WorldSystems.STRATUM_DOGGERLAND_TOP) \
					<= absf(anchor_y - WorldSystems.STRATUM_MANIFOLD_TOP)
			var band_col: Color = LOWER_BAND_FOG_COLOR_NIGHT.lerp(LOWER_BAND_FOG_COLOR_DAY, day_factor) \
					if is_lower else UPPER_BAND_FOG_COLOR_NIGHT.lerp(UPPER_BAND_FOG_COLOR_DAY, day_factor)
			var band_density: float = LOWER_BAND_FOG_DENSITY if is_lower else UPPER_BAND_FOG_DENSITY
			fog_col = fog_col.lerp(band_col, band_factor * 0.85)
			fog_density = lerpf(fog_density, band_density, band_factor)
			fog_sky_affect = lerpf(fog_sky_affect, 1.0, band_factor * 0.7)

		env.fog_light_color = fog_col
		env.fog_density = fog_density
		env.fog_sky_affect = fog_sky_affect

# =============================================================================
# grain_effect.gd — full-screen film grain, thinnest at the character.
#
# A ColorRect over the whole viewport driving vfx/shaders/grain_effect.gdshader.
# The shader reads SCREEN_TEXTURE and mixes noise into it by DISTANCE FROM THE
# CENTRE OF THE FRAME: clear inside fade_radius, grain rising across
# fade_distance beyond it, both measured in fractions of the half-diagonal so
# 1.0 is the corner at any resolution. A vignette — grain in the corners and a
# little along the edges.
#
# It tracked the CHARACTER until 2026-09-03, unprojecting them every frame so
# the clear hole drove around the frame. That is why this file no longer needs a
# camera, a player reference or any per-frame unprojection.
#
# Lives in vfx/ rather than ui/hud/ because it states nothing. Everything in
# ui/hud/ reports a fact — rounds, stamina, stance, what F is pointing at — and
# is read. This is a look applied to the picture, and its shader already lives
# next door in vfx/shaders/.
#
# It was ui/hud/fade_by_distance/fade_by_distance.gd until 2026-09-03, and was
# referenced by nothing: no scene, no material, and a pause hookup waiting on a
# signal (fog_effect_toggled) that no node in this project has ever emitted. The
# name went too — the header of the file already called it "эффект зерна", and
# the shader beside it was already called grain_effect.
# =============================================================================
extends ColorRect
class_name GrainEffect

const GROUP: StringName = &"grain_effect"
## Phase right before the systolic double-knock (matches DamageVignette.BEAT_BEGINS).
const BEAT_BEGINS: float = 0.2
const NEEDS_POLL_INTERVAL: float = 0.25

# Основные параметры эффекта
## Clear out to here, as a FRACTION OF THE HALF-DIAGONAL — 1.0 is the corner.
## Not pixels: see the shader's own comment for why pixels could not describe a
## vignette at all.
@export var fade_radius: float = 0.56
## ...then grain ramps to full over this much more. 0.56 + 0.44 lands right at
## the corner, keeping the center panorama clean while framing the edges.
@export var fade_distance: float = 0.44
@export var grain_intensity: float = 0.14
@export var grain_scale: float = 1.0
@export var time_speed: float = 0.05
@export var effect_enabled: bool = true

# Параметры анимации появления
@export_group("Fade In Animation")
@export var fade_in_delay: float = 0.0
@export var fade_in_duration: float = 0.6

# Параметры анимации паузы
@export_group("Pause Animation")
@export var pause_transition_duration: float = 0.8
## Where the vignette closes to while the menu is up. The grain walks inward
## toward the centre and frames the menu window rather than covering it —
## Stan's call, 2026-09-03. Zero would put full grain over the menu itself.
@export var pause_fade_radius: float = 0.18
## The ramp while paused. Tighter than the resting one, so the closed-in
## vignette has a defined edge instead of a long smear.
@export var pause_fade_distance: float = 0.30

@export_group("Physiology")
## Minimum clear radius when sleep exhaustion peaks (center stays readable).
@export var exhausted_fade_radius: float = 0.22
## Tighter vignette edge when exhausted so peripheral vision feels heavy.
@export var exhausted_fade_distance: float = 0.34
## Resting corner darkening (matches original 0.84 floor).
@export var base_vignette_darkness: float = 0.16
## Corner darkening at peak sleep exhaustion.
@export var exhausted_vignette_darkness: float = 0.56
## Extra photographic grain added at the periphery when exhausted.
@export var fatigue_grain_boost: float = 0.14
## Inward radius tug on each systolic heartbeat / damage impact.
@export var pulse_radius_tug: float = 0.10
## Extra grain spike during a damage / bleeding / nerves heartbeat pulse.
@export var pulse_grain_boost: float = 0.22
## Extra edge darkness on a strong heartbeat pulse.
@export var pulse_darkness_boost: float = 0.20
## HP ratio below which continuous heartbeat pulsing engages in film grain.
@export var low_hp_threshold: float = 0.35
@export var heartbeat_hz: float = 1.15
@export var hit_decay_rate: float = 2.2

@onready var _material := material as ShaderMaterial    # Материал шейдера
var _prev_enabled := true                              # Пред. состояние эффекта
var _is_paused := false                                # Флаг паузы
var _fade_in_tween: Tween
var _pause_tween: Tween

var _fade_in_progress: float = 0.0
var _pause_blend: float = 0.0

var _needs: NeedsComponent = null
var _health: HealthComponent = null
var _nerves: NervesComponent = null
var _last_hp: float = -1.0

var _fatigue_target: float = 0.0
var _cold_target: float = 0.0
var _fatigue: float = 0.0
var _cold: float = 0.0
var _low_hp: float = 0.0
var _bleeding: float = 0.0
var _hit_pulse: float = 0.0
var _throb_seconds: float = 0.0
var _pulse_phase: float = 0.0
var _needs_poll_accum: float = 0.0
var _dirty: bool = true

var _eff_radius: float = 0.56
var _eff_distance: float = 0.44
var _eff_intensity: float = 0.14
var _eff_darkness: float = 0.16
var _eff_pulse: float = 0.0


func _ready() -> void:
	# The pause transition is an animation ABOUT the pause, so it has to keep
	# running while the tree is paused — otherwise the tween below is frozen on
	# its first value and the effect simply snaps.
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(GROUP)

	if _material:
		_update_static_params()        # Записываем параметры в шейдер
		## The vignette is measured against the half-diagonal, so a resize
		## changes what its radii mean. One line here beats a per-frame write.
		get_viewport().size_changed.connect(_update_static_params)
	else:
		push_warning("[GrainEffect] No ShaderMaterial on this ColorRect — nothing to drive")

	# PlayerState is the project's only source of truth about the pause (it sets
	# get_tree().paused itself, in open_menu()/close_menu()). The signal this
	# file used to wait for, fog_effect_toggled on some InputManager NodePath,
	# has never existed anywhere in the project.
	PlayerState.mode_changed.connect(_on_player_mode_changed)

	GameSettings.subscribe(_apply_game_settings)
	_apply_game_settings()
	force_refresh_physiology(true)

	# 🔷️ Запуск анимации появления (fade-in) после задержки
	if fade_in_delay > 0.0:
		await get_tree().create_timer(fade_in_delay).timeout
	_animate_fade_in()


func on_world_ready(context: WorldContext) -> void:
	if context == null or context.player == null:
		return
	var player := context.player
	_needs = player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	_health = player.get_node_or_null(^"HealthComponent") as HealthComponent
	_nerves = player.get_node_or_null(^"NervesComponent") as NervesComponent

	if _needs != null and not _needs.band_changed.is_connected(_on_need_band_changed):
		_needs.band_changed.connect(_on_need_band_changed)
	if _health != null:
		_last_hp = _health.current_health
		if not _health.health_changed.is_connected(_on_health_changed):
			_health.health_changed.connect(_on_health_changed)
		if not _health.condition_changed.is_connected(_on_condition_changed):
			_health.condition_changed.connect(_on_condition_changed)
		if not _health.died.is_connected(_on_player_died):
			_health.died.connect(_on_player_died)
	if is_inside_tree():
		force_refresh_physiology(true)


func _exit_tree() -> void:
	GameSettings.unsubscribe(_apply_game_settings)


func _apply_game_settings() -> void:
	GameSettings.ensure_loaded()
	effect_enabled = GameSettings.film_grain_enabled
	grain_intensity = GameSettings.film_grain_strength
	_prev_enabled = effect_enabled
	_dirty = true
	if _material != null:
		_material.set_shader_parameter("effect_enabled", effect_enabled)
		_push_frame_params()


## ============================================
## 🔵 PROCESS
## ============================================

func _process(delta: float) -> void:
	if not _material:
		return
	if effect_enabled != _prev_enabled:
		_material.set_shader_parameter("effect_enabled", effect_enabled)
		_prev_enabled = effect_enabled
		_dirty = true

	if not _is_paused:
		_needs_poll_accum += delta
		if _needs_poll_accum >= NEEDS_POLL_INTERVAL:
			_needs_poll_accum = 0.0
			_sample_needs_targets()

		var was_active := _is_physiology_active()
		_fatigue = move_toward(_fatigue, _fatigue_target, delta * 1.4)
		_cold = move_toward(_cold, _cold_target, delta * 1.4)
		if _hit_pulse > 0.0:
			_hit_pulse = maxf(_hit_pulse - delta * hit_decay_rate, 0.0)
		if _throb_seconds > 0.0:
			_throb_seconds = maxf(_throb_seconds - delta, 0.0)

		var nerves_tension := _get_nerves_tension()
		var heart_drive := maxf(maxf(_low_hp, _bleeding), maxf(clampf(_throb_seconds / 3.0, 0.0, 1.0), nerves_tension * 0.65))
		if heart_drive > 0.002:
			var hz := heartbeat_hz * lerpf(1.0, 1.38, maxf(_low_hp, nerves_tension))
			_pulse_phase = fmod(_pulse_phase + delta * hz, 1.0)
		elif _hit_pulse <= 0.002:
			_pulse_phase = 0.0

		if was_active or _is_physiology_active():
			_dirty = true

	if _dirty:
		_push_frame_params()
		if _fade_in_progress >= 1.0 and (_pause_blend <= 0.0 or _pause_blend >= 1.0) and not _is_physiology_active():
			_dirty = false


## ============================================
## 🔵 PHYSIOLOGY SIGNALS & PUBLIC HOOKS
## ============================================

## One synchronized systolic beat in film grain (called alongside DamageVignette.beat).
func beat(much: float) -> void:
	if _health != null and _health.is_dead():
		return
	_throb_seconds = maxf(_throb_seconds, clampf(much, 0.0, 1.0) * 3.0)
	_pulse_phase = BEAT_BEGINS
	_dirty = true


## Sustained post-night heartbeat throb (called alongside DamageVignette.throb).
func throb(seconds: float) -> void:
	if _health != null and _health.is_dead():
		return
	_throb_seconds = maxf(_throb_seconds, maxf(seconds, 0.0))
	_dirty = true


## Re-samples NeedsComponent and HealthComponent immediately. When `snap` is true,
## jumps smoothed factors to their current targets and pushes shader uniforms at once.
func force_refresh_physiology(snap: bool = false) -> void:
	_sample_needs_targets()
	_sample_health_state()
	if snap:
		_fatigue = _fatigue_target
		_cold = _cold_target
	_dirty = true
	if _material != null:
		_push_frame_params()


## Inspection snapshot for playtest bot assertions and diagnostics.
func get_physiology_state() -> Dictionary:
	return {
		"fatigue": _fatigue,
		"cold": _cold,
		"pulse": _eff_pulse,
		"effective_radius": _eff_radius,
		"effective_distance": _eff_distance,
		"effective_intensity": _eff_intensity,
		"effective_darkness": _eff_darkness,
	}


func _on_need_band_changed(_need: NeedsComponent.Need, _band: NeedsComponent.Band) -> void:
	_sample_needs_targets()
	_dirty = true


func _on_health_changed(current: float, maximum: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp and current > 0.0:
		var lost := _last_hp - current
		_hit_pulse = maxf(_hit_pulse, clampf(lost / 22.0, 0.42, 1.0))
		_pulse_phase = BEAT_BEGINS
	_last_hp = current
	_refresh_low_hp(current, maximum)
	_dirty = true


func _on_condition_changed(_conditions: int) -> void:
	_sample_health_state()
	_dirty = true


func _on_player_died() -> void:
	_hit_pulse = 0.0
	_throb_seconds = 0.0
	_low_hp = 0.0
	_bleeding = 0.0
	_dirty = true


func _sample_needs_targets() -> void:
	if _needs == null:
		_fatigue_target = 0.0
		_cold_target = 0.0
		return
	var sleep_h := _needs.get_hours(NeedsComponent.Need.SLEEP)
	_fatigue_target = _need_severity(sleep_h, _needs.sleep_hours, 0.25)
	var cold_h := _needs.get_hours(NeedsComponent.Need.WARMTH)
	_cold_target = _need_severity(cold_h, _needs.cold_hours, 0.25)


func _sample_health_state() -> void:
	if _health == null or _health.is_dead():
		_low_hp = 0.0
		_bleeding = 0.0
		return
	_refresh_low_hp(_health.current_health, _health.max_health)
	_bleeding = 0.55 if _health.has_condition(HealthComponent.Condition.BLEEDING) else 0.0


func _refresh_low_hp(current: float, maximum: float) -> void:
	if current <= 0.0 or maximum <= 0.0:
		_low_hp = 0.0
	else:
		var ratio := current / maximum
		_low_hp = clampf((low_hp_threshold - ratio) / maxf(low_hp_threshold, 0.001), 0.0, 1.0)


func _need_severity(hours: float, limits: Vector2, tail_fraction: float) -> float:
	if hours <= limits.x:
		return 0.0
	if hours < limits.y:
		var span := maxf(limits.y - limits.x, 0.001)
		return lerpf(0.0, 0.78, (hours - limits.x) / span)
	var tail := maxf(limits.y * tail_fraction, 0.5)
	return lerpf(0.78, 1.0, clampf((hours - limits.y) / tail, 0.0, 1.0))


func _get_nerves_tension() -> float:
	if _nerves == null or (_health != null and _health.is_dead()):
		return 0.0
	return clampf(_nerves.tension, 0.0, 1.0)


func _is_physiology_active() -> bool:
	return _fatigue > 0.001 or _fatigue_target > 0.001 \
			or _cold > 0.001 or _cold_target > 0.001 \
			or _hit_pulse > 0.001 or _throb_seconds > 0.001 \
			or _low_hp > 0.001 or _bleeding > 0.001 \
			or _get_nerves_tension() > 0.001


func _push_frame_params() -> void:
	if _material == null:
		return
	var a := _pulse_phase * TAU
	var wave := clampf(pow(maxf(sin(a), 0.0), 4.0) + 0.65 * pow(maxf(sin(a - 1.25), 0.0), 4.0), 0.0, 1.0)
	var nerves_tension := _get_nerves_tension()
	var heart_drive := maxf(maxf(_low_hp, _bleeding), maxf(clampf(_throb_seconds / 3.0, 0.0, 1.0), nerves_tension * 0.65))
	var pulse_amount := clampf(maxf(_hit_pulse, heart_drive * (0.28 + 0.72 * wave)), 0.0, 1.0)
	var blood_drive := maxf(_low_hp, _bleeding)
	var tint_amount := clampf(maxf(_hit_pulse * 0.95, blood_drive * (0.35 + 0.65 * wave)), 0.0, 1.0)

	# Compute gameplay physiological targets.
	var fatigue_radius := lerpf(fade_radius, exhausted_fade_radius, _fatigue)
	var gameplay_radius := clampf(fatigue_radius - _cold * 0.14 - pulse_radius_tug * pulse_amount, 0.14, fade_radius)
	var gameplay_distance := lerpf(fade_distance, exhausted_fade_distance, maxf(_fatigue, _cold * 0.4))
	var gameplay_darkness := clampf(
		lerpf(base_vignette_darkness, exhausted_vignette_darkness, _fatigue) + pulse_darkness_boost * pulse_amount,
		0.0,
		0.78
	)
	var gameplay_intensity := grain_intensity + fatigue_grain_boost * _fatigue + _cold * 0.08 + pulse_grain_boost * pulse_amount
	var gameplay_speed := time_speed * lerpf(1.0, 0.55, _fatigue) + pulse_amount * 0.09

	# Apply startup fade-in (opens clear hole from 0.0 to current gameplay radius).
	var live_radius := lerpf(0.0, gameplay_radius, _fade_in_progress)
	var live_distance := lerpf(pause_fade_distance, gameplay_distance, _fade_in_progress)

	# Apply menu pause blend cleanly so Pause/Settings stay framed & uncluttered.
	_eff_radius = lerpf(live_radius, pause_fade_radius, _pause_blend)
	_eff_distance = lerpf(live_distance, pause_fade_distance, _pause_blend)
	_eff_intensity = lerpf(gameplay_intensity, grain_intensity, _pause_blend)
	_eff_darkness = lerpf(gameplay_darkness, base_vignette_darkness, _pause_blend)
	_eff_pulse = lerpf(pulse_amount, 0.0, _pause_blend)
	var eff_speed := lerpf(gameplay_speed, 0.0, _pause_blend)
	var eff_cold := lerpf(_cold, 0.0, _pause_blend)
	var eff_tint := lerpf(tint_amount, 0.0, _pause_blend)

	_material.set_shader_parameter("fade_radius", _eff_radius)
	_material.set_shader_parameter("fade_distance", _eff_distance)
	_material.set_shader_parameter("grain_intensity", _eff_intensity)
	_material.set_shader_parameter("time_speed", eff_speed)
	_material.set_shader_parameter("vignette_darkness", _eff_darkness)
	_material.set_shader_parameter("cold_amount", eff_cold)
	_material.set_shader_parameter("pulse_tint", eff_tint)


## ============================================
## 🔵 CALLBACK: ПАУЗА/ПЕРЕЗАПУСК ЭФФЕКТА ПО СИГНАЛУ
## ============================================

func _on_player_mode_changed(old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	var paused := new_mode == PlayerState.Mode.MENU
	if paused == _is_paused:
		return
	if old_mode != PlayerState.Mode.MENU and not paused:
		return

	if paused:
		_animate_to_paused()
	else:
		_animate_to_unpaused()

	_is_paused = paused


## ============================================
## 🟦 АНИМАЦИИ: FADE-IN, PAUSE, UNPAUSE
## ============================================

func _animate_fade_in() -> void:
	if _fade_in_tween:
		_fade_in_tween.kill()

	_fade_in_progress = 0.0
	_dirty = true
	_fade_in_tween = create_tween()
	_fade_in_tween.set_ease(Tween.EASE_OUT)
	_fade_in_tween.set_trans(Tween.TRANS_CUBIC)
	_fade_in_tween.tween_method(_set_fade_in_progress, 0.0, 1.0, fade_in_duration)


func _animate_to_paused() -> void:
	if _pause_tween:
		_pause_tween.kill()

	_dirty = true
	_pause_tween = create_tween()
	_pause_tween.set_ease(Tween.EASE_IN_OUT)
	_pause_tween.set_trans(Tween.TRANS_CUBIC)
	_pause_tween.tween_method(_set_pause_blend, _pause_blend, 1.0, pause_transition_duration)


func _animate_to_unpaused() -> void:
	if _pause_tween:
		_pause_tween.kill()

	_dirty = true
	_pause_tween = create_tween()
	_pause_tween.set_ease(Tween.EASE_OUT)
	_pause_tween.set_trans(Tween.TRANS_CUBIC)
	_pause_tween.tween_method(_set_pause_blend, _pause_blend, 0.0, pause_transition_duration)


func _set_fade_in_progress(value: float) -> void:
	_fade_in_progress = value
	_dirty = true


func _set_pause_blend(value: float) -> void:
	_pause_blend = value
	_dirty = true


## ============================================
## 🟦 ОБНОВЛЕНИЕ СТАТИЧЕСКИХ ПАРАМЕТРОВ В МАТЕРИАЛ
## ============================================

func _update_static_params() -> void:
	if not _material:
		return
	_material.set_shader_parameter("viewport_size", get_viewport().get_visible_rect().size)
	_material.set_shader_parameter("grain_scale", grain_scale)
	_dirty = true
	_push_frame_params()


## ============================================
## 🟦 ПУБЛИЧНЫЕ ФУНКЦИИ (ОПЦИОНАЛЬНО)
## ============================================

func is_paused() -> bool:
	return _is_paused

# =============================================================================
# damage_vignette.gd — Blackrock Torn-Ink Hit Flash & Critical-HP Edge Vignette.
#
# Subscribes to HealthComponent.health_changed via on_world_ready().
# Completely hidden and non-processing (0.00 ms) while HP > 32% and idle.
# =============================================================================
class_name DamageVignette
extends Control

const GROUP: StringName = &"damage_vignette"
const LOW_HP_THRESHOLD: float = 0.32
const HIT_DECAY_RATE: float = 2.6
const PULSE_HZ: float = 1.15
## Just before the first of the two knocks.
const BEAT_BEGINS: float = 0.2

@onready var _rect: ColorRect = $VignetteRect

var _health: HealthComponent = null
var _mat: ShaderMaterial = null
var _last_hp: float = -1.0
var _hit_flash: float = 0.0
var _low_hp: float = 0.0
var _pulse_phase: float = 0.0
## Seconds the heart still beats in his eyes after a bad night.
var _throbs: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(GROUP)
	visible = false
	set_process(false)
	if _rect != null and _rect.material is ShaderMaterial:
		_mat = _rect.material as ShaderMaterial


func on_world_ready(context: WorldContext) -> void:
	if context == null or context.player == null:
		return
	_health = context.player.get_node_or_null(^"HealthComponent") as HealthComponent
	if _health != null:
		_last_hp = _health.current_health
		_health.health_changed.connect(_on_health_changed)
		_health.died.connect(_on_died)
		_refresh_low_hp(_health.current_health, _health.max_health)


func _on_health_changed(current: float, maximum: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp and current > 0.0:
		var lost: float = _last_hp - current
		_hit_flash = maxf(_hit_flash, clampf(lost / 24.0, 0.35, 1.0))
	_last_hp = current
	_refresh_low_hp(current, maximum)


func throb(seconds: float) -> void:
	_throbs = seconds
	visible = true
	set_process(true)


## One beat of it, now and together with what he hears (NervesComponent). `much` 0 to 1.
func beat(much: float) -> void:
	throb(much * 3.0)
	_pulse_phase = BEAT_BEGINS


func _on_died() -> void:
	_throbs = 0.0
	# DeathScreen owns the screen once dead; clear vignette cleanly.
	_hit_flash = 0.0
	_low_hp = 0.0
	visible = false
	set_process(false)


func _refresh_low_hp(current: float, maximum: float) -> void:
	if current <= 0.0 or maximum <= 0.0:
		_low_hp = 0.0
	else:
		var ratio: float = current / maximum
		_low_hp = clampf((LOW_HP_THRESHOLD - ratio) / LOW_HP_THRESHOLD, 0.0, 1.0)
	if _hit_flash > 0.002 or _low_hp > 0.002:
		visible = true
		set_process(true)
		_push_uniforms()


func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta * HIT_DECAY_RATE, 0.0)
	_throbs = maxf(_throbs - delta, 0.0)
	if _low_hp > 0.002 or _throbs > 0.0:
		_pulse_phase = fmod(_pulse_phase + delta * PULSE_HZ, 1.0)
	_push_uniforms()
	if _hit_flash <= 0.002 and _low_hp <= 0.002 and _throbs <= 0.0:
		visible = false
		set_process(false)


func _push_uniforms() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter(&"hit_flash", _hit_flash)
	_mat.set_shader_parameter(&"low_hp", _low_hp)
	_mat.set_shader_parameter(&"throb", clampf(_throbs / 3.0, 0.0, 1.0))
	_mat.set_shader_parameter(&"pulse_phase", _pulse_phase)

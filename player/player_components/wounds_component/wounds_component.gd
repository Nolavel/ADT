# =============================================================================
# wounds_component.gd — WoundsComponent: what a fight leaves on him.
#
# Blood on the clothes, his own and other people's, an open wound, a broken bone. Clothes are no
# mask (docs/core_loop.md: no disguise), they are a trace: blood is seen from farther off than a
# face. What is broken does not mend by itself and not in bed. Each stratum has its own way of
# setting that right, see docs/architecture/wounds.md.
#
# HealthComponent keeps the two conditions and what they cost. This says when they begin, what one
# sees of it, and what it does to his walk.
# =============================================================================
extends Node
class_name WoundsComponent

signal changed()

## From here on everybody sees it, and as far as that, metres.
const SHOWS: float = 0.25
const SEEN_FROM: float = 16.0
const BY_A_BLOW: float = 0.1
const BY_A_DEATH: float = 0.3
const BY_A_SHOT: float = 0.25
## A shot from farther off leaves nothing on him.
const SPRAYS: float = 3.5
const OWN: float = 0.14
## An open wound goes on soaking, a minute of the one who plays for all that.
const SOAKS: float = 1.0 / 60.0
const SOAKED: float = 0.7
## Walk of somebody with a broken bone, and how much it sways between one leg and the other.
const LIMPS: float = 0.5
const SWAYS: float = 0.14
const STEPS: float = 8.5
const DROPS_EVERY: float = 1.7
const BLOOD: StringName = &"blood"

## 0 to 1.
var blood: float = 0.0
## Some of it is not his. Whatever takes it off him can tell whose it was.
var is_others: bool = false

var _player: CharacterBody3D = null
var _health: HealthComponent = null
var _drops: BloodDrops = null
var _last_health: float = -1.0
var _dropped_at: Vector3 = Vector3.INF


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_health = _player.get_node(^"HealthComponent") as HealthComponent
	_player.connect(&"punch_landed", _on_blow)
	_player.connect(&"shot_landed", _on_shot)
	_health.health_changed.connect(_on_health_changed)
	_health.condition_changed.connect(func(_mask: int) -> void: changed.emit())
	_drops = BloodDrops.new()
	add_child(_drops)


func _physics_process(delta: float) -> void:
	if not _health.has_condition(HealthComponent.Condition.BLEEDING):
		return
	if blood < SOAKED:
		_stain(SOAKS * delta, false)
	if _player.is_on_floor() and _player.global_position.distance_to(_dropped_at) > DROPS_EVERY:
		_dropped_at = _player.global_position
		_drops.drop(_dropped_at)


func is_bloody() -> bool:
	return blood >= SHOWS


func is_hurt() -> bool:
	return _health.has_any_condition()


## Whoever is after money sees somebody who can neither run nor hit back.
func is_easy_prey() -> bool:
	return is_hurt() or _health.get_band() == HealthComponent.Band.CRITICAL \
			or (_player.get_node(^"NervesComponent") as NervesComponent).is_spent()


## What is left of his pace.
func get_pace() -> float:
	if not _health.has_condition(HealthComponent.Condition.FRACTURE):
		return 1.0
	return LIMPS + SWAYS * sin(Engine.get_physics_frames() * STEPS / Engine.physics_ticks_per_second)


func clean() -> void:
	blood = 0.0
	is_others = false
	_show()
	changed.emit()


## These have been on somebody who bled.
func soak(up_to: float) -> void:
	_stain(maxf(up_to - blood, 0.0), true)


## The bone is set and the wound shut, and he is as good as `up_to` of himself again.
func mend(up_to: float) -> void:
	_health.remove_condition(HealthComponent.Condition.FRACTURE)
	_health.remove_condition(HealthComponent.Condition.BLEEDING)
	_health.heal(_health.max_health, _health.max_health * up_to)


func _on_blow(victim: Node3D) -> void:
	_soil(victim, BY_A_BLOW)


func _on_shot(victim: Node3D) -> void:
	if victim.global_position.distance_to(_player.global_position) < SPRAYS:
		_soil(victim, BY_A_SHOT)


func _soil(victim: Node3D, by: float) -> void:
	var body := victim as NPCBase
	if body == null or body.nature != ActorBase.Nature.HUMAN:
		return
	_stain(by + (BY_A_DEATH if body.get_health() <= 0.0 else 0.0), true)


## Every blow costs him some of his own. The one that brings him down to the last third opens him up.
func _on_health_changed(current: float, _maximum: float) -> void:
	var lost := _last_health - current
	_last_health = current
	if lost < 3.0:
		return
	_stain(OWN, false)
	if _health.get_ratio() < HealthComponent.BAND_CRITICAL_RATIO and not _health.is_dead():
		_health.add_condition(HealthComponent.Condition.BLEEDING)


func _stain(by: float, others: bool) -> void:
	var was := is_bloody()
	blood = minf(blood + by, 1.0)
	is_others = is_others or others
	_show()
	if was != is_bloody():
		changed.emit()


func _show() -> void:
	(_player.get_node(^"Rig") as PersonRig).body.set_instance_shader_parameter(BLOOD, blood)


# -- Saving, see PlayerPersistenceSystem ----------------------------------

func get_save_key() -> StringName:
	return &"wounds"


func get_save_data() -> Dictionary:
	return {"blood": blood, "is_others": is_others}


func load_save_data(data: Dictionary) -> void:
	blood = float(data.get("blood", 0.0))
	is_others = bool(data.get("is_others", false))
	_last_health = -1.0
	_show()
	changed.emit()

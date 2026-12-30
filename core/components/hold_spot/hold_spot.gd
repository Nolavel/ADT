# =============================================================================
# hold_spot.gd — HoldSpot: a place where the player holds F to do something.
#
# The slot of a turnstile, a machine, a body on the ground. It takes the key while the
# player is near and there is something to do here, and only when nobody else has it
# (InputSystems.claim_interact). What happens then is up to whoever hears `used`.
# =============================================================================
extends Node3D
class_name HoldSpot

signal begun(player: CharacterBody3D)
signal used(player: CharacterBody3D)

const LOOK_TICKS: int = 4

@export var reach: float = 1.1
@export var hold_time: float = 0.45
@export var prompt_label: String = ""

## Whether there is anything to do here at the moment.
var is_wanted: Callable = func() -> bool: return true

var _player: CharacterBody3D = null
var _has_key: bool = false
## How long the key had been down when it began to count here, below zero while it does not.
var _from: float = -1.0
var _prompt: HoldPrompt = null

## How long the key had been down when a spot was done with it. One press does one thing,
## and whoever is next in reach does not get the rest of it.
static var _spent: float = INF


func _exit_tree() -> void:
	_let_go()


func _physics_process(_delta: float) -> void:
	if (Engine.get_physics_frames() + get_instance_id()) % LOOK_TICKS != 0:
		return
	var can_use := _is_in_reach() and bool(is_wanted.call())
	if can_use and not _has_key and _is_key_free():
		_has_key = true
		InputSystems.claim_interact(self)
		_get_prompt().show_prompt(self, prompt_label)
	elif not can_use:
		_let_go()


func _is_in_reach() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if _player == null or PlayerState.mode != PlayerState.Mode.ON_FOOT or not _player.is_movement_enabled():
		return false
	var away := _player.global_position - global_position
	return absf(away.y) < 1.8 and Vector2(away.x, away.z).length() < reach


## Something to pick up goes first.
func _is_key_free() -> bool:
	var interact := _player.get_node_or_null(^"InteractComponent") as InteractComponent
	return not InputSystems.is_interact_claimed() \
			and not (interact != null and interact.is_target_in_prompt_range())


func _let_go() -> void:
	if not _has_key:
		return
	_has_key = false
	_from = -1.0
	InputSystems.release_interact(self)
	if _get_prompt() != null:
		_get_prompt().set_holding(false)
		_get_prompt().set_progress(0.0)
		_get_prompt().hide_prompt()


# -- The interact key, see InputSystems -----------------------------------

func on_interact_claimed() -> void:
	_spent = INF
	_begin(0.0)


## Who was quick has pressed it before the spot took the key: that counts from here on.
func on_interact_held(duration: float) -> void:
	if not _has_key or duration >= _spent:
		return
	_spent = INF
	if _from < 0.0:
		_begin(duration)
	_get_prompt().set_progress(clampf((duration - _from) / hold_time, 0.0, 1.0))
	if duration - _from < hold_time:
		return
	_spent = duration
	_from = -1.0
	used.emit(_player)


func _begin(from: float) -> void:
	_from = from
	_get_prompt().set_holding(true)
	begun.emit(_player)


func on_interact_released(_duration: float) -> void:
	_from = -1.0
	if _get_prompt() != null:
		_get_prompt().set_holding(false)
		_get_prompt().set_progress(0.0)


func _get_prompt() -> HoldPrompt:
	if not is_instance_valid(_prompt) and is_inside_tree():
		_prompt = get_tree().get_first_node_in_group(HoldPrompt.GROUP_HOLD_PROMPT) as HoldPrompt
	return _prompt if is_instance_valid(_prompt) else null

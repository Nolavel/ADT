# =============================================================================
# meal_component.gd — MealComponent: what he has bought at a stall and not eaten up yet.
#
# A hot pouch in his hand. He eats while he stands or walks, and bite by bite it fills him. Until it is
# empty it can be taken from him: by the wind behind a hover (Gusts), if he looks it in the face, and by
# whoever strikes him. What he has eaten he has eaten.
#
# Not saved: a meal takes seconds.
# =============================================================================
extends Node
class_name MealComponent

const LASTS: float = 9.0
const BITES: int = 3

var _player: CharacterBody3D
var _needs: NeedsComponent
var _pouch := MeshInstance3D.new()
## Seconds of eating left, and hours without food that one of them makes up for.
var _left: float = 0.0
var _worth: float = 0.0
var _until_bite: float = 0.0


func _ready() -> void:
	name = "MealComponent"
	_player = get_parent() as CharacterBody3D
	_needs = _player.get_node(^"NeedsComponent") as NeedsComponent
	_pouch.mesh = PersonProps.get_mesh(&"pouch")
	_pouch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pouch.hide()
	set_process(false)


func has_food() -> bool:
	return _left > 0.0


## It is in his hand.
func take() -> void:
	_left = LASTS
	_worth = _needs.get_hours(NeedsComponent.Need.FOOD) / LASTS
	_until_bite = 1.1
	_needs.begin_meal()
	_hold()
	_pouch.show()
	set_process(true)


## Where it is, for whoever takes it from him.
func get_place() -> Vector3:
	return _pouch.global_position


## Gone, and nobody gives it back. False if there was nothing.
func lose() -> bool:
	if not has_food():
		return false
	_finish()
	return true


func _process(delta: float) -> void:
	if _player.is_dead() or Blackout.is_going_on():
		_finish()
		return
	## Nobody eats at a run or with his fists up.
	if _player.get_current_speed() > Hush.RUNS or PlayerState.stance == PlayerState.Stance.COMBAT:
		return
	_hold()
	var bitten := minf(delta, _left)
	_left -= bitten
	_needs.swallow(_worth * bitten)
	_until_bite -= delta
	if _until_bite <= 0.0:
		_until_bite = LASTS / BITES
		_player.play_bite()
	if _left <= 0.0:
		_finish()


func _finish() -> void:
	_left = 0.0
	_pouch.hide()
	set_process(false)


## In the other hand, when there is something else in this one.
func _hold() -> void:
	var rig: PersonRig = _player.rig
	var hand := rig.right_grip if _player.get_drawn_firearm() == null else rig.left_grip
	if _pouch.get_parent() == hand:
		return
	if _pouch.get_parent() != null:
		_pouch.get_parent().remove_child(_pouch)
	hand.add_child(_pouch)

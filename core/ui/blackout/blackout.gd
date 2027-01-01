# =============================================================================
# blackout.gd — Blackout: the player's eyes close, something is done to him, they open again.
#
# For whatever happens that he does not see: being carried off (BroughtIn), being cut (NewEyes).
# =============================================================================
extends CanvasLayer
class_name Blackout

const CLOSES: float = 0.9
const OPENS: float = 1.6
## Over the whole of the HUD.
const LAYER: int = 90

static var _current: Blackout = null


## Calls `what` in the dark. False if his eyes are shut already, or for good.
static func begin(player: CharacterBody3D, stays_shut: float, what: Callable) -> bool:
	if is_going_on() or player.is_dead():
		return false
	_current = Blackout.new()
	player.get_tree().current_scene.add_child(_current)
	_current._run(player, stays_shut, what)
	return true


static func is_going_on() -> bool:
	return is_instance_valid(_current)


func _run(player: CharacterBody3D, stays_shut: float, what: Callable) -> void:
	layer = LAYER
	player.set_movement_enabled(false)
	var lids := ColorRect.new()
	lids.color = Color(0.0, 0.0, 0.0, 0.0)
	lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lids)
	var tween := create_tween()
	tween.tween_property(lids, ^"color:a", 1.0, CLOSES)
	tween.tween_callback(func() -> void:
		if is_instance_valid(player) and not player.is_dead():
			what.call())
	tween.tween_interval(stays_shut)
	tween.tween_property(lids, ^"color:a", 0.0, OPENS)
	tween.tween_callback(queue_free)

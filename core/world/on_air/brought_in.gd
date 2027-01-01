# =============================================================================
# brought_in.gd — BroughtIn: somebody has earned the price on his head (OnAir).
#
# They take his coupons, and he is thrown down to where what nobody needs ends up. With that he
# has paid: the city shows him no longer. What he owes on the eye he owes.
# =============================================================================
extends CanvasLayer
class_name BroughtIn

const HOURS: float = 3.0
const CLOSES: float = 0.9
const STAYS_SHUT: float = 1.2
const OPENS: float = 1.6
## Over the whole of the HUD.
const LAYER: int = 90
## Not in the quarter he was caught in.
const FAR_ENOUGH: float = 120.0

static var _current: BroughtIn = null

var _player: CharacterBody3D


static func begin(player: CharacterBody3D) -> void:
	if is_instance_valid(_current) or player.is_dead():
		return
	_current = BroughtIn.new()
	_current._player = player
	player.get_tree().current_scene.add_child(_current)


static func is_going_on() -> bool:
	return is_instance_valid(_current)


func _ready() -> void:
	layer = LAYER
	_player.set_movement_enabled(false)
	var lids := ColorRect.new()
	lids.color = Color(0.0, 0.0, 0.0, 0.0)
	lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lids)
	var tween := create_tween()
	tween.tween_property(lids, ^"color:a", 1.0, CLOSES)
	tween.tween_callback(_throw_down)
	tween.tween_interval(STAYS_SHUT)
	tween.tween_property(lids, ^"color:a", 0.0, OPENS)
	tween.tween_callback(queue_free)


func _throw_down() -> void:
	if not is_instance_valid(_player) or _player.is_dead():
		return
	_player.lose_coupons()
	(get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir).clear()
	(get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem).total_game_hours += HOURS
	var where := _find_place(_player.global_position)
	_player.wake_at(where.origin + Vector3.UP * 0.1, where.basis.get_euler().y)


## Somewhere in the poorest quarters, where people stand about.
static func _find_place(from: Vector3) -> Transform3D:
	var places: Array[Transform3D] = []
	for plan in WayMap.quarters.slice(0, 2):
		places.append_array(plan.haunts.filter(func(haunt: Transform3D) -> bool:
				return haunt.origin.distance_to(from) > FAR_ENOUGH))
	return places.pick_random() if not places.is_empty() else Transform3D(Basis.IDENTITY, WorldSystems.spawn_point)

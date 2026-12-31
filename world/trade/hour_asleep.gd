# =============================================================================
# hour_asleep.gd — HourAsleep: the eyes close, the clock goes on an hour, they open again.
#
# A bed bought by the hour and an armchair in the Glare. What a sleep means is said where it
# always is (LodgingSystem.slept), and like every bed it saves the game (LodgingRoom).
# =============================================================================
extends CanvasLayer
class_name HourAsleep

const HOURS: float = 1.0
## All such beds are one entry in the book of rooms.
const ROOM: StringName = &"by_the_hour"
const CLOSES: float = 0.7
const STAYS_SHUT: float = 0.6
const OPENS: float = 1.1
## Over the whole of the HUD.
const LAYER: int = 90

static var _current: HourAsleep = null

var _player: CharacterBody3D
var _may_walk_after: bool = false


## Not with one's fists up.
static func is_possible() -> bool:
	return PlayerState.stance == PlayerState.Stance.PEACE and not is_instance_valid(_current)


static func begin(player: CharacterBody3D) -> void:
	_current = HourAsleep.new()
	_current._player = player
	player.get_tree().current_scene.add_child(_current)


func _ready() -> void:
	layer = LAYER
	_may_walk_after = _player.is_movement_enabled()
	_player.set_movement_enabled(false)
	var lids := ColorRect.new()
	lids.color = Color(0.0, 0.0, 0.0, 0.0)
	lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lids)
	var tween := create_tween()
	tween.tween_property(lids, ^"color:a", 1.0, CLOSES)
	tween.tween_callback(_pass_the_hour)
	tween.tween_interval(STAYS_SHUT)
	tween.tween_callback(_get_up)
	tween.tween_property(lids, ^"color:a", 0.0, OPENS)
	tween.tween_callback(queue_free)


func _pass_the_hour() -> void:
	var clock := get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem
	var lodging := get_tree().get_first_node_in_group(LodgingSystem.GROUP_LODGING_SYSTEM) as LodgingSystem
	clock.total_game_hours += HOURS
	lodging.notify_slept(ROOM, clock.total_game_hours, HOURS)
	(get_tree().get_first_node_in_group(SaveSystem.GROUP_SAVE_SYSTEM) as SaveSystem).save_to_slot()


func _get_up() -> void:
	if _may_walk_after and is_instance_valid(_player):
		_player.set_movement_enabled(true)

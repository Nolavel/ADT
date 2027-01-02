# =============================================================================
# night.gd — Night: he lies down somewhere, and what that is worth when he gets up.
#
# One way for every place where one sleeps, and every sleep saves the game. What he wakes to goes by
# where he lay down and by how he goes about things (Pattern):
#   QUIET     dark, and then the neon.
#   HUSHED    the dark has lines in it, as from a camera that is not his. His heart still beats in his
#             eyes when he gets up.
#   GIVEN_UP  a lock turns. Something red goes along under the door, and nobody is behind it. He has
#             rested half as much.
# A room keeps the door shut. A bed by the hour has a bad lock: there it is taken for louder than it is.
# In the street somebody goes through his pockets, always. In the Glare nobody lets him lie: he comes to
# in the cell of the precinct in the Manifold (Precinct).
# =============================================================================
extends CanvasLayer
class_name Night

enum Place { ROOM, BY_THE_HOUR, STREET, GLARE }

const HOURS_BY_THE_HOUR: float = 1.0
## Nobody is left to lie there for longer.
const HOURS_IN_THE_STREET: float = 4.0
const HOURS_IN_THE_GLARE: float = 2.0
## So much louder it counts behind a bad lock.
const BAD_LOCK: float = 0.18
const RESTS_HALF: float = 0.5
## All beds by the hour are one entry in the book of rooms, all benches another.
const BY_THE_HOUR: StringName = &"by_the_hour"
const IN_THE_STREET: StringName = &"in_the_street"
const CLOSES: float = 0.8
## How long it is dark, by Pattern.Band.
const DARK: Array[float] = [1.0, 2.6, 3.0]
const OPENS: float = 1.2
## The heart goes on for so long once he is up.
const THROBS: float = 7.0
const LAYER: int = 90
## Whose state changes over the night, see _sleep(): what it comes to is in the saved game.
const MINDS_IT: StringName = &"minds_the_night"
const LIDS: Shader = preload("res://vfx/shaders/night.gdshader")

static var _current: Night = null

var _player: CharacterBody3D
var _place: Place
var _room: StringName
var _hours: float
var _band: Pattern.Band
var _may_walk_after: bool = false
var _is_poorer: bool = false
var _material := ShaderMaterial.new()
## Told once his eyes are open again, with the band it was.
var _after: Callable


## Not with one's fists up.
static func is_possible() -> bool:
	return PlayerState.stance == PlayerState.Stance.PEACE and not is_instance_valid(_current) and not Blackout.is_going_on()


## With somebody after him he cannot, and says so. Whoever takes money for a bed asks before that.
static func is_kept_awake(player: CharacterBody3D) -> bool:
	if not (player.get_node(^"NervesComponent") as NervesComponent).is_anybody_after_him():
		return false
	player.say_not_now()
	return true


static func is_going_on() -> bool:
	return is_instance_valid(_current)


static func begin(player: CharacterBody3D, place: Place, room: StringName, hours: float, after: Callable = Callable()) -> void:
	_current = Night.new()
	_current._player = player
	_current._place = place
	_current._room = room
	_current._hours = hours
	_current._after = after
	player.get_tree().current_scene.add_child(_current)


## Where he sits, in the open.
static func begin_outside(player: CharacterBody3D) -> void:
	if player.global_position.y > WorldSystems.STRATUM_MANIFOLD_TOP:
		begin(player, Place.GLARE, IN_THE_STREET, HOURS_IN_THE_GLARE)
	else:
		begin(player, Place.STREET, IN_THE_STREET, HOURS_IN_THE_STREET)


func _ready() -> void:
	layer = LAYER
	_band = (_find(Pattern.GROUP) as Pattern).get_band(BAD_LOCK if _place == Place.BY_THE_HOUR else 0.0)
	_may_walk_after = _player.is_movement_enabled()
	_player.set_movement_enabled(false)
	_material.shader = LIDS
	_material.set_shader_parameter(&"lines", 1.0 if _band == Pattern.Band.HUSHED else 0.0)
	var lids := ColorRect.new()
	lids.material = _material
	lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lids)
	var tween := create_tween()
	tween.tween_method(_move_lids.bind(&"shut"), 0.0, 1.0, CLOSES)
	tween.tween_callback(_sleep)
	if _band == Pattern.Band.GIVEN_UP:
		tween.tween_interval(DARK[_band] * 0.4)
		tween.tween_callback(SoundSystems.play.bind(&"lock_turns"))
		tween.tween_method(_move_lids.bind(&"beam"), 0.0, 1.0, DARK[_band] * 0.6)
	else:
		if _band == Pattern.Band.HUSHED:
			tween.tween_callback(SoundSystems.play.bind(&"night_lines"))
		tween.tween_interval(DARK[_band])
	tween.tween_callback(_get_up)
	tween.tween_method(_move_lids.bind(&"shut"), 1.0, 0.0, OPENS)
	tween.tween_callback(queue_free)


func _move_lids(value: float, what: StringName) -> void:
	_material.set_shader_parameter(what, value)


## In the dark: the clock, his pockets, where he lies, and only then it is written down.
func _sleep() -> void:
	var clock := _find(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem
	## What a camera has of him is sent while he sleeps, whoever lay on the floor gets up, and somebody comes home.
	get_tree().call_group(MINDS_IT, &"begin_night")
	clock.total_game_hours += _hours
	get_tree().call_group(MINDS_IT, &"end_night")
	(_find(LodgingSystem.GROUP_LODGING_SYSTEM) as LodgingSystem).notify_slept(_room, clock.total_game_hours, _hours,
			RESTS_HALF if _band == Pattern.Band.GIVEN_UP else 1.0, _place == Place.STREET)
	if _place == Place.STREET:
		_is_poorer = _player.lose_what_is_loose() > 0
	elif _place == Place.GLARE:
		_may_walk_after = true
		Precinct.take_in(_player)
	(_find(SaveSystem.GROUP_SAVE_SYSTEM) as SaveSystem).save_to_slot()


func _get_up() -> void:
	if not is_instance_valid(_player):
		return
	if _may_walk_after:
		_player.set_movement_enabled(true)
	if _band != Pattern.Band.QUIET:
		get_tree().call_group(DamageVignette.GROUP, &"throb", THROBS)
		get_tree().call_group(GrainEffect.GROUP, &"throb", THROBS)
	if _is_poorer:
		_player.find_pockets_empty()
	if _after.is_valid():
		_after.call(_band)


func _find(group: StringName) -> Node:
	return get_tree().get_first_node_in_group(group)

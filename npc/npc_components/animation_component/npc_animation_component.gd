# =============================================================================
# npc_animation_component.gd — NPCAnimationComponent: which movement a body makes.
#
# Reads the body (NPCBase) and never writes into it. No _process of its own:
# update_animation_blend() and update_head_look() are called by
# NPCBase._physics_process(), because an explicit call has an order and the scene tree
# has not.
#
# One movement at a time and a soft change to the next. Which one is decided by what
# the body really does: how fast it goes and which way, whether it turns or sits. A
# walk is played as fast as the ground passes under it, so feet do not slide, and
# somebody who pushes against something without getting along does not march on the
# spot. The movements themselves are the person's own (PersonManner): two of a role are
# told apart by how they walk, one of them is known again by it.
#
# The head turns by a LookAtModifier3D on top of whatever is played.
# =============================================================================
extends Node
class_name NPCAnimationComponent

const OWN: StringName = &"own/%s"
const BACKWARDS: StringName = &"all/walk_back"
const DRIVES: StringName = &"all/drive"
## Over on their back, from where the feet go: that is how one gets up again.
const FALLS: StringName = &"all/die_4"
const FALLS_FROM: float = 0.42
const GETS_UP: StringName = &"all/get_up"
const ON_GUARD: StringName = &"all/fight_idle"
## Which, and how fast, so that it lands when Brawl says it does.
const BLOWS: Array[Array] = [[&"all/punch_cross", 0.8], [&"all/punch_jab", 0.85], [&"all/punch_hook", 0.6]]
## Down on the ground with nobody near them. Some only get as far as their heels.
const LIES_LOW: Array[StringName] = [&"all/sleep", &"all/crouch_idle", &"all/sit_ground_cry"]
const REELS: StringName = &"all/hit_chest"
## A fright goes through the whole body. And the hand goes up to the Votive at the temple, and is there after so long.
const STARTS: StringName = &"all/dodge_back"
const STARTS_FOR: float = 0.42
const TO_THE_TEMPLE: StringName = &"all/confused"
const AT_THE_TEMPLE: float = 0.5
const SITS_DOWN: StringName = &"own/sit_down"
const STANDS_UP: StringName = &"own/stand_up"
const TURNS_LEFT: StringName = &"own/turn_left_90"
const TURNS_RIGHT: StringName = &"own/turn_right_90"
## Faster ways to get along than one's own walk, the slowest first.
const HURRIES: Array[StringName] = [&"own/walk_hurried", &"own/run_slow", &"own/run_neutral", &"own/run_fast"]

## Slower than that is standing, metres a second.
const STANDING: float = 0.15
## A walk may be played so much faster than it was made for. Beyond it one hurries.
const HASTE: float = 1.35
const LEAST_PACE: float = 0.55
const MOST_PACE: float = 1.7
## Radians a second a body turns on the spot before its feet have to move, and what the
## turning movements do.
const STEPS_ROUND: float = 0.7
const TURNS: float = 0.7
## Seconds one movement takes to become the next, and one way to stand another.
const CHANGE: float = 0.25
const DRIFT: float = 0.6
## Nobody stands the same way longer than this, seconds, the first and the last of it.
const RESTLESS: Vector2 = Vector2(14.0, 34.0)

const HEAD_BONE_NAME: StringName = &"Head"
## Distance the look-at marker sits at when looking straight ahead, metres.
const HEAD_LOOK_DISTANCE: float = 5.0
## How fast the look-at marker chases its target point.
const HEAD_LOOK_SMOOTH: float = 8.0

@export_group("Head Look Limits")
@export var head_look_primary_limit_deg: float = 70.0
@export var head_look_secondary_limit_deg: float = 45.0
@export var head_look_duration: float = 0.25
## Fade rate of the modifier's influence, per second.
@export var head_look_fade_speed: float = 4.0

var _rig: PersonRig
var _player: AnimationPlayer
var _manner := PersonManner.new()
var _who: int = 0
var _posture: PersonManner.Posture = PersonManner.Posture.STAND
## What is being played, or empty after somebody else got this body.
var _clip: StringName = &""
## Falling, lying, getting up: until it is over nothing else is asked for.
var _is_down: bool = false
var _is_fighting: bool = false
var _is_low: bool = false
## Seconds a blow or a hit still has the body for itself.
var _busy: float = 0.0
var _blows: int = 0
## Seconds until one stands differently, and how often one has.
var _restless: float = 0.0
var _changes: int = 0

var _head_lookat: LookAtModifier3D
var _head_look_node: Node3D
var _head_look_influence: float = 0.0

@onready var _npc: NPCBase = get_parent()


func _ready() -> void:
	_rig = _npc.get_node(^"Rig")
	_player = _rig.animations
	_restless = randf_range(RESTLESS.x, RESTLESS.y)
	_setup_head_look()


## Whose movements these are.
func set_manner(manner: PersonManner, who: int) -> void:
	_manner = manner if manner != null else PersonManner.new()
	_who = who
	_clip = &""


## How one stands about. `since`: 0 to 1, how far into it they are.
func set_posture(posture: PersonManner.Posture, since: float = NAN) -> void:
	if posture == _posture and is_nan(since):
		return
	_posture = posture
	_changes = 0
	if not is_nan(since):
		_play(OWN % _manner.get_move(posture, _who), 0.0, since)


## Another person in this body: on their feet, and not in the middle of a fall.
func start_over() -> void:
	_is_down = false
	_is_fighting = false
	_is_low = false
	_busy = 0.0
	_clip = &""
	_head_look_influence = 0.0


## Off for a body nobody sees.
func set_active(is_active: bool) -> void:
	_player.active = is_active


## Whether the body moves it on by itself (advance()), as often as it moves at all, and not the engine in every frame.
func set_by_hand(is_by_hand: bool) -> void:
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if is_by_hand \
			else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func advance(delta: float) -> void:
	_player.advance(delta)


func update_animation_blend(delta: float) -> void:
	if _is_down:
		if _npc.is_knocked_down():
			return
		_is_down = false
	if _npc.is_seated():
		_sit()
		return
	_busy -= delta
	if _busy > 0.0:
		return
	var way := Vector3(_npc.velocity.x, 0.0, _npc.velocity.z)
	var speed := way.length()
	if speed < STANDING or _npc.get_move_speed_ratio() < 0.01:
		_stand(delta)
	elif _npc.get_facing_direction().dot(way) < -0.3 * speed:
		_play(BACKWARDS, CHANGE)
		_keep_pace(speed)
	else:
		_play(_get_gait(speed), CHANGE)
		_keep_pace(speed)


## One's own walk as long as it will do, then whichever is made for that speed.
func _get_gait(speed: float) -> StringName:
	var own := StringName(OWN % _manner.get_move(PersonManner.Posture.WALK, _who))
	if speed < _rig.get_pace(own) * HASTE:
		return own
	var run := StringName(OWN % _manner.get_move(PersonManner.Posture.RUN, _who))
	if absf(log(speed / _rig.get_pace(run))) < 0.25:
		return run
	var best := own
	for clip in HURRIES:
		if absf(log(speed / _rig.get_pace(clip))) < absf(log(speed / _rig.get_pace(best))):
			best = clip
	return best


## Feet that keep up with the ground.
func _keep_pace(speed: float) -> void:
	_player.speed_scale = clampf(speed / maxf(_rig.get_pace(_clip), 0.1), LEAST_PACE, MOST_PACE)


func _stand(delta: float) -> void:
	var turning := _npc.get_turning()
	if absf(turning) > STEPS_ROUND:
		_play(TURNS_LEFT if turning > 0.0 else TURNS_RIGHT, CHANGE)
		_player.speed_scale = clampf(absf(turning) / TURNS, 1.0, 2.4)
		return
	if _is_low:
		_play(LIES_LOW[posmod(hash(_who + 5), LIES_LOW.size())], 0.45)
		_player.speed_scale = 1.0
		return
	if _is_fighting:
		_play(ON_GUARD, 0.15)
		_player.speed_scale = 1.0
		return
	_restless -= delta
	if _restless < 0.0:
		_restless = randf_range(RESTLESS.x, RESTLESS.y)
		_changes += 1
	_play(OWN % _manner.get_move(_posture, _who + _changes * 13), DRIFT, _get_start())
	_player.speed_scale = 1.0


func _sit() -> void:
	var sitting := Sitting.of(_npc)
	if sitting.get_posture() == Sitting.Posture.AT_CONTROLS:
		_play(DRIVES, CHANGE)
		_player.speed_scale = 1.0
	elif sitting.is_on_the_way():
		var clip := STANDS_UP if sitting.is_getting_up() else SITS_DOWN
		_play(clip, CHANGE)
		_player.speed_scale = _player.get_animation(clip).length / Sitting.TIME
	else:
		_play(OWN % _manner.get_move(PersonManner.Posture.SIT, _who), DRIFT, _get_start())
		_player.speed_scale = 1.0


## Two who do the same do not do it in step.
func _get_start() -> float:
	return posmod(hash(_who + 3), 1000) / 1000.0


func _play(clip: StringName, change: float, from: float = 0.0) -> void:
	if clip == _clip and _player.is_playing():
		return
	## Nothing to change from: somebody else was in here.
	var is_new := _clip == &""
	_clip = clip
	_player.play(clip, 0.0 if is_new else change)
	_rig.hold(PersonProps.OF.get(clip, &""))
	if from > 0.0:
		_player.seek(from * _player.current_animation_length)


func set_low(is_low: bool) -> void:
	_is_low = is_low


func set_fighting(is_fighting: bool) -> void:
	_is_fighting = is_fighting


func play_blow() -> void:
	var blow := BLOWS[(_who + _blows) % BLOWS.size()]
	_blows += 1
	_start_over_with(blow[0], blow[1])
	_busy = 0.8


func play_flinch() -> void:
	_start_over_with(REELS, 0.9)
	_busy = 0.28


func play_start() -> void:
	_start_over_with(STARTS, 1.0)
	_busy = STARTS_FOR


func play_hand_to_temple(seconds: float) -> void:
	_start_over_with(TO_THE_TEMPLE, AT_THE_TEMPLE / maxf(seconds, 0.1))
	_busy = seconds


func _start_over_with(clip: StringName, pace: float) -> void:
	_clip = clip
	_player.play(clip, 0.08)
	_player.seek(0.0)
	_player.speed_scale = pace
	_rig.hold(&"")


## Called by NPCBase.take_hit().
func play_knockdown() -> void:
	_busy = 0.0
	_is_down = true
	_play(FALLS, 0.12, FALLS_FROM)
	_player.speed_scale = _player.get_animation(FALLS).length * (1.0 - FALLS_FROM) / _npc.knockdown_fall_time


## The last of the fall is how one lies: it ends and stays.
func play_lying() -> void:
	_is_down = true
	if _clip != FALLS:
		_play(FALLS, 0.2)
		_player.seek(_player.current_animation_length)


func play_getup() -> void:
	_play(GETS_UP, 0.3)
	_player.speed_scale = _player.get_animation(GETS_UP).length / _npc.knockdown_getup_time


## Aims the LookAtModifier3D at NPCBase's current look target, or eases back to a
## straight-ahead neutral point when there is none. Influence is what fades, not the
## target: that takes the same time however far to the side one was looking.
func update_head_look(delta: float) -> void:
	var want := _npc.has_look_target() and not _is_down
	var target_pos: Vector3
	if want:
		target_pos = _npc.get_look_target_point()
	else:
		target_pos = _get_straight_ahead()
	if want and _head_look_influence <= 0.001:
		## First frame it turns on — no windup from wherever the marker was left.
		_head_look_node.global_position = target_pos
	else:
		_head_look_node.global_position = _head_look_node.global_position.lerp(
				target_pos, delta * HEAD_LOOK_SMOOTH)
	_head_look_influence = move_toward(
			_head_look_influence, 1.0 if want else 0.0, delta * head_look_fade_speed)
	_head_lookat.influence = _head_look_influence
	_head_lookat.active = _head_look_influence > 0.001


func _get_straight_ahead() -> Vector3:
	return _npc.global_position + _npc.get_facing_direction() * HEAD_LOOK_DISTANCE \
			+ Vector3.UP * _npc.get_eye_height()


func _setup_head_look() -> void:
	_head_lookat = _rig.look_at_modifier
	_head_look_node = Node3D.new()
	_head_look_node.name = "HeadLookTarget"
	add_child(_head_look_node)
	_head_look_node.global_position = _get_straight_ahead()
	_head_lookat.bone_name = HEAD_BONE_NAME
	_head_lookat.use_angle_limitation = true
	## Limits and duration must be set explicitly: use_angle_limitation alone clamps to 0,
	## and with no duration leaving the limit snaps the axis instead of easing it.
	_head_lookat.primary_limit_angle = head_look_primary_limit_deg
	_head_lookat.secondary_limit_angle = head_look_secondary_limit_deg
	_head_lookat.duration = head_look_duration
	_head_lookat.target_node = _head_lookat.get_path_to(_head_look_node)
	_head_lookat.active = false
	_head_lookat.influence = 0.0

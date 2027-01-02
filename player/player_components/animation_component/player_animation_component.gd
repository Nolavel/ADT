# =============================================================================
# player_animation_component.gd — PlayerAnimationComponent.
#
# Everything animation-side of the player. Reads the player ONLY through _player
# (get_parent()) and never writes into it; the way out is getters, which player.gd
# re-exports for outside callers.
#
# No _process of its own: update_sprint_blend(), update_animation_blend() and
# update_head_look() are called explicitly by player.gd._physics_process(), in an order
# that matters (sprint blend before the stamina check; the others after _update_speed()
# has settled this frame's real speed).
#
# HOW IT IS BUILT, from the ground up:
#
#   gaits     one step after the other, from a walk to the fastest run. All of them are
#             stretched to one second a cycle and begin with the same foot, so that half
#             way between two of them is still a step and not a muddle. `cadence` then
#             plays them as fast as the ground passes: feet do not slide.
#   StridePose turns the legs the way one goes, see there. No clip runs sideways.
#   carry     what the arms do with a long gun, over whatever the legs do: down in a run,
#             half way up otherwise, on the line to the target when one aims or fires.
#   gestures  draw, stow, shoot, reload, take: with the upper body alone when it is
#             enough, see GESTURES.
#   state     on the feet, on a seat, dead.
#
# Clips are those of PersonRig: own/ and all/.
# =============================================================================
extends Node
class_name PlayerAnimationComponent

## What the hands can be asked to do, one at a time.
enum Gesture {
	DRAW_CHEST, DRAW_THIGH, DRAW_SHOULDER, STOW, STOW_SHOULDER, SHOOT, RELOAD, TAKE_GROUND, TAKE_BODY, REEL, BITE,
}

## Which movement, from which part of it to which, how many seconds that takes, and
## whether the legs have to do with it. The seconds are the game's and not the clip's:
## player.gd gives movement back when a gesture is over.
const GESTURES: Dictionary[Gesture, Array] = {
	Gesture.DRAW_CHEST: [&"all/pick_up_table", 0.25, 0.85, 0.33, false],
	Gesture.DRAW_THIGH: [&"all/pick_up_table", 0.1, 0.9, 0.83, false],
	Gesture.DRAW_SHOULDER: [&"all/draw", 0.05, 0.8, 0.88, false],
	Gesture.STOW: [&"all/stow", 0.1, 0.9, 0.92, false],
	Gesture.STOW_SHOULDER: [&"all/stow_shoulder", 0.2, 0.95, 1.04, false],
	Gesture.SHOOT: [&"all/rifle_fire", 0.0, 1.0, 1.17, false],
	Gesture.RELOAD: [&"all/rifle_reload", 0.0, 1.0, 1.88, false],
	Gesture.TAKE_GROUND: [&"all/pick_up", 0.05, 0.72, 0.95, true],
	Gesture.TAKE_BODY: [&"all/interact", 0.15, 0.85, 1.0, false],
	Gesture.REEL: [&"all/hit_chest", 0.0, 1.0, 0.4, false],
	Gesture.BITE: [&"own/drink", 0.1, 0.9, 2.4, false],
}
## One after the other, as the blows go.
const PUNCHES: Array[Array] = [[&"all/punch_cross", 0.12, 0.8, 0.71], [&"all/punch_jab", 0.1, 0.8, 0.71]]

## From the slowest to the fastest.
const GAITS: Array[StringName] = [
	&"own/walk_neutral", &"own/walk_hurried", &"own/run_neutral", &"own/run_fast", &"all/run_low",
]
const IDLES: Array[StringName] = [&"own/idle_2", &"own/idle_1", &"own/idle_look_1", &"own/idle_6", &"own/idle_5"]
const FIGHTS: StringName = &"all/fight_idle"
const CARRIES: StringName = &"all/rifle_idle"
const AIMS: StringName = &"all/rifle_fire"
## The barrel in the latter looks so far to the left of ahead and so far down, radians.
const LOOKS_ASIDE: float = 0.25
const LOOKS_DOWN: float = 0.16
## Slowed down to this, it is somebody aiming who breathes.
const BREATH: float = 0.15
## Between carried and aimed when neither is meant, and from which speed on it hangs.
const HALF_UP: float = 0.6
const RUNS_FROM: float = 6.5
## Seconds it stays up after a shot, and how fast it goes up and down, per second.
const STAYS_UP: float = 1.6
const GOES_UP: float = 9.0
const GOES_DOWN: float = 2.5
## Nobody bends farther back, forward or aside than this to aim, radians.
const STEEPEST: float = 0.95
const ASIDE_AT_MOST: float = 0.6
const AIM_SMOOTH: float = 14.0
const FALLS: StringName = &"all/jump_air"
const DIES: StringName = &"all/die_1"
const FLIES: StringName = &"all/ledge_hang"
const LANDS: StringName = &"all/jump_land"
const ROLLS: StringName = &"all/roll"
const SCRAMBLES_UP: StringName = &"all/get_up"
const SITS_DOWN: StringName = &"own/sit_down"
const STANDS_UP: StringName = &"own/stand_up"

const UPPER_BODY: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Shoulder", "Arm", "Hand",
	"Thumb", "Index", "Middle", "Ring", "Little"]

## Slower than that is standing, metres a second, and all of a step from that on.
const IDLE_ENTER_SPEED: float = 0.15
const FULL_STEP: float = 1.1
## Turned farther from the way one goes than this one runs backwards, radians: later when
## one has been running forward and sooner when one already runs back.
const BACK_FROM: float = 1.9
const FORWARD_FROM: float = 1.4
## Hips do not turn farther than this under a chest.
const MOST_TURN: float = 1.5
const TURN_SMOOTH: float = 12.0
## Radians a second one turns on the spot before the feet have to move.
const STEPS_ROUND: float = 1.2

const HEAD_BONE_NAME: StringName = &"Head"
## How fast the look-at marker chases its target point.
const HEAD_LOOK_SMOOTH: float = 8.0
const HEAD_LOOK_DISTANCE: float = 5.0
## Fade rate of the modifier's influence, per second.
const HEAD_LOOK_FADE_SPEED: float = 4.0

@export_group("Stance")
## Crossfade between standing at ease and standing ready.
@export var stance_transition_time: float = 0.25

@export_group("Weapon")
## Crossfade into and out of carrying a long gun.
@export var weapon_transition_time: float = 0.3

@export_group("Head Look Limits")
@export var head_look_primary_limit_deg: float = 70.0
@export var head_look_secondary_limit_deg: float = 45.0
@export var head_look_duration: float = 0.25

@export_group("Death")
@export var death_transition_time: float = 0.2

## Sprint progress 0..1 for the cursor UI — smoothed separately from the
## real speed so the icon doesn't jitter in step with stamina.
var sprint_blend: float = 0.0
var sprint_blend_speed: float = 4.0

var _rig: PersonRig
var _anim_tree: AnimationTree
var _stride: StridePose

## Metres of ground a cycle of each gait covers, by GAITS.
var _strides := PackedFloat32Array()
var _paces := PackedFloat32Array()
var _is_backwards: bool = false
var _yaw: float = 0.0

## 0 at ease, 1 ready. Target set by _on_stance_changed().
var _stance: float = 0.0
var _stance_target: float = 0.0
var _carry: float = 0.0
var _carry_target: float = 0.0
## 0 the gun hangs, 1 it is aimed.
var _raised: float = 0.0
var _since_shot: float = INF
## Where the hips face in what the arms do now, by clip.
var _hips_of: Dictionary[StringName, float] = {}
var _moving: float = 0.0
var _airborne: float = 0.0
var _blows: int = 0

## The clips behind the gestures: rewritten before every request, one pair of hands does
## one thing at a time.
var _gesture_clips: Dictionary[StringName, AnimationNodeAnimation] = {}
var _idle_clips: Array[AnimationNodeAnimation] = []
## How fast the timed ones go. A tree knows it only once it is made.
var _clocks: Dictionary[StringName, float] = {}
var _idle: int = 0
var _idle_blend: float = 0.0
var _restless: float = 20.0
var _state: StringName = &""

## What the body does while something else has hold of it, or nothing.
var _carried_as: StringName = &""

## Latches true the moment play_death() fires. Only a load takes it back (revive()).
var _is_dead: bool = false

var _head_lookat: LookAtModifier3D
var _head_look_node: Node3D
## Fading happens through influence, not by dragging the target back to neutral: that
## takes the same time however far the character had been looking.
var _head_look_influence: float = 0.0

## World-space look point, set from outside via set_head_look_point().
var _look_point: Vector3 = Vector3.ZERO
var _look_point_valid: bool = false

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	_rig = _player.get_node(^"Rig")
	_stride = StridePose.on(_rig)
	_setup_animation_tree()
	_setup_head_look()
	_yaw = _player.rotation.y
	PlayerState.stance_changed.connect(_on_stance_changed)


## Goes by the REAL speed, already smoothed in player.gd._update_speed(), so what one
## sees can never outrun the character.
func update_animation_blend(delta: float) -> void:
	_update_state()
	_update_steps(delta)
	_stance = move_toward(_stance, _stance_target, delta / maxf(stance_transition_time, 0.001))
	_anim_tree.set(&"parameters/stance/blend_amount", smoothstep(0.0, 1.0, _stance))
	_carry = move_toward(_carry, _carry_target, delta / maxf(weapon_transition_time, 0.001))
	_anim_tree.set(&"parameters/carry/blend_amount", smoothstep(0.0, 1.0, _carry))
	_update_hold(delta)
	var is_up := not _player.is_on_floor() and _state == &"on_feet"
	_airborne = move_toward(_airborne, 1.0 if is_up else 0.0, delta * (3.5 if is_up else 7.0))
	_anim_tree.set(&"parameters/air/blend_amount", smoothstep(0.3, 1.0, _airborne))
	_restless -= delta
	if _restless < 0.0:
		_stand_differently()
	_idle_blend = move_toward(_idle_blend, _idle % 2, delta / 0.8)
	_anim_tree.set(&"parameters/idles/blend_amount", smoothstep(0.0, 1.0, _idle_blend))


func _update_steps(delta: float) -> void:
	var over_ground := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed := over_ground.length()
	var turning := angle_difference(_yaw, _player.rotation.y) / delta
	_yaw = _player.rotation.y
	var steps := clampf(inverse_lerp(IDLE_ENTER_SPEED, FULL_STEP, speed), 0.0, 1.0)
	## Whoever turns on the spot takes small steps.
	var steps_round := clampf((absf(turning) - STEPS_ROUND) * 0.4, 0.0, 0.45) if steps < 0.5 else 0.0
	_moving = lerpf(_moving, maxf(steps, steps_round), Smoothing.damp_factor(10.0, delta))
	_anim_tree.set(&"parameters/moves/blend_amount", _moving)
	_anim_tree.set(&"parameters/gaits/blend_position", speed)
	var direction := 0.0
	if speed > IDLE_ENTER_SPEED:
		var way: Vector2 = _player.get_movement_vector_relative_to_facing()
		direction = atan2(way.x, way.y)
		_is_backwards = absf(direction) > (FORWARD_FROM if _is_backwards else BACK_FROM)
		if _is_backwards:
			direction = wrapf(direction + PI, -PI, PI)
	else:
		_is_backwards = false
	_stride.turn = lerpf(_stride.turn, clampf(direction, -MOST_TURN, MOST_TURN), Smoothing.damp_factor(TURN_SMOOTH, delta))
	var cadence := maxf(speed / _get_stride(speed), 0.9 if steps_round > 0.0 else 0.0)
	_anim_tree.set(&"parameters/cadence/scale", -cadence if _is_backwards else cadence)


## The gun, over legs that know nothing of it.
func _update_hold(delta: float) -> void:
	_since_shot += delta
	var up := HALF_UP
	if PlayerState.is_aiming or _since_shot < STAYS_UP:
		up = 1.0
	elif _player.speed > RUNS_FROM:
		up = 0.0
	_raised = move_toward(_raised, up, delta * (GOES_UP if up > _raised else GOES_DOWN))
	_anim_tree.set(&"parameters/raise/blend_amount", _raised)
	var from := _get_hips(CARRIES)
	var higher := 0.0
	if _raised > 0.0 and _carry_target > 0.0:
		var line: Vector3 = _player.get_shot_line()
		var aside := angle_difference(_player.rotation.y, atan2(line.x, line.z))
		aside = clampf(aside, -ASIDE_AT_MOST, ASIDE_AT_MOST) - LOOKS_ASIDE
		from = lerp_angle(from, _get_hips(AIMS) + aside, _raised)
		higher = (clampf(asin(line.y), -STEEPEST, STEEPEST) + LOOKS_DOWN) * _raised
	if bool(_anim_tree.get(&"parameters/gesture/active")) and _since_shot > STAYS_UP:
		from = _get_hips(_gesture_clips[&"gesture"].animation)
		higher = 0.0
	var part := Smoothing.damp_factor(AIM_SMOOTH, delta)
	_stride.holds = _carry
	_stride.holds_from = lerp_angle(_stride.holds_from, from, part)
	_stride.holds_up = lerpf(_stride.holds_up, higher, part)


## Radians to the left of ahead, at the beginning of a clip.
func _get_hips(clip: StringName) -> float:
	if not _hips_of.has(clip):
		var move := _rig.animations.get_animation(clip)
		var hips := Basis(move.rotation_track_interpolate(
				move.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_ROTATION_3D), 0.0))
		_hips_of[clip] = atan2(hips.z.x, hips.z.z)
	return _hips_of[clip]


## Between two gaits a step is as long as something between their steps.
func _get_stride(speed: float) -> float:
	for i in range(1, _paces.size()):
		if speed < _paces[i]:
			return lerpf(_strides[i - 1], _strides[i], clampf(inverse_lerp(_paces[i - 1], _paces[i], speed), 0.0, 1.0))
	return _strides[-1]


func _stand_differently() -> void:
	_restless = randf_range(14.0, 30.0)
	_idle += 1
	_idle_clips[_idle % 2].animation = IDLES[_idle % IDLES.size()]


func _update_state() -> void:
	var state := &"on_feet"
	if _is_dead:
		state = &"dead"
	elif _carried_as != &"":
		state = _carried_as
	else:
		var sitting := Sitting.of(_player)
		if sitting.is_on_the_way():
			state = &"getting_up" if sitting.is_getting_up() else &"sitting_down"
		elif sitting.is_sitting():
			state = &"at_controls" if sitting.get_posture() == Sitting.Posture.AT_CONTROLS else &"seated"
	if state != _state:
		_state = state
		_anim_tree.set(&"parameters/state/transition_request", String(state))


func update_sprint_blend(delta: float) -> void:
	var target_blend: float = 1.0 if _player.is_running_mode else 0.0
	sprint_blend = lerp(sprint_blend, target_blend, sprint_blend_speed * delta)


## While standing the head follows the camera direction. While moving the clips drive it.
func update_head_look(delta: float) -> void:
	var want: bool = false
	var target_pos: Vector3 = Vector3.ZERO
	if PlayerState.mode == PlayerState.Mode.ON_FOOT and not _is_dead:
		if _player.speed < IDLE_ENTER_SPEED:
			## +PI is required. The camera looks down −Z, while this
			## project's visual "forward" is +Z (see get_facing_direction's
			## comment in player.gd). Without +PI the head looks INTO the
			## lens instead of where the player is looking.
			var cam_angle: float = _player.get_camera_yaw() + PI
			var cam_dir := Vector3(sin(cam_angle), 0.0, cos(cam_angle))
			target_pos = (
				_player.global_position + cam_dir * HEAD_LOOK_DISTANCE
				+ Vector3.UP * _player.get_eye_height()
			)
			want = true
		elif _look_point_valid:
			## The point comes in at floor level — raise it to chest height,
			## or the character stares at its own feet.
			target_pos = _look_point + Vector3.UP * _player.get_chest_height()
			want = true
	if not want:
		target_pos = _get_straight_ahead()
	if want and _head_look_influence <= 0.001:
		## First frame it turns on — no windup from wherever the marker was left.
		_head_look_node.global_position = target_pos
	else:
		_head_look_node.global_position = _head_look_node.global_position.lerp(
			target_pos, delta * HEAD_LOOK_SMOOTH
		)
	_head_look_influence = move_toward(
		_head_look_influence, 1.0 if want else 0.0, delta * HEAD_LOOK_FADE_SPEED
	)
	_head_lookat.influence = _head_look_influence
	_head_lookat.active = _head_look_influence > 0.001


## Re-firing while already active restarts it from the top; player.gd gates that.
func play_punch() -> void:
	var blow := PUNCHES[_blows % PUNCHES.size()]
	_blows += 1
	_set_clip(&"punch", blow[0], blow[1], blow[2], blow[3])
	_anim_tree.set(&"parameters/punch/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Polled by player.gd to know when a punch swing has finished.
func is_punch_active() -> bool:
	return bool(_anim_tree.get(&"parameters/punch/active"))


## A second one cuts the first short: they are the same hands.
func play_gesture(gesture: Gesture) -> void:
	var what := GESTURES[gesture]
	_since_shot = 0.0 if gesture == Gesture.SHOOT else INF
	var layer: StringName = &"gesture_whole" if what[4] else &"gesture"
	_set_clip(layer, what[0], what[1], what[2], what[3])
	_anim_tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func is_gesture_active() -> bool:
	return bool(_anim_tree.get(&"parameters/gesture/active")) or bool(_anim_tree.get(&"parameters/gesture_whole/active"))


## Called from player.gd on the equipment's own drawn_changed, so what the arms do goes by
## what is in the hands.
func set_weapon_locomotion(carrying: bool) -> void:
	_carry_target = 1.0 if carrying else 0.0


## Something has hold of the player and says how: "flying", "landing", "tumbling",
## "scrambling_up". Nothing gives the body back to its own feet.
func carry_as(state: StringName) -> void:
	_carried_as = state
	_update_state()


## The last frame of the fall holds. Idempotent.
func play_death() -> void:
	_is_dead = true
	_update_state()


func revive() -> void:
	_is_dead = false
	_update_state()


func is_dead() -> bool:
	return _is_dead


func get_sprint_blend() -> float:
	return sprint_blend


## How far the body is leaning, -1 fully left to +1 fully right. Pushed in
## by OnFootCameraComponent every frame — the camera owns the input, the
## rate and the spring back, this only applies the pose.
func set_lean(amount: float) -> void:
	_stride.lean = clampf(amount, -1.0, 1.0)


func set_head_look_point(world_pos: Vector3) -> void:
	_look_point = world_pos
	_look_point_valid = true


func clear_head_look_point() -> void:
	_look_point_valid = false


## Head yaw relative to the body, in degrees, from the direction to the look-at target and
## not from the clamped bone: precise enough for "should the body turn now". 0 while head
## look is inactive.
func get_head_yaw_relative_deg() -> float:
	if _head_look_influence <= 0.001:
		return 0.0
	var to_target: Vector3 = _head_look_node.global_position - _player.global_position
	to_target.y = 0.0
	if to_target.length() < 0.001:
		return 0.0
	return rad_to_deg(angle_difference(_player.rotation.y, atan2(to_target.x, to_target.z)))


func _on_stance_changed(_old_stance: PlayerState.Stance, new_stance: PlayerState.Stance) -> void:
	_stance_target = 1.0 if new_stance == PlayerState.Stance.COMBAT else 0.0


func _get_straight_ahead() -> Vector3:
	return _player.global_position + _player.get_facing_direction() * HEAD_LOOK_DISTANCE \
			+ Vector3.UP * _player.get_eye_height()


# -- The tree -------------------------------------------------------------

## Assembled in code, no hand-authored .tres: easy to rebuild when clips change.
func _setup_animation_tree() -> void:
	var tree := AnimationNodeBlendTree.new()
	for i in 2:
		_idle_clips.append(_add_clip(tree, "idle_%d" % i, IDLES[i]))
	_add_blend(tree, "idles", "idle_0", "idle_1")
	_add_clip(tree, "fights", FIGHTS)
	_add_blend(tree, "stance", "idles", "fights")

	tree.add_node(&"gaits", _make_gaits())
	tree.add_node(&"cadence", AnimationNodeTimeScale.new())
	tree.connect_node(&"cadence", 0, &"gaits")
	_add_blend(tree, "moves", "stance", "cadence")
	_add_clip(tree, "falls", FALLS)
	_add_blend(tree, "air", "moves", "falls")
	_add_clip(tree, "carries", CARRIES)
	_add_clip(tree, "aims", AIMS)
	tree.add_node(&"breath", AnimationNodeTimeScale.new())
	tree.connect_node(&"breath", 0, &"aims")
	_add_blend(tree, "raise", "carries", "breath")
	_filter(_add_blend(tree, "carry", "air", "raise"))

	_add_one_shot(tree, &"gesture", "carry", true)
	_add_one_shot(tree, &"gesture_whole", "gesture", false)
	## Upper-body filtered so bare-handed punches layer cleanly over walking
	## and strafing legs (StridePose keeps the torso aimed at the threat).
	_add_one_shot(tree, &"punch", "gesture_whole", true)

	_add_timed(tree, "sits_down", SITS_DOWN, Sitting.TIME)
	_add_timed(tree, "stands_up", STANDS_UP, Sitting.TIME)
	_add_clip(tree, "sits", &"own/sit_1")
	_add_clip(tree, "drives", &"all/drive")
	_add_clip(tree, "dies", DIES)
	_add_clip(tree, "flies", FLIES)
	_add_timed(tree, "lands", LANDS, 0.6)
	_add_timed(tree, "rolls", ROLLS, TubeFlight.ROLLS)
	_add_timed(tree, "scrambles", SCRAMBLES_UP, TubeFlight.GETS_UP)
	## Inputs are set via input_count/set_input_name, NOT add_input(): that one does
	## nothing useful on a transition, and an unconnected one is a T-pose and no error.
	var state := AnimationNodeTransition.new()
	state.xfade_time = 0.3
	var inputs: Array[Array] = [
		["on_feet", "punch"], ["sitting_down", "sits_down_clock"], ["seated", "sits"], ["at_controls", "drives"],
		["getting_up", "stands_up_clock"], ["dead", "dies"], ["flying", "flies"], ["landing", "lands_clock"],
		["tumbling", "rolls_clock"], ["scrambling_up", "scrambles_clock"],
	]
	state.input_count = inputs.size()
	tree.add_node(&"state", state)
	for i in inputs.size():
		state.set_input_name(i, inputs[i][0])
		state.set_input_reset(i, inputs[i][0] not in ["on_feet", "seated", "at_controls", "flying"])
		tree.connect_node(&"state", i, inputs[i][1])
	tree.connect_node(&"output", 0, &"state")

	_anim_tree = AnimationTree.new()
	_anim_tree.tree_root = tree
	_anim_tree.anim_player = _rig.animations.get_path()
	_anim_tree.root_motion_track = _rig.animations.root_motion_track
	add_child(_anim_tree)
	_anim_tree.active = true
	_stance = 1.0 if PlayerState.stance == PlayerState.Stance.COMBAT else 0.0
	_stance_target = _stance
	_state = &"on_feet"
	_anim_tree.set(&"parameters/breath/scale", BREATH)
	for clock: StringName in _clocks:
		_anim_tree.set("parameters/%s/scale" % clock, _clocks[clock])
	## A transition holds no input at all until it is asked for one.
	_anim_tree.set(&"parameters/state/transition_request", String(_state))


func _make_gaits() -> AnimationNodeBlendSpace1D:
	var gaits := AnimationNodeBlendSpace1D.new()
	gaits.min_space = 0.0
	## Those one does not see go on as well, or they would be out of step when one does.
	gaits.sync = true
	for clip in GAITS:
		var move := _rig.animations.get_animation(clip)
		var pace := _rig.get_pace(clip)
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		node.use_custom_timeline = true
		node.timeline_length = 1.0
		node.stretch_time_scale = true
		node.start_offset = _get_first_step(move)
		node.loop_mode = Animation.LOOP_LINEAR
		_paces.append(pace)
		_strides.append(pace * move.length)
		gaits.max_space = maxf(gaits.max_space, pace)
		gaits.add_blend_point(node, pace, -1, StringName(clip.get_file()))
	return gaits


## When in the cycle the left leg is farthest ahead, seconds.
func _get_first_step(move: Animation) -> float:
	const SAMPLES: int = 48
	var track := move.find_track(^"%GeneralSkeleton:LeftUpperLeg", Animation.TYPE_ROTATION_3D)
	var best := 0.0
	var farthest := -INF
	for i in SAMPLES:
		var now := move.length * i / SAMPLES
		var ahead := (Basis(move.rotation_track_interpolate(track, now)) * Vector3.UP).z
		if ahead > farthest:
			farthest = ahead
			best = now
	return best


func _add_clip(tree: AnimationNodeBlendTree, title: String, clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	tree.add_node(title, node)
	return node


## Played in so many seconds, however long it is.
func _add_timed(tree: AnimationNodeBlendTree, title: String, clip: StringName, seconds: float) -> void:
	_add_clip(tree, title, clip)
	tree.add_node(title + "_clock", AnimationNodeTimeScale.new())
	tree.connect_node(title + "_clock", 0, title)
	_clocks[title + "_clock"] = _rig.animations.get_animation(clip).length / seconds


func _add_blend(tree: AnimationNodeBlendTree, title: String, from: String, to: String) -> AnimationNodeBlend2:
	var blend := AnimationNodeBlend2.new()
	tree.add_node(title, blend)
	tree.connect_node(title, 0, from)
	tree.connect_node(title, 1, to)
	return blend


## A clip over everything below it, with a clock of its own so that it takes as long as it
## is told to.
func _add_one_shot(tree: AnimationNodeBlendTree, title: StringName, below: String, is_upper: bool) -> void:
	var clip := title + "_clip"
	var clock := title + "_clock"
	_gesture_clips[title] = _add_clip(tree, clip, FIGHTS)
	tree.add_node(clock, AnimationNodeTimeScale.new())
	tree.connect_node(clock, 0, clip)
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.08
	shot.fadeout_time = 0.15
	if is_upper:
		_filter(shot)
	tree.add_node(title, shot)
	tree.connect_node(title, 0, below)
	tree.connect_node(title, 1, clock)


func _set_clip(layer: StringName, clip: StringName, from: float, to: float, seconds: float) -> void:
	var length := _rig.animations.get_animation(clip).length
	var node := _gesture_clips[layer]
	node.animation = clip
	node.use_custom_timeline = true
	node.stretch_time_scale = false
	node.start_offset = from * length
	node.timeline_length = (to - from) * length
	node.loop_mode = Animation.LOOP_NONE
	_anim_tree.set("parameters/%s_clock/scale" % layer, (to - from) * length / seconds)


## Only from the belt up.
func _filter(node: AnimationNode) -> void:
	node.filter_enabled = true
	for bone in _rig.skeleton.get_bone_count():
		var title := _rig.skeleton.get_bone_name(bone)
		if UPPER_BODY.any(func(part: String) -> bool: return title.contains(part)):
			node.set_filter_path(NodePath("%GeneralSkeleton:" + title), true)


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
	## active, not enabled. SkeletonModifier3D has no enabled property.
	_head_lookat.active = false
	_head_lookat.influence = 0.0

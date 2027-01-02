# =============================================================================
# npc_base.gd — NPCBase, physical body and metrics shared by every NPC.
#
# Same separation as HoverBase (core/controllers/transport/base/hover_base.gd):
# the body integrates a movement intent, it never decides what that intent
# should be. set_move_intent() is the only way in; a controller node
# (npc/controllers/*, a child of this node) is the only thing that calls it.
# Of everything that makes up an NPC, the decision layer is the one part
# expected to change (hand-written state machine now, behaviour tree later)
# — body, movement and perception are meant to outlive that switch, so
# nothing here knows or cares which controller is driving it.
#
# Extends ActorBase (core/characters/actor_base.gd), the contract
# NPCControllerBase and PerceptionComponent actually type-check against —
# DroneBase (world/police_drone/drone_base.gd) extends the same base and
# reuses both. get_facing_direction() is inherited unmodified: NPCBase's
# root really does turn to face (_face_move_direction() below), which is
# exactly what ActorBase's default assumes.
#
# Metric and facing getters (get_eye_height/get_shoulder_height/
# get_facing_direction) share names with player.gd's own: the TPS camera's
# target/lock-on code already reads these through duck typing, so any node
# carrying them is usable wherever the player is, without the reader needing
# to know it's an NPC. get_facing_direction() exists because this project's
# rotation convention (atan2(dir.x, dir.z), +Z forward) isn't Godot's usual
# -Z-forward — see ActorBase's own comment on that getter.
#
# Perception exists now (npc_components/perception_component/), and this
# body can aim its head at a world point via set_look_target()/
# clear_look_target() — but it still never decides WHAT to look at. That
# decision lives in the controller (idle_npc_controller.gd today), same as
# movement intent.
#
# set_look_target()/clear_look_target() are state only — NPCAnimationComponent
# (npc_components/animation_component/) is what actually turns the head, read
# through has_look_target()/get_look_target_point() below. What the body looks
# like is PersonRig's (core/people/person_rig.gd).
#
# ActorBase owns the opt-in firearm contract; NPCBase supplies its shoulder
# landmark and maps take_hit() onto health plus knockdown. is_knocked_down()
# remains NPC-only because DroneBase has no fall/getup animation state: its own
# take_hit() uses the same HealthComponent but zero health enters a terminal
# kinematic crash instead. Punch target detection still filters to NPCBase.
#
# The knockdown sequence is three fixed-duration phases (FALLING/LYING/
# GETTING_UP, see KnockdownPhase and _update_knockdown()) plus a fourth,
# terminal DOWN phase entered only at zero health (see HealthComponent) and
# never left. The phases own the time and the movements are played to fit, never
# the other way round: whoever polls a clip for its end is at the mercy of the
# clip.
# =============================================================================
extends ActorBase
class_name NPCBase

## What a raised guard holds, in damage: a fist, not a shot. And how long one reels, seconds.
const GUARD_HOLDS: float = 30.0
## Less than that fells nobody at the first blow, only at a second one within so many milliseconds.
const FELLS: float = 20.0
const SOFTENED_FOR: int = 2500
const REELS: float = 0.28
## Of a blow taken on the guard so much goes through.
const GOES_THROUGH: float = 0.5

## Clearance above BodyMetrics' head-top landmark for ActorInfoLabel — an
## interface offset, not a body measurement, so it lives here rather than as
## another BodyMetrics ratio.
## After so many ticks in one place one just stands, and then looks what is underfoot only this often.
const STANDS_TICKS: int = 6
const LOOKS_DOWN_TICKS: int = 12
const ACTOR_INFO_LABEL_CLEARANCE: float = 0.25
## Additional clearance stacking DebugActionLabel above ActorInfoLabel's own
## position, not another independent offset from head-top — keeps the two
## labels from overlapping when DebugActionLabel is enabled. The action label
## can run to two lines (word + reason), so it gets the higher slot.
const DEBUG_ACTION_LABEL_CLEARANCE: float = 0.35

## Total height of this character. Per-instance data, not a constant: NPCs
## will vary. Landmark heights come from BodyMetrics ratios.
@export var body_height: float = 1.8
@export var walk_speed: float = 3.0
## Panic flee and patrol-dispatch run speed (m/s). Lets fleeing NPCs genuinely
## clear flee_far_distance (80 m) inside flee_duration (20 s) and trigger
## NPCAnimationComponent's RUN gait clips.
@export var run_speed: float = 5.4

@export_group("Turning")
## How fast this body turns to face its movement direction or a facing
## target, rad/s equivalent fed through Smoothing.damp_factor. A feel
## value, tuned by eye — exported for that reason, same as walk_speed.
@export var turn_smoothing: float = 10.0
## No faster than that, degrees a second: on the spot one has to move one's feet for it.
@export var turn_rate_standing: float = 150.0
@export var turn_rate_walking: float = 320.0

@export_group("Gravity")
## Same value and formula as player.gd's _apply_gravity(): one physical
## world, one gravity convention — not a second source to keep in sync.
@export var gravity: float = 20.0

@export_group("Knockdown")
## Seconds of falling, of lying there and of getting up. The movements are played as fast
## as that takes, see NPCAnimationComponent.
@export var knockdown_fall_time: float = 0.9
@export var knockdown_hold_time: float = 2.0
@export var knockdown_getup_time: float = 1.3

@export_group("Archetype")
## docs/npc_archetypes.md data — see NPCArchetypeData's own header for what
## each field drives. Unset (null) is valid: an NPC without one keeps its
## own body_height/walk_speed/PerceptionComponent defaults untouched, same
## as before this field existed.
@export var archetype: NPCArchetypeData = null

@export_group("Street routine")
## Optional ordered Marker3D children in the level. Only the idle controller reads them.
@export var idle_route: Node3D

@export_group("Patrol Pair")
## Stable actor id of this Patrolman's authored partner. Empty means ordinary
## solo behaviour. IdleNPCController validates the reciprocal HUMAN + ROBOT
## relationship before using it.
@export var patrol_partner_id: StringName = &""

@export_group("Debug")
## Shows a second floating Label3D, stacked above ActorInfoLabel, with a
## short word for what this NPC is doing right now (see
## _resolve_debug_action_text()'s own comment for the vocabulary) — the only
## way today to tell "the reaction didn't fire" apart from "it fired but has
## no visible effect yet". Off by default; while false the label stays hidden
## and nothing is recomputed.
@export var debug_show_action: bool = false

## Movement intent for this frame, written by whatever controller drives
## this NPC. direction is expected normalised and horizontal (Y ignored);
## speed_ratio is 0..1, a fraction of walk_speed.
var _stood_at: Vector3 = Vector3.INF
var _stood_for: int = 0
var _stride: int = 1
var _move_direction: Vector3 = Vector3.ZERO
var _move_speed_ratio: float = 0.0
## True while movement direction should also drive body rotation — the
## default, and every caller before the two-phase flee backpedal (NPC_
## REACTIONS.md §4) left it there. False is the backpedal case:
## set_move_intent()'s direction still has to move the body backward, but
## rotation must keep tracking a facing target (the player) instead — see
## set_move_intent()'s own comment and _face_move_direction() below, whose
## header already anticipated this exact override before anything used it.
var _move_faces_direction: bool = true

## FALLING plays the knockdown clip, LYING holds the looping idle clip,
## GETTING_UP plays the getup clip — see _update_knockdown() for the
## fixed-duration timing of each and the file header for why fixed
## durations, not animation-completion polling, is what fixed the pop.
## DOWN is terminal: entered only once HealthComponent reports zero health,
## holds the same looping lying clip as LYING, and never transitions out —
## see _update_knockdown().
enum KnockdownPhase { FALLING, LYING, GETTING_UP, DOWN }

## Knocked down by a hit — see take_hit()'s own comment. While true, this
## body ignores movement intent outright (_physics_process branches on it
## directly, not by refusing set_move_intent() calls) and the controller is
## expected to have stopped calling set_move_intent()/set_look_target() at
## all (see is_knocked_down()).
var _knocked_down: bool = false
## Which of the three phases is currently playing — see KnockdownPhase.
var _struck_by: NPCBase = null
var _has_guard: bool = false
var _reels: float = 0.0
var _knockdown_phase: KnockdownPhase = KnockdownPhase.FALLING
## Seconds spent in the CURRENT phase — reset to 0 on every phase change,
## compared against that phase's own exported duration.
var _knockdown_phase_timer: float = 0.0


## World point the body turns toward when it isn't moving — set by
## set_facing_target()/clear_facing_target(), read only by
## _face_move_direction(). Movement always overrides this; see that
## method's comment.
var _has_facing_target: bool = false
var _facing_target_point: Vector3 = Vector3.ZERO

## Whether the head currently has somewhere to look, and where — set by
## set_look_target()/clear_look_target(), read by NPCAnimationComponent
## through the getters below (has_look_target()/get_look_target_point()).
var _has_look_target: bool = false
var _look_target_point: Vector3 = Vector3.ZERO

## Cached permanent ActorInfoLabel text. Health changes and knockdown phase
## edges refresh it; no string is rebuilt in the physics loop.
var _actor_info_label_text: String = ""

## Cached text from the last DebugActionLabel refresh, so
## _update_debug_action_label() only touches .text (and only recomputes the
## billboard-visible string) on an actual state change instead of every
## physics frame — unlike the health label, which is cheap to re-stringify
## every frame regardless. See that method's own comment.
var _debug_action_label_text: String = ""

## The first child (if any) that answers get_debug_action_text() — resolved
## once in _ready() by capability (has_method()), not by name or class, so
## NPCBase still never needs to know which controller class drives it (see
## the file header). Null is a valid, silent outcome: an NPC whose
## controller doesn't implement this optional debug method just shows
## nothing beyond DOWN/IDLE — same "unset is a no-op" contract archetype
## uses.
var _debug_action_source: Node = null

## ComicEffectSystem, resolved lazily by group the same way IdleNPCController
## resolves IncidentRegistry — this body is a static scene instance and never
## receives a WorldContext, and Godot's bottom-up _ready() ordering means the
## system may not exist yet the first time we look. Null is a silent no-op:
## a floating word is decoration, never a precondition for taking a hit.
var _comic_effects: ComicEffectSystem = null

## Resolved once via @onready. Null (and silently skipped by
## _physics_process()) if the scene has no AnimationComponent — same
## defensive pattern the old $Head lookup used to have.
@onready var _animation: NPCAnimationComponent = get_node_or_null("AnimationComponent")

## Resolved once via @onready, same defensive pattern as _animation. Null if
## the scene has no HealthComponent — take_hit() still knocks the body down
## in that case, it just never applies damage or reaches the terminal DOWN
## phase, so knockdowns loop forever (the pre-HealthComponent behaviour).
@onready var _health: HealthComponent = get_node_or_null("HealthComponent")

## Resolved once via @onready, same defensive pattern as _animation/_health.
## Null is tolerated for stripped-down NPC scenes that omit the permanent
## ActorInfoLabel.
@onready var _actor_info_label: Label3D = get_node_or_null("ActorInfoLabel")

## Resolved once via @onready, same defensive pattern as _actor_info_label.
## Null (and debug_show_action silently has no effect) if the scene has no
## DebugActionLabel.
@onready var _debug_action_label: Label3D = get_node_or_null("DebugActionLabel")

## Resolved once via @onready, same defensive pattern as _animation/_health.
## Driven every physics frame below, same "dumb component, owner drives it"
## convention _animation already follows — see votive_projector.gd's own
## header. State changes (start_transmitting()/go_idle()/go_dark()) are the
## controller's call, not this body's; this only keeps its animation ticking.
@onready var _votive: VotiveProjector = ($Rig as PersonRig).votive
## What one sees of this body.
@onready var rig: PersonRig = $Rig
## Moves the body, up kerbs and steps included.
var _legs := StepClimber.new(self)
var _is_seated: bool = false
var _softened_until: int = 0
## Radians a second the body is turning, to the left.
var _turning: float = 0.0
## Which of all who have this role they are: by it goes what they wear and how they move.
var _who: int = -1
## walk_speed / run_speed as the scene has them, before any archetype.
var _own_walk_speed: float = 0.0
var _own_run_speed: float = 0.0
var _move_running: bool = false

## Coupons on them. -1 until somebody looks.
var _pocket: int = -1
## Somebody has been at their clothes, this time down (ClothesComponent).
var is_undressed: bool = false
## What they have on that was not theirs, or null.
var left_with: PersonClothes = null


func _ready() -> void:
	super._ready()
	_own_walk_speed = walk_speed
	_own_run_speed = run_speed
	add_to_group("lockable")
	add_to_group(Carriage.PASSENGERS)
	collision_mask = CollisionLayers.ON_FOOT
	## Godot stops a body dead when it walks into something within 15 degrees of
	## head-on. For a crowd that means standing nose to nose until one of them
	## has somewhere else to be; at zero they brush past each other.
	wall_min_slide_angle = 0.0
	if _health == null:
		push_warning("[NPCBase] HealthComponent not found - knockdowns will loop forever, no terminal DOWN phase")
	else:
		_health.health_changed.connect(_on_health_changed)
	if _actor_info_label:
		_actor_info_label.position.y = get_head_top_height() + ACTOR_INFO_LABEL_CLEARANCE
	if _debug_action_label:
		_debug_action_label.position.y = (
			get_head_top_height()
			+ ACTOR_INFO_LABEL_CLEARANCE
			+ DEBUG_ACTION_LABEL_CLEARANCE
		)
	for child in get_children():
		if child.has_method(&"get_debug_action_text"):
			_debug_action_source = child
			break
	_apply_archetype()
	if _votive:
		_votive.configure_available(has_votive())
	_update_actor_info_label()


## Show the observer readouts with the perception panel, independently of combat cues.
func set_inspection(enabled: bool) -> void:
	if _actor_info_label:
		_actor_info_label.visible = enabled
	debug_show_action = enabled


## This body is somebody else from now on: a pooled one, lent to the next person of
## the crowd. `who` is their number, see NPCArchetypeData.get_look().
func become(role: NPCArchetypeData, who: int, id: StringName, health: float, pocket: int = -1) -> void:
	_pocket = pocket
	is_undressed = false
	left_with = null
	archetype = role
	actor_id = id
	_who = who
	_apply_archetype()
	_struck_by = null
	_has_guard = false
	_reels = 0.0
	_knocked_down = false
	_knockdown_phase = KnockdownPhase.FALLING
	_knockdown_phase_timer = 0.0
	velocity = Vector3.ZERO
	if _animation:
		_animation.start_over()
	if _health:
		_health.reset()
		_health.apply_damage(_health.max_health - health)
	if _votive:
		if has_votive():
			_votive.go_idle()
		else:
			_votive.go_dark()
	_update_actor_info_label()


## Nobody is near enough to see: no walking, no looking, no animation, not in the way
## of anything. Signals still reach the controller.
func set_asleep(is_asleep_now: bool) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if is_asleep_now else Node.PROCESS_MODE_INHERIT
	visible = not is_asleep_now


func is_asleep() -> bool:
	return process_mode == Node.PROCESS_MODE_DISABLED


func has_unsearched_pocket() -> bool:
	return _pocket != 0


func get_pocket() -> int:
	return _pocket


func put_in_pocket(coupons: int) -> void:
	_pocket = maxi(_pocket, 0) + coupons


## What they carried, the first time. Above Doggerland nobody takes coupons, so nobody has any.
func empty_pocket() -> int:
	var found := _pocket
	if found < 0:
		var has_any := archetype != null and global_position.y < WorldSystems.STRATUM_DOGGERLAND_TOP
		found = randi_range(archetype.pocket.x, archetype.pocket.y) if has_any else 0
		found = roundi(found * Pattern.get_carried(get_tree()))
	_pocket = 0
	return found


func get_clothes() -> PersonClothes:
	if left_with != null:
		return left_with
	return PersonClothes.new(StringName(archetype.archetype_name), archetype.get_look(get_who(), nature), archetype.get_dye(get_who()))


## In somebody else's, with their own face.
func dress_in(clothes: PersonClothes) -> void:
	left_with = clothes
	rig.wear(PersonOutfit.make(clothes.look, archetype.get_look(get_who(), nature)), clothes.dye)
	rig.body.set_instance_shader_parameter(WoundsComponent.BLOOD, clothes.blood)


## Somebody kneels on them: they do not get up before that is over.
func hold_down(seconds: float) -> void:
	if _knocked_down and _knockdown_phase == KnockdownPhase.LYING:
		_knockdown_phase_timer = minf(_knockdown_phase_timer, knockdown_hold_time - seconds)


func get_health() -> float:
	return _health.current_health if _health else 100.0


## Down for good.
func is_dead() -> bool:
	return _knocked_down and _knockdown_phase == KnockdownPhase.DOWN


## How somebody like them stands when nothing else is the matter.
func get_own_posture() -> PersonManner.Posture:
	return archetype.postures[-1] as PersonManner.Posture if archetype else PersonManner.Posture.STAND


## How this body stands about. `since` is how far into the movement they are, 0 to 1, for
## somebody who has been doing it before they had this body.
func set_posture(posture: PersonManner.Posture, since: float = NAN) -> void:
	if _animation:
		_animation.set_posture(posture, since)


## Their number, for whatever is theirs and stays so.
func get_who() -> int:
	return _who if _who >= 0 else posmod(hash(actor_id), 100000)


## Called by Sitting: from now on it keeps the body where it is, or no longer.
func set_seated(is_seated: bool) -> void:
	_is_seated = is_seated
	velocity = Vector3.ZERO


func is_seated() -> bool:
	return _is_seated


## Whoever has stood in one place for a moment is still standing there: that needs no look at the world round
## them every tick. Not on board of anything, where the floor goes away with them.
func _just_stands() -> bool:
	if not velocity.is_zero_approx() or not is_on_floor() or not global_position.is_equal_approx(_stood_at) \
			or Carriage.carrying(self) != null:
		_stood_at = global_position
		_stood_for = 0
		return false
	_stood_for += 1
	return _stood_for > STANDS_TICKS and (_stood_for + get_instance_id()) % LOOKS_DOWN_TICKS != 0


## Far from the player nobody sees whether somebody takes one step or two halves of it: they move only in
## every so many ticks, that much farther.
func set_stride(ticks: int) -> void:
	if ticks == _stride:
		return
	_stride = ticks
	if _animation:
		_animation.set_by_hand(ticks > 1)


func _physics_process(delta: float) -> void:
	var stride := 1 if Carriage.carrying(self) != null else _stride
	if (Engine.get_physics_frames() + get_index()) % stride != 0:
		return
	delta *= stride
	_reels = maxf(_reels - delta, 0.0)
	if _knocked_down:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var base_speed: float = run_speed if _move_running else walk_speed
		velocity.x = _move_direction.x * base_speed * _move_speed_ratio
		velocity.z = _move_direction.z * base_speed * _move_speed_ratio
	if not is_on_floor():
		velocity.y -= gravity * delta
	if _is_seated:
		velocity = Vector3.ZERO
	elif not _just_stands():
		velocity *= stride
		_legs.move_and_slide()
		velocity /= stride
	if _knocked_down:
		_update_knockdown(delta)
	elif not _is_seated:
		var facing := rotation.y
		_face_move_direction(delta)
		_turning = angle_difference(facing, rotation.y) / delta
	if _animation:
		_animation.update_animation_blend(delta)
		_animation.update_head_look(delta)
		if _stride > 1:
			_animation.advance(delta)
	if _votive:
		_votive.update_projection(delta)
	if _debug_action_label:
		_debug_action_label.visible = debug_show_action
		if debug_show_action:
			_update_debug_action_label()


## Movement intent for this frame, written by whatever controller drives this
## NPC. The body integrates it; it never decides what the intent should be.
## direction is expected normalised and horizontal; speed_ratio is 0..1.
## face_direction defaults to true (the only behaviour before the two-phase
## flee backpedal existed) — pass false to keep moving in `direction` while
## letting a facing target (set_facing_target()) drive rotation instead, see
## _face_move_direction()'s own comment. Pass running=true to use run_speed
## (flee sprint / patrol dispatch) instead of walk_speed.
func set_move_intent(direction: Vector3, speed_ratio: float, face_direction: bool = true, running: bool = false) -> void:
	_move_direction = direction
	_move_speed_ratio = clampf(speed_ratio, 0.0, 1.0)
	_move_faces_direction = face_direction
	_move_running = running


## Read by NPCAnimationComponent to drive the idle<->walk blend — the same
## 0..1 fraction of walk_speed set_move_intent() was given.
func get_move_speed_ratio() -> float:
	return _move_speed_ratio


## NPCs remain valid firearm targets throughout their existing knockdown state,
## including the terminal DOWN phase. This preserves the previous selection
## behaviour while ActorBase's default keeps unrelated actor types out.
func can_receive_shot() -> bool:
	return true


## Shoulder is the existing firearm landmark used by selection, wall checks
## and shot visuals. Keeping it here prevents those three paths from drifting.
func get_shot_target_point() -> Vector3:
	return global_position + Vector3(0.0, get_shoulder_height(), 0.0)


## Knocked down by a hit and, if a HealthComponent is attached, damaged by
## damage points — applied even to a body that is already down, so finishing
## off someone on the ground works. Only the fall itself is ignored while
## already knocked down (a second hit mid-fall doesn't restart the timer or
## replay the fall clip — there is no stacking/combo concept here). Clears
## any facing/look target and zeroes movement intent outright on the hit
## that starts the knockdown, since a knocked-down body no longer has a
## controller deciding either — see is_knocked_down(). Reaching zero health
## is handled by _update_knockdown(), which locks the body into the
## terminal DOWN phase instead of ever letting it get back up.
##
## `by` is who did it when it was not the player. Somebody on guard takes one blow standing.
func take_hit(from_position: Vector3, damage: float = 25.0, by: NPCBase = null) -> void:
	ensure_actor_id()
	_struck_by = by
	if _is_seated:
		Sitting.of(self).fall_off()
	var is_held := _has_guard and not _knocked_down and damage <= GUARD_HOLDS
	if _health:
		_health.apply_damage(damage * GOES_THROUGH if is_held else damage)

	if _knocked_down:
		# A hit landing on a body already down. It still damages (above) and
		# can still finish the NPC off, but it starts no new knockdown — so
		# it gets the lighter word instead. The early return is what keeps
		# one hit from ever producing both npc_hit and npc_knockdown.
		_try_spawn_comic_effect(&"npc_hit")
		return
	var is_weak := damage < FELLS and Time.get_ticks_msec() > _softened_until
	_softened_until = Time.get_ticks_msec() + SOFTENED_FOR if is_weak else 0
	if (is_held or is_weak) and not _is_health_depleted():
		_has_guard = false
		_reels = REELS
		if _animation:
			_animation.play_flinch()
		_try_spawn_comic_effect(&"npc_hit")
		return
	_has_guard = false
	_knocked_down = true
	_knockdown_phase = KnockdownPhase.FALLING
	_knockdown_phase_timer = 0.0
	_update_actor_info_label()
	_move_direction = Vector3.ZERO
	_move_speed_ratio = 0.0
	_move_running = false
	clear_look_target()
	clear_facing_target()
	if _animation:
		_animation.play_knockdown()
	_try_spawn_comic_effect(&"npc_knockdown")


## Who knocked them down last, or null for the player.
func get_attacker() -> NPCBase:
	return _struck_by if is_instance_valid(_struck_by) else null


## Fists up, see Brawl.
func set_guard(is_up: bool) -> void:
	_has_guard = is_up
	if _animation:
		_animation.set_fighting(is_up)


## On the ground of their own accord (IdleNPCController.give_up()).
## They were dead before anybody came.
func lie_dead() -> void:
	_knocked_down = true
	_knockdown_phase = KnockdownPhase.DOWN
	if _animation:
		_animation.play_lying()


func lie_low(is_low: bool) -> void:
	if _animation:
		_animation.set_low(is_low)


## They have seen something, and it goes through them.
func start() -> void:
	if _animation and not _is_seated:
		_animation.play_start()


## The hand goes up to what one wears at the temple.
func reach_for_votive(seconds: float) -> void:
	if _animation and not _is_seated:
		_animation.play_hand_to_temple(seconds)


func has_guard() -> bool:
	return _has_guard


func is_flinching() -> bool:
	return _reels > 0.0


func swing() -> void:
	if _animation:
		_animation.play_blow()
	SoundSystems.play_at(&"swing", global_position + Vector3.UP * 1.4)


## Read by the controller (idle_npc_controller.gd's _decide()) to stop
## deciding outright while this body is down — the body itself already
## refuses to move regardless (see _physics_process()), this is what lets
## the controller stop calling set_move_intent()/set_look_target() at all
## rather than calling them into a body that's ignoring them.
func is_knocked_down() -> bool:
	return _knocked_down


## Advances the fixed-duration knockdown state machine.
##
## Every phase owns its own timer and animation:
##
## FALLING
##     Plays the non-looping fall animation. Transitions to LYING once
##     knockdown_fall_time elapses — or straight to DOWN instead, if health
##     already hit zero by then.
##
## LYING
##     Holds the looping lying animation for exactly
##     knockdown_hold_time seconds, unless health hits zero first, which
##     cuts the hold short and locks into DOWN immediately.
##
## GETTING_UP
##     Plays the non-looping getup animation before handing control back to
##     the controller, unless health hits zero first, which locks into DOWN
##     immediately instead of ever standing back up.
##
## DOWN
##     Terminal. Holds the same looping lying animation as LYING and never
##     transitions out — no timer runs in this phase.
func _update_knockdown(delta: float) -> void:
	if _knockdown_phase == KnockdownPhase.DOWN:
		return

	# A hit that drains the last hit point while already LYING/GETTING_UP
	# locks the body down right away, no timer — FALLING has its own check
	# below instead, so the fall clip gets to finish before locking in.
	if _knockdown_phase != KnockdownPhase.FALLING and _is_health_depleted():
		_enter_down_phase()
		return

	_knockdown_phase_timer += delta

	match _knockdown_phase:

		KnockdownPhase.FALLING:
			if _knockdown_phase_timer < knockdown_fall_time:
				return

			if _is_health_depleted():
				_enter_down_phase()
				return

			_knockdown_phase = KnockdownPhase.LYING
			_knockdown_phase_timer = 0.0
			_update_actor_info_label()

			if _animation:
				_animation.play_lying()

		KnockdownPhase.LYING:
			if _knockdown_phase_timer < knockdown_hold_time:
				return

			_knockdown_phase = KnockdownPhase.GETTING_UP
			_knockdown_phase_timer = 0.0
			_update_actor_info_label()

			if _animation:
				_animation.play_getup()

		KnockdownPhase.GETTING_UP:
			if _knockdown_phase_timer < knockdown_getup_time:
				return

			_knocked_down = false
			is_undressed = false
			_knockdown_phase_timer = 0.0
			_update_actor_info_label()


func _is_health_depleted() -> bool:
	return _health != null and _health.is_dead()


## Locks the body into the terminal DOWN phase. Only (re-)fires the lying
## clip when it wasn't already playing (i.e. coming from FALLING or
## GETTING_UP) — coming from LYING the loop is already running and doesn't
## need restarting; the body is already on the ground either way.
func _enter_down_phase() -> void:
	var was_lying := _knockdown_phase == KnockdownPhase.LYING
	_knockdown_phase = KnockdownPhase.DOWN
	_knockdown_phase_timer = 0.0
	_update_actor_info_label()
	if _animation and not was_lying:
		_animation.play_lying()
	_try_spawn_comic_effect(&"npc_death")


## Resolves ComicEffectSystem on first use and asks it for one word above
## this body. The system owns the distance gate and the active-count cap, so
## there is nothing to check here beyond "does the system exist yet".
func _try_spawn_comic_effect(id: StringName) -> void:
	if _comic_effects == null:
		_comic_effects = get_tree().get_first_node_in_group(
				ComicEffectSystem.GROUP_COMIC_EFFECT_SYSTEM
		) as ComicEffectSystem
	if _comic_effects:
		_comic_effects.try_spawn(id, global_position, self)


## Refreshes the permanent nature/archetype/health label only on an owning
## state edge. The phase is meaningful only while knocked down; otherwise the
## enum still contains the last completed phase.
func _update_actor_info_label() -> void:
	if not _actor_info_label:
		return
	var nature_text := String(Nature.keys()[nature])
	var archetype_text := archetype.archetype_name.to_upper() if archetype else "NPC"
	var health_text := "HP --"
	if _health:
		health_text = "HP %.0f/%.0f" % [_health.current_health, _health.max_health]
	if _knocked_down:
		health_text += " · %s" % KnockdownPhase.keys()[_knockdown_phase]
	var text := "%s · %s\n%s" % [nature_text, archetype_text, health_text]
	if text == _actor_info_label_text:
		return
	_actor_info_label_text = text
	_actor_info_label.text = text


func _on_health_changed(_current: float, _maximum: float) -> void:
	_update_actor_info_label()


## Refreshes DebugActionLabel's text — but only writes .text when the
## resolved string actually changed. Like ActorInfoLabel, it avoids writes
## when the visible state has not changed.
## Reads only state that already exists elsewhere: is_knocked_down() (this
## body's own knockdown flag) for DOWN, or the optional
## get_debug_action_text() a controller may implement for everything else
## (see _debug_action_source's own comment) — this never stores its own copy
## of "what is this NPC doing."
func _update_debug_action_label() -> void:
	var text := _resolve_debug_action_text()
	if text == _debug_action_label_text:
		return
	_debug_action_label_text = text
	_debug_action_label.text = text


func _resolve_debug_action_text() -> String:
	if is_knocked_down():
		return "DOWN"
	if _debug_action_source:
		return String(_debug_action_source.call(&"get_debug_action_text"))
	return "IDLE"


## Character metric getters — same names as player.gd, so callers that duck
## type against the player (camera lock-on) work on an NPC unmodified.
func get_eye_height() -> float:
	return BodyMetrics.eye_height(body_height)


func get_shoulder_height() -> float:
	return BodyMetrics.shoulder_height(body_height)


func get_head_top_height() -> float:
	return BodyMetrics.get_head_top_height(body_height)


func get_debug_type_label() -> String:
	return "NPC"


## Point this character's head turns toward, in world space. The body only
## aims the head; whether there is anything worth looking at is a decision,
## and decisions live in the controller.
func set_look_target(point: Vector3) -> void:
	_has_look_target = true
	_look_target_point = point


## Returns the head to neutral (facing the same way as the body).
func clear_look_target() -> void:
	_has_look_target = false


## Read by NPCAnimationComponent (and the perception debug panel) — same
## has_facing_target()-style pattern, a public getter instead of reaching
## into a private var across a node boundary.
func has_look_target() -> bool:
	return _has_look_target


func get_look_target_point() -> Vector3:
	return _look_target_point


## World point this character turns its body toward. Overrides
## face-move-direction while set. The body only turns; whether anything is
## worth turning toward is a decision, and decisions live in the controller.
func set_facing_target(point: Vector3) -> void:
	_has_facing_target = true
	_facing_target_point = point


## Returns to move-direction-only facing (the previous, only behaviour).
func clear_facing_target() -> void:
	_has_facing_target = false


## Whether the body currently has a facing target — read by the perception
## debug panel so "the body didn't turn" is distinguishable from "nothing
## asked it to."
func has_facing_target() -> bool:
	return _has_facing_target


## Turns the body to face _move_direction while moving; otherwise turns
## toward _facing_target_point if one is set (see set_facing_target()).
## Movement wins over a facing target by default: an NPC that is walking
## somewhere faces where it's walking, never a facing target — otherwise it
## would visibly walk sideways or backwards while "looking" elsewhere. The
## exception is _move_faces_direction == false (set_move_intent()'s
## face_direction param) — the flee backpedal case, where the body must
## move backward while still facing whatever set_facing_target() points at.
func _face_move_direction(delta: float) -> void:
	var target_angle: float
	if _move_direction.length() > 0.01 and _move_faces_direction:
		target_angle = atan2(_move_direction.x, _move_direction.z)
	elif _has_facing_target:
		var to_target := _facing_target_point - global_position
		var horizontal_to_target := Vector3(to_target.x, 0.0, to_target.z)
		if horizontal_to_target.length() < 0.01:
			return
		target_angle = atan2(horizontal_to_target.x, horizontal_to_target.z)
	else:
		return
	var turn := angle_difference(rotation.y, target_angle) * Smoothing.damp_factor(turn_smoothing, delta)
	var most := deg_to_rad(turn_rate_walking if _move_direction.length() > 0.01 else turn_rate_standing) * delta
	rotation.y = wrapf(rotation.y + clampf(turn, -most, most), -PI, PI)


## Read by NPCAnimationComponent: whoever turns on the spot steps round.
func get_turning() -> float:
	return _turning


## Applies archetype's per-channel data (docs/npc_archetypes.md §3) as three
## independent steps — body, gait, attention. No-op if archetype is unset.
func _apply_archetype() -> void:
	if not archetype:
		return

	rig.wear(archetype.get_look(get_who(), nature), archetype.get_dye(get_who()))
	rig.body.set_instance_shader_parameter(WoundsComponent.BLOOD, 0.0)

	walk_speed = _own_walk_speed * archetype.walk_speed_multiplier
	run_speed = _own_run_speed * archetype.walk_speed_multiplier
	if _animation:
		_animation.set_manner(archetype.manner, get_who())
		_animation.set_posture(get_own_posture())

	if archetype.has_radio and nature == ActorBase.Nature.HUMAN:
		add_to_group(BrpdRadio.GROUP)
	elif is_in_group(BrpdRadio.GROUP):
		remove_from_group(BrpdRadio.GROUP)

	# Attention: configures the sibling PerceptionComponent's own exports —
	# does not modify PerceptionComponent.gd itself.
	var perception := get_node_or_null("PerceptionComponent") as PerceptionComponent
	if perception:
		perception.vision_range = archetype.vision_range
		perception.vision_angle_deg = archetype.vision_angle_deg

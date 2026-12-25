# =============================================================================
# footfalls.gd — Footfalls: steps under the player and under those who walk near.
#
# A step is heard when it is seen: a foot has been coming down and comes down no more. The
# bones say so, and not the way gone since the last step, because the walk of this game is
# drawn at one pace and moves at another. What it sounds like is told by what is underfoot.
# =============================================================================
extends RefCounted
class_name Footfalls

## A foot that has been up has landed when it is in the lowest part of its way and comes
## down no faster than that, metres a second. It has been up when it was over the middle.
const HAS_LANDED: float = 0.5
const LOW: float = 0.35
## How far its way goes is forgotten at so many metres a second.
const FORGETS: float = 0.12
const BONES: Array[StringName] = [&"LeftFoot", &"RightFoot"]
## Slower than that is shifting from foot to foot.
const STILL: float = 0.35
## A stroll is so much quieter than a run, dB, and that is a run.
const STROLL: float = 9.0
const RUN_SPEED: float = 9.0
## Falling faster than that one is heard to land, and so much louder than a step.
const LANDS: float = 2.6
const LANDS_LOUDER: float = 5.0


class Feet:
	extends RefCounted
	var skeleton: Skeleton3D = null
	var bones: PackedInt32Array = [-1, -1]
	var heights: PackedFloat32Array = [0.0, 0.0]
	var lowest: PackedFloat32Array = [INF, INF]
	var highest: PackedFloat32Array = [-INF, -INF]
	var have_been_up: Array[bool] = [false, false]
	## Seconds since the bones have moved: they do so once in a frame, not in every tick.
	var since: float = 0.0
	var fell_at: float = 0.0


var _feet: Dictionary[int, Feet] = {}


## Once in a physics tick for everybody who is heard.
func tick(body: CharacterBody3D, delta: float, softer: float) -> void:
	var feet: Feet = _feet.get(body.get_instance_id())
	if feet == null:
		feet = _find_feet(body)
		_feet[body.get_instance_id()] = feet
	if not body.is_on_floor():
		feet.fell_at = maxf(feet.fell_at, -body.velocity.y)
		return
	if feet.fell_at > LANDS:
		_step(body, softer - LANDS_LOUDER)
	feet.fell_at = 0.0
	if not is_instance_valid(feet.skeleton):
		return
	feet.since += delta
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var has_moved := false
	for i in feet.bones.size():
		var height := (feet.skeleton.global_transform
				* feet.skeleton.get_bone_global_pose(feet.bones[i])).origin.y - body.global_position.y
		var rises := (height - feet.heights[i]) / feet.since
		if absf(height - feet.heights[i]) < 0.00001:
			continue
		has_moved = true
		feet.heights[i] = height
		feet.lowest[i] = minf(feet.lowest[i] + FORGETS * feet.since, height)
		feet.highest[i] = maxf(feet.highest[i] - FORGETS * feet.since, height)
		if height > lerpf(feet.lowest[i], feet.highest[i], 0.5):
			feet.have_been_up[i] = true
		elif feet.have_been_up[i] and rises > -HAS_LANDED \
				and height < lerpf(feet.lowest[i], feet.highest[i], LOW):
			feet.have_been_up[i] = false
			if speed > STILL:
				_step(body, softer + STROLL * (1.0 - clampf(speed / RUN_SPEED, 0.0, 1.0)))
	if has_moved:
		feet.since = 0.0


func forget_all_but(bodies: Array) -> void:
	var kept: Dictionary[int, Feet] = {}
	for body: Node in bodies:
		if is_instance_valid(body) and _feet.has(body.get_instance_id()):
			kept[body.get_instance_id()] = _feet[body.get_instance_id()]
	_feet = kept


## The last skeleton down the tree is the one that is seen (votive_projector.gd says why
## there are two).
func _find_feet(body: Node) -> Feet:
	var feet := Feet.new()
	for skeleton: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		if skeleton.find_bone(BONES[0]) >= 0:
			feet.skeleton = skeleton
			for i in BONES.size():
				feet.bones[i] = skeleton.find_bone(BONES[i])
	return feet


func _step(body: CharacterBody3D, softer: float) -> void:
	SoundSystems.play_at(Underfoot.get_step(body), body.global_position, softer)

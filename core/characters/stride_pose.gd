# =============================================================================
# stride_pose.gd — StridePose: legs that go one way under a chest that faces another.
#
# There is one way to run in the library and it is forward. Somebody who faces the
# camera and runs aside runs forward with the hips turned there and the back turned
# against it, which is also what a body does. So eight directions and everything in
# between come out of the same steps. Running back is running forward from the end.
#
# The lean of Q and E is here as well: the back bends sideways from the hips up, and
# whatever the arms do goes with it. So is the slope of what one aims at: legs stand on
# the ground however steep that is.
# =============================================================================
extends SkeletonModifier3D
class_name StridePose

## The bones that take the turn back, each its share of it.
const BACK: Array[StringName] = [&"Spine", &"Chest", &"UpperChest"]
const LEANS: float = 0.42
const HIPS_ASIDE: float = 0.09

## Radians to the left that the legs go from where the chest faces.
var turn: float = 0.0
## -1 fully to the left, 1 fully to the right.
var lean: float = 0.0
## 0 to 1: the arms do something of their own, taken from a movement with other legs.
var holds: float = 0.0
## Where the hips faced in that one, radians to the left. It is right over hips like that
## and over no others.
var holds_from: float = 0.0
## How much higher than there it has to be held, radians.
var holds_up: float = 0.0


static func on(rig: PersonRig) -> StridePose:
	var pose := StridePose.new()
	pose.name = "StridePose"
	rig.skeleton.add_child(pose)
	## Before the head looks anywhere.
	rig.skeleton.move_child(pose, rig.look_at_modifier.get_index())
	return pose


func _process_modification_with_delta(_delta: float) -> void:
	if absf(turn) < 0.001 and absf(lean) < 0.001 and holds < 0.001:
		return
	var skeleton := get_skeleton()
	var hips := skeleton.find_bone(&"Hips")
	var pose := skeleton.get_bone_global_pose(hips)
	pose.basis = Basis(Vector3.UP, turn) * pose.basis
	skeleton.set_bone_global_pose(hips, pose)
	## Leaning over, one puts the weight on that leg.
	if absf(lean) > 0.001:
		pose.origin.x -= lean * HIPS_ASIDE
		skeleton.set_bone_global_pose(hips, pose)
	var faces := atan2(pose.basis.z.x, pose.basis.z.z)
	var back := lerpf(-turn, angle_difference(faces, holds_from), holds)
	var whole := Basis(Vector3.RIGHT, -holds_up * holds) * Basis(Vector3.BACK, lean * LEANS) * Basis(Vector3.UP, back)
	var share := Basis(Quaternion.IDENTITY.slerp(whole.get_rotation_quaternion(), 1.0 / BACK.size()))
	for name in BACK:
		var bone := skeleton.find_bone(name)
		var bent := skeleton.get_bone_global_pose(bone)
		bent.basis = share * bent.basis
		skeleton.set_bone_global_pose(bone, bent)

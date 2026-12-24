# =============================================================================
# sit_pose.gd — SitPose: bends a standing character onto a seat.
#
# None of the clips in the project sits. This turns whatever is playing: hips
# down to the seat, thighs forward, shins down, hands on the knees. The breathing
# of the idle clip stays in the spine. `influence` is how far down one is.
#
# It belongs on OriginalSkeleton, after RetargetModifier3D and the head look: on
# GeneralSkeleton the retarget writes over it every frame
# (docs/architecture/player_and_camera.md). Directions are in the character's own
# space, where +Z is forward.
# =============================================================================
extends SkeletonModifier3D
class_name SitPose

const SKELETON: NodePath = ^"player_base_mesh/GeneralSkeleton/RetargetModifier3D/OriginalSkeleton"
## The hip joints over the seat and behind the middle of it, metres.
const HIPS_UP: float = 0.11
const HIPS_BACK: float = 0.06
## Of the body all characters share, metres.
const KNEE_UNDER_HIP: float = 0.03
const ANKLE: float = 0.11
const SHIN: float = 0.39

var seat_height: float = 0.46
## Where the hands are: on the knees, or ahead on something one drives with.
var is_driving: bool = false


static func on(body: Node3D) -> SitPose:
	var skeleton := body.get_node_or_null(SKELETON) as Skeleton3D
	if skeleton == null:
		return null
	var pose := skeleton.get_node_or_null(^"SitPose") as SitPose
	if pose == null:
		pose = SitPose.new()
		pose.name = "SitPose"
		pose.active = false
		pose.influence = 0.0
		skeleton.add_child(pose)
	return pose


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var hips := skeleton.find_bone(&"Hips")
	if hips < 0:
		return
	var metre := 1.0 / skeleton.global_basis.get_scale().y
	var pose := skeleton.get_bone_global_pose(hips)
	pose.origin = Vector3(0.0, (seat_height + HIPS_UP) * metre, -HIPS_BACK * metre)
	skeleton.set_bone_global_pose(hips, pose)
	## On a low seat the knees stay where they are and the feet go forward.
	var drop := clampf((seat_height + HIPS_UP - KNEE_UNDER_HIP - ANKLE) / SHIN, 0.25, 1.0)
	var shin := Vector3(0.0, -drop, sqrt(1.0 - drop * drop) + 0.05)
	for side: float in [1.0, -1.0]:
		var prefix := "Left" if side > 0.0 else "Right"
		_aim(skeleton, prefix + "UpperLeg", prefix + "LowerLeg", Vector3(0.14 * side, -0.06, 1.0))
		_aim(skeleton, prefix + "LowerLeg", prefix + "Foot", shin + Vector3(0.02 * side, 0.0, 0.0))
		_aim(skeleton, prefix + "Foot", prefix + "Toes", Vector3(0.12 * side, -0.35, 1.0))
		if is_driving:
			_aim(skeleton, prefix + "UpperArm", prefix + "LowerArm", Vector3(0.12 * side, -0.72, 0.68))
			_aim(skeleton, prefix + "LowerArm", prefix + "Hand", Vector3(-0.10 * side, 0.12, 1.0))
		else:
			_aim(skeleton, prefix + "UpperArm", prefix + "LowerArm", Vector3(0.20 * side, -0.94, 0.24))
			_aim(skeleton, prefix + "LowerArm", prefix + "Hand", Vector3(-0.16 * side, -0.42, 0.90))


## Turns a bone so that the next one lies in that direction from it.
func _aim(skeleton: Skeleton3D, bone_name: String, next_name: String, direction: Vector3) -> void:
	var bone := skeleton.find_bone(bone_name)
	var next := skeleton.find_bone(next_name)
	if bone < 0 or next < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	var now := (skeleton.get_bone_global_pose(next).origin - pose.origin).normalized()
	pose.basis = Basis(Quaternion(now, direction.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)

# =============================================================================
# sit_pose.gd — SitPose: fits somebody who sits to the seat they sit on.
#
# The movements sit on a chair of their own height. This moves the hips to the seat
# there is and bends the knees until the feet are back where they were: on the floor.
# The hands go where whoever drives has them. `influence` is how far down one is. Whoever
# plays the movement is somebody else.
# =============================================================================
extends SkeletonModifier3D
class_name SitPose

## The hip joints over the seat, metres.
const HIPS_UP: float = 0.1
## From the wrist to the middle of what the hand is closed around, along the hand.
const GRIP: Vector3 = Vector3(0.0, 0.081, 0.028)

var seat_height: float = 0.46
## Left and right, from the skeleton. Empty: as the movement has them.
var hands: PackedVector3Array = PackedVector3Array()


static func on(body: Node3D) -> SitPose:
	var rig := body.get_node_or_null(^"Rig") as PersonRig
	if rig == null:
		return null
	var skeleton: Skeleton3D = rig.get_node(^"%GeneralSkeleton")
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
	var pose := skeleton.get_bone_global_pose(hips)
	var feet: Array[Transform3D] = []
	for side: String in ["Left", "Right"]:
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot")))
	pose.origin.y = seat_height + HIPS_UP
	skeleton.set_bone_global_pose(hips, pose)
	for i in 2:
		var side: String = ["Left", "Right"][i]
		_reach(skeleton, side + "UpperLeg", side + "LowerLeg", side + "Foot", feet[i])
		if i < hands.size():
			var hand := skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand"))
			hand.origin = hands[i] - hand.basis * GRIP
			_reach(skeleton, side + "UpperArm", side + "LowerArm", side + "Hand", hand)


## Puts a foot or a hand somewhere, by the two bones above it.
func _reach(skeleton: Skeleton3D, first: String, second: String, last: String, goal: Transform3D) -> void:
	var upper := skeleton.find_bone(first)
	var lower := skeleton.find_bone(second)
	var end := skeleton.find_bone(last)
	var hip := skeleton.get_bone_global_pose(upper)
	var knee := skeleton.get_bone_global_pose(lower)
	var ankle := skeleton.get_bone_global_pose(end)
	var thigh := hip.origin.distance_to(knee.origin)
	var shin := knee.origin.distance_to(ankle.origin)
	var way := goal.origin - hip.origin
	var far := clampf(way.length(), absf(thigh - shin) + 0.01, thigh + shin - 0.005)
	way = way.normalized()
	## The knee stays on the side it is on.
	var bend := (knee.origin - hip.origin).slide(way).normalized()
	var along := (thigh * thigh - shin * shin + far * far) / (2.0 * far)
	var to_knee := way * along + bend * sqrt(maxf(thigh * thigh - along * along, 0.0))
	hip.basis = Basis(Quaternion((knee.origin - hip.origin).normalized(), to_knee.normalized())) * hip.basis
	skeleton.set_bone_global_pose(upper, hip)
	knee = skeleton.get_bone_global_pose(lower)
	ankle = skeleton.get_bone_global_pose(end)
	knee.basis = Basis(Quaternion((ankle.origin - knee.origin).normalized(),
			(hip.origin + way * far - knee.origin).normalized())) * knee.basis
	skeleton.set_bone_global_pose(lower, knee)
	var down := skeleton.get_bone_global_pose(end)
	skeleton.set_bone_global_pose(end, Transform3D(goal.basis, down.origin))

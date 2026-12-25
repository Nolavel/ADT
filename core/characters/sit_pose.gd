# =============================================================================
# sit_pose.gd — SitPose: fits somebody who sits to the seat they sit on.
#
# The movements sit on a chair of their own height. This moves the hips to the seat
# there is and bends the knees until the feet are back where they were: on the floor.
# The hands go where whoever drives has them, and where the arms are too short the back
# comes forward with them. `influence` is how far down one is. Whoever plays the movement
# is somebody else.
# =============================================================================
extends SkeletonModifier3D
class_name SitPose

const SIDES: Array[String] = ["Left", "Right"]
## The hip joints over the seat, metres.
const HIPS_UP: float = 0.1
## From the wrist to the middle of what the hand is closed around, along the hand.
const GRIP: Vector3 = Vector3(0.0, 0.081, 0.028)
## The back does not come forward farther than this, radians.
const MOST_LEAN: float = 0.6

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
	for side in SIDES:
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot")))
	pose.origin.y = seat_height + HIPS_UP
	skeleton.set_bone_global_pose(hips, pose)
	for i in 2:
		var side: String = SIDES[i]
		_reach(skeleton, side + "UpperLeg", side + "LowerLeg", side + "Foot", feet[i])
	if hands.size() < 2:
		return
	_lean(skeleton)
	for i in 2:
		_reach(skeleton, SIDES[i] + "UpperArm", SIDES[i] + "LowerArm", SIDES[i] + "Hand", _get_wrist(skeleton, i))


## Where a hand has to be for its palm to be on what it holds.
func _get_wrist(skeleton: Skeleton3D, i: int) -> Transform3D:
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone(SIDES[i] + "Hand"))
	hand.origin = hands[i] - hand.basis * GRIP
	return hand


## From the hips up, by what the arms lack. The head stays as level as it was.
func _lean(skeleton: Skeleton3D) -> void:
	var spine := skeleton.find_bone(&"Spine")
	var neck := skeleton.find_bone(&"Neck")
	var level := skeleton.get_bone_global_pose(neck).basis
	var leans := 0.0
	for attempt in 4:
		var lacks := 0.0
		var up := 0.4
		for i in 2:
			var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone(SIDES[i] + "UpperArm")).origin
			var elbow := skeleton.get_bone_global_pose(skeleton.find_bone(SIDES[i] + "LowerArm")).origin
			var hand := skeleton.get_bone_global_pose(skeleton.find_bone(SIDES[i] + "Hand")).origin
			var arm := shoulder.distance_to(elbow) + elbow.distance_to(hand) - 0.015
			lacks = maxf(lacks, shoulder.distance_to(_get_wrist(skeleton, i).origin) - arm)
			up = maxf(shoulder.y - skeleton.get_bone_global_pose(spine).origin.y, 0.2)
		if lacks < 0.002 or leans >= MOST_LEAN:
			break
		var more := minf(lacks / up, MOST_LEAN - leans)
		leans += more
		var back := skeleton.get_bone_global_pose(spine)
		back.basis = Basis(Vector3.RIGHT, more) * back.basis
		skeleton.set_bone_global_pose(spine, back)
	if leans > 0.0:
		skeleton.set_bone_global_pose(neck, Transform3D(level, skeleton.get_bone_global_pose(neck).origin))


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

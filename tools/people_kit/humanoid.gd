# =============================================================================
# humanoid.gd — Humanoid: any skeleton with two arms and two legs, as the one this
# game moves.
#
# Every body and every movement is brought to the humanoid profile of Godot. After
# that any of them plays on any other, and where it came from does not matter.
#
# A skeleton is measured once: which way each bone points as the model was built (arms
# half down) and how far that is from the profile (arms out). A movement is what its
# bones do from their own rest, so it survives the change of skeleton. Bones of the
# trunk keep the bend they were built with, limbs are matched by the way they point.
# =============================================================================
extends RefCounted
class_name Humanoid

const FINGERS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]
const THUMB_JOINTS: Array[String] = ["Metacarpal", "Proximal", "Distal"]
const FINGER_JOINTS: Array[String] = ["Proximal", "Intermediate", "Distal"]

var profile := SkeletonProfileHumanoid.new()
var names: Array[StringName] = []
var parents: PackedInt32Array = []
## How each bone lies in the profile, in the space of the character.
var stand: Array[Basis] = []


## One skeleton, measured: `from` is where a bone is and how it lies as built, `turn` what
## takes it from there to the profile, `place` where it ends up then.
class Rest:
	var bones: PackedStringArray = []
	var from: Array[Transform3D] = []
	var turn: Array[Basis] = []
	var place: PackedVector3Array = []
	var hips: float = 1.0


func _init() -> void:
	for i in profile.bone_size:
		names.append(profile.get_bone_name(i))
		var up := profile.find_bone(profile.get_bone_parent(i))
		parents.append(up)
		var over := stand[up] if up >= 0 else Basis()
		stand.append((over * profile.get_reference_pose(i).basis).orthonormalized())


func find(bone: String) -> int:
	return names.find(StringName(bone))


## Bones of the profile by their names in 3ds Max, which is what Rocketbox is made with.
static func get_biped() -> Dictionary[String, String]:
	var map: Dictionary[String, String] = {
		"Hips": "Bip01 Pelvis", "Spine": "Bip01 Spine", "Chest": "Bip01 Spine1",
		"UpperChest": "Bip01 Spine2", "Neck": "Bip01 Neck", "Head": "Bip01 Head",
		"Jaw": "Bip01 MJaw", "LeftEye": "Bip01 LEye", "RightEye": "Bip01 REye",
	}
	for side: String in ["Left", "Right"]:
		var theirs := "Bip01 %s " % side.left(1)
		map[side + "Shoulder"] = theirs + "Clavicle"
		map[side + "UpperArm"] = theirs + "UpperArm"
		map[side + "LowerArm"] = theirs + "Forearm"
		map[side + "Hand"] = theirs + "Hand"
		map[side + "UpperLeg"] = theirs + "Thigh"
		map[side + "LowerLeg"] = theirs + "Calf"
		map[side + "Foot"] = theirs + "Foot"
		map[side + "Toes"] = theirs + "Toe0"
		for finger in FINGERS.size():
			var joints := _get_joints(finger)
			for k in joints.size():
				map[side + FINGERS[finger] + joints[k]] = "%sFinger%d%s" % [theirs, finger, str(k) if k > 0 else ""]
	return map


## The same in the mannequin of Unreal, which Quaternius and Mesh2Motion go by.
static func get_mannequin() -> Dictionary[String, String]:
	var map: Dictionary[String, String] = {
		"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03",
		"Neck": "neck_01", "Head": "head",
	}
	var theirs: Array[String] = ["thumb", "index", "middle", "ring", "pinky"]
	for side: String in ["Left", "Right"]:
		var s := "_" + side.left(1).to_lower()
		map[side + "Shoulder"] = "clavicle" + s
		map[side + "UpperArm"] = "upperarm" + s
		map[side + "LowerArm"] = "lowerarm" + s
		map[side + "Hand"] = "hand" + s
		map[side + "UpperLeg"] = "thigh" + s
		map[side + "LowerLeg"] = "calf" + s
		map[side + "Foot"] = "foot" + s
		map[side + "Toes"] = "ball" + s
		for finger in FINGERS.size():
			var joints := _get_joints(finger)
			for k in joints.size():
				map[side + FINGERS[finger] + joints[k]] = "%s_0%d%s" % [theirs[finger], k + 1, s]
	return map


func measure(skeleton: Skeleton3D, map: Dictionary[String, String]) -> Rest:
	var rest := Rest.new()
	for i in names.size():
		var theirs: String = map.get(String(names[i]), "")
		var bone := skeleton.find_bone(theirs) if theirs != "" else -1
		rest.bones.append(theirs if bone >= 0 else "")
		if bone < 0:
			rest.from.append(rest.from[parents[i]] if parents[i] >= 0 else Transform3D())
		else:
			var at := skeleton.get_bone_global_rest(bone)
			rest.from.append(Transform3D(at.basis.orthonormalized(), at.origin))
	for i in names.size():
		var up := parents[i]
		rest.turn.append(_get_turn(rest, i))
		rest.place.append(rest.from[i].origin if up <= 0 else rest.place[up]
				+ rest.turn[up] * (rest.from[i].origin - rest.from[up].origin))
	rest.hips = rest.from[find("Hips")].origin.y
	return rest


## A bone of the profile as it lies in the model as built. What the skin hangs on.
func get_built(rest: Rest, bone: int) -> Transform3D:
	return Transform3D(rest.turn[bone].inverse() * stand[bone], rest.from[bone].origin)


## Where a bone grows out of the one before it, PersonFrame.joints.
func get_joint(rest: Rest, bone: int) -> Vector3:
	var up := parents[bone]
	if up < 0:
		return rest.place[bone]
	return stand[up].inverse() * (rest.place[bone] - rest.place[up])


func _get_turn(rest: Rest, i: int) -> Basis:
	var bone := String(names[i])
	var turn := rest.turn[parents[i]] if parents[i] >= 0 else Basis()
	if bone.ends_with("Hand"):
		return _turn_hand(rest, i, bone.trim_suffix("Hand"))
	if bone.ends_with("Toes") or bone.ends_with("Distal"):
		return turn
	if bone.ends_with("Foot"):
		## Flat on the floor in both: only the way it points.
		var ahead := rest.from[i + 1].origin - rest.from[i].origin
		return Basis(Quaternion(Vector3(ahead.x, 0.0, ahead.z).normalized(), Vector3.BACK))
	if bone.contains("Arm") or bone.contains("Leg") or is_finger(bone):
		var ahead := turn * (rest.from[i + 1].origin - rest.from[i].origin)
		return Basis(Quaternion(ahead.normalized(), stand[i].y)) * turn if ahead.length() > 0.001 else turn
	return Basis()


## By where the fingers grow, so that the palm looks down and not somewhere near it.
func _turn_hand(rest: Rest, hand: int, side: String) -> Basis:
	var ahead := (rest.from[find(side + "MiddleProximal")].origin - rest.from[hand].origin).normalized()
	var across := rest.from[find(side + "LittleProximal")].origin - rest.from[find(side + "IndexProximal")].origin
	across = (across - ahead * across.dot(ahead)).normalized()
	var wanted := stand[hand].y
	return Basis(wanted, Vector3.FORWARD, wanted.cross(Vector3.FORWARD)) \
			* Basis(ahead, across, ahead.cross(across)).transposed()


static func is_finger(bone: String) -> bool:
	return FINGERS.any(func(finger: String) -> bool: return bone.contains(finger))


static func _get_joints(finger: int) -> Array[String]:
	return THUMB_JOINTS if finger == 0 else FINGER_JOINTS


## A model file as a scene, straight from the disk: the sources are no part of the project.
static func open(path: String) -> Node:
	var is_fbx := path.get_extension().to_lower() == "fbx"
	var document: GLTFDocument = FBXDocument.new() if is_fbx else GLTFDocument.new()
	var state: GLTFState = FBXState.new() if is_fbx else GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("[people_kit] cannot read %s" % path)
		return null
	return document.generate_scene(state, 30.0, false, true)


static func get_skeleton(scene: Node) -> Skeleton3D:
	return scene.find_children("*", "Skeleton3D", true, false)[0]

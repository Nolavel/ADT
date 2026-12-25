# =============================================================================
# person_frame.gd — PersonFrame: the bones of a man, or of a woman.
#
# Everybody hangs on one of two of these, whatever they wear, so a movement, a skin and
# the pictures of the far crowd are made twice and not once a person
# (docs/architecture/people.md). The bones are the humanoid profile of Godot, in its
# order; what differs is how long they are.
# =============================================================================
extends Resource
class_name PersonFrame

## Where each bone grows out of the one before it, metres, in the order of
## SkeletonProfileHumanoid.
@export var joints: PackedVector3Array = PackedVector3Array()
## Hips over the ground. Movements are written down in this unit.
@export var hips: float = 0.9
## What every mesh for this frame is skinned with.
@export var skin: Skin
## How they move: the same names for both, see PersonMoves.
@export var moves: AnimationLibrary
## The same for whoever is too far away to have bones.
@export var crowd: CrowdMoves


## The bones of somebody else. The pose starts over, the clip has to be played again.
func fit(skeleton: Skeleton3D) -> void:
	if skeleton.motion_scale == hips and skeleton.get_bone_rest(1).origin.is_equal_approx(joints[1]):
		return
	for bone in joints.size():
		var rest := skeleton.get_bone_rest(bone)
		rest.origin = joints[bone]
		skeleton.set_bone_rest(bone, rest)
	skeleton.motion_scale = hips
	skeleton.reset_bone_poses()

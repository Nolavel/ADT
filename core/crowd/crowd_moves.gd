# =============================================================================
# crowd_moves.gd — CrowdMoves: the movements of everybody who has no body.
#
# One texture for a man and one for a woman: a row a frame, three pixels a bone, and in
# them where that bone takes the skin. A MultiMesh of people reads its row and walks by
# itself, with no skeleton and nothing for the CPU to do between two decisions
# (Figures, figure.gdshader). Everybody of that build shares it, whatever they wear.
#
# Baked from PersonFrame.moves by tools/people_kit/bake_crowd_moves.gd: every movement
# some PersonManner names. Bake again when a manner or the movements change.
# =============================================================================
extends Resource
class_name CrowdMoves

## The bones there are for whoever is that far away, in the order of `poses`. What hangs
## on another one goes by the nearest of these: nobody sees fingers from across the road.
const BONES: Array[StringName] = [
	&"Hips", &"Spine", &"Chest", &"UpperChest", &"Neck", &"Head",
	&"LeftShoulder", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightShoulder", &"RightUpperArm", &"RightLowerArm", &"RightHand",
	&"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot", &"LeftToes",
	&"RightUpperLeg", &"RightLowerLeg", &"RightFoot", &"RightToes",
]

## RGBA half floats, metres from the feet.
@export var poses: ImageTexture
## Place in `table`, by the name of the movement.
@export var places: Dictionary[StringName, int] = {}
## First row, frames, seconds of one cycle, metres of ground one cycle covers (0 for
## whoever stands).
@export var table: Array[Vector4] = []


func get_place(move: StringName) -> int:
	return places.get(move, 0)

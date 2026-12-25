# =============================================================================
# figure_sheet.gd — FigureSheet: a person as a picture that walks.
#
# One light mesh and two textures: where every vertex is, and which way it looks,
# in every frame of a few clips. A MultiMesh of these is a crowd in one draw call,
# with no skeleton, no AnimationTree and nothing for the CPU to do between two
# decisions (the technique is known as a vertex animation texture).
#
# Baked from npc.tscn by tools/figure_baker/, so a picture and the body that takes
# its place near the player are the same person in the same pose. Bake it again
# when the look of npc.tscn or one of the clips changes.
# =============================================================================
extends Resource
class_name FigureSheet

enum Clip { WALK, RUN, STAND, HANDS_FOLDED, ON_THE_LINE, SIT, READY, SQUATTING }

## What a body plays for each, in the animation library of npc.tscn.
const NAMES: Dictionary[Clip, StringName] = {
	Clip.WALK: &"new4/sneak-walk",
	Clip.RUN: &"new4/run_067",
	Clip.STAND: &"new4/idle",
	Clip.HANDS_FOLDED: &"new4/idle-guard",
	Clip.ON_THE_LINE: &"new4/radio-standing",
	Clip.SIT: &"new4/idle-guard",
	Clip.READY: &"LightIdle",
	Clip.SQUATTING: &"new4/crouch-idle",
}

@export var mesh: ArrayMesh
## RGBA half floats: a vertex per column, a frame per row, metres from the feet.
@export var positions: ImageTexture
## RGBA8, the same layout, packed from -1..1 to 0..1.
@export var normals: ImageTexture
## By Clip: first row, frames, seconds of one cycle, metres of ground one cycle
## covers (0 for whoever stands).
@export var clips: Array[Vector4] = []

var _coarser: Dictionary[float, ArrayMesh] = {}


## The mesh with as few triangles as it can have without being farther off than that,
## metres, and with still coarser ones in it for the engine to take from afar.
func get_mesh(off: float) -> ArrayMesh:
	if not _coarser.has(off):
		var arrays := mesh.surface_get_arrays(0)
		var versions := Copies.get_coarser(arrays)
		for error: float in versions.keys():
			if error <= off:
				arrays[Mesh.ARRAY_INDEX] = versions[error]
				versions.erase(error)
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], versions)
		made.custom_aabb = mesh.custom_aabb
		_coarser[off] = made
	return _coarser[off]

# =============================================================================
# street_piece.gd — StreetPiece: a stretch of street as made in Blender (tools/street_kit).
#
# Houses, ground and what hangs over it, in groups. Of each group there are three meshes with
# less and less on them, in the frame of the piece. The light of the street is in their corners.
# =============================================================================
extends Resource
class_name StreetPiece

@export var groups: PackedStringArray = PackedStringArray()
## Three of every group, nearest first.
@export var meshes: Array[ArrayMesh] = []
## What street_kit.gdshader wants to know of every paint.
@export var paints: PackedVector4Array = PackedVector4Array()
@export var finish: PackedVector4Array = PackedVector4Array()
## The brightest their corners can hold.
@export var warm_top: float = 6.0
@export var cold_top: float = 4.0

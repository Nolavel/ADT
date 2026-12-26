# =============================================================================
# street_piece.gd — StreetPiece: a stretch of street as made in Blender (tools/street_kit).
#
# Houses, ground and what hangs over it, in groups. Of each group there are three meshes with
# less and less on them, and the light of the street is in their corners (street_kit.gdshader).
# With them comes what the same drawing says about the place: floors, walls, railings, lamps,
# where people sell, sit, stand and come out. QuarterPlanner takes that into a QuarterPlan,
# StreetView puts up the rest. All of it is in the frame of the piece.
# =============================================================================
extends Resource
class_name StreetPiece

const FILES: String = "res://assets/streets/%s.res"

@export var groups: PackedStringArray = PackedStringArray()
## Three of every group, nearest first.
@export var meshes: Array[ArrayMesh] = []
## Groups the street lamps light while the game runs, by number: their light is not in there.
@export var lit: PackedInt32Array = PackedInt32Array()
## What the shader wants to know of every paint.
@export var paints: PackedVector4Array = PackedVector4Array()
@export var finish: PackedVector4Array = PackedVector4Array()
## The brightest their corners can hold.
@export var warm_top: float = 6.0
@export var cold_top: float = 4.0

## Middles of the floors, and their sizes. Flights: foot and head, two points each.
@export var floors: Array[Transform3D] = []
@export var floor_sizes: PackedVector2Array = PackedVector2Array()
@export var floor_kinds: PackedInt32Array = PackedInt32Array()
@export var flights: PackedVector3Array = PackedVector3Array()
@export var flight_widths: PackedFloat32Array = PackedFloat32Array()
@export var walls: Array[Transform3D] = []
@export var wall_sizes: PackedVector3Array = PackedVector3Array()
@export var rails: PackedVector3Array = PackedVector3Array()
## Where the ground is open under it, seen from above (x and z), each outline convex.
@export var openings: Array[PackedVector2Array] = []

## On the floor under a counter, as of a Stall, and what is sold there.
@export var counters: Array[Transform3D] = []
@export var trades: PackedStringArray = PackedStringArray()
@export var ways_in: PackedFloat32Array = PackedFloat32Array()
@export var doors: Array[Transform3D] = []
@export var haunts: Array[Transform3D] = []
@export var posts: Array[Transform3D] = []
@export var stools: Array[Transform3D] = []

## Lamps on posts, -Z down where they shine, and whatever else is warm to stand beside.
@export var lamps: Array[Transform3D] = []
@export var glows: PackedVector3Array = PackedVector3Array()
## Where from, and (how wide, how high, how warm).
@export var steams: PackedVector3Array = PackedVector3Array()
@export var steam_sizes: PackedVector3Array = PackedVector3Array()
## What hums there: which sound (Hum), where, how high.
@export var hums: PackedStringArray = PackedStringArray()
@export var hum_places: PackedVector3Array = PackedVector3Array()
@export var hum_pitches: PackedFloat32Array = PackedFloat32Array()
## Floodlights one sees the light of: the lamp, -Z along it, and (how long, how wide at the lamp, at its foot).
@export var shafts: Array[Transform3D] = []
@export var shaft_sizes: PackedVector3Array = PackedVector3Array()
## What wet stone mirrors: boxes, on the floor in the middle of each, and from where in it that is seen.
@export var mirrors: Array[Transform3D] = []
@export var mirror_sizes: PackedVector3Array = PackedVector3Array()
@export var mirror_eyes: PackedVector3Array = PackedVector3Array()
## Wide lamps high over it that only the mirrors show: the frame, -Z where it shines, how wide, how bright.
@export var panels: Array[Transform3D] = []
@export var panel_widths: PackedFloat32Array = PackedFloat32Array()
@export var panel_lights: PackedVector3Array = PackedVector3Array()
## Where the air of the street stands (StreetAir): boxes, from the middle of each.
@export var airs: Array[Transform3D] = []
@export var air_sizes: PackedVector3Array = PackedVector3Array()


static func load_piece(title: String) -> StreetPiece:
	return load(FILES % title) as StreetPiece

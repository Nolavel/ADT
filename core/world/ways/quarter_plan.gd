# =============================================================================
# quarter_plan.gd — QuarterPlan: a piece of city on a slope, as data.
#
# DeckPlates of which each lies at a height of its own: yards, flights of steps, bridges,
# roofs one gets up to. A plate may be tilted, and then it is a flight or a bridge that
# climbs. Between them stand houses (DoggerlandKits), +X out of the front of each. Or a whole
# stretch of street stands there as made in Blender (StreetPiece), and draws its own floors.
#
# Whoever asks how high the floor is somewhere asks get_floor(). QuarterPlanner writes it,
# from a table in tools/way_planner/.
# =============================================================================
extends DeckPlates
class_name QuarterPlan

## Somebody this far under a floor can still be meant to stand on it, metres.
const REACH_UP: float = 1.2

@export var title: String = ""
## Where the houses stand, and which they are.
@export var houses: Array[Transform3D] = []
@export var kits: PackedStringArray = PackedStringArray()
## Stretches of street, by name (StreetPiece.load_piece), and where the frame of each is.
@export var pieces: PackedStringArray = PackedStringArray()
@export var piece_places: Array[Transform3D] = []
## What comes with them: plates they draw themselves, by number; boxes one bumps into; what keeps one
## from falling, two points each; and where the ground is open under them, seen from above, convex.
@export var dressed: PackedInt32Array = PackedInt32Array()
@export var walls: Array[Transform3D] = []
@export var wall_sizes: PackedVector3Array = PackedVector3Array()
@export var guards: PackedVector3Array = PackedVector3Array()
@export var openings: Array[PackedVector2Array] = []
## Of the stalls those whose counter belongs to a house, by number, and what each of them sells.
@export var counters: PackedInt32Array = PackedInt32Array()
@export var trades: PackedStringArray = PackedStringArray()
## How far to the side of the middle one comes in to it, between the columns of an arcade.
@export var ways_in: PackedFloat32Array = PackedFloat32Array()
## Single seats with nothing under them that is not drawn already: on the seat, -Z where one looks.
@export var stools: Array[Transform3D] = []
## Lifts to the roofs: on the floor, the door at -Z on both levels, and how far up.
@export var hoists: Array[Transform3D] = []
@export var rises: PackedFloat32Array = PackedFloat32Array()
## Small things that stand about: which, and where.
@export var props: Array[Transform3D] = []
@export var prop_kinds: PackedStringArray = PackedStringArray()
## Hovers that stand in a workshop, their nose along -Z.
@export var hovers: Array[Transform3D] = []
## Taxis that wait for somebody out in the open, the same way round.
@export var taxis: Array[Transform3D] = []
## Lamps that burn by day as well: under the bulb, -Z down where it shines (LampLights).
@export var lamps: Array[Transform3D] = []
## Arches with a name on them: on the floor in the middle, read from +Z, and how wide.
@export var gates: Array[Transform3D] = []
@export var gate_titles: PackedStringArray = PackedStringArray()
@export var gate_widths: PackedFloat32Array = PackedFloat32Array()
## Lines from house to house, two points each. On some of them washing hangs.
@export var lines: PackedVector3Array = PackedVector3Array()
@export var washing: PackedInt32Array = PackedInt32Array()
## Where somebody hangs about, looking along +Z.
@export var haunts: Array[Transform3D] = []
## The same where no way leads to: over the street, behind a house. They stay there.
@export var posts: Array[Transform3D] = []
## Where somebody works, looking along +Z at what they work on.
@export var jobs: Array[Transform3D] = []


## Height of the floor at a point of the map, of those no higher than a step above it. NAN
## where there is none.
func get_floor(at: Vector3) -> float:
	var best := NAN
	for plate in get_near(at):
		var place := places[plate]
		var inside := place.affine_inverse() * at
		if absf(inside.x) > sizes[plate].x * 0.5 + 0.02:
			continue
		var height := get_height(plate, at)
		if height > at.y + REACH_UP or not is_nan(best) and height < best:
			continue
		## On a flight one is where its surface is, not where the plumb line meets it.
		var along := (Vector3(at.x, height, at.z) - place.origin).dot(place.basis.z)
		if absf(along) < sizes[plate].y * 0.5 + 0.02:
			best = height
	return best


## Whether a flight comes down to the ground and not to another floor.
func ends_on_the_ground(plate: int) -> bool:
	if kinds[plate] != Kind.STEPS:
		return false
	var climb := places[plate].basis.z
	var foot := places[plate].origin - climb * sizes[plate].y * 0.5
	return is_nan(get_floor(foot - Vector3(climb.x, 0.0, climb.z).normalized() * 0.4 + Vector3.UP * 0.3))


## Where the plumb line through a point meets the plane of a plate.
func get_height(plate: int, at: Vector3) -> float:
	var place := places[plate]
	var up := place.basis.y
	var away := at - place.origin
	return place.origin.y - (away.x * up.x + away.z * up.z) / up.y

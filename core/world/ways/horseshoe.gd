# =============================================================================
# horseshoe.gd — Horseshoe: a deck that binds a few towers of the Glare (docs/glare_plan.md).
#
# Seen from above it is a horseshoe: it runs along the inner side of towers that stand on an
# arc already, and round each of them. The widest gap between them is left open, there one
# flies in; where there is hardly one left it is a ring. DeckPlanner works out the line and what stands on it, WayBuilder gives a deck this wide a hull.
#
# Towers bound by one wear the dress of the Glare (world/city_lights/tower_shell.gd), and go
# on over their old roof.
# =============================================================================
extends RefCounted
class_name Horseshoe

## From here on a deck of the Glare is one.
const LEAST_HALF: float = 8.0
## Of the glass one sees the city through.
const GLASS_HALF: float = 1.7
## Round a bound tower.
const APRON: float = 9.0
## It goes on past the last tower, and ends in a point beyond the railing.
const OVERHANG: float = 34.0

## What there is of them: the file of the deck, its name, how high over the Glare it hangs, half its
## width, the middle of the arc on the map, how far it runs out beyond either end and how blunt (0.5 is
## round, 1 a needle), and the towers with how high the walls of each go, world Y. What comes over that is
## the crown: steps and a mast. Most of them ended below the clouds and go on over their old roof.
## Where the towers stand all round there is no mouth: the deck is a ring.
const SHOES: Array[Dictionary] = [
	{"key": "glare_crown", "title": "GLARE CROWN", "level": WorldSystems.GLARE_LEVEL, "half": 10.5, "middle": HoverMetroSystem.SUMMIT_XZ,
		"prow": 30.0, "blunt": 0.5, "towers": {"cty_001": 3116.0, "cty_002": 3114.0, "cty_003": 2822.0, "cty_004": 2956.0, "cty_005": 2865.0}},
	{"key": "glare_north", "title": "NORTH ARC", "level": 2727.5, "half": 12.5, "middle": Vector2(-10.0, -475.0),
		"prow": 52.0, "blunt": 0.95, "towers": {"cty_176": 2887.0, "cty_110": 2948.0, "cty_041": 2902.0, "cty_029": 2866.0}},
	{"key": "glare_west", "title": "WEST ARC", "level": 2793.5, "half": 15.0, "middle": Vector2(-396.0, 345.0),
		"prow": 22.0, "blunt": 0.28, "towers": {"cty_036": 3018.0, "cty_160": 2949.0, "cty_133": 3060.0, "cty_022": 2976.0}},
	{"key": "glare_south", "title": "SOUTH RING", "level": 2741.5, "half": 10.0, "middle": Vector2(371.0, 387.0), "is_ring": true,
		"prow": 0.0, "blunt": 0.5, "towers": {"cty_016": 2885.0, "cty_034": 2944.0, "cty_149": 2988.0, "cty_035": 2915.0}},
	{"key": "glare_east", "title": "EAST ARC", "level": 2669.5, "half": 11.5, "middle": Vector2(633.0, 195.0),
		"prow": 36.0, "blunt": 0.7, "towers": {"cty_260": 2834.0, "cty_033": 2905.0, "cty_032": 2958.0, "cty_166": 2856.0}},
]
## Steps over the walls: how wide, as a part of the walls, and how high.
const STEPS: Array[Vector2] = [Vector2(0.86, 58.0), Vector2(0.68, 46.0), Vector2(0.48, 34.0), Vector2(0.30, 14.0)]


static func has_hull(way: WayLine) -> bool:
	return way.kind == WayLine.Kind.DECK and way.half_width >= LEAST_HALF and way.points[0].y > WorldSystems.STRATUM_MANIFOLD_TOP


## The entry a tower or the file of a deck belongs to, or nothing.
static func find(what: String) -> Dictionary:
	for shoe in SHOES:
		if shoe["key"] == what or (shoe["towers"] as Dictionary).has(what):
			return shoe
	return {}


static func find_by_title(title: String) -> Dictionary:
	for shoe in SHOES:
		if shoe["title"] == title:
			return shoe
	return {}


## How high the deck round a tower lies, or that of the Glare.
static func get_level(tower: String) -> float:
	return find(tower).get("level", WorldSystems.GLARE_LEVEL)


## How high the walls of a tower go, world Y, or NAN for one that no horseshoe binds.
static func get_walls(tower: String) -> float:
	var shoe := find(tower)
	return NAN if shoe.is_empty() else (shoe["towers"] as Dictionary)[tower]


static func binds(tower: String) -> bool:
	return not is_nan(get_walls(tower))


## Top of the last step, world Y, or NAN.
static func get_roof(tower: String) -> float:
	var roof := get_walls(tower)
	for step in STEPS:
		roof += step.y
	return roof

# =============================================================================
# horseshoe.gd — Horseshoe: a deck that binds a few towers of the Glare (docs/glare_plan.md).
#
# Seen from above it is a horseshoe: it runs along the inner side of towers that stand on an
# arc already, and round each of them. The widest gap between them is left open, there one
# flies in. DeckPlanner works out the line, WayBuilder gives a deck this wide a hull.
#
# Towers bound by one wear the dress of the Glare (world/city_lights/tower_shell.gd), and go
# on over their old roof.
# =============================================================================
extends RefCounted
class_name Horseshoe

## Half as wide as a deck that has a hull and a strip of glass down its middle, metres.
const HALF_WIDTH: float = 10.5
## From here on a deck of the Glare is one.
const LEAST_HALF: float = 8.0
## Of the glass one sees the city through.
const GLASS_HALF: float = 1.7
## Round a bound tower.
const APRON: float = 9.0
## It goes on past the last tower, and ends in a point beyond the railing.
const OVERHANG: float = 34.0
const PROW: float = 30.0

## What there is of them: the file of the deck, its name, the middle of the arc on the map, and the
## towers with how high the walls of each go, world Y. What comes over that is the crown: steps and a mast.
## Most of them ended below the clouds and go on over their old roof. All decks lie at one height, as
## everything does that people of one stratum walk on.
const SHOES: Array[Dictionary] = [
	{"key": "glare_crown", "title": "GLARE CROWN", "middle": HoverMetroSystem.SUMMIT_XZ, "towers": {
		"cty_001": 3116.0, "cty_002": 3114.0, "cty_003": 2822.0, "cty_004": 2956.0, "cty_005": 2865.0}},
	{"key": "glare_north", "title": "NORTH ARC", "middle": Vector2(-10.0, -475.0), "towers": {
		"cty_176": 2887.0, "cty_110": 2948.0, "cty_041": 2882.0, "cty_029": 2836.0}},
	{"key": "glare_west", "title": "WEST ARC", "middle": Vector2(-396.0, 345.0), "towers": {
		"cty_036": 2998.0, "cty_160": 2899.0, "cty_133": 3040.0, "cty_022": 2926.0}},
	{"key": "glare_south", "title": "SOUTH ARC", "middle": Vector2(371.0, 387.0), "towers": {
		"cty_016": 2845.0, "cty_034": 2904.0, "cty_149": 2968.0, "cty_035": 2875.0}},
	{"key": "glare_east", "title": "EAST ARC", "middle": Vector2(633.0, 195.0), "towers": {
		"cty_260": 2834.0, "cty_033": 2925.0, "cty_032": 2988.0, "cty_166": 2856.0}},
]
## Steps over the walls: how wide, as a part of the walls, and how high.
const STEPS: Array[Vector2] = [Vector2(0.86, 58.0), Vector2(0.68, 46.0), Vector2(0.48, 34.0), Vector2(0.30, 14.0)]


static func has_hull(way: WayLine) -> bool:
	return way.kind == WayLine.Kind.DECK and way.half_width >= LEAST_HALF and way.points[0].y > WorldSystems.STRATUM_MANIFOLD_TOP


## How high the walls of a tower go, world Y, or NAN for one that no horseshoe binds.
static func get_walls(tower: String) -> float:
	for shoe in SHOES:
		var towers: Dictionary = shoe["towers"]
		if towers.has(tower):
			return towers[tower]
	return NAN


static func binds(tower: String) -> bool:
	return not is_nan(get_walls(tower))


## Top of the last step, world Y, or NAN.
static func get_roof(tower: String) -> float:
	var roof := get_walls(tower)
	for step in STEPS:
		roof += step.y
	return roof

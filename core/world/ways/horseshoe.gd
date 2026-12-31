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

## Towers of the one round Maruyama, and how high the walls of each go, world Y. What comes over
## that is the crown: steps and a mast. The third ended below the clouds.
const CROWN: Dictionary[String, float] = {
	"cty_001": 3116.0, "cty_002": 3114.0, "cty_003": 2822.0, "cty_004": 2956.0, "cty_005": 2865.0,
}
## Steps over the walls: how wide, as a part of the walls, and how high.
const STEPS: Array[Vector2] = [Vector2(0.86, 58.0), Vector2(0.68, 46.0), Vector2(0.48, 34.0), Vector2(0.30, 14.0)]


static func has_hull(way: WayLine) -> bool:
	return way.kind == WayLine.Kind.DECK and way.half_width >= LEAST_HALF and way.points[0].y > WorldSystems.STRATUM_MANIFOLD_TOP


## Top of the last step, world Y, or NAN for a tower no horseshoe binds.
static func get_roof(tower: String) -> float:
	if not CROWN.has(tower):
		return NAN
	var roof := CROWN[tower]
	for step in STEPS:
		roof += step.y
	return roof

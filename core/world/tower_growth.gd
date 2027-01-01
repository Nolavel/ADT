# =============================================================================
# tower_growth.gd — TowerGrowth: which towers have gone on over their old roof, how high
# and in what shape. Written by tools/way_planner/growth_planner.gd to data/city/growth.tres.
#
# The city fled upwards (docs/three_strata_plan.md): every age built on the shoulders of the
# one before. So nothing below the old roof changes, neither decks nor openings, and what
# grows keeps off everything that passes over it.
# =============================================================================
extends Resource
class_name TowerGrowth

## STEPPED gets narrower twice, TWIN parts in two with a gap one flies through, CROSS has notches
## for corners, WINDOW has an opening through it in the Glare, BLADE leans on one side. BOUND is the plain wall
## under a horseshoe, which brings a dress of its own (TowerShell).
enum Shape { STEPPED, TWIN, CROSS, WINDOW, BLADE, BOUND }

const PATH: String = "res://data/city/growth.tres"
## The upper mass of a tower is that part of its footprint wide (CityLayout), and so is what grows on it.
const UPPER: float = 0.78
## Beyond that wall nothing that grows reaches, metres.
const REACH: float = 5.0

## How high the walls go, world Y. Steps and a mast come over that.
@export var walls: Dictionary[String, float] = {}
@export var shapes: Dictionary[String, int] = {}


func has(tower: String) -> bool:
	return walls.has(tower)

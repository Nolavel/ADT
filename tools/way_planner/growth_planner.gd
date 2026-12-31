# =============================================================================
# growth_planner.gd — GrowthPlanner: the forest of towers (docs/glare_plan.md).
#
# Every tower of the centre and whoever leads a quarter goes up into the Glare, whoever
# stands beside those ends high in the Manifold, the rest stay in the smog. The city keeps its
# hills that way: what was high grows higher. Nobody grows into a way, a tube, a track, a lane
# or a flight, under a horseshoe still to come, or under the head of Maruyama.
#
#   godot --headless --script res://tools/way_planner/plan_growth_cli.gd
# =============================================================================
extends RefCounted
class_name GrowthPlanner

## Of everything that flies or walks from what grows, metres.
const KEEP_OFF: float = 4.0
const CENTRE: float = 650.0
## World Y of the old roof: from here on a tower goes up to the Glare, from here on into the upper Manifold.
const LEADS: float = 1250.0
const FOLLOWS: float = 1000.0
const HIGH_ENOUGH: float = 2650.0
## Tops do not end in the clouds.
const GLARE_WALLS: Vector2 = Vector2(2725.0, 3040.0)
const MANIFOLD_WALLS: Vector2 = Vector2(1800.0, 2330.0)
## Near Maruyama nothing touches its head.
const UNDER_THE_HEAD: float = 360.0
const HEAD_WALLS: float = 2980.0
const TIP: float = 190.0
## That part of the towers of the Glare has a way through.
const FLOWN_THROUGH: float = 0.5
const CELL: float = 100.0

## Towers of the horseshoes still to come, and how high over the Glare their decks lie.
const TO_BE_BOUND: Array[Dictionary] = [
	{"towers": ["cty_035", "cty_149", "cty_034", "cty_016"], "up": 44.0},
	{"towers": ["cty_166", "cty_032", "cty_033", "cty_260"], "up": -6.0},
	{"towers": ["cty_022", "cty_133", "cty_160", "cty_036"], "up": 96.0},
	{"towers": ["cty_029", "cty_041", "cty_110", "cty_176"], "up": 30.0},
]

var _cells: Dictionary[Vector2i, PackedVector3Array] = {}
var _towers: Array[Dictionary] = []


func _init(world: Node3D) -> void:
	var checker := WayChecker.new(world)
	checker.fill_tubes()
	for box in checker.get_boxes():
		_fill(box["place"], box["half"])
	var network := ArteryTraffic.NETWORK
	for flight in network.flights.size():
		var since := 0.0
		while since < network.lengths[flight] - 1:
			_put(network.get_point(flight, since))
			since += 0.2
	for tower in world.find_children("*", "Node3D", true, false):
		if tower.get_meta(&"gbx_kind", "") == "silhouette" and tower.has_node(^"StaticBody3D/Col_TechBand"):
			var size: Vector3 = tower.get_meta(&"gbx_size")
			_towers.append({"id": String(tower.name).trim_suffix("_silhouette"), "at": (tower as Node3D).global_position, "size": size})


func plan() -> TowerGrowth:
	var growth := TowerGrowth.new()
	var stopped := PackedStringArray()
	for tower in _towers:
		var id: String = tower["id"]
		var at: Vector3 = tower["at"]
		var roof := at.y + (tower["size"] as Vector3).y
		if id == "landmark" or Horseshoe.CROWN.has(id) or roof > HIGH_ENOUGH:
			continue
		var wanted := _get_wanted(id, at, roof)
		if is_nan(wanted):
			continue
		if not _is_free(tower, roof - 20.0, wanted + TIP) or _is_under_a_horseshoe(tower) and wanted > WorldSystems.STRATUM_MANIFOLD_TOP:
			stopped.append(id)
			continue
		growth.walls[id] = snappedf(wanted, 1.0)
		growth.shapes[id] = _choose(id, wanted)
	print("[GrowthPlanner] %d towers go on, %d of them into the Glare; %d may not: %s" % [
		growth.walls.size(), growth.walls.values().filter(func(top: float) -> bool: return top > WorldSystems.GLARE_LEVEL).size(),
		stopped.size(), ", ".join(stopped)])
	return growth


## World Y, or NAN for whoever stays.
func _get_wanted(id: String, at: Vector3, roof: float) -> float:
	var dice := RandomNumberGenerator.new()
	dice.seed = ("growth " + id).hash()
	var away := Vector2(at.x, at.z).distance_to(HoverMetroSystem.SUMMIT_XZ)
	for group in TO_BE_BOUND:
		if (group["towers"] as Array).has(id):
			return WorldSystems.GLARE_LEVEL + float(group["up"]) + dice.randf_range(120.0, 210.0)
	if away < UNDER_THE_HEAD:
		return dice.randf_range(2790.0, HEAD_WALLS)
	if away < CENTRE:
		return dice.randf_range(2760.0, GLARE_WALLS.y)
	if roof > LEADS:
		return clampf(lerpf(GLARE_WALLS.x, GLARE_WALLS.y - 60.0, clampf((roof - LEADS) / 1100.0, 0.0, 1.0)) + dice.randf_range(-45.0, 60.0), GLARE_WALLS.x, GLARE_WALLS.y)
	if roof > FOLLOWS:
		return dice.randf_range(MANIFOLD_WALLS.x, MANIFOLD_WALLS.y)
	return NAN


## Towers that will be bound stay whole where the deck goes round them.
func _choose(id: String, top: float) -> int:
	if TO_BE_BOUND.any(func(group: Dictionary) -> bool: return (group["towers"] as Array).has(id)):
		return TowerGrowth.Shape.STEPPED
	var dice := RandomNumberGenerator.new()
	dice.seed = ("shape " + id).hash()
	var throw := dice.randf()
	if top > WorldSystems.GLARE_LEVEL and throw < FLOWN_THROUGH:
		return TowerGrowth.Shape.WINDOW if throw < FLOWN_THROUGH * 0.5 and top > WorldSystems.GLARE_LEVEL + 130.0 else TowerGrowth.Shape.TWIN
	return [TowerGrowth.Shape.STEPPED, TowerGrowth.Shape.STEPPED, TowerGrowth.Shape.CROSS, TowerGrowth.Shape.BLADE][dice.randi() % 4]


func _is_free(tower: Dictionary, from: float, to: float) -> bool:
	var at: Vector3 = tower["at"]
	var reach := (tower["size"] as Vector3).x * 0.5 * TowerGrowth.UPPER + TowerGrowth.REACH + KEEP_OFF
	for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for z in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
			for point in _cells.get(Vector2i(x, z), PackedVector3Array()):
				if point.y > from and point.y < to and absf(point.x - at.x) < reach and absf(point.z - at.z) < reach:
					return false
	return true


## A deck runs along the inner side of its towers, 21 m wide.
func _is_under_a_horseshoe(tower: Dictionary) -> bool:
	var id: String = tower["id"]
	var at := Vector2(tower["at"].x, tower["at"].z)
	for group in TO_BE_BOUND:
		var bound: Array = group["towers"]
		if bound.has(id):
			return false
		var line := PackedVector2Array()
		for other in bound:
			for candidate in _towers:
				if candidate["id"] == other:
					line.append(Vector2(candidate["at"].x, candidate["at"].z))
		var middle := Vector2.ZERO
		for point in line:
			middle += point / line.size()
		for i in line.size():
			line[i] = line[i].move_toward(middle, 38.0)
		## Past the last tower it goes on, and ends in a point.
		line[0] += (line[0] - line[1]).normalized() * (Horseshoe.OVERHANG + Horseshoe.PROW)
		line[-1] += (line[-1] - line[-2]).normalized() * (Horseshoe.OVERHANG + Horseshoe.PROW)
		for i in line.size() - 1:
			if Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]).distance_to(at) < 52.0:
				return true
	return false


func _fill(place: Transform3D, half: Vector3) -> void:
	const EVERY: float = 4.0
	var across := maxi(ceili(half.x / EVERY), 1)
	var along := maxi(ceili(half.z / EVERY), 1)
	for x in range(-across, across + 1):
		for z in range(-along, along + 1):
			_put(place * Vector3(half.x * x / across, 0.0, half.z * z / along))


func _put(point: Vector3) -> void:
	var cell := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
	if not _cells.has(cell):
		_cells[cell] = PackedVector3Array()
	_cells[cell].append(point)

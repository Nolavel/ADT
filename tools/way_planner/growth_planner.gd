# =============================================================================
# growth_planner.gd — GrowthPlanner: the forest of towers (docs/glare_plan.md).
#
# Every tower of the centre and whoever leads a quarter goes up into the Glare, whoever
# stands beside those ends high in the Manifold, the rest stay in the smog. The city keeps its
# hills that way: what was high grows higher. Whom a horseshoe binds is not asked: Horseshoe says how high. Nobody grows into a way, a tube, a track, a lane
# or a flight, into what a horseshoe embraces, or under the head of Maruyama.
#
#   godot --headless --script res://tools/way_planner/plan_growth_cli.gd
# =============================================================================
extends RefCounted
class_name GrowthPlanner

## Of what grows from whoever flies, and from decks, tracks and glass, which stay where they are, metres.
const FROM_FLIERS: float = 4.0
const FROM_THE_REST: float = 0.9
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
## From the middle of a horseshoe, its mouth with it.
const EMBRACED: float = 106.0
const CELL: float = 100.0

var _cells: Dictionary[Vector2i, PackedVector3Array] = {}
var _flown: Dictionary[Vector2i, PackedVector3Array] = {}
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
			_put(_flown, network.get_point(flight, since))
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
		if id == "landmark" or Horseshoe.binds(id) or roof > HIGH_ENOUGH:
			continue
		var wanted := _get_wanted(id, at, roof)
		if is_nan(wanted):
			continue
		if not _is_free(_cells, FROM_THE_REST, tower, roof - 20.0, wanted + TIP) or not _is_free(_flown, FROM_FLIERS, tower, roof - 20.0, wanted + TIP) \
				or _is_embraced(at):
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
	if away < UNDER_THE_HEAD:
		return dice.randf_range(2790.0, HEAD_WALLS)
	if away < CENTRE:
		return dice.randf_range(2760.0, GLARE_WALLS.y)
	if roof > LEADS:
		return clampf(lerpf(GLARE_WALLS.x, GLARE_WALLS.y - 60.0, clampf((roof - LEADS) / 1100.0, 0.0, 1.0)) + dice.randf_range(-45.0, 60.0), GLARE_WALLS.x, GLARE_WALLS.y)
	if roof > FOLLOWS:
		return dice.randf_range(MANIFOLD_WALLS.x, MANIFOLD_WALLS.y)
	return NAN


func _choose(id: String, top: float) -> int:
	var dice := RandomNumberGenerator.new()
	dice.seed = ("shape " + id).hash()
	var throw := dice.randf()
	if top > WorldSystems.GLARE_LEVEL and throw < FLOWN_THROUGH:
		return TowerGrowth.Shape.WINDOW if throw < FLOWN_THROUGH * 0.5 and top > WorldSystems.GLARE_LEVEL + 130.0 else TowerGrowth.Shape.TWIN
	return [TowerGrowth.Shape.STEPPED, TowerGrowth.Shape.STEPPED, TowerGrowth.Shape.CROSS, TowerGrowth.Shape.BLADE][dice.randi() % 4]


func _is_free(cells: Dictionary[Vector2i, PackedVector3Array], keep_off: float, tower: Dictionary, from: float, to: float) -> bool:
	var at: Vector3 = tower["at"]
	var reach := (tower["size"] as Vector3).x * 0.5 * TowerGrowth.UPPER + TowerGrowth.REACH + keep_off
	for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for z in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
			for point in cells.get(Vector2i(x, z), PackedVector3Array()):
				if point.y > from and point.y < to and absf(point.x - at.x) < reach and absf(point.z - at.z) < reach:
					return false
	return true


## What a horseshoe goes round stays empty: from the deck one looks down on the city there.
func _is_embraced(at: Vector3) -> bool:
	return Horseshoe.SHOES.any(func(shoe: Dictionary) -> bool:
			return (shoe["middle"] as Vector2).distance_to(Vector2(at.x, at.z)) < EMBRACED)


func _fill(place: Transform3D, half: Vector3) -> void:
	const EVERY: float = 4.0
	var across := maxi(ceili(half.x / EVERY), 1)
	var along := maxi(ceili(half.z / EVERY), 1)
	for x in range(-across, across + 1):
		for z in range(-along, along + 1):
			_put(_cells, place * Vector3(half.x * x / across, 0.0, half.z * z / along))


func _put(cells: Dictionary[Vector2i, PackedVector3Array], point: Vector3) -> void:
	var cell := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
	if not cells.has(cell):
		cells[cell] = PackedVector3Array()
	cells[cell].append(point)

# =============================================================================
# wall_growth.gd — WallGrowth: what people of the Manifold have hung on the walls round
# their decks because there was no room left inside: rooms on brackets, balconies with
# washing, ducts, tin roofs (docs/manifold_plan.md).
#
# It grows in heaps, thickest near the deck, and leaves signs, doors and the mouths of the
# lanes alone. A few kinds, each a mesh, all of a kind in MultiMeshes by cell (Copies).
# =============================================================================
extends RefCounted
class_name WallGrowth

## Of the wall one of them takes, metres across and up.
const CELL: Vector2 = Vector2(3.7, 3.4)
## How far it goes from the deck, up and down.
const REACH: Vector2 = Vector2(-40.0, 52.0)
const FREE_OVER_DECK: float = 4.9
const FREE_UNDER_DECK: float = -5.0
const SEEN_FROM: float = 620.0
const SHOPS_SEEN_FROM: float = 380.0
## Every kind in so many looks: each look is a draw call for every cell in sight.
const LOOKS: int = 2
## Kinds from here on are shops, one for every trade of NeonSigns.
const SHOPS: int = 10
const TIN: Array[Color] = [Color("5a4a3f"), Color("3d5257"), Color("6b3a26"), Color("4a4f55"), Color("2f4a4a"), Color("70603c")]
const CLOTH: Array[Color] = [Color("8a3b46"), Color("b9a98a"), Color("3f6f7a"), Color("6a4f7e")]
const WARM: Color = Color("ffb668")
const COLD: Color = Color("bfe8ff")
const PINK: Color = Color("ff5fb0")

var _places: Dictionary[int, Array] = {}


## On one wall: `facing` looks out of it, `taken` is where something hangs already, aside and world Y.
func grow(tower: Node3D, facing: Basis, walls: float, taken: Array[Rect2], dice: RandomNumberGenerator) -> void:
	var deck := WorldSystems.MANIFOLD_LEVEL
	var columns := floori((walls - 3.0) / CELL.x)
	## Heaps: where they are thickest on this wall, aside, and how far they spread.
	var heaps: Array[Vector3] = []
	for i in 3:
		heaps.append(Vector3(dice.randf_range(-0.45, 0.45) * walls, dice.randf_range(REACH.x, REACH.y) * dice.randf(), dice.randf_range(7.0, 15.0)))
	for row in range(floori(REACH.x / CELL.y), ceili(REACH.y / CELL.y)):
		var up := row * CELL.y
		if up < FREE_OVER_DECK and up + CELL.y > FREE_UNDER_DECK:
			continue
		var column := 0
		while column < columns:
			var aside := (column + 0.5 - columns * 0.5) * CELL.x
			column += 1
			var thick := 0.0
			for heap in heaps:
				thick = maxf(thick, 1.0 - Vector2(aside - heap.x, (up - heap.y) * 0.8).length() / heap.z)
			if dice.randf() > 0.05 + 0.80 * thick or absf(aside) < 3.4 and up > 0.0 and up < 8.0:
				continue
			var is_wide := column < columns and dice.randf() < 0.24
			var middle := aside + (CELL.x * 0.5 if is_wide else 0.0)
			var here := Rect2(middle - (CELL.x if is_wide else CELL.x * 0.5), deck + up, CELL.x * (2.0 if is_wide else 1.0), CELL.y)
			if taken.any(func(other: Rect2) -> bool: return other.intersects(here)):
				continue
			var kind := 0 if is_wide else 1 + dice.randi() % 5
			var look := kind * LOOKS + dice.randi() % LOOKS
			if not _places.has(look):
				_places[look] = []
			_places[look].append(Transform3D(facing, Vector3(tower.position.x, deck + up, tower.position.z) + facing * Vector3(middle, 0.0, walls * 0.5)))
			if is_wide:
				column += 1


## A shop front, flat on the wall: nobody who walks along may bump into it.
func open_shop(foot: Transform3D, trade: int, look: int) -> void:
	var kind := (SHOPS + trade) * LOOKS + look
	if not _places.has(kind):
		_places[kind] = []
	_places[kind].append(foot)


func get_bounds() -> Array[AABB]:
	var bounds: Array[AABB] = []
	for look in _places:
		for place: Transform3D in _places[look]:
			var wide := CELL.x * (2.0 if look < LOOKS else 1.0)
			bounds.append(place * AABB(Vector3(-wide * 0.5, 0.0, 0.0), Vector3(wide, CELL.y, 2.7)))
	return bounds


func put_up(parent: Node3D) -> int:
	var count := 0
	for look in _places:
		var places: Array[Transform3D] = []
		places.assign(_places[look])
		count += places.size()
		var root := Copies.add(parent, "Growth%d" % look, _make(look / LOOKS, look % LOOKS), places, WaySystem.NIGHT_PAINT, false, 300.0)
		for cell: MultiMeshInstance3D in root.get_children():
			cell.visibility_range_end = SHOPS_SEEN_FROM if look >= SHOPS * LOOKS else SEEN_FROM
	return count


## Its foot on the floor of its cell, +Z out of the wall.
func _make(kind: int, look: int) -> ArrayMesh:
	var made := MassBuilder.new()
	var tin := TIN[(kind * 2 + look * 3) % TIN.size()]
	var dark := tin.darkened(0.45)
	var light := [WARM, COLD, PINK][(kind + look) % 3] as Color
	if kind >= SHOPS:
		_make_shop(made, NeonSigns.COLORS[kind - SHOPS], look)
		return made.get_mesh()
	match kind:
		0: ## A long room on brackets.
			made.box(Vector3(7.0, 2.8, 2.3), Vector3(0.0, 1.6, 1.15), tin)
			made.box(Vector3(7.3, 0.16, 2.7), Vector3(0.0, 3.05, 1.2), dark, Basis(Vector3.RIGHT, 0.07))
			for x: float in [-2.2, 0.0, 2.2]:
				made.lamp(Vector3(1.45, 1.05, 0.06), Vector3(x, 1.85, 2.31), light, 1.5)
				made.box(Vector3(0.08, 1.15, 0.12), Vector3(x, 1.85, 2.34), dark)
			made.box(Vector3(7.1, 0.12, 0.35), Vector3(0.0, 1.18, 2.42), dark)
			for x: float in [-3.1, 3.1]:
				made.box(Vector3(0.18, 0.18, 2.6), Vector3(x, -0.25, 1.0), dark, Basis(Vector3.RIGHT, -0.5))
		1: ## A room.
			made.box(Vector3(3.2, 2.7, 1.8), Vector3(0.0, 1.5, 0.9), tin)
			made.box(Vector3(3.5, 0.14, 2.2), Vector3(0.0, 2.95, 0.95), dark, Basis(Vector3.RIGHT, 0.10))
			made.lamp(Vector3(1.7, 1.1, 0.06), Vector3(-0.35, 1.7, 1.81), light, 1.6)
			made.box(Vector3(0.07, 1.2, 0.12), Vector3(-0.35, 1.7, 1.84), dark)
			made.box(Vector3(0.85, 0.7, 0.55), Vector3(1.0, 0.8, 2.05), Color("8d9290"))
		2: ## A balcony, washing on it.
			made.box(Vector3(3.4, 0.16, 1.6), Vector3(0.0, 0.1, 0.8), dark)
			made.lamp(Vector3(1.0, 2.0, 0.05), Vector3(-0.7, 1.25, 0.04), light, 1.1)
			for y: float in [0.62, 1.12]:
				made.box(Vector3(3.4, 0.06, 0.06), Vector3(0.0, y, 1.55), tin)
			for x: float in [-1.67, -0.55, 0.55, 1.67]:
				made.box(Vector3(0.06, 1.05, 0.06), Vector3(x, 0.6, 1.55), tin)
			for i in 3:
				made.box(Vector3(0.62, 0.95 + 0.2 * i, 0.04), Vector3(-0.9 + i * 0.85, 1.85, 1.35 - 0.2 * i), CLOTH[(i + look) % CLOTH.size()])
			made.box(Vector3(3.3, 0.04, 0.04), Vector3(0.0, 2.45, 1.25), dark)
		3: ## A duct with its fan.
			made.box(Vector3(0.95, 3.4, 0.8), Vector3(-0.8, 1.7, 0.45), tin)
			made.box(Vector3(1.1, 0.2, 0.95), Vector3(-0.8, 0.6, 0.48), dark)
			made.box(Vector3(1.5, 1.4, 0.9), Vector3(0.75, 1.5, 0.45), Color("7c8280"))
			made.box(Vector3(1.1, 1.0, 0.06), Vector3(0.75, 1.5, 0.92), Color("15191b"))
		4: ## A bay with a grille.
			made.box(Vector3(2.4, 2.1, 0.9), Vector3(0.0, 1.5, 0.45), dark)
			made.lamp(Vector3(2.1, 1.6, 0.05), Vector3(0.0, 1.55, 0.91), light, 1.3)
			for i in 6:
				made.box(Vector3(0.05, 1.9, 0.05), Vector3(-1.05 + i * 0.42, 1.55, 1.02), tin)
			made.box(Vector3(2.7, 0.10, 1.3), Vector3(0.0, 2.75, 0.7), tin, Basis(Vector3.RIGHT, 0.22))
		_: ## Boxes on a shelf, a dish.
			made.box(Vector3(3.0, 0.14, 1.3), Vector3(0.0, 0.5, 0.65), dark)
			made.box(Vector3(1.1, 0.9, 0.9), Vector3(-0.8, 1.02, 0.6), tin)
			made.box(Vector3(0.9, 1.3, 0.8), Vector3(0.6, 1.22, 0.55), TIN[(look + 1) % TIN.size()])
			made.box(Vector3(1.3, 1.3, 0.10), Vector3(0.2, 2.5, 1.0), Color("9aa3a3"), Basis(Vector3.RIGHT, -0.55))
			made.lamp(Vector3(0.12, 0.12, 0.12), Vector3(-1.3, 1.75, 1.0), light, 3.0)
	return made.get_mesh()


## A lit window with what they sell before it, a shutter half down, an awning over the heads.
func _make_shop(made: MassBuilder, color: Color, look: int) -> void:
	const WIDE: float = 3.3
	const FLAT: float = 0.13
	const AWNING_AT: float = 2.95
	var tin := TIN[(look * 2 + roundi(color.h * 5.0)) % TIN.size()]
	var dark := tin.darkened(0.55)
	made.box(Vector3(WIDE, 2.85, FLAT), Vector3(0.0, 1.43, FLAT * 0.5), tin)
	var pane := color.lerp(WARM, 0.45)
	if look == 1:
		## Half shut: a counter under a shutter.
		made.lamp(Vector3(2.7, 0.95, 0.03), Vector3(0.0, 1.5, FLAT + 0.01), pane, 1.5)
		for i in 6:
			made.box(Vector3(2.8, 0.10, 0.05), Vector3(0.0, 2.05 + i * 0.13, FLAT + 0.02), dark)
		made.box(Vector3(2.9, 0.08, 0.10), Vector3(0.0, 0.98, FLAT + 0.04), dark)
	else:
		## A window and a door beside it.
		made.lamp(Vector3(1.75, 1.75, 0.03), Vector3(-0.6, 1.62, FLAT + 0.01), pane, 1.3)
		made.lamp(Vector3(0.72, 1.95, 0.03), Vector3(1.05, 1.08, FLAT + 0.01), pane, 0.7)
		made.box(Vector3(0.05, 1.8, 0.05), Vector3(-0.6, 1.62, FLAT + 0.03), dark)
		made.box(Vector3(1.85, 0.07, 0.09), Vector3(-0.6, 0.72, FLAT + 0.03), dark)
	## Shelves, and what stands on them, dark against the light.
	for shelf in 2:
		var up := 1.12 + shelf * 0.52 if look != 1 else 1.12
		if look == 1 and shelf > 0:
			break
		var from := -1.38 if look != 1 else -1.2
		var count := 6 if look != 1 else 9
		made.box(Vector3(count * 0.27, 0.03, 0.04), Vector3(from + count * 0.135 - 0.13, up, FLAT + 0.03), dark)
		for i in count:
			var high := 0.12 + 0.05 * float((i * 7 + shelf * 3 + look * 5) % 5)
			made.box(Vector3(0.17, high, 0.03), Vector3(from + i * 0.27, up + high * 0.5, FLAT + 0.03), dark if (i + look) % 3 > 0 else color.darkened(0.3))
	made.box(Vector3(WIDE + 0.1, 0.07, 1.25), Vector3(0.0, AWNING_AT, 0.62), color.darkened(0.55) if look == 0 else tin, Basis(Vector3.RIGHT, 0.13))
	made.lamp(Vector3(WIDE, 0.05, 0.05), Vector3(0.0, AWNING_AT - 0.10, 1.2), color, 3.0)

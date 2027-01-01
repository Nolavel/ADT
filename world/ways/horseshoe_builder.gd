# =============================================================================
# horseshoe_builder.gd — HorseshoeBuilder: what stands on the decks of the horseshoes and ties
# them to their towers (Horseshoe, docs/glare_plan.md). DeckPlanner says where.
#
#   Halls      glass, warm inside, on floors beside the deck. People meet there.
#   Balconies  over what the horseshoe embraces: a rail of glass, a bench, the city below.
#   Ribs       rise at the inner edge by every tower and reach over the deck to its wall.
#   Doors      a gate of light up the wall over every door that looks at the deck.
#   Galleries  closed bridges from tower to tower, over all of it.
# =============================================================================
extends RefCounted
class_name HorseshoeBuilder

const WHITE: Color = Color("eef1f3")
const SHADE: Color = Color("aab4bc")
const STEEL: Color = Color("5b6876")
const WARM: Color = Color("ffd9a6")
const COLD: Color = Color("dcebff")
## Of a window by day, when nobody has put the light on.
const PALE: Color = Color("9db4c6")
const DETAIL_RANGE: float = 1500.0

## What stands in the halls and serves, once they are built.
var halls: Array[GlareHall] = []

var _plan: HorseshoePlan


func _init(plan: HorseshoePlan) -> void:
	_plan = plan


func build(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Horseshoes"
	parent.add_child(root)
	var body := StaticBody3D.new()
	body.name = "Walls"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	root.add_child(body)
	for look in 2:
		var hall := MassBuilder.new()
		_make_hall(hall, look)
		for i in range(look, _plan.halls.size(), 2):
			_put(root, body, hall, _plan.halls[i])
			var serves := GlareHall.new(look as GlareHall.Look)
			serves.transform = _plan.halls[i]
			halls.append(serves)
			root.add_child(serves)
	var balcony := MassBuilder.new()
	_make_balcony(balcony)
	for place in _plan.balconies:
		_put(root, body, balcony, place)
	for i in range(0, _plan.galleries.size(), 2):
		_add_gallery(root, body, _plan.galleries[i], _plan.galleries[i + 1])
	var spans: Dictionary[float, Array] = {}
	for i in _plan.ribs.size():
		spans.get_or_add(_plan.rib_spans[i], []).append(_plan.ribs[i])
	for span in spans:
		var rib := MassBuilder.new()
		_make_rib(rib, span)
		var places: Array[Transform3D] = []
		places.assign(spans[span])
		Copies.add(root, "Ribs%d" % roundi(span * 10.0), rib.get_mesh(), places, WaySystem.NIGHT_PAINT, true)
		for place in places:
			for solid in rib.get_solids():
				_stand(body, place * (solid["at"] as Transform3D), (solid["shape"] as BoxShape3D).size, Vector3.ZERO)
	var door := MassBuilder.new()
	_make_lit_door(door)
	Copies.add(root, "LitDoors", door.get_mesh(), _plan.lit_doors, WaySystem.NIGHT_PAINT)


## Where people stop: before the glass of a hall, and at the rail of a balcony. +Z away from what they look at.
func get_fronts() -> Array[Transform3D]:
	var fronts: Array[Transform3D] = []
	for hall in _plan.halls:
		for x: float in [-10.0, -3.5, 3.5, 10.0]:
			fronts.append(hall * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, HALL_FRONT)))
		## And inside, along the glass, looking at the others.
		for x: float in [-12.0, 0.0, 12.0]:
			fronts.append(hall * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.0, HALL_FRONT - 0.1)))
	for balcony in _plan.balconies:
		for x: float in [-6.0, 0.0, 6.0]:
			fronts.append(balcony * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, -DeckPlanner.BALCONY.y * 0.5 - 0.1)))
	return fronts


func _put(root: Node3D, body: StaticBody3D, what: MassBuilder, place: Transform3D) -> void:
	var node := Node3D.new()
	node.transform = place
	root.add_child(node)
	var shown := what.furnish(node)
	shown.visibility_range_end = DETAIL_RANGE
	shown.set_surface_override_material(0, WaySystem.NIGHT_PAINT)
	for solid in what.get_solids():
		_stand(body, place * (solid["at"] as Transform3D), (solid["shape"] as BoxShape3D).size, Vector3.ZERO)


func _stand(body: StaticBody3D, place: Transform3D, size: Vector3, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = place * Transform3D(Basis.IDENTITY, at)
	body.add_child(collider)


# -- What they are ----------------------------------------------------------

## The glass towards the deck, seen from the middle of the floor.
const HALL_FRONT: float = 1.6
## Which of its nine bays are open.
const HALL_WAYS_IN: Array[int] = [2, 6]


## +Z towards the deck. It leaves the floor before it free to walk.
func _make_hall(made: MassBuilder, look: int) -> void:
	const LONG: float = 27.0
	const BACK: float = -4.6
	const HIGH: float = 6.4
	var deep := HALL_FRONT - BACK
	var middle := (HALL_FRONT + BACK) * 0.5
	made.box(Vector3(LONG, 0.04, deep), Vector3(0.0, 0.02, middle), Color("6b5a49"))
	## A light inside, and before it what one makes out through the glass.
	for i in 9:
		made.lamp(Vector3(0.34, HIGH - 1.3, 0.12), Vector3((i - 4.0) * LONG / 9.0, HIGH * 0.5, BACK + 0.2), Color("d8c3a4"), 2.6)
	made.pane(Vector3(LONG, HIGH - 0.5, 0.05), Vector3(0.0, (HIGH - 0.5) * 0.5, BACK))
	made.lamp(Vector3(LONG - 3.0, 0.08, 1.2), Vector3(0.0, HIGH - 0.45, middle), WARM, 3.2)
	if look == 0:
		## Tables.
		for table in GlareHall.get_tables():
			made.block(Vector3(1.4, 0.06, 1.0), table + Vector3.UP * (GlareHall.TABLE_TOP - 0.03), Color("3a2f28"))
			made.block(Vector3(0.16, GlareHall.TABLE_TOP, 0.16), table + Vector3.UP * GlareHall.TABLE_TOP * 0.5, Color("3a2f28"))
			made.box(Vector3(0.06, 0.14, 0.06), table + Vector3(0.1, GlareHall.TABLE_TOP + 0.07, 0.3), Color("cfe4ea"))
			made.lamp(Vector3(0.24, 0.34, 0.24), table + Vector3.UP * (HIGH - 2.4), WARM, 4.0)
			for side: float in [-1.0, 1.0]:
				var chair := table + Vector3(side * GlareHall.CHAIR_FROM_TABLE, 0.0, 0.0)
				made.box(Vector3(0.52, 0.1, 0.52), chair + Vector3.UP * (GlareHall.SEAT - 0.05), Color("8a4f3b"))
				made.box(Vector3(0.1, GlareHall.SEAT, 0.1), chair + Vector3.UP * GlareHall.SEAT * 0.5, Color("3a2f28"))
				made.block(Vector3(0.08, 0.62, 0.52), chair + Vector3(side * 0.3, GlareHall.SEAT + 0.24, 0.0), Color("8a4f3b"))
	else:
		## A long counter and what stands behind it.
		made.block(Vector3(17.0, 1.1, 0.8), Vector3(-2.0, 0.6, middle - 0.4), Color("dfe4e8"))
		made.box(Vector3(17.2, 0.08, 1.0), Vector3(-2.0, 1.18, middle - 0.4), Color("3a4652"))
		made.block(Vector3(20.0, 0.95, 0.5), Vector3(-2.0, 0.48, BACK + 0.6), Color("3a4652"))
		for i in 26:
			var tall := 0.22 + 0.14 * ((i * 5) % 4)
			made.box(Vector3(0.16 + 0.14 * (i % 3), tall, 0.2), Vector3(-11.4 + i * 0.75, 0.95 + tall * 0.5, BACK + 0.6), [Color("39505f"), Color("b98a54"), Color("cfe4ea")][i % 3])
		for sofa in GlareHall.SOFAS:
			made.box(Vector3(2.4, GlareHall.SEAT, 0.9), sofa + Vector3(0.0, GlareHall.SEAT * 0.5, 0.0), Color("8a4f3b"))
			made.block(Vector3(2.4, 1.05, 0.24), sofa + Vector3(0.0, 0.53, -0.5), Color("7a4433"))
			for side: float in [-1.0, 0.0, 1.0]:
				made.box(Vector3(0.14, 0.66, 0.9), sofa + Vector3(side * 1.2, 0.33, 0.0), Color("7a4433"))
	## Glass all round, held by fins, and two ways in.
	const BAY: float = LONG / 9.0
	const TALL: float = HIGH - 0.5
	for i in 9:
		var x := (i - 4.0) * BAY
		if HALL_WAYS_IN.has(i):
			made.pane(Vector3(BAY, TALL - 3.0, 0.05), Vector3(x, 3.0 + (TALL - 3.0) * 0.5, HALL_FRONT))
			made.box(Vector3(BAY, 0.16, 0.5), Vector3(x, 3.0, HALL_FRONT + 0.1), WHITE)
			continue
		made.pane(Vector3(BAY, TALL, 0.05), Vector3(x, TALL * 0.5, HALL_FRONT))
		made.solid(Vector3(BAY, TALL, 0.2), Vector3(x, TALL * 0.5, HALL_FRONT))
	made.solid(Vector3(LONG, TALL, 0.3), Vector3(0.0, TALL * 0.5, BACK))
	made.solid(Vector3(LONG + 3.0, 0.8, deep + 3.0), Vector3(0.0, HIGH + 0.5, middle))
	for side: float in [-1.0, 1.0]:
		made.pane(Vector3(0.05, TALL, deep), Vector3(side * LONG * 0.5, TALL * 0.5, middle))
		made.solid(Vector3(0.2, TALL, deep), Vector3(side * LONG * 0.5, TALL * 0.5, middle))
	for i in 10:
		var x := (i - 4.5) * LONG / 9.0
		made.box(Vector3(0.16, HIGH + 0.4, 0.55), Vector3(x, (HIGH + 0.4) * 0.5, HALL_FRONT + 0.12), WHITE)
		made.box(Vector3(0.16, HIGH, 0.3), Vector3(x, HIGH * 0.5, BACK), WHITE)
	## The roof hangs over on every side and rises towards the void.
	for layer in 3:
		made.box(Vector3(LONG + 5.0 - layer * 3.4, 0.32, deep + 4.6 - layer * 2.0), Vector3(0.0, HIGH + 0.2 + layer * 0.5, middle - 0.3 * layer), WHITE if layer != 1 else SHADE,
				Basis(Vector3.RIGHT, 0.045))
	made.lamp(Vector3(LONG + 3.6, 0.06, 0.10), Vector3(0.0, HIGH - 0.12, HALL_FRONT + 2.0), COLD, 3.0)
	## Under the floor a keel.
	for layer in 3:
		made.box(Vector3(29.0 - layer * 7.0, 1.1, 9.0 - layer * 2.2), Vector3(0.0, -1.7 - layer * 1.05, 0.0), WHITE if layer != 1 else SHADE)
	made.lamp(Vector3(20.0, 0.4, 8.6), Vector3(0.0, -2.3, 0.0), COLD, 1.6)


func _make_balcony(made: MassBuilder) -> void:
	var half := DeckPlanner.BALCONY * 0.5
	made.pane(Vector3(half.x * 2.0 - 0.3, 1.2, 0.05), Vector3(0.0, 0.62, -half.y + 0.22))
	for side: float in [-1.0, 1.0]:
		made.block(Vector3(5.2, 0.46, 0.7), Vector3(side * 4.4, 0.23, 0.6), WHITE)
		made.box(Vector3(5.2, 0.7, 0.14), Vector3(side * 4.4, 0.75, 0.98), SHADE, Basis(Vector3.RIGHT, 0.18))
		made.lamp(Vector3(5.0, 0.05, 0.6), Vector3(side * 4.4, 0.02, 0.6), COLD, 1.8)
	for layer in 3:
		made.box(Vector3(half.x * 2.0 - 0.4 - layer * 4.4, 0.8, half.y * 2.0 - 0.6 - layer * 1.6), Vector3(0.0, -1.5 - layer * 0.75, 0.6 * layer), WHITE if layer != 1 else SHADE)
	made.lamp(Vector3(half.x * 2.0 - 5.0, 0.2, half.y * 2.0 - 2.0), Vector3(0.0, -1.95, 0.6), COLD, 1.4)


const RIB_PIECES: int = 8
const RIB_FOOT: float = -1.4


## How it goes at a part of its length: Z over the deck, and up. Steep first, then nearly level, and behind the
## railing until it is over the heads.
static func _get_rib(span: float, part: float) -> Vector2:
	const BEHIND: float = 0.75
	return Vector2(-BEHIND + (span + 0.4 + BEHIND) * pow(part, 2.3), RIB_FOOT + 14.2 * (1.0 - pow(1.0 - part, 2.4)))


## From its foot up, over the deck, and out into a point: seven lengths, each thinner. Between two ribs lie blades.
func _make_rib(made: MassBuilder, span: float) -> void:
	const APART: float = 6.0
	var line: Array[Vector2] = []
	for i in RIB_PIECES + 1:
		line.append(_get_rib(span, float(i) / RIB_PIECES))
	for i in range(0, RIB_PIECES, 2):
		## Solid in fewer pieces than one sees.
		var along := line[i + 2] - line[i]
		made.solid(Vector3(0.5, 0.9, along.length()), Vector3(0.0, (line[i].y + line[i + 2].y) * 0.5, (line[i].x + line[i + 2].x) * 0.5), Basis(Vector3.RIGHT, -atan2(along.y, along.x)))
	for i in RIB_PIECES:
		var a := line[i]
		var b := line[i + 1]
		var along := b - a
		var thick := lerpf(1.15, 0.28, float(i) / RIB_PIECES)
		var turn := Basis(Vector3.RIGHT, -atan2(along.y, along.x))
		made.box(Vector3(0.42, thick, along.length() + 0.12), Vector3(0.0, (a.y + b.y) * 0.5, (a.x + b.x) * 0.5), WHITE, turn)
		if i >= 3:
			for k in 2:
				var at := a.lerp(b, 0.28 + 0.48 * k)
				made.box(Vector3(APART * 0.98, 0.07, along.length() * 0.27), Vector3(0.0, at.y + thick * 0.3, at.x), WHITE if (i + k) % 3 > 0 else SHADE, turn * Basis(Vector3.RIGHT, 0.22))
		if i == 4 or i == 6:
			made.lamp(Vector3(0.12, 0.08, along.length() * 0.8), Vector3(0.0, (a.y + b.y) * 0.5 - thick * 0.55, (a.x + b.x) * 0.5), COLD, 3.4, turn)


## On the wall over a door. Nobody bumps into it: it begins over their heads.
func _make_lit_door(made: MassBuilder) -> void:
	const FROM: float = 5.4
	const HIGH: float = 34.0
	for x: float in [-1.0, 1.0]:
		made.lamp(Vector3(1.5, HIGH, 0.10), Vector3(x * 1.15, FROM + HIGH * 0.5, 0.16), COLD, 2.2)
		for i in 2:
			made.box(Vector3(0.7, HIGH + 7.0 - i * 9.0, 1.7 - i * 0.6), Vector3(x * (2.7 + i * 1.5), FROM + (HIGH + 7.0 - i * 9.0) * 0.5, 0.6), WHITE if i == 0 else SHADE)
	made.box(Vector3(0.5, HIGH + 11.0, 2.0), Vector3(0.0, FROM + (HIGH + 11.0) * 0.5, 0.7), WHITE)
	## The blade over the door.
	for layer in 2:
		made.box(Vector3(9.0 - layer * 1.6, 0.35, 6.4 - layer * 1.6), Vector3(0.0, FROM - 0.25 + layer * 0.4, 3.1 - layer * 0.6), WHITE if layer == 0 else SHADE, Basis(Vector3.RIGHT, -0.05))
	made.lamp(Vector3(7.8, 0.06, 5.0), Vector3(0.0, FROM - 0.46, 3.0), WARM, 2.4, Basis(Vector3.RIGHT, -0.05))


func _add_gallery(root: Node3D, body: StaticBody3D, from: Vector3, to: Vector3) -> void:
	const WIDE: float = 5.0
	const HIGH: float = 5.2
	const BAY: float = 6.5
	var made := MassBuilder.new()
	var long := from.distance_to(to)
	var place := Transform3D(Basis.looking_at(from.direction_to(to), Vector3.UP), (from + to) * 0.5)
	made.box(Vector3(WIDE, 0.7, long), Vector3(0.0, -HIGH * 0.5, 0.0), WHITE)
	made.box(Vector3(WIDE + 0.8, 0.5, long), Vector3(0.0, HIGH * 0.5, 0.0), WHITE)
	made.box(Vector3(WIDE - 2.4, 0.4, long), Vector3(0.0, HIGH * 0.5 + 0.4, 0.0), SHADE)
	made.box(Vector3(WIDE - 0.9, HIGH - 0.6, long - 0.2), Vector3.ZERO, Color("2b3540"))
	var bays := maxi(roundi(long / BAY), 2)
	for side: float in [-1.0, 1.0]:
		for i in bays * 2:
			## Not every room has its light on.
			var is_lit := (i * 7 + bays * 3 + int(side)) % 5 > 1
			made.lamp(Vector3(0.06, HIGH - 2.3, long / bays * 0.5 - 0.5), Vector3(side * (WIDE * 0.5 - 0.40), 0.2, ((i + 0.5) / (bays * 2.0) - 0.5) * long),
					PALE if i % 3 > 0 else Color("b9c3c9"), 1.7 if is_lit else 0.25)
		for i in bays + 1:
			made.box(Vector3(0.45, HIGH, 0.4), Vector3(side * (WIDE * 0.5 - 0.2), 0.0, (float(i) / bays - 0.5) * long), WHITE)
		## A string under it, deepest in the middle.
		for i in bays:
			var t := (i + 0.5) / bays
			var sag := 7.0 * (1.0 - pow(2.0 * t - 1.0, 2.0))
			made.box(Vector3(0.28, 0.28, long / bays + 0.1), Vector3(side * 1.2, -HIGH * 0.5 - 0.4 - sag, (t - 0.5) * long), STEEL,
					Basis(Vector3.RIGHT, atan(7.0 * -4.0 * (2.0 * t - 1.0) / long)))
			if i % 2 == 1:
				made.box(Vector3(0.16, sag, 0.16), Vector3(side * 1.2, -HIGH * 0.5 - 0.4 - sag * 0.5, (t - 0.5) * long), STEEL)
	var node := Node3D.new()
	node.transform = place
	root.add_child(node)
	made.furnish(node).set_surface_override_material(0, WaySystem.NIGHT_PAINT)
	_stand(body, place, Vector3(WIDE + 0.4, HIGH + 0.8, long), Vector3.ZERO)

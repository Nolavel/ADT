# =============================================================================
# room_kit.gd — RoomKit: what is behind a door, by kind: how large, what stands in it, where one can look, lie and be.
#
# Six kinds and one way to draw them. Everything is measured from the sill: -Z is into the room, the door is in
# the wall at z = 0. A kind is drawn once for each look of it and shared by all the doors that have it.
# Rough on purpose: what one can do in there comes first (docs/architecture/rooms.md).
# =============================================================================
extends RefCounted
class_name RoomKit

enum Kind { STORES, FLAT, DEN, WORKSHOP, OFFICE, RESIDENCE }


class Plan:
	var size: Vector3
	var walls: Color
	var floor: Color
	var accent: Color
	## Where one can look for something, on the floor before it, -Z towards it.
	var drawers: Array[Transform3D] = []
	## Where one can lie down, or IDENTITY.
	var bed: Transform3D = Transform3D.IDENTITY
	## Where people are, and how they look: +Z is where.
	var people: Array[Transform3D] = []
	## Light: where, how far, which.
	var lamps: Array[Vector4] = []
	var glow: Color
	var made := MassBuilder.new()
	var fire: Vector3 = Vector3.INF


const TITLES: Array[String] = ["STORES", "FLAT", "DEN", "WORKSHOP", "OFFICE", "RESIDENCE"]
const LOOKS: int = 3
const WALL: float = 0.12
const DOOR: Vector2 = Vector2(1.3, 2.2)

const STEEL: Color = Color("3d474f")
const DARK: Color = Color("20272c")
const RUST: Color = Color("7a4631")
const WOOD: Color = Color("6e5038")
const SACK: Color = Color("8a7a5c")
const PAPER: Color = Color("c7baa1")
const WARM: Color = Color("ffb061")
const COLD: Color = Color("cfe6ea")
const ICE: Color = Color("8ce5df")
const SIZES: Array[Vector3] = [
	Vector3(3.8, 2.5, 4.2), Vector3(5.4, 2.6, 5.8), Vector3(6.2, 2.6, 6.0),
	Vector3(7.4, 3.3, 6.6), Vector3(6.6, 2.9, 5.8), Vector3(9.0, 3.5, 7.6),
]
const WALLS: Array[Array] = [
	[Color("4a4f50"), Color("54483d"), Color("3f4a46")],
	[Color("6a5a49"), Color("4f5c5a"), Color("6b4a42")],
	[Color("4b3a36"), Color("3a3f4a"), Color("50452f")],
	[Color("4c5458"), Color("5a4c40"), Color("46505a")],
	[Color("7b8084"), Color("6f7a7c"), Color("86807a")],
	[Color("d8d5cd"), Color("c9d2d4"), Color("dccfc4")],
]

static var _plans: Dictionary[Vector2i, Plan] = {}


static func get_plan(kind: Kind, look: int) -> Plan:
	var key := Vector2i(kind, look % LOOKS)
	if not _plans.has(key):
		var plan := Plan.new()
		plan.size = SIZES[kind]
		plan.walls = WALLS[kind][key.y]
		plan.floor = plan.walls.darkened(0.45) if kind != Kind.RESIDENCE else Color("b9b2a6")
		plan.accent = [Color("a44531"), Color("386064"), Color("8a7a52")][key.y]
		plan.glow = WARM if kind in [Kind.STORES, Kind.FLAT, Kind.DEN] else COLD
		_draw_shell(plan)
		match kind:
			Kind.STORES: _draw_stores(plan)
			Kind.FLAT: _draw_flat(plan)
			Kind.DEN: _draw_den(plan)
			Kind.WORKSHOP: _draw_workshop(plan)
			Kind.OFFICE: _draw_office(plan)
			Kind.RESIDENCE: _draw_residence(plan)
		_plans[key] = plan
	return _plans[key]


static func _draw_shell(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	var half := s.x * 0.5
	var beside := (s.x - DOOR.x) * 0.5
	m.block(Vector3(s.x + 0.4, 0.3, s.z + 0.4), Vector3(0.0, -0.15, -s.z * 0.5), plan.floor)
	m.block(Vector3(s.x + 0.4, 0.3, s.z + 0.4), Vector3(0.0, s.y + 0.15, -s.z * 0.5), plan.walls.darkened(0.3))
	m.block(Vector3(s.x + 0.4, s.y, 0.2), Vector3(0.0, s.y * 0.5, -s.z - 0.1), plan.walls)
	for side: float in [-1.0, 1.0]:
		m.block(Vector3(0.2, s.y, s.z), Vector3(side * (half + 0.1), s.y * 0.5, -s.z * 0.5), plan.walls)
		m.block(Vector3(beside, s.y, 0.2), Vector3(side * (DOOR.x + beside) * 0.5, s.y * 0.5, 0.1), plan.walls)
		m.box(Vector3(0.09, DOOR.y, 0.12), Vector3(side * (DOOR.x * 0.5 - 0.02), DOOR.y * 0.5, 0.02), DARK)
		m.box(Vector3(0.05, 0.12, s.z), Vector3(side * (half - 0.025), 0.06, -s.z * 0.5), plan.walls.darkened(0.4))
	m.box(Vector3(DOOR.x, s.y - DOOR.y, 0.2), Vector3(0.0, (s.y + DOOR.y) * 0.5, 0.1), plan.walls)
	## The door he came by, shut behind him, with the light of the street round it.
	m.block(Vector3(DOOR.x, DOOR.y, 0.08), Vector3(0.0, DOOR.y * 0.5, 0.08), STEEL)
	m.box(Vector3(0.05, 0.3, 0.06), Vector3(0.48, 1.05, 0.02), PAPER)
	m.lamp(Vector3(DOOR.x - 0.1, 0.03, 0.02), Vector3(0.0, 0.02, 0.035), WARM, 2.5)
	m.lamp(Vector3(0.5, 0.06, 0.05), Vector3(0.0, DOOR.y + 0.14, -0.02), WARM, 3.0)


static func _hang_lamp(plan: Plan, at: Vector3, reach: float, energy: float) -> void:
	plan.made.box(Vector3(0.02, plan.size.y - at.y, 0.02), Vector3(at.x, (plan.size.y + at.y) * 0.5, at.z), DARK)
	plan.made.lamp(Vector3(0.24, 0.07, 0.24), at, plan.glow, 5.0)
	plan.lamps.append(Vector4(at.x, at.y - 0.15, at.z, reach))


static func _shelf(plan: Plan, at: Vector3, wide: float, yaw: float, boards: int = 3) -> void:
	var m := plan.made
	m.frame = Transform3D(Basis(Vector3.UP, yaw), at)
	for i in boards:
		var up := 0.35 + i * 0.58
		m.box(Vector3(wide, 0.04, 0.42), Vector3(0.0, up, 0.0), RUST)
		for k in floori(wide / 0.34):
			var tall := 0.12 + 0.1 * ((k * 2 + i * 3) % 3)
			m.box(Vector3(0.25, tall, 0.28), Vector3(-wide * 0.5 + 0.22 + k * 0.34, up + 0.02 + tall * 0.5, 0.0),
					[SACK, DARK, plan.accent, STEEL][(k + i) % 4])
	for side: float in [-1.0, 1.0]:
		m.box(Vector3(0.05, 0.35 + (boards - 1) * 0.58, 0.42), Vector3(side * wide * 0.5, 0.17 + (boards - 1) * 0.29, 0.0), DARK)
	m.solid(Vector3(wide, 1.6, 0.44), Vector3(0.0, 0.8, 0.0))
	m.frame = Transform3D.IDENTITY
	_add_drawer(plan, at, yaw, 0.62)


## One stands that far before it.
static func _add_drawer(plan: Plan, at: Vector3, yaw: float, before: float) -> void:
	plan.drawers.append(Transform3D(Basis(Vector3.UP, yaw), at + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, before)))


static func _chest(plan: Plan, at: Vector3, yaw: float, size: Vector3, color: Color) -> void:
	var m := plan.made
	m.frame = Transform3D(Basis(Vector3.UP, yaw), at)
	m.block(size, Vector3.UP * size.y * 0.5, color)
	for i in 3:
		m.box(Vector3(size.x - 0.08, size.y / 3.0 - 0.05, 0.02), Vector3(0.0, size.y * (i + 0.5) / 3.0, size.z * 0.5 + 0.008), color.lightened(0.12))
		m.box(Vector3(0.16, 0.03, 0.03), Vector3(0.0, size.y * (i + 0.5) / 3.0, size.z * 0.5 + 0.03), DARK)
	m.frame = Transform3D.IDENTITY
	_add_drawer(plan, at, yaw, size.z * 0.5 + 0.5)


static func _table(plan: Plan, at: Vector3, size: Vector3, top: Color) -> void:
	var m := plan.made
	m.block(Vector3(size.x, 0.06, size.z), at + Vector3.UP * size.y, top)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			m.box(Vector3(0.06, size.y, 0.06), at + Vector3(x * (size.x * 0.5 - 0.06), size.y * 0.5, z * (size.z * 0.5 - 0.06)), DARK)
	m.solid(Vector3(size.x, size.y, size.z), at + Vector3.UP * size.y * 0.5)


static func _bed(plan: Plan, at: Vector3, size: Vector3, sheet: Color) -> void:
	var m := plan.made
	m.block(Vector3(size.x, size.y * 0.6, size.z), at + Vector3.UP * size.y * 0.3, WOOD)
	m.box(Vector3(size.x - 0.06, size.y * 0.4, size.z - 0.06), at + Vector3.UP * size.y * 0.8, sheet)
	m.box(Vector3(size.x - 0.3, 0.12, 0.34), at + Vector3(0.0, size.y + 0.05, -size.z * 0.5 + 0.28), PAPER)
	m.box(Vector3(size.x, 0.05, size.z * 0.55), at + Vector3(0.0, size.y + 0.02, size.z * 0.2), plan.accent)
	plan.bed = Transform3D(Basis.IDENTITY, at + Vector3(0.0, size.y, 0.0))


static func _drum(plan: Plan, at: Vector3, color: Color) -> void:
	var m := plan.made
	m.frame = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at)
	m.prism(MassBuilder.get_ring(0.27), 0.0, 0.8, color)
	m.prism(MassBuilder.get_ring(0.28), 0.36, 0.43, DARK)
	m.frame = Transform3D.IDENTITY
	m.solid(Vector3(0.5, 0.8, 0.5), at + Vector3.UP * 0.4)


static func _stand(plan: Plan, at: Vector3, yaw: float) -> void:
	plan.people.append(Transform3D(Basis(Vector3.UP, yaw), at))


# -- The kinds ----------------------------------------------------------------

## What a house needs and nobody looks at. Somebody who has been beaten is put down here.
static func _draw_stores(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	_shelf(plan, Vector3(-0.7, 0.0, -s.z + 0.26), 2.0, 0.0)
	m.block(Vector3(0.7, 1.05, 0.32), Vector3(1.35, 1.45, -s.z + 0.17), DARK)
	m.lamp(Vector3(0.05, 0.05, 0.02), Vector3(1.15, 1.8, -s.z + 0.34), Color("ff5a3c"), 2.4)
	for x: float in [1.15, 1.35, 1.55]:
		m.box(Vector3(0.08, s.y - 1.97, 0.08), Vector3(x, (s.y + 1.97) * 0.5, -s.z + 0.2), RUST)
		m.box(Vector3(0.08, 0.92, 0.08), Vector3(x, 0.46, -s.z + 0.16), RUST)
	m.box(Vector3(0.16, 0.16, s.z), Vector3(s.x * 0.5 - 0.14, s.y - 0.24, -s.z * 0.5), RUST)
	m.box(Vector3(0.1, 0.1, s.z), Vector3(s.x * 0.5 - 0.32, s.y - 0.2, -s.z * 0.5), STEEL)
	_drum(plan, Vector3(s.x * 0.5 - 0.36, 0.0, -0.95), RUST.darkened(0.15))
	_drum(plan, Vector3(s.x * 0.5 - 0.38, 0.0, -1.55), plan.accent.darkened(0.3))
	for i in 4:
		m.box(Vector3(0.95, 0.16, 1.7 - i * 0.12), Vector3(-s.x * 0.5 + 0.56, 0.08 + (i % 2) * 0.15, -1.45 - (i / 2) * 0.1), SACK.darkened(0.1 * i), Basis(Vector3.UP, 0.05 * i))
	plan.bed = Transform3D(Basis.IDENTITY, Vector3(-s.x * 0.5 + 0.6, 0.32, -1.45))
	_hang_lamp(plan, Vector3(0.1, s.y - 0.35, -1.9), 5.0, 1.0)


static func _draw_flat(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	_bed(plan, Vector3(-s.x * 0.5 + 0.75, 0.0, -s.z + 1.15), Vector3(1.1, 0.46, 2.0), Color("9a8f7c"))
	_chest(plan, Vector3(0.7, 0.0, -s.z + 0.28), 0.0, Vector3(1.1, 0.95, 0.46), WOOD)
	_chest(plan, Vector3(s.x * 0.5 - 0.3, 0.0, -s.z + 1.7), -PI * 0.5, Vector3(0.9, 1.7, 0.5), WOOD.darkened(0.2))
	## A corner to cook in, and a table for one.
	m.block(Vector3(0.62, 0.9, 1.9), Vector3(s.x * 0.5 - 0.31, 0.45, -1.45), STEEL)
	m.box(Vector3(0.66, 0.05, 1.96), Vector3(s.x * 0.5 - 0.31, 0.92, -1.45), DARK)
	m.lamp(Vector3(0.2, 0.02, 0.2), Vector3(s.x * 0.5 - 0.3, 0.95, -1.9), Color("ff8a3c"), 2.0)
	_table(plan, Vector3(-0.4, 0.0, -2.2), Vector3(0.9, 0.74, 0.7), WOOD)
	m.box(Vector3(0.16, 0.06, 0.16), Vector3(-0.3, 0.8, -2.2), PAPER)
	m.block(Vector3(0.42, 0.45, 0.42), Vector3(-0.4, 0.22, -1.5), plan.accent)
	m.box(Vector3(2.2, 0.01, 1.7), Vector3(-0.3, 0.008, -2.2), plan.accent.darkened(0.35))
	## A window that is not one: what the city gives instead.
	m.box(Vector3(0.05, 1.0, 1.5), Vector3(-s.x * 0.5 + 0.03, 1.55, -2.0), DARK)
	m.lamp(Vector3(0.02, 0.86, 1.36), Vector3(-s.x * 0.5 + 0.06, 1.55, -2.0), plan.accent.lightened(0.3), 0.9)
	_stand(plan, Vector3(0.55, 0.0, -2.9), 0.3)
	_hang_lamp(plan, Vector3(-0.2, s.y - 0.55, -2.3), 7.0, 1.1)


## Whoever has no door of their own has this one.
static func _draw_den(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	plan.fire = Vector3(0.0, 0.0, -s.z * 0.5)
	m.block(Vector3(0.8, 0.34, 0.8), plan.fire + Vector3.UP * 0.17, RUST.darkened(0.3))
	m.lamp(Vector3(0.56, 0.06, 0.56), plan.fire + Vector3.UP * 0.36, Color("ff7a2c"), 6.0)
	for i in 5:
		var turn := TAU * (i + 0.5) / 5.0
		_stand(plan, plan.fire + Vector3(sin(turn), 0.0, cos(turn)) * 1.45, turn + PI)
	for at: Vector2 in [Vector2(-1.0, -0.8), Vector2(1.0, -0.75), Vector2(-1.0, -s.z + 0.75)]:
		m.box(Vector3(0.9, 0.14, 1.9), Vector3(at.x * (s.x * 0.5 - 0.6), 0.07, at.y - 0.6 if at.y > -2.0 else at.y + 0.4), SACK.darkened(0.25))
	plan.bed = Transform3D(Basis.IDENTITY, Vector3(-s.x * 0.5 + 0.6, 0.16, -1.4))
	_chest(plan, Vector3(1.9, 0.0, -s.z + 0.32), 0.0, Vector3(1.0, 0.8, 0.5), STEEL)
	for x: float in [-1.6, 0.2]:
		m.box(Vector3(1.3, 1.7, 0.03), Vector3(x, 1.35, -s.z + 0.03), plan.accent.darkened(0.2))
	plan.lamps.append(Vector4(0.0, 0.9, -s.z * 0.5, 7.5))
	plan.glow = Color("ff9a4c")


static func _draw_workshop(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	_table(plan, Vector3(-1.9, 0.0, -s.z + 0.55), Vector3(2.6, 0.95, 0.8), STEEL)
	_table(plan, Vector3(0.2, 0.0, -2.7), Vector3(2.4, 0.9, 1.1), WOOD)
	m.block(Vector3(1.1, 0.34, 0.8), Vector3(0.0, 1.1, -2.7), plan.accent)
	m.box(Vector3(0.3, 0.3, 0.3), Vector3(0.75, 1.08, -2.5), DARK)
	m.box(Vector3(2.4, 1.1, 0.05), Vector3(-1.9, 1.75, -s.z + 0.04), DARK)
	for i in 7:
		m.box(Vector3(0.05, 0.3 + 0.1 * (i % 3), 0.05), Vector3(-2.9 + i * 0.33, 1.8, -s.z + 0.09), PAPER if i % 2 == 0 else RUST)
	_shelf(plan, Vector3(s.x * 0.5 - 0.28, 0.0, -s.z + 1.7), 2.4, -PI * 0.5)
	_chest(plan, Vector3(1.1, 0.0, -s.z + 0.3), 0.0, Vector3(1.0, 1.0, 0.5), RUST)
	_drum(plan, Vector3(-s.x * 0.5 + 0.4, 0.0, -1.0), RUST)
	_drum(plan, Vector3(-s.x * 0.5 + 0.42, 0.0, -1.65), STEEL)
	m.box(Vector3(s.x, 0.16, 0.16), Vector3(0.0, s.y - 0.3, -2.7), DARK)
	_stand(plan, Vector3(0.2, 0.0, -1.75), PI)
	_stand(plan, Vector3(-1.9, 0.0, -s.z + 1.35), PI)
	_hang_lamp(plan, Vector3(0.2, 2.35, -2.7), 8.0, 1.3)
	_hang_lamp(plan, Vector3(-2.2, 2.4, -s.z + 1.2), 5.0, 0.8)


static func _draw_office(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	for x: float in [-1.6, 1.3]:
		_table(plan, Vector3(x, 0.0, -2.6), Vector3(1.7, 0.74, 0.8), PAPER.darkened(0.25))
		m.box(Vector3(0.7, 0.44, 0.04), Vector3(x, 1.06, -2.72), DARK)
		m.lamp(Vector3(0.64, 0.38, 0.01), Vector3(x, 1.06, -2.745), ICE, 1.3)
		m.block(Vector3(0.48, 0.48, 0.48), Vector3(x, 0.24, -3.45), DARK)
		_stand(plan, Vector3(x + 0.55, 0.0, -3.5), 0.0)
	_chest(plan, Vector3(-s.x * 0.5 + 0.3, 0.0, -s.z + 1.2), PI * 0.5, Vector3(1.0, 1.35, 0.5), STEEL)
	_chest(plan, Vector3(0.0, 0.0, -s.z + 0.28), 0.0, Vector3(1.2, 1.35, 0.46), STEEL)
	_chest(plan, Vector3(1.9, 0.0, -s.z + 0.28), 0.0, Vector3(1.2, 1.35, 0.46), STEEL.lightened(0.1))
	m.box(Vector3(2.6, 0.6, 0.03), Vector3(0.9, 2.1, -s.z + 0.03), plan.accent)
	for x: float in [-1.6, 1.3]:
		m.lamp(Vector3(1.5, 0.04, 0.18), Vector3(x, s.y - 0.05, -2.6), plan.glow, 3.6)
		plan.lamps.append(Vector4(x, s.y - 0.4, -2.6, 6.0))


static func _draw_residence(plan: Plan) -> void:
	var m := plan.made
	var s := plan.size
	_bed(plan, Vector3(-s.x * 0.5 + 1.5, 0.0, -s.z + 1.5), Vector3(1.9, 0.5, 2.2), Color("e9e5dc"))
	_chest(plan, Vector3(-0.6, 0.0, -s.z + 0.3), 0.0, Vector3(1.6, 0.8, 0.5), Color("cfc8ba"))
	_chest(plan, Vector3(s.x * 0.5 - 0.3, 0.0, -s.z + 1.5), -PI * 0.5, Vector3(1.6, 2.1, 0.5), Color("cfc8ba"))
	_chest(plan, Vector3(s.x * 0.5 - 0.28, 0.0, -1.6), -PI * 0.5, Vector3(1.4, 0.9, 0.46), Color("8f8a80"))
	m.block(Vector3(2.4, 0.42, 0.9), Vector3(1.2, 0.21, -2.2), Color("a9a295"))
	m.block(Vector3(2.4, 0.5, 0.24), Vector3(1.2, 0.6, -1.84), Color("a9a295"))
	_table(plan, Vector3(1.2, 0.0, -3.5), Vector3(1.3, 0.4, 0.7), Color("3a3f43"))
	m.box(Vector3(3.4, 0.012, 2.9), Vector3(1.1, 0.01, -2.9), plan.accent.lightened(0.45))
	## The sky it pays for.
	m.lamp(Vector3(0.02, 2.3, 3.6), Vector3(-s.x * 0.5 + 0.03, 1.75, -2.5), Color("bfe3ee"), 1.5)
	for z: float in [-0.7, -2.5, -4.3]:
		m.box(Vector3(0.06, 2.5, 0.08), Vector3(-s.x * 0.5 + 0.05, 1.75, z), Color("e9e5dc"))
	m.box(Vector3(0.34, 0.6, 0.34), Vector3(s.x * 0.5 - 0.5, 0.3, -3.3), Color("d4b96a"))
	_stand(plan, Vector3(0.0, 0.0, -3.4), 0.2)
	m.lamp(Vector3(s.x - 1.2, 0.04, 0.1), Vector3(0.0, s.y - 0.04, -s.z + 0.3), Color("fff2dc"), 4.0)
	plan.glow = Color("fff2e0")
	plan.lamps.append(Vector4(0.8, s.y - 0.6, -2.8, 9.0))
	plan.lamps.append(Vector4(-2.6, s.y - 0.6, -5.4, 7.0))

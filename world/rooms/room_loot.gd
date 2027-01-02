# =============================================================================
# room_loot.gd — RoomLoot: what is in a drawer, by what kind of room it is in and how high up
# (docs/architecture/economy.md).
#
# Whoever goes through what is nobody's gets along, and no more: a bar of kelp, now and then a coupon somebody has
# dropped. There is money where somebody lives, and it is theirs. Higher up nobody has coupons, and instead there are things
# that are worth some below.
# =============================================================================
extends RefCounted
class_name RoomLoot

const COUPON: ItemResource = preload("res://data/items/coupon.tres")
const CASE: ItemResource = preload("res://data/items/sealed_case.tres")
const KELP: ItemResource = preload("res://data/items/kelp_crumb.tres")
const CHEW: ItemResource = preload("res://data/items/spark_chew.tres")
const SLUDGE: ItemResource = preload("res://data/items/volt_sludge.tres")
const UDON: ItemResource = preload("res://data/items/thermo_udon.tres")
const TUNA: ItemResource = preload("res://data/items/abyssal_tuna.tres")
const SYRUP: ItemResource = preload("res://data/items/vermilion_syrup.tres")


class Drawer:
	## That likely there are coupons, and how many then.
	var coupons: float
	var many: Vector2i
	## That likely something to eat, and which.
	var food: float
	var foods: Array[ItemResource]
	## And that likely a case nobody was meant to find.
	var case: float

	func _init(of_coupons: float, as_many: Vector2i, of_food: float, which: Array[ItemResource], of_case: float = 0.0) -> void:
		coupons = of_coupons
		many = as_many
		food = of_food
		foods = which
		case = of_case


static var _below: Dictionary[RoomKit.Kind, Drawer] = {
	RoomKit.Kind.STORES: Drawer.new(0.12, Vector2i(1, 2), 0.42, [KELP, KELP, KELP, CHEW]),
	RoomKit.Kind.DEN: Drawer.new(0.10, Vector2i(1, 1), 0.15, [CHEW, SLUDGE]),
	RoomKit.Kind.FLAT: Drawer.new(0.60, Vector2i(2, 5), 0.50, [UDON, KELP]),
	RoomKit.Kind.WORKSHOP: Drawer.new(0.45, Vector2i(2, 4), 0.30, [SLUDGE, CHEW]),
}
static var _manifold: Dictionary[RoomKit.Kind, Drawer] = {
	RoomKit.Kind.STORES: Drawer.new(0.0, Vector2i.ZERO, 0.30, [KELP, CHEW]),
	RoomKit.Kind.FLAT: Drawer.new(0.0, Vector2i.ZERO, 0.65, [UDON, SLUDGE], 0.06),
	RoomKit.Kind.WORKSHOP: Drawer.new(0.0, Vector2i.ZERO, 0.35, [SLUDGE, CHEW], 0.10),
	RoomKit.Kind.OFFICE: Drawer.new(0.0, Vector2i.ZERO, 0.20, [CHEW], 0.16),
}
static var _glare: Dictionary[RoomKit.Kind, Drawer] = {
	RoomKit.Kind.STORES: Drawer.new(0.0, Vector2i.ZERO, 0.30, [SYRUP]),
	RoomKit.Kind.RESIDENCE: Drawer.new(0.0, Vector2i.ZERO, 0.60, [TUNA, SYRUP], 0.24),
	RoomKit.Kind.OFFICE: Drawer.new(0.0, Vector2i.ZERO, 0.25, [SYRUP], 0.28),
}


static func get_drawer(kind: RoomKit.Kind, stratum: WorldSystems.Stratum) -> Drawer:
	return ([_below, _manifold, _glare] as Array[Dictionary])[stratum][kind]


## What he gets out of one of them.
static func open(kind: RoomKit.Kind, stratum: WorldSystems.Stratum) -> Array[ItemResource]:
	var drawer := get_drawer(kind, stratum)
	var found: Array[ItemResource] = []
	if randf() < drawer.coupons:
		for i in randi_range(drawer.many.x, drawer.many.y):
			found.append(COUPON)
	if randf() < drawer.food:
		found.append(drawer.foods.pick_random())
	if randf() < drawer.case:
		found.append(CASE)
	# A separate roll keeps the food, coupons and cases independent.
	match kind:
		RoomKit.Kind.FLAT:
			if randf() < 0.18:
				found.append(preload("res://data/items/seal_kit.tres"))
		RoomKit.Kind.WORKSHOP:
			if randf() < 0.22:
				found.append(preload("res://data/items/carbine_pack.tres"))
			if randf() < 0.16:
				found.append(preload("res://data/items/work_jacket.tres"))
		RoomKit.Kind.RESIDENCE, RoomKit.Kind.OFFICE:
			if randf() < 0.09:
				found.append(preload("res://data/items/pistol.tres"))
			if randf() < 0.14:
				found.append(preload("res://data/items/pistol_pack.tres"))
	return found


## Of one of them, by opening many: coupons, hours without hunger, and what a den gives for the rest.
static func expect(kind: RoomKit.Kind, stratum: WorldSystems.Stratum, draws: int) -> Vector3:
	var sum := Vector3.ZERO
	for i in draws:
		for item in open(kind, stratum):
			if item == COUPON:
				sum.x += 1.0
			elif item == CASE:
				sum.z += Tips.CASE_IS_WORTH
			else:
				sum.y += item.food_restore_hours
	return sum / draws

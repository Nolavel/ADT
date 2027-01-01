# =============================================================================
# shop_counters.gd — ShopCounters, a WORLD_SYSTEM_SCRIPTS entry (world.gd): which of the shop
# fronts of the Manifold sell something, and the few counters that stand where the player is.
#
# The sign over a front says what is behind it, and it is so: amber feeds, violet has beds by
# the hour, baths and heat, red prints skin and sets bones (docs/manifold_plan.md). Green pays whoever works there (ShiftCrowd)
# and nobody else. The other trades are shut for now.
# =============================================================================
extends Node3D
class_name ShopCounters

## By the word on the sign, in the order of tools/sign_kit/make_signs.py.
const BY_WORD: Dictionary[int, Service.Kind] = {
	4: Service.Kind.BED, 5: Service.Kind.BED, 6: Service.Kind.BATH, 7: Service.Kind.HEAT,
	16: Service.Kind.CLEAN, 17: Service.Kind.MEND, 18: Service.Kind.MEND, 19: Service.Kind.MEND, 25: Service.Kind.CLEAN,
	8: Service.Kind.BROTH, 9: Service.Kind.BROTH, 10: Service.Kind.BROTH, 11: Service.Kind.TEA,
}
const COUNTERS: int = 8
const NEAR: float = 26.0
const CELL: float = 30.0
const EVERY_TICKS: int = 20


class Shop:
	var foot: Transform3D
	var kind: Service.Kind
	var pays: bool = false
	var counter: ShopCounter = null


var _player: Node3D = null
var _shops: Array[Shop] = []
var _cells: Dictionary[Vector2i, Array] = {}
var _counters: Array[ShopCounter] = []
var _open: Array[Shop] = []


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	for i in COUNTERS:
		var counter := ShopCounter.new()
		add_child(counter)
		_counters.append(counter)


## A front has been put up, with this word over it.
func add(foot: Transform3D, word: int) -> void:
	if not BY_WORD.has(word):
		return
	var shop := Shop.new()
	shop.foot = foot
	shop.kind = BY_WORD[word]
	_add(shop)


## A pay box under a green sign.
func add_pay_box(foot: Transform3D) -> void:
	var shop := Shop.new()
	shop.foot = foot
	shop.pays = true
	_add(shop)


func _add(shop: Shop) -> void:
	_shops.append(shop)
	_cells.get_or_add(_get_cell(shop.foot.origin), []).append(shop)


## One sees it read the eye and count, if one is near enough for there to be a box.
func pay_out(foot: Transform3D, credit: int, to: Node3D) -> void:
	for shop in _open:
		if shop.pays and shop.foot.origin.is_equal_approx(foot.origin):
			shop.counter.pay_out(credit, to)


func get_shops() -> Array[Shop]:
	return _shops


func _physics_process(_delta: float) -> void:
	if _player == null or Engine.get_physics_frames() % EVERY_TICKS != 0:
		return
	var here := _player.global_position
	var near: Array[Shop] = []
	if absf(here.y - WorldSystems.MANIFOLD_LEVEL) < NEAR:
		var middle := _get_cell(here)
		for x in range(-1, 2):
			for y in range(-1, 2):
				for shop: Shop in _cells.get(middle + Vector2i(x, y), []):
					if shop.foot.origin.distance_squared_to(here) < NEAR * NEAR:
						near.append(shop)
		near.sort_custom(func(a: Shop, b: Shop) -> bool:
				return a.foot.origin.distance_squared_to(here) < b.foot.origin.distance_squared_to(here))
		near.resize(mini(near.size(), COUNTERS))
	for shop: Shop in _open.duplicate():
		if not near.has(shop):
			shop.counter.close()
			_counters.append(shop.counter)
			shop.counter = null
			_open.erase(shop)
	for shop in near:
		if shop.counter == null:
			shop.counter = _counters.pop_back()
			if shop.pays:
				shop.counter.open_pay_box(shop.foot)
			else:
				shop.counter.open(shop.foot, shop.kind)
			_open.append(shop)


func _get_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

# =============================================================================
# shop_crowd.gd — ShopCrowd: who looks into the shop windows along the decks of the Manifold.
#
# They stand before a window or with their back to the wall, get talking, and go on to a
# door. Far off they are simply there; near the player they come out of a door.
# =============================================================================
extends CrowdVenue
class_name ShopCrowd

const PEOPLE: int = 34
const NEAR: float = 120.0
## From there on nobody sees whether somebody has walked up or not.
const UNSEEN: float = 65.0
const STAYS: Vector2 = Vector2(14.0, 75.0)
const COMES_EVERY: float = 0.8
const LEANS: float = 0.35
const TALKS: float = 0.5
const CELL: float = 80.0

## Feet of the fronts, +Z out of the wall.
var _shops: Array[Transform3D] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _at: Dictionary[int, Citizen] = {}
var _next: float = 0.0
var _is_open: bool = false


func _init(of_crowd: CrowdSystem, shops: Array[Transform3D]) -> void:
	super._init(of_crowd)
	_shops = shops
	for i in _shops.size():
		var cell := _get_cell(_shops[i].origin)
		if not _cells.has(cell):
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(i)


func look_after(now: float) -> void:
	for citizen: Citizen in people.duplicate():
		if crowd.is_far(citizen.get_position(now), NEAR * 1.4):
			crowd.dismiss(citizen)
	for shop: int in _at.keys():
		if _at[shop].venue != self:
			_at.erase(shop)
	var wanted := roundi(PEOPLE * crowd.get_share(crowd.RHYTHM.strollers))
	if now < _next or people.size() >= wanted:
		return
	var free := _find_free()
	if free.is_empty():
		_is_open = false
		return
	if not _is_open:
		_is_open = true
		while people.size() < wanted and not free.is_empty():
			var there := crowd.random.randi() % free.size()
			_put(free[there], now)
			free.remove_at(there)
		return
	var shop := free[crowd.random.randi() % free.size()]
	if crowd.is_far(_shops[shop].origin, UNSEEN):
		_put(shop, now)
		return
	_next = now + COMES_EVERY
	crowd.doors.send_out_to(_shops[shop] * Vector3(0.0, 0.0, 1.2), _come.bind(shop))


func is_on_ground() -> bool:
	return true


func direct(citizen: Citizen, now: float) -> void:
	crowd.doors.find_way_back(citizen, now)


func find_way_back(citizen: Citizen, now: float) -> void:
	crowd.doors.find_way_back(citizen, now)


## Somebody who has been there for a while.
func _put(shop: int, now: float) -> void:
	var citizen := crowd.make_citizen(Promenade.get_mix(_shops[shop].origin.y))
	welcome(citizen)
	_at[shop] = citizen
	citizen.place_at(_get_place(shop), 0.0, now)
	_look(citizen, shop)


func _come(citizen: Citizen, shop: int) -> void:
	welcome(citizen)
	_at[shop] = citizen
	citizen.go(_get_place(shop))
	_look(citizen, shop)


func _look(citizen: Citizen, shop: int) -> void:
	var yaw := _shops[shop].basis.get_euler().y + crowd.random.randf_range(-0.4, 0.4)
	var time := crowd.random.randf_range(STAYS.x, STAYS.y)
	citizen.wait(time * 0.5, citizen.pick_posture(), yaw if crowd.random.randf() < LEANS else yaw + PI)
	citizen.then(func(who: Citizen) -> void:
		if crowd.random.randf() < TALKS:
			strike_up(who, crowd.get_now()))
	citizen.wait(time * 0.5, citizen.pick_posture(), yaw + PI)


## Beside the window: at its other end is what reads eyes (ShopCounter).
func _get_place(shop: int) -> Vector3:
	return _shops[shop] * Vector3(crowd.random.randf_range(-1.4, -0.2), 0.0, crowd.random.randf_range(0.75, 1.25))


func _find_free() -> PackedInt32Array:
	var found := PackedInt32Array()
	var middle := _get_cell(crowd.player.global_position)
	for x in range(-2, 3):
		for y in range(-2, 3):
			for shop in _cells.get(middle + Vector2i(x, y), PackedInt32Array()):
				if not _at.has(shop) and not crowd.is_far(_shops[shop].origin, NEAR):
					found.append(shop)
	return found


func _get_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

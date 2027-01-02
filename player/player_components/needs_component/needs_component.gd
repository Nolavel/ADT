# =============================================================================
# needs_component.gd — NeedsComponent: what the body asks for: food, sleep and warmth.
#
# Nothing ticks down before one's eyes. The body keeps quiet until it has been too long;
# then it says so once and gives less, and less again when that goes on: a lower ceiling
# to the stamina (docs/core_loop.md §3, a threshold and not a constant tick). Nobody
# dies of it. The hours are those of the city (GameClockSystem).
#
# A child of the player. What it means for the legs is up to player.gd, what one sees of
# it up to NeedsReadout.
# =============================================================================
extends Node
class_name NeedsComponent

enum Need { FOOD, SLEEP, WARMTH }
enum Band { FINE, WANTING, FAILING }

signal band_changed(need: Need, band: Band)
signal ate

## Hours without a meal, and awake, until the body says so and until it gives way.
@export var food_hours: Vector2 = Vector2(5.0, 13.0)
@export var sleep_hours: Vector2 = Vector2(16.0, 30.0)
## Hours out in the cold of Doggerland. Elsewhere they count for less, by a fire they run back (Warmth).
@export var cold_hours: Vector2 = Vector2(2.0, 4.5)
## A hot meal is worth so many of them.
@export var hot_meal: float = 0.6
## How many it has been when a game begins. The first need is felt after some five
## minutes: until then one learns to walk (docs/core_loop.md §11).
@export var began_with: Vector2 = Vector2(4.0, 10.0)
## An hour asleep takes back so many awake, and costs so much of an hour's hunger.
@export var hour_of_sleep: float = 2.2
@export var hunger_asleep: float = 0.5
## An hour asleep in the open counts for so much of one in the cold.
@export var cold_asleep: float = 0.7
## What is left of the stamina: wanting something, and failing for want of it.
@export var capacity: Vector2 = Vector2(0.75, 0.45)

## Less than 1 for whoever has pawned the taste of it, or his sleep (PledgesComponent).
var meal_is_worth: float = 1.0
var sleep_is_worth: float = 1.0

var _hours: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
var _bands: PackedInt32Array = PackedInt32Array([Band.FINE, Band.FINE, Band.FINE])
var _clock: GameClockSystem = null
## What the clock said when the hours were counted last. NAN: it has been set anew.
var _counted: float = NAN


func _ready() -> void:
	_hours[Need.FOOD] = began_with.x
	_hours[Need.SLEEP] = began_with.y
	set_process(false)


func setup(clock: GameClockSystem) -> void:
	_clock = clock
	_clock.minute_passed.connect(func(_hour: float) -> void: _count())
	_count()


func _count() -> void:
	var now := _clock.total_game_hours
	var passed := 0.0 if is_nan(_counted) else maxf(now - _counted, 0.0)
	_counted = now
	for need: int in [Need.FOOD, Need.SLEEP]:
		_set_hours(need, _hours[need] + passed)
	if passed > 0.0:
		var body := get_parent() as Node3D
		var is_in_cabin := is_instance_valid(PlayerState.current_hover) or SoundSystems.is_in_cabin(body.global_position)
		var chill := Warmth.get_chill(body.global_position, get_tree(), is_in_cabin)
		if chill > 0.0:
			chill *= (body.get_node(^"ClothesComponent") as ClothesComponent).get_cold()
		_set_hours(Need.WARMTH, maxf(_hours[Need.WARMTH] + passed * chill, 0.0))


## A meal, or a part of one: `worth` is how many hours without food it makes up for.
func eat(worth: float = INF) -> void:
	_set_hours(Need.FOOD, maxf(_hours[Need.FOOD] - minf(worth, _hours[Need.FOOD]) * meal_is_worth, 0.0))
	_set_hours(Need.WARMTH, maxf(_hours[Need.WARMTH] - hot_meal, 0.0))
	ate.emit()


## A meal one has in one's hand is eaten bite by bite (MealComponent).
func begin_meal() -> void:
	_set_hours(Need.WARMTH, maxf(_hours[Need.WARMTH] - hot_meal, 0.0))
	ate.emit()


func swallow(worth: float) -> void:
	_set_hours(Need.FOOD, maxf(_hours[Need.FOOD] - worth * meal_is_worth, 0.0))


func get_hours(need: Need) -> float:
	return _hours[need]


## Stimulant or drink relief: rolls back accumulated fatigue hours without skipping clock time.
func rest(worth: float) -> void:
	if worth <= 0.0:
		return
	_set_hours(Need.SLEEP, maxf(_hours[Need.SLEEP] - worth * sleep_is_worth, 0.0))
	ate.emit()


const CARTONS := {&"pistol_pack": &"pistol", &"carbine_pack": &"carbine"}


## Run before charging the eye or taking the item from a stack.
func use_refusal(item: ItemResource) -> String:
	match item.id:
		&"seal_kit":
			var hp := get_parent().get_node(^"HealthComponent") as HealthComponent
			if hp.is_dead() or (hp.get_ratio() >= 0.5 and not hp.has_condition(HealthComponent.Condition.BLEEDING)):
				return "NO OPEN WOUND"
		&"carbine_pack", &"pistol_pack":
			var weapon := get_parent().get_node(^"WeaponComponent") as WeaponComponent
			var gun: StringName = CARTONS[item.id]
			var rounds := weapon.get_capacity(gun)
			if weapon.get_reserve_capacity(gun) - weapon.get_reserve(gun) < rounds:
				return "NEED ROOM FOR %d" % rounds
		&"work_jacket", &"hoodie":
			var clothes := get_parent().get_node(^"ClothesComponent") as ClothesComponent
			if not clothes.can_exchange(item):
				return "NEED OWN OUTFIT"
	return ""


func use_from_pack(item: ItemResource, pack: InventoryComponent) -> bool:
	if not use_refusal(item).is_empty() or pack.take(item.id) == null:
		return false
	if item.consume_verb == "WEAR":
		var clothes := get_parent().get_node(^"ClothesComponent") as ClothesComponent
		if clothes.exchange(item, pack):
			return true
	elif consume_item(item):
		return true
	pack.try_add(item)
	return false


func consume_item(item: ItemResource, owner_node: Node = null) -> bool:
	if item == null or item.consume_verb.is_empty():
		return false
	if not use_refusal(item).is_empty() or item.consume_verb == "WEAR":
		return false
	if CARTONS.has(item.id):
		var weapon := get_parent().get_node(^"WeaponComponent") as WeaponComponent
		var gun: StringName = CARTONS[item.id]
		return weapon.add_pack(gun, weapon.get_capacity(gun))
	if item.id == &"seal_kit":
		var patient := get_parent().get_node(^"HealthComponent") as HealthComponent
		patient.remove_condition(HealthComponent.Condition.BLEEDING)
		patient.heal(item.health_restore, patient.max_health * 0.5)
		return true
	if item.food_restore_hours > 0.0:
		eat(item.food_restore_hours)
	if item.rest_restore_hours > 0.0:
		rest(item.rest_restore_hours)
	var actor: Node = owner_node if owner_node != null else get_parent()
	if actor != null:
		if item.stamina_restore > 0.0:
			var stam := actor.get_node_or_null(^"StaminaComponent") as StaminaComponent
			if stam != null:
				stam.restore_stamina(item.stamina_restore)
		if item.health_restore > 0.0:
			var hp := actor.get_node_or_null(^"HealthComponent") as HealthComponent
			if hp != null:
				hp.heal(item.health_restore)
	return true


## So tired that the body gives way, if it was not yet: whoever was out cold has not slept.
func exhaust() -> void:
	_set_hours(Need.SLEEP, maxf(_hours[Need.SLEEP], sleep_hours.y))


## Out of hot water, or from under a heater.
func warm_up() -> void:
	_set_hours(Need.WARMTH, 0.0)


## The clock has been put forward by so many hours, spent asleep. `rest`: how well.
func sleep(hours: float, rest: float = 1.0, is_outside: bool = false) -> void:
	_counted = _clock.total_game_hours
	_set_hours(Need.SLEEP, maxf(_hours[Need.SLEEP] - hours * rest * hour_of_sleep * sleep_is_worth, 0.0))
	_set_hours(Need.FOOD, _hours[Need.FOOD] + hours * hunger_asleep)
	## On a bench it gets into one's bones, but nobody freezes to death in his sleep.
	_set_hours(Need.WARMTH, clampf(_hours[Need.WARMTH] + hours * cold_asleep, 0.0, maxf(_hours[Need.WARMTH], lerpf(cold_hours.x, cold_hours.y, 0.6)))
			if is_outside else 0.0)


func get_band(need: Need) -> Band:
	return _bands[need] as Band


## 1 is just now, two thirds where the body speaks up, one third where it gives way.
func get_ratio(need: Need) -> float:
	var limits := _get_limits(need)
	var hours := _hours[need]
	if hours < limits.x:
		return 1.0 - hours / limits.x / 3.0
	if hours < limits.y:
		return 2.0 / 3.0 - (hours - limits.x) / (limits.y - limits.x) / 3.0
	return maxf(1.0 / 3.0 - (hours - limits.y) / limits.y / 3.0, 0.0)


## How much of the stamina there is, 0 to 1. All of them together are not worse than the worst.
func get_capacity() -> float:
	var worst: int = maxi(maxi(_bands[Need.FOOD], _bands[Need.SLEEP]), _bands[Need.WARMTH])
	return [1.0, capacity.x, capacity.y][worst]


func _get_limits(need: int) -> Vector2:
	return [food_hours, sleep_hours, cold_hours][need]


func _set_hours(need: int, hours: float) -> void:
	_hours[need] = hours
	var limits := _get_limits(need)
	var band := Band.FAILING if hours >= limits.y else (Band.WANTING if hours >= limits.x else Band.FINE)
	if band != _bands[need]:
		_bands[need] = band
		band_changed.emit(need as Need, band)


# -- Saving, see PlayerPersistenceSystem ----------------------------------

func get_save_key() -> StringName:
	return &"needs"


func get_save_data() -> Dictionary:
	return {"food": _hours[Need.FOOD], "sleep": _hours[Need.SLEEP], "warmth": _hours[Need.WARMTH]}


func load_save_data(data: Dictionary) -> void:
	_counted = NAN
	_set_hours(Need.FOOD, float(data.get("food", began_with.x)))
	_set_hours(Need.SLEEP, float(data.get("sleep", began_with.y)))
	_set_hours(Need.WARMTH, float(data.get("warmth", 0.0)))

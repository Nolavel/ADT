# =============================================================================
# stall.gd — Stall: a counter under a roof, and somebody behind it who cooks.
#
# One eats on one's feet. At the left end of the counter something reads eyes, the bowl
# at the right one takes a coupon, wherever anybody still takes them: not above the
# clouds (docs/architecture/money.md). While nobody minds it one helps oneself, and
# whoever sees that has seen a theft.
#
# When everybody has run (Uproar) the bowl stands there as it was, and a curtain of light comes down over
# the counter. Behind it there is nothing to be had until the cook is back.
#
# The origin is on the floor under the middle of it, +Z out to where people stand. Who
# is behind it and before it is up to StallCrowd.
# =============================================================================
extends Node3D
class_name Stall

## Width, height, and how deep it is with its roof.
const SIZE: Vector3 = Vector3(3.2, 2.6, 2.3)
## From the origin to its back and to the front of the counter.
const BACK: float = 0.86
const FRONT: float = 0.66
const COUNTER: float = 1.02
const COOK_AT: Vector3 = Vector3(0.0, 0.0, -0.18)
## Behind a counter in a wall there is less room before one's knees.
const COOK_AT_IN_A_WALL: Vector3 = Vector3(0.0, 0.0, -0.36)
const EYE_AT: Vector3 = Vector3(-1.05, 0.0, FRONT + 0.4)
const BOWL_AT: Vector3 = Vector3(1.15, 0.0, FRONT + 0.4)
const DETAIL_RANGE: float = 280.0
## The opening over the counter, and where its upper edge is.
const CURTAIN: Vector2 = Vector2(3.1, 1.06)
const CURTAIN_AT: Vector3 = Vector3(0.0, 2.08, FRONT + 0.02)
const CURTAIN_IN_A_WALL: Vector2 = Vector2(2.9, 1.0)
const CURTAIN_IN_A_WALL_AT: Vector3 = Vector3(0.0, 2.02, FRONT - 0.06)
## Coupons in a bowl nobody minds, and hours of the city until there are any again.
const IN_THE_BOWL: Vector2i = Vector2i(3, 7)
const FILLS_IN: float = 6.0
## How far the curtain is down over a counter that serves through a slit, and what it costs there.
const SLIT: float = 0.66
const DEARER: int = 2
## Farther than this from the player it does not ask who is there.
const AWAKE: float = 30.0

const COUPON: ItemResource = preload("res://data/items/coupon.tres")

const DISHES: Array[String] = ["NOODLES", "BROTH", "DUMPLINGS", "EEL RICE", "HOT BUNS"]
const AWNINGS: Array[Color] = [Color("a44531"), Color("386064"), Color("8a7a52")]
const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const WOOD: Color = Color("7a5236")
const CHALK: Color = Color("c7baa1")
const WARM: Color = Color("ffd9a0")

## Of the trades those one can eat.
const FOOD: Array[String] = ["BROTH", "SOUP", "HOT BUNS", "TEA", "FISH", "NOODLES"]

## Somebody is behind the counter and looks.
var is_minded: bool = false
## Which of the dishes and awnings.
var kind: int = 0
## What is sold there. Empty for a stall that stands by itself: then it is one of DISHES. A counter
## in the wall of a house has been drawn with the house, and nobody can stand beside it.
var trade: String = ""
## How far to the side people come in to it, between the columns before it.
var way_in: float = 0.0

var _steam: Steam
## What of it can rattle. None for a counter in a wall.
var _sheet: MeshInstance3D = null
var _rattle: Tween = null
var _reader: IrisAccess
## Only where anybody takes coupons.
var _bowl: IrisAccess = null
var _spots: Array[HoldSpot] = []
## There from the first time it is needed.
var _curtain: CounterCurtain = null
## What is in it while anybody can reach into it.
var _in_the_bowl: int = 0
## How far it is open since what has happened there (Yesterday).
var _counter: Yesterday.Counter = Yesterday.Counter.OPEN

## By awning, and the FITTINGS alone for a counter in a wall.
const FITTINGS: int = -1
static var _built: Dictionary[int, MassBuilder] = {}


func _ready() -> void:
	if trade.is_empty():
		_put_up()
	elif not feeds():
		return
	else:
		if not _built.has(FITTINGS):
			_built[FITTINGS] = MassBuilder.new()
			_build_fittings(_built[FITTINGS])
		_built[FITTINGS].furnish(self).visibility_range_end = DETAIL_RANGE
	if is_in_a_wall():
		AirScreens.offer(self, Vector3(-1.75, 2.2, FRONT + 0.62), 0.62, 0.35)
	else:
		AirScreens.offer(self, Vector3(0.0, 3.35, FRONT))
	if is_in_a_wall():
		## Under its awning there is no room for much.
		_steam = Steam.new(Vector2(0.8, 0.95), 0.5, 0.42, Vector2(26.0, 44.0), Color(0.86, 0.76, 0.64))
		_steam.position = Vector3(-0.12, COUNTER + 0.1, FRONT - 0.5)
	else:
		_steam = Steam.new(Vector2(1.5, 1.5))
		_steam.position = Vector3(-0.12, COUNTER + 0.24, FRONT - 0.26)
	add_child(_steam)
	_reader = IrisAccess.new()
	_reader.price = _get_price()
	_reader.idle_text = str(_reader.price)
	_reader.scanner_offset = Vector3(-1.3, COUNTER + 0.24, FRONT - 0.06)
	_reader.label = IrisAccess.make_sign("", 0.0017, 30.0)
	_reader.label.position = Vector3(-1.05, 0.82, FRONT + 0.012)
	_reader.add_child(_reader.label)
	add_child(_reader)
	_add_spot(EYE_AT, _is_hungry, _on_eye)
	if _takes_coupons():
		_bowl = IrisAccess.new()
		_bowl.idle_text = "1 COUPON"
		_bowl.idle_color = IrisAccess.BRASS
		_bowl.label = IrisAccess.make_sign("", 0.0013, 30.0)
		_bowl.label.position = Vector3(1.15, 0.82, FRONT + 0.012)
		_bowl.add_child(_bowl.label)
		add_child(_bowl)
		_add_spot(BOWL_AT, func(player: Node3D) -> bool:
				return _in_the_bowl > 0 or _is_hungry(player) and (not is_minded or _get_inventory(player).get_count(FareGates.COUPON) >= _get_coupons()), _on_bowl)


## Whether one can eat there.
func feeds() -> bool:
	return trade.is_empty() or FOOD.has(trade)


func get_cook_at() -> Vector3:
	return COOK_AT_IN_A_WALL if is_in_a_wall() else COOK_AT


## Somebody of the crowd pays, and one sees and hears with what.
func take_one_from_somebody() -> void:
	if _bowl != null:
		_bowl.say("THANKS", IrisAccess.GOOD)
		SoundSystems.play_at(&"player_takes", global_transform * Vector3(BOWL_AT.x, COUNTER, FRONT))


# -- When everybody has run -------------------------------------------------

## The curtain begins to fall, and until it is down there is the bowl.
func be_left(begins: float, takes: float) -> void:
	_hang_curtain()
	_curtain.fall(begins, takes, _takes_coupons())
	## Through a slit nobody reaches the bowl.
	if _bowl == null or not is_minded or _counter != Yesterday.Counter.OPEN \
			or _yesterday().get_hour() < _yesterday().get_last_bowl(global_position) + FILLS_IN:
		return
	_in_the_bowl = randi_range(IN_THE_BOWL.x, IN_THE_BOWL.y)
	_bowl.say("%d COUPONS" % _in_the_bowl, IrisAccess.BRASS, begins + takes)
	_spots[-1].prompt_label = "THE BOWL"


func _hang_curtain() -> void:
	if _curtain == null:
		_curtain = CounterCurtain.new(CURTAIN_IN_A_WALL if is_in_a_wall() else CURTAIN)
		_curtain.position = CURTAIN_IN_A_WALL_AT if is_in_a_wall() else CURTAIN_AT
		add_child(_curtain)


## What was done here before is remembered: open, through a slit for twice as much, or not at all.
func hold_open(counter: Yesterday.Counter) -> void:
	_counter = counter
	if counter == Yesterday.Counter.OPEN and _curtain == null:
		return
	_hang_curtain()
	_curtain.stay([0.0, SLIT, 1.0][counter], true)
	_reader.price = _get_price() * (DEARER if counter == Yesterday.Counter.SLIT else 1)
	_reader.idle_text = str(_reader.price) if counter != Yesterday.Counter.SHUT else "SHUT"
	_reader.rest()
	if _bowl != null:
		_bowl.idle_text = ["1 COUPON", "%d COUPONS" % DEARER, "SHUT"][counter]
		_bowl.rest()


## The cook is back at it.
func open_again() -> void:
	_take_the_bowl_in()
	if _curtain != null:
		_curtain.rise()


func close_unseen() -> void:
	_take_the_bowl_in()
	if _curtain != null:
		_curtain.be_up()


func is_shut() -> bool:
	return _curtain != null and _curtain.is_down()


func _take_the_bowl_in() -> void:
	if _in_the_bowl > 0:
		_in_the_bowl = 0
		_bowl.rest()
	if _bowl != null:
		_spots[-1].prompt_label = _spots[0].prompt_label


func _rob_the_bowl(player: CharacterBody3D) -> void:
	var got := 0
	for i in _in_the_bowl:
		got += int(_get_inventory(player).try_add(COUPON))
	_take_the_bowl_in()
	_yesterday().note(Trace.Kind.BOWL, global_position)
	player.play_pickup_gesture(global_transform * Vector3(1.15, COUNTER, FRONT))
	player.finish_search(global_position, got)


func _yesterday() -> Yesterday:
	return Yesterday.of(get_tree())


## Coupons for a bowl.
func _get_coupons() -> int:
	return DEARER if _counter == Yesterday.Counter.SLIT else 1


# -- Something comes over it low --------------------------------------------

## The whole thin thing shakes, more and more, for so many seconds (Gusts). That is all the warning there is.
func rattle(seconds: float) -> void:
	if _sheet == null or _is_rattling():
		return
	SoundSystems.play_at(&"stall_rattles", global_position + Vector3.UP * 2.5)
	_rattle = create_tween()
	_rattle.tween_method(_shake, 0.0, 1.0, seconds)
	_rattle.tween_method(_shake, 1.0, 0.0, 0.9)


func _shake(much: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	_sheet.rotation = Vector3(sin(now * 83.0), 0.0, sin(now * 71.0 + 1.0)) * 0.009 * much


func _is_rattling() -> bool:
	return _rattle != null and _rattle.is_running()


## Whether it is part of a house.
func is_in_a_wall() -> bool:
	return not trade.is_empty()


func _put_up() -> void:
	var look := kind % AWNINGS.size()
	if not _built.has(look):
		_built[look] = MassBuilder.new()
		_build(_built[look], AWNINGS[look])
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	add_child(body)
	_sheet = _built[look].furnish(self, body)
	_sheet.visibility_range_end = DETAIL_RANGE

	var title := IrisAccess.make_sign(DISHES[kind % DISHES.size()], 0.0040, 120.0)
	title.position = Vector3(0.0, 2.24, 1.53)
	title.modulate = WARM
	add_child(title)


## Asked now and then by whoever keeps the stalls.
func look_for(eye: Vector3) -> void:
	if not feeds():
		return
	_steam.visible = is_minded and not _is_rattling()
	var is_awake := global_position.distance_squared_to(eye) < AWAKE * AWAKE
	for spot in _spots:
		spot.process_mode = Node.PROCESS_MODE_INHERIT if is_awake else Node.PROCESS_MODE_DISABLED


func _add_spot(at: Vector3, is_wanted: Callable, on_used: Callable) -> void:
	var spot := HoldSpot.new()
	spot.position = Vector3(at.x, COUNTER - 0.06, FRONT + 0.08)
	spot.reach = 1.35
	spot.hold_time = 0.7
	spot.prompt_label = trade if not trade.is_empty() else DISHES[kind % DISHES.size()]
	spot.align_stand_offset = Vector3(0.0, 0.0, 0.68)
	spot.is_wanted = func() -> bool: return not is_shut() and (is_minded or _counter == Yesterday.Counter.OPEN) and is_wanted.call(get_tree().get_first_node_in_group(&"player"))
	spot.used.connect(on_used)
	add_child(spot)
	_spots.append(spot)


## The cook has seen on the air who that is, and cooks for him no longer.
func _is_sent_away(sign_that_says_so: IrisAccess) -> bool:
	var air := get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir
	if not is_minded or air.get_price_on_player(WitnessReport.ObservationLevel.FACE) < StallCrowd.COOK.shies_at:
		return false
	sign_that_says_so.say("NOT YOU", IrisAccess.BAD)
	return true


func _on_eye(player: CharacterBody3D) -> void:
	if _is_sent_away(_reader):
		return
	if not is_minded or _reader.read(player) == IrisRecords.Answer.PASS:
		_feed(player)


func _on_bowl(player: CharacterBody3D) -> void:
	if _in_the_bowl > 0:
		_rob_the_bowl(player)
		return
	if _is_sent_away(_bowl):
		return
	if not is_minded:
		_feed(player)
	elif _get_inventory(player).get_count(FareGates.COUPON) >= _get_coupons():
		for i in _get_coupons():
			_get_inventory(player).take(FareGates.COUPON)
		_bowl.say("THANKS", IrisAccess.GOOD)
		_feed(player)


func _feed(player: CharacterBody3D) -> void:
	player.play_pickup_gesture(global_transform * Vector3(0.0, COUNTER, FRONT))
	_get_meal(player).take()
	if not is_minded:
		player.take_without_paying(global_position)


func _is_hungry(player: Node3D) -> bool:
	return not _get_meal(player).has_food() \
			and (player.get_node(^"NeedsComponent") as NeedsComponent).get_ratio(NeedsComponent.Need.FOOD) < 0.97


func _get_meal(player: Node3D) -> MealComponent:
	return player.get_node(^"MealComponent") as MealComponent


func _get_inventory(player: Node3D) -> InventoryComponent:
	return player.get_node(^"InventoryComponent") as InventoryComponent


func _takes_coupons() -> bool:
	return global_position.y < WorldSystems.STRATUM_DOGGERLAND_TOP


func _get_price() -> int:
	if _takes_coupons():
		return IrisRecords.FARES.meal
	return IrisRecords.FARES.meal_high if global_position.y < WorldSystems.STRATUM_MANIFOLD_TOP else IrisRecords.FARES.meal_glare


static func _build(to: MassBuilder, awning: Color) -> void:
	var half := SIZE.x * 0.5
	## The back, shelves on it, and a floor one hears.
	to.block(Vector3(SIZE.x, 2.34, 0.26), Vector3(0.0, 1.17, -BACK + 0.13), STEEL)
	for up: float in [1.25, 1.62]:
		to.box(Vector3(SIZE.x - 0.5, 0.04, 0.24), Vector3(0.0, up, -BACK + 0.36), WOOD)
		for i in 7:
			var tall := 0.13 + 0.07 * ((i * 3 + roundi(up * 10.0)) % 3)
			to.box(Vector3(0.15, tall, 0.15), Vector3(-1.05 + i * 0.35, up + 0.02 + tall * 0.5, -BACK + 0.36),
					[CHALK, awning, DARK][(i + roundi(up * 10.0)) % 3])
	to.lamp(Vector3(SIZE.x - 0.6, 0.04, 0.05), Vector3(0.0, 2.02, -BACK + 0.3), WARM, 5.0)
	## The counter, open at both ends for whoever goes behind it.
	to.block(Vector3(SIZE.x, COUNTER - 0.05, 0.42), Vector3(0.0, (COUNTER - 0.05) * 0.5, FRONT - 0.21), DARK)
	to.box(Vector3(SIZE.x + 0.12, 0.06, 0.6), Vector3(0.0, COUNTER - 0.02, FRONT - 0.2), WOOD)
	for i in 8:
		to.box(Vector3(0.05, 0.72, 0.02), Vector3(-half + 0.55 + i * 0.3, 0.42, FRONT + 0.008), STEEL)
	to.box(Vector3(SIZE.x, 0.1, 0.02), Vector3(0.0, 0.08, FRONT + 0.01), awning)
	## Pots with the fire showing under them, and bowls.
	for x: float in [-0.42, 0.18]:
		to.frame = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, COUNTER, FRONT - 0.26))
		to.prism(MassBuilder.get_ring(0.17), 0.05, 0.27, STEEL.darkened(0.25))
		to.prism(MassBuilder.get_ring(0.19), 0.25, 0.29, CHALK.darkened(0.45))
		to.frame = Transform3D.IDENTITY
		to.lamp(Vector3(0.22, 0.03, 0.22), Vector3(x, COUNTER + 0.03, FRONT - 0.26), Color("ff8a3c"), 4.0)
	for i in 4:
		to.box(Vector3(0.16, 0.05, 0.16), Vector3(0.66, COUNTER + 0.035 + i * 0.055, FRONT - 0.24), CHALK)
	_build_fittings(to)
	## The roof on two posts.
	for side: float in [-1.0, 1.0]:
		to.block(Vector3(0.09, 2.3, 0.09), Vector3(side * (half + 0.02), 1.15, FRONT - 0.1), STEEL)
	var slope := Basis(Vector3.RIGHT, 0.1)
	to.box(Vector3(SIZE.x + 0.36, 0.07, SIZE.z + 0.24), Vector3(0.0, 2.58, 0.32), awning, slope)
	to.box(Vector3(SIZE.x + 0.3, 0.36, 0.05), Vector3(0.0, 2.24, 1.49), awning.darkened(0.35))
	to.lamp(Vector3(SIZE.x, 0.05, 0.07), Vector3(0.0, 2.1, 1.42), WARM, 6.0)
	for x: float in [-0.75, 0.75]:
		to.lamp(Vector3(0.16, 0.2, 0.16), Vector3(x, 2.05, 0.95), WARM, 5.0)
		to.box(Vector3(0.02, 0.24, 0.02), Vector3(x, 2.26, 0.95), DARK)


## What reads eyes, and what takes coupons.
static func _build_fittings(to: MassBuilder) -> void:
	to.box(Vector3(0.3, 0.2, 0.05), Vector3(-1.05, 0.82, FRONT - 0.015), DARK)
	to.box(Vector3(0.09, 0.3, 0.09), Vector3(-1.3, COUNTER + 0.14, FRONT - 0.12), STEEL)
	to.lamp(Vector3(0.06, 0.06, 0.02), Vector3(-1.3, COUNTER + 0.24, FRONT - 0.066), IrisAccess.EYE, 4.0)
	to.box(Vector3(0.22, 0.06, 0.22), Vector3(1.2, COUNTER + 0.04, FRONT - 0.18), IrisAccess.BRASS.darkened(0.3))

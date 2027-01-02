# =============================================================================
# lives_cli.gd — seven ways to live in the city, played on the keys a player has.
#
#   godot --headless --fixed-fps 60 --script res://tools/playtest/lives_cli.gd -- --life=homeless --minutes=12
#
# homeless    takes what is nobody's, harms nobody, sleeps on sacks
# pickpocket  beats and robs until he has ten coupons
# fugitive    robs somebody before others, and hides until nobody looks for him
# debtor      has nothing on the eye and nothing in his pocket: a bed on credit, a tip, and out of debt
# burglar     goes into a strange flat, takes what is in it and tries to sleep there
# climber     goes up as cheaply as he can and looks what that leaves him
# loser       is beaten and robbed, and gets up again
#
# They walk by the navmesh with W held down, look where they go, and use F, T and the mouse button. What they know is what
# one sees in the street: stalls, doors, who stands where. What is not played is said in the log as SKIPS.
# One minute is an hour of the city divided by five. The last line is LIFE=..., with what the life came to.
# =============================================================================
extends SceneTree

const REACH: float = 0.7
const EAT_TIME: float = 10.0

var player: CharacterBody3D
var camera: Camera3D
var rooms: Node
var crowd: Node
var records: Node
var air: Node
var tips: Node
var clock: Node
var needs: Node
var inventory: Node
var health: Node
var state: Node
var ticks: int = 0
var limit: float = 12.0 * 60.0
## What it came to.
var tally: Dictionary[String, float] = {
	"bowls": 0, "bites": 0, "drawers": 0, "coupons_found": 0, "robbed": 0, "refused": 0, "knockouts": 0, "slept": 0, "stuck": 0, "walked": 0, "weak_from_hunger": 0,
}
var _sent_away: Dictionary[Node3D, int] = {}
var _been: Dictionary[String, bool] = {}
var _was_dark: bool = false
var _health: float = 100.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var life := "homeless"
	for raw in OS.get_cmdline_user_args():
		if raw.begins_with("--life="):
			life = raw.substr(7)
		elif raw.begins_with("--minutes="):
			limit = float(raw.substr(10)) * 60.0
	change_scene_to_file("res://world/world.tscn")
	while get_first_node_in_group(&"tips") == null or get_first_node_in_group(&"player") == null:
		await process_frame
	for i in 30:
		await physics_frame
	player = get_first_node_in_group(&"player")
	camera = root.get_camera_3d()
	rooms = get_first_node_in_group(&"rooms")
	crowd = get_first_node_in_group(&"crowd_system")
	records = get_first_node_in_group(&"iris_records")
	air = get_first_node_in_group(&"on_air")
	tips = get_first_node_in_group(&"tips")
	clock = get_first_node_in_group(&"game_clock")
	needs = player.get_node(^"NeedsComponent")
	inventory = player.get_node(^"InventoryComponent")
	health = player.get_node(^"HealthComponent")
	state = root.get_node(^"PlayerState")
	records.refused.connect(func(_who: StringName) -> void: tally.refused += 1)
	say("%s begins at %s with %d tokens" % [life, player.global_position.round(), get_tokens()])
	await call("_live_as_" + life)
	_let_go()
	say("after %.0f min: %d coupons, %d tokens, owes %d, health %.0f, hunger %s, price on him %d" % [ticks / 3600.0, get_coupons(), get_tokens(), records.get_owed(_me()),
			health.current_health, ["none", "wanting", "failing"][needs.get_band(0)], air.get_price_on_player(3)])
	var parts := PackedStringArray()
	for key in tally:
		if tally[key] > 0.0:
			parts.append("%s=%.0f" % [key, tally[key]])
	print("LIFE=%s %s" % [life, " ".join(parts)])
	quit()


# -- Seven of them ---------------------------------------------------------------------

func _live_as_homeless() -> void:
	while is_time_left():
		if await eat():
			continue
		if needs.get_band(1) > 0 and is_inside() and await sleep():
			continue
		var door: RefCounted = find_door(func(other: RefCounted) -> bool: return not other.belongs_to_somebody() and not _been.has(other.key))
		if door == null or not await enter(door):
			if door == null:
				break
			continue
		await search_room()
		if needs.get_band(1) > 0:
			await sleep()
		await leave()


func _live_as_pickpocket() -> void:
	var first := 0
	while is_time_left() and get_coupons() < 40:
		if get_coupons() >= 10 and first == 0:
			first = ticks
			say("has ten, after %.0f s and %.0f robberies" % [ticks / 60.0, tally.robbed])
		if await eat():
			continue
		var mark := find_mark()
		if mark == null:
			await go_to(find_stall().stall.global_transform * Vector3(0.0, 0.0, 5.0), 60.0)
			await wait(3.0)
			continue
		await rob(mark)
		await wait(1.0)
	say("pattern %.2f, told of %d times" % [get_first_node_in_group(&"pattern").get_loudness(), air._notices.size()])


func _live_as_fugitive() -> void:
	await go_to(find_stall().stall.global_transform * Vector3(0.0, 0.0, 4.0), 150.0)
	for i in 6:
		var mark := find_mark()
		if mark != null:
			await rob(mark)
			await wait(16.0)
		else:
			await wait(4.0)
		if air.get_price_on_player(3) > 0 or not air._notices.is_empty():
			break
	say("told of: %d, price %d" % [air._notices.size(), air.get_price_on_player(3)])
	if air._notices.is_empty():
		say("nobody told")
	var door: RefCounted = find_door(func(other: RefCounted) -> bool: return not other.is_locked(clock.get_hour_of_day()))
	var began := ticks
	if door != null and await enter(door):
		var hunters := 0
		while is_time_left() and (not air._notices.is_empty()):
			await wait(5.0)
			hunters += int(player.get_node(^"NervesComponent").is_anybody_after_him())
			await sleep()
			if (ticks - began) / 60.0 > limit * 0.6:
				break
		say("hidden for %.0f s, %.1f o'clock: price %d, notices %d, somebody after him %d times" % [(ticks - began) / 60.0, clock.get_hour_of_day(), air.get_price_on_player(3), air._notices.size(), hunters])
		await leave()


func _live_as_debtor() -> void:
	records._get_account(_me())["credit"] = 0
	say("SKIPS: his eye is empty from the start")
	records.charge_or_owe(_me(), records.FARES.bed)
	say("SKIPS: a bed on credit, owes %d" % records.get_owed(_me()))
	var den: RefCounted = find_door(func(other: RefCounted) -> bool: return other.kind == 2)
	if not await enter(den):
		return
	await ask_teller()
	await leave()
	if tips.tip == null:
		say("nobody tells him anything")
		return
	say("told: %s" % tips.get_lines())
	await see_to_the_tip()
	while is_time_left() and not tips.halves.is_empty() and get_coupons() > 0:
		if not await enter(den):
			break
		await ask_teller()
		await leave()
		break
	await eat(true)
	say("a machine makes 3 of a coupon: he could pay %d of the %d he owes" % [mini(get_coupons() * 3, records.get_owed(_me())), records.get_owed(_me())])


func _live_as_burglar() -> void:
	for round in 3:
		var flat: RefCounted = find_door(func(other: RefCounted) -> bool: return other.belongs_to_somebody() and not _been.has(other.key))
		if flat == null or not is_time_left():
			break
		if not await enter(flat):
			continue
		await search_room()
		var was: float = clock.total_game_hours
		await sleep()
		say("  lies down in there: %s, %d people in" % ["slept" if clock.total_game_hours - was > 1.0 else "could not", get_people().size()])
		await leave()
		await eat()


func _live_as_climber() -> void:
	var shafts: Node = current_scene.get_children().filter(func(node: Node) -> bool: return String(node.name).begins_with("ShaftSystem"))[0]
	for floor in 2:
		say("SKIPS: the way to the lift")
		if not await ride_up(shafts, floor):
			break
		say("  on stratum %d with %d tokens; a bowl costs %d here" % [floor + 1, get_tokens(), [records.FARES.meal, records.FARES.meal_high, records.FARES.meal_glare][floor + 1]])
	var can_eat: bool = get_tokens() >= [3, 6, 12][_get_stratum()]
	var can_go_down: bool = get_tokens() >= records.FARES.shaft
	say("up there he can eat %s, go down %s" % [can_eat, can_go_down])
	var door: RefCounted = find_door(func(other: RefCounted) -> bool: return other.kind == 0)
	if door != null:
		say("SKIPS: the way to the nearest stores, %.0f m" % door.place.origin.distance_to(player.global_position))
		player.teleport_to(door.place * Vector3(0.0, 0.25, 2.0))
		await wait(1.0)
		if await enter(door):
			await search_room()
			await leave()


func _live_as_loser() -> void:
	for i in 6:
		inventory.try_add(load("res://data/items/coupon.tres"))
	say("SKIPS: the fight, he has lost it")
	load("res://player/player_components/nerves_component/knockout.gd").begin(player)
	await wait(9.0)
	say("comes to with %d coupons, health %.0f, in a room %s" % [get_coupons(), health.current_health, is_inside()])
	await search_room()
	await sleep()
	await leave()
	await _live_as_homeless()


# -- What one does -------------------------------------------------------------------------

## Hungry: out of his pocket, or else at a stall, with a coupon before the eye. False when he need not or cannot.
func eat(anyway: bool = false) -> bool:
	if needs.get_band(0) == 0 and not anyway:
		return false
	for stack: Dictionary in inventory.get_stacks():
		var item: Resource = stack["item"]
		if item.food_restore_hours > 0.0 and needs.consume_item(item, player):
			inventory.take(item.id)
			tally.bites += 1
			say("eats %s out of his pocket" % item.display_name)
			await wait(2.0)
			return true
	if get_coupons() == 0 and get_tokens() < records.FARES.meal:
		return false
	if is_inside():
		await leave()
	var stall: Node3D = find_stall(true).stall
	var with_coupon := get_coupons() > 0
	if not await go_to(stall.global_transform * ((stall.BOWL_AT if with_coupon else stall.EYE_AT) + Vector3(0.0, 0.0, 0.25)), 200.0):
		return false
	if state.stance != 0:
		await press(&"toggle_stance")
	look(stall.global_position)
	await press(&"interact", 1.4)
	if player.get_node(^"MealComponent").has_food():
		tally.bowls += 1
		await wait(EAT_TIME)
		say("a bowl; has %d coupons, %d tokens" % [get_coupons(), get_tokens()])
		return true
	say("!! no bowl at %s" % stall.global_position.round())
	tally.refused += 1
	_sent_away[stall] = ticks
	return true


func enter(door: RefCounted) -> bool:
	_been[door.key] = true
	if not await go_to(door.place * Vector3(0.0, 0.0, 2.4), 240.0):
		return false
	await step_to(door.place * Vector3(0.0, 0.0, 0.8), 4.0)
	look(door.place.origin)
	await wait(0.3)
	await press(&"interact", 4.2)
	await wait(1.0)
	if not is_inside():
		say("!! %s at %s did not open" % [door.get_title(), door.place.origin.round()])
		tally.stuck += 1
		return false
	say("in a %s%s, %d people" % [door.get_title().to_lower(), " he has broken into" if _get_room().is_trespass else "", get_people().size()])
	return true


func leave() -> void:
	if is_inside():
		## Round the furniture: along one wall, then the other, then through the middle.
		for side: float in [0.0, 0.42, -0.42]:
			var size: Vector3 = _get_room().plan.size
			if side != 0.0:
				await step_to(_get_room().global_transform * Vector3(size.x * side, 0.0, player_in_room().z), 3.0)
				await step_to(_get_room().global_transform * Vector3(size.x * side, 0.0, -0.9), 4.0)
			if await step_to(_get_room().global_transform * Vector3(0.0, 0.0, -0.7), 4.0):
				break
		await press(&"interact", 0.8)
		await wait(1.0)
	if is_inside():
		say("!! could not get out")
		tally.stuck += 1
		rooms.go_out(player)
		await wait(1.0)


func player_in_room() -> Vector3:
	return _get_room().global_transform.affine_inverse() * player.global_position


func search_room() -> void:
	if not is_inside():
		return
	var room: Node3D = _get_room()
	for at: Transform3D in room.plan.drawers:
		if not is_inside():
			return
		await step_to(room.global_transform * at * Vector3(0.0, 0.0, 0.1), 8.0)
		var had := get_coupons()
		await press(&"interact", 1.2)
		await wait(0.4)
		tally.drawers += 1
		tally.coupons_found += maxi(get_coupons() - had, 0)


func sleep() -> bool:
	if not is_inside() or _get_room().plan.bed == Transform3D.IDENTITY:
		return false
	var was: float = clock.total_game_hours
	await step_to(_get_room().global_transform * (_get_room().plan.bed.origin + Vector3(1.0, 0.0, 0.1)), 8.0)
	await press(&"interact", 1.2)
	await wait(6.5)
	var slept: bool = clock.total_game_hours - was > 1.0
	tally.slept += int(slept)
	return slept


func rob(who: CharacterBody3D) -> void:
	if state.stance == 0:
		await press(&"toggle_stance")
	var began := ticks
	var had := get_coupons()
	var towards := who.global_position
	while is_instance_valid(who) and not who.is_knocked_down() and ticks - began < 60 * 20:
		var far := _flat(who.global_position - player.global_position).length()
		if far > 2.5 and (ticks - began) % 20 == 0:
			var way := NavigationServer3D.map_get_path(player.get_world_3d().navigation_map, player.global_position, who.global_position, true)
			towards = way[1] if way.size() > 2 else who.global_position
		look(towards if far > 2.5 else who.global_position)
		_hold(&"move_forward", far > 1.05)
		_hold(&"sprint", far > 4.0)
		if far < 1.4:
			_let_go()
			await wait(0.12)
			_click(true)
			await wait(0.1)
			_click(false)
			await wait(0.75)
		else:
			await tick()
	_let_go()
	if not is_instance_valid(who) or not who.is_knocked_down():
		say("  he got away")
		if state.stance != 0:
			await press(&"toggle_stance")
		return
	await step_to(who.global_position, 3.0)
	await press(&"interact", 1.3)
	await wait(0.3)
	tally.robbed += 1
	tally.coupons_found += maxi(get_coupons() - had, 0)
	say("  robbed a %s of %d; pattern %.2f, price %d" % [who.archetype.archetype_name, get_coupons() - had, get_first_node_in_group(&"pattern").get_loudness(), air.get_price_on_player(3)])
	if state.stance != 0:
		await press(&"toggle_stance")
	## And off.
	await go_to(player.global_position + player.global_basis.z * 30.0, 8.0)


func ask_teller() -> void:
	await wait(1.2)
	if tips._teller == null or tips._teller.body == null:
		return
	await step_to(tips._teller.body.global_position + Vector3(0.8, 0.0, 0.0), 8.0)
	await press(&"interact", 1.2)
	await wait(0.5)


func see_to_the_tip() -> void:
	var door: RefCounted = tips.tip.door
	if not await enter(door):
		return
	await wait(0.6)
	var people := get_people()
	if tips.tip != null and not people.is_empty() and people[0].body != null:
		await rob(people[0].body)
	await search_room()
	say("the tip came to: %d coupons, %s" % [get_coupons(), tips.get_lines()])
	await leave()


func ride_up(shafts: Node, level: int) -> bool:
	var gate: Node3D = null
	for shaft: Array in shafts.shafts:
		if gate == null or shaft[level].global_position.distance_to(player.global_position) < gate.global_position.distance_to(player.global_position):
			gate = shaft[level]
	var service: Node = shafts._service
	player.teleport_to(gate.global_transform * Vector3(0.0, 0.25, 2.55))
	var began := ticks
	while not (service.phase == 2 and service.gate == gate and service._doors >= 1.0) and ticks - began < 60 * 15:
		await tick()
	await step_to(gate.global_transform * Vector3(0.0, 0.0, 0.12), 6.0)
	await wait(0.3)
	var had := get_tokens()
	await press(&"interact", 0.8)
	began = ticks
	while service.phase != 3 and ticks - began < 180:
		await tick()
	if service.phase != 3:
		say("!! the lift does not take him, he has %d" % get_tokens())
		tally.refused += 1
		return false
	while service.phase == 3:
		await tick()
	await wait(2.0)
	await step_to(service.gate.global_transform * Vector3(0.0, 0.0, 2.6), 6.0)
	say("the lift took %d and %.0f s" % [had - get_tokens(), (ticks - began) / 60.0])
	return true


# -- What one sees ------------------------------------------------------------------------------

## The nearest he can hope to walk to.
func find_door(is_it: Callable) -> RefCounted:
	var best: RefCounted = null
	var nearest := 420.0
	for door: RefCounted in rooms.get_doors():
		var far: float = door.place.origin.distance_to(player.global_position)
		if far < nearest and door.stratum == _get_stratum() and is_it.call(door):
			nearest = far
			best = door
	return best


## `for_food`: not where he has just been sent away.
func find_stall(for_food: bool = false) -> RefCounted:
	var best: RefCounted = null
	for stall: RefCounted in crowd.get_stalls():
		if for_food and _sent_away.get(stall.stall, -INF) > ticks - 60 * 90:
			continue
		if stall.stall.feeds() and (best == null or stall.stall.global_position.distance_to(player.global_position) < best.stall.global_position.distance_to(player.global_position)):
			best = stall
	return best


## Somebody who looks as if he had something, on his feet and near.
func find_mark() -> CharacterBody3D:
	var best: CharacterBody3D = null
	var nearest := 32.0
	for body: CharacterBody3D in crowd.get_bodies_out():
		if body.is_knocked_down() or body.is_seated() or body.archetype == null or body.archetype.pocket.y < 3 or not body.has_unsearched_pocket():
			continue
		var far := body.global_position.distance_to(player.global_position)
		if far < nearest and absf(body.global_position.y - player.global_position.y) < 2.0 and _get_way_to(body.global_position) < far * 1.5 + 4.0:
			nearest = far
			best = body
	return best


## On foot, metres, INF when the mesh does not lead there.
func _get_way_to(goal: Vector3) -> float:
	var way := NavigationServer3D.map_get_path(player.get_world_3d().navigation_map, player.global_position, goal, true)
	if way.is_empty() or _flat(way[-1] - goal).length() > 2.5:
		return INF
	var long := 0.0
	for i in range(1, way.size()):
		long += way[i].distance_to(way[i - 1])
	return long


func get_coupons() -> int:
	return inventory.get_count(&"coupon")


func get_tokens() -> int:
	return records.get_credit(_me())


func get_people() -> Array:
	return _get_room().crowd_of_it.people if is_inside() else []


func is_inside() -> bool:
	return _get_room() != null


func is_time_left() -> bool:
	return ticks / 60.0 < limit


func _get_room() -> Node3D:
	var room: Variant = load("res://world/rooms/rooms.gd").current
	return room if is_instance_valid(room) else null


func _get_stratum() -> int:
	return 0 if player.global_position.y < 1000.0 else 1 if player.global_position.y < 2500.0 else 2


func _me() -> StringName:
	return player.get_actor_id()


# -- The keys --------------------------------------------------------------------------------------

func tick() -> void:
	await physics_frame
	ticks += 1
	if ticks % 60 == 0 and needs.get_band(0) == 2:
		tally.weak_from_hunger += 1
	if health.current_health < _health - 4.0:
		var by := PackedStringArray()
		for body: CharacterBody3D in crowd.get_bodies_out():
			if body.get_node(^"IdleNPCController").get_foe() == player:
				by.append(body.archetype.archetype_name)
		say("  -%.0f health, %s" % [_health - health.current_health, "by " + ", ".join(by) if not by.is_empty() else "on his own, at %s" % player.global_position.round()])
	_health = health.current_health
	var is_dark: bool = load("res://core/ui/blackout/blackout.gd").is_going_on()
	if is_dark and not _was_dark:
		tally.knockouts += 1
		say("  his eyes go dark")
	_was_dark = is_dark


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await tick()


func look(to: Vector3) -> void:
	var way := to - player.global_position
	camera._on_foot.camera_target_yaw = atan2(-way.x, -way.z)


## By the navmesh, asked again every second: what is near is put there as he comes.
func go_to(goal: Vector3, seconds: float) -> bool:
	var began := ticks
	var map := player.get_world_3d().navigation_map
	var way := PackedVector3Array()
	var at := 0
	var stood := player.global_position
	var was_inside := is_inside()
	var at_its_end := 0
	var since := ticks
	var was_at := player.global_position
	while (ticks - began) / 60.0 < seconds:
		## The mesh goes no farther, and he sees no way either.
		if not way.is_empty() and _flat(way[-1] - player.global_position).length() < 1.6:
			at_its_end += 1
			if at_its_end > 60 * 2 and _flat(goal - player.global_position).length() < 3.2 and absf(goal.y - player.global_position.y) < 2.5:
				_let_go()
				return true
			if at_its_end > 60 * 5:
				break
		if is_inside() != was_inside or _was_dark:
			_let_go()
			await wait(6.0)
			say("carried off, is at %s" % player.global_position.round())
			return false
		if _flat(goal - player.global_position).length() < REACH and absf(goal.y - player.global_position.y) < 2.5:
			_let_go()
			return true
		if (ticks - began) % 60 == 0:
			way = NavigationServer3D.map_get_path(map, player.global_position, goal, true)
			at = 1
			tally.walked += _flat(player.global_position - stood).length()
			if ticks != began and _flat(player.global_position - stood).length() < 0.4:
				await press(&"jump")
				_hold([&"move_left", &"move_right"][(ticks / 60) % 2], true)
				await wait(0.5)
				_let_go()
			## The mesh leads through something he cannot go through. That is a fault to be seen to, and not his life.
			if ticks - since >= 60 * 9 and _flat(player.global_position - was_at).length() < 3.0:
				tally.stuck += 1
				say("!! the way leads through something at %s: SKIPS over it" % player.global_position.round())
				var on := at
				while on < way.size() - 1 and _flat(way[on] - player.global_position).length() < 7.0:
					on += 1
				player.teleport_to((way[on] if on < way.size() else goal) + Vector3.UP * 0.3)
				await wait(0.5)
			if ticks - since >= 60 * 9:
				since = ticks
				was_at = player.global_position
			stood = player.global_position
		while at < way.size() - 1 and _flat(way[at] - player.global_position).length() < 0.8:
			at += 1
		## The navmesh ends a step before every wall: the last of it he goes as he sees it.
		look(goal if way.is_empty() or at >= way.size() - 1 and _flat(way[-1] - player.global_position).length() < 1.2 else way[at])
		_hold(&"move_forward", true)
		_hold(&"sprint", _flat(goal - player.global_position).length() > 12.0)
		await tick()
	_let_go()
	say("!! did not get to %s, stands at %s" % [goal.round(), player.global_position.round()])
	tally.stuck += 1
	return false


## Straight there.
func step_to(goal: Vector3, seconds: float) -> bool:
	var began := ticks
	while (ticks - began) / 60.0 < seconds:
		if _flat(goal - player.global_position).length() < 0.35:
			break
		look(goal)
		_hold(&"move_forward", true)
		await tick()
	_let_go()
	return _flat(goal - player.global_position).length() < 0.6


func press(action: StringName, seconds: float = 0.1) -> void:
	_key(action, true)
	await wait(seconds)
	_key(action, false)
	await wait(0.12)


func _key(action: StringName, is_down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = is_down
	Input.parse_input_event(event)


func _click(is_down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = is_down
	event.position = root.get_visible_rect().size * 0.5
	event.global_position = event.position
	Input.parse_input_event(event)


func _hold(action: StringName, is_down: bool) -> void:
	if is_down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _let_go() -> void:
	for action: StringName in [&"move_forward", &"move_left", &"move_right", &"sprint"]:
		Input.action_release(action)


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


func say(what: String) -> void:
	print("LIFE %5.0f s %s  %s" % [ticks / 60.0, "%02d:%02d" % [int(clock.get_hour_of_day()), int(fmod(clock.get_hour_of_day(), 1.0) * 60.0)], what])

# =============================================================================
# ledger_cli.gd — what a day in the city costs and what comes in, out of the numbers the game runs on.
#
#   godot --headless --script res://tools/playtest/ledger_cli.gd
#
# Nothing is played here (that is lives_cli.gd): doors, drawers, pockets, prices and hours are read from where the
# game reads them, so whoever changes one of them sees at once what becomes of a day. The last lines are what must
# hold (docs/architecture/economy.md); if one does not, the exit code is 1.
# =============================================================================
extends SceneTree

const DRAWS: int = 4000

var _fares: Fares = preload("res://data/fares.tres")
var _bad: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	change_scene_to_file("res://world/world.tscn")
	while get_first_node_in_group(&"rooms") == null or get_first_node_in_group(&"tips") == null:
		await process_frame
	for i in 20:
		await physics_frame
	var player: Node3D = get_first_node_in_group(&"player")
	var needs: Node = player.get_node(^"NeedsComponent")
	var rooms: Node = get_first_node_in_group(&"rooms")
	var tips: Node = get_first_node_in_group(&"tips")
	var loot: GDScript = load("res://world/rooms/room_loot.gd")
	var kit: GDScript = load("res://world/rooms/room_kit.gd")

	## Awake 16 hours and asleep 8, and asleep hunger goes half as fast.
	var hungry_hours: float = 16.0 + 8.0 * needs.hunger_asleep
	var well: float = hungry_hours / needs.food_hours.x
	var badly: float = hungry_hours / needs.food_hours.y
	var day := well * _fares.meal + _fares.bed
	_say("A DAY BELOW, in tokens; a coupon is %d" % _fares.coupon_worth)
	_say("  never hungry %.1f bowls, never weak from it %.1f; a bowl is %d or a coupon, a bed %d or nothing on sacks" % [well, badly, _fares.meal, _fares.bed])
	_say("  a day as it should be %.0f, the barest %.0f; he begins with %d" % [day, badly * _fares.meal, _fares.start_credit])

	_say("NOBODY'S DRAWERS, round where he begins; they fill up again after %.0f h" % rooms.STAYS_SO)
	var free_coupons := 0.0
	var free_hours := 0.0
	for far: float in [200.0, 300.0, 500.0]:
		var coupons := 0.0
		var hours := 0.0
		var drawers := 0
		for door: RefCounted in rooms.get_doors():
			if door.belongs_to_somebody() or door.place.origin.distance_to(player.global_position) > far:
				continue
			var n: int = kit.get_plan(door.kind, door.look).drawers.size()
			var in_it: Vector3 = loot.expect(door.kind, door.stratum, DRAWS)
			drawers += n
			coupons += n * in_it.x
			hours += n * in_it.y
		var days: float = rooms.STAYS_SO / 24.0
		_say("  %3.0f m: %2d drawers, %.1f coupons and food for %.0f h in all of them; a day %.1f coupons, %.0f h" % [far, drawers, coupons, hours, coupons / days, hours / days])
		if is_equal_approx(far, 300.0):
			free_coupons = coupons / days
			free_hours = hours / days

	_say("SOMEBODY'S, one drawer")
	var theirs := {}
	for what: Array in [[1, 0, "a flat below"], [3, 0, "a workshop below"], [1, 1, "a flat of the Manifold"], [4, 1, "an office"], [5, 2, "a residence of the Glare"], [4, 2, "an office of the Glare"]]:
		var in_it: Vector3 = loot.expect(what[0], what[1], DRAWS)
		theirs[what[2]] = in_it
		_say("  %-26s %.1f coupons, food for %.1f h, and things a den gives %.1f for" % [what[2], in_it.x, in_it.y, in_it.z])

	_say("POCKETS IN THE STREETS BELOW")
	var mix: Resource = load("res://data/crowd/street_mix.tres")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var in_pockets := 0.0
	var worth_it := 0
	for i in DRAWS:
		var pocket: Vector2i = mix.pick(random).pocket
		var found := random.randi_range(pocket.x, pocket.y)
		in_pockets += found
		worth_it += int(found > 0)
	in_pockets /= DRAWS
	_say("  %.1f coupons on whoever comes along, something on %d of 100; a cook has %s" % [in_pockets, worth_it * 100 / DRAWS, load("res://data/npc_archetypes/cook.tres").pocket])

	var tip: float = (tips.WORTH.x + tips.WORTH.y) * 0.5
	_say("A TIP")
	_say("  in a den %.0f coupons, half of it his: %.1f; for the lenders %.0f tokens in the Manifold, %.0f in the Glare" % [tip, tip * 0.5,
			(tips.WORTH_TO_LENDERS[1].x + tips.WORTH_TO_LENDERS[1].y) * 0.5 * tips.HIS_PART, (tips.WORTH_TO_LENDERS[2].x + tips.WORTH_TO_LENDERS[2].y) * 0.5 * tips.HIS_PART])

	_say("UP THERE")
	var manifold: float = well * _fares.meal_high + 3.0 * _fares.bed_hour
	var glare: float = well * _fares.meal_glare + 2.0 * _fares.quiet_hour
	var pattern: GDScript = load("res://core/world/pattern/pattern.gd")
	var feared: float = _get_middle("mechanic") * pattern.CARRY_LEAST
	var trip: float = 4.0 * (theirs["a residence of the Glare"].z + theirs["an office of the Glare"].z) * 0.5 - _fares.shaft / float(_fares.coupon_worth)
	_say("  once they are afraid of him a mechanic below has %.1f coupons; four drawers of the Glare, less the lift, %.1f" % [feared, trip])
	_say("  up %d, and down for nothing; a day in the Manifold %.0f, in the Glare %.0f, below %.0f" % [_fares.shaft, manifold, glare, day])

	_say("WHAT MUST HOLD")
	_hold("what is nobody's feeds him badly: food for 6 to 15 h a day within 300 m", free_hours >= 6.0 and free_hours <= 15.0)
	_hold("and gives him no money: less than a bowl and a half a day", free_coupons <= 1.5)
	_hold("a strange drawer is worth more than three of nobody's", theirs["a flat below"].x > 3.0 * loot.expect(0, 0, DRAWS).x)
	_hold("robbing whoever comes along is not a day", in_pockets < well)
	_hold("robbing somebody who has it is one of bowls", _get_middle("mechanic") >= well and _get_middle("clerk") >= well)
	_hold("one tip is, without the bed, and no more than two", tip * 0.5 >= well and tip * 0.5 <= well * 2.0)
	_hold("what he begins with is a day and not two", _fares.start_credit >= day and _fares.start_credit < day * 2.0)
	_hold("higher up there is more to take", theirs["a residence of the Glare"].z > theirs["an office"].z and theirs["an office"].z > theirs["a flat below"].x)
	_hold("and it costs more to live", glare > manifold and manifold > day)
	_hold("who is feared cannot live off the street any more", feared < 1.0)
	_hold("and a way up and back is a day or two for him, with the bed", trip >= day / _fares.coupon_worth and trip <= day / _fares.coupon_worth * 2.0)
	_say("LEDGER=%s" % ("PASS" if _bad == 0 else "FAIL %d" % _bad))
	quit(0 if _bad == 0 else 1)


func _get_middle(kind: String) -> float:
	var pocket: Vector2i = load("res://data/npc_archetypes/%s.tres" % kind).pocket
	return (pocket.x + pocket.y) * 0.5


func _hold(what: String, holds: bool) -> void:
	_bad += int(not holds)
	_say("  %s %s" % ["ok  " if holds else "NO  ", what])


func _say(what: String) -> void:
	print("LEDGER %s" % what)

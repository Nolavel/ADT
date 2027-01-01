# =============================================================================
# service.gd — Service: what one can buy for the body in the Manifold and the Glare, what it
# costs and what it does (docs/architecture/needs.md).
#
# The same needs are served in every stratum: from a barrel and a bowl over the ice, out of
# a wall in the Manifold, at a table in the Glare. What changes is the price and who bends.
# =============================================================================
extends RefCounted
class_name Service

enum Kind { BROTH, TEA, BED, BATH, HEAT, DINNER, WHITE_TEA, QUIET_HOUR, MEND, CLEAN }

const TITLES: Array[String] = ["HOT BOWL", "TEA", "BED, ONE HOUR", "HOT BATH", "HEAT", "DINNER", "WHITE TEA", "A QUIET HOUR", "SKIN AND BONE", "LIGHT WASH"]
## A cup is worth so many hours without a meal, and awake.
const CUP: Vector2 = Vector2(2.0, 1.5)
## Lying in hot water, so many awake.
const BATH_RESTS: float = 2.0
## Whoever has just had it is not offered it again.
const HAD_ENOUGH: float = 0.97
const RESTED: float = 0.9


static func get_price(kind: Kind) -> int:
	var fares := IrisRecords.FARES
	return [fares.meal_high, fares.cup, fares.bed_hour, fares.bath, fares.heat, fares.dinner, fares.cup_glare, fares.quiet_hour, fares.mend, fares.clean][kind]


static func get_caption(kind: Kind) -> String:
	return "%s  %d" % [TITLES[kind], get_price(kind)]


## Whether the body has any use for it at the moment.
static func is_wanted(kind: Kind, player: Node) -> bool:
	var needs := _get_needs(player)
	var is_hungry := needs.get_ratio(NeedsComponent.Need.FOOD) < HAD_ENOUGH
	var is_tired := needs.get_ratio(NeedsComponent.Need.SLEEP) < RESTED
	var is_cold := needs.get_ratio(NeedsComponent.Need.WARMTH) < HAD_ENOUGH
	match kind:
		Kind.BROTH, Kind.DINNER: return is_hungry
		Kind.BED, Kind.QUIET_HOUR: return is_tired
		Kind.HEAT: return is_cold
		Kind.BATH: return is_cold or is_tired
		Kind.MEND: return _get_wounds(player).is_hurt() or _get_wounds(player).is_easy_prey()
		Kind.CLEAN: return _get_wounds(player).blood > 0.0
	return is_hungry or is_tired


## It has been paid for.
static func give(kind: Kind, player: CharacterBody3D) -> void:
	var needs := _get_needs(player)
	match kind:
		Kind.BROTH, Kind.DINNER:
			needs.eat()
		Kind.TEA, Kind.WHITE_TEA:
			needs.eat(CUP.x)
			needs.rest(CUP.y)
		Kind.BATH:
			needs.warm_up()
			needs.rest(BATH_RESTS)
		Kind.HEAT:
			needs.warm_up()
		Kind.BED, Kind.QUIET_HOUR:
			Night.begin(player, Night.Place.BY_THE_HOUR if kind == Kind.BED else Night.Place.ROOM, Night.BY_THE_HOUR, Night.HOURS_BY_THE_HOUR)
		Kind.MEND:
			Sweep.begin(player, Sweep.MENDS, _get_wounds(player).mend.bind(1.0))
		Kind.CLEAN:
			Sweep.begin(player, Sweep.CLEANS, _get_wounds(player).clean)


static func _get_needs(player: Node) -> NeedsComponent:
	return player.get_node(^"NeedsComponent") as NeedsComponent


static func _get_wounds(player: Node) -> WoundsComponent:
	return player.get_node(^"WoundsComponent") as WoundsComponent

# =============================================================================
# job.gd — Job: what the green signs of the Manifold want of one, and what they pay
# (docs/architecture/money.md). Shift is somebody at it.
#
# All of it is paid for with the body. It is hungry and tired afterwards by as many hours as
# went by, and what an hour of work brings is less than an hour of living up there costs.
# =============================================================================
extends RefCounted
class_name Job

enum Kind { HANDS, NIGHT, WELDER, DOUBLE }

const TITLES: Array[String] = ["WORK", "NIGHT SHIFT", "WELDING", "DOUBLE SHIFT"]
## From when to when there is a night shift.
const NIGHT: Vector2 = Vector2(22.0, 6.0)
## A double one is paid for all at once, and not at all to whoever leaves before.
const DOUBLE_HOURS: int = 8
## Health an hour of welding costs.
const BURNS: float = 2.5


static func get_wage(kind: Kind) -> int:
	var fares := IrisRecords.FARES
	return [fares.hour_of_hands, fares.hour_at_night, fares.hour_of_welding, fares.double_shift][kind]


static func get_caption(kind: Kind) -> String:
	return "%s  +%d" % [TITLES[kind], get_wage(kind)]


## What stands on the box beside the window.
static func get_terms(kind: Kind) -> String:
	return "+%d / %d H" % [get_wage(kind), DOUBLE_HOURS] if kind == Kind.DOUBLE else "+%d / H" % get_wage(kind)


static func is_on(kind: Kind, hour_of_day: float) -> bool:
	return kind != Kind.NIGHT or hour_of_day >= NIGHT.x or hour_of_day < NIGHT.y


## They look at one before they take one on, and every hour after.
static func is_fit(kind: Kind, player: Node) -> bool:
	var needs := player.get_node(^"NeedsComponent") as NeedsComponent
	var health := player.get_node(^"HealthComponent") as HealthComponent
	for need: int in [NeedsComponent.Need.FOOD, NeedsComponent.Need.SLEEP]:
		if needs.get_band(need) == NeedsComponent.Band.FAILING:
			return false
	return kind != Kind.WELDER or health.get_band() != HealthComponent.Band.CRITICAL

# =============================================================================
# knockout.gd — Knockout: beaten with bare hands he goes down and comes to again, in the same place and
# with nothing in his pockets. An hour is gone. Nothing is taken back: only a weapon kills.
# =============================================================================
extends RefCounted
class_name Knockout

const HOURS: float = 1.0
const STAYS_SHUT: float = 2.2
## What he wakes with, of his health and his strength.
const HEALTH: float = 0.4
const STRENGTH: float = 0.25
## Who has just been cleaned out is no prey for a while, seconds.
const LEFT_ALONE: float = 300.0


## False if his eyes are shut already.
static func begin(player: CharacterBody3D) -> bool:
	if not Blackout.begin(player, STAYS_SHUT, _lie_there.bind(player)):
		return false
	player.go_down()
	return true


static func _lie_there(player: CharacterBody3D) -> void:
	var tree := player.get_tree()
	(tree.get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem).total_game_hours += HOURS
	var was_robbed: bool = player.lose_what_is_loose() > 0
	(tree.get_first_node_in_group(OnAir.GROUP) as OnAir).leave_him_alone(LEFT_ALONE)
	var health := player.get_node(^"HealthComponent") as HealthComponent
	health.heal(health.max_health, health.max_health * HEALTH)
	var strength := player.get_node(^"StaminaComponent") as StaminaComponent
	strength.wear(strength.max_stamina)
	strength.restore_stamina(strength.get_effective_max_stamina() * STRENGTH)
	## He still lies there when his eyes open.
	await tree.create_timer(STAYS_SHUT + Blackout.OPENS * 0.45, false).timeout
	if not is_instance_valid(player) or player.is_dead():
		return
	player.get_up_again()
	await tree.create_timer(TubeFlight.GETS_UP, false).timeout
	if was_robbed and is_instance_valid(player):
		player.find_pockets_empty()

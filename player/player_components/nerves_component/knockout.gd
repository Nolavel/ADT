# =============================================================================
# knockout.gd — Knockout: beaten with bare hands he goes down, and it throws him back.
#
# He comes to somewhere else: put out of the way in the stores of some house near there (Rooms), or, higher up,
# in the cell of the Manifold (Precinct). He has nothing about him any more and is so tired that the body gives way. What he was
# at he has to begin again from below. Nothing else is taken back: only a weapon kills.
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
## Nobody carries him only round the corner, nor right across the island, metres.
const CARRIED: Vector2 = Vector2(60.0, 420.0)
## What nobody who robs people with his fists takes along: it is known by its number. It lies where he lay.
const LEFT_LYING: Dictionary[StringName, PackedScene] = {
	&"carbine": preload("res://world/interactables/carbine/carbine.tscn"),
}


## False if his eyes are shut already.
static func begin(player: CharacterBody3D) -> bool:
	if not Blackout.begin(player, STAYS_SHUT, _carry_him_off.bind(player)):
		return false
	player.go_down()
	return true


static func _carry_him_off(player: CharacterBody3D) -> void:
	var tree := player.get_tree()
	var from := player.global_position
	(tree.get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem).total_game_hours += HOURS
	var lost: Array[StringName] = player.lose_everything()
	for item in lost:
		if LEFT_LYING.has(item):
			_leave_lying(LEFT_LYING[item], from, tree)
	(tree.get_first_node_in_group(OnAir.GROUP) as OnAir).leave_him_alone(LEFT_ALONE)
	var health := player.get_node(^"HealthComponent") as HealthComponent
	health.heal(health.max_health, health.max_health * HEALTH)
	(player.get_node(^"NeedsComponent") as NeedsComponent).exhaust()
	var strength := player.get_node(^"StaminaComponent") as StaminaComponent
	strength.wear(strength.max_stamina)
	strength.restore_stamina(strength.get_effective_max_stamina() * STRENGTH)
	if from.y > WorldSystems.STRATUM_DOGGERLAND_TOP:
		Precinct.take_in(player, "LAY ABOUT")
	else:
		player.wake_at(from, 0.0)
		(tree.get_first_node_in_group(Rooms.GROUP) as Rooms).put_him_away(Rooms.to_street(from), CARRIED.x, CARRIED.y)
	## He still lies there when his eyes open.
	player.go_down()
	player.set_movement_enabled(false)
	await tree.create_timer(STAYS_SHUT + Blackout.OPENS * 0.45, false).timeout
	if not is_instance_valid(player) or player.is_dead():
		return
	player.get_up_again()
	await tree.create_timer(TubeFlight.GETS_UP, false).timeout
	if not lost.is_empty() and is_instance_valid(player):
		player.find_pockets_empty()


static func _leave_lying(what: PackedScene, at: Vector3, tree: SceneTree) -> void:
	var thing := what.instantiate() as RigidBody3D
	thing.freeze = true
	tree.current_scene.add_child(thing)
	thing.global_position = at + Vector3.UP * 0.1
	thing.rotation = Vector3(0.0, randf() * TAU, PI * 0.5)

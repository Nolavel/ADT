# =============================================================================
# nerves_component.gd — NervesComponent: to wait beside somebody dangerous costs more than to strike.
#
# Not beside whoever comes by: beside those who have made up their mind to something. One waits for a
# victim, one looks for him, two are at it already. His breath goes faster, his heart beats in his eyes,
# and his strength goes. The first blow lets him off and gives some of it back. Nobody tells the player to
# strike first; it is only easier (docs/architecture/nerves.md).
#
# Whoever has none left cannot run, hits like a child, and one sees that (WoundsComponent.is_easy_prey()).
# =============================================================================
extends Node
class_name NervesComponent

## The same as Uproar.WATCHES_FROM: from where one could make something of it one feels it, metres.
const NEAR: float = 17.0
const SAME_FLOOR: float = 3.5
const LOOKS_EVERY: float = 0.25
## Strength a second, of 100: waiting, and with blows going back and forth.
const WAITS: float = 3.0
const FIGHTS: float = 1.0
## So near somebody is after him, metres.
const AFTER_HIM: float = 45.0
## So long after a blow given or taken it is still a fight, seconds.
const STILL_AT_IT: float = 6.0
## The first blow gives so much of all his strength back, if he had been waiting for so long, and not every time.
const GIVES_BACK: float = 0.25
const WAITED: float = 4.0
const AGAIN: float = 25.0
## Seconds until it has him, and until it lets go.
const TAKES_HOLD: float = 3.0
const LETS_GO: float = 5.0
## With so little left he is done, and until he has so much again.
const SPENT: float = 0.05
const RESTED: float = 0.3
## What a blow of his is worth then.
const FEEBLE: float = 0.55
## From one beat of the heart to the next, seconds: at first, and at the worst.
const BEATS: Vector2 = Vector2(0.85, 0.55)

## 0 to 1, how much it has him.
var tension: float = 0.0

var _player: CharacterBody3D
var _stamina: StaminaComponent
var _pattern: Pattern = null
var _air: OnAir = null
var _crowd: CrowdSystem = null
var _is_spent: bool = false
var _is_waiting: bool = false
var _waited: float = 0.0
var _fought: float = -INF
var _relieved: float = -INF
var _now: float = 0.0
var _until_look: float = 0.0
var _until_beat: float = 0.0


func _ready() -> void:
	name = "NervesComponent"
	_player = get_parent() as CharacterBody3D
	_stamina = _player.get_node(^"StaminaComponent") as StaminaComponent
	for blow: Signal in [_player.punch_landed, _player.shot_landed]:
		blow.connect(_on_blow.unbind(1))


func _physics_process(delta: float) -> void:
	_now += delta
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOKS_EVERY
		_is_waiting = _can_mind() and is_near_danger()
	var is_fighting := _now - _fought < STILL_AT_IT
	if is_fighting:
		_waited = 0.0
		_stamina.wear(FIGHTS * delta)
	elif _is_waiting:
		_waited += delta
		## Whoever runs pays for that already.
		if not _stamina.is_consuming_stamina:
			_stamina.wear(WAITS * delta)
	else:
		_waited = 0.0
	var holds := _is_waiting and not is_fighting
	tension = move_toward(tension, 1.0 if holds else 0.0, delta / (TAKES_HOLD if holds else LETS_GO))
	_beat(delta)
	var left := _stamina.get_stamina_ratio()
	_is_spent = left < RESTED if _is_spent else left <= SPENT


## Neither run nor hit back properly.
func is_spent() -> bool:
	return _is_spent


func get_worth_of_a_blow() -> float:
	return FEEBLE if _is_spent else 1.0


## He has been hit: that is no waiting any more.
func note_a_blow() -> void:
	_fought = _now


## Somebody near him has made up their mind to something.
func is_near_danger() -> bool:
	if _crowd == null and not _find_others():
		return false
	var here := _player.global_position
	var is_looked_for := _air.get_price_on_player(WitnessReport.ObservationLevel.FACE) > 0
	## Those below leave him alone whom they know by his ways, and he knows that they do.
	var is_feared := _pattern.get_band() != Pattern.Band.QUIET or _air.is_left_alone()
	for body in _crowd.get_bodies_out():
		if body.is_knocked_down() or not _is_near(here, body.global_position):
			continue
		var head := body.get_node(^"IdleNPCController") as IdleNPCController
		if head.is_fighting() or head.lies_in_wait and not is_feared \
				or is_looked_for and body.archetype != null and body.archetype.takes_at > 0:
			return true
	if is_looked_for:
		for node in get_tree().get_nodes_in_group(ActorBase.GROUP_PERCEIVED_ACTOR):
			if node is DroneBase and _is_near(here, (node as DroneBase).global_position, NEAR):
				return true
	return false


## With somebody after him nobody sleeps: whoever fights him, whoever is telling of him this moment, whoever lives
## here and has him in the room, and those who have come for their half.
func is_anybody_after_him() -> bool:
	if _crowd == null and not _find_others():
		return false
	var here := _player.global_position
	for body in _crowd.get_bodies_out():
		if body.is_knocked_down() or body.global_position.distance_to(here) > AFTER_HIM:
			continue
		## Behind a door he is out of it for whoever is in the street over his head.
		if Rooms.is_inside() and not Rooms.current.has_point(body.global_position):
			continue
		var head := body.get_node(^"IdleNPCController") as IdleNPCController
		if head.get_foe() == _player or head.has_active_witness_report():
			return true
	for node in get_tree().get_nodes_in_group(ActorBase.GROUP_PERCEIVED_ACTOR):
		var drone := node as DroneBase
		if drone != null and not Rooms.is_inside() and not drone.is_destroyed() and drone.global_position.distance_to(here) < AFTER_HIM:
			for part in drone.get_children():
				if part is PatrolDroneController and (part as PatrolDroneController).is_spotlight_active():
					return true
	return Rooms.is_inside() and Rooms.current.crowd_of_it.is_minding_him() \
			or (get_tree().get_first_node_in_group(Tips.GROUP) as Tips).are_they_at_him()


func _is_near(here: Vector3, at: Vector3, higher: float = SAME_FLOOR) -> bool:
	return absf(at.y - here.y) < higher and here.distance_squared_to(at) < NEAR * NEAR


func _can_mind() -> bool:
	return PlayerState.mode == PlayerState.Mode.ON_FOOT and not _player.is_dead() and not Blackout.is_going_on()


## In his eyes and in his ears, the faster the longer it has him.
func _beat(delta: float) -> void:
	if tension < 0.3:
		_until_beat = 0.0
		return
	_until_beat -= delta
	if _until_beat > 0.0:
		return
	var much := (tension - 0.3) / 0.7
	_until_beat = lerpf(BEATS.x, BEATS.y, much)
	SoundSystems.play(&"heart_beats")
	get_tree().call_group(DamageVignette.GROUP, &"beat", lerpf(0.5, 0.95, much))
	get_tree().call_group(GrainEffect.GROUP, &"beat", lerpf(0.5, 0.95, much))


func _on_blow() -> void:
	if _waited > WAITED and _now - _relieved > AGAIN:
		_relieved = _now
		_stamina.restore_stamina(_stamina.get_effective_max_stamina() * GIVES_BACK)
		tension = 0.0
		_player.say_it_is_out()
	_fought = _now


func _find_others() -> bool:
	_crowd = get_tree().get_first_node_in_group(CrowdSystem.GROUP) as CrowdSystem
	_air = get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir
	_pattern = get_tree().get_first_node_in_group(Pattern.GROUP) as Pattern
	return _crowd != null and _crowd.hush != null and _air != null and _pattern != null

# =============================================================================
# seat_component.gd — SeatComponent: the player and the interact key at a seat.
#
# In front of a free seat, looking at it, F is "sit down"; on the seat it is "get
# up". It takes the key through InputSystems.claim_interact() like a hover door
# does, and only when nobody else has it and nothing lies there to be picked up.
#
# Sitting itself is not here: Sitting does it for everybody.
# =============================================================================
extends Node
class_name SeatComponent

## All the seats of the city are asked, so not every tick.
const LOOK_TICKS: int = 4
const HOLD_TIME: float = 0.28
## On a bench in the open: let go before that, and one gets up; hold it, and one lies down (Night).
const GETS_UP_UNTIL: float = 0.5
const SLEEPS_AFTER: float = 1.5
## The prompt pins directly onto the seat / steering yoke.
const PROMPT_UP: float = 0.24

var _player: CharacterBody3D
var _interact: InteractComponent
var _sitting: Sitting
var _seats: Seats = null
var _place: int = -1
var _anchor := Marker3D.new()
var _is_done: bool = false
var _offers_sleep: bool = false
var _has_key_to_get_up: bool = false
var _prompt: HoldPrompt = null


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_interact = _player.get_node_or_null(^"InteractComponent") as InteractComponent
	_sitting = Sitting.of(_player)


func _exit_tree() -> void:
	InputSystems.release_interact(self)
	if _anchor != null and is_instance_valid(_anchor):
		_anchor.queue_free()


func _physics_process(_delta: float) -> void:
	if _sitting.is_sitting():
		## While he was stepping up to it the seat was still in front of him.
		_let_go()
		if not InputSystems.is_interact_claimed():
			InputSystems.claim_interact(self)
			_has_key_to_get_up = true
		_offer_sleep(_has_key_to_get_up and _can_sleep_here())
		return
	_offer_sleep(false)
	if _has_key_to_get_up:
		_has_key_to_get_up = false
		InputSystems.release_interact(self)
	if Engine.get_physics_frames() % LOOK_TICKS == 0:
		_look_for_a_seat()


# -- The interact key, see InputSystems -----------------------------------

func on_interact_claimed() -> void:
	_is_done = _sitting.is_sitting() and _sitting.seats.is_locked
	if _seats != null or _offers_sleep:
		_get_prompt().set_holding(true)


func on_interact_held(duration: float) -> void:
	if _is_done:
		return
	if _offers_sleep:
		_get_prompt().set_progress(clampf((duration - GETS_UP_UNTIL) / (SLEEPS_AFTER - GETS_UP_UNTIL), 0.0, 1.0))
		if duration >= SLEEPS_AFTER:
			_is_done = true
			_offer_sleep(false)
			if not Night.is_kept_awake(_player):
				Night.begin_outside(_player)
		return
	if _seats != null:
		_get_prompt().set_progress(clampf(duration / HOLD_TIME, 0.0, 1.0))
	if duration < HOLD_TIME:
		return
	_is_done = true
	if _sitting.is_sitting():
		_sitting.stand()
	elif _seats != null:
		var seats := _seats
		var place := _place
		_let_go()
		if _is_bench(seats):
			var stand_pos: Vector3 = seats.get_front(place)
			var seat_xf: Transform3D = seats.get_place(place)
			var seat_yaw: float = seat_xf.basis.get_euler().y + PI
			var align: InteractAlign = InteractAlign.of(_player)
			if align != null:
				align.approach_and_do(stand_pos, seat_xf.origin, func() -> void:
					if is_instance_valid(seats) and seats.is_free(place) and not _sitting.is_sitting():
						_sitting.sit(seats, place)
				, Callable(), seat_yaw)
				return
		_sitting.sit(seats, place)


func on_interact_released(duration: float) -> void:
	if _offers_sleep and not _is_done:
		_get_prompt().set_holding(false)
		_get_prompt().set_progress(0.0)
		if duration < GETS_UP_UNTIL:
			_sitting.stand()
		return
	if _seats != null and not _is_done:
		_get_prompt().set_holding(false)
		_get_prompt().set_progress(0.0)


# -- Asleep where one sits ------------------------------------------------

## Something that stays where it is and that nobody drives.
func _is_bench(seats: Seats) -> bool:
	return not seats.has_controls and not seats.leans and not (seats.get_parent() is HoverCar) \
			and not (seats.get_parent() is HoverBus) and not (seats.get_parent() is MetroCar)


func _can_sleep_here() -> bool:
	return _is_bench(_sitting.seats) and not _sitting.is_on_the_way() and Night.is_possible()


func _offer_sleep(is_offered: bool) -> void:
	if is_offered == _offers_sleep:
		return
	_offers_sleep = is_offered
	if not is_offered:
		_anchor.get_parent().remove_child(_anchor)
		_get_prompt().hide_prompt()
		return
	_sitting.seats.add_child(_anchor)
	_anchor.position = _sitting.seats.places[_sitting.place] * Vector3(0.0, PROMPT_UP, -0.5)
	_get_prompt().show_prompt(_anchor, "SLEEP HERE")


# -- What is in front of one ----------------------------------------------

func _look_for_a_seat() -> void:
	var seats: Seats = null
	var place := -1
	if _can_sit():
		var yaw: float = _player.get_camera_yaw()
		var look := Vector3(-sin(yaw), 0.0, -cos(yaw))
		for node in get_tree().get_nodes_in_group(Seats.GROUP):
			var candidate := node as Seats
			if candidate.is_far_from(_player.global_position):
				continue
			var found := candidate.find(_player.global_position, look)
			if found >= 0:
				seats = candidate
				place = found
				## The wheel before any other seat.
				if candidate.has_controls:
					break
	if seats == _seats and place == _place:
		return
	_let_go()
	if seats == null:
		return
	_seats = seats
	_place = place
	seats.add_child(_anchor)
	_anchor.position = seats.places[place].origin + Vector3.UP * PROMPT_UP
	InputSystems.claim_interact(self)
	_get_prompt().show_prompt(_anchor, _seat_caption(seats))


func _seat_caption(seats: Seats) -> String:
	var owner_node: Node = seats.get_parent()
	if owner_node is HoverCar:
		return "TAXI" if (owner_node as HoverCar).is_taxi else "HOVER"
	if owner_node is HoverBus:
		return "BUS"
	if seats.has_controls and owner_node is HoverBase:
		return "HOVER" if seats.caption.is_empty() else seats.caption
	return "SEAT" if seats.caption.is_empty() else seats.caption


func _can_sit() -> bool:
	if PlayerState.mode != PlayerState.Mode.ON_FOOT or not _player.is_movement_enabled():
		return false
	if InputSystems.is_interact_claimed() and _seats == null:
		return false
	return _interact == null or not _interact.is_target_in_prompt_range()


func _let_go() -> void:
	if _seats == null:
		return
	_seats = null
	_place = -1
	if _anchor.get_parent() != null:
		_anchor.get_parent().remove_child(_anchor)
	_get_prompt().hide_prompt()
	InputSystems.release_interact(self)


func _get_prompt() -> HoldPrompt:
	if not is_instance_valid(_prompt):
		_prompt = get_tree().get_first_node_in_group(HoldPrompt.GROUP_HOLD_PROMPT) as HoldPrompt
	return _prompt

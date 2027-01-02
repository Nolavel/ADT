# =============================================================================
# gusts.gd — Gusts: what a hover does to the street when it goes over it too low.
#
# The wind behind it takes whatever somebody has in an open hand. At a stall that is their food: it is
# gone, over the edge or into somebody else's face, and the cook calls the next one. It costs less to lose
# a meal than to run after it.
#
# One is warned as the street is: one hears it come, the stall rattles, and whoever knows this city turns
# their back to it. That keeps the food, his as well as theirs, and nobody says so
# (docs/architecture/gusts.md).
#
# Who comes over low: now and then somebody in a hurry (LowPass), and he himself at the wheel.
# =============================================================================
extends Node3D
class_name Gusts

## Seconds he has to be about near a stall until somebody comes over, and between any two.
const EVERY: Vector2 = Vector2(60.0, 130.0)
const LEAST_GAP: float = 90.0
## While he eats it is that likely, if he has seen it happen to others before.
const WHILE_HE_EATS: float = 0.4
## How near a stall that is, and another floor is another street.
const ABOUT: float = 24.0
const SAME_FLOOR: float = 3.5
## It takes what is so near to its line, metres.
const REACH: float = 11.0
## Seconds before it is there.
const RATTLES: float = 2.5
const THEY_TURN: Vector2 = Vector2(1.2, 2.1)
const SHAKES_ALL: float = 0.22
## Those who have eaten here before.
const KNOW_IT: float = 0.7
## The wind comes a moment after the hover.
const LAGS: float = 0.12
## Anything more than side by side with it counts as one's back.
const BACK: float = 0.25
## A wall behind him or a roof over him is as good, from so near.
const COVER: float = 3.0
const COOK_CALLS: float = 1.1
const COOK_MINDS: float = 9.0
## Somebody to end up in the face of: how far down the wind, and how far off its line.
const FACES: Vector2 = Vector2(3.5, 16.0)
const FACES_ASIDE: float = 0.8
## At the wheel: as fast, as near, and no more often than that.
const HIS_PACE: float = 12.0
const HIS_REACH: float = 8.0
const HIS_AGAIN: float = 2.5
const LOOK_TICKS: int = 6

const WORD: StringName = &"cook_next"

var _player: CharacterBody3D = null
var _crowd: CrowdSystem = null
var _respite: Respite = null
var _fleet: HoverFleet = null
var _dust: GustDust = null
var _pass: LowPass = null
## Lines still to be tried, one a tick.
var _tries: Array[LowPass] = []
var _waits: float = randf_range(EVERY.x * 0.5, EVERY.x)
var _since_last: float = LEAST_GAP
var _since_his: float = HIS_AGAIN
var _was_eating: bool = false
## He has been there when it happened.
var _has_seen: bool = false
var _has_rattled: bool = false
var _has_turned: bool = false
var _has_blown: bool = false
var _is_drawn: bool = false


func _ready() -> void:
	name = "Gusts"
	add_to_group(Heard.GROUP)
	_fleet = HoverFleet.new(1)
	add_child(_fleet)
	_dust = GustDust.new()
	add_child(_dust)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_respite = context.get_system(Respite) as Respite


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_since_last += delta
	_since_his += delta
	if _pass != null:
		_fly(delta)
	elif not _tries.is_empty():
		_try_a_line()
	elif Engine.get_physics_frames() % LOOK_TICKS == 0:
		_think_of_one(LOOK_TICKS * delta)
	if Engine.get_physics_frames() % LOOK_TICKS == 3:
		_look_how_he_drives()


func _process(_delta: float) -> void:
	if _pass == null and not _is_drawn:
		return
	_is_drawn = _pass != null
	_fleet.start()
	if _pass != null:
		var left := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
		var place := _pass.get_place(_pass.at - LowPass.SPEED * left)
		_fleet.draw(_pass.kind, place, _pass.livery, place.origin.distance_squared_to(_player.global_position))
	_fleet.finish()


## Louder than anything that keeps to its lane, and lower as it goes away again.
func tell(heard: Heard) -> void:
	if _pass != null:
		heard.hum(get_instance_id(), &"car", _pass.get_point(_pass.at), _pass.get_velocity(), 1.0, 1.18)


# -- Somebody in a hurry -----------------------------------------------------

func _think_of_one(seconds: float) -> void:
	var is_eating := (_player.get_node(^"MealComponent") as MealComponent).has_food()
	var has_begun := is_eating and not _was_eating
	_was_eating = is_eating
	if PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return
	var stall := _find_stall(_player.global_position, ABOUT)
	if stall == null:
		return
	_waits -= seconds
	if _since_last < LEAST_GAP:
		return
	if is_eating and _respite.is_on():
		return
	## The first one is for others.
	if is_eating and not _has_seen:
		return
	if has_begun and randf() < WHILE_HE_EATS and _respite.take_turn() or _waits <= 0.0 and not _find_eaters(stall.global_position, REACH).is_empty():
		come_over(stall)


## Somebody will, if there is a way.
func come_over(stall: Node3D) -> void:
	_waits = randf_range(EVERY.x, EVERY.y)
	var before_it := stall.global_transform * Vector3(0.0, 0.0, 3.2)
	var first := randf() * TAU
	for dive in LowPass.DIVES:
		for clears in LowPass.CLEARS:
			for i in LowPass.HEADINGS:
				_tries.append(LowPass.new(before_it, first + TAU * i / LowPass.HEADINGS, clears, dive))


func _try_a_line() -> void:
	var line: LowPass = _tries.pop_front()
	if not line.is_free(get_world_3d().direct_space_state):
		return
	_tries.clear()
	_pass = line
	_since_last = 0.0
	_has_rattled = false
	_has_turned = false
	_has_blown = false


func _fly(delta: float) -> void:
	_pass.at += LowPass.SPEED * delta
	var left := _pass.get_time_left()
	if not _has_rattled and left < RATTLES:
		_has_rattled = true
		for venue in _find_stalls(_pass.over, REACH + 4.0):
			venue.stall.rattle(left)
	if not _has_turned and left < THEY_TURN.y:
		_has_turned = true
		_let_them_turn(left)
	if not _has_blown and left < -LAGS:
		_has_blown = true
		blow(_pass.over, _pass.dir, REACH)
	if _pass.is_gone():
		_pass = null


## Who has seen it before. Somebody never has.
func _let_them_turn(left: float) -> void:
	var eaters := _find_eaters(_pass.over, REACH)
	eaters.shuffle()
	var yaw := atan2(_pass.dir.x, _pass.dir.z)
	var now := _crowd.get_now()
	for i in eaters.size():
		if i == 0 or randf() > KNOW_IT:
			continue
		var eater := eaters[i]
		var after := randf_range(0.0, left - THEY_TURN.x)
		eater.before_that(now, func() -> void:
			eater.wait(after, PersonManner.Posture.EAT)
			eater.wait(left - after + randf_range(0.7, 1.6), PersonManner.Posture.EAT, yaw + randf_range(-0.35, 0.35)))


# -- The wind ----------------------------------------------------------------

## Over that point of the floor, and that way.
func blow(over: Vector3, dir: Vector3, reach: float) -> void:
	_dust.blow(over, dir)
	SoundSystems.play_at(&"gust", over + Vector3.UP * 2.0)
	var is_about := _is_near(_player.global_position, over, reach + 9.0)
	if is_about:
		var camera := get_viewport().get_camera_3d()
		if camera != null and camera.has_method(&"add_impulse_shake"):
			camera.call(&"add_impulse_shake", SHAKES_ALL)
	var has_taken := false
	for eater in _find_eaters(over, reach):
		if _keeps_it(eater.body, eater.body.global_basis.z, dir):
			continue
		has_taken = true
		_send_off((eater.body.get_node(^"Rig") as PersonRig).right_grip.global_position, dir, eater.body)
		(eater.venue as StallCrowd).lose_food(eater, dir)
		_call_the_next(eater.venue as StallCrowd)
	var meal := _player.get_node(^"MealComponent") as MealComponent
	if meal.has_food() and _is_near(_player.global_position, over, reach) \
			and PlayerState.mode == PlayerState.Mode.ON_FOOT and not _keeps_it(_player, _player.get_facing_direction(), dir):
		has_taken = true
		_send_off(meal.get_place(), dir, null)
		meal.lose()
		var stalls := _find_stalls(_player.global_position, COOK_MINDS)
		if not stalls.is_empty():
			_call_the_next(stalls[0])
	_has_seen = _has_seen or is_about and has_taken


func _keeps_it(body: CharacterBody3D, facing: Vector3, dir: Vector3) -> bool:
	if Vector3(facing.x, 0.0, facing.z).normalized().dot(dir) > BACK:
		return true
	var chest := body.global_position + Vector3.UP * 1.3
	for way: Vector3 in [-dir, Vector3.UP]:
		var query := PhysicsRayQueryParameters3D.create(chest, chest + way * COVER, CollisionLayers.WALL | CollisionLayers.FLOOR)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return true
	return false


func _send_off(from: Vector3, dir: Vector3, whose: NPCBase) -> void:
	get_parent().add_child(Takeaway.new(from, dir, _find_a_face(from, dir, whose)))


## Somebody down the wind who stands or walks along and has nothing to do with it.
func _find_a_face(from: Vector3, dir: Vector3, whose: NPCBase) -> NPCBase:
	var now := _crowd.get_now()
	var best: Citizen = null
	var nearest := FACES.y
	for citizen in _crowd.get_embodied():
		var body := citizen.body
		if body == whose or body.is_knocked_down() or body.is_seated() or citizen.is_astray() \
				or not (citizen.is_idle() or citizen.venue is Promenade):
			continue
		var to := body.global_position - from
		var flat := Vector3(to.x, 0.0, to.z)
		if absf(to.y + 1.2) > SAME_FLOOR or flat.length() < FACES.x or flat.length() > nearest \
				or flat.normalized().dot(dir) < FACES_ASIDE:
			continue
		best = citizen
		nearest = flat.length()
	if best == null:
		return null
	var stays := nearest / Takeaway.WIND + Takeaway.IN_THE_FACE + 1.3
	best.before_that(now, func() -> void: best.wait(stays, PersonManner.Posture.STAND))
	return best.body


## Without looking down.
func _call_the_next(venue: StallCrowd) -> void:
	get_tree().create_timer(COOK_CALLS, false).timeout.connect(venue.call_the_next)


# -- He himself at the wheel --------------------------------------------------

func _look_how_he_drives() -> void:
	var hover := PlayerState.current_hover as CharacterBody3D
	if _since_his < HIS_AGAIN or not is_instance_valid(hover) or hover.velocity.length() < HIS_PACE:
		return
	var flat := Vector3(hover.velocity.x, 0.0, hover.velocity.z)
	var under := hover.global_position
	if flat.length() < HIS_PACE * 0.5 or _find_stall(under + Vector3.DOWN * SAME_FLOOR, HIS_REACH + 4.0) == null \
			or _find_eaters(under + Vector3.DOWN * SAME_FLOOR, HIS_REACH).is_empty():
		return
	_since_his = 0.0
	blow(under + Vector3.DOWN * 2.0, flat.normalized(), HIS_REACH)


# -- Who is there --------------------------------------------------------------

static func _is_near(at: Vector3, over: Vector3, reach: float) -> bool:
	return absf(at.y - over.y) < SAME_FLOOR and Vector2(at.x - over.x, at.z - over.z).length() < reach


## The nearest first, and only where somebody serves.
func _find_stalls(at: Vector3, within: float) -> Array[StallCrowd]:
	var found: Array[StallCrowd] = []
	for venue in _crowd.get_stalls():
		if venue.stall.is_minded and _is_near(venue.stall.global_position, at, within) and venue.stall.feeds():
			found.append(venue)
	found.sort_custom(func(a: StallCrowd, b: StallCrowd) -> bool:
		return a.stall.global_position.distance_squared_to(at) < b.stall.global_position.distance_squared_to(at))
	return found


func _find_stall(at: Vector3, within: float) -> Stall:
	var found := _find_stalls(at, within)
	return found[0].stall if not found.is_empty() else null


## With something in their hand, on their feet, and not frightened of something else.
func _find_eaters(over: Vector3, reach: float) -> Array[Citizen]:
	var found: Array[Citizen] = []
	for citizen in _crowd.get_embodied():
		if citizen.venue is StallCrowd and citizen.get_posture() == PersonManner.Posture.EAT and not citizen.is_astray() \
				and not citizen.is_walking() and not citizen.body.is_knocked_down() and _is_near(citizen.body.global_position, over, reach):
			found.append(citizen)
	return found

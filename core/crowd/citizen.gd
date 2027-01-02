# =============================================================================
# citizen.gd — Citizen: somebody of the crowd, with or without a body.
#
# A person is a list of steps: go there, wait, get into that car, sit down. Away
# from the player nobody carries them out. A step is worked out once, when it
# begins, and a picture walks it by itself (FigureRow). Near the player a body from
# the pool has the same step for its errand and walks it on its own feet, sees,
# gets frightened, falls. Which of the two it is, is up to CrowdSystem.
#
# What to do next, when the steps run out or something came between, is asked of
# the venue: the pavement, the platform, the car one is in.
#
# Places are measured in `frame`: the world, a station, the room that moves.
# =============================================================================
extends Errand
class_name Citizen

enum Kind { GO, WAIT, SIT, RISE, ENTER, DO }


class Step:
	var kind: Kind
	## GO: where to.
	var at: Vector3
	## WAIT: which way to look, NAN for whichever. In the frame.
	var yaw: float = NAN
	var seconds: float = INF
	## WAIT: over as soon as this says so.
	var until: Callable
	var posture: PersonManner.Posture = PersonManner.Posture.STAND
	var seats: Seats
	var place: int
	var frame: Node3D
	var what: Callable

	func _init(of_kind: Kind) -> void:
		kind = of_kind


## Seconds a body may be late before it is asked to try something else.
## Somebody without a body who waits for something to happen looks for it this often, and anybody at all that often, seconds.
const LOOKS_UP: float = 0.1
const LOOKS_AGAIN: float = 0.3
const PATIENCE: float = 7.0
## A body counts as having got there within this, metres.
const NEAR: float = 0.45

var archetype: NPCArchetypeData
var nature: ActorBase.Nature = ActorBase.Nature.HUMAN
## Their number among all people: by it goes what is theirs and stays so, their looks,
## the colours they wear, their walk (NPCArchetypeData, PersonManner).
var who: int = 0
var look: PersonLook
var dye: PersonDye
## Metres a second. As fast as their walk is made for, or their feet would slide.
var pace: float = 1.3
## Nobody in particular until a record names them, see ActorBase.ensure_actor_id().
var actor_id: StringName = &""
var health: float = 100.0
## Coupons on them, -1 while nobody has looked.
var pocket: int = -1
## Somebody else's clothes they have on, or null (ClothesComponent). `look` and `dye` are then those, for the picture.
var left_with: PersonClothes = null:
	set(clothes):
		left_with = clothes
		look = clothes.look if clothes != null else archetype.get_look(who, nature)
		dye = clothes.dye if clothes != null else archetype.get_dye(who)
## On the clock of the crowd, for whoever may be met again.
var last_seen: float = 0.0
## And where and at which hour of the city that was.
var last_at: Vector3
var last_hour: float = 0.0
var venue: CrowdVenue
var frame: Node3D = null
var body: NPCBase = null
var seats: Seats = null
var place: int = -1
## For the venue: where along it somebody is, which way they go and how far aside.
var along: float = 0.0
var way: int = 1
var aside: float = 0.0
## Walks on along it and turns off nowhere.
var goes_by: bool = false
## Whom they are talking to, by instance id, or 0.
var company: int = 0

## How much of their pace whoever is in front leaves them, and to which side they give
## way. CrowdSystem sees to both.
var haste: float = 1.0
var sidestep: Vector3 = Vector3.ZERO
var shove: Vector3 = Vector3.ZERO

## Behind a door or in it: a picture however near the player is.
var is_out_of_reach: bool = false
## In `_row`, or -1. FigureRow sees to it.
var slot: int = -1

var _controller: IdleNPCController = null
var _row: FigureRow = null
var _is_far: bool = false
var _steps: Array[Step] = []
var _step: Step = null
## Where they were at `_since`, and how they have been going from there.
var _at: Vector3
var _yaw: float = 0.0
var _velocity: Vector3
var _since: float = 0.0
var _ends: float = 0.0
## Until then nothing can happen to somebody without a body, so CrowdSystem does not even ask.
var idle_until: float = 0.0
var _posture: PersonManner.Posture = PersonManner.Posture.STAND
## Where in the cycle of the movement they are, 0 to 1.
var _part: float = randf()
## Something came between: the venue is asked where to go on from.
var _is_astray: bool = false


func _init(role: NPCArchetypeData, number: int, of_nature: ActorBase.Nature = ActorBase.Nature.HUMAN) -> void:
	archetype = role
	who = number
	nature = of_nature
	look = role.get_look(who, nature)
	dye = role.get_dye(who)
	pace = PersonMoves.get_pace(look.frame.moves.get_animation(_get_move(PersonManner.Posture.WALK))) \
			* look.frame.hips * randf_range(0.95, 1.12)


# -- What to do -----------------------------------------------------------

func go(to: Vector3) -> Citizen:
	var step := Step.new(Kind.GO)
	step.at = to
	_steps.append(step)
	return self


func wait(seconds: float, posture: PersonManner.Posture = PersonManner.Posture.STAND, yaw: float = NAN) -> Citizen:
	var step := Step.new(Kind.WAIT)
	step.seconds = seconds
	step.posture = posture
	step.yaw = yaw
	_steps.append(step)
	return self


func wait_until(what: Callable, posture: PersonManner.Posture = PersonManner.Posture.STAND, yaw: float = NAN) -> Citizen:
	wait(INF, posture, yaw)
	_steps[-1].until = what
	return self


## From in front of the seat. It has to be free, or held for them.
func sit(on: Seats, at: int) -> Citizen:
	var step := Step.new(Kind.SIT)
	step.seats = on
	step.place = at
	_steps.append(step)
	return self


func rise() -> Citizen:
	_steps.append(Step.new(Kind.RISE))
	return self


## From here on places are measured in something else. Null is the world.
func enter(new_frame: Node3D) -> Citizen:
	var step := Step.new(Kind.ENTER)
	step.frame = new_frame
	_steps.append(step)
	return self


func then(what: Callable) -> Citizen:
	var step := Step.new(Kind.DO)
	step.what = what
	_steps.append(step)
	return self


## Does what `first` adds to the plans, and only then goes on with what they were at.
func before_that(now: float, first: Callable) -> void:
	var rest: Array[Step] = _steps.duplicate()
	if _step != null and _step.kind == Kind.WAIT:
		_step.seconds = _ends - now
		rest.push_front(_step)
	drop_plans(now)
	first.call()
	_steps.append_array(rest)


## Forgets everything it was about to do, the present step included.
func drop_plans(now: float) -> void:
	_steps.clear()
	company = 0
	_settle(now)
	_step = null
	_ends = now
	idle_until = 0.0


func is_out_of_plans() -> bool:
	return _step == null and _steps.is_empty()


# -- Where they are -------------------------------------------------------

func place_at(at: Vector3, yaw: float, now: float) -> void:
	_at = at
	_yaw = yaw
	_velocity = Vector3.ZERO
	_since = now


## In the frame.
func get_place(now: float) -> Vector3:
	if body != null:
		return _into_frame(body.global_position)
	return _at + _velocity * (minf(now, _ends) - _since)


func get_position(now: float) -> Vector3:
	if body != null:
		return body.global_position
	return frame.global_transform * get_place(now) if frame != null else get_place(now)


## Something keeps them from what they were doing: a fright, a fall.
func is_astray() -> bool:
	return _is_astray


func is_seated() -> bool:
	return seats != null


## On their feet, waiting for nothing in particular.
func is_idle() -> bool:
	return _step != null and _step.kind == Kind.WAIT and not _step.until.is_valid() and not is_seated() \
			and _posture != PersonManner.Posture.SQUAT and company == 0 and not _is_astray


func is_talking_to(who: Citizen) -> bool:
	return company == who.get_instance_id() and not _is_astray


## Until the other one has something better to do.
func talk(other: Citizen, seconds: float, posture: PersonManner.Posture, yaw: float) -> Citizen:
	wait(seconds, posture, yaw)
	_steps[-1].until = func() -> bool: return not other.is_talking_to(self)
	return self


## One of the ways people like them stand about. Nobody squats in an aisle or in a lift:
## there they are `upright`.
func pick_posture(upright: bool = false) -> PersonManner.Posture:
	var posture := archetype.postures[randi() % archetype.postures.size()] as PersonManner.Posture
	return PersonManner.Posture.STAND if upright and posture == PersonManner.Posture.SQUAT else posture


# -- As time goes by ------------------------------------------------------

func tick(now: float) -> void:
	_go_on(now)
	idle_until = 0.0
	if body != null:
		return
	if _step == null:
		idle_until = now + LOOKS_UP
	elif _step.kind == Kind.GO or _step.kind == Kind.WAIT:
		idle_until = minf(_ends, now + (LOOKS_UP if _step.kind == Kind.WAIT and _step.until.is_valid() else LOOKS_AGAIN))


func _go_on(now: float) -> void:
	if body != null:
		if _is_kept_from_it():
			_is_astray = true
			if is_seated() and _controller.is_fleeing():
				Sitting.of(body).stand()
			return
		if _is_astray or _step != null and _step.kind == Kind.GO and now > _ends + PATIENCE:
			_come_back(now)
	for _step_after_step in 12:
		if _step != null and not _is_done(now):
			return
		if not _begin_next(now):
			return


func _is_done(now: float) -> bool:
	match _step.kind:
		Kind.GO:
			if body == null:
				return now >= _ends
			var left := get_goal() - body.global_position
			return absf(left.y) < 1.5 and Vector2(left.x, left.z).length() < NEAR
		Kind.WAIT:
			return now >= _ends or _step.until.is_valid() and bool(_step.until.call())
		Kind.SIT:
			return body == null or Sitting.of(body).get_depth() >= 1.0
		Kind.RISE:
			return body == null or not Sitting.of(body).is_sitting()
	return true


func _begin_next(now: float) -> bool:
	_settle(now)
	_step = null
	if _steps.is_empty():
		venue.direct(self, now)
		## They have been sent out of the world there.
		if venue == null:
			return false
	if _steps.is_empty():
		_ends = now
		_show(now)
		return false
	_step = _steps.pop_front()
	_ends = now
	match _step.kind:
		Kind.GO:
			var to := _step.at - _at
			if to.length() > 0.02:
				_velocity = to.normalized() * pace
				_yaw = atan2(to.x, to.z)
				_ends = now + to.length() / pace
			_posture = PersonManner.Posture.WALK
		Kind.WAIT:
			_posture = PersonManner.Posture.SIT if is_seated() else _step.posture
			_ends = now + _step.seconds
			if not is_nan(_step.yaw) and not is_seated():
				_yaw = _step.yaw
		Kind.SIT:
			_sit_down(_step.seats, _step.place)
		Kind.RISE:
			_get_up()
		Kind.ENTER:
			_change_frame(_step.frame, now)
		Kind.DO:
			_step.what.call(self)
	_show(now)
	return true


## Turns where they have got to into where they are.
func _settle(now: float) -> void:
	if body != null:
		_at = _into_frame(body.global_position)
		_yaw = body.global_rotation.y - _get_frame_yaw()
	else:
		if _posture == PersonManner.Posture.WALK:
			var walked := Vector2(_velocity.x, _velocity.z).length() * (minf(now, _ends) - _since)
			_part = fposmod(_part + walked / _get_timing(_posture).w, 1.0)
		_at = get_place(now)
	_velocity = Vector3.ZERO
	_since = now


func _sit_down(on: Seats, at: int) -> void:
	if not on.is_free(at) and not on.is_held_by(at, self):
		_steps.clear()
		return
	if body != null:
		on.let_go(at, self)
		Sitting.of(body).sit(on, at)
	else:
		on.hold(at, self)
		var seat := on.global_transform * on.places[at]
		_at = _into_frame(seat.origin - Vector3.UP * on.height)
		_yaw = seat.basis.get_euler().y + PI - _get_frame_yaw()
	seats = on
	place = at
	_posture = PersonManner.Posture.SIT


func _get_up() -> void:
	if not is_seated():
		return
	if body != null:
		Sitting.of(body).stand()
	else:
		seats.let_go(place, self)
		_at = _into_frame(seats.get_front(place))
	seats = null
	place = -1
	_posture = PersonManner.Posture.STAND


func _change_frame(new_frame: Node3D, now: float) -> void:
	var here := body.global_position if body != null \
			else (frame.global_transform * _at if frame != null else _at)
	var facing := _yaw + _get_frame_yaw()
	_hide()
	frame = new_frame
	_at = _into_frame(here)
	_yaw = facing - _get_frame_yaw()
	_since = now


func _into_frame(point: Vector3) -> Vector3:
	return frame.global_transform.affine_inverse() * point if frame != null else point


func _get_frame_yaw() -> float:
	return frame.global_rotation.y if frame != null else 0.0


# -- A body for a while ---------------------------------------------------

func take_body(new_body: NPCBase, now: float) -> void:
	_settle(now)
	_hide()
	body = new_body
	body.nature = nature
	body.become(archetype, who, actor_id, health, pocket)
	if left_with != null:
		body.dress_in(left_with)
		## Nobody undresses the dead twice.
		body.is_undressed = health <= 0.0
	body.set_posture(get_posture(), fposmod(_part + now / _get_timing(get_posture()).z, 1.0))
	body.global_position = frame.global_transform * _at if frame != null else _at
	body.global_rotation = Vector3(0.0, _yaw + _get_frame_yaw(), 0.0)
	body.reset_physics_interpolation()
	haste = 1.0
	sidestep = Vector3.ZERO
	shove = Vector3.ZERO
	_controller = body.get_node(^"IdleNPCController")
	_controller.start_over(self)
	if frame is Carriage:
		(frame as Carriage).admit(body)
	if is_seated():
		seats.let_go(place, self)
		Sitting.of(body).sit(seats, place, true)
	if health <= 0.0:
		body.lie_dead()
	_is_astray = false


func give_body_back(now: float) -> NPCBase:
	var given := body
	_settle(now)
	actor_id = body.actor_id
	health = body.get_health()
	pocket = body.get_pocket()
	if left_with != body.left_with:
		left_with = body.left_with
	if frame is Carriage:
		(frame as Carriage).release(body)
	Sitting.of(body).fall_off()
	_controller.start_over(null)
	body = null
	_controller = null
	if is_seated():
		seats.hold(place, self)
	elif _step != null and _step.kind == Kind.GO:
		## The rest of the way as a picture.
		_steps.push_front(_step)
		_step = null
	_ends = maxf(_ends, now) if _step != null and _step.kind == Kind.WAIT else now
	_show(now)
	return given


## Empty when they have their own on.
func get_clothes_to_save() -> Dictionary:
	var clothes := body.left_with if body != null else left_with
	return clothes.to_save_data() if clothes != null else {}


## Not seen again: whatever they held is free.
func vanish() -> void:
	_hide()
	company = 0
	if is_seated():
		seats.let_go(place, self)
		seats = null
	_steps.clear()
	_step = null


func _is_kept_from_it() -> bool:
	return body.is_knocked_down() or _controller.is_reacting()


## After a fright or a fall: wherever that led to, the venue knows how to go on.
func _come_back(now: float) -> void:
	_is_astray = false
	if is_seated() and not Sitting.of(body).is_sitting():
		seats = null
		place = -1
	var room := Carriage.carrying(body)
	if room != null or frame is Carriage:
		frame = room
	drop_plans(now)
	venue.find_way_back(self, now)


# -- What the body is told ------------------------------------------------

## Whoever was pushed off their place goes back to it.
func is_walking() -> bool:
	if _step == null:
		return false
	return _step.kind == Kind.GO or _step.kind == Kind.WAIT and _is_off_their_place()


func get_goal() -> Vector3:
	var to := _step.at if _step.kind == Kind.GO else _at
	return frame.global_transform * to if frame != null else to


func get_pace() -> float:
	return pace * haste


func get_sidestep() -> Vector3:
	return sidestep


func get_shove() -> Vector3:
	return shove


## Which way they are walking, flat, or ZERO.
func get_way() -> Vector3:
	if not is_walking() or body == null:
		return Vector3.ZERO
	var to := get_goal() - body.global_position
	return Vector3(to.x, 0.0, to.z).normalized()


## Waiting for somebody is not being late.
func excuse(seconds: float) -> void:
	_ends += seconds


func is_on_ground() -> bool:
	return frame == null and venue.is_on_ground()


func get_focus() -> Vector3:
	if is_seated():
		return Vector3.INF
	var facing := _yaw + _get_frame_yaw()
	return body.global_position + Vector3(sin(facing), 0.0, cos(facing)) * 4.0


func get_posture() -> PersonManner.Posture:
	return _posture if _posture != PersonManner.Posture.WALK else PersonManner.Posture.STAND


func get_refuge(threat: Vector3) -> Vector3:
	return venue.get_refuge(self, threat)


func _is_off_their_place() -> bool:
	if body == null or is_seated():
		return false
	var away := _into_frame(body.global_position) - _at
	return Vector2(away.x, away.z).length() > NEAR


# -- As a picture ---------------------------------------------------------

func _show(now: float) -> void:
	if body != null:
		return
	if slot < 0:
		_row = venue.crowd.get_figures(frame, _is_far).get_row(look)
		_row.take(self, dye)
	var posture := _posture if _velocity != Vector3.ZERO else get_posture()
	_row.put(slot, Transform3D(Basis(Vector3.UP, _yaw), _at), _get_move(posture), _part,
			Vector2(Vector2(_velocity.x, _velocity.z).length(), _velocity.y), now)


## Which picture will do from where the player is.
func set_far(is_far: bool) -> void:
	if is_far == _is_far:
		return
	_is_far = is_far
	if slot >= 0 and frame == null:
		_hide()
		_show(_since)


func _hide() -> void:
	if slot >= 0 and is_instance_valid(_row):
		_row.give_back(self)
	slot = -1


## Which movement that is with them.
func _get_move(posture: PersonManner.Posture) -> StringName:
	return archetype.manner.get_move(posture, who)


## CrowdMoves.table: first row, frames, seconds, metres of a cycle.
func _get_timing(posture: PersonManner.Posture) -> Vector4:
	var moves := look.frame.crowd
	return moves.table[moves.get_place(_get_move(posture))]

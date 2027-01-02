# =============================================================================
# yard_crowd.gd — YardCrowd: who spends their time in the yards of a quarter.
#
# Some work there, at a bench, at a valve, beside a hover that somebody has brought in, and
# they do so from morning to evening. The others have come out of a door or off the way,
# sit on a bench or stand about for a while, get talking, and go on. A few are where no way
# leads that a crowd could take, at a railing over the street or in a lane: they stay.
# =============================================================================
extends CrowdVenue
class_name YardCrowd

const MECHANIC: NPCArchetypeData = preload("res://data/npc_archetypes/mechanic.tres")
## Nobody is there while the player is farther from all of it than this.
const IN_SIGHT: float = 190.0
## That part of the places where one hangs about is taken at the busiest hour.
const FULL: float = 0.62
const STAYS: Vector2 = Vector2(30.0, 140.0)
## At a stretch, and what one does for a moment in between.
const WORKS: Vector2 = Vector2(16.0, 55.0)
const RESTS: Vector2 = Vector2(4.0, 11.0)
const SHIFT: Vector2 = Vector2(6.5, 21.5)
const TALKS: float = 0.5
## One in so many comes out of a door, the others off the way.
const FROM_A_DOOR: float = 0.4
const LONGEST_WAY: float = 90.0
## Seconds from one newcomer to the next.
const COMES_EVERY: float = 2.5


## A place where somebody can be: on the floor before a seat, or on their feet.
class Place:
	var at: Transform3D
	var is_job: bool = false
	## Whoever is there does not leave it.
	var is_post: bool = false
	var seats: Seats = null
	var seat: int = -1
	var who: Citizen = null

	func _init(where: Transform3D) -> void:
		at = where


var plan: QuarterPlan

var _places: Array[Place] = []
var _middle: Vector3
var _reach: float = 0.0
var _is_open: bool = false
var _next: float = 0.0


func _init(of_crowd: CrowdSystem, quarter: QuarterPlan, benches: Array[Seats]) -> void:
	super._init(of_crowd)
	plan = quarter
	for at in plan.jobs:
		var job := Place.new(at)
		job.is_job = true
		_places.append(job)
	for at in plan.haunts:
		_places.append(Place.new(at))
	for at in plan.posts:
		var post := Place.new(at)
		post.is_post = true
		_places.append(post)
	for bench in benches:
		for i in bench.places.size():
			var seat := Place.new(Transform3D(Basis.IDENTITY, bench.get_front(i)))
			seat.seats = bench
			seat.seat = i
			_places.append(seat)
	var bounds := AABB(_places[0].at.origin, Vector3.ZERO)
	for place in _places:
		bounds = bounds.expand(place.at.origin)
	_middle = bounds.get_center()
	_reach = Vector2(bounds.size.x, bounds.size.z).length() * 0.5


func look_after(now: float) -> void:
	if crowd.is_far(_middle, _reach + IN_SIGHT):
		dismiss_all()
		_is_open = false
		return
	var hour := crowd.get_hour()
	var is_shift := hour > SHIFT.x and hour < SHIFT.y
	var wanted := roundi(_count(false) * FULL * crowd.get_share(crowd.RHYTHM.strollers))
	if not _is_open:
		_is_open = true
		for place in _places:
			if place.is_job and is_shift:
				_put(crowd.make_somebody(MECHANIC), place, now)
		for place in _places:
			if place.is_post and crowd.random.randf() < FULL * crowd.get_share(crowd.RHYTHM.strollers):
				_put(crowd.make_citizen(Promenade.get_mix(_middle.y)), place, now)
		for i in wanted:
			var place := _find_free(false)
			if place != null:
				_put(crowd.make_citizen(Promenade.get_mix(_middle.y)), place, now)
		return
	if now < _next:
		return
	_next = now + COMES_EVERY * crowd.random.randf_range(0.5, 1.5)
	var job := _find_free(true)
	if job != null and is_shift:
		crowd.doors.send_out_to(job.at.origin, _take.bind(job), MECHANIC)
	elif _count_guests() < wanted:
		_invite()


## Whatever they were at is over.
func direct(citizen: Citizen, _now: float) -> void:
	var place := _get_place(citizen)
	if place != null and place.is_job and crowd.get_hour() > SHIFT.x and crowd.get_hour() < SHIFT.y:
		_work(citizen, place)
	elif place != null and place.is_post:
		_stay(citizen, place, 1.0)
	else:
		_leave(citizen)


func find_way_back(citizen: Citizen, _now: float) -> void:
	var place := _get_place(citizen)
	if place != null and place.is_job and not crowd.is_shunned(place.at.origin):
		_go_to(citizen, place)
	else:
		_leave(citizen)


func turn_away(citizen: Citizen, from: Vector3, now: float) -> float:
	var place := _get_place(citizen)
	break_off(citizen, from, now)
	if place == null or not place.is_post:
		_leave(citizen)
	return TURNS_AGAIN


func is_on_ground() -> bool:
	return true


func _count(of_jobs: bool) -> int:
	return _places.reduce(func(sum: int, place: Place) -> int: return sum + int(place.is_job == of_jobs and not place.is_post), 0)


func _count_guests() -> int:
	return _places.reduce(func(sum: int, place: Place) -> int:
			return sum + int(not place.is_job and not place.is_post and not _is_free(place)), 0)


func _is_free(place: Place) -> bool:
	if place.who != null and place.who.venue != self:
		place.who = null
	return place.who == null and (place.seats == null or place.seats.is_free(place.seat))


func _find_free(for_work: bool) -> Place:
	var free := _places.filter(func(place: Place) -> bool: return place.is_job == for_work and not place.is_post and _is_free(place) \
			and not crowd.is_shunned(place.at.origin))
	return null if free.is_empty() else free[crowd.random.randi() % free.size()]


func _get_place(citizen: Citizen) -> Place:
	for place in _places:
		if place.who == citizen:
			return place
	return null


## Somebody has been there for a while already.
func _put(citizen: Citizen, place: Place, now: float) -> void:
	welcome(citizen)
	place.who = citizen
	citizen.place_at(crowd.put_on_floor(place.at.origin), place.at.basis.get_euler().y, now)
	if place.is_job:
		_work(citizen, place)
	else:
		_stay(citizen, place, crowd.random.randf())


func _invite() -> void:
	var place := _find_free(false)
	if place == null:
		return
	var at := place.at.origin
	if crowd.random.randf() < FROM_A_DOOR:
		crowd.doors.send_out_to(at, _take.bind(place))
		return
	var way := crowd.get_promenade(at)
	if way != null and way.has_in_view(at):
		way.expect_turn_off(at, func(who: Citizen) -> void: _take(who, place))


## Off the way or out of a door, and over to that place if it is still free.
func _take(citizen: Citizen, place: Place) -> void:
	welcome(citizen)
	if not _is_free(place):
		_leave(citizen)
		return
	place.who = citizen
	_go_to(citizen, place)


func _go_to(citizen: Citizen, place: Place) -> void:
	if not _walk(citizen, place.at.origin):
		place.who = null
		crowd.take_in_stray(citizen, crowd.get_now())
		return
	if place.is_job:
		_work(citizen, place)
	else:
		_stay(citizen, place, 1.0)


func _walk(citizen: Citizen, to: Vector3) -> bool:
	var here := citizen.get_position(crowd.get_now())
	if here.distance_to(to) < 3.0:
		citizen.go(crowd.put_on_floor(to))
		return true
	var points := crowd.find_way(here, to, LONGEST_WAY)
	if points.is_empty():
		return false
	crowd.send_along(citizen, points)
	return true


func _stay(citizen: Citizen, place: Place, part: float) -> void:
	var yaw := place.at.basis.get_euler().y
	var time := crowd.random.randf_range(STAYS.x, STAYS.y) * part
	if place.seats != null:
		citizen.sit(place.seats, place.seat)
		citizen.wait(time)
		return
	citizen.wait(time * 0.4, citizen.pick_posture(), yaw)
	citizen.then(func(who: Citizen) -> void:
		if crowd.random.randf() < TALKS:
			strike_up(who, crowd.get_now()))
	citizen.wait(time * 0.6, citizen.pick_posture(), yaw)


func _work(citizen: Citizen, place: Place) -> void:
	var yaw := place.at.basis.get_euler().y
	citizen.go(crowd.put_on_floor(place.at.origin))
	citizen.wait(crowd.random.randf_range(WORKS.x, WORKS.y), PersonManner.Posture.WORK, yaw)
	citizen.wait(crowd.random.randf_range(RESTS.x, RESTS.y), PersonManner.Posture.STAND,
			yaw + crowd.random.randf_range(1.2, 5.0))


func _leave(citizen: Citizen) -> void:
	var place := _get_place(citizen)
	if place != null:
		place.who = null
	if citizen.is_seated():
		citizen.rise()
	var here := citizen.get_position(crowd.get_now())
	var way := crowd.get_promenade(here)
	if way == null or not way.is_open() or not _walk(citizen, way.way.get_point(way.way.find(here))):
		crowd.take_in_stray(citizen, crowd.get_now())
		return
	citizen.then(func(who: Citizen) -> void: way.take_over(who))

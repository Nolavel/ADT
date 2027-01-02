# =============================================================================
# crowd_venue.gd — CrowdVenue: a place where people of the crowd are.
#
# A pavement, a stop, a platform, a car. It decides who is there and what they do
# next; how they do it is up to them (Citizen).
# =============================================================================
extends RefCounted
class_name CrowdVenue

## Somebody who waits so near may be spoken to, and that is how near one steps for it.
const EARSHOT: float = 3.0
const FACE_TO_FACE: float = 1.0
## Seconds one of them speaks before the other does.
const SPEAKS: Vector2 = Vector2(3.0, 7.5)

## Whoever has turned their back on somebody once does so again only after that, seconds.
const TURNS_AGAIN: float = 12.0

var crowd: CrowdSystem
var people: Array[Citizen] = []


func _init(of_crowd: CrowdSystem) -> void:
	crowd = of_crowd


## People come and go. A few times a second.
func look_after(_now: float) -> void:
	pass


## Somebody has nothing left to do: gives them steps, or none to let them stand.
func direct(_citizen: Citizen, _now: float) -> void:
	pass


## Somebody was frightened or knocked over and is on their feet again, anywhere.
func find_way_back(citizen: Citizen, now: float) -> void:
	direct(citizen, now)


## Whether the navmesh knows the ground here.
func is_on_ground() -> bool:
	return false


## Where to run to from there, INF for anywhere.
func get_refuge(_citizen: Citizen, _threat: Vector3) -> Vector3:
	return Vector3.INF


## Somebody goes over to whoever waits near them and the two talk for a while, by turns.
## Afterwards both go on with what they were at. False when there is nobody.
func strike_up(citizen: Citizen, now: float) -> bool:
	var here := citizen.get_place(now)
	var other: Citizen = null
	for who in people:
		if who != citizen and who.is_idle() and who.frame == citizen.frame \
				and who.get_place(now).distance_to(here) < EARSHOT:
			other = who
			break
	if other == null:
		return false
	var there := other.get_place(now)
	var way := there - here
	var yaw := atan2(way.x, way.z)
	var steps := maxf(way.length() - FACE_TO_FACE, 0.0)
	if steps < 0.4:
		steps = 0.0
	var turns := PackedFloat32Array()
	for i in crowd.random.randi_range(2, 6):
		turns.append(crowd.random.randf_range(SPEAKS.x, SPEAKS.y))
	citizen.before_that(now, func() -> void:
		if steps > 0.0:
			citizen.go(here + way.normalized() * steps)
		_take_turns(citizen, other, turns, yaw, true)
		if steps > 0.0:
			citizen.go(here))
	other.before_that(now, func() -> void:
		if steps > 0.0:
			other.talk(citizen, steps / citizen.pace, PersonManner.Posture.STAND, yaw + PI)
		_take_turns(other, citizen, turns, yaw + PI, false))
	citizen.company = other.get_instance_id()
	other.company = citizen.get_instance_id()
	return true


func _take_turns(who: Citizen, other: Citizen, turns: PackedFloat32Array, yaw: float, begins: bool) -> void:
	for i in turns.size():
		who.talk(other, turns[i],
				PersonManner.Posture.TALK if begins == (i % 2 == 0) else PersonManner.Posture.LISTEN, yaw)
	who.then(func(_who: Citizen) -> void: who.company = 0)


## He whom the street knows has come near (Hush): with their back to him for a moment, and away
## from there if there is anywhere to go. Whoever waits for something only turns round. Seconds
## until they are asked again.
func turn_away(citizen: Citizen, from: Vector3, now: float) -> float:
	if not citizen.is_idle():
		return 1.5
	citizen.before_that(now, func() -> void:
		citizen.wait(crowd.hush.get_pause() * 2.0, PersonManner.Posture.STAND, get_back_to(citizen, from, now)))
	return TURNS_AGAIN


## Which way one looks to have him behind one.
func get_back_to(citizen: Citizen, from: Vector3, now: float) -> float:
	var away := citizen.get_position(now) - from
	return atan2(away.x, away.z) + crowd.random.randf_range(-0.5, 0.5)


## Drops what they are at and stands there with their back to him. What comes next is the venue's.
func break_off(citizen: Citizen, from: Vector3, now: float) -> void:
	citizen.drop_plans(now)
	if citizen.is_seated():
		citizen.rise()
	citizen.wait(crowd.hush.get_pause(), PersonManner.Posture.STAND, get_back_to(citizen, from, now))


## Everybody runs (Uproar), and this one cannot get out of there: down, and wait.
func hides(_citizen: Citizen) -> bool:
	return false


func welcome(citizen: Citizen) -> void:
	if citizen.venue != null:
		citizen.venue.people.erase(citizen)
	citizen.venue = self
	people.append(citizen)


func dismiss_all() -> void:
	for citizen: Citizen in people.duplicate():
		crowd.dismiss(citizen)

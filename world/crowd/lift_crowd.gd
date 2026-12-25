# =============================================================================
# lift_crowd.gd — LiftCrowd: the people who use the lift of a station.
#
# Up to the platform and down from it, to the deck beside it or to the platform below.
# They wait at the door until it comes, like the player does.
# =============================================================================
extends WayOut
class_name LiftCrowd

const CABIN: int = 5
## In front of the door, seen from the lift: the door is at -Z.
const LANDING: float = -2.5
const INSIDE: Array[Vector3] = [
	Vector3(-0.75, 0.0, 0.75), Vector3(0.75, 0.0, 0.7), Vector3(0.0, 0.0, 0.85), Vector3(-0.8, 0.0, -0.1), Vector3(0.8, 0.0, -0.15),
]

## What Citizen.along says here: at the door, and with nothing left to do.
const WAITING: float = -1.0
const GONE: float = -2.0

var lift: Lift
var upper: PlatformCrowd
## The platform the lift comes down to, or null.
var lower: PlatformCrowd = null
## The way the lift comes down beside, if it does.
var pavement: Promenade = null
## Where people come from and go to beside the lift, and the point they pass on the
## way there, seen from the lift: the stops of the tube, up in the Manifold.
var gates: PackedVector3Array = PackedVector3Array()
var crossing: Vector3

var _cabin: Ride


func _init(of_crowd: CrowdSystem, of_lift: Lift, above: PlatformCrowd) -> void:
	super._init(of_crowd)
	lift = of_lift
	upper = above
	_cabin = Ride.new(of_crowd, lift.get_cabin())


func look_after(_now: float) -> void:
	for citizen: Citizen in people + _cabin.people:
		var at := citizen.get_position(crowd.get_now())
		if crowd.is_far(at, PlatformCrowd.LEAVE_REACH) \
				or citizen.along == GONE and not (crowd.is_seen(at) and not crowd.is_far(at, 60.0)):
			crowd.dismiss(citizen)
	lift.guests = [0, 0]
	for citizen in people:
		if citizen.along == WAITING:
			lift.guests[citizen.way] += 1


func set_gates(points: PackedVector3Array) -> void:
	if not points.is_empty():
		crossing = points[0]
		gates = points.slice(1)


## Nobody walks on for ever: whoever is far enough and not looked at is gone.
func direct(citizen: Citizen, _now: float) -> void:
	citizen.along = GONE
	citizen.wait(4.0)


func is_on_ground() -> bool:
	return lower == null and gates.is_empty()


## Somebody for the platform upstairs.
func send_somebody_up() -> void:
	if lower != null:
		return
	if pavement != null and pavement.is_open():
		pavement.expect_turn_off(_at(0, Vector3(0.0, 0.0, LANDING)), func(who: Citizen) -> void:
			welcome(who)
			_queue(who, 0))
		return
	if not gates.is_empty():
		var gate := _at(0, gates[crowd.random.randi() % gates.size()])
		if crowd.is_seen(gate) and not crowd.is_far(gate, 60.0):
			return
		var arrived := crowd.make_citizen(PlatformCrowd.MIX_HIGH)
		welcome(arrived)
		arrived.place_at(gate, 0.0, crowd.get_now())
		arrived.go(_at(0, crossing))
		_queue(arrived, 0)
		return


## Somebody from the platform upstairs.
func take_down(citizen: Citizen) -> void:
	welcome(citizen)
	citizen.enter(null)
	_queue(citizen, 1)


func _queue(citizen: Citizen, level: int) -> void:
	var aside := crowd.random.randf_range(-1.0, 1.0)
	var back := crowd.random.randf() * 1.4
	if level == 1 and upper.station.gates != null:
		## Out of the way of those who go in.
		aside = crowd.random.randf_range(-2.4, -0.5)
		back *= 0.6
	citizen.along = 0.0
	citizen.way = level
	citizen.go(_at(level, Vector3(aside, 0.0, LANDING - back)))
	citizen.then(func(who: Citizen) -> void: who.along = WAITING)
	citizen.wait_until(func() -> bool: return lift.is_open_at(level) and _cabin.people.size() < CABIN,
			citizen.pick_posture(true), lift.global_rotation.y)
	citizen.then(_ride.bind(level))


func _ride(citizen: Citizen, level: int) -> void:
	var place: Vector3 = INSIDE[_cabin.people.size() % INSIDE.size()]
	citizen.along = 0.0
	_cabin.welcome(citizen)
	citizen.go(_at(level, Vector3(0.0, 0.0, -Lift.HALF - 0.5)))
	citizen.enter(lift.get_cabin()).go(Vector3(0.0, 0.0, -0.6)).go(place)
	citizen.then(func(_who: Citizen) -> void: lift.new_guests += 1)
	citizen.wait_until(func() -> bool: return lift.is_open_at(1 - level), PersonManner.Posture.STAND, PI)
	citizen.go(Vector3(0.0, 0.0, -0.5)).go(Vector3(0.0, 0.0, -Lift.HALF - 0.9))
	citizen.then(func(who: Citizen) -> void:
		who.enter(null)
		if level == 0:
			upper.enter_from(who)
		elif lower != null:
			lower.enter_from(who)
		elif pavement != null and pavement.is_open():
			pavement.take_over(who)
		elif not gates.is_empty():
			welcome(who)
			who.go(_at(0, Vector3(0.0, 0.0, LANDING))).go(_at(0, crossing))
			who.go(_at(0, gates[crowd.random.randi() % gates.size()]))
		else:
			## Nobody is near enough to see where they go.
			welcome(who)
			who.go(_at(0, Vector3(0.0, 0.0, LANDING))))


func _at(level: int, point: Vector3) -> Vector3:
	return lift.global_transform * (point + Vector3.UP * lift.rise * level)


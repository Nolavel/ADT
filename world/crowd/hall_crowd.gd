# =============================================================================
# hall_crowd.gd — HallCrowd: who sits in the glass halls of the Glare.
#
# They have time. As long as the player can see them they stay where they are; others come
# and go while nobody looks.
# =============================================================================
extends CrowdVenue
class_name HallCrowd

const IN_SIGHT: float = 130.0
## That part of the seats is taken at the busiest hour. One is always left free.
const FULL: float = 0.85
const STAYS: Vector2 = Vector2(60.0, 240.0)

var _hall: GlareHall
var _is_open: bool = false


func _init(of_crowd: CrowdSystem, hall: GlareHall) -> void:
	super._init(of_crowd)
	_hall = hall


func look_after(now: float) -> void:
	if crowd.is_far(_hall.global_position, IN_SIGHT):
		dismiss_all()
		_is_open = false
		return
	var seats := _hall.seats
	var wanted := mini(roundi(seats.places.size() * FULL * crowd.get_share(crowd.RHYTHM.meals)), seats.places.size() - 1)
	if people.size() >= wanted or _is_open and crowd.is_seen(_hall.global_position):
		return
	_is_open = true
	var free := range(seats.places.size()).filter(func(place: int) -> bool: return seats.is_free(place))
	while people.size() < wanted and not free.is_empty():
		var place: int = free.pop_at(crowd.random.randi() % free.size())
		var guest := crowd.make_citizen(Promenade.get_mix(_hall.global_position.y))
		welcome(guest)
		guest.place_at(seats.get_front(place), 0.0, now)
		guest.sit(seats, place)
		_stay(guest)


func direct(citizen: Citizen, now: float) -> void:
	if not citizen.is_seated():
		crowd.doors.find_way_back(citizen, now)
	elif crowd.is_seen(_hall.global_position):
		_stay(citizen)
	else:
		crowd.dismiss(citizen)


func find_way_back(citizen: Citizen, now: float) -> void:
	crowd.doors.find_way_back(citizen, now)


func is_on_ground() -> bool:
	return true


func _stay(citizen: Citizen) -> void:
	citizen.wait(crowd.random.randf_range(STAYS.x, STAYS.y))

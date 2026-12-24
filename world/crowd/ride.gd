# =============================================================================
# ride.gd — Ride: the people in one car, one bus, one lift.
#
# Everybody has a place, a seat or somewhere to stand, and keeps it until they get
# off. Pictures of them are children of the carriage, so they move with it for
# nothing.
# =============================================================================
extends CrowdVenue
class_name Ride

const SEEN_FROM: float = 260.0
## Whoever has a choice sits.
const SITS: float = 0.8
const CLIPS: Array[FigureSheet.Clip] = [
	FigureSheet.Clip.STAND, FigureSheet.Clip.HANDS_FOLDED, FigureSheet.Clip.HANDS_FOLDED, FigureSheet.Clip.ON_THE_LINE,
]

var room: Carriage

var _standing: PackedVector3Array
var _stands: Dictionary[int, Citizen] = {}
var _seats: Array[Dictionary] = []


func _init(of_crowd: CrowdSystem, carriage: Carriage) -> void:
	super._init(of_crowd)
	room = carriage
	_standing = room.get_standing_places()
	for bench in room.get_benches():
		for place in bench.places.size():
			_seats.append({"on": bench, "place": place})
	if not room.has_node(^"Figures"):
		var figures := Figures.new(_seats.size() + _standing.size() + 6, SEEN_FROM)
		figures.custom_aabb = room.room
		room.add_child(figures)


## How many are in there without anybody having seen them get in.
func fill(share: float, mix: CrowdMix) -> void:
	for i in roundi((_seats.size() + _standing.size()) * share):
		var citizen := crowd.make_citizen(mix)
		welcome(citizen)
		citizen.frame = room
		var found := _find_place()
		if found.is_empty():
			crowd.dismiss(citizen)
			return
		if found.has("on"):
			(found["on"] as Seats).hold(found["place"], citizen)
			citizen.sit(found["on"], found["place"])
		else:
			_stands[found["stand"]] = citizen
			citizen.place_at(_standing[found["stand"]], crowd.random.randf() * TAU, crowd.get_now())


func has_room() -> bool:
	return people.size() < _seats.size() + _standing.size() - 2


func direct(citizen: Citizen, _now: float) -> void:
	var clip: FigureSheet.Clip = CLIPS[crowd.random.randi() % CLIPS.size()]
	citizen.wait(crowd.random.randf_range(20.0, 90.0), clip)


## Somebody stands in a doorway of the open room. They walk in and find a place.
func let_in(citizen: Citizen, door: Vector3) -> void:
	welcome(citizen)
	citizen.enter(room).go(door * Vector3(0.62, 0.0, 1.0))
	_go_to_a_place(citizen, door.z)


## Gets up and walks out by a door, `door` being its threshold in the room. Whoever is
## not out when it shuts stays.
func let_out(citizen: Citizen, door: Vector3, delay: float, then: Callable) -> void:
	var now := crowd.get_now()
	citizen.drop_plans(now)
	citizen.wait(delay)
	if citizen.is_seated():
		citizen.rise()
	var out := func(who: Citizen) -> void:
		if not room.is_open:
			_go_to_a_place(who, door.z)
			return
		who.go(door + Vector3(signf(door.x) * 0.85, 0.0, 0.0)).then(then)
	var at := citizen.get_place(now)
	citizen.then(_give_up_place)
	citizen.go(room.get_aisle(at.z)).go(room.get_aisle(door.z)).then(out)


func find_way_back(citizen: Citizen, now: float) -> void:
	_give_up_place(citizen)
	if citizen.frame != room:
		crowd.take_in_stray(citizen, now)
	else:
		_go_to_a_place(citizen, citizen.get_place(now).z)


## The far end of the room.
func get_refuge(_citizen: Citizen, threat: Vector3) -> Vector3:
	var at := room.global_transform.affine_inverse() * threat
	var ends := Vector2(room.room.position.z + 1.0, room.room.end.z - 1.0)
	return room.global_transform * room.get_aisle(ends.x if absf(ends.x - at.z) > absf(ends.y - at.z) else ends.y)


func _go_to_a_place(citizen: Citizen, from_z: float) -> void:
	var found := _find_place(from_z)
	if found.is_empty():
		citizen.go(room.get_aisle(from_z))
		return
	if found.has("on"):
		var seats: Seats = found["on"]
		seats.hold(found["place"], citizen)
		var front := room.global_transform.affine_inverse() * seats.get_front(found["place"])
		citizen.go(room.get_aisle(from_z)).go(room.get_aisle(front.z)).go(front).sit(seats, found["place"])
	else:
		var at := _standing[found["stand"]]
		_stands[found["stand"]] = citizen
		citizen.go(room.get_aisle(from_z)).go(room.get_aisle(at.z)).go(at)


func _give_up_place(citizen: Citizen) -> void:
	for stand: int in _stands.keys():
		if _stands[stand] == citizen or _stands[stand].venue != self:
			_stands.erase(stand)
	for seat in _seats:
		(seat["on"] as Seats).let_go(seat["place"], citizen)


## A free one, the nearer the likelier when it matters from where.
func _find_place(from_z: float = NAN) -> Dictionary:
	var free: Array[Dictionary] = []
	if crowd.random.randf() < SITS:
		free = _seats.filter(func(seat: Dictionary) -> bool:
				return (seat["on"] as Seats).is_free(seat["place"]))
	if free.is_empty():
		for stand in _standing.size():
			if not _stands.has(stand) or _stands[stand].venue != self:
				free.append({"stand": stand})
	if free.is_empty():
		return {}
	if is_nan(from_z):
		return free[crowd.random.randi() % free.size()]
	var best := free[0]
	var nearest := INF
	for one in free:
		var z: float = _standing[one["stand"]].z if one.has("stand") else _get_seat_z(one)
		var away := absf(z - from_z) + crowd.random.randf() * 4.0
		if away < nearest:
			nearest = away
			best = one
	return best


func _get_seat_z(seat: Dictionary) -> float:
	return (seat["on"] as Seats).position.z + (seat["on"] as Seats).places[seat["place"]].origin.z

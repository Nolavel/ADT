# =============================================================================
# doors_crowd.gd — DoorsCrowd: people who come out of the towers and go into them.
#
# Out of one door and along the bridges to the next, or to a way with more people on
# it, and from there back in. They walk where the navmesh leads, so nobody has to say
# which bridge joins what.
# =============================================================================
extends CrowdVenue
class_name DoorsCrowd

const PEOPLE: int = 22
const NEAR: float = 150.0
## No farther than this from door to door, metres on foot.
const LONGEST_WAY: float = 190.0
const SQUARE: float = 80.0
## One in so many goes to or from a way, the others from door to door.
const TO_A_WAY: float = 0.55
## Behind the door, and before it.
const INSIDE: float = -0.7
const OUTSIDE: float = 1.3

var _doors: Array[Transform3D] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


func _init(of_crowd: CrowdSystem) -> void:
	super._init(of_crowd)
	for plates in WayMap.get_all_plates():
		_doors.append_array(plates.doors)
	for i in _doors.size():
		var cell := _get_cell(_doors[i].origin)
		if not _cells.has(cell):
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(i)


func look_after(now: float) -> void:
	for citizen: Citizen in people.duplicate():
		if crowd.is_far(citizen.get_position(now), NEAR * 1.6):
			crowd.dismiss(citizen)
	if people.size() >= roundi(PEOPLE * crowd.get_share(crowd.RHYTHM.strollers)):
		return
	var near := _find_near()
	if near.is_empty():
		return
	var door := _doors[near[crowd.random.randi() % near.size()]]
	if crowd.random.randf() < TO_A_WAY:
		var way := crowd.get_promenade(door.origin)
		if way == null or not way.has_in_view(door.origin):
			return
		var on_way := way.way.get_point(way.way.find(door.origin))
		if crowd.random.randf() < 0.5:
			_send_out(door, on_way, func(who: Citizen) -> void: way.take_over(who))
		elif not crowd.find_way(on_way, door * Vector3(0.0, 0.0, OUTSIDE), LONGEST_WAY).is_empty():
			way.expect_turn_off(on_way, _go_home.bind(door))
	else:
		var other := _doors[near[crowd.random.randi() % near.size()]]
		if other.origin.distance_to(door.origin) > 12.0:
			_send_out(door, other * Vector3(0.0, 0.0, OUTSIDE), _go_in.bind(other))


## Somebody out of a door near that place, who has something to do there, or null. Anybody,
## unless it takes one of a kind.
func send_out_to(place: Vector3, and_then: Callable, kind: NPCArchetypeData = null) -> Citizen:
	const NEAR_IT: float = 110.0
	var near: Array[Transform3D] = []
	for i in _find_near():
		if _doors[i].origin.distance_to(place) < NEAR_IT:
			near.append(_doors[i])
	return null if near.is_empty() else _send_out(near[crowd.random.randi() % near.size()], place, and_then, kind)


## Whoever was on their way and has been driven off it: to the nearest door.
func find_way_back(citizen: Citizen, now: float) -> void:
	var here := citizen.get_position(now)
	var best := -1
	for i in _find_near():
		if best < 0 or _doors[i].origin.distance_to(here) < _doors[best].origin.distance_to(here):
			best = i
	if best < 0:
		crowd.take_in_stray(citizen, now)
	else:
		_go_home(citizen, _doors[best])


## Into some door that is not round the corner, or else into the nearest.
func send_home(citizen: Citizen, at_least: float) -> void:
	var here := citizen.get_position(crowd.get_now())
	var far: Array[Transform3D] = []
	for i in _find_near():
		if _doors[i].origin.distance_to(here) > at_least:
			far.append(_doors[i])
	for tries in 4:
		if far.is_empty():
			break
		var door: Transform3D = far.pop_at(crowd.random.randi() % far.size())
		if not crowd.find_way(here, door * Vector3(0.0, 0.0, OUTSIDE), LONGEST_WAY).is_empty():
			_go_home(citizen, door)
			return
	find_way_back(citizen, crowd.get_now())


func is_on_ground() -> bool:
	return true


## Nobody stands about before a door for ever.
func direct(citizen: Citizen, now: float) -> void:
	crowd.take_in_stray(citizen, now)


func _send_out(door: Transform3D, to: Vector3, and_then: Callable, kind: NPCArchetypeData = null) -> Citizen:
	var points := crowd.find_way(door * Vector3(0.0, 0.0, OUTSIDE), to, LONGEST_WAY)
	if points.is_empty():
		return null
	var citizen := crowd.make_citizen(Promenade.get_mix(door.origin.y)) if kind == null else crowd.make_somebody(kind)
	welcome(citizen)
	citizen.is_out_of_reach = true
	citizen.place_at(door * Vector3(crowd.random.randf_range(-0.5, 0.5), 0.0, INSIDE), door.basis.get_euler().y, crowd.get_now())
	citizen.go(door * Vector3(0.0, 0.0, OUTSIDE))
	citizen.then(func(who: Citizen) -> void: who.is_out_of_reach = false)
	crowd.send_along(citizen, points)
	citizen.then(and_then)
	return citizen


func _go_home(citizen: Citizen, door: Transform3D) -> void:
	var points := crowd.find_way(citizen.get_position(crowd.get_now()), door * Vector3(0.0, 0.0, OUTSIDE), LONGEST_WAY)
	if points.is_empty():
		crowd.take_in_stray(citizen, crowd.get_now())
		return
	welcome(citizen)
	crowd.send_along(citizen, points)
	citizen.then(_go_in.bind(door))


## As a picture: nobody has a body where the wall is.
func _go_in(citizen: Citizen, door: Transform3D) -> void:
	crowd.keep_out_of_reach(citizen)
	citizen.go(door * Vector3(0.0, 0.0, INSIDE))
	citizen.then(func(who: Citizen) -> void: crowd.dismiss_later(who))


func _find_near() -> PackedInt32Array:
	var here := crowd.player.global_position
	var found := PackedInt32Array()
	var middle := _get_cell(here)
	for x in range(-2, 3):
		for y in range(-2, 3):
			for i in _cells.get(middle + Vector2i(x, y), PackedInt32Array()):
				if not crowd.is_far(_doors[i].origin, NEAR):
					found.append(i)
	return found


func _get_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))

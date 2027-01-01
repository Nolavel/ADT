# =============================================================================
# shift_crowd.gd — ShiftCrowd: who works under the green signs of the Manifold, and what they
# carry home (docs/architecture/money.md, docs/npc_archetypes.md).
#
# At the benches somebody stands with their hands busy, and with nothing in their pocket. At
# 6, 14 and 22 o'clock the shift ends. They come out of the doors, stand in line at a pay
# box, one hears it count, and each walks off home with the wage on them: some along a full
# deck, some alone. Nothing says who that is. One has seen them paid, or knows the hour.
# =============================================================================
extends CrowdVenue
class_name ShiftCrowd

const MIX: CrowdMix = preload("res://data/crowd/shift_mix.tres")
const NEAR: float = 95.0
## For so many hours of the city after the end of a shift it is paid.
const PAYS_FOR: float = 1.1
## Not out of the doors any more after that part of it.
const COMES_UNTIL: float = 0.75
const COMES_EVERY: Vector2 = Vector2(0.4, 1.1)
## Who is there because of the pay, in line and on the way to it.
const MOST: int = 20
const LINE: int = 4
const COUNTS: Vector2 = Vector2(2.2, 3.8)
## Of the green fronts one in so many pays, and one in so many has somebody at work.
const PAYS_ONE_IN: int = 3
const WORKS_FROM: int = 1
const CELL: float = 60.0
const AT_THE_BENCH: Vector3 = Vector3(0.1, 0.0, 0.92)
## The first in line, and how the others stand beside the wall.
const AT_THE_BOX: Vector3 = Vector3(0.48, 0.0, 0.95)
const BEHIND: Vector3 = Vector3(-0.85, 0.0, 0.08)
## That far it is home at least, if there is a door so far off.
const HOME: float = 45.0


## A green front: a bench, or a box that pays.
class Place:
	var foot: Transform3D
	var pays: bool = false
	var worker: Citizen = null
	var line: Array[Citizen] = []


var _places: Array[Place] = []
var _cells: Dictionary[Vector2i, Array] = {}
var _counters: ShopCounters
var _next: float = 0.0
var _is_open: bool = false
## Whoever works has been sent to the box since the last shift ended.
var _was_paying: bool = false


func _init(of_crowd: CrowdSystem, fronts: Array[Transform3D], counters: ShopCounters) -> void:
	super._init(of_crowd)
	_counters = counters
	for i in fronts.size():
		if i % PAYS_ONE_IN > WORKS_FROM:
			continue
		var place := Place.new()
		place.foot = fronts[i]
		place.pays = i % PAYS_ONE_IN == 0
		_places.append(place)
		_cells.get_or_add(_get_cell(place.foot.origin), []).append(place)


func look_after(now: float) -> void:
	for citizen: Citizen in people.duplicate():
		if crowd.is_far(citizen.get_position(now), NEAR * 1.5):
			crowd.dismiss(citizen)
	var near := _find_near()
	if near.is_empty():
		_is_open = false
		return
	for place in near:
		if place.worker != null and not _is_up(place.worker):
			place.worker = null
		place.line = place.line.filter(_is_up)
	var since := get_hours_since_shift(crowd.get_hour())
	var is_paying := since < PAYS_FOR
	if is_paying and not _was_paying and _is_open:
		_knock_off(near)
	_was_paying = is_paying
	if not _is_open:
		_is_open = true
		_fill(near, is_paying, now)
		return
	if now < _next:
		return
	_next = now + crowd.random.randf_range(COMES_EVERY.x, COMES_EVERY.y)
	if is_paying:
		if since < PAYS_FOR * COMES_UNTIL and people.size() < MOST:
			_call_to_the_box(near)
	else:
		_call_to_the_bench(near)


## Still here and on their feet. Nobody waits behind somebody who lies there.
func _is_up(who: Citizen) -> bool:
	return who.venue == self and (who.body == null or not who.body.is_knocked_down())


## Hours of the city since the last shift ended.
static func get_hours_since_shift(hour: float) -> float:
	var least := INF
	for end in NeonSigns.SHIFTS:
		least = minf(least, fposmod(hour - end, 24.0))
	return least


func is_on_ground() -> bool:
	return true


func direct(citizen: Citizen, now: float) -> void:
	for place in _find_near():
		if place.worker == citizen:
			_work(citizen, place)
			return
	crowd.doors.find_way_back(citizen, now)


func find_way_back(citizen: Citizen, now: float) -> void:
	for place in _places:
		if place.worker == citizen:
			place.worker = null
		place.line.erase(citizen)
	crowd.doors.find_way_back(citizen, now)


# -- At work ----------------------------------------------------------------

## Somebody of the shift. What they earn they have not got yet.
func _make_worker() -> Citizen:
	var worker := crowd.make_citizen(MIX)
	worker.pocket = 0
	return worker


func _fill(near: Array[Place], is_paying: bool, now: float) -> void:
	for place in near:
		if not place.pays:
			if not is_paying and place.worker == null:
				place.worker = _make_worker()
				welcome(place.worker)
				place.worker.place_at(place.foot * AT_THE_BENCH, _get_yaw(place) + PI, now)
				_work(place.worker, place)
		elif is_paying:
			for i in crowd.random.randi_range(0, LINE - 1):
				if people.size() >= MOST:
					break
				var waits := _make_worker()
				welcome(waits)
				place.line.append(waits)
				waits.place_at(place.foot * (AT_THE_BOX + BEHIND * i), _get_yaw(place) + PI, now)
				_step_up(waits, place)


func _work(citizen: Citizen, place: Place) -> void:
	citizen.wait(crowd.random.randf_range(14.0, 50.0), PersonManner.Posture.WORK, _get_yaw(place) + PI)
	citizen.wait(crowd.random.randf_range(2.0, 6.0), PersonManner.Posture.STAND, _get_yaw(place) + PI)


func _call_to_the_bench(near: Array[Place]) -> void:
	var free := near.filter(func(place: Place) -> bool: return not place.pays and place.worker == null)
	if free.is_empty():
		return
	var place: Place = free[crowd.random.randi() % free.size()]
	var citizen := crowd.doors.send_out_to(place.foot * AT_THE_BENCH, func(who: Citizen) -> void:
			if place.worker != null and place.worker != who:
				crowd.doors.find_way_back(who, crowd.get_now())
				return
			place.worker = who
			welcome(who)
			_work(who, place), _pick())
	if citizen != null:
		citizen.pocket = 0


# -- The end of a shift -----------------------------------------------------

## Tools down: whoever stands at a bench goes over to the nearest box.
func _knock_off(near: Array[Place]) -> void:
	for place in near:
		var worker := place.worker
		if worker == null:
			continue
		place.worker = null
		var box := _find_box(near, place.foot.origin)
		if box == null:
			continue
		worker.drop_plans(crowd.get_now())
		worker.wait(crowd.random.randf_range(0.5, 5.0), PersonManner.Posture.STAND)
		_walk(worker, box.foot * (AT_THE_BOX + Vector3(0.0, 0.0, 1.0)))
		worker.then(_join_line.bind(box))


func _call_to_the_box(near: Array[Place]) -> void:
	var box := _find_box(near, crowd.player.global_position + Vector3(crowd.random.randf_range(-40.0, 40.0), 0.0, crowd.random.randf_range(-40.0, 40.0)))
	if box == null:
		return
	var citizen := crowd.doors.send_out_to(box.foot * (AT_THE_BOX + Vector3(0.0, 0.0, 1.0)), _join_line.bind(box), _pick())
	if citizen != null:
		citizen.pocket = 0


func _find_box(near: Array[Place], at: Vector3) -> Place:
	var best: Place = null
	for place in near:
		if place.pays and place.line.size() < LINE \
				and (best == null or place.foot.origin.distance_squared_to(at) < best.foot.origin.distance_squared_to(at)):
			best = place
	return best


func _join_line(citizen: Citizen, box: Place) -> void:
	if box.line.size() >= LINE:
		citizen.wait(crowd.random.randf_range(2.0, 6.0), citizen.pick_posture())
		citizen.then(_join_line.bind(box))
		return
	welcome(citizen)
	box.line.append(citizen)
	_step_up(citizen, box)


## To their place in line, and up to the box when nobody is before them.
func _step_up(citizen: Citizen, box: Place) -> void:
	var turn := box.line.find(citizen)
	if turn < 0:
		crowd.doors.find_way_back(citizen, crowd.get_now())
		return
	citizen.go(box.foot * (AT_THE_BOX + BEHIND * turn))
	if turn > 0:
		citizen.wait_until(func() -> bool: return box.line.find(citizen) < turn, PersonManner.Posture.WAIT,
				_get_yaw(box) + PI * 0.5)
		citizen.then(_step_up.bind(box))
		return
	citizen.wait(crowd.random.randf_range(COUNTS.x, COUNTS.y), PersonManner.Posture.STAND, _get_yaw(box) + PI)
	citizen.then(_pay.bind(box))


func _pay(citizen: Citizen, box: Place) -> void:
	var wage := IrisRecords.FARES.shift_pay
	var tokens := crowd.random.randi_range(wage.x, wage.y)
	citizen.put_in_pocket(tokens)
	_counters.pay_out(box.foot, tokens)
	box.line.erase(citizen)
	## A look at it, and home.
	citizen.wait(crowd.random.randf_range(0.8, 2.0), PersonManner.Posture.STAND, _get_yaw(box))
	citizen.then(func(who: Citizen) -> void: crowd.doors.send_home(who, HOME))


func _walk(citizen: Citizen, to: Vector3) -> void:
	var points := crowd.find_way(citizen.get_position(crowd.get_now()), to, NEAR)
	if points.is_empty():
		citizen.go(to)
	else:
		crowd.send_along(citizen, points)


func _pick() -> NPCArchetypeData:
	return MIX.pick(crowd.random)


func _get_yaw(place: Place) -> float:
	return place.foot.basis.get_euler().y


func _find_near() -> Array[Place]:
	var found: Array[Place] = []
	var here := crowd.player.global_position
	if absf(here.y - WorldSystems.MANIFOLD_LEVEL) > NEAR:
		return found
	var middle := _get_cell(here)
	for x in range(-2, 3):
		for y in range(-2, 3):
			for place: Place in _cells.get(middle + Vector2i(x, y), []):
				if not crowd.is_far(place.foot.origin, NEAR):
					found.append(place)
	return found


func _get_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

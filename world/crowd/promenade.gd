# =============================================================================
# promenade.gd — Promenade: the people on one way, a path or a deck over the ice.
#
# Only as much of it as one can see is peopled, a window that goes along with the
# player. Everybody keeps to the right and walks on out of the window at the end of it.
# Where something branches off, a dock, a lift, a door, another way, some turn off.
# =============================================================================
extends CrowdVenue
class_name Promenade

const MIX: CrowdMix = preload("res://data/crowd/street_mix.tres")
const MIX_GLARE: CrowdMix = preload("res://data/crowd/glare_mix.tres")
## Metres of the way to either side of the player that have people on them, and how
## far from the way that begins.
const WINDOW: float = 170.0
const IN_REACH: float = 230.0
## Metres of way for each person at the busiest hour.
const ROOM: float = 4.6
## The higher, the fewer: in the Glare one is seen (docs/core_loop.md, 10).
const ROOM_IN_THE_GLARE: float = 11.0
const NEWCOMERS_AT_ONCE: int = 4
## That part of them goes another way where somebody was killed yesterday.
const STAY_AWAY: float = 0.45
## Farther than this nobody is missed, behind one's back and before one's eyes.
const UNNOTICED: float = 45.0
const BARELY_SEEN: float = 120.0
## Out of the middle, to one's right, as a part of the half width.
const KEEP_RIGHT: float = 0.42
const STAGGER: float = 0.3
## Metres from step to step. On bare ground more often, or they float over hollows.
const STRIDE: Vector2 = Vector2(7.0, 10.0)
const STRIDE_ON_GROUND: Vector2 = Vector2(3.0, 4.2)
## Going round what stands on the way begins that far from its middle: farther than half
## a step, or one leads through it.
const ROUND_IT: float = 8.0

var way: WayLine
var _is_open: bool = false
var _here: float = 0.0
var _room: float
## Where one may turn off for good: { along, chance, take: Callable, which says whether
## it took them }.
var _branches: Array[Dictionary] = []
## What stands at one edge of it, a dock: { along, side, room }, metres free on that side.
var _blocks: Array[Dictionary] = []
## Somebody is wanted somewhere else, once: { along, take: Callable }.
var _turn_offs: Array[Dictionary] = []


func _init(of_crowd: CrowdSystem, on_way: WayLine) -> void:
	super._init(of_crowd)
	way = on_way
	_room = ROOM_IN_THE_GLARE if way.points[0].y > WorldSystems.STRATUM_MANIFOLD_TOP else ROOM


## Who walks at that height.
static func get_mix(height: float) -> CrowdMix:
	if height > WorldSystems.STRATUM_MANIFOLD_TOP:
		return MIX_GLARE
	return PlatformCrowd.MIX_HIGH if height > WorldSystems.STRATUM_DOGGERLAND_TOP else MIX


func get_distance(point: Vector3) -> float:
	return way.get_point(way.find(point)).distance_to(point)


func is_open() -> bool:
	return _is_open


## Whether what lies beside it there is in the window.
func has_in_view(at: Vector3) -> bool:
	return _is_open and absf(_get_ahead(way.find(at))) < WINDOW


## One in so many who come by goes in there, as long as there is room.
func add_branch(at: Vector3, chance: float, take: Callable) -> void:
	_branches.append({"along": way.find(at), "chance": chance, "take": take})


## Something stands on the way, its inner face there.
func go_round(at: Vector3) -> void:
	var along := way.find(at)
	var aside := (way.place(along).affine_inverse() * at).x
	if absf(aside) < way.half_width + 0.5:
		_blocks.append({"along": along, "side": signf(aside), "room": absf(aside) - 0.55})


## Whoever comes by next leaves the way there.
func expect_turn_off(at: Vector3, take: Callable) -> void:
	if _turn_offs.size() < 6:
		_turn_offs.append({"along": way.find(at), "take": take})


## Somebody steps onto the way from beside it.
func take_over(citizen: Citizen) -> void:
	welcome(citizen)
	citizen.along = way.find(citizen.get_position(crowd.get_now()))
	citizen.way = crowd.pick_way(way, citizen.along)
	citizen.aside = crowd.random.randf_range(-STAGGER, STAGGER)
	citizen.go(_place(citizen))


func look_after(now: float) -> void:
	var was_here := _here
	_here = way.find(crowd.player.global_position)
	if absf(_get_ahead(was_here)) > WINDOW * 0.5:
		_is_open = false
	if crowd.is_far(way.get_point(_here), IN_REACH):
		dismiss_all()
		_turn_offs.clear()
		_is_open = false
		return
	for citizen: Citizen in people.duplicate():
		if absf(_get_ahead(citizen.along)) > WINDOW + 12.0:
			crowd.dismiss(citizen)
	## Where something has happened fewer come by for some days (Yesterday).
	var sore := minf(Yesterday.of(crowd.get_tree()).get_sore(way.get_point(_here)), 1.0)
	var wanted := roundi(_get_window() / _room * crowd.get_share(crowd.RHYTHM.strollers) * (1.0 - STAY_AWAY * sore))
	if not _is_open:
		_is_open = true
		var from := -WINDOW if way.is_ring else maxf(-WINDOW, -_here)
		var to := WINDOW if way.is_ring else minf(WINDOW, way.get_length() - _here)
		for i in wanted - people.size():
			_add_person(crowd.random.randf_range(from, to))
	for i in mini(wanted - people.size(), NEWCOMERS_AT_ONCE):
		_add_person(WINDOW * _get_emptier_end())
	if people.size() > wanted:
		_send_somebody_home(now)
	_let_come_by_again()


func direct(citizen: Citizen, _now: float) -> void:
	var stride := STRIDE_ON_GROUND if way.kind == WayLine.Kind.PATH else STRIDE
	var step := crowd.random.randf_range(stride.x, stride.y)
	for turn_off in _turn_offs if not citizen.goes_by else []:
		if _is_next(citizen, turn_off["along"], step):
			_turn_offs.erase(turn_off)
			_walk_to(citizen, turn_off["along"])
			citizen.then(turn_off["take"])
			return
	for branch in _branches if not citizen.goes_by else []:
		if _is_next(citizen, branch["along"], step) and crowd.random.randf() < float(branch["chance"]):
			if (branch["take"] as Callable).call(citizen):
				return
	var next := citizen.along + citizen.way * step
	if not way.is_ring and (next < 0.0 or next > way.get_length()):
		citizen.way = -citizen.way
		next = citizen.along + citizen.way * step
	_walk_to(citizen, next)


func find_way_back(citizen: Citizen, now: float) -> void:
	citizen.along = way.find(citizen.get_position(now))
	citizen.way = crowd.pick_way(way, citizen.along)
	direct(citizen, now)


## Whoever walks past him walks on. Whoever comes towards him turns round.
func turn_away(citizen: Citizen, from: Vector3, now: float) -> float:
	citizen.along = way.find(citizen.get_position(now))
	var ahead := _get_between(way.find(from), citizen.along)
	if ahead * citizen.way > 0.0:
		return 1.0
	citizen.goes_by = false
	break_off(citizen, from, now)
	citizen.way = 1 if ahead >= 0.0 else -1
	return 3.0


func is_on_ground() -> bool:
	return true


func _walk_to(citizen: Citizen, along: float) -> void:
	citizen.along = along
	citizen.go(_place(citizen))


## Signed metres from the middle of the window, the short way round.
func _get_ahead(along: float) -> float:
	return _get_between(_here, along)


## Metres of way in the window: less where the way ends in it.
func _get_window() -> float:
	if way.is_ring:
		return WINDOW * 2.0
	return minf(way.get_length(), _here + WINDOW) - maxf(0.0, _here - WINDOW)


## It gets late, or a train has brought more than there is room for.
func _send_somebody_home(now: float) -> void:
	for citizen in people:
		var at := citizen.get_position(now)
		if citizen.body == null and not citizen.goes_by and crowd.is_far(at, UNNOTICED if not crowd.is_seen(at) else BARELY_SEEN):
			crowd.dismiss(citizen)
			return


## 1 for the end of the window ahead, -1 for the one behind.
func _get_emptier_end() -> float:
	var ahead := 0.0
	var behind := 0.0
	for citizen in people:
		ahead = maxf(ahead, _get_ahead(citizen.along))
		behind = minf(behind, _get_ahead(citizen.along))
	return 1.0 if ahead + behind + crowd.random.randf_range(-ROOM, ROOM) < 0.0 else -1.0


func _add_person(ahead: float) -> void:
	var along := _here + ahead
	if not way.is_ring and (along < 0.0 or along > way.get_length()):
		## The way ends before the window does: from there nobody comes unseen.
		return
	var citizen := crowd.make_citizen(get_mix(way.points[0].y))
	welcome(citizen)
	citizen.way = 1 if crowd.random.randf() < 0.5 else -1
	if absf(ahead) >= WINDOW:
		citizen.way = -int(signf(ahead))
	citizen.aside = crowd.random.randf_range(-STAGGER, STAGGER)
	citizen.along = along
	citizen.place_at(_place(citizen), 0.0, crowd.get_now())


## Somebody who has seen him at it here yesterday goes the same way as then, and past him.
func _let_come_by_again() -> void:
	var side := _get_emptier_end()
	var ahead := _get_unseen(side)
	if not way.is_ring and (_here + ahead < 0.0 or _here + ahead > way.get_length()):
		return
	var citizen := crowd.find_who_comes_by_again(self)
	if citizen == null:
		return
	welcome(citizen)
	citizen.way = -int(signf(ahead))
	citizen.aside = crowd.random.randf_range(-STAGGER, STAGGER)
	citizen.along = _here + ahead
	citizen.place_at(_place(citizen), 0.0, crowd.get_now())


## As near as somebody can come from without being seen to appear.
func _get_unseen(side: float) -> float:
	for off: float in [UNNOTICED * 1.3, -UNNOTICED * 1.3]:
		if not crowd.is_seen(way.get_point(_here + off * side)):
			return off * side
	return WINDOW * side


func _place(citizen: Citizen) -> Vector3:
	var aside := (citizen.way * KEEP_RIGHT + citizen.aside) * way.half_width
	for block in _blocks:
		if absf(_get_between(citizen.along, block["along"])) < ROUND_IT:
			aside = minf(aside * float(block["side"]), block["room"]) * float(block["side"])
	var at := way.place(citizen.along, aside).origin
	return crowd.put_on_floor(at) if way.kind == WayLine.Kind.PATH else at


func _is_next(citizen: Citizen, along: float, step: float) -> bool:
	var ahead := _get_way_to(citizen, along)
	return ahead > 0.0 and ahead < step + 0.5


## Metres until somebody passes a place along the way, below zero once they have.
func _get_way_to(citizen: Citizen, along: float) -> float:
	return _get_between(citizen.along, along) * citizen.way


## The short way round.
func _get_between(from: float, to: float) -> float:
	if not way.is_ring:
		return to - from
	var length := way.get_length()
	return fposmod(to - from + length * 0.5, length) - length * 0.5

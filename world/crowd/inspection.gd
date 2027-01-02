# =============================================================================
# inspection.gd — Inspection: two of the BRPD who look who has a ticket.
#
# Always two, a human and a robot: one sees a face, the other reads the eye. They stand
# behind the gates of a station and look at who comes in. When the player takes a train
# there they get into a car within their reach, go through it one to each end, and at
# the next stop into the one beside it. Whoever has no ticket owes the fine and is told
# to get off, is shoved out at the next stop, and hit when that does not help.
#
# One sees them coming: red, at the gates, then between oneself and the door. One can
# let the train go, take a car far from the gates, or get off before they are through.
#
# There is one pair for the whole city, and it is where the player is.
# =============================================================================
extends CrowdVenue
class_name Inspection

enum Phase { OFF, AT_THE_GATES, GETTING_IN, GOING_THROUGH, ASKING, THROWING_OFF, GETTING_OUT }

const PATROLMAN: NPCArchetypeData = preload("res://data/npc_archetypes/patrolman.tres")
## Seconds between two of them, and how likely they stand at a station.
const EVERY: float = 240.0
const LIKELY: float = 0.35
const LIKELY_HIGH: float = 0.7
const STAND_AT: float = MetroStation.GATES_AT - 2.9
const PACE: float = 1.25
const HURRY: float = 2.7
## They go no farther along the platform than this, unless they have seen a leap.
const REACH: float = 34.0
const STRIDE: float = 2.4
const BESIDE: float = 1.6
## From being asked to the answer, seconds.
const READING: float = 1.4
## The doors stand open for so long before they lay hands on somebody.
const GRACE: float = 2.8
const SHOVE_EVERY: float = 1.2
const SHOVE: float = 6.5
## The third and the fourth hurt. They want somebody out, not dead.
const HITS: Array[int] = [3, 4]
const DAMAGE: float = 7.0

## As near as that it is the station he went in at.
const NOT_THERE: float = 200.0

var phase: Phase = Phase.OFF

var _platform: PlatformCrowd = null
var _train: MetroTrain = null
var _car: int = -1
var _since: float = 0.0
var _next_from: float = 60.0
var _next_shove: float = 0.0
var _shoves: int = 0
var _was_open: bool = false
var _has_asked: bool = false
var _has_seen_a_leap: bool = false
## They know that he comes, and off a train: they look at the platform and not at the gates.
var _expects_him: bool = false


## The crowd of a station has just been put there. Where a shut eye has been let through a gate (IrisRecords.tip_off()),
## they stand at every station he may get off at, whatever else they had to do.
func consider(platform: PlatformCrowd) -> void:
	if _waits_for_him(platform):
		_call_off()
		_expects_him = true
		begin(platform)
		return
	var likely := LIKELY_HIGH if platform.station.global_position.y > WorldSystems.STRATUM_DOGGERLAND_TOP else LIKELY
	if phase == Phase.OFF and platform.station.gates != null and crowd.get_now() > _next_from \
			and crowd.random.randf() < likely and not Respite.of(crowd.get_tree()).is_on():
		begin(platform)


func _waits_for_him(platform: PlatformCrowd) -> bool:
	var records := crowd.get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var tip := records.get_tip(crowd.player.get_actor_id())
	return tip != Vector3.INF and platform.station.gates != null and platform.station.global_position.distance_to(tip) > NOT_THERE


func begin(platform: PlatformCrowd) -> void:
	_platform = platform
	_has_asked = false
	_has_seen_a_leap = false
	_shoves = 0
	for n in 2:
		var who := crowd.make_somebody(PATROLMAN,
				ActorBase.Nature.HUMAN if n == 0 else ActorBase.Nature.ROBOT)
		who.pace = PACE
		welcome(who)
		who.frame = platform.station
		who.place_at(_get_post(n), _get_post_yaw(), crowd.get_now())
	platform.station.gates.dodged.connect(_on_dodged)
	_change(Phase.AT_THE_GATES)


func look_after(now: float) -> void:
	if phase == Phase.OFF:
		return
	if people.size() < 2 or people.all(func(who: Citizen) -> bool: return crowd.is_far(who.get_position(now), 330.0)):
		_call_off()
		return
	## One of them is on the floor or has something else to see to: nobody reads anything.
	## Once they are up again it is over, see find_way_back().
	if people.any(func(who: Citizen) -> bool: return who.is_astray()):
		return
	match phase:
		Phase.AT_THE_GATES:
			_look_for_a_rider()
		Phase.GETTING_IN:
			if people.all(func(who: Citizen) -> bool: return who.frame == _get_room()):
				_go_through()
		Phase.GOING_THROUGH:
			_look_at_who_is_there()
		Phase.ASKING:
			_ask(now)
		Phase.THROWING_OFF:
			_throw_off(now)
		Phase.GETTING_OUT:
			if _get_room().is_open:
				_get_out()
	_was_open = _train != null and _get_room().is_open


## Nothing left to do for the moment: whoever waits looks about.
func direct(citizen: Citizen, _now: float) -> void:
	citizen.wait(3.0, PersonManner.Posture.STAND, _get_post_yaw() if phase == Phase.AT_THE_GATES else NAN)


## Knocked over or called away: the inspection is over.
func find_way_back(citizen: Citizen, now: float) -> void:
	var ride := crowd.get_ride(citizen.frame as Carriage) if citizen.frame is Carriage else null
	_call_off()
	if ride != null:
		ride.welcome(citizen)
		ride.find_way_back(citizen, now)


# -- At the station -------------------------------------------------------

func _look_for_a_rider() -> void:
	var room := Carriage.carrying(crowd.player) as MetroCar
	if room == null:
		return
	for train in crowd.metro.get_open_trains():
		if train.phase == MetroTrain.Phase.OPEN and train.get_stop()["station"] == _platform.station and train.cars.has(room):
			_get_in(train, train.cars.find(room))


## Into the car nearest to the player's that is not too far to walk.
func _get_in(train: MetroTrain, players_car: int) -> void:
	var here := people[0].get_place(crowd.get_now())
	var best := Vector2i(-1, -1)
	var least := INF
	for i in train.cars.size():
		for door in MetroCar.DOORS.size():
			var away := here.distance_to(_platform.get_outside(train, i, door))
			if away > REACH and not _has_seen_a_leap:
				continue
			var cost := absi(i - players_car) * 1000.0 + away
			if cost < least:
				least = cost
				best = Vector2i(i, door)
	if best.x < 0:
		return
	_train = train
	_car = best.x
	var outside := _platform.get_outside(train, best.x, best.y)
	var far := here.distance_to(outside)
	for n in 2:
		var who := people[n]
		who.drop_plans(crowd.get_now())
		who.pace = HURRY if far > 9.0 or _has_seen_a_leap else PACE * 1.3
		_platform.walk_along(who, who.get_place(crowd.get_now()), -outside.z, 1 if outside.x > 0.0 else -1)
		who.wait(n * 0.9).go(outside)
		_step_in(who, best.y)
	train.hold(minf(far / people[0].pace + 5.0, 24.0))
	_change(Phase.GETTING_IN)


func _step_in(who: Citizen, door: int) -> void:
	var room := _get_room()
	var side := _train.get_door_side(_car)
	who.then(func(one: Citizen) -> void:
		if not room.is_open:
			_call_off()
			return
		one.pace = PACE
		one.enter(room).go(Vector3(side * MetroCar.HALF_WIDTH * 0.62, 0.0, MetroCar.DOORS[door]))
		one.go(room.get_aisle(MetroCar.DOORS[door])))


# -- In the car -----------------------------------------------------------

## One to each end, looking left and right on the way.
func _go_through() -> void:
	var now := crowd.get_now()
	var ends := _get_ends()
	var first := people[0].get_place(now).z
	for n in 2:
		var who := people[n]
		who.drop_plans(now)
		## The human takes the shorter half.
		var end := ends.x if (absf(first - ends.x) < absf(first - ends.y)) == (n == 0) else ends.y
		var z := who.get_place(now).z
		var look := 1.0
		while absf(end - z) > 0.3:
			z = move_toward(z, end, STRIDE)
			who.go(_get_room().get_aisle(z)).wait(0.8, PersonManner.Posture.STAND, look * PI * 0.5)
			look = -look
	_change(Phase.GOING_THROUGH)


func _look_at_who_is_there() -> void:
	var room := _get_room()
	var is_here := Carriage.carrying(crowd.player) == room
	if is_here and not _has_asked:
		for who in people:
			if who.get_position(crowd.get_now()).distance_to(crowd.player.global_position) < BESIDE:
				_begin_to_ask(who)
				return
	if not room.is_open or _was_open:
		return
	var players_car := _train.cars.find(Carriage.carrying(crowd.player) as MetroCar)
	if _has_asked or players_car < 0 or players_car == _car:
		_change(Phase.GETTING_OUT)
	else:
		_change_cars(_car + signi(players_car - _car))


## Out, along the platform and into the one beside it.
func _change_cars(to: int) -> void:
	var there := crowd.get_platform(_train.get_stop()["station"])
	if there == null:
		_change(Phase.GETTING_OUT)
		return
	var now := crowd.get_now()
	var side := _train.get_door_side(_car)
	var out := 0
	var into := 0
	var least := INF
	for a in MetroCar.DOORS.size():
		for b in MetroCar.DOORS.size():
			var away := there.get_outside(_train, _car, a).distance_to(there.get_outside(_train, to, b))
			if away < least:
				least = away
				out = a
				into = b
	var left := _car
	_car = to
	_platform = there
	for n in 2:
		var who := people[n]
		var door := MetroCar.DOORS[out]
		var room := _train.cars[left]
		who.drop_plans(now)
		who.pace = HURRY
		who.go(room.get_aisle(who.get_place(now).z)).go(room.get_aisle(door))
		who.go(Vector3(side * (MetroCar.HALF_WIDTH + 0.85), 0.0, door)).enter(there.station)
		who.go(there.get_outside(_train, to, into))
		_step_in(who, into)
	_train.hold(14.0)
	_change(Phase.GETTING_IN)


func _begin_to_ask(finder: Citizen) -> void:
	_change(Phase.ASKING)
	_say(&"npc_inspects", finder)
	_close_in()


## The answer needs the eye of the robot.
func _ask(now: float) -> void:
	if Carriage.carrying(crowd.player) != _get_room():
		_change(Phase.GETTING_OUT)
		return
	_close_in()
	var robot := people[1]
	if now - _since < READING or robot.get_position(now).distance_to(crowd.player.global_position) > BESIDE * 1.4 and now - _since < 8.0:
		return
	_has_asked = true
	if FareGates.has_ticket:
		_say(&"npc_lets_go", robot)
		_go_through()
		return
	var records := crowd.get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	records.note_unpaid(crowd.player.get_actor_id())
	_say(&"npc_throws_off", robot)
	_change(Phase.THROWING_OFF)


func _throw_off(now: float) -> void:
	var room := _get_room()
	if Carriage.carrying(crowd.player) != room:
		_change(Phase.GETTING_OUT)
		return
	_close_in()
	if not room.is_open:
		_next_shove = now + GRACE
		return
	if now < _next_shove:
		return
	_next_shove = now + SHOVE_EVERY
	_shoves += 1
	_train.hold(6.0)
	var at := room.global_transform.affine_inverse() * crowd.player.global_position
	var door := _get_nearest_door(at.z)
	## To the door along the car first, and only then through it.
	var to := Vector3(_train.get_door_side(_car) * (MetroCar.HALF_WIDTH + 1.5), 0.0, door)
	if absf(at.z - door) > MetroCar.DOOR_WIDTH * 0.4:
		to.x = at.x
	var way := room.global_basis * (to - Vector3(at.x, 0.0, at.z))
	way.y = 0.0
	_say(&"npc_throws_off", people[_shoves % 2])
	crowd.player.be_shoved(way.normalized() * SHOVE, DAMAGE if HITS.has(_shoves) else 0.0)


static func _get_nearest_door(z: float) -> float:
	var nearest := MetroCar.DOORS[0]
	for door in MetroCar.DOORS:
		if absf(door - z) < absf(nearest - z):
			nearest = door
	return nearest


## Facing the player: one on either side along the car, or both between them and the
## rest of it when it is time to go.
func _close_in() -> void:
	var now := crowd.get_now()
	var room := _get_room()
	var at := room.global_transform.affine_inverse() * crowd.player.global_position
	var ends := _get_ends()
	for n in 2:
		var who := people[n]
		var here := who.get_place(now)
		var way := signf(here.z - at.z)
		if phase == Phase.THROWING_OFF:
			var door := _get_nearest_door(at.z)
			way = signf(at.z - door) if absf(at.z - door) > 0.3 else 1.0
			way *= 1.0 + n * 0.9
		elif n == 1 and way == signf(people[0].get_place(now).z - at.z) and absf(here.z - at.z) > absf(people[0].get_place(now).z - at.z):
			way *= 2.0
		var spot := room.get_aisle(clampf(at.z + way * 0.95, ends.x, ends.y))
		var facing := atan2(at.x - spot.x, at.z - spot.z)
		if Vector2(here.x - spot.x, here.z - spot.z).length() < 0.7:
			if who.is_out_of_plans() or who.is_walking():
				who.drop_plans(now)
				who.wait(1.0, PersonManner.Posture.STAND, facing)
		else:
			who.drop_plans(now)
			who.pace = PACE * 1.5
			who.go(spot).wait(1.0, PersonManner.Posture.STAND, facing)


# -- When it is over ------------------------------------------------------

func _get_out() -> void:
	var there := crowd.get_platform(_train.get_stop()["station"])
	var ride := crowd.get_ride(_get_room())
	if there == null or ride == null:
		_call_off()
		return
	for n in 2:
		var who := people[0]
		var z := _get_nearest_door(who.get_place(crowd.get_now()).z)
		ride.welcome(who)
		ride.let_out(who, Vector3(_train.get_door_side(_car) * MetroCar.HALF_WIDTH, 0.0, z), n * 0.9, func(one: Citizen) -> void:
			one.enter(there.station)
			there.welcome(one)
			one.then(there.leave))
	_end()


## Wherever they are, they are nobody in particular from now on.
func _call_off() -> void:
	for who: Citizen in people.duplicate():
		var ride := crowd.get_ride(who.frame as Carriage) if who.frame is Carriage else null
		if ride != null:
			ride.welcome(who)
			ride.find_way_back(who, crowd.get_now())
		elif who.frame is MetroStation and not crowd.is_far(who.get_position(crowd.get_now()), 300.0):
			var there := crowd.get_platform(who.frame as MetroStation)
			there.welcome(who)
			who.drop_plans(crowd.get_now())
			there.leave(who)
		else:
			crowd.dismiss(who)
	_end()


func _end() -> void:
	if _platform != null and _platform.station.gates != null and _platform.station.gates.dodged.is_connected(_on_dodged):
		_platform.station.gates.dodged.disconnect(_on_dodged)
	_platform = null
	_expects_him = false
	_train = null
	_car = -1
	_next_from = crowd.get_now() + EVERY
	_change(Phase.OFF)


func _on_dodged() -> void:
	if phase != Phase.AT_THE_GATES:
		return
	_has_seen_a_leap = true
	_say(&"npc_inspects", people[0])


func _change(to: Phase) -> void:
	phase = to
	_since = crowd.get_now()
	_next_shove = _since + GRACE


func _say(what: StringName, who: Citizen) -> void:
	var words := crowd.get_tree().get_first_node_in_group(ComicEffectSystem.GROUP_COMIC_EFFECT_SYSTEM) as ComicEffectSystem
	if words != null and who.body != null:
		words.try_spawn(what, who.body.global_position, who.body)


func _get_room() -> MetroCar:
	return _train.cars[_car] if _train != null and _car >= 0 and _car < _train.cars.size() else null


## How far one can go in the car, the wall of the cab left alone.
func _get_ends() -> Vector2:
	var room := _get_room().room
	return Vector2(maxf(room.position.z + 1.3, MetroCar.CAB_WALL + 1.1), room.end.z - 1.3)


func _get_post(n: int) -> Vector3:
	return _platform.station.get_place(-0.5 if n == 0 else 0.5, -STAND_AT).origin


func _get_post_yaw() -> float:
	return _platform.station.get_place(0.0, -STAND_AT).basis.get_euler().y + (PI if _expects_him else 0.0)

# =============================================================================
# crowd_system.gd — CrowdSystem: the people of the city beside those placed by hand.
#
# Scene-scoped (WORLD_SYSTEM_SCRIPTS). Two things:
#
# WHO IS WHERE. Venues (CrowdVenue) near the player fill up and empty by the clock
# (CityRhythm) and give people something to do: walk on, wait, get in, get off.
#
# WHO HAS A BODY. A fixed number of them is made once and lent to whoever is nearest
# to the player; everybody else is a picture (Citizen, Figures). Nothing is made or
# freed while the game runs.
#
# Identity: docs/architecture/npc_and_incidents.md. Nobody here has an id until a
# record names them; whoever is still named by one may be met again.
# =============================================================================
class_name CrowdSystem
extends Node3D

const GROUP: StringName = &"crowd_system"
const NPC: PackedScene = preload("res://npc/npc.tscn")
const RHYTHM: CityRhythm = preload("res://data/city_rhythm.tres")

const BODIES: int = 24
## Nearer than this somebody gets a body, farther than that it is taken back.
const LEND_RANGE: float = 20.0
const RETURN_RANGE: float = 27.0
## Whoever runs or lies there keeps the body longer: a picture can do neither.
const KEEP_RANGE: float = 60.0
## Bodies changing hands in one go.
const LENT_AT_ONCE: int = 3
const LEND_TICKS: int = 6
const VENUE_TICKS: int = 15
## A lift that comes down no farther than this from the middle of a way belongs to it,
## and a way that ends no farther than that from another leads on to it, metres.
const BESIDE_THE_LIFT: float = 18.0
const BETWEEN_WAYS: float = 40.0
## Two places no farther up or down from each other than this are on one floor.
const LEVEL_WITH: float = 0.5
## On bare ground a picture asks how high it is every so many metres.
const STEP_ON_GROUND: float = 4.0
const MANNERS_TICKS: int = 4
## Whoever is nearer than this in front is somebody to mind, metres, and nearer than
## that one waits.
const ELBOW_ROOM: float = 1.05
const TOO_CLOSE: float = 0.5
const ROUND_HIM: float = 1.9
## The player pushes people aside from that near, and that fast.
const PUSH_RANGE: float = 1.0
const PUSH_SPEED: float = 1.7
const PUSH_PATIENCE: float = 1.0
## Nobody waits behind the same back longer than this, seconds.
const MANNERS_LAST: float = 2.5
## Cars and buses nearer than this have people in them.
const RIDE_RANGE: float = 230.0
const SLEEP_RANGE: float = 110.0
const WAKE_RANGE: float = 95.0
## From there on they move in every second and in every third tick, metres.
const STRIDES: Vector2 = Vector2(25.0, 50.0)
## Where bodies wait. Nothing is there.
const TALK_RANGE: float = 32.0
const TALKERS_AT_ONCE: int = 60
const POOL: Vector3 = Vector3(0.0, -900.0, 0.0)
## Of the people without a body one in so many is asked in a tick.
const PEOPLE_TICKS: int = 4
## Farther than this nobody sees whether somebody is there or not.
const OUT_OF_SIGHT: float = 150.0
## One in so many newcomers is somebody who remembers the player, if there is one, and
## not sooner than this after they lost sight of each other, seconds.
const ACQUAINTANCE: float = 0.05
const SOME_TIME: float = 180.0
## The day after, where they have met him, one of them comes by: that likely in every quarter of a second, and not more than
## one in so many seconds. So near to it, metres. Nearer than that they have met.
const COMES_BY_AGAIN: float = 0.025
const HAS_MET: float = 32.0
const ONE_IN: float = 45.0
const THE_DAY_AFTER: float = 4.0
const WHERE_IT_WAS: float = 90.0
const BESIDE_THE_WAY: float = 14.0
const MOST_KNOWN: int = 24

var player: CharacterBody3D
var traffic: AirTraffic
var metro: HoverMetroSystem
var random := RandomNumberGenerator.new()

var _now: float = 0.0
var _clock: GameClockSystem
var _incidents: IncidentRegistry
var _memories: ActorMemoryRegistry
## Of those near the player and of those farther than Figures.FAR.
var _figures: Figures
var _far_figures: Figures
var _venues: Array[CrowdVenue] = []
var _stalls: Array[StallCrowd] = []
var doors: DoorsCrowd
var inspection: Inspection
var hush: Hush
var uproar: Uproar
var _promenades: Array[Promenade] = []
var _platforms: Array[PlatformCrowd] = []
var _rides: Dictionary[Carriage, Ride] = {}
var _wayside: Wayside
var _people: Array[Citizen] = []
## Those of them who have a body at the moment.
var _embodied: Array[Citizen] = []
var _spare: Array[NPCBase] = []
## People the level has put somewhere by hand.
var _placed: Array[NPCBase] = []
## Seconds somebody has been kept waiting by whoever is in front of them.
var _waited: Dictionary[Citizen, float] = {}
var _ground: GroundHeight
## Seconds the player has been pushing against somebody.
var _pressed: Dictionary[NPCBase, float] = {}
var _bodies: Array[NPCBase] = []
## The talk around the player: who has been asked last, what has been counted since the
## first of them, and what came of the round before.
var _next_talker: int = 0
var _talk: Vector3
var _talk_share: float = 0.0
var _talkers: float = 0.0
var _talk_at: Vector3
var _talk_loudness: float = 0.0
var _talk_left: float = 1.0
## What they are on board of, or null.
var _talk_room: Carriage = null
var _next_id: int = 1
## People some record names, gone from sight, the longest first.
var _known: Array[Citizen] = []
var _next_known: float = 0.0


func _ready() -> void:
	add_to_group(Heard.GROUP)
	add_to_group(GROUP)
	name = "CrowdSystem"
	## After the carriages have moved, before anybody sits or walks.
	process_physics_priority = Carriage.BEFORE_PASSENGERS + 10
	random.randomize()
	var everywhere := AABB(Vector3.ONE * -6000.0, Vector3.ONE * 12000.0)
	_figures = Figures.new(everywhere, 0.0)
	_far_figures = Figures.new(everywhere, 0.0, true)
	_far_figures.name = "FarFigures"
	add_child(_figures)
	add_child(_far_figures)


func on_world_ready(context: WorldContext) -> void:
	player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_incidents = context.get_system(IncidentRegistry) as IncidentRegistry
	_memories = context.get_system(ActorMemoryRegistry) as ActorMemoryRegistry
	traffic = context.get_system(AirTraffic) as AirTraffic
	metro = context.get_system(HoverMetroSystem) as HoverMetroSystem
	for node in get_tree().get_nodes_in_group(&"lockable"):
		if node is NPCBase and not _bodies.has(node):
			_placed.append(node)
	hush = Hush.new(self, context.get_system(Pattern) as Pattern)
	uproar = Uproar.new(self, context)
	_wayside = Wayside.new(self)
	_venues.append(_wayside)
	_ground = GroundHeight.new(get_tree())
	_open_ways(context.get_system(WaySystem) as WaySystem)
	_open_metro()
	_open_tubes(context.get_system(TubeSystem) as TubeSystem)
	_open_yards(context.get_system(LowerDoggerland) as LowerDoggerland)
	inspection = Inspection.new(self)
	_venues.append(inspection)
	_venues.append(Watch.new(self, context))
	_venues.append(Ushers.new(self, context))
	print("[CrowdSystem] Ready: %d venues" % _venues.size())


func _physics_process(delta: float) -> void:
	_now += delta
	var tick := Engine.get_physics_frames()
	if _bodies.size() < BODIES:
		_make_body()
	## By number and not one after the other: whoever is looked after may add to the list or leave it.
	var i := posmod(-tick, VENUE_TICKS)
	while i < _venues.size():
		_venues[i].look_after(_now)
		i += VENUE_TICKS
	for citizen: Citizen in _embodied.duplicate():
		citizen.tick(_now)
	i = tick % PEOPLE_TICKS
	while i < _people.size():
		var citizen := _people[i]
		if citizen.body == null and _now >= citizen.idle_until:
			citizen.tick(_now)
		i += PEOPLE_TICKS
	if tick % LEND_TICKS == 0:
		_lend_bodies()
	if tick % MANNERS_TICKS == 1:
		_mind_each_other(MANNERS_TICKS * delta)
		_make_way_for_the_player(MANNERS_TICKS * delta)
	if tick % Hush.EVERY_TICKS == 4:
		hush.step(_now)
	if tick % Uproar.EVERY_TICKS == 8:
		uproar.step(_now)
	if tick % VENUE_TICKS == 3:
		_look_who_rides()
	if tick % VENUE_TICKS == 9:
		_let_the_placed_sleep()


func _process(_delta: float) -> void:
	FigureRow.set_now(_now - (1.0 - Engine.get_physics_interpolation_fraction())
			/ Engine.physics_ticks_per_second)


# -- Where people are -----------------------------------------------------

func _open_ways(ways: WaySystem) -> void:
	for way in WayMap.WAYS:
		if way.kind != WayLine.Kind.WALK:
			var promenade := Promenade.new(self, way)
			_promenades.append(promenade)
			_venues.append(promenade)
	if ResourceLoader.exists(HorseshoePlan.PATH):
		open_shops(HorseshoeBuilder.new(load(HorseshoePlan.PATH) as HorseshoePlan).get_fronts())
	for airway in WayMap.AIRWAYS:
		for dock in ways.get_docks(airway):
			_venues.append(StopCrowd.new(self, dock, get_promenade(dock.global_position)))
	for hall in ways.get_halls():
		_venues.append(HallCrowd.new(self, hall))
	for stall in ways.get_stalls():
		_stalls.append(StallCrowd.new(self, stall, get_promenade(stall.global_position)))
		_venues.append(_stalls[-1])
	## Where one way ends beside another, people go on along that.
	for promenade in _promenades:
		if promenade.way.is_ring:
			continue
		for end: float in [0.0, promenade.way.get_length()]:
			var at := promenade.way.get_point(end)
			var other := get_promenade(at, promenade)
			if other != null and other.get_distance(at) < BETWEEN_WAYS:
				_join(promenade, other, at)
				_join(other, promenade, at)
	doors = DoorsCrowd.new(self)
	_venues.append(doors)


## Shop fronts along a deck, their feet, +Z out of the wall.
func open_shops(shops: Array[Transform3D]) -> void:
	_venues.append(ShopCrowd.new(self, shops))


## Shop fronts with a green sign. Every so many of them is a pay box.
func open_works(fronts: Array[Transform3D], counters: ShopCounters) -> void:
	for i in range(0, fronts.size(), ShiftCrowd.PAYS_ONE_IN):
		counters.add_pay_box(fronts[i])
	_venues.append(ShiftCrowd.new(self, fronts, counters))


func _join(from: Promenade, to: Promenade, at: Vector3) -> void:
	from.add_branch(at, 0.35, func(citizen: Citizen) -> bool:
			if not to.is_open():
				return false
			var along := to.way.find(at)
			var there := to.way.get_point(along)
			var points := find_way(at, there, BETWEEN_WAYS * 3.0)
			if not points.is_empty():
				send_along(citizen, points)
			elif absf(there.y - at.y) < LEVEL_WITH:
				citizen.go(there)
			else:
				return false
			to.welcome(citizen)
			citizen.along = along
			citizen.then(func(who: Citizen) -> void: to.take_over(who))
			return true)


func _open_metro() -> void:
	var stations := metro.get_stations()
	for station in stations:
		var platform := PlatformCrowd.new(self, station)
		_platforms.append(platform)
		_venues.append(platform)
	for platform in _platforms:
		var lift := stations[platform.station]
		if lift != null:
			var by_lift := LiftCrowd.new(self, lift, platform)
			for other in _platforms:
				if other != platform and other.station.global_position.distance_to(lift.global_position) < MetroStation.HALF_LENGTH:
					by_lift.lower = other
			if by_lift.lower == null:
				var beside := get_promenade(lift.global_position)
				if beside != null and beside.get_distance(lift.global_position) < BESIDE_THE_LIFT:
					by_lift.pavement = beside
				by_lift.set_gates(metro.get_sky_gates(lift))
			platform.way_out = by_lift
		elif platform.station.stairs_foot != Vector3.INF:
			var foot := platform.station.global_transform * platform.station.stairs_foot
			for way in WayMap.WAYS:
				if way.kind == WayLine.Kind.WALK and WayMap.get_room_beside(way, foot) < 6.0:
					platform.way_out = StairsCrowd.new(self, platform, way, get_promenade(way.get_point(INF)))
		if platform.way_out != null:
			_venues.append(platform.way_out)


func _open_tubes(tubes: TubeSystem) -> void:
	for stop in tubes.bells.size():
		_venues.append(TubeCrowd.new(self, tubes, stop))
	tubes.fliers.serve(self)


func _open_yards(lower: LowerDoggerland) -> void:
	for i in WayMap.quarters.size():
		_venues.append(YardCrowd.new(self, WayMap.quarters[i], lower.benches[i]))


## Everything one can ride in near the player has people in it.
func _look_who_rides() -> void:
	var here: Dictionary[Carriage, bool] = {}
	for bus in traffic.get_open_buses():
		here[bus.body as Carriage] = true
	for train in metro.get_open_trains():
		for car in train.cars:
			if not is_far(car.global_position, RIDE_RANGE):
				here[car as Carriage] = true
	for room: Carriage in _rides.keys():
		if not here.has(room) and (is_far(room.global_position, RIDE_RANGE + 40.0) or not room.visible):
			remove_venue(_rides[room])
			_rides.erase(room)
	for room: Carriage in here:
		if not _rides.has(room):
			var ride := Ride.new(self, room)
			_rides[room] = ride
			_venues.append(ride)
			var is_high := room.global_position.y > WorldSystems.STRATUM_DOGGERLAND_TOP
			ride.fill(get_share(RHYTHM.travellers) * random.randf_range(0.45, 0.8),
					PlatformCrowd.MIX_HIGH if is_high else PlatformCrowd.MIX)
			return


## The nearest way with people on it.
func get_promenade(at: Vector3, but: Promenade = null) -> Promenade:
	var best: Promenade = null
	var nearest := INF
	for promenade in _promenades:
		if promenade == but:
			continue
		var away := promenade.get_distance(at)
		if away < nearest:
			nearest = away
			best = promenade
	return best


# -- For the venues -------------------------------------------------------

## The same place, on the ground there.
func put_on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _ground.at(Vector2(at.x, at.z)), at.z)


## On the deck if it lies near one, on the floor of a quarter if one is there, or else on
## the ground.
func put_on_floor(at: Vector3) -> Vector3:
	if WorldSystems.find_deck_level(at.y) >= 0:
		return at
	var height := WayMap.get_floor(at)
	return put_on_ground(at) if is_nan(height) else Vector3(at.x, height, at.z)


## On foot from one place to another, round whatever stands between, or nothing when
## there is no way or it is too long. Only near the player: elsewhere is no navmesh.
func find_way(from: Vector3, to: Vector3, longest: float) -> PackedVector3Array:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return PackedVector3Array()
	var points := NavigationServer3D.map_get_path(map, from, to, true)
	var long := 0.0
	for i in range(1, points.size()):
		long += points[i].distance_to(points[i - 1])
	if points.is_empty() or long > longest or points[-1].distance_to(to) > 3.0 or points[0].distance_to(from) > 3.0:
		return PackedVector3Array()
	points[-1] = to
	return points


## Along such a way, not all of them in one track.
func send_along(citizen: Citizen, points: PackedVector3Array) -> void:
	var before := points[0]
	for i in range(1, points.size()):
		var to := points[i]
		if i < points.size() - 1:
			to += Vector3(random.randf_range(-0.35, 0.35), 0.0, random.randf_range(-0.35, 0.35))
		var level := WorldSystems.find_deck_level(to.y)
		if level >= 0:
			to.y = WorldSystems.get_deck_height(to.y)
			citizen.go(to)
		else:
			var steps := maxi(ceili(before.distance_to(to) / STEP_ON_GROUND), 1)
			for k in steps:
				citizen.go(put_on_floor(before.lerp(to, float(k + 1) / steps)))
		before = to


## No body for them from now on: they go where none can.
func keep_out_of_reach(citizen: Citizen) -> void:
	citizen.is_out_of_reach = true
	if citizen.body != null:
		_take_back(citizen)


## Gone once whoever called this is done with them.
func dismiss_later(citizen: Citizen) -> void:
	(func() -> void:
		if citizen.venue != null:
			dismiss(citizen)).call_deferred()


func get_platform(station: MetroStation) -> PlatformCrowd:
	for platform in _platforms:
		if platform.station == station:
			return platform
	return null


func get_ride(room: Carriage) -> Ride:
	return _rides.get(room)


## Somebody on their feet where they did not mean to be: back to the nearest place
## where people are.
func take_in_stray(citizen: Citizen, now: float) -> void:
	var at := citizen.get_position(now)
	if citizen.frame != null:
		citizen.enter(null)
	for platform in _platforms:
		if platform.has_point(at):
			platform.go_and_wait(citizen, 1 if random.randf() < 0.5 else -1)
			return
	var promenade := get_promenade(at)
	if promenade != null and promenade.is_open() and promenade.get_distance(at) < 25.0:
		promenade.take_over(citizen)
	else:
		_wayside.welcome(citizen)


## The clock everybody goes by, seconds.
## Talk. Those who stand about and sit talk, those who walk hardly do. All of them are
## counted a few at a time, so it takes a second to hear that a crowd has gone.
func tell(heard: Heard) -> void:
	## On board of something the talk rides along.
	var room := Carriage.carrying(player)
	if room != _talk_room:
		_talk_room = room
		_talk_loudness = 0.0
		_next_talker = 0
		_forget_talk()
	var ride := room.global_transform if room != null else Transform3D.IDENTITY
	var into := ride.affine_inverse()
	for i in mini(TALKERS_AT_ONCE, _people.size()):
		_next_talker = (_next_talker + 1) % _people.size()
		var citizen := _people[_next_talker]
		var at := citizen.get_position(_now)
		var away := at.distance_to(heard.ear)
		if away < TALK_RANGE:
			var share := (0.25 if citizen.is_walking() else 1.0) / (3.0 + away)
			_talk += into * at * share
			_talk_share += share
			_talkers += 0.25 if citizen.is_walking() else 1.0
		if _next_talker == 0:
			_talk_at = _talk / maxf(_talk_share, 0.001)
			_talk_loudness = sqrt(clampf(_talkers / 14.0, 0.0, 1.0))
			_forget_talk()
	## Where he comes whom they know, it takes a second or two until nobody talks (Hush).
	_talk_left = move_toward(_talk_left, 0.0 if uproar.is_over(player.global_position) else hush.get_talk(), 0.12)
	if _talk_loudness * _talk_left > 0.2:
		heard.hum(0, &"murmur", ride * _talk_at + Vector3.UP * 1.5,
				heard.ear_velocity if room != null else Vector3.ZERO, _talk_loudness * _talk_left)


func _forget_talk() -> void:
	_talk = Vector3.ZERO
	_talk_share = 0.0
	_talkers = 0.0


## Everybody there is a body for at the moment: lent to the crowd, and put here by hand.
func get_bodies_out() -> Array[NPCBase]:
	var out: Array[NPCBase] = []
	for body in _bodies:
		if _get_owner(body) != null:
			out.append(body)
	for body in _placed:
		if is_instance_valid(body):
			out.append(body)
	return out


## Put here by hand, and still there.
func get_placed() -> Array[NPCBase]:
	return _placed.filter(func(body: NPCBase) -> bool: return is_instance_valid(body))


## Nobody comes there at the moment: because of him (Hush), or of what has happened (Uproar).
func is_shunned(at: Vector3) -> bool:
	return hush.is_over(at) or uproar.is_over(at)


## 1 or -1 for whoever steps onto a way: the one that leads away from what they shun, or whichever.
func pick_way(way: WayLine, along: float) -> int:
	var at := way.get_point(along)
	var outbreak := uproar.find(at, Uproar.RUN_AS_FAR + 10.0)
	if outbreak == null and not hush.is_over(at):
		return 1 if random.randf() < 0.5 else -1
	var ahead := along - way.find(outbreak.at if outbreak != null else player.global_position)
	if way.is_ring:
		ahead = fposmod(ahead + way.get_length() * 0.5, way.get_length()) - way.get_length() * 0.5
	return 1 if ahead >= 0.0 else -1


func get_embodied() -> Array[Citizen]:
	return _embodied


func get_stalls() -> Array[StallCrowd]:
	return _stalls


## A word over somebody's head, and its sound if there is one.
func say(word: StringName, who: Node3D) -> void:
	var words := get_tree().get_first_node_in_group(ComicEffectSystem.GROUP_COMIC_EFFECT_SYSTEM) as ComicEffectSystem
	words.try_spawn(word, who.global_position, who)


func get_now() -> float:
	return _now


func get_hour() -> float:
	return _clock.get_hour_of_day()


## 0 to 1 of what fits, now. `curve` is one of CityRhythm.
func get_share(curve: Curve) -> float:
	return curve.sample(_clock.get_hour_of_day())


func add_venue(venue: CrowdVenue) -> void:
	_venues.append(venue)


func remove_venue(venue: CrowdVenue) -> void:
	venue.dismiss_all()
	_venues.erase(venue)


## Somebody of a kind, not whoever comes along.
func make_somebody(kind: NPCArchetypeData, nature: ActorBase.Nature = ActorBase.Nature.HUMAN, who: int = -1) -> Citizen:
	var citizen := Citizen.new(kind, who if who >= 0 else random.randi(), nature)
	_people.append(citizen)
	return citizen


## Somebody who has been elsewhere so far, in a tube.
func take_in(citizen: Citizen) -> void:
	_people.append(citizen)


## Somebody new, or an old acquaintance.
func make_citizen(mix: CrowdMix) -> Citizen:
	var citizen: Citizen = null
	## Where that was they come along the way, see find_who_comes_by_again().
	if not _known.is_empty() and _now - _known[0].last_seen > SOME_TIME and is_far(_known[0].last_at, WHERE_IT_WAS) and random.randf() < ACQUAINTANCE:
		citizen = _known.pop_front()
		if not _is_named(citizen.actor_id) or not mix.who.has(citizen.archetype):
			citizen = null
	if citizen == null:
		citizen = Citizen.new(mix.pick(random), random.randi())
	_people.append(citizen)
	return citizen


## Somebody who has seen him at it goes the same way again the next day, or null. It is the way past where that was.
func find_who_comes_by_again(along: Promenade) -> Citizen:
	if _now < _next_known or _known.is_empty() or along.get_distance(player.global_position) > BESIDE_THE_WAY:
		return null
	for citizen in _known:
		if _clock.total_game_hours - citizen.last_hour < THE_DAY_AFTER or is_far(citizen.last_at, WHERE_IT_WAS) \
				or along.get_distance(citizen.last_at) > BESIDE_THE_WAY or not _is_named(citizen.actor_id):
			continue
		if random.randf() > COMES_BY_AGAIN:
			return null
		_next_known = _now + ONE_IN
		_known.erase(citizen)
		_people.append(citizen)
		citizen.goes_by = true
		return citizen
	return null


func dismiss(citizen: Citizen) -> void:
	var was_at := citizen.get_position(_now)
	if citizen.body != null:
		_take_back(citizen)
	citizen.vanish()
	citizen.venue.people.erase(citizen)
	citizen.venue = null
	_people.erase(citizen)
	if citizen.actor_id != &"" and citizen.health > 0.0 and _is_named(citizen.actor_id):
		citizen.last_seen = _now
		## Whoever only passed at the far end has not met him, and may still come by.
		if citizen.last_hour <= 0.0 or not is_far(was_at, HAS_MET):
			citizen.last_at = was_at
			citizen.last_hour = _clock.total_game_hours
		_known.append(citizen)
		if _known.size() > MOST_KNOWN:
			_known.pop_front()


## What draws people who are in there. A carriage has its own, they move with it.
func get_figures(frame: Node3D, are_far: bool) -> Figures:
	if frame is Carriage:
		var figures := frame.get_node_or_null(^"Figures") as Figures
		if figures != null:
			return figures
	return _far_figures if are_far else _figures


func is_far(point: Vector3, distance: float) -> bool:
	return player.global_position.distance_squared_to(point) > distance * distance


## Whether somebody who appears or vanishes there would be noticed.
func is_seen(point: Vector3) -> bool:
	if is_far(point, OUT_OF_SIGHT):
		return false
	var camera := get_viewport().get_camera_3d()
	return camera == null or camera.is_position_in_frustum(point + Vector3.UP)


# -- Bodies ---------------------------------------------------------------

func _make_body() -> void:
	var body: NPCBase = NPC.instantiate()
	body.name = "Passerby%d" % _bodies.size()
	body.identity_source = _allocate_id
	add_child(body)
	body.set_inspection(false)
	body.get_node(^"ActorInfoLabel").add_to_group(&"inspection_readout")
	## Among themselves they do not get stuck, two in one door would. Who walks where
	## is arranged; the player, cars and everybody else are solid to them.
	for other in _bodies:
		body.add_collision_exception_with(other)
	_bodies.append(body)
	_put_away(body)


func _put_away(body: NPCBase) -> void:
	body.set_asleep(true)
	body.global_position = POOL + Vector3.RIGHT * 3.0 * _spare.size()
	for group: StringName in [&"lockable", Carriage.PASSENGERS, ActorBase.GROUP_PERCEIVED_ACTOR]:
		body.remove_from_group(group)
	_spare.append(body)


func _get_out(body: NPCBase) -> void:
	body.set_asleep(false)
	for group: StringName in [&"lockable", Carriage.PASSENGERS, ActorBase.GROUP_PERCEIVED_ACTOR]:
		body.add_to_group(group)


func _take_back(citizen: Citizen) -> void:
	_embodied.erase(citizen)
	_put_away(citizen.give_body_back(_now))


## The nearest get one. Whoever has one keeps it until it is wanted more elsewhere.
func _lend_bodies() -> void:
	var here := player.global_position
	var wanting: Array[Array] = []
	var having: Array[Array] = []
	for citizen: Citizen in _people.duplicate():
		var distance := citizen.get_position(_now).distance_to(here)
		citizen.set_far(distance > Figures.FAR)
		## Whoever is after the player goes first.
		if citizen.venue == inspection:
			distance *= 0.3
		if citizen.body == null:
			if distance < LEND_RANGE and not citizen.is_out_of_reach:
				wanting.append([distance, citizen])
			continue
		var is_busy := citizen.body.is_knocked_down() or (citizen._controller as IdleNPCController).is_reacting()
		if distance > (KEEP_RANGE if is_busy else RETURN_RANGE):
			if is_busy:
				dismiss(citizen)
			else:
				_take_back(citizen)
		elif not is_busy:
			having.append([distance, citizen])
	if wanting.is_empty():
		return
	var by_distance := func(a: Array, b: Array) -> bool: return a[0] < b[0]
	wanting.sort_custom(by_distance)
	having.sort_custom(by_distance)
	for i in mini(wanting.size(), LENT_AT_ONCE):
		if _spare.is_empty():
			## Somebody clearly farther off can do without.
			if having.is_empty() or having[-1][0] < wanting[i][0] + 4.0:
				return
			_take_back(having.pop_back()[1])
		var body: NPCBase = _spare.pop_back()
		_get_out(body)
		(wanting[i][1] as Citizen).take_body(body, _now)
		_embodied.append(wanting[i][1])


## Whoever was placed by hand does nothing while the player is far away, unless they
## are on their way to something that happened.
func _let_the_placed_sleep() -> void:
	for body in _placed:
		var is_wanted: bool = not is_far(body.global_position, WAKE_RANGE if body.is_asleep() else SLEEP_RANGE) \
				or (body.get_node(^"IdleNPCController") as IdleNPCController).is_reacting()
		if is_wanted == body.is_asleep():
			body.set_asleep(not is_wanted)
		if is_wanted:
			body.set_stride(3 if is_far(body.global_position, STRIDES.y) else 2 if is_far(body.global_position, STRIDES.x) else 1)


## People with a body keep behind whoever walks in front of them, pass on the right
## and go round whoever stands about. In a crush manners end and they squeeze past.
func _mind_each_other(seconds: float) -> void:
	var about: Array[Citizen] = _embodied.duplicate()
	for citizen in about:
		citizen.haste = hush.get_haste(citizen)
		citizen.sidestep = Vector3.ZERO
		var way := citizen.get_way()
		if way == Vector3.ZERO:
			continue
		var here := citizen.body.global_position
		for other in about:
			if other == citizen:
				continue
			var to := other.body.global_position - here
			if absf(to.y) > 1.0:
				continue
			to.y = 0.0
			var distance := to.length()
			if distance > ELBOW_ROOM or distance > 0.02 and to.dot(way) < distance * 0.35:
				continue
			var theirs := other.get_way()
			if theirs.dot(way) > 0.3:
				## Of two on one spot the one who came later waits.
				if distance > 0.2 or citizen.get_instance_id() > other.get_instance_id():
					citizen.haste = minf(citizen.haste, clampf(
							(distance - TOO_CLOSE) / (ELBOW_ROOM - TOO_CLOSE), 0.0, 1.0))
			else:
				var right := way.cross(Vector3.UP)
				var side := 1.0 if theirs != Vector3.ZERO or to.dot(right) <= 0.0 else -1.0
				citizen.sidestep = right * side * 0.7 * (1.0 - distance / ELBOW_ROOM + 0.3)
		_go_round_the_player(citizen, way, seconds)
		var waited: float = _waited.get(citizen, 0.0)
		waited = waited + seconds if citizen.haste < 0.3 else maxf(waited - seconds, 0.0)
		_waited[citizen] = waited
		if waited > MANNERS_LAST:
			citizen.haste = 1.0
		citizen.excuse(seconds * (1.0 - citizen.haste))
	for citizen: Citizen in _waited.keys():
		if citizen.body == null:
			_waited.erase(citizen)


## He stands there and does not move: they walk round him and not into him. Where he fills the only way
## through, they squeeze past after a while.
func _go_round_the_player(citizen: Citizen, way: Vector3, seconds: float) -> void:
	var to := player.global_position - citizen.body.global_position
	if absf(to.y) > 1.0:
		return
	to.y = 0.0
	var distance := to.length()
	if distance > ROUND_HIM or to.dot(way) < distance * 0.2:
		return
	var right := way.cross(Vector3.UP)
	var side := -1.0 if to.dot(right) > 0.0 else 1.0
	citizen.sidestep = right * side * (1.5 if distance < ELBOW_ROOM else 0.8)
	if distance < PUSH_RANGE and Vector2(citizen.body.velocity.x, citizen.body.velocity.z).length() < 0.25:
		_press(citizen.body, seconds)


## Nobody of the crowd stands in the player's way for long: they step aside, and are
## taken along where there is no aside. Whoever still cannot get out of the way, in
## the aisle of a bus, is squeezed past.
func _make_way_for_the_player(seconds: float) -> void:
	var wish: Vector3 = player.get_wanted_direction()
	var here := player.global_position
	for body in _bodies:
		if body.is_asleep():
			continue
		var to := body.global_position - here
		var is_near := absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < PUSH_RANGE
		to.y = 0.0
		var citizen := _get_owner(body)
		if citizen == null or citizen.is_seated():
			continue
		if is_near and wish != Vector3.ZERO and to.dot(wish) > to.length() * 0.25:
			var right := wish.cross(Vector3.UP)
			var side := signf(to.dot(right)) if absf(to.dot(right)) > 0.05 else 1.0
			citizen.shove = (right * side + wish * 0.6).normalized() * PUSH_SPEED
			_press(body, seconds)
		else:
			citizen.shove = Vector3.ZERO
			if _pressed.has(body) and to.length() > PUSH_RANGE:
				_pressed.erase(body)
				player.remove_collision_exception_with(body)
				body.remove_collision_exception_with(player)


func _press(body: NPCBase, seconds: float) -> void:
	_pressed[body] = _pressed.get(body, 0.0) + seconds
	if _pressed[body] > PUSH_PATIENCE:
		player.add_collision_exception_with(body)
		body.add_collision_exception_with(player)


func _get_owner(body: NPCBase) -> Citizen:
	return (body.get_node(^"IdleNPCController") as IdleNPCController).errand as Citizen


# -- Who is somebody ------------------------------------------------------

func _allocate_id() -> StringName:
	_next_id += 1
	return StringName("citizen_%d" % (_next_id - 1))


func _is_named(id: StringName) -> bool:
	return _memories.remembers(id, player.get_actor_id())


func get_save_key() -> StringName:
	return &"crowd"


## The counter, for an id is never given to a second person, not even after loading. And whoever remembers him: those gone
## from sight, and those who are about.
func get_save_data() -> Dictionary:
	var known: Array[Dictionary] = []
	for citizen in _known:
		if _is_named(citizen.actor_id):
			known.append(_write_down(citizen, citizen.last_at, citizen.last_hour))
	for citizen in _people:
		var id := citizen.body.get_actor_id() if citizen.body != null else citizen.actor_id
		var health := citizen.body.get_health() if citizen.body != null else citizen.health
		if id != &"" and health > 0.0 and citizen.frame == null and _is_named(id):
			known.append(_write_down(citizen, citizen.get_position(_now), _clock.total_game_hours, id))
	return {"next_id": _next_id, "known": known.slice(maxi(known.size() - MOST_KNOWN, 0))}


func _write_down(citizen: Citizen, at: Vector3, hour: float, id: StringName = citizen.actor_id) -> Dictionary:
	return {"id": String(id), "role": citizen.archetype.resource_path, "who": citizen.who, "nature": int(citizen.nature),
			"at": [at.x, at.y, at.z], "hour": hour, "clothes": citizen.get_clothes_to_save()}


func load_save_data(data: Dictionary) -> void:
	_next_id = maxi(_next_id, int(data.get("next_id", 1)))
	## Whoever was at something that has not happened now.
	uproar.forget()
	_known.clear()
	for entry: Dictionary in data.get("known", []) as Array:
		## They are about already.
		if _people.any(func(other: Citizen) -> bool: return other.actor_id == StringName(str(entry["id"]))):
			continue
		var role := load(str(entry["role"])) as NPCArchetypeData if ResourceLoader.exists(str(entry["role"])) else null
		if role == null:
			continue
		var citizen := Citizen.new(role, int(entry["who"]), int(entry["nature"]) as ActorBase.Nature)
		citizen.actor_id = StringName(str(entry["id"]))
		var at: Array = entry["at"]
		citizen.last_at = Vector3(at[0], at[1], at[2])
		citizen.last_hour = float(entry["hour"])
		citizen.last_seen = -INF
		citizen.left_with = PersonClothes.from_save_data(entry.get("clothes", {}))
		_known.append(citizen)
	for citizen: Citizen in _embodied.duplicate():
		if citizen.venue != null and (citizen.body.is_knocked_down() or (citizen.body.get_node(^"IdleNPCController") as IdleNPCController).is_reacting()):
			dismiss(citizen)

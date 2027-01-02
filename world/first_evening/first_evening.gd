# =============================================================================
# first_evening.gd — FirstEvening, a WORLD_SYSTEM_SCRIPTS entry (world.gd): what he sees at the first stall he comes to.
#
# Once in a game (Robbery). Nobody explains anything to him. In half a minute he has seen who has money here and what it
# is, that it can be taken, that everybody runs and for how long, and whom the police do not care about. And whoever
# runs with it runs to a door he can go through as well (docs/architecture/first_evening.md).
# =============================================================================
extends Node
class_name FirstEvening

const EVERY_TICKS: int = 15
## Stalls so near to where he begins, metres, and no more than that many.
const NEAR_THE_START: float = 135.0
const STALLS: int = 3
## Nobody sees the two being put there.
const UNSEEN: float = 30.0
## The den in the alley behind the Bimini Line, and how one gets to it from the street: there is no navmesh, it is too narrow.
const DEN: Vector3 = Vector3(324.9, 110.0, -191.2)
const INTO_THE_ALLEY: PackedVector3Array = [
	Vector3(321.0, 110.0, -180.0), Vector3(321.5, 110.0, -184.5), Vector3(320.3, 110.0, -186.6), Vector3(320.3, 110.0, -191.3), Vector3(324.9, 110.0, -191.9),
]
## Whoever ran in there is there for so many hours of the city.
const STAYS_IN: float = 5.0

var is_over: bool = false

var _crowd: CrowdSystem
var _clock: GameClockSystem
var _stalls: Array[StallCrowd] = []
var _scenes: Dictionary[StallCrowd, Robbery] = {}
## Of whoever ran into the den, and until when he is there.
var _loot: int = -1
var _is_in_until: float = -INF


func _ready() -> void:
	name = "FirstEvening"


func on_world_ready(context: WorldContext) -> void:
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	(context.get_system(Rooms) as Rooms).entered.connect(_on_entered)
	var start := WorldSystems.spawn_point
	_stalls.assign(_crowd.get_stalls().filter(func(at: StallCrowd) -> bool:
			return at.stall.feeds() and not at.stall.is_in_a_wall() and at.stall.global_position.distance_to(start) < NEAR_THE_START))
	_stalls.sort_custom(func(a: StallCrowd, b: StallCrowd) -> bool:
			return a.stall.global_position.distance_squared_to(start) < b.stall.global_position.distance_squared_to(start))
	_stalls = _stalls.slice(0, STALLS)


func _physics_process(_delta: float) -> void:
	if _crowd == null or Engine.get_physics_frames() % EVERY_TICKS != 5:
		return
	for at: StallCrowd in _scenes.keys():
		_follow(at, _scenes[at])
	if is_over:
		return
	for at in _stalls:
		if not _scenes.has(at) and at.is_serving() and _crowd.is_far(at.stall.global_position, UNSEEN):
			var scene := Robbery.new(_crowd, at, INTO_THE_ALLEY)
			_scenes[at] = scene
			_crowd.add_venue(scene)


func _follow(at: StallCrowd, scene: Robbery) -> void:
	## Not before somebody lies there: what has come to nothing may still happen at the next stall.
	if scene.phase == Robbery.Phase.RUNS_OFF and not is_over:
		is_over = true
		## At the other stalls they are people like any others.
		for other: StallCrowd in _scenes.keys():
			if other != at:
				_scenes[other].call_off()
	if scene.loot >= 0:
		_loot = scene.loot
		_is_in_until = _clock.total_game_hours + STAYS_IN
		scene.loot = -1
	if scene.phase == Robbery.Phase.OVER or not is_over and _crowd.is_far(at.stall.global_position, Promenade.WINDOW * 1.5):
		_scenes.erase(at)
		_crowd.remove_venue(scene)


## Whoever goes after him finds him in there, with what he has taken.
func _on_entered(door: RoomDoor, room: Room) -> void:
	if _loot <= 0 or _clock.total_game_hours > _is_in_until or door.place.origin.distance_to(DEN) > 1.0:
		return
	room.crowd_of_it.make_room_for(Robbery.THUG, _loot)
	_loot = -1


# -- Saving, see SaveSystem ---------------------------------------------------

func get_save_key() -> StringName:
	return &"first_evening"


func get_save_data() -> Dictionary:
	return {"is_over": is_over, "loot": _loot, "is_in_until": _is_in_until if _loot > 0 else 0.0}


func load_save_data(data: Dictionary) -> void:
	is_over = bool(data.get("is_over", true))
	_loot = int(data.get("loot", -1))
	_is_in_until = float(data.get("is_in_until", 0.0))
	for at: StallCrowd in _scenes.keys():
		_crowd.remove_venue(_scenes[at])
	_scenes.clear()


## A game from before there was one: he has long been about.
func load_missing_save_data() -> void:
	load_save_data({})

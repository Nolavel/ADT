# =============================================================================
# rooms.gd — Rooms: every door of the city opens.
#
# More than a thousand doors into houses and towers, and behind each of them a room, always the same one. There
# is never more than one of them: it is put up when he goes in and taken down when he goes out, so a city of
# rooms costs as much as one (docs/architecture/rooms.md).
#
# In here he is out of everybody's sight. Who was at his heels comes in after him. What is somebody's is locked,
# and whoever forces it and helps himself has stolen it. Where nobody locks anything he can lie down.
# =============================================================================
extends Node
class_name Rooms

signal entered(door: RoomDoor, room: Room)
signal left()

const GROUP: StringName = &"rooms"
## Somebody else has something behind that door (NewEyes), and there is no room of ours.
const NOT_OURS: StringName = &"door_of_its_own"
const SQUARE: float = 40.0
## Doors that take the key at a time, and from how near.
const SPOTS: int = 3
const NEAR: float = 9.0
const LOOK_TICKS: int = 12
const OPENS_IN: float = 0.35
## With a shoulder, seconds, by stratum: the higher the better the door.
const FORCED_IN: Array[float] = [1.8, 2.4, 3.4]
## Where under the door the room hangs, the first place that is empty: below there is rock, and nothing
## in it. Higher up the tower goes on down, so it hangs beside that, under the deck.
const DOWN: Array[float] = [30.0, 38.0, 46.0, 56.0, 70.0, 22.0]
const OUT: Array[float] = [0.0, 14.0, 24.0, 36.0, 52.0]
## What has been emptied or forced is so for so many hours of the city.
const STAYS_SO: float = 72.0
## A lock that was put there after the last one was broken takes so much longer.
const NEW_LOCK: float = 1.8
## At his heels, metres, and how long they take to come in after him.
const AT_HIS_HEELS: float = 9.0
const COME_IN_AFTER: Vector2 = Vector2(1.5, 4.0)
## He lies down for that long where nobody asks him for money.
const SLEEPS: float = 4.0
const COMES_HOME: float = 0.5
const FAR: float = 40.0


## The one he is in, or null.
static var current: Room = null

var _player: CharacterBody3D = null
var _crowd: CrowdSystem = null
var _clock: GameClockSystem = null
var _tips: Tips = null
var _yesterday: Yesterday = null
var _doors: Array[RoomDoor] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _spots: Array[HoldSpot] = []
var _at_spot: Array[RoomDoor] = []
## The door of `current`.
var _door: RoomDoor = null
var _hangs: Vector3
## Until which hour of the city: a door stands open that was forced, a drawer is empty.
var _forced: Dictionary[String, float] = {}
var _emptied: Dictionary[String, float] = {}
var _look: RoomLook = RoomLook.new()
var _is_busy: bool = false


func _init() -> void:
	current = null


func _ready() -> void:
	name = "Rooms"
	add_to_group(GROUP)
	add_to_group(Night.MINDS_IT)
	add_child(_look)


func _exit_tree() -> void:
	current = null


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_tips = context.get_system(Tips) as Tips
	_yesterday = context.get_system(Yesterday) as Yesterday
	var taken := get_tree().get_nodes_in_group(NOT_OURS).map(func(other: Node3D) -> Vector3: return other.global_position)
	for plates in WayMap.get_all_plates():
		for place in plates.doors:
			if taken.any(func(at: Vector3) -> bool: return at.distance_to(place.origin) < 2.5):
				continue
			var door := RoomDoor.new(place)
			var cell := _get_cell(place.origin)
			if not _cells.has(cell):
				_cells[cell] = PackedInt32Array()
			_cells[cell].append(_doors.size())
			_doors.append(door)
	for i in SPOTS:
		var spot := HoldSpot.new()
		spot.reach = 1.25
		spot.is_wanted = func() -> bool: return _at_spot[i] != null and not _is_busy and current == null
		spot.used.connect(func(_who: CharacterBody3D) -> void: _on_door(_at_spot[i]))
		spot.begun.connect(func(_who: CharacterBody3D) -> void: _on_hand_on_it(_at_spot[i]))
		_spots.append(spot)
		_at_spot.append(null)
		add_child(spot)
	print("[Rooms] %d doors, and a room behind each" % _doors.size())


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	if current != null:
		## Whatever took him out of here did not ask for the door.
		if not _is_busy and not current.has_point(_player.global_position, 2.0):
			_take_down()
		return
	if Engine.get_physics_frames() % LOOK_TICKS == 7:
		_look_for_doors()


static func is_inside() -> bool:
	return is_instance_valid(current)


## Where that is for everybody outside: at the door.
static func to_street(at: Vector3) -> Vector3:
	if not is_inside() or not current.has_point(at, 2.0):
		return at
	return current._door.place * Vector3(0.0, 0.0, 1.2)


# -- For whoever knows of a door (Tips) ---------------------------------------------

func get_doors() -> Array[RoomDoor]:
	return _doors


## The one he is behind, or null.
func get_door() -> RoomDoor:
	return _door


func find_door(key: String) -> RoomDoor:
	for door in _doors:
		if door.key == key:
			return door
	return null


## Those so near, the nearest first.
func find_doors(here: Vector3, within: float) -> Array[RoomDoor]:
	var near: Array[RoomDoor] = []
	var cell := _get_cell(here)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for i: int in _cells.get(cell + Vector2i(x, z), PackedInt32Array()):
				if _doors[i].place.origin.distance_squared_to(here) < within * within:
					near.append(_doors[i])
	near.sort_custom(func(a: RoomDoor, b: RoomDoor) -> bool:
			return a.place.origin.distance_squared_to(here) < b.place.origin.distance_squared_to(here))
	return near


## Whatever he took there before: there is something again.
func fill_up(door: RoomDoor) -> void:
	for i in RoomKit.get_plan(door.kind, door.look).drawers.size():
		_emptied.erase("%s/%d" % [door.key, i])


## Somebody has been there already.
func empty(door: RoomDoor) -> void:
	for i in RoomKit.get_plan(door.kind, door.look).drawers.size():
		_emptied["%s/%d" % [door.key, i]] = _clock.total_game_hours + STAYS_SO


# -- At the door -----------------------------------------------------------------

func _look_for_doors() -> void:
	var here := _player.global_position
	var near := find_doors(here, NEAR)
	for i in SPOTS:
		_at_spot[i] = near[i] if i < near.size() else null
		_spots[i].process_mode = Node.PROCESS_MODE_INHERIT if i < near.size() else Node.PROCESS_MODE_DISABLED
		if i < near.size():
			_spots[i].global_position = near[i].place * Vector3(0.0, 1.0, 0.45)
			var is_shut := _is_shut(near[i])
			var is_mended := is_shut and _yesterday.is_mended(near[i])
			_spots[i].hold_time = (FORCED_IN[near[i].stratum] * (NEW_LOCK if is_mended else 1.0)) if is_shut else OPENS_IN
			_spots[i].prompt_label = ("NEW LOCK: " if is_mended else "FORCE: " if is_shut else "") + near[i].get_title()


func _is_shut(door: RoomDoor) -> bool:
	return door.is_locked(_clock.get_hour_of_day()) and (not _is_still(_forced, door.key) or _yesterday.is_mended(door))


func _on_hand_on_it(door: RoomDoor) -> void:
	if door != null and _is_shut(door):
		SoundSystems.play_at(&"lock_turns", door.place.origin + Vector3.UP)


func _on_door(door: RoomDoor) -> void:
	if door == null or _is_busy or current != null:
		return
	var was_shut := _is_shut(door)
	var is_wary := _yesterday.is_mended(door)
	if was_shut:
		_yesterday.note(Trace.Kind.DOOR, door.place.origin, door.key)
		_forced[door.key] = _clock.total_game_hours + Yesterday.MENDED_AFTER
		SoundSystems.play_at(&"npc_hit", door.place.origin + Vector3.UP)
	_go_in(door, was_shut or door.is_locked(_clock.get_hour_of_day()), is_wary)


# -- In and out --------------------------------------------------------------------

## `is_wary`: somebody has broken in here before, and they have been waiting for it.
func _go_in(door: RoomDoor, is_trespass: bool, is_wary: bool = false) -> void:
	var hangs := _find_room_under(door)
	if hangs == Vector3.ZERO:
		push_warning("[Rooms] no room for a room at %s" % door.place.origin)
		SoundSystems.play_at(&"refused", door.place.origin + Vector3.UP)
		return
	_is_busy = true
	var after_him := _find_those_at_his_heels()
	_look.cut(_player, func() -> void:
		_put_up(door, hangs)
		current.is_trespass = is_trespass
		current.crowd_of_it.is_wary = is_wary
		current.crowd_of_it.fill(door.stratum, _clock.get_hour_of_day())
		_stand_him(current.get_entrance(), door.place.basis.get_euler().y + PI)
		_look.go_inside(current)
		entered.emit(door, current)
		if current.is_trespass:
			current.crowd_of_it.mind_him()
		for who in after_him:
			get_tree().create_timer(randf_range(COME_IN_AFTER.x, COME_IN_AFTER.y), false).timeout.connect(_let_in.bind(who, current))
		_is_busy = false)


func go_out(_by: CharacterBody3D) -> void:
	if _is_busy or current == null:
		return
	_is_busy = true
	_look.cut(_player, func() -> void:
		var out := _door.place * Vector3(0.0, 0.1, 1.0)
		var yaw := _door.place.basis.get_euler().y
		_take_down()
		_stand_him(out, yaw)
		_is_busy = false)


## With his eyes shut already: he comes to behind some door near there where nobody looks (Knockout).
func put_him_away(from: Vector3, nearer: float, farther: float) -> void:
	var best: RoomDoor = null
	var chosen := INF
	for door in _doors:
		if door.kind != RoomKit.Kind.STORES or door.stratum != WorldSystems.get_stratum_by_height(from.y):
			continue
		var away := door.place.origin.distance_to(from)
		## Any of those at a fair distance, or else the nearest there is.
		if away > farther * 3.0 and chosen < INF:
			continue
		var worth := randf() if away > nearer and away < farther else 1.0 + away
		if worth < chosen:
			chosen = worth
			best = door
	_take_down()
	_put_up(best, _find_room_under(best))
	_stand_him(current.global_transform * (current.plan.bed.origin + Vector3(1.05, 0.0, 0.2)), best.place.basis.get_euler().y + 0.4)
	_look.go_inside(current)


## `hangs`: where its sill is, seen from that of the door.
func _put_up(door: RoomDoor, hangs: Vector3) -> void:
	_door = door
	current = Room.new(self, door)
	_hangs = hangs
	current.transform = door.place.orthonormalized().translated_local(hangs)
	add_child(current)
	current.crowd_of_it = RoomCrowd.new(_crowd, current)
	_crowd.add_venue(current.crowd_of_it)


func _take_down() -> void:
	if current == null:
		return
	_crowd.remove_venue(current.crowd_of_it)
	if SoundSystems.cabin == current:
		SoundSystems.cabin = null
	current.queue_free()
	current = null
	_door = null
	_look.go_outside()
	left.emit()


func _stand_him(at: Vector3, yaw: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.teleport_to(at)
	_player.rotation.y = yaw
	get_tree().call_group(&"follow_camera", &"come_along", yaw + PI)


func _find_room_under(door: RoomDoor) -> Vector3:
	var size := RoomKit.SIZES[door.kind]
	var box := BoxShape3D.new()
	box.size = size + Vector3(1.0, 1.0, 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
	var space := _player.get_world_3d().direct_space_state
	for out in OUT:
		for down in DOWN:
			query.transform = door.place.orthonormalized().translated_local(Vector3(0.0, size.y * 0.5 - down, out - size.z * 0.5))
			if space.intersect_shape(query, 1).is_empty():
				return Vector3(0.0, -down, out)
	return Vector3.ZERO


# -- Who comes after him --------------------------------------------------------------

func _find_those_at_his_heels() -> Array[Citizen]:
	var found: Array[Citizen] = []
	for citizen in _crowd.get_embodied():
		if citizen.body.global_position.distance_to(_player.global_position) < AT_HIS_HEELS \
				and (citizen.body.get_node(^"IdleNPCController") as IdleNPCController).get_foe() == _player:
			found.append(citizen)
	return found


func _let_in(who: Citizen, room: Room) -> void:
	if current != room or who.body == null or who.body.is_knocked_down() or not _crowd.get_embodied().has(who):
		return
	SoundSystems.play_at(&"npc_hit", room.get_entrance() + Vector3.UP)
	room.crowd_of_it.follow_in(who)
	(who.body.get_node(^"IdleNPCController") as IdleNPCController).start_fight(_player)


# -- What one does in there --------------------------------------------------------------

func has_something(door: RoomDoor, drawer: int) -> bool:
	return not _is_still(_emptied, "%s/%d" % [door.key, drawer])


func look_inside(player: CharacterBody3D, door: RoomDoor, drawer: int, at: Transform3D) -> void:
	_emptied["%s/%d" % [door.key, drawer]] = _clock.total_game_hours + STAYS_SO
	player.play_pickup_gesture(at * Vector3(0.0, 0.8, -0.5))
	var found := _tips.take_out_of(door, drawer)
	var in_it := RoomLoot.open(door.kind, door.stratum)
	## Who has just been beaten and robbed finds something to eat.
	if Respite.of(get_tree()).is_on() and not in_it.any(func(it: ItemResource) -> bool: return it.food_restore_hours > 0.0):
		in_it.append(RoomLoot.KELP)
	for item in in_it:
		found += int(player.store_item(item))
	player.finish_search(at.origin, found, door.belongs_to_somebody())


## Nobody takes money for it, and nobody keeps watch.
func lie_down(player: CharacterBody3D) -> void:
	if Night.is_possible() and not Night.is_kept_awake(player):
		Night.begin(player, Night.Place.BY_THE_HOUR, &"behind_a_door", SLEEPS)


## Whoever he has left lying there gets up while he sleeps, goes, and tells.
func begin_night() -> void:
	if current != null:
		current.crowd_of_it.get_away_overnight()


func end_night() -> void:
	if current != null and not _tips.is_about(_door) and _door.kind in [RoomKit.Kind.FLAT, RoomKit.Kind.RESIDENCE] and current.crowd_of_it.people.is_empty() \
			and randf() < COMES_HOME:
		current.crowd_of_it.come_home(RoomCrowd.RESIDENT if _door.stratum == WorldSystems.Stratum.GLARE else RoomCrowd.COMMUTER)


func _is_still(what: Dictionary[String, float], key: String) -> bool:
	return what.get(key, -INF) > _clock.total_game_hours


func _get_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))


# -- Saving, see SaveSystem ------------------------------------------------------------

func get_save_key() -> StringName:
	return &"rooms"


func get_save_data() -> Dictionary:
	for what: Dictionary[String, float] in [_forced, _emptied]:
		for key: String in what.keys():
			if not _is_still(what, key):
				what.erase(key)
	return {
		"forced": _forced.duplicate(), "emptied": _emptied.duplicate(),
		"inside": _door.key if current != null else "",
		"hangs": [_hangs.x, _hangs.y, _hangs.z],
		"is_trespass": current != null and current.is_trespass,
		"people": current.crowd_of_it.get_save_data() if current != null else [],
	}


## He had lain down behind a door: it has to be there before he is.
func load_save_data(data: Dictionary) -> void:
	_forced.clear()
	_emptied.clear()
	for key: String in data.get("forced", {}):
		_forced[key] = float(data["forced"][key])
	for key: String in data.get("emptied", {}):
		_emptied[key] = float(data["emptied"][key])
	_take_down()
	var inside := str(data.get("inside", ""))
	for door in _doors:
		if not inside.is_empty() and door.key == inside:
			var hangs: Array = data["hangs"]
			_put_up(door, Vector3(hangs[0], hangs[1], hangs[2]))
			current.is_trespass = bool(data.get("is_trespass", false))
			current.crowd_of_it.load_save_data(data.get("people", []))
			_look.go_inside(current)
			if current.is_trespass:
				current.crowd_of_it.mind_him()
			return


func load_missing_save_data() -> void:
	load_save_data({})

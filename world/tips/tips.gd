# =============================================================================
# tips.gd — Tips, a WORLD_SYSTEM_SCRIPTS entry (world.gd): who tells him of a door, and what that costs
# (docs/architecture/tips.md).
#
# It is no job and nobody pays him. Somebody knows who has something and is too weak to take it; he is not. In the
# dens of Doggerland they want half of what he finds. The lenders of the Manifold name others who are late, and
# what he makes them pay comes off what he owes himself.
#
# There is one door at a time and no list: what he was told is on his own card, with a needle on it, for as long as
# he looks at it. Who is told something else forgets the first.
# =============================================================================
extends Node
class_name Tips

signal changed()

const GROUP: StringName = &"tips"
const LOOK_TICKS: int = 12
const CASE: ItemResource = preload("res://data/items/sealed_case.tres")
const COUPON: ItemResource = preload("res://data/items/coupon.tres")
const CALLS: StringName = &"npc_psst"
const NAMES_ANOTHER: StringName = &"npc_names_another"
const WHO: String = "WHO IS WORTH IT"

## Hours of the city a tip holds, his half may wait, and a den has nothing new.
const HOLDS: float = 14.0
const HALF_WAITS: float = 12.0
const NOTHING_NEW_FOR: float = 20.0
const LENDERS_ASK_AGAIN: float = 4.0
## In how many hours somebody comes home.
const HOME_IN: Vector2 = Vector2(0.8, 2.5)
## Coupons; and tokens, in the Manifold and the Glare.
const WORTH: Vector2i = Vector2i(8, 14)
const WORTH_TO_LENDERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(40, 70), Vector2i(90, 140)]
const CASE_IS_WORTH: int = 16
## Whoever brings back what was agreed hears of better doors: so much more each time, and not without end.
const TRUST_IS_WORTH: float = 0.15
const MOST_TRUST: int = 4
## What he gets of it for the lenders.
const HIS_PART: float = 0.5
## Who has nothing names somebody who has more.
const ANOTHER_HAS_MORE: float = 1.5
## How far away such a door is, metres, flat.
const AWAY: Vector2 = Vector2(60.0, 380.0)
const AWAY_ABOVE: Vector2 = Vector2(40.0, 650.0)
const IN_THE_GLARE: float = 0.35
const A_CASE: float = 0.25
## They call through the door to whoever goes past, seconds.
const CALLS_FROM: float = 7.0
const CALLS_AGAIN: float = 75.0

## What he has kept back so far, by den: {"door": RoomDoor, "share": int, "until": float}.
var halves: Array[Dictionary] = []
var tip: Tip = null

var _player: CharacterBody3D = null
var _clock: GameClockSystem = null
var _crowd: CrowdSystem = null
var _rooms: Rooms = null
var _records: IrisRecords = null
var _collectors: Collectors = null
var _scene: TipScene = null
var _teller: Citizen = null
var _spot := HoldSpot.new()
var _mark := DoorMark.new()
## How many he has seen through, and how many he has been told: the first is what it seems.
var _trust: int = 0
var _told: int = 0
## Until which hour a den has nothing to say, and the lenders.
var _silent: Dictionary[String, float] = {}
var _lenders_silent: float = 0.0
## He has kept what was not his: no den tells him anything until that is settled.
var _is_crossed: bool = false
var _calls_in: float = 8.0


func _ready() -> void:
	name = "Tips"
	add_to_group(GROUP)
	add_to_group(Night.MINDS_IT)
	add_child(_mark)
	_spot.reach = 1.5
	_spot.hold_time = 0.7
	_spot.is_wanted = _has_something_to_say
	_spot.used.connect(_on_asked)
	add_child(_spot)
	_spot.process_mode = Node.PROCESS_MODE_DISABLED


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_rooms = context.get_system(Rooms) as Rooms
	_records = context.get_system(IrisRecords) as IrisRecords
	_collectors = Collectors.new(self, _rooms, _crowd)
	_crowd.add_venue(_collectors)
	_rooms.entered.connect(_on_entered)
	_rooms.left.connect(_on_left)


func get_now() -> float:
	return _clock.total_game_hours


func _physics_process(delta: float) -> void:
	if _player == null or Engine.get_physics_frames() % LOOK_TICKS != 3:
		return
	var passed := delta * LOOK_TICKS
	if tip != null and get_now() > tip.until and _scene == null:
		_end()
	for half: Dictionary in halves.duplicate():
		if get_now() > half["until"]:
			_cross(half)
	if _scene != null:
		_scene.step(passed)
	elif not Rooms.is_inside():
		_call_him(passed)
	_collectors.step(passed)
	if _teller != null and _teller.body != null:
		_spot.global_position = _teller.body.global_position + Vector3.UP * 0.9


# -- What is on his card (StandingCard) -------------------------------------------

func get_lines() -> String:
	var lines := PackedStringArray()
	if tip != null:
		lines.append(tip.get_line(_player.global_position, get_now(), _clock.get_hour_of_day()))
	for half in halves:
		var den: RoomDoor = half["door"]
		lines.append("DEN  %s  ·  HIS HALF IS %d  ·  FOR %d H" % [Tip.say_where(den, _player.global_position), half["share"], maxi(ceili(half["until"] - get_now()), 1)])
	if _is_crossed:
		lines.append("THEY WANT THEIR HALF")
	return "\n".join(lines)


## Where the needle points: to the door, or else to whom he owes. INF for nowhere.
func get_goal() -> Vector3:
	if Rooms.is_inside():
		return Vector3.INF
	return tip.door.place.origin if tip != null else halves[0]["door"].place.origin if not halves.is_empty() else Vector3.INF


# -- In a den ---------------------------------------------------------------------

func _on_entered(door: RoomDoor, room: Room) -> void:
	_mark.put(null)
	if tip != null and door == tip.door:
		_play(TipScene.new(self, tip, room, _crowd))
		_scene.begin()
	else:
		_find_a_teller(door, room)


func _play(scene: TipScene) -> void:
	_scene = scene
	_scene.paid.connect(_on_paid)
	_scene.had_nothing.connect(_on_had_nothing)
	_scene.is_out.connect(_on_out_of_the_way)
	_scene.was_too_late.connect(_on_too_late)


## The last of those round the fire.
func _find_a_teller(door: RoomDoor, room: Room) -> void:
	if door.kind == RoomKit.Kind.DEN and not room.crowd_of_it.people.is_empty():
		_teller = room.crowd_of_it.people[-1]
		_spot.process_mode = Node.PROCESS_MODE_INHERIT
		if not _say_what().is_empty():
			get_tree().create_timer(0.9, false).timeout.connect(func() -> void:
				if _teller != null and _teller.body != null:
					_crowd.say(CALLS, _teller.body))


func _on_left() -> void:
	_scene = null
	_teller = null
	_spot.process_mode = Node.PROCESS_MODE_DISABLED
	_show_mark()


## What there is between him and the one in this den: the half, a case, or somebody worth it.
func _say_what() -> String:
	var den := _rooms.get_door()
	if den == null or _is_crossed:
		return ""
	var inventory := _player.get_node(^"InventoryComponent") as InventoryComponent
	var half := _find_half(den)
	if not half.is_empty():
		return "HIS HALF  %d" % mini(half["share"], inventory.get_count(COUPON.id)) if inventory.get_count(COUPON.id) > 0 else ""
	if inventory.get_count(CASE.id) > 0:
		return "THE CASE  +%d" % CASE_IS_WORTH
	if _silent.get(den.key, -INF) > get_now():
		return ""
	return WHO


func _has_something_to_say() -> bool:
	if _teller == null or _teller.body == null or _teller.body.is_knocked_down() \
			or (_teller.body.get_node(^"IdleNPCController") as IdleNPCController).is_reacting():
		return false
	var says := _say_what()
	var is_same := says == _spot.prompt_label
	_spot.prompt_label = says
	return is_same and not says.is_empty()


func _on_asked(_by: CharacterBody3D) -> void:
	var den := _rooms.get_door()
	var inventory := _player.get_node(^"InventoryComponent") as InventoryComponent
	var half := _find_half(den)
	_player.play_pickup_gesture(_spot.global_position)
	if not half.is_empty():
		while half["share"] > 0 and inventory.take(COUPON.id) != null:
			half["share"] -= 1
		if half["share"] <= 0:
			halves.erase(half)
			_trust = mini(_trust + 1, MOST_TRUST)
			_silent.erase(den.key)
		changed.emit()
	elif inventory.take(CASE.id) != null:
		for i in CASE_IS_WORTH:
			inventory.try_add(COUPON)
		_trust = mini(_trust + 1, MOST_TRUST)
		_silent.erase(den.key)
	else:
		_silent[den.key] = get_now() + NOTHING_NEW_FOR
		_tell(_make_in_a_den(den))


func _find_half(den: RoomDoor) -> Dictionary:
	for half in halves:
		if half["door"] == den:
			return half
	return {}


## From behind a door he goes past. So he learns that there is something to be had in there.
func _call_him(passed: float) -> void:
	_calls_in -= passed
	if _calls_in > 0.0 or tip != null or _is_crossed or _player.global_position.y > WorldSystems.STRATUM_DOGGERLAND_TOP:
		return
	_calls_in = 1.0
	for door in _rooms.find_doors(_player.global_position, CALLS_FROM):
		if door.kind == RoomKit.Kind.DEN and _silent.get(door.key, -INF) <= get_now():
			_calls_in = CALLS_AGAIN
			var words := get_tree().get_first_node_in_group(ComicEffectSystem.GROUP_COMIC_EFFECT_SYSTEM) as ComicEffectSystem
			words.try_spawn(CALLS, door.place * Vector3(0.0, 0.3, 0.3))
			SoundSystems.play_at(&"psst", door.place * Vector3(0.0, 1.5, 0.2))
			return


## Somebody has come for the half he kept.
func are_they_at_him() -> bool:
	return _collectors.is_at_him()


# -- At the lenders (LoanCounter) ---------------------------------------------------

func may_ask_lenders() -> bool:
	return get_now() >= _lenders_silent and not (tip != null and tip.is_from_lenders)


func ask_lenders(at: Vector3) -> void:
	_lenders_silent = get_now() + LENDERS_ASK_AGAIN
	_tell(_make_for_lenders(at))


# -- Making one ------------------------------------------------------------------------

func _make_in_a_den(den: RoomDoor) -> Tip:
	var it := Tip.new()
	it.teller = den
	var kinds: Array[Tip.Kind] = [Tip.Kind.OWES, Tip.Kind.OWES, Tip.Kind.SITS_ON, Tip.Kind.SITS_ON, Tip.Kind.COMES_HOME, Tip.Kind.IN_THE_WAY]
	it.kind = Tip.Kind.OWES if _told == 0 else kinds.pick_random()
	var behind: Array[RoomKit.Kind] = [RoomKit.Kind.FLAT]
	var stratum := WorldSystems.Stratum.DOGGERLAND
	match it.kind:
		Tip.Kind.IN_THE_WAY: behind = [RoomKit.Kind.DEN]
		Tip.Kind.SITS_ON:
			if _trust > 0 and randf() < A_CASE:
				behind = [RoomKit.Kind.OFFICE]
				stratum = WorldSystems.Stratum.MANIFOLD
			else:
				behind = [RoomKit.Kind.STORES, RoomKit.Kind.WORKSHOP]
	it.door = _pick_door(stratum, behind, den.place.origin, AWAY if stratum == WorldSystems.Stratum.DOGGERLAND else AWAY_ABOVE, den)
	it.worth = roundi(randi_range(WORTH.x, WORTH.y) * (1.0 + TRUST_IS_WORTH * _trust))
	return it


func _make_for_lenders(at: Vector3) -> Tip:
	var it := Tip.new()
	it.is_from_lenders = true
	it.kind = Tip.Kind.OWES if _told == 0 or randf() < 0.65 else Tip.Kind.COMES_HOME
	var stratum := WorldSystems.Stratum.GLARE if randf() < IN_THE_GLARE else WorldSystems.Stratum.MANIFOLD
	var behind: Array[RoomKit.Kind] = [RoomKit.Kind.RESIDENCE]
	if stratum == WorldSystems.Stratum.MANIFOLD:
		behind = [RoomKit.Kind.FLAT]
	var hour := _clock.get_hour_of_day()
	if stratum == WorldSystems.Stratum.MANIFOLD and it.kind == Tip.Kind.OWES and hour > RoomDoor.OPEN_HOURS.x and hour < RoomDoor.OPEN_HOURS.y - 3.0:
		behind.append(RoomKit.Kind.OFFICE)
	it.door = _pick_door(stratum, behind, at, AWAY_ABOVE, null)
	it.worth = randi_range(WORTH_TO_LENDERS[stratum].x, WORTH_TO_LENDERS[stratum].y)
	return it


func _tell(new: Tip) -> void:
	tip = new
	tip.until = get_now() + HOLDS
	tip.home_at = get_now() + randf_range(HOME_IN.x, HOME_IN.y)
	tip.drawer = randi() % maxi(RoomKit.get_plan(tip.door.kind, tip.door.look).drawers.size(), 1)
	_rooms.fill_up(tip.door)
	if _told > 0:
		tip.twist = _roll(tip.kind)
	_told += 1
	_show_mark()
	changed.emit()


func _roll(kind: Tip.Kind) -> Tip.Twist:
	var roll := randf()
	if kind == Tip.Kind.OWES:
		return Tip.Twist.COMPANY if roll < 0.25 else Tip.Twist.NOTHING if roll < 0.45 else Tip.Twist.TOO_LATE if roll < 0.6 else Tip.Twist.NONE
	return Tip.Twist.COMPANY if roll < 0.35 else Tip.Twist.NONE


## Any at a fair distance, or else the nearest there is.
func _pick_door(stratum: WorldSystems.Stratum, behind: Array[RoomKit.Kind], from: Vector3, away: Vector2, but: RoomDoor) -> RoomDoor:
	var best: RoomDoor = null
	var chosen := INF
	for door in _rooms.get_doors():
		if door.stratum != stratum or door == but or not behind.has(door.kind) or tip != null and door == tip.door:
			continue
		var far := Vector2(door.place.origin.x - from.x, door.place.origin.z - from.z).length()
		var worth := randf() if far > away.x and far < away.y else 1.0 + far
		if worth < chosen:
			chosen = worth
			best = door
	return best


# -- What came of it ----------------------------------------------------------------------

## SearchComponent, when he has been through a pocket: what there was beside the coupons.
func go_through(body: NPCBase, found: int) -> int:
	return _scene.go_through(body, found) if _scene != null else 0


func is_about(door: RoomDoor) -> bool:
	return tip != null and tip.door == door


## Rooms, when he looks into a drawer. How many things he has got out of it.
func take_out_of(door: RoomDoor, drawer: int) -> int:
	if not is_about(door) or tip.kind != Tip.Kind.SITS_ON or drawer != tip.drawer:
		return 0
	var inventory := _player.get_node(^"InventoryComponent") as InventoryComponent
	if door.kind == RoomKit.Kind.OFFICE:
		inventory.try_add(CASE)
		_end()
		return 1
	for i in tip.worth:
		inventory.try_add(COUPON)
	_on_paid(tip.worth)
	return tip.worth if tip != null else 1


func _on_paid(sum: int) -> void:
	if tip.is_from_lenders:
		_pay_the_lenders(sum)
	elif tip.teller != null and sum > 1:
		halves.append({"door": tip.teller, "share": ceili(sum * 0.5), "until": get_now() + HALF_WAITS})
	_end()


## They read that eye through his own. So his is read as well, there and then (EyeLog).
func _pay_the_lenders(sum: int) -> void:
	var who: StringName = _player.get_actor_id()
	_records.note_reading(who, Rooms.to_street(_player.global_position))
	SoundSystems.play_at(&"lender_jingle", _player.global_position + Vector3.UP * 1.6)
	if _records.refuses(who):
		return
	## Half of all that comes in is theirs while he owes them, and of this as well.
	_records.pay_in(who, roundi(sum * HIS_PART))


func _on_had_nothing(him: NPCBase) -> void:
	_crowd.say(NAMES_ANOTHER, him)
	var was := tip
	var next := _make_for_lenders(him.global_position) if was.is_from_lenders else _make_in_a_den(was.teller)
	next.kind = Tip.Kind.OWES
	next.door = _pick_door(was.door.stratum, [was.door.kind], was.door.place.origin, AWAY, was.door)
	next.worth = roundi(was.worth * ANOTHER_HAS_MORE)
	_tell(next)
	if tip.twist == Tip.Twist.NOTHING:
		tip.twist = Tip.Twist.COMPANY


func _on_out_of_the_way() -> void:
	_trust = mini(_trust + 1, MOST_TRUST)
	if tip.teller != null:
		_silent.erase(tip.teller.key)
	_end()


func _on_too_late() -> void:
	_rooms.empty(tip.door)
	_end()


## The scene goes on for as long as he is in there.
func _end() -> void:
	tip = null
	_show_mark()
	changed.emit()


func _cross(half: Dictionary) -> void:
	halves.erase(half)
	_is_crossed = true
	_trust = 0
	_collectors.send()
	changed.emit()


## They have had it out of him, or have given him up.
func forget_it() -> void:
	if _is_crossed:
		_is_crossed = false
		changed.emit()


func _show_mark() -> void:
	if Rooms.is_inside():
		_mark.put(null)
	elif tip != null:
		_mark.put(tip.door, PledgeBuyer.PINK if tip.is_from_lenders else DoorMark.GREEN)
	else:
		_mark.put(halves[0]["door"] if not halves.is_empty() else null)


# -- Over night, see Night ---------------------------------------------------------------

func begin_night() -> void:
	pass


## He whom he waited for has come home in the meantime.
func end_night() -> void:
	if _scene != null:
		_scene.step(0.0)


# -- Saving, see SaveSystem ------------------------------------------------------------

func get_save_key() -> StringName:
	return &"tips"


func get_save_data() -> Dictionary:
	return {
		"tip": tip.to_save_data() if tip != null else {},
		"halves": halves.map(func(half: Dictionary) -> Dictionary:
				return {"door": half["door"].key, "share": half["share"], "until": half["until"]}),
		"trust": _trust, "told": _told, "silent": _silent.duplicate(), "lenders_silent": _lenders_silent,
		"is_crossed": _is_crossed, "times_left": _collectors.times_left, "scene": _scene.get_save_data() if _scene != null else {},
	}


func load_save_data(data: Dictionary) -> void:
	_scene = null
	_teller = null
	_spot.process_mode = Node.PROCESS_MODE_DISABLED
	var told: Dictionary = data.get("tip", {})
	tip = Tip.from_save_data(told, _rooms) if not told.is_empty() else null
	halves.clear()
	for half: Dictionary in data.get("halves", []):
		var den := _rooms.find_door(str(half["door"]))
		if den != null:
			halves.append({"door": den, "share": int(half["share"]), "until": float(half["until"])})
	_trust = int(data.get("trust", 0))
	_told = int(data.get("told", 0))
	_silent.clear()
	for key: String in data.get("silent", {}):
		_silent[key] = float(data["silent"][key])
	_lenders_silent = float(data.get("lenders_silent", 0.0))
	_is_crossed = bool(data.get("is_crossed", false))
	if _is_crossed:
		_collectors.send()
		_collectors.times_left = int(data.get("times_left", 1))
	else:
		_collectors.times_left = 0
	_collectors.call_off()
	## Rooms has put the room up before this, and whoever was in it.
	var scene: Dictionary = data.get("scene", {})
	if not scene.is_empty() and Rooms.is_inside():
		_play(TipScene.from_save_data(scene, self, _rooms, Rooms.current, _crowd, tip))
	elif Rooms.is_inside():
		_find_a_teller(_rooms.get_door(), Rooms.current)
	_show_mark()


func load_missing_save_data() -> void:
	load_save_data({})

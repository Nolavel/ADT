# =============================================================================
# tip_scene.gd — TipScene: what he finds behind the door he was told of (Tip), for as long as he is in there.
#
# The room is the one that is always behind that door (Rooms), the people in it are those of the tip. What becomes
# of it goes back to Tips: money found, nothing found, somebody out of the way.
# =============================================================================
extends RefCounted
class_name TipScene

signal paid(coupons: int)
signal had_nothing(him: NPCBase)
signal is_out()
signal was_too_late()

## The one who came home too late to help, and soon enough to see who is there, seconds.
const SOMEBODY_COMES: float = 5.5
## Nobody comes in through him.
const OUT_OF_THE_DOOR: float = 1.5
## A friend thinks that long before he joins in.
const JOINS_AFTER: float = 0.5
const BESIDE: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.15, 0.0, 0.2))

var tip: Tip
var _tips: Tips
var _room: Room
var _crowd: CrowdSystem
var _him: Citizen = null
var _friend: Citizen = null
var _dead: Citizen = null
var _age: float = 0.0
var _trouble_since: float = INF
var _is_done: bool = false
var _has_been_seen: bool = false
## He may have run since.
var _has_come: bool = false


func _init(tips: Tips, of_tip: Tip, room: Room, crowd: CrowdSystem) -> void:
	_tips = tips
	tip = of_tip
	_room = room
	_crowd = crowd


## He has just come in.
func begin() -> void:
	tip.tries += 1
	if tip.tries > 1 and tip.twist == Tip.Twist.NONE:
		tip.twist = Tip.Twist.COMPANY
	match tip.kind:
		Tip.Kind.OWES:
			_empty()
			if tip.twist == Tip.Twist.TOO_LATE:
				_dead = _put(_get_kind(), 0)
				_dead.health = 0.0
				_dead.pocket = 0
				_room.is_trespass = false
				## Two can see him there: it is no longer a tip, and what comes of it is not in his hands.
				_is_done = true
				was_too_late.emit.call_deferred()
			else:
				_put_him(_get_kind())
		Tip.Kind.COMES_HOME:
			_empty()
			if _tips.get_now() >= tip.home_at:
				_put_him(_get_kind())
		Tip.Kind.IN_THE_WAY:
			_empty()
			_put(RoomCrowd.VAGRANT, 1)
			_put_him(RoomCrowd.THUG)
		Tip.Kind.SITS_ON:
			if tip.twist == Tip.Twist.COMPANY:
				_friend = _put(RoomCrowd.THUG, 0)


## A few times a second.
func step(passed: float) -> void:
	_age += passed
	if _dead != null:
		if _age >= SOMEBODY_COMES and not _has_been_seen and _crowd.player.global_position.distance_to(_room.get_entrance()) > OUT_OF_THE_DOOR:
			_has_been_seen = true
			_be_taken_for_it()
		return
	if tip.kind == Tip.Kind.COMES_HOME and not _has_come and not _is_done and _tips.get_now() >= tip.home_at:
		SoundSystems.play_at(&"doors_open", _room.get_entrance() + Vector3.UP)
		_has_come = true
		_him = _room.crowd_of_it.come_home(_get_kind())
		_him.pocket = _get_pocket()
		if tip.twist == Tip.Twist.COMPANY:
			_friend = _room.crowd_of_it.come_home(RoomCrowd.THUG)
	_let_the_friend_join(passed)
	if tip.kind == Tip.Kind.IN_THE_WAY and not _is_done and (not _is_here(_him) or _him.body != null and _him.body.is_knocked_down()):
		_is_done = true
		is_out.emit()


## SearchComponent has been through the pocket of somebody in here. How much more than that he has got.
func go_through(body: NPCBase, found: int) -> int:
	if _is_done or _him == null or _him.body != body or tip.kind == Tip.Kind.IN_THE_WAY:
		return 0
	_is_done = true
	if tip.twist == Tip.Twist.NOTHING:
		had_nothing.emit(body)
		return 0
	paid.emit(tip.worth if tip.is_from_lenders else found)
	return tip.worth if tip.is_from_lenders else 0


# -- Saving, see Tips. Who is who goes by the order they are in (RoomCrowd) -------------

func get_save_data() -> Dictionary:
	var people := _room.crowd_of_it.people
	return {"tip": tip.to_save_data(), "him": people.find(_him), "friend": people.find(_friend), "dead": people.find(_dead),
		"is_done": _is_done, "has_been_seen": _has_been_seen, "has_come": _has_come, "age": _age}


## `current`: what he was told last, which may be this one or another by now.
static func from_save_data(data: Dictionary, tips: Tips, rooms: Rooms, room: Room, crowd: CrowdSystem, current: Tip) -> TipScene:
	var of_tip := Tip.from_save_data(data["tip"], rooms)
	if current != null and of_tip.door == current.door:
		of_tip = current
	var scene := TipScene.new(tips, of_tip, room, crowd)
	var people := room.crowd_of_it.people
	var find := func(what: String) -> Citizen:
		var at := int(data.get(what, -1))
		return people[at] if at >= 0 and at < people.size() else null
	scene._him = find.call("him")
	scene._friend = find.call("friend")
	scene._dead = find.call("dead")
	scene._is_done = bool(data.get("is_done", false))
	scene._has_been_seen = bool(data.get("has_been_seen", false))
	scene._has_come = bool(data.get("has_come", false))
	scene._age = float(data.get("age", 0.0))
	return scene


func _let_the_friend_join(passed: float) -> void:
	if not _is_here(_friend) or _friend.body == null:
		return
	var theirs := _friend.body.get_node(^"IdleNPCController") as IdleNPCController
	if theirs.is_reacting() or _friend.body.is_knocked_down():
		return
	var is_trouble := _him == null and _room.is_trespass
	if _is_here(_him) and _him.body != null:
		is_trouble = is_trouble or _him.body.is_knocked_down() or (_him.body.get_node(^"IdleNPCController") as IdleNPCController).is_fighting()
	if is_trouble:
		_trouble_since = minf(_trouble_since, _age)
		if _age - _trouble_since + passed > JOINS_AFTER:
			theirs.start_fight(_crowd.player)
			_trouble_since = INF


## Somebody who has a key stands in the door and sees two things: who lies there, and who stands there. It is a
## killing like any other for whoever is told of it, only that it was not his.
func _be_taken_for_it() -> void:
	SoundSystems.play_at(&"doors_open", _room.get_entrance() + Vector3.UP)
	var who := _room.crowd_of_it.come_home(RoomCrowd.CLERK, false)
	var to := _crowd.player.global_position - _room.get_entrance()
	who.drop_plans(_crowd.get_now())
	who.place_at(_room.get_entrance(), atan2(to.x, to.z), _crowd.get_now())
	who.wait(20.0, PersonManner.Posture.STAND, atan2(to.x, to.z))
	await _crowd.get_tree().create_timer(0.7, false).timeout
	if Rooms.current != _room:
		return
	var records := _crowd.get_tree().get_first_node_in_group(&"incident_registry") as IncidentRegistry
	records.report(_crowd.player.get_actor_id(), Incident.Kind.KILLING, _crowd.player.global_position)


func _empty() -> void:
	_room.crowd_of_it.dismiss_all()


func _put_him(kind: NPCArchetypeData) -> void:
	_has_come = true
	_him = _put(kind, 0)
	_him.pocket = _get_pocket()
	if tip.twist == Tip.Twist.COMPANY:
		_friend = _put(RoomCrowd.THUG, 2 if tip.kind == Tip.Kind.IN_THE_WAY else 1)


## In the places of the room, and beside the first when there are no more.
func _put(kind: NPCArchetypeData, place: int) -> Citizen:
	var places := _room.plan.people
	return _room.crowd_of_it.put(kind, places[place] if place < places.size() else places[0] * BESIDE)


## With the lenders it is on the eye, and they read that through his. Whoever has nothing has what anybody has.
func _get_pocket() -> int:
	return -1 if tip.is_from_lenders or tip.twist == Tip.Twist.NOTHING else tip.worth


func _get_kind() -> NPCArchetypeData:
	match tip.door.stratum:
		WorldSystems.Stratum.GLARE: return RoomCrowd.RESIDENT
		WorldSystems.Stratum.MANIFOLD: return RoomCrowd.CLERK if tip.door.kind == RoomKit.Kind.OFFICE else RoomCrowd.COMMUTER
	return RoomCrowd.MECHANIC if tip.worth % 2 == 0 else RoomCrowd.COMMUTER


func _is_here(who: Citizen) -> bool:
	return who != null and who.venue == _room.crowd_of_it

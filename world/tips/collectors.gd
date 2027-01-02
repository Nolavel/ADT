# =============================================================================
# collectors.gd — Collectors: who comes for the half he has kept (Tips).
#
# Out of some door near him in Doggerland, when he is out in the street. They want what was agreed and take all
# he has (Brawl, Knockout). Beaten off they come again later, and after the third time they leave it.
# =============================================================================
extends CrowdVenue
class_name Collectors

const WORD: StringName = &"npc_his_half"
const COME_AFTER: Vector2 = Vector2(90.0, 240.0)
const AGAIN_AFTER: float = 480.0
const TIMES: int = 3
## From a door so near, and not from under his feet, metres.
const OUT_OF: Vector2 = Vector2(5.0, 13.0)
const IS_OVER: float = 30.0

var times_left: int = 0

var _tips: Tips
var _rooms: Rooms
var _in: float = 0.0
var _one: Citizen = null
var _since: float = 0.0
var _has_begun: bool = false


func _init(tips: Tips, rooms: Rooms, of_crowd: CrowdSystem) -> void:
	super._init(of_crowd)
	_tips = tips
	_rooms = rooms


func send() -> void:
	times_left = TIMES
	_in = randf_range(COME_AFTER.x, COME_AFTER.y)


func is_at_him() -> bool:
	return _one != null


## Another game has been loaded: whoever was on the way is gone.
func call_off() -> void:
	if _one != null and _one.venue == self:
		crowd.dismiss(_one)
	_one = null


func step(passed: float) -> void:
	if _one != null:
		_see_how_it_goes(passed)
		return
	if times_left <= 0:
		return
	_in -= passed
	if _in <= 0.0 and _is_possible():
		_come()


func direct(citizen: Citizen, _now: float) -> void:
	citizen.wait(6.0, PersonManner.Posture.READY)


func _is_possible() -> bool:
	return crowd.player.global_position.y < WorldSystems.STRATUM_DOGGERLAND_TOP and not Rooms.is_inside() and not Blackout.is_going_on() \
			and PlayerState.mode == PlayerState.Mode.ON_FOOT and not crowd.player.is_dead() and not InputSystems.has_ui_overlay() \
			and Carriage.carrying(crowd.player) == null and not Respite.of(crowd.get_tree()).is_on()


func _come() -> void:
	var at := crowd.player.global_position
	for door in _rooms.find_doors(at, OUT_OF.y):
		if door.place.origin.distance_to(at) < OUT_OF.x or absf(door.place.origin.y - at.y) > 1.2:
			continue
		_one = crowd.make_somebody(RoomCrowd.THUG)
		welcome(_one)
		_one.place_at(door.place * Vector3(0.0, 0.05, 0.7), door.place.basis.get_euler().y, crowd.get_now())
		_since = 0.0
		_has_begun = false
		SoundSystems.play_at(&"doors_open", door.place.origin + Vector3.UP)
		return
	_in = 4.0


func _see_how_it_goes(passed: float) -> void:
	_since += passed
	if Blackout.is_going_on() and _has_begun:
		times_left = 1
		_send_off()
		return
	if _one.venue != self or _since > IS_OVER:
		_send_off()
		return
	if _one.body == null:
		return
	var theirs := _one.body.get_node(^"IdleNPCController") as IdleNPCController
	if not _has_begun:
		_has_begun = true
		_since = 0.0
		crowd.say(WORD, _one.body)
		theirs.start_fight(crowd.player, Brawl.Reason.ROBBERY)
	elif not theirs.is_fighting() and not _one.body.is_knocked_down():
		_send_off()


## Whatever came of it, for now it is over. He goes his way like anybody else.
func _send_off() -> void:
	times_left -= 1
	_in = AGAIN_AFTER
	if _one.venue == self:
		crowd.take_in_stray(_one, crowd.get_now())
	_one = null
	if times_left <= 0:
		_tips.forget_it()

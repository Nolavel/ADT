# =============================================================================
# brpd_radio.gd — BrpdRadio: what the police tell each other, and whoever stands near them.
#
# One net for a stratum. A call goes out on it, a cruiser takes it or nobody does, it gets
# there and it leaves: all of it as it happens, so somebody who keeps near a patrol knows
# what the city knows. In between they talk. The net is the same everywhere on it and is
# heard only from whatever carries a radio (GROUP), a dozen metres away.
#
# It says what docs/blackrock_authorities.md lets it know: where, and never who. An incident
# nobody of them has seen and nobody has called in is not on the air at all.
#
# Whoever has something to report calls report(). The lines are tools/sound_kit/voice_lines.py.
# =============================================================================
extends Node
class_name BrpdRadio

## Whatever carries a radio: patrolmen, drones, cruisers.
const GROUP: StringName = &"brpd_radio"
const NET: StringName = &"brpd_net"
const DESKS: Dictionary[WorldSystems.Stratum, String] = {
	WorldSystems.Stratum.DOGGERLAND: "low",
	WorldSystems.Stratum.MANIFOLD: "sky",
	WorldSystems.Stratum.GLARE: "glare",
}
## From the east on, as an angle in the plane of the ice goes round.
const SECTORS: Array[String] = ["east", "south_east", "south", "south_west", "west", "north_west", "north", "north_east"]
## Nearer than that to the summit is Maruyama itself, metres.
const MIDDLE: float = 420.0
## Between two lines on the air, seconds.
const PAUSE: float = 0.55
## A hand goes to the radio first. By then the desk has got in with its call.
const REACHES_FOR_IT: float = 0.6
## One call at a time: another within so many seconds is the same trouble.
const SAME_TROUBLE: float = 12.0
const SAME_NEWS: float = 8.0
## What was to be said and has waited longer is stale.
const STALE: float = 25.0
## An incident no caller has reported is known when one of them was so near, metres.
const NOTICED: float = 60.0
const TALK: Vector2 = Vector2(16.0, 46.0)
const LETS_THEM_FINISH: float = 5.0
const LOOK_TICKS: int = 12


class Entry:
	extends RefCounted
	var line: VoiceLine
	var since: float
	var is_talk: bool


class Net:
	extends RefCounted
	var queue: Array[Entry] = []
	## Seconds the air is taken yet.
	var left: float = 0.0
	var last_call: float = -INF
	var has_sent: bool = false
	## By what was reported, when it last was: four drones that turn round say so once.
	var told: Dictionary[String, float] = {}


var _player: CharacterBody3D
var _nets: Dictionary[WorldSystems.Stratum, Net] = {}
var _speaker := Speaker.new(&"radio")
## Out of which of them it is heard now, or null.
var _carrier: Node3D = null
var _until_talk: float = TALK.x
## Whole conversations, by desk, and the last one there was.
var _talks: Dictionary[String, Array] = {}
var _last_talk: Array = []
var _now: float = 0.0


func _ready() -> void:
	name = "BrpdRadio"
	add_to_group(NET)
	add_child(_speaker)
	for stratum in DESKS:
		_nets[stratum] = Net.new()
		_talks[DESKS[stratum]] = _collect_talks(DESKS[stratum])


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	## Nobody chats into what somebody else is saying.
	SoundSystems.line_begun.connect(func(_line: VoiceLine, seconds: float) -> void:
			_until_talk = maxf(_until_talk, seconds + LETS_THEM_FINISH))
	(context.get_system(IncidentRegistry) as IncidentRegistry).incident_reported.connect(
			func(incident: Incident) -> void: _call_out.call_deferred(incident))
	var traffic := context.get_system(CityTrafficAndPatrolSystem) as CityTrafficAndPatrolSystem
	traffic.cruiser_sent.connect(func(at: Vector3) -> void: _get_net(at).has_sent = true)
	traffic.cruiser_arrived.connect(func(at: Vector3) -> void: report(at, ["cruiser_there"]))
	traffic.cruiser_left.connect(func(at: Vector3) -> void:
			report(at, ["cruiser_leaves", "desk_%s_empty" % DESKS[WorldSystems.get_stratum_by_height(at.y)]]))


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_now += delta
	if Engine.get_physics_frames() % LOOK_TICKS == 0:
		_carrier = _find_carrier()
	if is_instance_valid(_carrier):
		_speaker.position = _carrier.global_position + Vector3.UP * 1.4
	var here := _get_net(_player.global_position)
	for net: Net in _nets.values():
		_go_on(net, delta, net == here)
	_until_talk -= delta
	if _carrier == null:
		_until_talk = maxf(_until_talk, 4.0)
	elif _until_talk <= 0.0 and here.queue.is_empty() and here.left <= 0.0:
		_talk(here)


## Something happened to one of them at a place. Each of `what` is a line, or the first part
## of the names of several, one of which is taken.
func report(at: Vector3, what: Array[String]) -> void:
	var net := _get_net(at)
	for each in what:
		if _now - net.told.get(each, -INF) < SAME_NEWS:
			continue
		net.told[each] = _now
		_put_on(net, _find_line(each))


func _find_line(what: String) -> VoiceLine:
	var line := SoundSystems.get_line(StringName(what))
	return line if line != null else SoundSystems.get_line(SoundSystems.pick_line(what))


func _put_on(net: Net, line: VoiceLine, is_talk: bool = false) -> void:
	if line == null:
		return
	var entry := Entry.new()
	entry.line = line
	entry.since = _now
	entry.is_talk = is_talk
	net.queue.append(entry)


# -- On the air -------------------------------------------------------------

func _go_on(net: Net, delta: float, is_here: bool) -> void:
	net.left -= delta
	if net.left > 0.0 or net.queue.is_empty() or _now - net.queue[0].since < REACHES_FOR_IT:
		return
	var entry: Entry = net.queue.pop_front()
	if _now - entry.since > STALE:
		return
	net.left = entry.line.stream.get_length() + PAUSE
	if is_here:
		_until_talk = randf_range(TALK.x, TALK.y)
		if _carrier != null:
			_speaker.say([entry.line.id])


func _call_out(incident: Incident) -> void:
	var net := _get_net(incident.position)
	var has_sent := net.has_sent
	net.has_sent = false
	var is_told := incident.source == Incident.Source.WITNESS_REPORT
	if not is_told and not has_sent and not _was_noticed(incident.position):
		return
	if _now - net.last_call < SAME_TROUBLE:
		return
	net.last_call = _now
	## Whatever they were chatting about can wait. What the drones have answered comes after
	## the call they answer: they are quicker than the desk.
	var answers := net.queue.filter(func(entry: Entry) -> bool: return not entry.is_talk)
	net.queue.clear()
	var desk := "desk_" + DESKS[WorldSystems.get_stratum_by_height(incident.position.y)]
	var news: Array[String] = [
		desk + ("_theft" if incident.kind == Incident.Kind.THEFT else "_assault"),
		"%s_at_%s" % [desk, _get_sector(incident.position)],
		desk + ("_told" if is_told else "_seen"),
		"cruiser_go" if has_sent else desk + "_nobody",
	]
	## Nothing has happened, somebody has only been seen.
	if incident.kind == Incident.Kind.SIGHTING:
		news.pop_front()
	report(incident.position, news)
	net.queue.append_array(answers)


func _was_noticed(at: Vector3) -> bool:
	return get_tree().get_nodes_in_group(GROUP).any(func(carrier: Node3D) -> bool:
			return carrier.global_position.distance_squared_to(at) < NOTICED * NOTICED)


func _get_net(at: Vector3) -> Net:
	return _nets[WorldSystems.get_stratum_by_height(at.y)]


func _get_sector(at: Vector3) -> String:
	var aside := Vector2(at.x, at.z) - CityTrafficAndPatrolSystem.SUMMIT_XZ
	if aside.length() < MIDDLE:
		return "middle"
	return SECTORS[posmod(roundi(aside.angle() / (TAU / SECTORS.size())), SECTORS.size())]


## The nearest radio; the one it was heard from a moment ago stays for as long as it can.
func _find_carrier() -> Node3D:
	var reach := SoundSystems.get_def(&"radio").reach if SoundSystems.get_def(&"radio") != null else 0.0
	var ear := SoundSystems.ear
	if is_instance_valid(_carrier) and _carrier.global_position.distance_to(ear) < reach * 0.8:
		return _carrier
	var best: Node3D = null
	var nearest := reach
	for carrier: Node3D in get_tree().get_nodes_in_group(GROUP):
		var away := carrier.global_position.distance_to(ear)
		if away < nearest:
			nearest = away
			best = carrier
	return best


# -- And in between ------------------------------------------------------------

func _talk(net: Net) -> void:
	_until_talk = randf_range(TALK.x, TALK.y)
	var talks: Array = _talks[DESKS[_nets.find_key(net)]]
	## A drone has no partner to talk to.
	var fitting := talks.filter(func(talk: Array) -> bool:
			return talk != _last_talk and (_carrier is NPCBase or not talk.any(func(id: StringName) -> bool:
					return SoundSystems.get_line(id).speaker == "PATROL")))
	if fitting.is_empty():
		return
	_last_talk = fitting.pick_random()
	for id: StringName in _last_talk:
		_put_on(net, SoundSystems.get_line(id), true)


## talk_low_3_0, talk_low_3_1: the lines of one conversation.
func _collect_talks(desk: String) -> Array:
	var talks: Array = []
	while SoundSystems.get_line(StringName("talk_%s_%d_0" % [desk, talks.size()])) != null:
		var talk: Array[StringName] = []
		while SoundSystems.get_line(StringName("talk_%s_%d_%d" % [desk, talks.size(), talk.size()])) != null:
			talk.append(StringName("talk_%s_%d_%d" % [desk, talks.size(), talk.size()]))
		talks.append(talk)
	return talks

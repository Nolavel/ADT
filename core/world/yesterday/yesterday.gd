# =============================================================================
# yesterday.gd — Yesterday, a WORLD_SYSTEM_SCRIPTS entry (world.gd): what he has done where, for as long as the street
# there has something of it (docs/architecture/yesterday.md).
#
# Uproar is the first minute, this is what comes after it: some hours later, and through sleeping and loading. It only
# keeps the places and says how sore one is. What follows from it is done by whoever it concerns: a stall serves through
# a slit or not at all (StallCrowd), a door has a new lock and somebody behind it (Rooms), two stand watch (Watch),
# fewer come by (Promenade). Nobody speaks of it, and there is no message.
# =============================================================================
extends Node
class_name Yesterday

const GROUP: StringName = &"yesterday"
const WEIGHS: Dictionary[Trace.Kind, float] = {
	Trace.Kind.BLOW: 0.25, Trace.Kind.KILLING: 1.0, Trace.Kind.BOWL: 0.5, Trace.Kind.COOK: 0.6, Trace.Kind.DOOR: 0.5,
}
## The same again in the same place adds that part of it, up to so much.
const AGAIN: float = 0.6
const MOST_OF_ALL: float = 1.6
## Hours of the city until it shows, and until somebody has seen to a door.
const SHOWS_AFTER: float = 4.0
const MENDED_AFTER: float = 9.0
## As near as that it is one place, metres, and as far as that it is felt on the same floor.
const ONE_PLACE: float = 6.0
const AT_THE_COUNTER: float = 2.5
const REACHES: float = 40.0
const SAME_FLOOR: float = 4.0
const MOST: int = 48
## What a stall makes of its own, and of half of what is round it.
const SLIT_FROM: float = 0.25
const SHUT_FROM: float = 0.9

enum Counter { OPEN, SLIT, SHUT }

var _traces: Array[Trace] = []
var _clock: GameClockSystem = null


func _ready() -> void:
	name = "Yesterday"
	add_to_group(GROUP)


func on_world_ready(context: WorldContext) -> void:
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	(context.get_system(IncidentRegistry) as IncidentRegistry).incident_reported.connect(_on_incident_reported)
	var marks := StreetMarks.new(self, context.player)
	add_child(marks)


static func of(tree: SceneTree) -> Yesterday:
	return tree.get_first_node_in_group(GROUP) as Yesterday


# -- What is written down -----------------------------------------------------

func note(kind: Trace.Kind, at: Vector3, key: String = "") -> void:
	var now := _clock.total_game_hours
	_traces = _traces.filter(func(old: Trace) -> bool: return not old.is_over(now))
	for trace in _traces:
		if trace.kind == kind and (trace.key == key if not key.is_empty() else is_near(trace.at, at, ONE_PLACE)):
			trace.weight = minf(trace.get_weight(now) + WEIGHS[kind] * AGAIN, MOST_OF_ALL)
			trace.made = now
			## A lock that has just been broken is broken, however often it was mended.
			if kind == Trace.Kind.DOOR:
				trace.shows_from = now + MENDED_AFTER
			return
	var trace := Trace.new()
	trace.kind = kind
	trace.at = at
	trace.key = key
	trace.weight = WEIGHS[kind]
	trace.made = now
	trace.shows_from = now + (MENDED_AFTER if kind == Trace.Kind.DOOR else SHOWS_AFTER)
	_traces.append(trace)
	if _traces.size() > MOST:
		_traces.pop_front()


## Only what he does himself, and only as it happens: what somebody tells of it later is the city's (OnAir).
func _on_incident_reported(incident: Incident) -> void:
	if incident.source != Incident.Source.DIRECT:
		return
	match incident.kind:
		Incident.Kind.ASSAULT, Incident.Kind.SHOOTING:
			note(Trace.Kind.BLOW, incident.position)
		Incident.Kind.KILLING:
			note(Trace.Kind.KILLING, incident.position)


# -- What there is of it ------------------------------------------------------

## 0 for a street like any other, 1 for one where somebody was killed a few hours ago.
func get_sore(at: Vector3) -> float:
	var now := _clock.total_game_hours
	var sore := 0.0
	for trace in _traces:
		if trace.kind != Trace.Kind.DOOR and trace.shows(now) and is_near(trace.at, at, REACHES):
			sore += trace.get_weight(now) * (1.0 - 0.5 * trace.at.distance_to(at) / REACHES)
	return sore


func get_counter(at: Vector3) -> Counter:
	var now := _clock.total_game_hours
	var own := 0.0
	var round_it := 0.0
	for trace in _traces:
		if not trace.shows(now):
			continue
		if trace.kind in [Trace.Kind.BOWL, Trace.Kind.COOK]:
			if is_near(trace.at, at, AT_THE_COUNTER):
				own += trace.get_weight(now)
		elif trace.kind != Trace.Kind.DOOR and is_near(trace.at, at, REACHES):
			round_it += trace.get_weight(now) * (1.0 - 0.5 * trace.at.distance_to(at) / REACHES)
	var all := own + round_it * 0.5
	return Counter.SHUT if all >= SHUT_FROM else Counter.SLIT if all >= SLIT_FROM else Counter.OPEN


## When somebody helped himself there last, hour of the city.
func get_last_bowl(at: Vector3) -> float:
	var last := -INF
	for trace in _traces:
		if trace.kind == Trace.Kind.BOWL and is_near(trace.at, at, AT_THE_COUNTER):
			last = maxf(last, trace.made)
	return last


## Somebody has put a new lock on it, and is wary.
func is_mended(door: RoomDoor) -> bool:
	var trace := _find_door(door)
	return trace != null and trace.shows(_clock.total_game_hours)


func is_broken(door: RoomDoor) -> bool:
	var trace := _find_door(door)
	return trace != null and not trace.shows(_clock.total_game_hours)


## The sorest place as near as that, or null. Doors look after themselves.
func find_sorest(here: Vector3, within: float, from: float) -> Trace:
	var now := _clock.total_game_hours
	var best: Trace = null
	var most := from
	for trace in _traces:
		if trace.kind == Trace.Kind.DOOR or not trace.shows(now) or trace.at.distance_to(here) > within:
			continue
		var sore := get_sore(trace.at)
		if sore > most:
			most = sore
			best = trace
	return best


func get_traces() -> Array[Trace]:
	return _traces


func get_hour() -> float:
	return _clock.total_game_hours


static func is_near(one: Vector3, other: Vector3, within: float) -> bool:
	return absf(one.y - other.y) < SAME_FLOOR and one.distance_squared_to(other) < within * within


func _find_door(door: RoomDoor) -> Trace:
	var now := _clock.total_game_hours
	for trace in _traces:
		if trace.kind == Trace.Kind.DOOR and trace.key == door.key and not trace.is_over(now):
			return trace
	return null


# -- Saving, see SaveSystem ---------------------------------------------------

func get_save_key() -> StringName:
	return &"yesterday"


func get_save_data() -> Dictionary:
	return {"traces": _traces.map(func(trace: Trace) -> Dictionary: return trace.to_save_data())}


func load_save_data(data: Dictionary) -> void:
	_traces.clear()
	for entry: Dictionary in data.get("traces", []) as Array:
		_traces.append(Trace.from_save_data(entry))


func load_missing_save_data() -> void:
	load_save_data({})

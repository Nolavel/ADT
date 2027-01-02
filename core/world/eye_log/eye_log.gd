# =============================================================================
# eye_log.gd — EyeLog, a WORLD_SYSTEM_SCRIPTS entry (world.gd): where and when the city has read
# an eye, and what it makes of that (docs/architecture/money.md, "The eye is refused").
#
# People remember a face, and that goes on the air (OnAir). Machines know a name and say
# nothing. Whatever reads an eye writes it down here. When somebody has told of a deed, the
# city looks whose eye was read close by right after it. Once is chance. Twice, at two deeds,
# is a name, and that eye is shut (IrisRecords). Nobody tells him: he finds out at a door.
# A machine of the BRPD that stands beside him while he does it needs no second time.
#
# It is the first bit of docs/attribution.md §5, and it stays that small. Nobody looks into what
# was told of below: a deed in Doggerland counts for nothing here.
# =============================================================================
extends Node
class_name EyeLog

const GROUP: StringName = &"eye_log"
## Right after it, and close by: three minutes at the clock of whoever plays.
const WITHIN_HOURS: float = 0.6
const WITHIN: float = 120.0
const ENOUGH: int = 2
## Hours of the city it takes to lay the two beside each other, by stratum. Below zero: never.
const TAKES: Array[float] = [-1.0, 1.2, 0.02]
## As near as a machine has to be to read an eye by itself.
const READS_WITHIN: float = 3.0
const LOOK_TICKS: int = 30


class Reading:
	var eye: StringName
	var place: Vector3
	var hour: float


## A deed somebody has told of, and the eyes that were read after it.
## BRMA compares faces on corroborated notices only. The first credential is
## evidence, not a warrant. The same deed under two eyes never corroborates itself.
class MarshalDesk:
	const LIMIT: int = 64
	var cases: Dictionary = {}

	func link(face: StringName, eye: StringName, hour: float) -> bool:
		if face == &"" or eye == &"":
			return false
		var key := String(face)
		if cases.has(key):
			var first: Dictionary = cases[key]
			return String(eye) != first.eye and absf(hour - float(first.hour)) > 0.00001
		if cases.size() >= LIMIT:
			cases.erase(cases.keys()[0])
		cases[key] = {"eye": String(eye), "hour": hour}
		return false


class Told:
	var face: StringName = &""
	var place: Vector3
	var hour: float
	var eyes: Array[StringName] = []


var _brma := MarshalDesk.new()
var _air: OnAir
var _readings: Array[Reading] = []
var _deeds: Array[Told] = []
## By eye: how often it was near.
var _times: Dictionary[StringName, int] = {}
## By eye: the hour at which the city has its name.
var _known_at: Dictionary[StringName, float] = {}
var _records: IrisRecords = null
var _clock: GameClockSystem = null
var _player: CharacterBody3D = null


func _ready() -> void:
	add_to_group(GROUP)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_records = context.get_system(IrisRecords) as IrisRecords
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_records.eye_read.connect(_on_eye_read)
	_air = context.get_system(OnAir) as OnAir
	_air.told.connect(_on_told)
	_air.face_added.connect(_on_face_added)
	(context.get_system(IncidentRegistry) as IncidentRegistry).incident_reported.connect(_on_incident)


func _physics_process(_delta: float) -> void:
	if _known_at.is_empty() or Engine.get_physics_frames() % LOOK_TICKS != 0:
		return
	for eye: StringName in _known_at.keys():
		if _clock.total_game_hours >= _known_at[eye]:
			_known_at.erase(eye)
			_records.shut(eye)


func get_times(eye: StringName) -> int:
	return _times.get(eye, 0)


func _on_eye_read(eye: StringName, place: Vector3) -> void:
	var reading := Reading.new()
	reading.eye = eye
	reading.place = place
	reading.hour = _clock.total_game_hours
	_readings.append(reading)
	_forget()
	for deed in _deeds:
		_compare(reading, deed)


## A later witness may improve an already counted silhouette. Reuse its
## original readings without counting the deed twice or extending the window.
func _on_face_added(notice: AirNotice) -> void:
	_forget()
	for deed in _deeds:
		if is_equal_approx(deed.hour, notice.done_at) and deed.place.is_equal_approx(notice.place):
			deed.face = notice.seen.face
			for eye in deed.eyes:
				if _brma.link(deed.face, eye, deed.hour):
					_knows(eye, TAKES[notice.stratum])
			return


func _on_told(incident: Incident) -> void:
	if TAKES[WorldSystems.get_stratum_by_height(incident.position.y)] < 0.0:
		return
	var deed := Told.new()
	deed.place = incident.position
	for notice in _air.get_notices():
		if notice.is_about(incident) and notice.level >= WitnessReport.ObservationLevel.FACE and notice.seen != null:
			deed.face = notice.seen.face
			break
	deed.hour = incident.timestamp
	_deeds.append(deed)
	_forget()
	for reading in _readings:
		_compare(reading, deed)


## Something took blood off him that was not his, and knows whose. That is worth as much as being read beside a deed.
func note_blood(identity: StringName) -> void:
	var eye := _records.get_eye(identity)
	_times[eye] = get_times(eye) + 1
	if _times[eye] >= ENOUGH:
		_knows(eye, TAKES[WorldSystems.Stratum.GLARE])


func _compare(reading: Reading, deed: Told) -> void:
	var later := reading.hour - deed.hour
	if later < 0.0 or later > WITHIN_HOURS or deed.eyes.has(reading.eye) or reading.place.distance_to(deed.place) > WITHIN:
		return
	deed.eyes.append(reading.eye)
	_times[reading.eye] = get_times(reading.eye) + 1
	var linked := _brma.link(deed.face, reading.eye, deed.hour)
	if linked or _times[reading.eye] >= ENOUGH:
		_knows(reading.eye, TAKES[WorldSystems.get_stratum_by_height(deed.place.y)])


## He did it, and something that reads eyes stood beside him.
func _on_incident(incident: Incident) -> void:
	if incident.source != Incident.Source.DIRECT or incident.perpetrator_id != _player.get_actor_id():
		return
	for other in get_tree().get_nodes_in_group(ActorBase.GROUP_PERCEIVED_ACTOR):
		var actor := other as ActorBase
		if actor.can_read_iris() and actor.global_position.distance_to(_player.global_position) < READS_WITHIN \
				and not (actor is NPCBase and (actor as NPCBase).is_knocked_down()):
			_knows(_records.get_eye(incident.perpetrator_id), 0.0)
			return


func _knows(eye: StringName, hours: float) -> void:
	_known_at[eye] = minf(_known_at.get(eye, INF), _clock.total_game_hours + hours)


func _forget() -> void:
	var from := _clock.total_game_hours - WITHIN_HOURS * 2.0
	_readings = _readings.filter(func(reading: Reading) -> bool: return reading.hour > from)
	_deeds = _deeds.filter(func(deed: Told) -> bool: return deed.hour > from)


# -- Saving, see SaveSystem -----------------------------------------------
# What is a minute old is not worth keeping: only what the city has made of it.

func get_save_key() -> StringName:
	return &"eye_log"


func get_save_data() -> Dictionary:
	var times := {}
	for eye in _times:
		times[String(eye)] = _times[eye]
	var known := {}
	for eye in _known_at:
		known[String(eye)] = _known_at[eye]
	return {"times": times, "known_at": known, "brma": _brma.cases.duplicate(true)}


func load_save_data(data: Dictionary) -> void:
	_brma.cases = data.get("brma", {}).duplicate(true)
	_readings.clear()
	_deeds.clear()
	_times.clear()
	_known_at.clear()
	var times: Dictionary = data.get("times", {})
	for eye: String in times:
		_times[StringName(eye)] = int(times[eye])
	var known: Dictionary = data.get("known_at", {})
	for eye: String in known:
		_known_at[StringName(eye)] = float(known[eye])

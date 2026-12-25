# =============================================================================
# metro_announcer.gd — MetroAnnouncer: the voice of the metro, on every line of it.
#
# It says what is so and when it is: the next stop once the train has got away, the name of
# the station when the doors open, that they are about to shut, that a train is coming in.
# When there is nothing to say for a while it has a word of its own for whoever is about.
#
# One voice below the clouds and another above them: the metro of the Manifold sounds like
# what it costs. A station nobody has recorded is passed in silence, with a warning; add it
# to tools/sound_kit/voice_lines.py.
# =============================================================================
extends Node
class_name MetroAnnouncer

const EVERY_TICKS: int = 12
## The train has got away: metres a second.
const AWAY: float = 7.0
## The chime of the line first, then the name of the station. Seconds.
const AFTER_THE_CHIME: float = 1.25
## So long before the doors move, and before a train opens its own.
const SHUTS_IN: float = 2.6
const COMES_IN: Vector2 = Vector2(5.0, 10.0)
## Seconds without a word on a platform or in a train before a notice.
const SILENCE: Vector2 = Vector2(22.0, 50.0)
## A notice on board needs so many metres of way, or it runs into the next stop.
const ROOM_FOR_A_NOTICE: float = 330.0
const NEAR_A_PLATFORM: float = 42.0

var _lines: Array[Dictionary] = []
var _player: CharacterBody3D
var _phases: Dictionary[MetroTrain, MetroTrain.Phase] = {}
var _told_next: Dictionary[MetroTrain, MetroStation] = {}
var _has_warned: Dictionary[MetroTrain, bool] = {}
## By station and goal, the second it was last said that a train comes in.
var _told_coming: Dictionary[String, float] = {}
var _now: float = 0.0
var _until_notice: float = SILENCE.x


func _init(lines: Array[Dictionary]) -> void:
	name = "MetroAnnouncer"
	_lines = lines


func start(player: CharacterBody3D) -> void:
	_player = player
	var silent := PackedStringArray()
	for line in _lines:
		for station: MetroStation in line["stations"]:
			for id in [_get_next(line, station), _get_here(station)]:
				if SoundSystems.get_line(id) == null:
					silent.append(id)
	## All of them: this is a run without sound.
	if not silent.is_empty() and SoundSystems.get_line(&"closing_low_0") != null:
		push_warning("[MetroAnnouncer] nobody has recorded %s" % ", ".join(silent))


func _physics_process(delta: float) -> void:
	_now += delta
	if _player == null or Engine.get_physics_frames() % EVERY_TICKS != 0:
		return
	var car := Carriage.carrying(_player) as MetroCar
	for line in _lines:
		for train: MetroTrain in line["trains"]:
			if train.cars.has(car):
				_follow(line, train, car.speaker)
			elif not train.cars.is_empty():
				## On board of one train the others are nobody's business.
				var platform: MetroStation = train.get_stop()["station"]
				_follow(line, train, platform.speaker if car == null else null)
	_until_notice -= EVERY_TICKS * delta
	if _until_notice <= 0.0:
		_give_notice(car)


## The boards know it to the second: a train to `goal` opens its doors here in `wait`.
func hear_of(line: Dictionary, station: MetroStation, goal: MetroStation, wait: float) -> void:
	if wait < COMES_IN.x or wait > COMES_IN.y or not station.speaker.can_be_heard():
		return
	var key := "%s>%s" % [station.name, goal.name]
	if _now - _told_coming.get(key, -INF) < 20.0:
		return
	_told_coming[key] = _now
	_say(station.speaker, [StringName("comes_%s_%s" % [_get_code(line), VoiceLine.slug(goal.title)])])


## What a train does is said by the ceiling over the player or by the roof of the platform:
## `speaker`, or null when it is not said at all.
func _follow(line: Dictionary, train: MetroTrain, speaker: Speaker) -> void:
	var was: MetroTrain.Phase = _phases.get(train, train.phase)
	_phases[train] = train.phase
	var station: MetroStation = train.get_stop()["station"]
	if speaker == null:
		return
	match train.phase:
		MetroTrain.Phase.RUNNING:
			_has_warned[train] = false
			if speaker != station.speaker and train.speed > AWAY and _told_next.get(train) != station:
				_told_next[train] = station
				_say(speaker, [_get_next(line, station)])
		MetroTrain.Phase.OPENING:
			if was == MetroTrain.Phase.RUNNING:
				_told_next.erase(train)
				_say(speaker, [_get_here(station)], AFTER_THE_CHIME)
		MetroTrain.Phase.OPEN:
			if train.get_time_to_close() < SHUTS_IN and not _has_warned.get(train, false):
				_has_warned[train] = true
				## The one across the platform leaves at the same moment more often than not.
				if not speaker.is_talking():
					_say(speaker, [SoundSystems.pick_line("closing_" + _get_stratum(line))])


func _give_notice(car: MetroCar) -> void:
	_until_notice = randf_range(SILENCE.x, SILENCE.y)
	for line in _lines:
		if car != null:
			for train: MetroTrain in line["trains"]:
				if train.cars.has(car) and train.phase == MetroTrain.Phase.RUNNING \
						and train.get_distance_to_stop() > ROOM_FOR_A_NOTICE:
					_say(car.speaker, [SoundSystems.pick_line("notice_" + _get_stratum(line))])
			continue
		for station: MetroStation in line["stations"]:
			if station.global_position.distance_to(_player.global_position) < NEAR_A_PLATFORM:
				_say(station.speaker, [SoundSystems.pick_line("notice_" + _get_stratum(line))])
				return


func _say(speaker: Speaker, ids: Array[StringName], after: float = 0.0) -> void:
	if speaker.say(ids, after):
		_until_notice = randf_range(SILENCE.x, SILENCE.y)


func _get_next(line: Dictionary, station: MetroStation) -> StringName:
	return StringName("next_%s_%s" % [_get_code(line), VoiceLine.slug(station.title)])


func _get_here(station: MetroStation) -> StringName:
	return StringName("here_" + VoiceLine.slug(station.title))


func _get_code(line: Dictionary) -> String:
	return String(line["id"]).to_lower()


func _get_stratum(line: Dictionary) -> String:
	return "sky" if (line["axis"] as MetroAxis).height > WorldSystems.STRATUM_DOGGERLAND_TOP else "low"

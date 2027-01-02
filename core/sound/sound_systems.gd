# =============================================================================
# sound_systems.gd — SoundSystems (autoload): the one door for every sound.
#
# Why an autoload: a menu makes a noise too, and there is no world by then to keep a
# system in. It is the one amendment to the closed set (CLAUDE.md), Stan's word of
# 2026-12-25.
#
# What is here: the bank, the loudspeakers for sounds that happen once, and how loud the
# player wants it all. Whoever makes a noise says so here, by the name of the event and by
# the place of it: play_at(&"doors_open", at). A name the bank does not have is silence,
# not an error: plenty of events make no noise (docs/visual_language.md §5).
#
# What is not here: what the city sounds like around the player. SoundscapeSystem of the
# world does that, and tells this node where the ears are and what they are inside of.
#
# Buses, default_bus_layout.tres:
#   Master <- Outside <- City    what is out there, with the echo of the towers
#                     <- Beds    the hum of a stratum, the wind
#                     <- Words   what is said out there, without the echo
#          <- Here               in the same place as the player, with the echo of that
#          <- Cabin              what one hears of a ride from inside
#          <- Signs              on the glass of the eye and in the menu; pauses for nothing
# =============================================================================
extends Node

## Somebody near enough to be understood has begun to say it, for so many seconds.
signal line_begun(line: VoiceLine, seconds: float)
## Emitted whenever the live subtitles preference toggles so active captions can clear immediately.
signal subtitles_changed(enabled: bool)

enum Part { ALL, CITY, OWN }

## Loaded and not preloaded: one record missing from it must leave the game silent, and
## not every script that ever makes a noise without a compiler.
const BANK_PATH: String = "res://data/sound_bank.tres"
const VOICES_PATH: String = "res://data/voice_bank.tres"
const SETTINGS: String = "user://sound.cfg"
## `godot … -- --silent`: for whoever only wants to look (tools/render_probe).
const SILENT_RUN: String = "--silent"
const SPEAKERS: int = 20
const FLAT_SPEAKERS: int = 5
const SILENT: float = -60.0
const SAVED_AFTER: float = 0.4
## So much of the way a voice carries it can be made out, and through less of a wall than
## that, dB.
const MADE_OUT: float = 0.75
const WALLED_OFF: float = 6.0
## So much quieter is the city while somebody speaks, dB: through the hum of an artery a
## radio at five metres is a noise and no words.
const STEPS_BACK: float = 7.0
const OUT_THERE: Array[StringName] = [&"City", &"Words"]
## Milliseconds. The engine lets go of a sound a few mixes after it was stopped, and what it still
## holds when the game closes it reports as an error.
const LAST_MIX: int = 150

## Where the player's ears are. INF as long as there is no world.
var ear: Vector3 = Vector3.INF
## What they are inside of, a Carriage or a hover, or null.
var cabin: Node3D = null

## Whether what is said is written as well.
var has_subtitles: bool = true:
	set(value):
		var changed: bool = (has_subtitles != value)
		has_subtitles = value
		_until_saved = SAVED_AFTER
		if changed:
			subtitles_changed.emit(has_subtitles)

var _defs: Dictionary[StringName, SoundDef] = {}
var _lines: Dictionary[StringName, VoiceLine] = {}
## A sound that happens once may be somebody's word: whose.
var _line_of: Dictionary[AudioStream, VoiceLine] = {}
var _last_stream: Dictionary[StringName, int] = {}
var _last_time: Dictionary[StringName, float] = {}
var _speakers: Array[AudioStreamPlayer3D] = []
var _flat_speakers: Array[AudioStreamPlayer] = []
## Which sound each speaker had last, and when: the oldest makes room.
var _at_speaker: Dictionary[Node, StringName] = {}
var _since: Dictionary[Node, float] = {}
## What sounds in the cabin goes along with it: where in there.
var _aboard: Dictionary[AudioStreamPlayer3D, Vector3] = {}
var _volumes: Dictionary[Part, float] = {Part.ALL: 1.0, Part.CITY: 1.0, Part.OWN: 1.0}
var _outside: float = 0.0
var _speaks_until: float = 0.0
var _stepped_back: float = 0.0
var _now: float = 0.0
## Seconds until a slider that has come to rest is written down, 0 when nothing waits.
var _until_saved: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.get_cmdline_user_args().has(SILENT_RUN):
		_open_bank()
	for i in SPEAKERS:
		var speaker := AudioStreamPlayer3D.new()
		speaker.area_mask = 0
		speaker.attenuation_filter_cutoff_hz = Voice.CLEAR_CUTOFF
		speaker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		speaker.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(speaker)
		_speakers.append(speaker)
	for i in FLAT_SPEAKERS:
		var speaker := AudioStreamPlayer.new()
		add_child(speaker)
		_flat_speakers.append(speaker)
	_load_settings()


func _exit_tree() -> void:
	if _until_saved > 0.0:
		save_settings_now()
	for speaker: Node in _at_speaker:
		speaker.stop()
	OS.delay_msec(LAST_MIX)


func _process(delta: float) -> void:
	_now += delta
	_step_back(delta)
	for speaker in _aboard:
		if speaker.playing and is_instance_valid(cabin):
			speaker.position = cabin.get_global_transform_interpolated() * _aboard[speaker]
	if _until_saved > 0.0:
		_until_saved -= delta
		if _until_saved <= 0.0:
			_save_settings()


## Without a bank every name in the game is a name it does not know, and it is silent.
func _open_bank() -> void:
	var bank := load(BANK_PATH) as SoundBank
	if bank == null:
		push_error("[SoundSystems] no bank at %s, the game stays silent" % BANK_PATH)
		return
	for def in bank.sounds:
		_defs[def.id] = def
	var voices := load(VOICES_PATH) as VoiceBank
	if voices == null:
		push_error("[SoundSystems] no voices at %s, nobody says a word" % VOICES_PATH)
		return
	for line in voices.lines:
		_lines[line.id] = line
		_line_of[line.stream] = line


# -- Once -----------------------------------------------------------------

## With no place to it: what one is told, and what one's own hands do in a menu.
func play(id: StringName, softer: float = 0.0) -> void:
	var def := get_def(id)
	if def == null or not _is_due(def):
		return
	var speaker := _get_free(_flat_speakers, def) as AudioStreamPlayer
	if speaker == null:
		return
	speaker.stream = _pick(def)
	speaker.bus = def.bus
	speaker.volume_db = def.loudness - softer
	speaker.pitch_scale = _get_pitch(def)
	speaker.play()


## Somewhere in the world. `softer` by so many dB.
func play_at(id: StringName, at: Vector3, softer: float = 0.0) -> void:
	var def := get_def(id)
	if def == null or not ear.is_finite() or ear.distance_to(at) > def.reach or not _is_due(def):
		return
	var speaker := _get_free(_speakers, def) as AudioStreamPlayer3D
	if speaker == null:
		return
	speaker.stream = _pick(def)
	speaker.bus = get_bus(def, at)
	speaker.unit_size = def.near
	speaker.max_distance = def.reach
	speaker.max_db = def.loudness
	speaker.volume_db = def.loudness - softer
	speaker.pitch_scale = _get_pitch(def)
	speaker.position = at
	var line: VoiceLine = _line_of.get(speaker.stream)
	if line != null and can_make_out(at, def.reach):
		begin_line(line)
	if is_in_cabin(at):
		_aboard[speaker] = cabin.global_transform.affine_inverse() * at
	else:
		_aboard.erase(speaker)
	speaker.play()


func get_def(id: StringName) -> SoundDef:
	return _defs.get(id)


## Something to say, or null: most of what a station could say has never been recorded.
func get_line(id: StringName) -> VoiceLine:
	return _lines.get(id)


## One of `first`_0, `first`_1 and so on, not the same twice running. &"" when there is none.
func pick_line(first: String) -> StringName:
	var many := 0
	while _lines.has(StringName("%s_%d" % [first, many])):
		many += 1
	if many == 0:
		return &""
	var pick := randi() % many
	if many > 1 and pick == _last_stream.get(first, -1):
		pick = (pick + 1) % many
	_last_stream[first] = pick
	return StringName("%s_%d" % [first, pick])


## What is in the same cabin as the player is not behind the wall of it.
func get_bus(def: SoundDef, at: Vector3) -> StringName:
	return &"Here" if def.bus in OUT_THERE and is_in_cabin(at) else def.bus


## Somebody near enough to be made out says something. The city steps back for as long.
func begin_line(line: VoiceLine) -> void:
	_speaks_until = maxf(_speaks_until, _now + line.stream.get_length())
	line_begun.emit(line, line.stream.get_length())


func _step_back(delta: float) -> void:
	var wanted := STEPS_BACK if _now < _speaks_until else 0.0
	if is_equal_approx(_stepped_back, wanted):
		return
	_stepped_back = move_toward(_stepped_back, wanted, delta * STEPS_BACK / 0.25)
	_apply()


## Whether a word said there is understood: not from far, and not through a wall.
func can_make_out(at: Vector3, reach: float) -> bool:
	return ear.distance_to(at) < reach * MADE_OUT and (_outside < WALLED_OFF or is_in_cabin(at))


func is_in_cabin(at: Vector3) -> bool:
	if cabin is Carriage:
		return (cabin as Carriage).has_point(at, 1.0)
	if cabin is Room:
		return (cabin as Room).has_point(at)
	return cabin != null and cabin.global_position.distance_squared_to(at) < 12.0


# -- How loud ---------------------------------------------------------------

func get_volume(part: Part) -> float:
	return _volumes[part]


## 0 to 1, as far as a slider goes. Kept.
func set_volume(part: Part, volume: float) -> void:
	_volumes[part] = clampf(volume, 0.0, 1.0)
	_apply()
	_until_saved = SAVED_AFTER


## So many dB less of whatever is out there, and of that only what is below `cutoff` Hz.
func set_outside(softer: float, cutoff: float) -> void:
	_outside = softer
	var filter := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Outside"), 0) as AudioEffectLowPassFilter
	filter.cutoff_hz = cutoff
	_apply()


func _apply() -> void:
	var city := _to_db(_volumes[Part.CITY])
	var own := _to_db(_volumes[Part.OWN])
	_set_bus(&"Master", _to_db(_volumes[Part.ALL]))
	_set_bus(&"Outside", city - _outside)
	_set_bus(&"Cabin", city - _stepped_back)
	_set_bus(&"City", -_stepped_back)
	_set_bus(&"Beds", -_stepped_back)
	_set_bus(&"Here", own)
	_set_bus(&"Signs", own)


func _set_bus(bus: StringName, volume: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), maxf(volume, SILENT))


## Half of the way of a slider sounds like half as loud.
func _to_db(volume: float) -> float:
	return linear_to_db(maxf(volume * volume, 0.001))


func save_settings_now() -> void:
	_until_saved = 0.0
	_save_settings()


func reset_defaults() -> void:
	for part: Part in _volumes.keys():
		_volumes[part] = 1.0
	has_subtitles = true
	_apply()
	save_settings_now()


func _save_settings() -> void:
	var file := ConfigFile.new()
	for part: Part in _volumes:
		file.set_value("volume", Part.keys()[part].to_lower(), _volumes[part])
	file.set_value("voices", "subtitles", has_subtitles)
	file.save(SETTINGS)


func _load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		for part: Part in _volumes.keys():
			_volumes[part] = clampf(float(file.get_value("volume", Part.keys()[part].to_lower(), 1.0)), 0.0, 1.0)
		has_subtitles = bool(file.get_value("voices", "subtitles", true))
		_until_saved = 0.0
	_apply()


# -- Which record, on which speaker -------------------------------------------

func _is_due(def: SoundDef) -> bool:
	if def.streams.is_empty() or _now - _last_time.get(def.id, -INF) < def.gap:
		return false
	_last_time[def.id] = _now
	return true


## Not the same one twice running.
func _pick(def: SoundDef) -> AudioStream:
	var many := def.streams.size()
	var pick := randi() % many
	if many > 1 and pick == _last_stream.get(def.id, -1):
		pick = (pick + 1 + randi() % (many - 1)) % many
	_last_stream[def.id] = pick
	return def.streams[pick]


func _get_pitch(def: SoundDef) -> float:
	return randf_range(1.0 - def.spread, 1.0 + def.spread)


## A silent speaker; the oldest of this sound when there are enough of them already; the
## oldest of all when none is silent.
func _get_free(speakers: Array, def: SoundDef) -> Node:
	var silent: Node = null
	var oldest: Node = null
	var oldest_of_these: Node = null
	var these := 0
	for speaker: Node in speakers:
		if not speaker.playing:
			silent = speaker
			continue
		if oldest == null or _since[speaker] < _since[oldest]:
			oldest = speaker
		if _at_speaker[speaker] == def.id:
			these += 1
			if oldest_of_these == null or _since[speaker] < _since[oldest_of_these]:
				oldest_of_these = speaker
	var found := silent if silent != null else oldest
	if these >= def.most:
		found = oldest_of_these
	if found != null:
		_at_speaker[found] = def.id
		_since[found] = _now
	return found

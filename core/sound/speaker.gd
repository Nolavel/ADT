# =============================================================================
# speaker.gd — Speaker: something in the world that talks, one line after another.
#
# The ceiling of a carriage, the roof of a station, a drone, a cruiser. Whoever owns one says
# what is to be said; that two lines never sound at once is its own business. With nobody in
# earshot it says nothing and forgets it: an announcement is not kept for later.
#
# `sound` is the SoundDef of what it is, data/sound_bank.tres, without a record of its own.
# =============================================================================
extends AudioStreamPlayer3D
class_name Speaker

## Between two lines, seconds.
const BREATH: float = 0.3

var sound: StringName = &""

var _def: SoundDef = null
var _to_say: Array[VoiceLine] = []
var _wait: float = 0.0


func _init(what: StringName = &"", at: Vector3 = Vector3.ZERO) -> void:
	sound = what
	position = at
	area_mask = 0
	attenuation_filter_cutoff_hz = Voice.CLEAR_CUTOFF


func _ready() -> void:
	set_process(false)
	_def = SoundSystems.get_def(sound)
	if _def == null:
		return
	unit_size = _def.near
	max_distance = _def.reach
	max_db = _def.loudness
	volume_db = _def.loudness


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	bus = SoundSystems.get_bus(_def, global_position)
	if playing:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if _to_say.is_empty():
		set_process(false)
		return
	var line: VoiceLine = _to_say.pop_front()
	stream = line.stream
	_wait = BREATH
	play()
	if SoundSystems.can_make_out(global_position, _def.reach):
		SoundSystems.line_begun.emit(line, stream.get_length())


## One after another, `after` so many seconds. True when there is anybody to hear it.
func say(ids: Array[StringName], after: float = 0.0) -> bool:
	if not can_be_heard():
		return false
	if _to_say.is_empty() and not playing:
		_wait = after
	for id in ids:
		var line := SoundSystems.get_line(id)
		## Two trains stand at one platform: its name is said once.
		if line != null and not _to_say.has(line) and not (playing and stream == line.stream):
			_to_say.append(line)
	set_process(true)
	return true


## Whatever it was about to say is no longer so.
func be_quiet() -> void:
	_to_say.clear()
	stop()
	set_process(false)


func is_talking() -> bool:
	return playing or not _to_say.is_empty()


func can_be_heard() -> bool:
	return _def != null and is_inside_tree() and SoundSystems.ear.is_finite() \
			and global_position.distance_to(SoundSystems.ear) < _def.reach

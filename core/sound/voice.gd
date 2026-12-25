# =============================================================================
# voice.gd — Voice: a loudspeaker lent to one thing that hums, for as long as it is near.
#
# It comes and goes without a click, moves on by itself between two reports of where the
# thing is, and bends its note as the thing comes and goes. The bend is reckoned here and
# not left to the engine: a voice jumps from one thing to another, and the engine would
# take the jump for speed.
# =============================================================================
extends AudioStreamPlayer3D
class_name Voice

const SPEED_OF_SOUND: float = 343.0
## Loud after so many seconds, and silent.
const COMES_IN: float = 0.35
const GOES_IN: float = 0.45
## Behind a wall: this much less, and only the low of it.
const BEHIND: float = -9.0
const CLEAR_CUTOFF: float = 7000.0
const BEHIND_CUTOFF: float = 700.0
const SILENT: float = -60.0

var def: SoundDef = null
var is_leaving: bool = false
## 0 in plain view, 1 behind a wall.
var hidden: float = 0.0

var _velocity: Vector3
var _loudness: float = 1.0
var _pitch: float = 1.0
var _level: float = 0.0
var _behind: float = 0.0


func _init() -> void:
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	panning_strength = 1.1
	## Nothing in the world turns sound round with an Area3D, so nobody has to look for one.
	area_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func lend_to(sounding: Heard.Sounding) -> void:
	def = sounding.def
	stream = def.streams[0]
	unit_size = def.near
	max_distance = def.reach
	max_db = def.loudness
	is_leaving = false
	hidden = 0.0
	_behind = 0.0
	_level = 0.0
	follow(sounding)
	volume_db = SILENT
	pitch_scale = _pitch
	play(randf() * stream.get_length())


func follow(sounding: Heard.Sounding) -> void:
	position = sounding.at
	_velocity = sounding.velocity
	_loudness = sounding.loudness
	_pitch = sounding.pitch


func leave() -> void:
	is_leaving = true


func move(delta: float, ear: Vector3, ear_velocity: Vector3) -> void:
	position += _velocity * delta
	_level = move_toward(_level, 0.0 if is_leaving else 1.0,
			delta / (GOES_IN if is_leaving else COMES_IN))
	if is_leaving and _level <= 0.0:
		stop()
		def = null
		return
	_behind = move_toward(_behind, hidden, delta * 3.0)
	volume_db = maxf(def.loudness + linear_to_db(_loudness * _level) + BEHIND * _behind, SILENT)
	attenuation_filter_cutoff_hz = lerpf(CLEAR_CUTOFF, BEHIND_CUTOFF, _behind)
	var closing := (_velocity - ear_velocity).dot(position.direction_to(ear))
	var bend := SPEED_OF_SOUND / (SPEED_OF_SOUND - clampf(closing, -120.0, 120.0))
	pitch_scale = lerpf(pitch_scale, _pitch * bend, Smoothing.damp_factor(12.0, delta))

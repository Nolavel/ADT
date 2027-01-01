# =============================================================================
# city_beds.gd — CityBeds: the hum the city never stops making, and what cracks in it.
#
# Every stratum has its own, one flowing into the next with the height: the weight and the
# traffic of Doggerland, the vents and transformers of the Manifold, the thin air of the
# Glare. Traffic falls silent at night with the hours of data/city_rhythm.tres. Over all of
# them is the wind, as much as there is of open air.
#
# Now and then something happens far away: the ice sings under Doggerland, steel gives,
# somebody else is being chased.
# =============================================================================
extends Node
class_name CityBeds

const RHYTHM: CityRhythm = preload("res://data/city_rhythm.tres")
## From where to where one stratum turns into the next, metres.
const TO_MANIFOLD: Vector2 = Vector2(500.0, 1150.0)
const TO_GLARE: Vector2 = Vector2(2100.0, 2620.0)
## How much quieter the empty city is, dB.
const NIGHT: float = 5.0
## How much less of the city one hears inside of a mountain, dB.
const ROCK: float = 13.0
## Wind on the ice, on the summit of Aogashima, on the decks above the clouds.
const WIND: PackedVector2Array = [Vector2(45.0, 0.55), Vector2(110.0, 0.5), Vector2(300.0, 0.85),
		Vector2(1500.0, 0.9), Vector2(2700.0, 0.7)]
## Seconds between two things far away, and how far, metres.
const FAR_EVENTS: Vector2 = Vector2(14.0, 46.0)
const FAR_AWAY: Vector2 = Vector2(110.0, 420.0)

var _beds: Dictionary[StringName, AudioStreamPlayer] = {}
var _levels: Dictionary[StringName, float] = {}
var _wait: float = 9.0


func _ready() -> void:
	name = "CityBeds"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: StringName in [&"bed_low", &"bed_mid", &"bed_high", &"wind"]:
		var def := SoundSystems.get_def(id)
		if def == null:
			continue
		var bed := AudioStreamPlayer.new()
		bed.stream = def.streams[0]
		bed.bus = def.bus
		add_child(bed)
		_beds[id] = bed
		_levels[id] = 0.0


func _exit_tree() -> void:
	for bed: AudioStreamPlayer in _beds.values():
		bed.stop()


## depth: 0 under the sky, 1 inside of a mountain (Surroundings).
func update(delta: float, ear: Vector3, openness: float, depth: float, hour: float, wind_scale: float = 1.0) -> void:
	var high := smoothstep(TO_GLARE.x, TO_GLARE.y, ear.y)
	var above := smoothstep(TO_MANIFOLD.x, TO_MANIFOLD.y, ear.y)
	var rock := db_to_linear(-ROCK * depth)
	var awake := rock * db_to_linear(-NIGHT * (1.0 - RHYTHM.traffic.sample_baked(hour)))
	## A bed that shares the room with another is as loud as its share of the power.
	_set_level(&"bed_low", sqrt(1.0 - above) * awake, delta)
	_set_level(&"bed_mid", sqrt(above * (1.0 - high)) * awake, delta)
	_set_level(&"bed_high", sqrt(high) * rock, delta)
	_set_level(&"wind", _get_wind(ear.y) * wind_scale * openness * openness, delta)
	if not get_tree().paused:
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(FAR_EVENTS.x, FAR_EVENTS.y)
			if depth < 0.5:
				_happen_far_away(ear, above, high)


func _set_level(id: StringName, wanted: float, delta: float) -> void:
	if not _beds.has(id):
		return
	_levels[id] = lerpf(_levels[id], wanted, Smoothing.damp_factor(1.1, delta))
	var bed := _beds[id]
	var is_heard := _levels[id] > 0.004
	if is_heard != bed.playing:
		if is_heard:
			bed.play(randf() * bed.stream.get_length())
		else:
			bed.stop()
	bed.volume_db = SoundSystems.get_def(id).loudness + linear_to_db(maxf(_levels[id], 0.001))


func _get_wind(height: float) -> float:
	for i in range(1, WIND.size()):
		if height < WIND[i].x:
			return lerpf(WIND[i - 1].y, WIND[i].y, clampf(inverse_lerp(WIND[i - 1].x, WIND[i].x, height), 0.0, 1.0))
	return WIND[-1].y


func _happen_far_away(ear: Vector3, above: float, high: float) -> void:
	var at := ear + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(FAR_AWAY.x, FAR_AWAY.y)
	var dice := randf()
	if high > 0.5:
		if dice < 0.25:
			SoundSystems.play_at(&"steel", at, 4.0)
	elif above > 0.5:
		SoundSystems.play_at(&"steel" if dice < 0.6 else &"siren", at)
	elif dice < 0.6:
		at.y = WorldSystems.SEA_LEVEL
		SoundSystems.play_at(&"ice", at)
	else:
		SoundSystems.play_at(&"steel" if dice < 0.85 else &"siren", at)

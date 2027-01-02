# =============================================================================
# soundscape_system.gd — SoundscapeSystem: what the city sounds like from here.
#
# Thousands of things in it hum: hovers, buses, trains, stalls, shafts, people. There are
# VOICES loudspeakers, lent to those the player hears best. Whatever hums is in the group
# Heard.GROUP and reports itself when asked, a few times a second and one system in a tick;
# in between a voice moves on by itself.
#
# The ears are at the player's head and turned with the camera, on foot and in a hover, so
# the view from above sounds like the street and not like the clouds. Whatever they are
# inside of shuts the city out until its doors open, and has a sound of its own.
#
# Sounds that happen once are not here: SoundSystems.play_at().
# Contracts: docs/architecture/sound.md.
# =============================================================================
extends Node
class_name SoundscapeSystem

const TELL_TICKS: int = 6
## Farther than any hum carries, and what a taxi flies between two rolls, metres.
const HUMS_WITHIN: float = 260.0
const ROLL_CALL_TICKS: int = 60
const VOICES: int = 34
const EAR_HEIGHT: float = 1.6
## Steps of others are heard from so far, and no more of them than that.
const STEPS_RANGE: float = 13.0
const MOST_STEPS: int = 6
const WALKERS_TICKS: int = 12
## What a cabin leaves of the city: dB less, and nothing above so many Hz. Shut and open.
const OPEN_AIR: Vector2 = Vector2(0.0, 20000.0)
const WALLS: Dictionary[StringName, Vector2] = {
	&"inside_metro": Vector2(17.0, 480.0),
	&"inside_bus": Vector2(12.0, 750.0),
	&"inside_car": Vector2(9.0, 1200.0),
	&"inside_tube": Vector2(30.0, 220.0),
	&"inside_glass": Vector2(13.0, 800.0),
}
const DOORS_OPEN: Vector2 = Vector2(2.0, 9000.0)
const MENU: Vector2 = Vector2(12.0, 420.0)
const BEHIND_A_DOOR: Vector2 = Vector2(15.0, 520.0)
## As fast as it goes, metres a second.
const TOP_SPEED: Dictionary[StringName, float] = {
	&"inside_metro": 32.0, &"inside_bus": 16.0, &"inside_car": 60.0, &"inside_tube": 160.0,
	&"inside_glass": 56.0,
}

var _player: CharacterBody3D
var _clock: GameClockSystem
var _crowd: CrowdSystem
var _weather: WeatherSystem = null
var _listener := AudioListener3D.new()
var _surroundings := Surroundings.new()
var _beds := CityBeds.new()
var _footfalls := Footfalls.new()
var _heard := Heard.new()
var _tellers: Array[Node] = []
var _hums: Array[Hum] = []
var _voices: Array[Voice] = []
## By the instance id of who reported it, and then by its key.
var _lent: Dictionary[int, Dictionary] = {}
var _next_wall: int = 0
var _walkers: Array[NPCBase] = []
var _ear: Vector3
var _ear_velocity: Vector3
## What a ride sounds like from inside: one at a time.
var _inside := AudioStreamPlayer.new()
var _inside_id: StringName = &""
var _inside_level: float = 0.0
var _cabin_at: Vector3
var _speed: float = 0.0
var _shut: Vector2 = OPEN_AIR


func _ready() -> void:
	name = "SoundscapeSystem"
	add_to_group(Heard.GROUP)
	## The city goes on behind the menu, further away. Its voices stand still with it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_beds)
	_inside.bus = &"Cabin"
	_inside.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_inside)
	_listener.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_listener)
	for i in VOICES:
		var voice := Voice.new()
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(voice)
		_voices.append(voice)


func _exit_tree() -> void:
	for voice in _voices:
		voice.stop()
	_inside.stop()
	SoundSystems.ear = Vector3.INF
	SoundSystems.cabin = null
	SoundSystems.set_outside(OPEN_AIR.x, OPEN_AIR.y)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_crowd = context.get_system(CrowdSystem) as CrowdSystem
	_weather = context.get_system(WeatherSystem) as WeatherSystem
	_ear = _player.global_position + Vector3.UP * EAR_HEIGHT
	_listener.make_current()


func _physics_process(delta: float) -> void:
	if _player == null or get_tree().paused:
		return
	var tick := Engine.get_physics_frames()
	if tick % ROLL_CALL_TICKS == 0 or _tellers.is_empty():
		_call_the_roll()
	_find_cabin(delta)
	var turn := tick % maxi(_tellers.size(), TELL_TICKS)
	if turn < _tellers.size() and is_instance_valid(_tellers[turn]):
		_listen_to(_tellers[turn])
	var space := _player.get_world_3d().direct_space_state
	_surroundings.look(_ear, space)
	_look_behind_walls(space)
	_walk(delta)


func _process(delta: float) -> void:
	if _player == null:
		return
	_place_ears(delta)
	if not get_tree().paused:
		for voice in _voices:
			if voice.def != null:
				voice.move(delta, _ear, _ear_velocity)
	_surroundings.update(delta, SoundSystems.cabin != null)
	var wind_scale: float = _weather.get_wind_audio_scale(_ear) if _weather != null else 1.0
	_beds.update(delta, _ear, _surroundings.get_openness(), _surroundings.get_depth(), fposmod(_clock.total_game_hours, 24.0), wind_scale)
	_shut_the_city_out(delta)


func _place_ears(delta: float) -> void:
	var at := _player.get_global_transform_interpolated().origin + Vector3.UP * EAR_HEIGHT
	## A jump from one place to another is not a speed.
	var moved := at - _ear
	_ear_velocity = _ear_velocity.lerp(moved / maxf(delta, 0.001) if moved.length() < 12.0 else Vector3.ZERO,
			Smoothing.damp_factor(10.0, delta))
	_ear = at
	SoundSystems.ear = at
	var camera := get_viewport().get_camera_3d()
	var turned := camera.global_basis if camera != null else Basis.IDENTITY
	_listener.global_transform = Transform3D(turned.orthonormalized(), at)


# -- Whatever hums ------------------------------------------------------------

## Whatever stands still and hums, all of it at once.
func tell(heard: Heard) -> void:
	for hum in _hums:
		if is_instance_valid(hum):
			heard.hum(hum.get_instance_id(), hum.sound, hum.global_position, Vector3.ZERO, hum.loudness, hum.pitch)


## A drone that has been shot down reports no more, and neither may its voice.
func _call_the_roll() -> void:
	## There are hundreds of them along the streets: only those are asked that one may get to hear before the next roll.
	_hums.assign(get_tree().get_nodes_in_group(Hum.GROUP).filter(func(hum: Hum) -> bool:
			return _ear.distance_squared_to(hum.global_position) < HUMS_WITHIN * HUMS_WITHIN))
	_tellers.assign(get_tree().get_nodes_in_group(Heard.GROUP))
	var present := _tellers.map(func(teller: Node) -> int: return teller.get_instance_id())
	for id: int in _lent.keys():
		if not present.has(id):
			for voice: Voice in _lent[id].values():
				voice.leave()
			_lent.erase(id)


func _listen_to(teller: Node) -> void:
	var had: Dictionary = _lent.get(teller.get_instance_id(), {})
	_heard.ear = _ear
	_heard.ear_velocity = _ear_velocity
	_heard.known = had
	teller.tell(_heard)
	var has := {}
	for sounding in _heard.take():
		if sounding.def.is_vehicle and SoundSystems.is_in_cabin(sounding.at):
			continue
		var voice: Voice = had.get(sounding.key)
		if voice == null or voice.is_leaving or voice.def != sounding.def:
			voice = _get_silent_voice()
			if voice == null:
				break
			voice.lend_to(sounding)
		else:
			voice.follow(sounding)
		## Doors open and people get in: what was out there may be in here now.
		voice.bus = SoundSystems.get_bus(sounding.def, sounding.at)
		has[sounding.key] = voice
	for key: int in had:
		if has.get(key) != had[key]:
			(had[key] as Voice).leave()
	_lent[teller.get_instance_id()] = has


func _get_silent_voice() -> Voice:
	for voice in _voices:
		if voice.def == null:
			return voice
	return null


## One voice in a tick.
func _look_behind_walls(space: PhysicsDirectSpaceState3D) -> void:
	_next_wall = (_next_wall + 1) % _voices.size()
	var voice := _voices[_next_wall]
	if voice.def == null:
		return
	if voice.bus != &"City":
		voice.hidden = 0.0
		return
	var way := voice.position - _ear
	var away := way.length()
	## Short of the thing itself.
	var clear := away - maxf(voice.def.near, 3.0)
	if clear < 1.0:
		voice.hidden = 0.0
		return
	var query := PhysicsRayQueryParameters3D.create(_ear, _ear + way / away * clear, CollisionLayers.CAMERA_OCCLUSION)
	voice.hidden = 0.0 if space.intersect_ray(query).is_empty() else 1.0


# -- Inside of something --------------------------------------------------------

func _find_cabin(delta: float) -> void:
	var cabin: Node3D = Carriage.carrying(_player)
	var id := &""
	if cabin is MetroCar:
		id = &"inside_metro"
	elif cabin is HoverBus:
		id = &"inside_bus"
	elif cabin is ShaftCabin:
		id = &"inside_tube"
	elif cabin is TubeFlight:
		id = &"inside_glass"
	elif Rooms.is_inside():
		cabin = Rooms.current
	else:
		var sitting := Sitting.of(_player)
		if sitting != null and sitting.is_sitting():
			cabin = sitting.seats.get_parent() as HoverCar
			if cabin != null:
				id = &"inside_car"
	var at := cabin.global_position if cabin != null else Vector3.ZERO
	if cabin != SoundSystems.cabin:
		_cabin_at = at
		SoundSystems.cabin = cabin
	if cabin != null:
		_speed = lerpf(_speed, at.distance_to(_cabin_at) / delta, Smoothing.damp_factor(5.0, delta))
	_cabin_at = at
	_ride(delta, id)


## The ride from inside, higher and louder the faster it is.
func _ride(delta: float, id: StringName) -> void:
	if SoundSystems.get_def(id) == null:
		id = &""
	_inside_level = move_toward(_inside_level, 1.0 if id == _inside_id and id != &"" else 0.0, delta * 3.0)
	if _inside_level <= 0.0 and id != _inside_id:
		_inside_id = id
		_speed = 0.0
		if id == &"":
			_inside.stop()
		else:
			_inside.stream = SoundSystems.get_def(id).streams[0]
			_inside.play(randf() * _inside.stream.get_length())
	if _inside_id == &"":
		return
	var pace := clampf(_speed / TOP_SPEED[_inside_id], 0.0, 1.0)
	var loud := lerpf(0.22, 1.0, sqrt(pace)) * maxf(_inside_level, 0.001)
	_inside.volume_db = SoundSystems.get_def(_inside_id).loudness + linear_to_db(loud)
	_inside.pitch_scale = lerpf(0.72, 1.22, pace)


func _shut_the_city_out(delta: float) -> void:
	var wanted := OPEN_AIR
	if SoundSystems.cabin is Room:
		wanted = BEHIND_A_DOOR
	elif WALLS.has(_inside_id) and SoundSystems.cabin != null:
		var carriage := SoundSystems.cabin as Carriage
		wanted = DOORS_OPEN if carriage != null and carriage.is_open else WALLS[_inside_id]
	if get_tree().paused:
		wanted = MENU if wanted.x < MENU.x else wanted
	if _shut.is_equal_approx(wanted):
		return
	var part := Smoothing.damp_factor(5.0, delta)
	## A filter is heard by the octave.
	_shut = Vector2(lerpf(_shut.x, wanted.x, part), exp(lerpf(log(_shut.y), log(wanted.y), part)))
	SoundSystems.set_outside(_shut.x, _shut.y)


# -- Steps ----------------------------------------------------------------------

func _walk(delta: float) -> void:
	if PlayerState.mode == PlayerState.Mode.ON_FOOT and not Sitting.of(_player).is_sitting():
		_footfalls.tick(_player, delta, 0.0)
	var tick := Engine.get_physics_frames()
	if tick % WALKERS_TICKS == 0:
		_walkers = _crowd.get_bodies_out().filter(func(body: NPCBase) -> bool:
				return body.global_position.distance_squared_to(_ear) < STEPS_RANGE * STEPS_RANGE).slice(0, MOST_STEPS)
	for body in _walkers:
		if is_instance_valid(body):
			_footfalls.tick(body, delta, 5.0)
	if tick % 300 == 0:
		_footfalls.forget_all_but(_walkers + [_player])

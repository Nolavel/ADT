# =============================================================================
# shift.gd — Shift: the player at work. The hours of the city run by, one sees it get dark
# and light again, and stays for as long as one likes.
#
# The clock is made to run faster (GameClockSystem.time_scale), nothing is skipped: whoever
# leaves after three hours has worked for three, and the body has gone three hours without
# a meal. An hour begun is not paid for. F, and one is free. Whoever is hit is free at once.
# =============================================================================
extends Node3D
class_name Shift

## Hours of the city to one of them otherwise. At 30 an hour takes four seconds.
const FASTER: float = 30.0
const RAMP: float = 1.2
const LEAVE_HOLD: float = 0.35
## Farther from the place than this one is not at work any more, whatever has carried one off.
const AT_WORK: float = 2.0
const BOARD_AT: Vector3 = Vector3(-0.75, 2.12, 0.34)
const PIECE_AT: Vector3 = Vector3(0.36, 1.04, 0.3)
## A welder kneels before it.
const WELDED_AT: Vector3 = Vector3(0.42, 0.42, 0.38)
const PIECES: Array[Color] = [Color("8a5a3a"), Color("5b6876"), Color("b98a54"), Color("3d5257")]
const ARC: Color = Color("bfe0ff")
## Seconds from one blow to the next.
const BLOWS: Vector2 = Vector2(0.7, 1.9)

static var _current: Shift = null

var _kind: Job.Kind
var _player: CharacterBody3D
var _reader: IrisAccess
var _clock: GameClockSystem
var _health: HealthComponent
var _had: float = 0.0
var _began: float = 0.0
var _hours: int = 0
var _earned: int = 0
var _speed: float = 0.0
var _is_over: bool = false
## The key that began it does not end it.
var _is_armed: bool = false
var _next_blow: float = 0.0
var _place: Vector3
var _board := IrisAccess.make_sign("", 0.0030, 30.0)
var _anchor := Marker3D.new()
var _piece := MeshInstance3D.new()
var _light: OmniLight3D = null
var _sparks: CPUParticles3D = null


static func is_running() -> bool:
	return is_instance_valid(_current) and not _current._is_over


## At `foot`, a shop front, whose box pays.
static func begin(kind: Job.Kind, player: CharacterBody3D, foot: Transform3D, reader: IrisAccess) -> void:
	_current = Shift.new()
	_current._kind = kind
	_current._player = player
	_current._reader = reader
	_current.transform = foot
	player.get_tree().current_scene.add_child(_current)


func _ready() -> void:
	_clock = get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem
	_health = _player.get_node(^"HealthComponent") as HealthComponent
	_began = _clock.total_game_hours
	_had = _health.current_health
	_place = _player.global_position
	_player.set_movement_enabled(false)
	_player.work_as(&"mending" if _kind == Job.Kind.WELDER else &"working")
	## What bleeds would bleed for hours in a few seconds.
	_health.suspend_conditions()
	_board.position = BOARD_AT
	_board.modulate = IrisAccess.GOOD
	add_child(_board)
	_anchor.position = Vector3(PIECE_AT.x, 1.3, 0.3)
	add_child(_anchor)
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.12, 0.16) if _kind != Job.Kind.WELDER else Vector3(0.5, 0.84, 0.18)
	box.material = StandardMaterial3D.new()
	_piece.mesh = box
	_piece.position = WELDED_AT if _kind == Job.Kind.WELDER else PIECE_AT
	add_child(_piece)
	if _kind == Job.Kind.WELDER:
		_strike_an_arc()


func _exit_tree() -> void:
	InputSystems.release_interact(self)
	if not _is_over:
		_finish()
	_clock.time_scale = 1.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		queue_free()
		return
	if _is_over:
		_speed = move_toward(_speed, 0.0, delta / RAMP * 2.0)
		_clock.time_scale = lerpf(1.0, FASTER, _speed)
		if _speed <= 0.0:
			queue_free()
		return
	_speed = move_toward(_speed, 1.0, delta / RAMP)
	_clock.time_scale = lerpf(1.0, FASTER, smoothstep(0.0, 1.0, _speed))
	if not InputSystems.is_interact_claimed():
		InputSystems.claim_interact(self)
		_get_prompt().show_prompt(_anchor, "LEAVE")
	## Hit, carried off, or a saved game has been loaded.
	if _player.is_movement_enabled() or _health.current_health < _had - 0.01 or _player.global_position.distance_to(_place) > AT_WORK:
		_finish()
		return
	_had = _health.current_health
	var worked := floori(_clock.total_game_hours - _began)
	while _hours < worked and not _is_over:
		_hours += 1
		_count_an_hour()
	if _is_over:
		return
	_board.text = "%s   HOUR %d   +%d" % [_clock.get_formatted_time(), _hours + 1, _earned]
	_next_blow -= delta
	if _next_blow <= 0.0:
		_next_blow = randf_range(BLOWS.x, BLOWS.y)
		(_piece.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = PIECES[randi() % PIECES.size()]
		if _kind != Job.Kind.WELDER:
			_piece.rotation.y = randf_range(-0.5, 0.5)
		SoundSystems.play_at(&"steel", _piece.global_position, 8.0)
	if _light != null:
		var burns := fmod(_next_blow, 0.9) > 0.25
		_light.light_energy = randf_range(1.5, 5.0) if burns else 0.0
		_sparks.emitting = burns


func _count_an_hour() -> void:
	if _kind == Job.Kind.WELDER:
		_health.apply_damage(Job.BURNS)
		_had = _health.current_health
	if _kind != Job.Kind.DOUBLE:
		_pay()
	elif _hours == Job.DOUBLE_HOURS:
		_pay()
		_finish("GOOD WORK", IrisAccess.GOOD)
		return
	if not Job.is_fit(_kind, _player):
		_finish("GO HOME", IrisAccess.BAD)
	elif not Job.is_on(_kind, _clock.get_hour_of_day()):
		_finish("MORNING", IrisAccess.GOOD)


func _pay() -> void:
	var wage := Job.get_wage(_kind)
	_earned += wage
	(get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords).pay_in(_player.get_actor_id(), wage)
	SoundSystems.play_at(&"paid", global_position)


func _finish(says: String = "", color: Color = IrisAccess.GOOD) -> void:
	_is_over = true
	_health.resume_conditions()
	InputSystems.release_interact(self)
	if _get_prompt() != null:
		_get_prompt().hide_prompt()
	if is_instance_valid(_player):
		_player.work_as(&"")
		_player.set_movement_enabled(not _health.is_dead())
	if is_instance_valid(_reader) and not says.is_empty():
		_reader.say(says, color)
	_board.hide()
	_piece.hide()
	if _light != null:
		_light.hide()
		_sparks.emitting = false


func _strike_an_arc() -> void:
	_light = OmniLight3D.new()
	_light.light_color = ARC
	_light.omni_range = 5.0
	_light.position = WELDED_AT + Vector3(0.05, 0.12, 0.16)
	add_child(_light)
	_sparks = CPUParticles3D.new()
	_sparks.amount = 26
	_sparks.lifetime = 0.55
	_sparks.direction = Vector3(0.0, 1.0, 0.7)
	_sparks.spread = 55.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 2.8
	var spark := BoxMesh.new()
	spark.size = Vector3(0.012, 0.012, 0.012)
	var glows := StandardMaterial3D.new()
	glows.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glows.albedo_color = Color(1.0, 0.75, 0.4) * 3.0
	spark.material = glows
	_sparks.mesh = spark
	_sparks.position = _light.position
	add_child(_sparks)


# -- The interact key, see InputSystems -----------------------------------

func on_interact_claimed() -> void:
	_is_armed = true
	_get_prompt().set_holding(true)


func on_interact_held(duration: float) -> void:
	if _is_over or not _is_armed:
		return
	_get_prompt().set_progress(clampf(duration / LEAVE_HOLD, 0.0, 1.0))
	if duration >= LEAVE_HOLD:
		_finish()


func on_interact_released(_duration: float) -> void:
	if _get_prompt() != null:
		_get_prompt().set_holding(false)
		_get_prompt().set_progress(0.0)


func _get_prompt() -> HoldPrompt:
	return get_tree().get_first_node_in_group(HoldPrompt.GROUP_HOLD_PROMPT) as HoldPrompt if is_inside_tree() else null

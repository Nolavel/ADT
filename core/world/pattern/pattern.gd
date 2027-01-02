# =============================================================================
# pattern.gd — Pattern, a WORLD_SYSTEM_SCRIPTS entry (world.gd): how he goes about it.
#
# A face can be changed and so can a name. What nobody can change is the way he acts, and that
# is what people below know him by (docs/architecture/pattern.md). One number, nowhere on the
# screen. Two things make it louder: that he goes for somebody who has done nothing to him, and
# that he leaves them dead. Whoever is left lying and gets up again hardly counts.
#
# It dies down in a day or two, and never quite: a little of everything stays for good. Another
# pair of eyes does not help, nor does being brought in.
#
# What people make of it is up to them: Hush in the street, Night where he sleeps.
# =============================================================================
extends Node
class_name Pattern

## QUIET: nobody minds him. HUSHED: the talk stops where he comes. GIVEN_UP: one quick movement
## and they lie on the ground.
enum Band { QUIET, HUSHED, GIVEN_UP }

const GROUP: StringName = &"pattern"
const BEGINS: Array[float] = [0.0, 0.35, 0.8]
const MOST: float = 1.2
## He went first, for somebody who was not fighting.
const WENT_FIRST: float = 0.05
## Another struck, and he waited for it and helped himself (Uproar).
const STOOD_BY: float = 0.06
## Left lying, alive.
const LEFT_LYING: float = 0.01
const KILLED: float = 0.22
## Somebody who had been struck down already.
const FINISHED_OFF: float = 0.26
## An hour of the city takes so much of it back.
const FADES: float = 0.028
## And so much of everything stays, up to here.
const STAYS: float = 0.1
const STAYS_MOST: float = 0.5
## Who is afraid of him leaves it at home: from here on they carry less, and from there hardly anything.
const CARRY_LESS: Vector2 = Vector2(0.2, 0.7)
const CARRY_LEAST: float = 0.15

signal band_changed(band: Band)

var _loudness: float = 0.0
## What it does not go below any more.
var _floor: float = 0.0
## Hour of the city it was counted last. NAN: the clock has been set anew.
var _counted: float = NAN
var _band: Band = Band.QUIET
var _clock: GameClockSystem = null
## Whom he has hit, by who they are: whether they are dead.
var _hit: Dictionary[StringName, bool] = {}


func _ready() -> void:
	add_to_group(GROUP)


func on_world_ready(context: WorldContext) -> void:
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	for deed: Signal in [context.player.punch_landed, context.player.shot_landed, context.player.run_over]:
		deed.connect(_on_hit)


func get_loudness() -> float:
	_fade()
	return _loudness


## What part of their coupons people still have on them in the street.
static func get_carried(tree: SceneTree) -> float:
	var pattern := tree.get_first_node_in_group(GROUP) as Pattern
	return lerpf(1.0, CARRY_LEAST, clampf(inverse_lerp(CARRY_LESS.x, CARRY_LESS.y, pattern.get_loudness()), 0.0, 1.0)) if pattern != null else 1.0


## `thin`: how much louder it is taken where the door is a bad one.
func get_band(thin: float = 0.0) -> Band:
	var loudness := get_loudness()
	if loudness + thin >= BEGINS[Band.GIVEN_UP] and loudness > 0.0:
		return Band.GIVEN_UP
	return Band.HUSHED if loudness + thin >= BEGINS[Band.HUSHED] and loudness > 0.0 else Band.QUIET


## Called once the blow has done what it does.
func _on_hit(victim: Node3D) -> void:
	var body := victim as NPCBase
	if body == null:
		return
	var who := body.ensure_actor_id()
	var is_dead := body.get_health() <= 0.0
	if _hit.get(who, false):
		return
	if not _hit.has(who):
		if not (body.get_node(^"IdleNPCController") as IdleNPCController).is_fighting():
			_grow(WENT_FIRST)
		if not is_dead:
			_grow(LEFT_LYING)
	if is_dead:
		_grow(FINISHED_OFF if _hit.has(who) else KILLED)
	_hit[who] = is_dead


func stand_by() -> void:
	_grow(STOOD_BY)


func _grow(by: float) -> void:
	_fade()
	_floor = minf(_floor + by * STAYS, STAYS_MOST)
	_loudness = minf(_loudness + by, MOST)
	_look()


func _fade() -> void:
	if _clock == null:
		return
	var now := _clock.total_game_hours
	if not is_nan(_counted) and now > _counted:
		_loudness = maxf(_loudness - (now - _counted) * FADES, minf(_floor, _loudness))
	_counted = now
	_look()


func _look() -> void:
	var band := Band.GIVEN_UP if _loudness >= BEGINS[Band.GIVEN_UP] \
			else Band.HUSHED if _loudness >= BEGINS[Band.HUSHED] else Band.QUIET
	if band != _band:
		_band = band
		band_changed.emit(band)


func get_save_key() -> StringName:
	return &"pattern"


func get_save_data() -> Dictionary:
	_fade()
	return {"loudness": _loudness, "floor": _floor}


func load_save_data(data: Dictionary) -> void:
	_counted = NAN
	_hit.clear()
	_loudness = float(data.get("loudness", 0.0))
	_floor = float(data.get("floor", 0.0))
	_look()

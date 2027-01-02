# =============================================================================
# lenders.gd — Lenders, a WORLD_SYSTEM_SCRIPTS entry (world.gd): what becomes of him when he is late
# (docs/architecture/loans.md).
#
# They send nobody and threaten nobody. They have his Votive: an advertisement unfolds before his eyes, more often from
# day to day, and best of all when he has no time for it. It may be closed (X). From the second day on it asks
# whether he is sure.
# =============================================================================
extends Node
class_name Lenders

## Seconds from one to the next, and how long one stays, by days he is late.
const EVERY: Array[float] = [110.0, 65.0, 40.0]
const STAYS: float = 5.0
const STAYS_IN_A_FIGHT: float = 3.4
## After a blow so long, and not again for so long.
const AFTER_A_BLOW: float = 0.25
const SPARES: float = 16.0
## One has to see whom one is fighting.
const SOLID: float = 0.86
const SOLID_IN_A_FIGHT: float = 0.52
## Hours before the time at which they remind him, once.
const REMINDS: float = 2.0
const LOOK_TICKS: int = 12
const IN_THE_WAY: Vector2 = Vector2(0.5, 0.40)
const ASIDE: Vector2 = Vector2(0.70, 0.40)
const AGAIN_AT: Vector2 = Vector2(0.38, 0.52)
const SURE: PackedStringArray = ["ARE YOU SURE?", "WE CAN TALK ABOUT IT"]

var _player: CharacterBody3D = null
var _records: IrisRecords = null
var _air: OnAir = null
var _ad := LenderAd.new()
var _speaker := Speaker.new(&"lender")
var _until: float = 8.0
var _spares: float = 0.0
var _has_reminded: bool = false
var _has_asked: bool = false
var _health: float = INF
var _count: int = 0


func _ready() -> void:
	name = "Lenders"
	add_child(_ad)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_records = context.get_system(IrisRecords) as IrisRecords
	_air = context.get_system(OnAir) as OnAir
	_speaker.position = Vector3(0.18, 1.66, 0.0)
	_player.add_child(_speaker)
	_records.lent_changed.connect(_on_lent_changed)
	_player.punch_landed.connect(_on_blow.unbind(1))
	_player.shot_landed.connect(_on_blow.unbind(1))
	(_player.get_node(^"HealthComponent") as HealthComponent).health_changed.connect(_on_health_changed)
	InputSystems.status_pressed.connect(_on_closed)


func get_ad() -> LenderAd:
	return _ad


func _physics_process(delta: float) -> void:
	if _player == null or Engine.get_physics_frames() % LOOK_TICKS != 0:
		return
	var passed := delta * LOOK_TICKS
	_spares -= passed
	var who: StringName = _player.get_actor_id()
	if _records.get_lent(who) == 0:
		_until = 8.0
		_has_reminded = false
		return
	if not _records.is_late(who):
		if not _has_reminded and _records.get_hours_to_pay(who) < REMINDS and _can_be_shown():
			_has_reminded = true
			_show(["NEARLY TIME", "%d H   %d TO GO" % [ceili(_records.get_hours_to_pay(who)), _records.get_lent(who)]], ASIDE, 0.27, STAYS, &"lender_soon")
		return
	_until -= passed
	if _until <= 0.0 and _can_be_shown():
		_until = EVERY[_get_days_late()]
		_show(_get_offer(), ASIDE, 0.34, STAYS, &"lender_late")


func _get_days_late() -> int:
	return clampi(floori(-_records.get_hours_to_pay(_player.get_actor_id()) / 24.0), 0, EVERY.size() - 1)


func _can_be_shown() -> bool:
	return not _ad.is_unfolded() and not _air.is_telling() and not InputSystems.has_ui_overlay() and not Blackout.is_going_on() and not _player.is_dead() \
			and not Respite.of(get_tree()).is_on()


## One after the other: what is left, what he could sell of himself, and that they are still there.
func _get_offer() -> PackedStringArray:
	_count += 1
	var left := _records.get_lent(_player.get_actor_id())
	var pledges := _player.get_node(^"PledgesComponent") as PledgesComponent
	if _count % 3 == 2:
		for part: PledgesComponent.Part in PledgesComponent.Part.values():
			if not pledges.is_gone(part):
				return ["SELL YOUR %s" % PledgesComponent.TITLES[part], "+%d AT ANY PAWN" % PledgesComponent.get_price(part)]
	return ["IT IS LATER NOW", "%d TO GO" % left] if _count % 3 == 1 else PackedStringArray(["WE ARE STILL HERE", "HALF IS OURS. THE REST IS LATE"])


func _on_health_changed(current: float, _most: float) -> void:
	if current < _health:
		_on_blow()
	_health = current


## Now he has no time for it.
func _on_blow() -> void:
	if _spares > 0.0 or not _records.is_late(_player.get_actor_id()):
		return
	_spares = SPARES
	await get_tree().create_timer(AFTER_A_BLOW).timeout
	if not _can_be_shown():
		return
	_count += 1
	var says: PackedStringArray = ["ARE YOU BUSY?", "THIS WILL NOT TAKE LONG"] if _count % 2 == 0 else PackedStringArray(["DOES IT HURT?", "NEW SKIN NOW. PAY LATER"])
	_show(says, IN_THE_WAY, 0.46, STAYS_IN_A_FIGHT, &"lender_busy")


func _show(says: PackedStringArray, at: Vector2, high: float, stays: float, line: StringName) -> void:
	_has_asked = says == SURE
	_ad.unfold(_player, says, at, high, stays, SOLID_IN_A_FIGHT if at == IN_THE_WAY else SOLID)
	SoundSystems.play(&"lender_jingle")
	if line != &"":
		_speaker.be_quiet()
		_speaker.say([SoundSystems.pick_line(line)], 0.35)


func _on_closed() -> void:
	if not _ad.is_unfolded():
		return
	_ad.vanish()
	_speaker.be_quiet()
	if not _has_asked and _records.is_late(_player.get_actor_id()) and _get_days_late() > 0:
		_show(SURE, AGAIN_AT, 0.25, 2.4, &"")


func _on_lent_changed(identity: StringName, left: int, by: int) -> void:
	if identity != _player.get_actor_id():
		return
	if left == 0 and by < 0:
		_ad.vanish()
		_speaker.be_quiet()
		_speaker.say([SoundSystems.pick_line(&"lender_free")], 0.6)

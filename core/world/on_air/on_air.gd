# =============================================================================
# on_air.gd — OnAir, a WORLD_SYSTEM_SCRIPTS entry (world.gd): whom the city shows, and what
# it pays for him (docs/NPC_REACTIONS.md, 5).
#
# There is no wanted level. A witness whose Votive got through to the end puts a notice on the
# air (AirNotice): as much as they made out, and a price. It is shown on the boards, over the
# stalls and gates, and on everybody's own Votive. Then it is up to whoever is near. Each of
# them has a price of their own (NPCArchetypeData.takes_at), and looks for themselves.
#
# News goes up quickly and down slowly: in the Glare it is there in seconds, in Doggerland
# it takes hours, and of what is reported down there much gets lost.
# =============================================================================
extends Node
class_name OnAir

## Somebody has told of a deed that the city did not know of, or has told it better.
signal told(deed: Incident)
signal face_added(notice: AirNotice)
## Identity, standing, eye refusal, loan/pledge, or tip changed for the player dossier.
signal dossier_changed()

const GROUP: StringName = &"on_air"
## For an eye that is shut, to whatever reads eyes.
const FOR_THE_EYE: int = 100
const PRICES: Dictionary[Incident.Kind, int] = {
	Incident.Kind.THEFT: 10, Incident.Kind.ASSAULT: 20, Incident.Kind.SHOOTING: 50, Incident.Kind.KILLING: 100,
}
const FOR_THE_POLICE: int = 2
const IN_THE_GLARE: int = 2
## Hours of the city until a notice is there, by stratum: the slower of the two counts.
const TAKES: Array[float] = [0.8, 0.5, 0.02]
## One in so many reports out of Doggerland never arrives.
const LOST_BELOW: float = 0.4
## Whoever was struck himself tells as well, so many seconds later: he has run first.
const HE_TELLS_IN: float = 14.0
## From that price on no shop reads the eye of somebody who looks like that.
const SHOPS_REFUSE: int = 125
const MOST: int = 24
## Whoever lives off others leaves him alone for so long after one of them has tried, seconds.
const ROBBED_EVERY: float = 90.0
## More than that do not go for one man at the same time.
const HUNTERS: int = 3
const EVERY_TICKS: int = 15
## Somebody has just called to say he is here: nobody else need do that for so long, seconds.
const TOLD_FOR: float = 25.0
## Global to all shaders: whether anybody is looked for here, the picture of him, and the price.
const IS_ON: StringName = &"air_is_on"
const PHOTO: StringName = &"air_photo"
const PRICE: StringName = &"air_price"
const DEED: StringName = &"air_deed"
const KNOWN: StringName = &"air_known"

var _notices: Array[AirNotice] = []
var _player: CharacterBody3D = null
var _clock: GameClockSystem = null
## By what an eye makes out (WitnessReport.ObservationLevel): what is paid for the one who stands there.
var _on_player: Array[int] = [0, 0, 0, 0, 0]
var _hunters: Array[NPCBase] = []
var _told: float = -INF
var _robbed: float = -INF
## Hour of the city he was brought in last. What he did before that is settled.
var _settled_at: float = -INF
var _screens := AirScreens.new()
var _news := VotiveNews.new()
var _camera := VotiveCamera.new()
var _nothing: ImageTexture = null
var _shown: Texture2D = null
var _dearest: AirNotice = null
var _records: IrisRecords = null
var _to_be_told: Array[ToldByHim] = []
var _seconds: float = 0.0
var _tips: Tips = null
var _respite: Respite = null
var _pattern: Pattern = null


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Night.MINDS_IT)
	var grey := Image.create_empty(8, 8, false, Image.FORMAT_L8)
	grey.fill(Color(0.2, 0.2, 0.2))
	_nothing = ImageTexture.create_from_image(grey)
	_show(null)
	add_child(_screens)
	add_child(_news)
	add_child(_camera)


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	_news.follow(_player)
	_news.write_card = _write_card
	_records = context.get_system(IrisRecords) as IrisRecords
	_pattern = context.get_system(Pattern) as Pattern
	_records.refused.connect(_emit_dossier_changed.unbind(1))
	_records.eyes_changed.connect(_emit_dossier_changed.unbind(1))
	(_player.get_node(^"PledgesComponent") as PledgesComponent).changed.connect(_emit_dossier_changed)
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_tips = context.get_system(Tips) as Tips
	_respite = context.get_system(Respite) as Respite
	_tips.changed.connect(_emit_dossier_changed)


func _emit_dossier_changed() -> void:
	dossier_changed.emit()


func _physics_process(_delta: float) -> void:
	_seconds += _delta
	if _clock != null and Engine.get_physics_frames() % EVERY_TICKS == 0:
		_let_them_tell()
		_look()


## Somebody's Votive takes him as he stands there.
func photograph(report: WitnessReport, eye: Vector3, deed: Vector3) -> void:
	_camera.take(report, eye, _player, deed)


class ToldByHim:
	var report: WitnessReport
	var deed: Incident
	var at: float


## He whom it was done to gets up, runs, and tells (IdleNPCController). Whether anybody still has a body for him does not
## matter; that he is alive and is not struck again does, see take_back().
func will_tell(report: WitnessReport, deed: Incident) -> void:
	var it := ToldByHim.new()
	it.report = report
	it.deed = deed
	it.at = _seconds + HE_TELLS_IN
	_to_be_told.append(it)


func take_back(report: WitnessReport) -> void:
	_to_be_told = _to_be_told.filter(func(it: ToldByHim) -> bool: return it.report != report)


func _let_them_tell(all: bool = false) -> void:
	for it: ToldByHim in _to_be_told.duplicate():
		if all or _seconds >= it.at:
			_to_be_told.erase(it)
			it.report.status = WitnessReport.Status.COMMITTED
			(get_tree().get_first_node_in_group(&"incident_registry") as IncidentRegistry).report(
					_player.get_actor_id(), it.deed.kind, it.deed.position, Incident.Source.WITNESS_REPORT, it.deed.is_on_police)
			file(it.report, it.deed)


func begin_night() -> void:
	_let_them_tell(true)


func end_night() -> void:
	pass


## A report that got through. What was already told of the same deed only gets better.
func file(report: WitnessReport, deed: Incident) -> void:
	if report.seen == null or not PRICES.has(deed.kind) or deed.timestamp <= _settled_at:
		return
	var level := mini(report.observation_level, WitnessReport.ObservationLevel.FACE) as WitnessReport.ObservationLevel
	if level == WitnessReport.ObservationLevel.NONE:
		return
	for other in _notices:
		if other.is_about(deed):
			if level > other.level:
				other.level = level
				other.seen = report.seen
				other.picture = report.picture
				other.is_told = false
				if level == WitnessReport.ObservationLevel.FACE:
					face_added.emit(other)
			return
	var notice := AirNotice.new()
	notice.stratum = WorldSystems.get_stratum_by_height(deed.position.y)
	if notice.stratum == WorldSystems.Stratum.DOGGERLAND and randf() < LOST_BELOW:
		return
	notice.deed = deed.kind
	notice.level = level
	notice.seen = report.seen
	notice.picture = report.picture
	notice.price = PRICES[deed.kind] * (FOR_THE_POLICE if deed.is_on_police else 1) \
			* (IN_THE_GLARE if notice.stratum == WorldSystems.Stratum.GLARE else 1)
	notice.made = _clock.total_game_hours
	notice.done_at = deed.timestamp
	notice.place = deed.position
	_notices.append(notice)
	told.emit(deed)
	if _notices.size() > MOST:
		_notices.pop_front()
	_look()


## What is paid for somebody who looks like that, for all that fits, as far as it is known at that height.
func get_price_on(looks: AppearanceSignature, makes_out: WitnessReport.ObservationLevel, height: float) -> int:
	var sum := 0
	for notice in _notices:
		if _is_known(notice, height) and notice.fits(looks, makes_out):
			sum += notice.get_price(_clock.total_game_hours)
	return sum


## The same for the player as he stands there, for whoever asks every frame.
func get_price_on_player(makes_out: WitnessReport.ObservationLevel) -> int:
	return _on_player[makes_out]


## Whether one more could still go for him.
func has_room() -> bool:
	_hunters = _hunters.filter(func(other: NPCBase) -> bool:
			return is_instance_valid(other) and (other.get_node(^"IdleNPCController") as IdleNPCController).is_fighting())
	return _hunters.size() < HUNTERS


## The dearest picture of him has him in other clothes than he has on.
func shows_other_clothes() -> bool:
	return _dearest != null and _dearest.seen != null and not _dearest.seen.same_worn(_player.get_appearance())


func is_quiet() -> bool:
	return _notices.is_empty() and not _records.is_shut(_player.get_actor_id())


func get_notices() -> Array[AirNotice]:
	return _notices


## He has been brought in. Nothing is paid for him any more.
func clear() -> void:
	_settled_at = _clock.total_game_hours
	_notices.clear()
	_hunters.clear()
	_look()


## Whether there is room for one more of those who go for him.
func join_hunt(who: NPCBase) -> bool:
	if not has_room():
		return false
	_hunters.append(who)
	return true


## Somebody takes it upon themselves to say that he is here. False: it has just been said.
func may_tell() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _told < TOLD_FOR:
		return false
	_told = now
	return true


## One of those below sees that he can neither run nor hit back. Not all of them at once, and not all the time.
func may_rob() -> bool:
	## One they know by his ways they leave alone, however he looks.
	if _pattern.get_band() != Pattern.Band.QUIET:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - _robbed < ROBBED_EVERY:
		return false
	if not _respite.take_turn():
		return false
	_robbed = now
	return true


## They have just been through his pockets.
func is_left_alone() -> bool:
	return _respite.is_on()


func _is_known(notice: AirNotice, height: float) -> bool:
	return _clock.total_game_hours >= notice.made + maxf(TAKES[notice.stratum], TAKES[WorldSystems.get_stratum_by_height(height)])


func _look() -> void:
	var now := _clock.total_game_hours
	_notices = _notices.filter(func(notice: AirNotice) -> bool: return not notice.is_over(now))
	if _player == null:
		return
	var height := _player.global_position.y
	var looks: AppearanceSignature = _player.get_appearance()
	var dearest: AirNotice = null
	for level in _on_player.size():
		_on_player[level] = get_price_on(looks, level as WitnessReport.ObservationLevel, height) if not _notices.is_empty() else 0
	if _records.is_shut(_player.get_actor_id()):
		_on_player[WitnessReport.ObservationLevel.IRIS] += FOR_THE_EYE
	var is_new := false
	for notice in _notices:
		if not _is_known(notice, height):
			continue
		is_new = is_new or not notice.is_told
		notice.is_told = true
		if dearest == null or notice.get_price(now) > dearest.get_price(now):
			dearest = notice
	var had_dearest := _dearest != null
	_dearest = dearest
	_show(dearest)
	_news.tell(dearest != null, is_new, get_price_on_player(WitnessReport.ObservationLevel.FACE) > 0)
	if had_dearest and dearest == null:
		dossier_changed.emit()


## Shared snapshot of who the player is and how they stand in the city, used by
## both PlayerHUD's IdentityDossier and VotiveNews's StandingCard.
func get_player_standing() -> Dictionary:
	if _player == null or _records == null:
		return {}
	var who: StringName = _player.get_actor_id()
	var standing := StandingCard.Standing.NOBODY
	var known := AirNotice.Known.SOMEBODY
	var hours := 0.0
	if _dearest != null and _clock != null:
		var now := _clock.total_game_hours
		var looks: AppearanceSignature = _player.get_appearance()
		standing = StandingCard.Standing.NOT_LIKE_HIM
		known = _dearest.get_known()
		hours = _dearest.get_hours_left(now)
		for notice in _notices:
			if _is_known(notice, _player.global_position.y) and notice.fits(looks, WitnessReport.ObservationLevel.FACE) \
					and (standing != StandingCard.Standing.HIM or notice.get_hours_left(now) > hours):
				standing = StandingCard.Standing.HIM
				known = notice.get_known()
				hours = notice.get_hours_left(now)
	var wounds := _player.get_node_or_null(^"WoundsComponent") as WoundsComponent
	var pledges := _player.get_node_or_null(^"PledgesComponent") as PledgesComponent
	var raw_notes: Array[String] = [
		_tips.get_lines() if _tips != null else "",
		_get_debt_line(who),
		pledges.get_line() if pledges != null else "",
	]
	var notes := PackedStringArray()
	for line: String in raw_notes:
		if not line.is_empty():
			notes.append(line)
	return {
		"holder": _records.get_holder(who),
		"tokens": _records.get_credit(who),
		"is_shut": _records.knows_it_is_shut(who),
		"is_bloody": wounds != null and wounds.is_bloody(),
		"standing": standing,
		"known": known,
		"hours": hours,
		"notes": notes,
		"goal": _tips.get_goal() if _tips != null else Vector3.INF,
	}


## Who he is and how he stands, for the card on his Votive.
func _write_card(card: StandingCard) -> void:
	var snap := get_player_standing()
	if snap.is_empty():
		return
	var notes := snap["notes"] as PackedStringArray
	card.write(String(snap["holder"]), int(snap["tokens"]), bool(snap["is_shut"]),
			bool(snap["is_bloody"]), int(snap["standing"]) as StandingCard.Standing,
			int(snap["known"]) as AirNotice.Known, float(snap["hours"]), "\n".join(notes))
	card.point(_player, snap["goal"] as Vector3)


func _get_debt_line(who: StringName) -> String:
	var lent := _records.get_lent(who)
	if lent == 0:
		return ""
	var hours := ceili(absf(_records.get_hours_to_pay(who)))
	return "YOU OWE %d   HALF OF ALL YOU GET   %s" % [lent, "%d H LATE" % hours if _records.is_late(who) else "%d H" % hours]


## His own Votive is telling him something already.
func is_telling() -> bool:
	return _news.is_unfolded()


## On all boards and Votives at once: they ask for these two (vfx/shaders/air_notice.gdshaderinc).
func _show(notice: AirNotice) -> void:
	RenderingServer.global_shader_parameter_set(IS_ON, 1.0 if notice != null else 0.0)
	RenderingServer.global_shader_parameter_set(PRICE, float(notice.get_price(_clock.total_game_hours)) if notice != null else 0.0)
	if notice != null:
		RenderingServer.global_shader_parameter_set(DEED, float(notice.deed))
		RenderingServer.global_shader_parameter_set(KNOWN, float(notice.get_known()))
	var photo: Texture2D = notice.get_texture() if notice != null else null
	if photo == null:
		photo = _nothing
	if photo != _shown:
		_shown = photo
		RenderingServer.global_shader_parameter_set(PHOTO, photo)
	_screens.show_near(_player, notice != null)


func get_save_key() -> StringName:
	return &"on_air"


func get_save_data() -> Dictionary:
	return {"notices": _notices.map(func(notice: AirNotice) -> Dictionary: return notice.to_save_data())}


func load_save_data(data: Dictionary) -> void:
	_settled_at = -INF
	_notices.clear()
	_hunters.clear()
	_to_be_told.clear()
	for entry: Dictionary in data.get("notices", []) as Array:
		_notices.append(AirNotice.from_save_data(entry))
	_look()

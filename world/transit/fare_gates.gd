# =============================================================================
# fare_gates.gd — FareGates: the line across a platform that wants paying.
#
# How one pays is a matter of which way one goes, never of a menu. The glass lanes read
# the eye of whoever steps in, charge it and remember it; one can leap over the glass,
# but it has seen who that was. The barred lane takes a coupon and has no eye, and
# nobody leaps over that. Slipping in behind somebody works in either.
#
# When something bad happens on the platform the lanes stand open for a while and read
# nobody, or people would run into them.
#
# +Z is where one comes from, the lift or the stairs. -Z is the platform.
# =============================================================================
extends Node3D
class_name FareGates

## The player has gone in without paying, over the glass or behind somebody.
signal dodged()

enum Kind { EYE, COUPON, OUT }


class Lane:
	var kind: Kind
	var x: float
	var reader: IrisAccess
	var leaves: Array[MeshInstance3D] = []
	var shutter: CollisionShape3D
	var open: float = 0.0
	## Physics frame until which it is held open.
	var until: int = 0


const COUPON: StringName = &"coupon"
const PITCH: float = 1.26
const WIDE: float = 1.0
const CABINET: Vector3 = Vector3(PITCH - WIDE, 0.92, 1.4)
const CABINET_AT: float = 0.15
## The glass is this high to whoever jumps, and looks a little higher.
const LEAP: float = 0.72
const CAGE: float = 2.1
const BEAM: float = 2.3
## Between the cabinets, from there one is read.
const READ_AT: float = 0.95
## Farther back one has thought better of it.
const STEP_BACK: float = 1.35
## In front of a lane on either side.
const BEFORE: float = 1.15
const OPEN_TIME: float = 0.22
const ALARM: float = 25.0
## Nothing moves here while the player is farther than this.
const NEAR: float = 45.0
const LOOK_TICKS: int = 12
## So many of the crowd have nothing left on their eye and go for the slot.
const REFUSED: float = 0.06

const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")

var _lanes: Array[Lane] = []
var _price: int
var _takes_coupons: bool
var _player: CharacterBody3D = null
var _is_near: bool = false
## Where the player was a tick ago, and what became of being read.
var _player_at: Vector3 = Vector3.INF
var _has_paid: bool = false
var _was_read: bool = false
var _alarm_until: int = 0

## Whether the player has paid for being on the platforms. For whoever asks, see Inspection.
static var has_ticket: bool = false

static var _built: Dictionary[String, MassBuilder] = {}


func _init(price: int, takes_coupons: bool) -> void:
	_price = price
	_takes_coupons = takes_coupons
	name = "FareGates"


func _ready() -> void:
	var walls := StaticBody3D.new()
	walls.name = "Walls"
	walls.collision_layer = CollisionLayers.WALL
	add_child(walls)
	_get_part("frame %s" % _takes_coupons, _build_frame.bind(_takes_coupons)).furnish(self, walls) \
			.visibility_range_end = MetroStation.DETAIL_RANGE
	var kinds: Array[Kind] = [
		Kind.OUT, Kind.OUT, Kind.EYE, Kind.EYE, Kind.COUPON if _takes_coupons else Kind.EYE,
	]
	for i in kinds.size():
		_lanes.append(_add_lane(kinds[i], (i - 2) * PITCH, walls))
	AirScreens.offer(self, Vector3(0.0, 3.5, 0.0))
	if not _takes_coupons:
		for side: float in [-1.0, 1.0]:
			Watchers.offer(self, Watcher.Kind.REED, Transform3D(Basis.IDENTITY, Vector3(side * 2.9, 0.0, 1.9)))
	if _takes_coupons:
		var slot := HoldSpot.new()
		slot.name = "Slot"
		slot.position = Vector3(_lanes[-1].x - 0.42, 0.75, 1.0)
		slot.reach = 1.25
		slot.prompt_label = "COUPON GATE"
		slot.align_stand_offset = Vector3(0.36, 0.0, 0.56)
		slot.play_gesture_on_use = true
		slot.is_wanted = _can_drop_a_coupon
		slot.used.connect(_on_coupon_dropped)
		add_child(slot)
	var registry := get_tree().get_first_node_in_group(
			IncidentRegistry.GROUP_INCIDENT_REGISTRY) as IncidentRegistry
	if registry != null:
		registry.incident_reported.connect(_on_incident_reported)


func _physics_process(delta: float) -> void:
	if (Engine.get_physics_frames() + get_instance_id()) % LOOK_TICKS == 0:
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group(&"player") as CharacterBody3D
		_is_near = _player != null and _player.global_position.distance_to(global_position) < NEAR
	if not _is_near:
		return
	_serve_player()
	for lane in _lanes:
		_move(lane, delta)


# -- Whoever plays --------------------------------------------------------

func _serve_player() -> void:
	var at := global_transform.affine_inverse() * _player.global_position
	var was := _player_at
	_player_at = at
	## Beside the platform one goes by in a train.
	if absf(at.x) > MetroStation.HALF_WIDTH or absf(at.y) > 2.5 or absf(at.z) > 6.0 or absf(at.z - was.z) > 1.0:
		_was_read = false
		return
	var lane := _get_lane(at.x)
	var is_between := lane != null and absf(at.x - lane.x) < WIDE * 0.5
	if at.z > STEP_BACK:
		_was_read = false
	if is_between and at.z > 0.0 and at.z < READ_AT and lane.kind == Kind.EYE and not _is_alarm():
		if not _has_paid and not _was_read:
			_was_read = true
			_has_paid = lane.reader.read(_player) == IrisRecords.Answer.PASS
		if _has_paid:
			_hold_open(lane, 0.5)
	if is_between and at.z < 0.0 and at.z > -READ_AT and lane.kind == Kind.OUT:
		_hold_open(lane, 0.5)
	if was.z > 0.0 and at.z <= 0.0:
		## The barred lane has no eye: whoever slips in there was never here.
		if not _has_paid and not _is_alarm() and (lane == null or lane.kind != Kind.COUPON):
			(lane if lane != null else _lanes[2]).reader.note_unpaid(_player)
		has_ticket = _has_paid
		if not _has_paid:
			dodged.emit()
		_has_paid = false
	elif was.z <= 0.0 and at.z > 0.0:
		IncidentRegistry.say_he_got_off(_player)
		_has_paid = false
		has_ticket = false


func _get_lane(x: float) -> Lane:
	for lane in _lanes:
		if absf(x - lane.x) <= PITCH * 0.5:
			return lane
	return null


func _can_drop_a_coupon() -> bool:
	return not _has_paid and not _is_alarm() and _player_at.z > 0.0 and _get_pocket(_player).get_count(COUPON) > 0


func _on_coupon_dropped(player: CharacterBody3D) -> void:
	if _get_pocket(player).take(COUPON) == null:
		return
	_has_paid = true
	_hold_open(_lanes[-1], 6.0)
	_lanes[-1].reader.say("GO", IrisAccess.GOOD)


static func _get_pocket(player: CharacterBody3D) -> InventoryComponent:
	return player.get_node(^"InventoryComponent") as InventoryComponent


# -- The crowd ------------------------------------------------------------

## Adds the way through to what somebody is about to do. They have to be on the
## platform's side of the line or the other already, and in the terms of the station.
func lead_through(citizen: Citizen, inward: bool) -> void:
	var random := citizen.venue.crowd.random
	var open: Array[int] = []
	for i in _lanes.size():
		var kind := _lanes[i].kind
		if kind == Kind.OUT and not inward or inward and (kind == Kind.EYE and citizen.archetype.pays_by_eye
				or kind == Kind.COUPON and not citizen.archetype.pays_by_eye):
			open.append(i)
	if open.is_empty():
		open.assign([2, 3])
	var i := open[random.randi() % open.size()]
	if _takes_coupons and _lanes[i].kind == Kind.EYE and random.randf() < REFUSED:
		citizen.go(_get_front(i, true)).then(func(who: Citizen) -> void:
			_lanes[i].reader.say("NO TOKENS", IrisAccess.BAD, 1.8)
			if _is_near and who.body != null:
				_lanes[i].reader.trigger_scan(who.body, IrisAccess.BAD))
		citizen.wait(1.8)
		i = _lanes.size() - 1
	citizen.go(_get_front(i, inward)).then(func(who: Citizen) -> void: _let_through(i, who))
	citizen.wait_until(is_open.bind(i)).go(_get_front(i, not inward))


func is_open(i: int) -> bool:
	return not _is_near or _lanes[i].open > 0.6


func _let_through(i: int, who: Citizen = null) -> void:
	_hold_open(_lanes[i], 1.7)
	if _is_near and _lanes[i].kind == Kind.EYE:
		_lanes[i].reader.wave_through(who.body if who != null else null)


func _get_front(i: int, is_outside: bool) -> Vector3:
	return transform * Vector3(_lanes[i].x, 0.0, BEFORE if is_outside else -BEFORE)


# -- What moves -----------------------------------------------------------

func _hold_open(lane: Lane, seconds: float) -> void:
	lane.until = maxi(lane.until, Engine.get_physics_frames() + roundi(seconds * Engine.physics_ticks_per_second))


func _is_alarm() -> bool:
	return Engine.get_physics_frames() < _alarm_until


## A body may go as soon as it is to open; the glass is a moment behind.
func _move(lane: Lane, delta: float) -> void:
	var is_wanted := _is_alarm() or Engine.get_physics_frames() < lane.until \
			or lane.shutter.disabled and _is_taken(lane)
	if lane.shutter.disabled != is_wanted:
		lane.shutter.disabled = is_wanted
	var open := move_toward(lane.open, 1.0 if is_wanted else 0.0, delta / OPEN_TIME)
	if open == lane.open:
		return
	lane.open = open
	var way := 1.0 if lane.kind == Kind.OUT else -1.0
	for i in 2:
		var hand := -1.0 if i == 0 else 1.0
		lane.leaves[i].rotation.y = hand * way * smoothstep(0.0, 1.0, open) * 1.5


func _is_taken(lane: Lane) -> bool:
	var into := global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(Carriage.PASSENGERS):
		var at := into * (node as Node3D).global_position
		if absf(at.z) < 0.6 and absf(at.x - lane.x) < WIDE * 0.6 and absf(at.y) < 1.5:
			return true
	return false


func _on_incident_reported(incident: Incident) -> void:
	if incident.kind == Incident.Kind.THEFT or incident.kind == Incident.Kind.SIGHTING:
		return
	var at := global_transform.affine_inverse() * incident.position
	if absf(at.y) > 3.0 or absf(at.x) > 6.0 or at.z > 8.0 or at.z < -MetroStation.HALF_LENGTH * 2.0:
		return
	_alarm_until = Engine.get_physics_frames() + roundi(ALARM * Engine.physics_ticks_per_second)
	for lane in _lanes:
		lane.reader.say("OPEN", IrisAccess.BAD, ALARM)


# -- What it is built of --------------------------------------------------

func _add_lane(kind: Kind, x: float, walls: StaticBody3D) -> Lane:
	var lane := Lane.new()
	lane.kind = kind
	lane.x = x
	var is_barred := kind == Kind.COUPON
	for hand: int in [-1, 1]:
		var leaf := _get_part("leaf %s %d" % [is_barred, hand], _build_leaf.bind(is_barred, hand)).furnish(self)
		leaf.position = Vector3(x + hand * WIDE * 0.5, 0.0, 0.0)
		leaf.visibility_range_end = 120.0
		lane.leaves.append(leaf)
	lane.shutter = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, CAGE if is_barred else LEAP, 0.08)
	lane.shutter.shape = box
	lane.shutter.position = Vector3(x, box.size.y * 0.5, 0.0)
	walls.add_child(lane.shutter)

	var side := -1.0 if kind == Kind.OUT else 1.0
	var facing := Basis(Vector3.UP, PI if kind == Kind.OUT else 0.0)
	lane.reader = IrisAccess.new()
	lane.reader.price = _price
	lane.reader.tells = kind == Kind.EYE and _takes_coupons
	lane.reader.idle_text = ["EYE   %d" % _price, "COUPON", "OUT"][kind]
	lane.reader.idle_color = [IrisAccess.EYE, IrisAccess.BRASS, Color("d6dee2")][kind]
	if kind == Kind.EYE:
		lane.reader.scanner_offset = Vector3(x - PITCH * 0.5, 1.0, CABINET_AT + CABINET.z * 0.5)
	lane.reader.label = IrisAccess.make_sign("", 0.0021, MetroStation.SIGN_RANGE)
	lane.reader.label.transform = Transform3D(facing, Vector3(x, BEAM + 0.2, side * 0.115))
	lane.reader.add_child(lane.reader.label)
	var lamp := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.8, 0.045, 0.03)
	lamp.mesh = bar
	lamp.position = Vector3(x, BEAM + 0.05, side * 0.11)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visibility_range_end = 120.0
	lane.reader.lamp = lamp
	lane.reader.add_child(lamp)
	add_child(lane.reader)
	return lane


static func _get_part(key: String, build: Callable) -> MassBuilder:
	if not _built.has(key):
		var builder := MassBuilder.new()
		build.call(builder)
		_built[key] = builder
	return _built[key]


static func _build_frame(to: MassBuilder, has_slot: bool) -> void:
	for i in 6:
		var x := (i - 2.5) * PITCH
		var is_barred := has_slot and i >= 4
		to.box(Vector3(CABINET.x, CABINET.y - 0.06, CABINET.z), Vector3(x, CABINET.y * 0.5 - 0.03, CABINET_AT), DARK)
		to.box(Vector3(CABINET.x + 0.02, 0.06, CABINET.z + 0.02), Vector3(x, CABINET.y - 0.03, CABINET_AT), STEEL)
		to.solid(Vector3(CABINET.x, CAGE if is_barred else CABINET.y, CABINET.z),
				Vector3(x, (CAGE if is_barred else CABINET.y) * 0.5, CABINET_AT))
		var front := CABINET_AT + CABINET.z * 0.5
		if i >= 2 and i < (4 if has_slot else 5):
			## What it reads with, at the left hand of whoever comes in.
			to.box(Vector3(0.18, 0.2, 0.05), Vector3(x, 1.0, front - 0.05), DARK)
			to.lamp(Vector3(0.09, 0.09, 0.02), Vector3(x, 1.0, front - 0.02), IrisAccess.EYE, 3.0)
		elif is_barred:
			to.pane(Vector3(0.03, CAGE - CABINET.y, CABINET.z - 0.2), Vector3(x, (CAGE + CABINET.y) * 0.5, CABINET_AT))
			for z: float in [front - 0.05, CABINET_AT - CABINET.z * 0.5 + 0.05]:
				to.box(Vector3(0.07, CAGE - CABINET.y, 0.07), Vector3(x, (CAGE + CABINET.y) * 0.5, z), STEEL)
	if has_slot:
		var slot := Vector3(1.5 * PITCH, 0.98, CABINET_AT + CABINET.z * 0.5 + 0.02)
		to.box(Vector3(0.24, 0.34, 0.1), slot, IrisAccess.BRASS.darkened(0.45))
		to.box(Vector3(0.02, 0.1, 0.02), slot + Vector3(0.0, 0.06, 0.05), DARK)
		to.lamp(Vector3(0.12, 0.02, 0.02), slot + Vector3(0.0, 0.13, 0.05), IrisAccess.BRASS, 3.0)
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.14, BEAM + 0.4, 0.16), Vector3(side * 2.5 * PITCH, (BEAM + 0.4) * 0.5, 0.0), STEEL)
	to.box(Vector3(5.0 * PITCH + 0.24, 0.4, 0.2), Vector3(0.0, BEAM + 0.2, 0.0), DARK)
	## No way in from this side.
	for i in 5:
		var side := 1.0 if i < 2 else -1.0
		to.lamp(Vector3(0.8, 0.045, 0.02), Vector3((i - 2) * PITCH, BEAM + 0.05, side * 0.105), IrisAccess.BAD.darkened(0.35), 1.4)


## Hangs on the cabinet at its `hand`, -1 left.
static func _build_leaf(to: MassBuilder, is_barred: bool, hand: int) -> void:
	var middle := -hand * 0.235
	to.box(Vector3(0.05, CAGE - 0.1 if is_barred else 0.84, 0.05), Vector3(0.0, 1.03 if is_barred else 0.45, 0.0), STEEL)
	if not is_barred:
		to.pane(Vector3(0.44, 0.6, 0.02), Vector3(middle, 0.52, 0.0))
		to.lamp(Vector3(0.44, 0.03, 0.03), Vector3(middle, 0.84, 0.0), IrisAccess.EYE, 1.6)
		return
	for i in 4:
		to.box(Vector3(0.03, CAGE - 0.2, 0.03), Vector3(-hand * (0.11 + i * 0.115), 1.05, 0.0), STEEL.lightened(0.1))
	for y: float in [0.15, 1.05, 1.95]:
		to.box(Vector3(0.46, 0.05, 0.04), Vector3(middle, y, 0.0), IrisAccess.BRASS.darkened(0.3))

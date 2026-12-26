# =============================================================================
# tube_fliers.gd — TubeFliers: everybody else in the tubes.
#
# On either long one a slot goes by every other second. In a slot somebody gets in at one
# stop and out at another, and where they got out somebody else may get in. They all go
# by the same table (TubeWay), so whoever has a slot has it to the end; only the player
# comes when it pleases them, and those next to them make room.
#
# Who has which slot follows from its number, so nothing is kept of those who are not on
# the way. At a stop near the player nobody comes out of thin air: there somebody has to
# step under the bell, and whoever flies out of the mouth lands and walks off (TubeCrowd).
#
# People in there are pictures (FigureRow), laid down with the tube.
# =============================================================================
extends Node3D
class_name TubeFliers

const MIX: CrowdMix = preload("res://data/crowd/transit_mix.tres")
const APART: float = 1.6
## How much of them has somebody in it at the busiest hour, from stop to stop.
const FULL: float = 0.55
## Farther off than this nobody is made out in the glass, metres.
const SEEN: float = 340.0
## Before and behind the player nobody is nearer than this, seconds, and how fast they make
## room, a part of a second in a second.
const ROOM: float = 0.65
const MAKES_ROOM: float = 0.5
const FILLED_EVERY: int = 20
## From the mouth to the deck, seconds.
const LEAPS: float = 0.48
const SWAYS: float = 0.8


## From one stop to another: which pieces, when each begins, and when it all does on the
## clock of the slot, which is at 0 where the long one begins.
class Trip:
	var from: int
	var to: int
	var side: int
	var pieces := PackedInt32Array()
	var begins := PackedFloat32Array()
	var seconds: float = 0.0
	var starts: float


class Flier:
	var citizen: Citizen = null
	var trip: Trip
	## When the slot was where the long one begins, and how much later whoever is in it is.
	var slot: float
	var late: float = 0.0
	var leg: int = 0
	var row: FigureRow = null
	var is_near: bool = false
	## Nobody got in, or not yet.
	var is_empty: bool = false
	var is_promised: bool = false

	func get_start() -> float:
		return slot + late + trip.starts


## Seconds on the clock of the tubes.
var clock: float = 0.0
## Who takes in those who come out of the mouth of a stop, or null.
var greeters: Array[TubeCrowd] = []

var _system: TubeSystem
var _crowd: CrowdSystem = null
var _near: Figures
var _far: Figures
## By side, then by where from and where to in the order one passes them.
var _trips: Array[Dictionary] = [{}, {}]
## Of the pieces of the long ones: which side and when they begin.
var _on_the_way: Dictionary[int, Vector2] = {}
var _longest: float = 0.0
var _next: PackedInt32Array = PackedInt32Array([0, 0])
var _fliers: Array[Flier] = []


func _init(system: TubeSystem) -> void:
	name = "TubeFliers"
	_system = system
	greeters.resize(TubeSystem.PLAN.titles.size())
	for side in 2:
		_plan_trips(side)


func serve(crowd: CrowdSystem) -> void:
	_crowd = crowd
	_near = Figures.new(HoverFleet.WHOLE_MAP, 0.0)
	_far = Figures.new(HoverFleet.WHOLE_MAP, 0.0, true)
	_far.name = "FarFigures"
	add_child(_near)
	add_child(_far)
	## They have been flying all along.
	clock = _longest * 2.0
	for side in 2:
		_next[side] = floori((clock - _longest) / APART)
	_fill()


# -- Who is on the way ---------------------------------------------------------------

func _plan_trips(side: int) -> void:
	var plan := TubeSystem.PLAN
	var row := plan.rows[side]
	var main := row.slice(1, -2)
	var at := 0.0
	for piece in main:
		_on_the_way[piece] = Vector2(side, at)
		at += _system.ways[piece].seconds
	var order := range(plan.titles.size()) if side == 0 else range(plan.titles.size() - 1, -1, -1)
	for a in order.size() - 1:
		var way_in := plan.ways_in[order[a]]
		var branch := row[0]
		for next in plan.next[way_in]:
			if plan.next[next][0] == main[2 * a]:
				branch = next
		for b in range(a + 1, order.size()):
			var trip := Trip.new()
			trip.from = order[a]
			trip.to = order[b]
			trip.side = side
			trip.pieces = PackedInt32Array([way_in, branch]) + main.slice(2 * a, 2 * b - 1)
			trip.pieces.append_array([plan.next[main[2 * b - 2]][-1], plan.ways_out[order[b]]])
			for piece in trip.pieces:
				if piece == main[2 * a]:
					trip.starts = _on_the_way[piece].y - trip.seconds
				trip.begins.append(trip.seconds)
				trip.seconds += _system.ways[piece].seconds
			_trips[side][Vector2i(a, b)] = trip
			_longest = maxf(_longest, trip.seconds)


## Slots that come up, and people in them.
func _fill() -> void:
	const AHEAD: float = 8.0
	for side in 2:
		while _next[side] * APART < clock + AHEAD:
			_man(side, _next[side])
			_next[side] += 1
	for flier: Flier in _fliers.duplicate():
		if clock > flier.get_start() + flier.trip.seconds + LEAPS + 0.5:
			_hide(flier)
			_fliers.erase(flier)


func _man(side: int, number: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(side, number))
	var slot := (number + random.randf_range(0.0, 0.45)) * APART
	var last := TubeSystem.PLAN.titles.size() - 1
	var share := FULL * _crowd.get_share(CrowdSystem.RHYTHM.travellers)
	var a := 0
	while a < last:
		if random.randf() > share:
			a += 1
			continue
		var b := random.randi_range(a + 1, last)
		var flier := Flier.new()
		flier.trip = _trips[side][Vector2i(a, b)]
		flier.slot = slot
		flier.citizen = Citizen.new(MIX.pick(random), random.randi())
		## Whoever is on the way already got in where nobody was looking.
		flier.is_empty = clock < flier.get_start()
		_fliers.append(flier)
		a = b


## The next slot somebody can have who steps under a bell in that many seconds, or null.
func promise(stop: int, after: float, within: float) -> Flier:
	for flier in _fliers:
		var left := flier.get_start() - clock
		if flier.trip.from == stop and flier.is_empty and not flier.is_promised and left > after and left < after + within:
			flier.is_promised = true
			return flier
	return null


## Somebody is under the bell and their time has come.
func take(flier: Flier, citizen: Citizen) -> void:
	flier.citizen = citizen
	flier.late = clock - flier.slot - flier.trip.starts
	flier.is_empty = false
	SoundSystems.play_at(&"tube_takes", _system.bells[flier.trip.from].global_position + Vector3.UP * 2.5)


# -- Where they are -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _crowd == null:
		return
	clock += delta
	if Engine.get_physics_frames() % FILLED_EVERY == 0:
		_fill()
	_make_room(delta)
	for flier: Flier in _fliers:
		var after := clock - flier.get_start()
		if flier.is_empty and not flier.is_promised and after > 0.0 and not _is_watched(flier.trip.from):
			flier.is_empty = false
		elif not flier.is_empty and after > flier.trip.seconds + LEAPS:
			_land(flier)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _crowd == null or camera == null:
		return
	var eye := camera.global_position
	var now := clock - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	for flier in _fliers:
		if flier.is_empty:
			continue
		var trip := flier.trip
		var after := now - flier.get_start()
		if after < 0.0 or after > trip.seconds and greeters[trip.to] == null:
			_hide(flier)
			continue
		while flier.leg < trip.pieces.size() - 1 and after >= trip.begins[flier.leg + 1]:
			flier.leg += 1
		while flier.leg > 0 and after < trip.begins[flier.leg]:
			flier.leg -= 1
		var way := _system.ways[trip.pieces[flier.leg]]
		var at := way.get_at(after - trip.begins[flier.leg])
		var away := way.get_point(at).distance_to(eye)
		if away > SEEN:
			_hide(flier)
			continue
		_show(flier, away < Figures.FAR)
		var place := way.get_place(at)
		var lies := _lay(place, way.get_sway(at) * pow(way.get_speed(at), 2.0), flier.citizen.who)
		if after > trip.seconds:
			lies = _leap(flier, place, after - trip.seconds)
		elif flier.leg == 0:
			lies = _pick_up(flier, lies, after)
		flier.row.put(flier.citizen.slot, lies, _get_move(flier, after),
				fposmod(flier.citizen.who * 0.37, 1.0), Vector2.ZERO, 0.0)


## Head first and face down.
func _lay(place: Transform3D, press: float, who: int) -> Transform3D:
	var ahead := -place.basis.z
	var up := place.basis.y.rotated(ahead, clampf(atan(press / TubeFlight.WEIGHT), -SWAYS, SWAYS) + sin(who) * 0.25)
	return Transform3D(Basis(up.cross(ahead), ahead, -up), place.origin - ahead * TubeFlight.MIDDLE)


## From standing under the bell.
func _pick_up(flier: Flier, lies: Transform3D, after: float) -> Transform3D:
	var part := smoothstep(0.0, TubeFlight.PICKS_UP, after)
	if part >= 1.0:
		return lies
	var stands := Transform3D(Basis(Vector3.UP, _system.bells[flier.trip.from].global_rotation.y + PI), lies.origin)
	stands.origin.y = maxf(stands.origin.y, _system.bells[flier.trip.from].global_position.y)
	return stands.interpolate_with(lies, part)


## Out of the mouth and onto their feet: they do that every day.
func _leap(flier: Flier, mouth: Transform3D, after: float) -> Transform3D:
	var ahead := _get_way_off(flier, mouth)
	var middle := mouth.origin + ahead * (TubeFlight.CLEAR + TubeSystem.LAST_SPEED * after) \
			+ Vector3.UP * (TubeFlight.UP_AND_OUT * after - TubeFlight.WEIGHT * 0.5 * after * after)
	var body := ahead.slerp(Vector3.UP, smoothstep(0.0, 0.36, after))
	var side := Vector3.UP.cross(ahead)
	return Transform3D(Basis(side, body, side.cross(body)), middle - body * TubeFlight.MIDDLE)


## Straight on, or past the player who stands there.
func _get_way_off(flier: Flier, mouth: Transform3D) -> Vector3:
	const WIDTH: float = 1.6
	var ahead := Vector3(-mouth.basis.z.x, 0.0, -mouth.basis.z.z).normalized()
	var to := _crowd.player.global_position - mouth.origin
	var aside := to.dot(mouth.basis.x)
	if absf(to.y) > 4.0 or to.dot(ahead) < 0.0 or to.dot(ahead) > 9.0 or absf(aside) > WIDTH:
		return ahead
	return ahead.rotated(Vector3.UP, 0.3 if aside > 0.0 or aside == 0.0 and flier.citizen.who % 2 == 0 else -0.3)


func _land(flier: Flier) -> void:
	_hide(flier)
	flier.is_empty = true
	flier.is_promised = true
	var greeter := greeters[flier.trip.to]
	if greeter == null or not _is_watched(flier.trip.to):
		return
	var way := _system.ways[flier.trip.pieces[-1]]
	SoundSystems.play_at(&"tube_throws", way.points[-1])
	var stands := _leap(flier, way.get_place(way.length), LEAPS)
	greeter.take_in(flier.citizen, Vector3(stands.origin.x, way.points[-1].y - TubeBuilder.MOUTH, stands.origin.z),
			atan2(stands.basis.z.x, stands.basis.z.z))


## Whether somebody who appears at that stop or vanishes there would be noticed.
func _is_watched(stop: int) -> bool:
	return greeters[stop] != null and not _crowd.is_far(_system.bells[stop].global_position, TubeCrowd.NEAR)


## The player has a slot of their own: those next to it move up or fall back.
func _make_room(delta: float) -> void:
	var flight := _system.flight
	if flight.phase != TubeFlight.Phase.FLYING:
		return
	var there := flight.get_slot(_on_the_way)
	if there.x < 0.0:
		return
	var mine := clock - there.y
	for flier in _fliers:
		if flier.trip.side != int(there.x):
			continue
		var gap := flier.slot + flier.late - mine
		if absf(gap) < ROOM:
			flier.late += (1.0 if gap >= 0.0 else -1.0) * MAKES_ROOM * delta


func _get_move(flier: Flier, after: float) -> StringName:
	var citizen := flier.citizen
	if after > flier.trip.seconds:
		return &"run_fast"
	return citizen.archetype.manner.get_move(PersonManner.Posture.STAND, citizen.who)


func _show(flier: Flier, is_near: bool) -> void:
	if flier.row != null and flier.is_near == is_near:
		return
	_hide(flier)
	flier.is_near = is_near
	flier.row = (_near if is_near else _far).get_row(flier.citizen.look)
	flier.row.take(flier.citizen, flier.citizen.dye)


func _hide(flier: Flier) -> void:
	if flier.row != null:
		flier.row.give_back(flier.citizen)
	flier.row = null

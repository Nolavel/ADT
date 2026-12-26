# =============================================================================
# tube_flight.gd — TubeFlight: the player in the tubes.
#
# Whoever stands still under a bell is read by its eye, and the air takes them: head first
# along the tube, as fast as it lets one through (TubeWay). At a fork one leans to where
# one wants to go, F is out at the next stop. The way out throws one onto the deck. Whoever
# jumps in time lands running, everybody else tumbles.
#
# It is a Carriage without walls, for one: so the camera rides along (see
# flight_camera_component.gd) and everybody else can tell that the player is on the way.
# Its -Z is ahead, its middle is the middle of the tube and of the body.
# =============================================================================
extends Carriage
class_name TubeFlight

enum Phase { WAITING, FLYING, THROWN, TUMBLING }

## From the middle of a bell, metres; slower than that, and for so long: nobody is taken who
## only walks by.
const TAKES_WITHIN: float = 0.85
const STANDS_STILL: float = 1.6
const TAKES_AFTER: float = 0.35
## From the feet to the middle of a body, which is where the tube has it.
const MIDDLE: float = 0.9
## Seconds from standing under the bell to lying in the air.
const PICKS_UP: float = 0.45
const LEANS: float = 0.6
## In a bend the body lies over as far as it would on a bank, and no farther than this.
const BANKS: float = 0.9
const WEIGHT: float = 20.0
## So long before the mouth a jump begins to count, seconds.
const IN_TIME: float = 0.75
const UP_AND_OUT: float = 1.7
## In front of the mouth, clear of the bell.
const CLEAR: float = 0.55
## How a body slides on when it does not land on its feet, metres a second squared, and how
## long it rolls and then gets up.
const SLOWS: float = 11.0
const ROLLS: float = 0.95
const GETS_UP: float = 1.15
## From so far on the signs of a fork are up, seconds.
const TOLD_BEFORE: float = 4.0

var phase: Phase = Phase.WAITING
## 0 to 1: how much of the greatest speed there is.
var pace: float = 0.0
## Which way they mean to go: -1 left, 1 right, 0 whichever.
var wish: int = 0
var wants_out: bool = false

var _system: TubeSystem
var _player: CharacterBody3D
var _rig: PersonRig
var _signs: TubeSigns
## The piece one is in, the one before it, and how long one has been in it.
var _piece: int = -1
var _before: int = -1
var _time: float = 0.0
var _at: float = 0.0
## The piece that ends in the next fork, or in the mouth, and how long it is until then.
var _next: int = -1
var _until: float = INF
var _is_fork: bool = false
var _lean: float = 0.0
## Where the first fork leads whoever does not say.
var _heads: int = 0
var _asked: bool = false
var _stood: float = 0.0
## The body from where it stood into the middle of the tube.
var _picked: float = 0.0
var _off: Vector3
var _stood_as: Transform3D
var _rig_home: Transform3D
var _lands_well: bool = false
var _velocity: Vector3
var _since: float = 0.0
## Where the middle of the body has been since the mouth.
var _trail := PackedVector3Array()

static var _flown: Dictionary[int, TubeFlight] = {}


func _init(system: TubeSystem) -> void:
	name = "TubeFlight"
	_system = system
	room = AABB(Vector3(-1.5, -2.5, -1.5), Vector3(3.0, 4.0, 3.0))
	is_open = false
	process_physics_priority = BEFORE_PASSENGERS


func serve(player: CharacterBody3D) -> void:
	_player = player
	_rig = player.get_node(^"Rig") as PersonRig
	_signs = TubeSigns.new()
	add_child(_signs)


## What a body flies in, through the tube or out of its mouth, or null.
static func flying(body: Node3D) -> TubeFlight:
	return _flown.get(body.get_instance_id()) if body != null else null


func _exit_tree() -> void:
	super._exit_tree()
	if _player != null:
		_flown.erase(_player.get_instance_id())


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	match phase:
		Phase.WAITING:
			_look_who_stands(delta)
		Phase.FLYING:
			_fly(delta)
		Phase.THROWN:
			_fall(delta)
		Phase.TUMBLING:
			_tumble(delta)


# -- Under a bell -----------------------------------------------------------------

func _look_who_stands(delta: float) -> void:
	var over: TubeBell = null
	for bell in _system.bells:
		var off := _player.global_position - bell.global_position
		if absf(off.y) < 1.0 and Vector2(off.x, off.z).length() < TAKES_WITHIN:
			over = bell
	if over == null:
		_asked = false
		_stood = 0.0
		return
	_stood = _stood + delta if _is_ready() else 0.0
	if _asked or _stood < TAKES_AFTER:
		return
	_asked = true
	if over.reader.read(_player) == IrisRecords.Answer.PASS:
		_take(over)


func _is_ready() -> bool:
	return PlayerState.mode == PlayerState.Mode.ON_FOOT and _player.is_movement_enabled() \
			and _player.is_on_floor() and carrying(_player) == null \
			and Vector2(_player.velocity.x, _player.velocity.z).length() < STANDS_STILL


func _take(bell: TubeBell) -> void:
	phase = Phase.FLYING
	_piece = TubeSystem.plan.ways_in[bell.stop]
	_before = -1
	_at = MIDDLE
	_time = _get_way().get_time(_at)
	wish = 0
	wants_out = false
	_lands_well = false
	var yaw: float = _player.get_camera_yaw()
	var looks := Vector3(-sin(yaw), 0.0, -cos(yaw))
	_heads = -1 if looks.dot(_get_way().get_place(_get_way().length).basis.x) < 0.0 else 1
	_player.set_movement_enabled(false)
	_picked = 0.0
	_rig_home = _rig.transform
	_stood_as = _rig.global_transform
	_off = _player.global_position - _get_feet(_get_way().get_place(_at))
	place_at(_get_way().get_place(_at))
	admit(_player)
	_flown[_player.get_instance_id()] = self
	_trail.clear()
	_pose(&"flying")
	InputSystems.claim_interact(self)
	SoundSystems.play_at(&"tube_takes", bell.global_position + Vector3.UP * 2.4)


# -- On the way ----------------------------------------------------------------------

## F: out at the next stop, or on after all.
func on_interact_claimed() -> void:
	if phase == Phase.FLYING:
		wants_out = not wants_out


func _fly(delta: float) -> void:
	var axis := InputSystems.get_move_axis().x
	_time += delta
	while _time > _get_way().seconds:
		var next := get_next(_piece)
		if next < 0:
			_let_go_of_flier()
			return
		_time -= _get_way().seconds
		if TubeSystem.plan.next[_piece].size() > 1:
			wish = 0
		_before = _piece
		_piece = next
	var way := _get_way()
	_at = way.get_at(_time)
	pace = way.get_speed(_at) / TubePlan.FASTEST
	_look_ahead()
	if absf(axis) > 0.4 and _is_fork and _until < TOLD_BEFORE:
		wish = signi(roundi(axis))
	if not _is_fork and _until < IN_TIME and InputSystems.is_jump_just_pressed():
		_lands_well = true
	var place := way.get_place(_at)
	move_to(place)
	if carrying(_player) != self:
		_lose_flier()
		return
	_lie(place, way.get_sway(_at) * pow(way.get_speed(_at), 2.0), axis, delta)
	_tell(delta)


## What comes next, a fork or the mouth, at the end of which piece and in how many seconds.
func _look_ahead() -> void:
	_next = _piece
	_until = _get_way().seconds - _time
	while TubeSystem.plan.next[_next].size() == 1:
		_next = TubeSystem.plan.next[_next][0]
		_until += _system.ways[_next].seconds
	_is_fork = not TubeSystem.plan.next[_next].is_empty()


## Where one goes on from a piece the way one leans now, or -1 at the mouth.
func get_next(piece: int) -> int:
	var next := TubeSystem.plan.next[piece]
	if next.size() < 2:
		return next[0] if next.size() == 1 else -1
	var sides := _system.get_sides(piece)
	if TubeSystem.plan.ways_in.has(piece):
		return sides[0 if (wish if wish != 0 else _heads) < 0 else 1]
	if wish != 0:
		return sides[0 if wish < 0 else 1]
	return next[1 if wants_out and _system.is_way_out(next[1]) else 0]


## The middle of the tube so many metres ahead of the flier, or behind; out of the mouth,
## where the body has been and where it is going.
func look(ahead: float) -> Transform3D:
	if phase == Phase.THROWN:
		return _look_out_there(ahead)
	var at := _at + ahead
	var way := _get_way()
	if at < 0.0:
		return _system.ways[_before].get_place(_system.ways[_before].length + at) if _before >= 0 else way.get_place(0.0)
	if at <= way.length:
		return way.get_place(at)
	var next := get_next(_piece)
	if next >= 0:
		return _system.ways[next].get_place(minf(at - way.length, _system.ways[next].length))
	var mouth := way.get_place(way.length)
	return mouth.translated(-mouth.basis.z * (at - way.length))


## When the player is at the beginning of the piece they are in and of those they come to up
## to the next fork, on a clock that says `now` (TubeFliers).
func get_times(now: float) -> Dictionary[int, float]:
	var piece := _piece
	var times: Dictionary[int, float] = {piece: now - _time}
	while true:
		var next := get_next(piece)
		if next < 0:
			return times
		times[next] = times[piece] + _system.ways[piece].seconds
		if TubeSystem.plan.next[next].size() != 1:
			return times
		piece = next
	return times


func _look_out_there(ahead: float) -> Transform3D:
	var faces := Basis(Vector3.UP, _player.rotation.y + PI)
	if ahead >= 0.0:
		return Transform3D(faces, _trail[-1] - faces.z * ahead + Vector3.DOWN * minf(ahead * 0.12, 0.7))
	var left := -ahead
	for i in range(_trail.size() - 1, 0, -1):
		var step := _trail[i].distance_to(_trail[i - 1])
		if step >= left:
			return Transform3D(faces, _trail[i].move_toward(_trail[i - 1], left))
		left -= step
	return Transform3D(faces, _get_way().get_point(_get_way().length - left))


## How far over the player lies, radians.
func get_bank() -> float:
	return _lean


func _get_way() -> TubeWay:
	return _system.ways[_piece]


func _get_feet(place: Transform3D) -> Vector3:
	return place.origin + Vector3.DOWN * MIDDLE


## Head first and face down, over to the side one leans to and the tube bends to.
func _lie(place: Transform3D, press: float, axis: float, delta: float) -> void:
	_picked = minf(_picked + delta / PICKS_UP, 1.0)
	var part := smoothstep(0.0, 1.0, _picked)
	_player.global_position = _get_feet(place) + _off * (1.0 - part)
	_lean = lerpf(_lean, clampf(atan(press / WEIGHT), -BANKS, BANKS) + axis * LEANS, Smoothing.damp_factor(6.0, delta))
	var ahead := -place.basis.z
	var up := place.basis.y.rotated(ahead, _lean)
	var lies := Transform3D(Basis(up.cross(ahead), ahead, -up), place.origin - ahead * MIDDLE)
	var stood := Transform3D(_stood_as.basis.orthonormalized(),
			_stood_as.origin + place.origin - _get_way().points[0] - Vector3.UP * MIDDLE)
	_put_rig(stood.interpolate_with(lies, part) if part < 1.0 else lies)


func _put_rig(place: Transform3D) -> void:
	_rig.global_transform = place * Transform3D(Basis.from_scale(_rig_home.basis.get_scale()), Vector3.ZERO)


## What there is to choose, and what the keys do.
func _tell(delta: float) -> void:
	if not _is_fork:
		_signs.show_landing(TubeSystem.plan.titles[_system.get_way_out(_next)], _until, _lands_well)
	elif _until < TOLD_BEFORE:
		var sides := _system.get_sides(_next)
		_signs.show_fork(_system.get_name_of(sides[0]), _system.get_name_of(sides[1]),
				-1 if get_next(_next) == sides[0] else 1)
	else:
		_signs.show_way(_system.get_stops_ahead(_next)[0], wants_out)
	_signs.fade(delta)


## Arrested, or home by the console: somebody has put the player somewhere else.
func _lose_flier() -> void:
	_player.set_movement_enabled(not _is_dead())
	_finish()


func _is_dead() -> bool:
	return (_player.get_node(^"AnimationComponent") as PlayerAnimationComponent).is_dead()


# -- Out of the mouth ------------------------------------------------------------------

func _let_go_of_flier() -> void:
	var mouth := _get_way().get_place(_get_way().length)
	var ahead := -mouth.basis.z
	release(_player)
	_player.global_position = _get_feet(mouth) + ahead * CLEAR
	_player.rotation.y = atan2(ahead.x, ahead.z)
	_velocity = Vector3(ahead.x, 0.0, ahead.z).normalized() * TubePlan.LAST_SPEED + Vector3.UP * UP_AND_OUT
	InputSystems.release_interact(self)
	_signs.clear()
	_since = 0.0
	_trail = PackedVector3Array([mouth.origin, mouth.origin + ahead * CLEAR])
	phase = Phase.THROWN
	SoundSystems.play_at(&"tube_throws", mouth.origin)


func _fall(delta: float) -> void:
	const LONGEST: float = 3.0
	const TURNS_UP: float = 0.4
	_since += delta
	if InputSystems.is_jump_just_pressed():
		_lands_well = true
	_velocity += Vector3.DOWN * WEIGHT * delta
	_slide()
	var ahead := Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	var middle := _player.global_position + Vector3.UP * MIDDLE
	_trail.append(middle)
	var part := smoothstep(0.0, TURNS_UP, _since) if _lands_well else 0.0
	var flies := (ahead + Vector3.UP * (0.35 - 1.6 * _since)).normalized()
	var turned := flies.slerp(Vector3.UP, part)
	var side := Vector3.UP.cross(ahead)
	_put_rig(Transform3D(Basis(side, turned, side.cross(turned)), middle - turned * MIDDLE))
	if _lands_well:
		_pose(&"landing")
	if not _player.is_on_floor() and _since < LONGEST:
		return
	if _is_dead():
		_finish()
		return
	if _lands_well or _since >= LONGEST:
		_give_back(minf(_player.run_speed, TubePlan.LAST_SPEED))
		return
	_since = 0.0
	_flown.erase(_player.get_instance_id())
	phase = Phase.TUMBLING
	_pose(&"tumbling")
	SoundSystems.play_at(&"npc_hit", _player.global_position)


func _tumble(delta: float) -> void:
	_since += delta
	var flat := Vector3(_velocity.x, 0.0, _velocity.z).move_toward(Vector3.ZERO, SLOWS * delta)
	_velocity = Vector3(flat.x, _velocity.y - WEIGHT * delta, flat.z)
	_slide()
	_rig.transform = _rig_home
	if _since > ROLLS:
		_pose(&"scrambling_up")
	if _since > ROLLS + GETS_UP:
		_give_back(0.0)


func _slide() -> void:
	_player.velocity = _velocity
	_player.move_and_slide()
	_velocity = _player.velocity


## On one's own feet again, and still as fast as that.
func _give_back(speed: float) -> void:
	_player.set_movement_enabled(true)
	_player.speed = speed
	_player.velocity = Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y)) * speed
	_finish()


func _finish() -> void:
	phase = Phase.WAITING
	_flown.erase(_player.get_instance_id())
	pace = 0.0
	## Not at once again: whoever has landed under a bell steps out from under it first.
	_asked = true
	_rig.transform = _rig_home
	_pose(&"")
	_signs.clear()
	InputSystems.release_interact(self)
	place_at(global_transform)


func _pose(what: StringName) -> void:
	(_player.get_node(^"AnimationComponent") as PlayerAnimationComponent).carry_as(what)

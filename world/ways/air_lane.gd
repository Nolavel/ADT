# =============================================================================
# air_lane.gd — AirLane: one direction of an Airway and who flies there.
#
# Everything is measured in metres along the lane, the way it goes. It never ends:
# an airway is a ring. Hovers stay in the order of the lane: nobody overtakes.
# =============================================================================
extends RefCounted
class_name AirLane

## What one bears to the side in a bend, m/s², sitting in a car and standing in a bus,
## and how hard one brakes before it.
const SIDE_PUSH: float = 5.0
const SIDE_PUSH_STANDING: float = 2.0
const BRAKING: float = 2.0
const MOST_BANK: float = 0.55

var airway: Airway
## 1 along the airway, -1 against it.
var way: int
var aside: float
var length: float
## By place in the lane; the one in front of users[i] is users[i + 1].
var users: Array[Flyer] = []
## Whoever else is in the way: somebody's car. Metres along, refreshed by AirTraffic.
var obstacles: PackedFloat32Array = PackedFloat32Array()

## By point of the airway: how sharply it bends to the right there, 1 / radius, and
## how fast one may be with that ahead.
var _bends: PackedFloat32Array = PackedFloat32Array()
var _limits: PackedFloat32Array = PackedFloat32Array()


func _init(on_airway: Airway, direction: int) -> void:
	airway = on_airway
	way = direction
	aside = airway.lane_aside
	length = airway.get_length()
	_measure_bends()


## -Z is the way the lane goes. `shift` is metres farther to the right.
func place(at: float, shift: float = 0.0, up: float = 0.0) -> Transform3D:
	var along := at if way > 0 else length - at
	var on_airway := airway.place(along, way * (aside + shift), up)
	if way < 0:
		on_airway.basis = Basis(-on_airway.basis.x, on_airway.basis.y, -on_airway.basis.z)
	return on_airway


## Metres along the lane of a place given along the airway.
func get_at(along: float) -> float:
	return fposmod(along if way > 0 else length - along, length)


func get_distance(from: float, to: float) -> float:
	return fposmod(to - from, length)


## How fast one may be there, for the bends ahead.
func get_limit(at: float) -> float:
	return _limits[_get_point(at)]


## Radians somebody that fast leans to the right.
func get_bank(at: float, speed: float) -> float:
	var along := (at if way > 0 else length - at) / length * _bends.size()
	var i := posmod(int(along), _bends.size())
	var bend := lerpf(_bends[i], _bends[(i + 1) % _bends.size()], along - floorf(along))
	return clampf(speed * speed * bend / 9.8, -MOST_BANK, MOST_BANK)


func add(user: Flyer) -> void:
	user.lane = self
	users.append(user)
	sort()


func sort() -> void:
	users.sort_custom(func(a: Flyer, b: Flyer) -> bool: return a.at < b.at)


## Whoever is farther than `near` metres from `eye`, along the lane, takes its turns
## less often and longer ones.
func tick(delta: float, eye: float = 0.0, near: float = INF) -> void:
	const TURNS: int = 8
	var turn := Engine.get_physics_frames() % TURNS
	var is_out_of_order := false
	for i in users.size():
		var share := delta
		if get_distance(eye, users[i].at) > near and get_distance(users[i].at, eye) > near:
			if i % TURNS != turn:
				continue
			share *= TURNS
		users[i].tick(share, users[(i + 1) % users.size()] if users.size() > 1 else null)
		is_out_of_order = is_out_of_order or i > 0 and users[i].at < users[i - 1].at
	if is_out_of_order:
		sort()


## From the front of `user` to the nearest obstacle ahead, INF when the way is free.
func get_obstacle_ahead(user: Flyer) -> float:
	var nearest := INF
	for at in obstacles:
		var ahead := get_distance(user.at, at)
		if ahead < 60.0:
			nearest = minf(nearest, ahead - user.length * 0.5)
	return nearest


func _get_point(at: float) -> int:
	var along := at if way > 0 else length - at
	return posmod(roundi(along / length * _limits.size()), _limits.size())


func _measure_bends() -> void:
	var points := airway.points
	var count := points.size()
	var most := SIDE_PUSH_STANDING if airway.buses > 0 else SIDE_PUSH
	for i in count:
		var before := points[i] - points[posmod(i - 1, count)]
		var after := points[(i + 1) % count] - points[i]
		var turn := Vector2(before.x, before.z).angle_to(Vector2(after.x, after.z))
		## On the map X to Z is to the right.
		_bends.append(way * turn / maxf((before.length() + after.length()) * 0.5, 0.1))
		_limits.append(sqrt(most / maxf(absf(_bends[i]), 0.0001)))
	## Twice round against the way one flies: slower before a bend, not in it.
	var step := length / count
	for k in count * 2:
		var i := posmod(-k * way, count)
		var ahead := posmod(i + way, count)
		_limits[i] = minf(_limits[i], sqrt(_limits[ahead] * _limits[ahead] + 2.0 * BRAKING * step))

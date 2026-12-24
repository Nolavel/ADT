# =============================================================================
# road_user.gd — RoadUser: a vehicle that keeps its lane and its distance.
#
# Follows the Intelligent Driver Model (Treiber, Hennecke, Helbing 2000), the one
# SUMO and most traffic simulators offer: accelerate towards the wanted speed,
# less the nearer the one in front and the faster one closes in. Queues, waves and
# a smooth stop behind a pedestrian all come out of that one formula.
#
# Here is only where the vehicle is. What one sees is a MultiMesh, what one bumps
# into is lent near the player (StreetTraffic).
# =============================================================================
extends RefCounted
class_name RoadUser

## Between two bumpers when everything stands, metres.
const LEAST_GAP: float = 2.8
## Seconds kept behind the one in front.
const HEADWAY: float = 1.3
## How far ahead of a red light, so to speak, one starts to care.
const NOTHING_AHEAD: float = 1000.0
## It takes this many metres of road to get back into the middle of the lane.
const DRIFT_LENGTH: float = 22.0

var lane: TrafficLane
## Middle of the vehicle, metres along the lane.
var at: float = 0.0
var speed: float = 0.0
var length: float = 4.8
var wanted_speed: float = 13.0
var acceleration: float = 1.6
var braking: float = 2.2
## Metres to the right of the middle of the lane.
var shift: float = 0.0
## What StreetTraffic draws it with.
var kind: int = 0
var livery: Color = Color.WHITE
## Which one of the MultiMesh of its kind it is.
var instance: int = 0
## Nobody drives it at this hour.
var is_in_garage: bool = false
## The solid body lent to it, or null.
var body: Node3D = null
## Where it stood beside its lane when it came back to it, and how much of that is
## left.
var _drift: Transform3D
var _drift_left: float = 0.0


func tick(delta: float, leader: RoadUser) -> void:
	drive(delta, get_gap(leader), leader.speed if leader != null else wanted_speed, wanted_speed)


## Metres of free road ahead. Whoever stands in the way counts as standing there.
func get_gap(leader: RoadUser) -> float:
	if leader == null or leader == self:
		return NOTHING_AHEAD
	return lane.get_distance(at, leader.at) - (length + leader.length) * 0.5


func drive(delta: float, gap: float, leader_speed: float, limit: float) -> void:
	var obstacle := lane.get_obstacle_ahead(self)
	if obstacle < gap:
		gap = obstacle
		leader_speed = 0.0
	var closing := speed - leader_speed
	var wanted_gap := LEAST_GAP + maxf(0.0,
			speed * HEADWAY + speed * closing / (2.0 * sqrt(acceleration * braking)))
	var crowding := wanted_gap / maxf(gap, 0.1)
	var push := acceleration * (1.0 - pow(speed / maxf(limit, 0.1), 4.0) - crowding * crowding)
	speed = maxf(speed + clampf(push, -9.0, acceleration) * delta, 0.0)
	at = fposmod(at + speed * delta, lane.length)
	_drift_left = maxf(_drift_left - speed * delta / DRIFT_LENGTH, 0.0)


func place(behind: float = 0.0) -> Transform3D:
	var in_lane := lane.place(at - behind, shift)
	if _drift_left <= 0.0:
		return in_lane
	return in_lane * Transform3D.IDENTITY.interpolate_with(_drift, smoothstep(0.0, 1.0, _drift_left))


## Back into the lane from where it stands: it finds the middle on the way.
func join(new_lane: TrafficLane, from: Transform3D) -> void:
	lane = new_lane
	at = lane.get_at(lane.street.find(from.origin))
	speed = 0.0
	shift = 0.0
	_drift = lane.place(at).affine_inverse() * from
	_drift_left = 1.0
	lane.add(self)

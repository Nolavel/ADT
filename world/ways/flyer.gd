# =============================================================================
# flyer.gd — Flyer: a hover that keeps its lane and its distance.
#
# Follows the Intelligent Driver Model (Treiber, Hennecke, Helbing 2000), the one
# SUMO and most traffic simulators offer: accelerate towards the wanted speed,
# less the nearer the one in front and the faster one closes in. Queues, waves and
# a smooth stop behind somebody all come out of that one formula.
#
# Here is only where the hover is. What one sees is a MultiMesh, what one bumps into is
# lent near the player (AirTraffic).
# =============================================================================
extends RefCounted
class_name Flyer

## Between two bumpers when everything stands, metres.
const LEAST_GAP: float = 4.0
## Seconds kept behind the one in front.
const HEADWAY: float = 1.3
const NOTHING_AHEAD: float = 1000.0
## Up and down on the air, metres, and how long such a wave is.
const SWELL: float = 0.22
const SWELL_LENGTH: float = 85.0

var lane: AirLane
## Middle of the hover, metres along the lane.
var at: float = 0.0
var speed: float = 0.0
var length: float = 4.8
var wanted_speed: float = 13.0
var acceleration: float = 1.6
var braking: float = 2.2
## How much of the lean into a bend it takes. People stand in a bus.
var leaning: float = 1.0
## Metres to the right of the middle of the lane, and below it.
var shift: float = 0.0
var drop: float = 0.0
## What AirTraffic draws it with.
var kind: int = 0
var livery: Color = Color.WHITE
## Which one of the MultiMesh it is, whether it is drawn in every frame, and whether in
## full.
var instance: int = 0
var is_near: bool = false
var is_close: bool = false
## Nobody flies it at this hour.
var is_in_garage: bool = false
## The solid body lent to it, or null.
var body: Node3D = null


func tick(delta: float, leader: Flyer) -> void:
	drive(delta, get_gap(leader), leader.speed if leader != null else wanted_speed, wanted_speed)


## Metres of free air ahead. Whoever stands in the way counts as standing there.
func get_gap(leader: Flyer) -> float:
	if leader == null or leader == self:
		return NOTHING_AHEAD
	return lane.get_distance(at, leader.at) - (length + leader.length) * 0.5


func drive(delta: float, gap: float, leader_speed: float, limit: float) -> void:
	var obstacle := lane.get_obstacle_ahead(self)
	if obstacle < gap:
		gap = obstacle
		leader_speed = 0.0
	limit = minf(limit, lane.get_limit(at))
	var closing := speed - leader_speed
	var wanted_gap := LEAST_GAP + maxf(0.0,
			speed * HEADWAY + speed * closing / (2.0 * sqrt(acceleration * braking)))
	var crowding := wanted_gap / maxf(gap, 0.1)
	var push := acceleration * (1.0 - pow(speed / maxf(limit, 0.1), 4.0) - crowding * crowding)
	speed = maxf(speed + clampf(push, -9.0, acceleration) * delta, 0.0)
	at = fposmod(at + speed * delta, lane.length)


func place(behind: float = 0.0) -> Transform3D:
	var swell := sin((at - behind) / SWELL_LENGTH * TAU + instance * 1.7) * SWELL
	return _lean(lane.place(at - behind, shift, swell - drop))


## Into the bend.
func _lean(flat: Transform3D) -> Transform3D:
	var bank := lane.get_bank(at, speed) * leaning
	if absf(bank) > 0.004:
		flat.basis = flat.basis.rotated(flat.basis.z.normalized(), -bank)
	return flat

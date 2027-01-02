# =============================================================================
# low_pass.gd — LowPass: somebody in a hurry who leaves the lane and cuts across low over people's heads.
#
# Down, over one point, and up again: a straight line on the map. Gusts looks for one that hits nothing
# (is_free()), a line a tick, and flies it.
# =============================================================================
extends RefCounted
class_name LowPass

## So far before and behind the point it is lowest over, metres.
const RUN: float = 150.0
## How steeply it comes down and how short it turns up again: over a deck gently, between houses like a bird.
const DIVES: Array[Vector2] = [Vector2(0.28, 9.0), Vector2(0.48, 9.0), Vector2(0.75, 11.0)]
const SPEED: float = 36.0
## Over the floor at the lowest, tried one after the other. A stall with its roof is 2.7 high.
const CLEARS: Array[float] = [4.6, 6.0, 7.6]
const HEADINGS: int = 12
## What has to fit through, and in how many pieces the line is tried.
const GIRTH: float = 1.9
const PIECES: int = 24
const KINDS: Array[HoverShapes.Kind] = [HoverShapes.Kind.CAR, HoverShapes.Kind.VAN]

## The floor under its lowest point, and which way it goes, flat.
var over: Vector3
var dir: Vector3
var clears: float
var dive: Vector2
var kind: HoverShapes.Kind = KINDS.pick_random()
var livery: Color
## Metres from the lowest point, negative on the way down.
var at: float = -RUN


func _init(over_point: Vector3, heading: float, how_high: float, how_steep: Vector2) -> void:
	over = over_point
	dir = Vector3(sin(heading), 0.0, cos(heading))
	clears = how_high
	dive = how_steep
	livery = HoverShapes.get_livery(randi(), false).srgb_to_linear()


func get_point(along: float) -> Vector3:
	return over + dir * along + Vector3.UP * (clears + Vector2(along * dive.x, dive.y).length() - dive.y)


## -Z ahead, as everything that flies.
func get_place(along: float) -> Transform3D:
	var ahead := get_point(along + 0.5) - get_point(along - 0.5)
	return Transform3D(Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.BACK, sin(along * 0.05) * 0.22), get_point(along))


func get_velocity() -> Vector3:
	return (get_point(at + 0.5) - get_point(at - 0.5)).normalized() * SPEED


## Seconds until it is over the point, negative afterwards.
func get_time_left() -> float:
	return -at / SPEED


func is_gone() -> bool:
	return at > RUN


func is_free(space: PhysicsDirectSpaceState3D) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = GIRTH
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
	## From the middle outwards: it is down here that something stands in the way.
	for i in PIECES / 2:
		for side: float in [-1.0, 1.0]:
			var from := get_point(side * RUN * 2.0 * i / PIECES) + Vector3.UP * GIRTH * 0.5
			query.transform = Transform3D(Basis.IDENTITY, from)
			query.motion = get_point(side * RUN * 2.0 * (i + 1) / PIECES) + Vector3.UP * GIRTH * 0.5 - from
			if space.cast_motion(query)[0] < 1.0:
				return false
	return true

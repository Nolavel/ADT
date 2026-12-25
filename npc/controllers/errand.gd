# =============================================================================
# errand.gd — Errand: what somebody is out to do, as far as their body has to know.
#
# IdleNPCController walks it instead of strolling about, as long as nothing happens:
# incidents, a drawn weapon and being knocked down come first, and the errand is
# taken up again after them. Whoever hands out errands (the crowd: Citizen) says
# where to; how to get there is the controller's and NavigationComponent's.
# =============================================================================
extends RefCounted
class_name Errand


## False while standing about, sitting, waiting.
func is_walking() -> bool:
	return false


## Where the body should get to. May move: a seat in a bus does.
func get_goal() -> Vector3:
	return Vector3.ZERO


## Metres a second.
func get_pace() -> float:
	return 1.3


## Flat, less than a step: to get round somebody without leaving the way.
func get_sidestep() -> Vector3:
	return Vector3.ZERO


## Somebody pushes past: metres a second, flat, or ZERO. One moves without turning
## round.
func get_shove() -> Vector3:
	return Vector3.ZERO


## Whether the navmesh knows the way. It knows the ground, not a platform or a room
## that moves; there the points of the errand lead round things by themselves.
func is_on_ground() -> bool:
	return true


## What to turn to while standing, INF for nothing.
func get_focus() -> Vector3:
	return Vector3.INF


## How one stands about.
func get_posture() -> PersonManner.Posture:
	return PersonManner.Posture.STAND


## Where to get away to from there, INF to run wherever there is room.
func get_refuge(_threat: Vector3) -> Vector3:
	return Vector3.INF

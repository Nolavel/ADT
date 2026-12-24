# =============================================================================
# crowd_venue.gd — CrowdVenue: a place where people of the crowd are.
#
# A pavement, a stop, a platform, a car. It decides who is there and what they do
# next; how they do it is up to them (Citizen).
# =============================================================================
extends RefCounted
class_name CrowdVenue

var crowd: CrowdSystem
var people: Array[Citizen] = []


func _init(of_crowd: CrowdSystem) -> void:
	crowd = of_crowd


## People come and go. A few times a second.
func look_after(_now: float) -> void:
	pass


## Somebody has nothing left to do: gives them steps, or none to let them stand.
func direct(_citizen: Citizen, _now: float) -> void:
	pass


## Somebody was frightened or knocked over and is on their feet again, anywhere.
func find_way_back(citizen: Citizen, now: float) -> void:
	direct(citizen, now)


## Whether the navmesh knows the ground here.
func is_on_ground() -> bool:
	return false


## Where to run to from there, INF for anywhere.
func get_refuge(_citizen: Citizen, _threat: Vector3) -> Vector3:
	return Vector3.INF


func welcome(citizen: Citizen) -> void:
	if citizen.venue != null:
		citizen.venue.people.erase(citizen)
	citizen.venue = self
	people.append(citizen)


func dismiss_all() -> void:
	for citizen: Citizen in people.duplicate():
		crowd.dismiss(citizen)

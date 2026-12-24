# =============================================================================
# traffic_lane.gd — TrafficLane: one direction of a street and who drives there.
#
# Everything is measured in metres along the lane, the way it goes. On a ring it
# never ends. Vehicles stay in the order of the lane: nobody overtakes.
# =============================================================================
extends RefCounted
class_name TrafficLane

var street: StreetLine
## 1 along the street, -1 against it. Both keep to the right.
var way: int
var aside: float
var length: float
## By place in the lane; the one in front of users[i] is users[i + 1].
var users: Array[RoadUser] = []
## Whoever else is in the way: people, a parked car. Metres along, refreshed by
## StreetTraffic.
var obstacles: PackedFloat32Array = PackedFloat32Array()


func _init(on_street: StreetLine, direction: int) -> void:
	street = on_street
	way = direction
	aside = street.road_half * 0.5
	length = street.get_length()


## -Z is the way the lane goes. `shift` is metres farther to the right.
func place(at: float, shift: float = 0.0, up: float = 0.0) -> Transform3D:
	var along := at if way > 0 else length - at
	var on_street := street.place(along, way * (aside + shift), up)
	if way < 0:
		on_street.basis = Basis(-on_street.basis.x, on_street.basis.y, -on_street.basis.z)
	return on_street


## Metres along the lane of a place given along the street.
func get_at(along: float) -> float:
	return fposmod(along if way > 0 else length - along, length)


func get_distance(from: float, to: float) -> float:
	return fposmod(to - from, length)


func add(user: RoadUser) -> void:
	user.lane = self
	users.append(user)
	sort()


func sort() -> void:
	users.sort_custom(func(a: RoadUser, b: RoadUser) -> bool: return a.at < b.at)


func tick(delta: float) -> void:
	var is_out_of_order := false
	for i in users.size():
		users[i].tick(delta, users[(i + 1) % users.size()] if users.size() > 1 else null)
		is_out_of_order = is_out_of_order or i > 0 and users[i].at < users[i - 1].at
	if is_out_of_order:
		sort()


## From the front of `user` to the nearest obstacle ahead, INF when the way is free.
func get_obstacle_ahead(user: RoadUser) -> float:
	var nearest := INF
	for at in obstacles:
		var ahead := get_distance(user.at, at)
		if ahead < 60.0:
			nearest = minf(nearest, ahead - user.length * 0.5)
	return nearest

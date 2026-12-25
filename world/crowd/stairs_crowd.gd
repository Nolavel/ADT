# =============================================================================
# stairs_crowd.gd — StairsCrowd: people between the street and a station with stairs.
#
# From the pavement up the walk that branches off it, up the stairs, and the other
# way. On the pavement they belong to its Promenade.
# =============================================================================
extends WayOut
class_name StairsCrowd

## Out of the middle of the walk, to one's right.
const ASIDE: float = 1.1

var _promenade: Promenade
var _platform: PlatformCrowd
var _walk: StreetLine
## Metres along the walk where the stairs come down beside it.
var _branch: float


func _init(of_crowd: CrowdSystem, platform: PlatformCrowd, walk: StreetLine, promenade: Promenade) -> void:
	super._init(of_crowd)
	_platform = platform
	_walk = walk
	_promenade = promenade
	_branch = walk.find(_get_foot())


func send_somebody_up() -> void:
	_promenade.expect_turn_off(_walk.get_point(_walk.get_length()), _go_up)


func take_down(citizen: Citizen) -> void:
	welcome(citizen)
	var station := _platform.station
	var aside := -crowd.random.randf_range(0.4, 1.5)
	citizen.go(Vector3(aside, 0.0, MetroStation.HALF_LENGTH + 0.1))
	citizen.go(station.stairs_foot + Vector3(aside, 0.0, 0.3)).enter(null)
	citizen.go(_walk.place(_branch, _get_foot_side() * 2.0).origin)
	_follow_walk(citizen, _branch, _walk.get_length(), 1.0)
	citizen.then(func(who: Citizen) -> void: _promenade.take_over(who))


func find_way_back(citizen: Citizen, now: float) -> void:
	crowd.take_in_stray(citizen, now)


func _go_up(citizen: Citizen) -> void:
	welcome(citizen)
	var aside := -crowd.random.randf_range(0.4, 1.5)
	_follow_walk(citizen, _walk.get_length(), _branch, -1.0)
	citizen.go(_walk.place(_branch, _get_foot_side() * 2.0).origin)
	citizen.enter(_platform.station)
	citizen.go(_platform.station.stairs_foot + Vector3(-aside, 0.0, 0.3))
	citizen.go(Vector3(-aside, 0.0, MetroStation.HALF_LENGTH + 0.1))
	citizen.then(func(who: Citizen) -> void: _platform.enter_from(who))


func _follow_walk(citizen: Citizen, from: float, to: float, way: float) -> void:
	var at := from
	while absf(to - at) > 7.0:
		at += way * 6.0
		citizen.go(_walk.place(at, way * ASIDE).origin)
	citizen.go(_walk.place(to, way * ASIDE).origin)


func _get_foot() -> Vector3:
	return _platform.station.global_transform * _platform.station.stairs_foot


func _get_foot_side() -> float:
	return signf((_walk.place(_walk.find(_get_foot())).affine_inverse() * _get_foot()).x)

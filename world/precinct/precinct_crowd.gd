# =============================================================================
# precinct_crowd.gd — PrecinctCrowd: the two before the cell of the BRPD (Precinct).
# =============================================================================
extends CrowdVenue
class_name PrecinctCrowd

const IN_SIGHT: float = 120.0
const STANDS: Vector2 = Vector2(20.0, 60.0)

var _precinct: Precinct


func _init(of_crowd: CrowdSystem, precinct: Precinct) -> void:
	super._init(of_crowd)
	_precinct = precinct


func look_after(now: float) -> void:
	if crowd.is_far(_precinct.global_position, IN_SIGHT):
		dismiss_all()
		return
	## Whoever has fallen is replaced once nobody looks.
	if people.size() >= Precinct.POSTS.size() or not people.is_empty() and crowd.is_seen(_precinct.global_position):
		return
	dismiss_all()
	for i in Precinct.POSTS.size():
		var who := crowd.make_somebody(Inspection.PATROLMAN, ActorBase.Nature.HUMAN if i == 0 else ActorBase.Nature.ROBOT)
		welcome(who)
		who.along = i
		who.place_at(_get_post(i), _precinct.global_rotation.y, now)


func direct(citizen: Citizen, _now: float) -> void:
	citizen.go(_get_post(int(citizen.along)))
	citizen.wait(crowd.random.randf_range(STANDS.x, STANDS.y), citizen.pick_posture(),
			_precinct.global_rotation.y + crowd.random.randf_range(-0.5, 0.5))


func is_on_ground() -> bool:
	return true


func _get_post(i: int) -> Vector3:
	return crowd.put_on_floor(_precinct.global_transform * Precinct.POSTS[i])

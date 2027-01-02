# =============================================================================
# watch.gd — Watch: two who stand where something was done the day before (Yesterday).
#
# Below nobody else sees to it, so two of those who live there do, by turns. Higher up it is a pair of the BRPD. They
# look at whoever comes, and they do not run: whoever strikes somebody before their eyes has them on him. They are
# there for as long as it is sore, and one sees them from afar and can go elsewhere.
#
# There are never more than two of them in the whole city, where he is.
# =============================================================================
extends CrowdVenue
class_name Watch

const MECHANIC: NPCArchetypeData = preload("res://data/npc_archetypes/mechanic.tres")
const PATROLMAN: NPCArchetypeData = preload("res://data/npc_archetypes/patrolman.tres")
## As sore as that somebody stands there, and for as long as it is that.
const STANDS_FROM: float = 0.5
const ENDS_BELOW: float = 0.35
const WITHIN: float = 120.0
const GONE_FROM: float = 160.0
## Apart from each other and from the place, metres. They come between him and the next one from so near.
const BESIDE: Array[float] = [1.5, 2.6, 3.8]
const APART: float = 0.9
const MINDS: float = 16.0
const LOOKS: Vector2 = Vector2(7.0, 18.0)
const WALKS_ACROSS: float = 0.3
const SPREAD: PackedFloat32Array = [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, 3.14]

var _yesterday: Yesterday
var _place: Trace = null
## Where each of them stands, and the other way round.
var _posts: PackedVector3Array = PackedVector3Array()


func _init(of_crowd: CrowdSystem, context: WorldContext) -> void:
	super._init(of_crowd)
	_yesterday = context.get_system(Yesterday) as Yesterday
	(context.get_system(IncidentRegistry) as IncidentRegistry).incident_reported.connect(_on_incident_reported)


func look_after(now: float) -> void:
	if _place != null:
		var is_over := not _yesterday.get_traces().has(_place) or _yesterday.get_sore(_place.at) < ENDS_BELOW
		if crowd.is_far(_place.at, GONE_FROM) or is_over and not crowd.is_seen(_place.at) or people.is_empty():
			dismiss_all()
			_place = null
		return
	var place := _yesterday.find_sorest(crowd.player.global_position, WITHIN, STANDS_FROM)
	if place == null or not Night.is_going_on() and crowd.is_seen(place.at) and not crowd.is_far(place.at, Promenade.UNNOTICED):
		return
	_posts = _find_posts(place.at)
	if _posts.size() < 2:
		return
	_place = place
	var is_below := place.at.y < WorldSystems.STRATUM_DOGGERLAND_TOP
	for n in 2:
		var who := crowd.make_somebody(MECHANIC if is_below else PATROLMAN,
				ActorBase.Nature.ROBOT if n == 1 and not is_below else ActorBase.Nature.HUMAN)
		welcome(who)
		who.along = n
		who.place_at(_posts[n], _look_out(n), now)


func direct(citizen: Citizen, _now: float) -> void:
	if crowd.random.randf() < WALKS_ACROSS:
		citizen.along = 1.0 - citizen.along if people.size() < 2 else citizen.along
		citizen.go(crowd.put_on_floor(_posts[int(citizen.along)].lerp(_place.at, crowd.random.randf_range(0.2, 0.7))))
		citizen.go(_posts[int(citizen.along)])
	var posture: PersonManner.Posture = [PersonManner.Posture.STAND, PersonManner.Posture.LOOK_ROUND, PersonManner.Posture.WAIT][crowd.random.randi() % 3]
	citizen.wait(crowd.random.randf_range(LOOKS.x, LOOKS.y), posture, _look_out(int(citizen.along)) + crowd.random.randf_range(-0.6, 0.6))


func find_way_back(citizen: Citizen, now: float) -> void:
	if _place == null:
		crowd.take_in_stray(citizen, now)
	else:
		citizen.go(_posts[int(citizen.along)])


## They are there because of him. They do not turn their backs.
func turn_away(_citizen: Citizen, _from: Vector3, _now: float) -> float:
	return TURNS_AGAIN


func is_on_ground() -> bool:
	return true


func _look_out(n: int) -> float:
	var out := _posts[n] - _place.at
	return atan2(out.x, out.z)


## Two places a few steps from it where there is room to stand: beside each other, as near as it goes.
func _find_posts(at: Vector3) -> PackedVector3Array:
	var found := PackedVector3Array()
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = 0.5
	body.height = 1.2
	query.shape = body
	query.collision_mask = CollisionLayers.WALL
	var space := crowd.get_world_3d().direct_space_state
	var first := float(posmod(hash(at), 628)) * 0.01
	for out: float in BESIDE:
		for turn in SPREAD:
			var post := crowd.put_on_floor(at + Vector3.FORWARD.rotated(Vector3.UP, first + turn) * out)
			query.transform.origin = post + Vector3.UP * 1.0
			if absf(post.y - at.y) < 1.0 and (found.is_empty() or found[0].distance_to(post) > APART) and space.intersect_shape(query, 1).is_empty():
				found.append(post)
				if found.size() == 2:
					return found
	return found


func _on_incident_reported(incident: Incident) -> void:
	if _place == null or incident.source != Incident.Source.DIRECT or incident.kind == Incident.Kind.SIGHTING:
		return
	for citizen in people:
		if citizen.body == null or citizen.body.is_knocked_down() or citizen.body.global_position.distance_to(incident.position) > MINDS:
			continue
		var controller := citizen.body.get_node(^"IdleNPCController") as IdleNPCController
		if not controller.is_fighting():
			controller.start_fight(crowd.player)

# =============================================================================
# room_crowd.gd — RoomCrowd: who is behind the door (Room), and who comes in after him.
# =============================================================================
extends CrowdVenue
class_name RoomCrowd

const RESIDENT: NPCArchetypeData = preload("res://data/npc_archetypes/resident.tres")
const COMMUTER: NPCArchetypeData = preload("res://data/npc_archetypes/commuter.tres")
const CLERK: NPCArchetypeData = preload("res://data/npc_archetypes/clerk.tres")
const MECHANIC: NPCArchetypeData = preload("res://data/npc_archetypes/mechanic.tres")
const VAGRANT: NPCArchetypeData = preload("res://data/npc_archetypes/vagrant.tres")
const THUG: NPCArchetypeData = preload("res://data/npc_archetypes/thug.tres")
## That likely somebody is at home: by night, and by day.
const AT_HOME: Vector2 = Vector2(0.7, 0.3)
## And that one of those round a fire has other things in mind.
const ONE_IS_A_THUG: float = 0.3
## Somebody in his own four walls sees him, and after so long he has made up his mind, seconds.
const MAKES_UP_HIS_MIND: float = 1.6
const FIGHTS_FOR_IT: float = 0.4
const LOOKS_AT_HIM: float = 1.1
## Who has had somebody in here before is at home, is quicker, and has asked somebody to stay.
const WARY_IN: float = 0.5
const WARY_FIGHTS: float = 0.85
## Out at the door, seconds after they have begun to run.
const IS_OUT_AFTER: float = 0.3

var is_wary: bool = false

var _room: Room
## Since when somebody has been running from him.
var _runs_since: Dictionary[Citizen, float] = {}


func _init(of_crowd: CrowdSystem, room: Room) -> void:
	super._init(of_crowd)
	_room = room


## Who runs in a room runs out of it, and if he had no business in there the police hear of it.
func look_after(now: float) -> void:
	for citizen: Citizen in people.duplicate():
		if citizen.body == null or not (citizen.body.get_node(^"IdleNPCController") as IdleNPCController).is_fleeing():
			_runs_since.erase(citizen)
		elif not _runs_since.has(citizen):
			_runs_since[citizen] = now
		elif now - _runs_since[citizen] > IS_OUT_AFTER:
			_runs_since.erase(citizen)
			SoundSystems.play_at(&"doors_open", _room.get_entrance() + Vector3.UP)
			if _room.is_trespass and not citizen.archetype.robs:
				var records := crowd.get_tree().get_first_node_in_group(&"incident_registry") as IncidentRegistry
				records.report(crowd.player.get_actor_id(), Incident.Kind.THEFT, _room.get_entrance(), Incident.Source.WITNESS_REPORT)
			crowd.dismiss(citizen)


func fill(stratum: WorldSystems.Stratum, hour: float) -> void:
	var is_night := hour >= 21.0 or hour < 7.0
	var is_working := hour >= RoomDoor.OPEN_HOURS.x and hour < RoomDoor.OPEN_HOURS.y
	var who: Array[NPCArchetypeData] = []
	match _room.kind:
		RoomKit.Kind.FLAT, RoomKit.Kind.RESIDENCE:
			if crowd.random.randf() < (AT_HOME.x if is_night else AT_HOME.y):
				who.append(RESIDENT if stratum == WorldSystems.Stratum.GLARE else COMMUTER)
		RoomKit.Kind.OFFICE:
			for i in _room.plan.people.size():
				if is_working and crowd.random.randf() < 0.7:
					who.append(CLERK)
		RoomKit.Kind.WORKSHOP:
			for i in _room.plan.people.size():
				if is_working and crowd.random.randf() < 0.75:
					who.append(MECHANIC)
		RoomKit.Kind.DEN:
			for i in crowd.random.randi_range(2, 4):
				who.append(VAGRANT)
			if crowd.random.randf() < ONE_IS_A_THUG:
				who[0] = THUG
	if is_wary:
		while who.size() < 2:
			who.append(RESIDENT if stratum == WorldSystems.Stratum.GLARE else MECHANIC if who.is_empty() and _room.kind == RoomKit.Kind.WORKSHOP else COMMUTER)
	var places := range(_room.plan.people.size())
	places.shuffle()
	for i in mini(who.size(), places.size()):
		put(who[i], _room.plan.people[places[i]])
	## Whoever has been asked to stay finds room beside them.
	if is_wary and not places.is_empty():
		for i in range(places.size(), who.size()):
			put(who[i], _room.plan.people[places[0]].translated_local(Vector3(0.85 * i, 0.0, 0.35)))


## Somebody who lives here has come home.
func come_home(kind: NPCArchetypeData, minds_him: bool = true) -> Citizen:
	var who := put(kind, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -0.9)))
	if minds_him:
		mind_him()
	return who


## One of those in there is somebody else: whoever has just run in at the door, with what he has on him.
func make_room_for(kind: NPCArchetypeData, pocket: int) -> Citizen:
	if people.is_empty():
		return null
	var at := _room.global_transform.affine_inverse() * people[0].get_position(crowd.get_now())
	crowd.dismiss(people[0])
	var who := put(kind, Transform3D(Basis.IDENTITY, at))
	who.pocket = pocket
	return who


func put(kind: NPCArchetypeData, at: Transform3D) -> Citizen:
	var citizen := crowd.make_somebody(kind)
	welcome(citizen)
	var place := _room.global_transform * at
	citizen.place_at(place.origin, place.basis.get_euler().y, crowd.get_now())
	direct(citizen, crowd.get_now())
	return citizen


func direct(citizen: Citizen, now: float) -> void:
	var posture := PersonManner.Posture.STAND
	match _room.kind:
		RoomKit.Kind.DEN: posture = PersonManner.Posture.SQUAT
		RoomKit.Kind.WORKSHOP: posture = PersonManner.Posture.WORK
	var facing := citizen.body.global_rotation.y if citizen.body != null else citizen._yaw
	citizen.wait(crowd.random.randf_range(8.0, 20.0), posture, facing)


## He is where he has no business. Whoever is in lets him see that: out with him, or for the police.
func mind_him() -> void:
	## Not before he has his eyes open.
	while Night.is_going_on():
		await crowd.get_tree().process_frame
	crowd.get_tree().create_timer(WARY_IN if is_wary else MAKES_UP_HIS_MIND, false).timeout.connect(_make_up_their_minds)


func _make_up_their_minds() -> void:
	if not Rooms.is_inside() or Rooms.current != _room:
		return
	for citizen: Citizen in people.duplicate():
		if citizen.body == null or citizen.body.is_knocked_down():
			continue
		crowd.say(&"npc_get_out", citizen.body)
		if crowd.random.randf() < maxf(citizen.archetype.fights_back, WARY_FIGHTS if is_wary else FIGHTS_FOR_IT):
			(citizen.body.get_node(^"IdleNPCController") as IdleNPCController).start_fight(crowd.player)
			return
		## The others look who it is. Then it is a burglary like any other, and they have seen it.
		var to := crowd.player.global_position - citizen.body.global_position
		citizen.drop_plans(crowd.get_now())
		citizen.wait(6.0, PersonManner.Posture.STAND, atan2(to.x, to.z))
	crowd.get_tree().create_timer(LOOKS_AT_HIM, false).timeout.connect(func() -> void:
		if Rooms.current == _room and not people.is_empty():
			crowd.player.take_without_paying(crowd.player.global_position))


## Somebody is in who wants him out, on their feet.
func is_minding_him() -> bool:
	return _room.is_trespass and people.any(func(citizen: Citizen) -> bool:
			return citizen.health > 0.0 and (citizen.body == null or not citizen.body.is_knocked_down()))


## The dead stay. Who lives there and was only down is gone when he wakes, and the police know where that was.
func get_away_overnight() -> void:
	for citizen: Citizen in people.duplicate():
		if citizen.body == null or not citizen.body.is_knocked_down() or citizen.body.is_dead():
			continue
		if _room.is_trespass and not citizen.archetype.robs:
			var records := crowd.get_tree().get_first_node_in_group(&"incident_registry") as IncidentRegistry
			records.report(crowd.player.get_actor_id(), Incident.Kind.ASSAULT, _room.get_entrance(), Incident.Source.WITNESS_REPORT)
		crowd.dismiss(citizen)


# -- Saving, see Rooms. In the order they are in, for TipScene knows them by that ------

func get_save_data() -> Array:
	return people.map(func(citizen: Citizen) -> Dictionary:
			var at := _room.global_transform.affine_inverse() * citizen.get_position(crowd.get_now())
			var is_out := citizen.body != null
			return {
				"kind": citizen.archetype.resource_path.get_file().get_basename(), "who": citizen.who, "id": String(citizen.body.actor_id if is_out else citizen.actor_id),
				"health": citizen.body.get_health() if is_out else citizen.health, "pocket": citizen.body.get_pocket() if is_out else citizen.pocket,
				"at": [at.x, at.y, at.z], "yaw": citizen.body.global_rotation.y if is_out else citizen._yaw,
				"clothes": citizen.get_clothes_to_save(),
			})


func load_save_data(data: Array) -> void:
	for entry: Dictionary in data:
		var citizen := crowd.make_somebody(load("res://data/npc_archetypes/%s.tres" % entry["kind"]) as NPCArchetypeData, ActorBase.Nature.HUMAN, int(entry["who"]))
		citizen.actor_id = StringName(str(entry["id"]))
		citizen.health = float(entry["health"])
		citizen.pocket = int(entry["pocket"])
		citizen.left_with = PersonClothes.from_save_data(entry.get("clothes", {}))
		welcome(citizen)
		var at: Array = entry["at"]
		citizen.place_at(_room.global_transform * Vector3(at[0], at[1], at[2]), float(entry["yaw"]), crowd.get_now())
		direct(citizen, crowd.get_now())


## After him through the door. Whoever it is belongs here from now on.
func follow_in(citizen: Citizen) -> void:
	welcome(citizen)
	citizen.body.global_position = _room.get_entrance()
	citizen.body.reset_physics_interpolation()

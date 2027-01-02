# =============================================================================
# watchers.gd — Watchers, a WORLD_SYSTEM_SCRIPTS entry (world.gd): where the city has eyes of its own, and what it does
# with what they see (docs/architecture/watchers.md).
#
# Many in the Glare, few in the Manifold, three below where the lifts go up. Only those near the player are there at
# all (Watcher), lent from a pool.
#
# They make up nothing of their own. A picture goes where a witness's goes (IncidentRegistry, OnAir), a reading where a
# gate's goes (IrisRecords, EyeLog). One that is put out says nothing, and that is noticed.
# =============================================================================
extends Node3D
class_name Watchers

const SPOT: StringName = &"watcher_spot"
const NEAR: float = 75.0
const MOST: int = 24
const LOOK_TICKS: int = 6
const PLACE_TICKS: int = 30
## Doors of towers: one in so many of the Manifold has one over it, and another one before it. In the Glare each has.
const ONE_IN: int = 4
## Seconds until somebody comes for one that says nothing, by stratum. Below zero: never.
const MISSED_AFTER: Array[float] = [-1.0, 40.0, 14.0]
## Hours of the city until it has been seen to.
const MENDED_AFTER: float = 5.0
## Of one deed no more than that many pictures are taken.
const PICTURES: int = 2
const BEAMS: int = 2


class Spot:
	var kind: Watcher.Kind
	var at: Transform3D
	var key: String
	var watcher: Watcher = null
	## It has been looked at whether anything is under or behind it.
	var is_sure: bool = false
	## A lamp can hang where there is no floor to stand on.
	var or_bloom: Transform3D


var player: CharacterBody3D = null
var air: OnAir = null

var _records: IrisRecords = null
var _registry: IncidentRegistry = null
var _clock: GameClockSystem = null
var _spots: Array[Spot] = []
var _out: Array[Spot] = []
var _idle: Dictionary[Watcher.Kind, Array] = {}
## By key: the hour of the city from which it sees again.
var _blind: Dictionary[String, float] = {}
## Places that say nothing, and seconds until that is noticed.
var _missed: Dictionary[Vector3, float] = {}
var _beams: Array[SpotLight3D] = []


## There is room for one there, looking the way `at` does (+Z).
static func offer(beside: Node3D, kind: Watcher.Kind, at: Transform3D) -> void:
	var spot := Marker3D.new()
	spot.name = "WatcherSpot"
	spot.transform = at
	spot.set_meta(&"kind", kind)
	spot.add_to_group(SPOT)
	beside.add_child(spot)


func on_world_ready(context: WorldContext) -> void:
	player = context.player
	add_to_group(Night.MINDS_IT)
	air = context.get_system(OnAir) as OnAir
	_records = context.get_system(IrisRecords) as IrisRecords
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_registry = context.get_system(IncidentRegistry) as IncidentRegistry
	_registry.incident_reported.connect(_on_incident)
	for node: Marker3D in get_tree().get_nodes_in_group(SPOT):
		_add(node.get_meta(&"kind"), node.global_transform)
	for plates in WayMap.levels:
		_add_to_doors(plates.doors)
	for i in BEAMS:
		var beam := SpotLight3D.new()
		beam.spot_angle = 7.0
		beam.spot_range = 34.0
		beam.spot_attenuation = 0.35
		beam.light_energy = 9.0
		beam.light_specular = 0.2
		beam.hide()
		add_child(beam)
		_beams.append(beam)


func begin_night() -> void:
	for spot in _out:
		spot.watcher.send_now(player)


func end_night() -> void:
	pass


func get_spots() -> Array[Spot]:
	return _spots


func _add_to_doors(doors: Array[Transform3D]) -> void:
	for i in doors.size():
		match WorldSystems.get_stratum_by_height(doors[i].origin.y):
			WorldSystems.Stratum.GLARE:
				if i % 2 == 0:
					_add(Watcher.Kind.BLOOM, doors[i] * Transform3D(Basis.from_scale(Vector3.ONE * 1.45), Vector3(1.5, 3.36, 2.1)))
				else:
					_add(Watcher.Kind.PEARL, doors[i] * Transform3D(Basis.IDENTITY, Vector3(3.3, 0.0, 2.6)))
					_spots[-1].or_bloom = doors[i] * Transform3D(Basis.from_scale(Vector3.ONE * 1.45), Vector3(1.5, 3.36, 2.1))
			WorldSystems.Stratum.MANIFOLD:
				if i % ONE_IN == 0:
					_add(Watcher.Kind.COMB, doors[i] * Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(0.9, 4.15, 2.35)))
				elif i % ONE_IN == 2:
					_add(Watcher.Kind.POST, doors[i] * Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, 2.8)))


func _add(kind: Watcher.Kind, at: Transform3D) -> void:
	var spot := Spot.new()
	spot.kind = kind
	spot.at = at
	spot.key = "%d_%d_%d" % [roundi(at.origin.x * 2.0), roundi(at.origin.y * 2.0), roundi(at.origin.z * 2.0)]
	_spots.append(spot)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var tick := Engine.get_physics_frames()
	if tick % PLACE_TICKS == 0:
		_place()
		_look_for_the_missing(delta * PLACE_TICKS)
	if tick % LOOK_TICKS == 0:
		var chest := player.global_position + Vector3.UP * 1.3
		for spot in _out:
			spot.watcher.look(player, spot.watcher.sees(chest), delta * LOOK_TICKS)
	_shine()


func _place() -> void:
	var here := player.global_position
	var near: Array[Spot] = _spots.filter(func(spot: Spot) -> bool: return spot.at.origin.distance_squared_to(here) < NEAR * NEAR)
	if near.size() > MOST:
		near.sort_custom(func(a: Spot, b: Spot) -> bool: return a.at.origin.distance_squared_to(here) < b.at.origin.distance_squared_to(here))
		near.resize(MOST)
	for spot: Spot in _out.duplicate():
		## One that still has something to send stays until it has.
		if not near.has(spot) and spot.watcher.state != Watcher.State.KEEPS:
			spot.watcher.take_down()
			_idle.get_or_add(spot.kind, []).append(spot.watcher)
			spot.watcher = null
			_out.erase(spot)
		elif spot.watcher.state == Watcher.State.BLIND and not _is_blind(spot.key):
			spot.watcher.put_up(spot.at, spot.key, false)
	for spot in near:
		if spot.watcher != null or not spot.is_sure and not _make_sure(spot):
			continue
		var pool: Array = _idle.get_or_add(spot.kind, [])
		spot.watcher = pool.pop_back() if not pool.is_empty() else Watcher.new(spot.kind, self)
		if spot.watcher.get_parent() == null:
			add_child(spot.watcher)
		spot.watcher.put_up(spot.at, spot.key, _is_blind(spot.key))
		_out.append(spot)


## Nothing stands on air. Only what hangs from or sits on a thing that is certainly there needs no asking.
func _make_sure(spot: Spot) -> bool:
	spot.is_sure = true
	if spot.kind == Watcher.Kind.BLOOM or spot.kind == Watcher.Kind.LID or spot.kind == Watcher.Kind.COMB:
		return true
	for corner: Vector2 in [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
		var from := Vector3(corner.x, 0.6, corner.y)
		var to := Vector3(corner.x, -0.25, corner.y)
		var query := PhysicsRayQueryParameters3D.create(spot.at * from, spot.at * to, CollisionLayers.FLOOR | CollisionLayers.WALL)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		if spot.or_bloom == Transform3D():
			_spots.erase(spot)
			return false
		spot.kind = Watcher.Kind.BLOOM
		spot.at = spot.or_bloom
		return true
	return true


func _is_blind(key: String) -> bool:
	if not _blind.has(key):
		return false
	if _clock.total_game_hours < _blind[key]:
		return true
	_blind.erase(key)
	return false


## Two that have him on them let him see it.
func _shine() -> void:
	var on_him := _out.filter(func(spot: Spot) -> bool:
			return spot.watcher.is_on_him and (spot.watcher.state == Watcher.State.KEEPS or spot.watcher.state == Watcher.State.KNOWS))
	for i in _beams.size():
		_beams[i].visible = i < on_him.size()
		if i < on_him.size():
			var watcher: Watcher = (on_him[i] as Spot).watcher
			_beams[i].look_at_from_position(watcher.get_eye(), player.global_position + Vector3.UP * 1.1)
			_beams[i].light_color = Watcher.TINTS[watcher.state]


## Somebody of the crowd for it to look at while there is nothing else, or just some place before it.
func pick_passer(watcher: Watcher) -> Vector3:
	var eye := watcher.get_eye()
	var near := get_tree().get_nodes_in_group(ActorBase.GROUP_PERCEIVED_ACTOR).filter(func(node: Node) -> bool:
			var to := (node as Node3D).global_position - eye
			return node != player and to.length_squared() < 144.0 and watcher.is_before_it(to))
	if not near.is_empty():
		return (near.pick_random() as Node3D).global_position + Vector3.UP * 1.5
	return watcher.global_transform * (Watcher.EYES[watcher.kind] + Vector3(randf_range(-5.0, 5.0), -1.2, randf_range(3.0, 8.0)))


# -- What they make of him ------------------------------------------------

func _on_incident(deed: Incident) -> void:
	if deed.source != Incident.Source.DIRECT or deed.perpetrator_id != player.get_actor_id():
		return
	var chest := player.global_position + Vector3.UP * 1.3
	var saw := _out.filter(func(spot: Spot) -> bool: return spot.watcher.sees(chest))
	saw.sort_custom(func(a: Spot, b: Spot) -> bool:
			return a.at.origin.distance_squared_to(chest) < b.at.origin.distance_squared_to(chest))
	for spot: Spot in saw.slice(0, PICTURES):
		spot.watcher.witness(player, deed)


## What one of them has kept goes up.
func send(watcher: Watcher, him: CharacterBody3D, report: WitnessReport, deed: Incident) -> void:
	_registry.report(him.get_actor_id(), deed.kind, deed.position, Incident.Source.WITNESS_REPORT, deed.is_on_police)
	air.file(report, deed)
	if report.observation_level >= WitnessReport.ObservationLevel.IRIS:
		_records.note_reading(him.get_actor_id(), watcher.get_eye())


func read(watcher: Watcher, him: CharacterBody3D) -> void:
	_records.note_reading(him.get_actor_id(), watcher.get_eye())
	var beams := get_tree().get_first_node_in_group(IrisScanEffectSystem.GROUP_IRIS_SCAN_SYSTEM) as IrisScanEffectSystem
	if beams != null:
		beams.fire(watcher, watcher.to_local(watcher.get_eye()), him)


## One who is looked for is here.
func tell(him: CharacterBody3D) -> void:
	if air.may_tell():
		_registry.report(&"", Incident.Kind.SIGHTING, him.global_position, Incident.Source.WITNESS_REPORT)


func note_blind(watcher: Watcher) -> void:
	_blind[watcher.key] = _clock.total_game_hours + MENDED_AFTER
	var after := MISSED_AFTER[WorldSystems.get_stratum_by_height(watcher.global_position.y)]
	if after > 0.0:
		_missed[watcher.global_position] = after


func _look_for_the_missing(delta: float) -> void:
	for place: Vector3 in _missed.keys():
		_missed[place] -= delta
		if _missed[place] <= 0.0:
			_missed.erase(place)
			_registry.report(&"", Incident.Kind.SIGHTING, place, Incident.Source.WITNESS_REPORT)


# -- Saving, see SaveSystem -----------------------------------------------

func get_save_key() -> StringName:
	return &"watchers"


func get_save_data() -> Dictionary:
	return {"blind": _blind.duplicate()}


func load_save_data(data: Dictionary) -> void:
	_blind.clear()
	_missed.clear()
	var blind: Dictionary = data.get("blind", {})
	for key: String in blind:
		_blind[key] = float(blind[key])
	for spot in _out:
		spot.watcher.put_up(spot.at, spot.key, _is_blind(spot.key))

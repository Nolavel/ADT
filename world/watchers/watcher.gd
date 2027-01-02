# =============================================================================
# watcher.gd — Watcher: a thing of the city that looks (docs/architecture/watchers.md).
#
# It neither shouts nor chases. It turns after whoever walks by, and close to a face it reads the eye. What he does before
# it, it keeps for a while and then sends: put out before that, it has sent nothing. Somebody who is
# looked for it knows at once, if it sees as much of him as is known.
#
# There are six of them and none is a box. In the Glare they pass for a lamp that is a flower (BLOOM) and for an ornament
# (PEARL). The Manifold has an insect with nothing but eyes over its doors (COMB), a post as tall as a man whose upper half turns (POST), and
# a thin one with a slit at the gates (REED). Below hangs what is left of an older one, and its lid falls shut (LID). They come from Blender (tools/watcher_kit/build.py).
#
# All of them look the way their +Z does.
# =============================================================================
extends Node3D
class_name Watcher

enum Kind { BLOOM, PEARL, COMB, REED, LID, POST }
## KEEPS: it has a picture and has not sent it. KNOWS: that one is looked for.
enum State { IDLE, SEES, KEEPS, KNOWS, BLIND }

const GROUP: StringName = &"watcher"
const SCENES: Array[PackedScene] = [
	preload("res://assets/watchers/bloom.glb"), preload("res://assets/watchers/pearl.glb"), preload("res://assets/watchers/comb.glb"),
	preload("res://assets/watchers/reed.glb"), preload("res://assets/watchers/lid.glb"), preload("res://assets/watchers/post.glb"),
]
const GLOW: Shader = preload("res://vfx/shaders/watcher_glow.gdshader")
const COMB_LENS: Shader = preload("res://vfx/shaders/watcher_comb.gdshader")
const GLASS: Shader = preload("res://vfx/shaders/watcher_glass.gdshader")
## Where its eye is, how far it sees, metres, and how far to either side, degrees.
const EYES: Array[Vector3] = [Vector3(0.0, -0.75, 0.0), Vector3(0.0, 2.28, 0.0), Vector3(0.0, 0.0, 0.42), Vector3(0.0, 1.62, 0.12), Vector3(0.0, -0.74, 0.26), Vector3(0.0, 1.6, 0.0)]
const REACH: Array[float] = [26.0, 30.0, 24.0, 16.0, 15.0, 22.0]
const ASIDE: Array[float] = [180.0, 180.0, 78.0, 80.0, 70.0, 180.0]
## As near as it reads an eye, and as near as it makes out a face.
const READS: float = 6.0
const A_FACE: float = 18.0
const READS_AFTER: float = 0.7
const READS_AGAIN: float = 45.0
## Seconds until what it keeps is sent, and until it has told that somebody is here, by stratum.
const SENDS: Array[float] = [60.0, 18.0, 7.0]
const TELLS: Array[float] = [9.0, 4.5, 2.5]
const TELLS_AGAIN: float = 30.0
## The lid: so long open, so long shut.
const AWAKE: float = 7.0
const ASLEEP: float = 19.0
const SLOT: Vector2 = Vector2(0.98, 1.92)
## From there on it moves by every fourth frame only, as long as it does not have him.
const COARSE: float = 28.0
const LID_OPENS: float = 1.5
const TINTS: Dictionary[State, Color] = {
	State.IDLE: Color("7fdcff"), State.SEES: Color("e8f8ff"), State.KEEPS: Color("ff8a08"), State.KNOWS: Color("ff2a22"), State.BLIND: Color.BLACK,
}

var kind: Kind
var state: State = State.IDLE
var key: String
var is_on_him: bool = false
## Until it is sent, seconds.
var sends_in: float = 0.0

var _watch: Watchers
var _model: Node3D
var _eye: Node3D
var _lid: Node3D
var _ring: Node3D
var _head: Node3D
var _petals: Array[MeshInstance3D] = []
var _glowing: Array[GeometryInstance3D] = []
var _stratum: WorldSystems.Stratum
var _report: WitnessReport = null
var _deed: Incident = null
var _tells_in: float = 0.0
var _told_at: float = -INF
var _read_for: float = 0.0
var _read_at: float = -INF
var _open: float = 0.0
var _shown_open: float = -1.0
var _power: float = -1.0
var _tint: Color
var _owed: float = 0.0
var _time: float = 0.0
var _looks_at: Vector3
var _looks_idle_until: float = 0.0
## Where the eye is when nothing is wrong with it.
var _eye_home: Vector3
var _towards: Vector3 = Vector3.BACK

## What takes the place of a material of that name.
static var _materials: Dictionary[String, Material] = {}


func _init(of_kind: Kind, watch: Watchers) -> void:
	kind = of_kind
	_watch = watch
	name = (Kind.keys()[kind] as String).to_pascal_case()
	if _materials.is_empty():
		var shaders: Dictionary[String, Shader] = {"glow": GLOW, "lens": COMB_LENS, "glass": GLASS}
		for looks in shaders:
			var material := ShaderMaterial.new()
			material.shader = shaders[looks]
			_materials[looks] = material
		## There is a light in the flower, or nobody would take it for a lamp.
		var petal := StandardMaterial3D.new()
		petal.albedo_color = Color("e9e4da")
		petal.roughness = 0.4
		petal.cull_mode = BaseMaterial3D.CULL_DISABLED
		petal.emission_enabled = true
		petal.emission = Color("ffdcae")
		petal.emission_energy_multiplier = 0.14
		_materials["porcelain"] = petal
	_model = SCENES[kind].instantiate()
	if kind != Kind.COMB:
		_model.rotation.y = PI
	add_child(_model)
	_eye = _model.find_child("Eye", true, false) as Node3D
	_eye_home = _eye.position if _eye != null else Vector3.ZERO
	_lid = _model.find_child("Brow", true, false) as Node3D
	_head = _model.find_child("Head", true, false) as Node3D
	_ring = _model.find_child("Ring", true, false) as Node3D
	for node: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		node.visibility_range_end = Watchers.NEAR
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		## What is small, or glass, throws no shadow one would miss.
		if node.name not in [&"Body", &"Head", &"PetalsOuter", &"Brow"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if node.get_blend_shape_count() > 0:
			_petals.append(node)
		for i in node.mesh.get_surface_count():
			var looks := node.mesh.surface_get_material(i).resource_name
			if _materials.has(looks) and (looks != "lens" or kind == Kind.COMB):
				node.set_surface_override_material(i, _materials[looks])
				if looks != "porcelain" and not _glowing.has(node):
					_glowing.append(node)
	if kind == Kind.PEARL or kind == Kind.REED or kind == Kind.POST:
		_add_foot()


## One does not walk through a post. It stays lower than the eye, which would look into it otherwise.
func _add_foot() -> void:
	var foot := StaticBody3D.new()
	foot.collision_layer = CollisionLayers.WALL
	foot.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 0.12
	shape.height = 1.1
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.55
	foot.add_child(collider)
	add_child(foot)


## It stands there from now on, for as long as he is near.
func put_up(at: Transform3D, of_key: String, is_blind: bool) -> void:
	global_transform = at
	key = of_key
	_stratum = WorldSystems.get_stratum_by_height(at.origin.y)
	_report = null
	_deed = null
	is_on_him = false
	_read_for = 0.0
	_told_at = -INF
	_read_at = -INF
	_open = 0.0
	_time = absf(at.origin.x + at.origin.z)
	_towards = at.basis.z.normalized()
	_looks_at = at * (EYES[kind] + Vector3(0.0, -1.5, 6.0))
	state = State.BLIND if is_blind else State.IDLE
	_model.rotation.z = 0.0
	if _eye != null:
		_eye.position = _eye_home
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).show()
	if is_blind:
		_go_dark()
	add_to_group(GROUP)
	show()


func take_down() -> void:
	remove_from_group(GROUP)
	hide()


func get_eye() -> Vector3:
	return _eye.global_position if _eye != null else global_transform * EYES[kind]


## Whether nothing is between it and that point, and it is where it can look.
func sees(at: Vector3) -> bool:
	if state == State.BLIND or kind == Kind.LID and not _is_awake():
		return false
	var eye := global_transform * EYES[kind]
	var way := at - eye
	if way.length() > REACH[kind] or not is_before_it(way):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, at, CollisionLayers.SIGHT)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func is_before_it(way: Vector3) -> bool:
	return rad_to_deg(global_basis.z.angle_to(Vector3(way.x, 0.0, way.z))) <= ASIDE[kind]


## What it makes out of him from there.
func make_out(him: CharacterBody3D) -> WitnessReport.ObservationLevel:
	var away := get_eye().distance_to(him.global_position)
	if away > A_FACE:
		return WitnessReport.ObservationLevel.SILHOUETTE
	var to_me := get_eye() - him.global_position
	to_me.y = 0.0
	if (him.get_facing_direction() as Vector3).dot(to_me.normalized()) < IdleNPCController.SEES_A_FACE:
		return WitnessReport.ObservationLevel.EQUIPMENT
	return WitnessReport.ObservationLevel.IRIS if away < READS else WitnessReport.ObservationLevel.FACE


## Several times a second. `is_seen`: he is before it.
func look(him: CharacterBody3D, is_seen: bool, delta: float) -> void:
	is_on_him = is_seen
	if state == State.BLIND:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if state == State.KEEPS:
		sends_in -= delta
		if sends_in <= 0.0:
			_send(him)
		return
	if not is_seen:
		_read_for = 0.0
		_turn_to(State.IDLE)
		return
	var makes_out := make_out(him)
	if makes_out == WitnessReport.ObservationLevel.IRIS:
		_read_for += delta
		if _read_for >= READS_AFTER and now - _read_at > READS_AGAIN:
			_read_at = now
			_watch.read(self, him)
	else:
		_read_for = 0.0
	if now - _told_at < TELLS_AGAIN:
		_turn_to(State.KNOWS)
	elif _watch.air.get_price_on_player(makes_out) > 0:
		if state != State.KNOWS:
			_tells_in = TELLS[_stratum]
			_turn_to(State.KNOWS)
		_tells_in -= delta
		if _tells_in <= 0.0:
			_told_at = now
			_watch.tell(him)
	else:
		_turn_to(State.SEES)


## He has done something, and it was looking. A later deed it only takes if it has sent the one before.
func witness(him: CharacterBody3D, deed: Incident) -> void:
	if state == State.BLIND or state == State.KEEPS:
		return
	_deed = deed
	_report = WitnessReport.new()
	_report.witness_id = StringName("watcher_" + key)
	_report.observed_at = Time.get_ticks_msec() / 1000.0
	_report.observed_from = get_eye()
	_report.observation_level = make_out(him)
	_report.seen = him.get_appearance()
	_watch.air.photograph(_report, get_eye(), deed.position)
	sends_in = SENDS[_stratum]
	_turn_to(State.KEEPS)


## A round or a fist. What it had not sent is gone.
func put_out() -> void:
	if state == State.BLIND:
		return
	_report = null
	_deed = null
	state = State.BLIND
	is_on_him = false
	_go_dark()
	_throw_sparks()
	SoundSystems.play_at(&"watcher_breaks", get_eye())
	_watch.note_blind(self)


## He goes to sleep, and by the time he wakes it has long been sent.
func send_now(him: CharacterBody3D) -> void:
	if state == State.KEEPS:
		_send(him)


func _send(him: CharacterBody3D) -> void:
	_report.status = WitnessReport.Status.COMMITTED
	_watch.send(self, him, _report, _deed)
	_report = null
	_deed = null
	state = State.SEES


func _turn_to(now: State) -> void:
	if state == now:
		return
	if now == State.KEEPS or now == State.KNOWS:
		SoundSystems.play_at(&"watcher_has_him", get_eye())
	elif now == State.SEES and state == State.IDLE:
		SoundSystems.play_at(&"watcher_turns", get_eye())
	state = now


# -- How it looks ---------------------------------------------------------

func _process(delta: float) -> void:
	if not visible or state == State.BLIND:
		return
	var him := _watch.player
	_owed += delta
	if not is_on_him and (Engine.get_process_frames() + get_index()) % 4 != 0 and him.global_position.distance_squared_to(global_position) > COARSE * COARSE:
		return
	delta = _owed
	_owed = 0.0
	_time += delta
	if is_on_him:
		_looks_at = him.global_position + Vector3.UP * 1.55
	elif _time > _looks_idle_until:
		_looks_idle_until = _time + 2.0 + fmod(_time * 7.31, 3.0)
		_looks_at = _watch.pick_passer(self)
	_turn_eye(delta)
	var is_up := is_on_him or state == State.KEEPS
	match kind:
		Kind.BLOOM:
			_open = move_toward(_open, 1.0 if is_up else 0.15, delta * (2.4 if is_up else 0.7))
			if _open != _shown_open:
				_shown_open = _open
				for petal in _petals:
					petal.set_blend_shape_value(0, smoothstep(0.0, 1.0, _open))
		Kind.PEARL:
			_ring.rotate_y(delta * (0.35 if not is_up else 2.6))
		Kind.LID:
			_open = move_toward(_open, 1.0 if _is_awake() else 0.0, delta * 3.0)
			_lid.rotation.x = LID_OPENS * _open
	var beat := 1.0
	if state == State.KEEPS:
		beat = 0.55 + 0.65 * absf(sin(_time * lerpf(9.0, 3.0, clampf(sends_in / SENDS[_stratum], 0.0, 1.0))))
	_shine(TINTS[state], beat * (0.5 if state == State.IDLE else 1.2))
	if kind == Kind.COMB:
		_towards = _towards.slerp((_looks_at - get_eye()).normalized(), minf(delta * 7.0, 1.0)).normalized()
		for node in _glowing:
			node.set_instance_shader_parameter(&"towards", _towards)


func _shine(tint: Color, power: float) -> void:
	if tint == _tint and is_equal_approx(power, _power):
		return
	_tint = tint
	_power = power
	for node in _glowing:
		node.set_instance_shader_parameter(&"tint", tint)
		node.set_instance_shader_parameter(&"power", power)


func _turn_eye(delta: float) -> void:
	if _eye == null:
		return
	if kind == Kind.REED:
		var high := clampf(to_local(_looks_at).y, SLOT.x, SLOT.y) if is_on_him else lerpf(SLOT.x, SLOT.y, 0.5 + 0.5 * sin(_time * 0.6))
		_eye.position.y = lerpf(_eye.position.y, high, minf(delta * 5.0, 1.0))
	var way := _looks_at - _eye.global_position
	if way.length() < 0.3 or absf(way.normalized().y) > 0.995:
		return
	if _head != null:
		var flat := Vector3(way.x, 0.0, way.z)
		if flat.length() > 0.2:
			_head.global_basis = Basis(_head.global_basis.get_rotation_quaternion().slerp(
					Basis.looking_at(flat).get_rotation_quaternion(), minf(delta * (5.0 if is_on_him else 1.2), 1.0)))
	var turned := Basis.looking_at(way).get_rotation_quaternion()
	_eye.global_basis = Basis(_eye.global_basis.get_rotation_quaternion().slerp(turned, minf(delta * (6.0 if is_on_him else 1.8), 1.0))).scaled(global_basis.get_scale())


func _is_awake() -> bool:
	return state != State.IDLE or fmod(_time, AWAKE + ASLEEP) < AWAKE


func _go_dark() -> void:
	_shine(Color.BLACK, 0.0)
	_shown_open = -1.0
	match kind:
		Kind.BLOOM:
			for petal in _petals:
				petal.set_blend_shape_value(0, 0.45)
			_model.rotation.z = 0.24
		Kind.PEARL:
			for part: String in ["Glass", "Band"]:
				(_model.find_child(part, true, false) as Node3D).hide()
			_eye.position.y = 1.96
		Kind.REED:
			_eye.position.y = SLOT.x
		Kind.LID:
			_lid.rotation.x = LID_OPENS * 0.35
		Kind.COMB:
			_model.rotation.z = 0.3
	if _eye != null:
		_eye.rotation = Vector3(-0.9, 0.5, 0.3)


func _throw_sparks() -> void:
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.amount = 36
	sparks.lifetime = 0.9
	sparks.explosiveness = 0.95
	sparks.spread = 180.0
	sparks.initial_velocity_min = 1.2
	sparks.initial_velocity_max = 4.5
	sparks.scale_amount_min = 0.3
	var shard := BoxMesh.new()
	shard.size = Vector3(0.035, 0.008, 0.05)
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color("dff4ff")
	hot.emission_enabled = true
	hot.emission = Color("ffb45a")
	hot.emission_energy_multiplier = 1.6
	shard.material = hot
	sparks.mesh = shard
	add_child(sparks)
	sparks.global_position = get_eye()
	sparks.finished.connect(sparks.queue_free)
	sparks.emitting = true


# -- For whoever wants to hit it ------------------------------------------

## The one nearest to the middle of the `view`, no farther from it than `aside` degrees, with nothing between it and the
## `muzzle`. Null for none.
static func find_under_sight(tree: SceneTree, view: Transform3D, muzzle: Vector3, reach: float, aside: float) -> Watcher:
	var best: Watcher = null
	var least := aside
	for node in tree.get_nodes_in_group(GROUP):
		var watcher := node as Watcher
		var eye := watcher.get_eye()
		if watcher.state == State.BLIND or eye.distance_to(muzzle) > reach or (eye - muzzle).dot(-view.basis.z) < 0.0:
			continue
		var off := rad_to_deg((-view.basis.z).angle_to(eye - view.origin))
		if off < least:
			var query := PhysicsRayQueryParameters3D.create(muzzle, watcher.global_transform * EYES[watcher.kind], CollisionLayers.SIGHT)
			if watcher.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				least = off
				best = watcher
	return best


## One that stands on the ground, within reach of a fist.
static func find_before(tree: SceneTree, him: Node3D, facing: Vector3, reach: float) -> Watcher:
	for node in tree.get_nodes_in_group(GROUP):
		var watcher := node as Watcher
		var to := watcher.global_position - him.global_position
		if watcher.state != State.BLIND and absf(to.y) < 0.6 and to.length() < reach and facing.dot(Vector3(to.x, 0.0, to.z).normalized()) > 0.5:
			return watcher
	return null

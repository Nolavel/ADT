extends MultiMeshInstance3D

# One world-space pool per flown coupe. No emitters or timers on parked street cars.
const WASH := preload("res://vfx/shaders/ordinata_wash.gdshader")
const Rig := preload("res://world/ways/ordinata/ordinata_rig.gd")
const CAPACITY := 288
const REACH := 3.25
# Diameter, lift and lifetime. Deck grit skates. Looser surfaces roll up.
const DECK := Vector3(1.12, 0.32, 0.68)
const EARTH := Vector3(1.88, 0.96, 1.13)
const FROST := Vector3(1.65, 0.56, 0.94)
const SPRAY := Vector3(1.38, 1.26, 0.74)

class Mote:
	var origin: Vector3
	var velocity: Vector3
	var normal: Vector3
	var tint: Color
	var width: float
	var turn: float
	var spin: float
	var lift: float
	var life: float
	var age: float
	var seed: float

var _pool: Array[Mote] = []
var _active := 0
var _carry := Vector4.ZERO
var _random := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _far_tick := 0.0
var _phase := 0


func _init(body: HoverBase) -> void:
	name = "Downwash"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.5
	_ray.collision_mask = CollisionLayers.CAMERA_OCCLUSION
	_ray.exclude = [body.get_rid()]
	var material := ShaderMaterial.new()
	material.shader = WASH
	var card := QuadMesh.new()
	card.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = card
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	visible = false


func advance(body: HoverBase, rig: Rig, drive: HoverDrive, night: float, delta: float) -> void:
	if rig.load_factor() > 0.08:
		# HoverDrive can miss the last lip of a platform under just one nozzle.
		# Probe infrequently there. Never bank a burst of particles at altitude.
		_far_tick -= delta
		if not drive.is_flying or drive.ground_below < REACH + 0.8 or _far_tick <= 0.0:
			_far_tick = 0.10
			# Rotate priority when all four would fill the last slots in the same tick.
			for i in 4:
				_impact((i + _phase) % 4, body, rig, night, delta)
			_phase = (_phase + 1) % 4
	if _active > 0:
		_drift(delta)
	elif rig.load_factor() <= 0.08:
		_carry = Vector4.ZERO


func _impact(i: int, body: HoverBase, rig: Rig, night: float, delta: float) -> void:
	var nozzle := rig.nozzle(i)
	var axis := -nozzle.basis.y
	_ray.from = nozzle.origin
	_ray.to = nozzle.origin + axis * REACH
	var hit := body.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or hit.normal.y < 0.60:
		return
	var normal: Vector3 = hit.normal
	var point: Vector3 = hit.position
	var focus := 1.0 - smoothstep(0.38, REACH, nozzle.origin.distance_to(point))
	var power := focus * rig.load_factor() * maxf(0.0, -normal.dot(axis))
	# The air caught between hull and deck during descent leaves sideways.
	power *= 1.0 + clampf(-body.velocity.dot(normal) * 0.065, 0.0, 0.80)
	_carry[i] += power * delta * 94.0
	if _carry[i] < 1.0:
		return
	var body_below := hit.collider as Node
	var material := Underfoot.surface_of(body_below)
	var profile := DECK
	var tint := Color(0.34, 0.39, 0.42, 0.29)
	if material == Underfoot.ICE:
		profile = FROST
		tint = Color(0.57, 0.76, 0.95, 0.40)
	elif material == Underfoot.WATER:
		profile = SPRAY
		tint = Color(0.36, 0.58, 0.70, 0.31)
	elif material == Underfoot.GRAVEL or _is_terrain(hit):
		profile = EARTH
		tint = Color(0.46, 0.30, 0.19, 0.49)
	var intensity := lerpf(1.0, 0.39, night)
	tint *= Color(intensity, intensity, intensity, minf(1.0, 1.6 * power))
	while _carry[i] >= 1.0:
		_carry[i] -= 1.0
		if _active < CAPACITY:
			_emit(point, normal, axis, profile, tint, power)


func _is_terrain(hit: Dictionary) -> bool:
	var body := hit.collider as CollisionObject3D
	var owner_id := body.shape_find_owner(hit.shape)
	var floor_shape := body.shape_owner_get_owner(owner_id) as CollisionShape3D
	return floor_shape != null and floor_shape.shape is HeightMapShape3D


func _emit(point: Vector3, normal: Vector3, axis: Vector3, profile: Vector3,
		tint: Color, power: float) -> void:
	if _active == 0:
		# Rebase only when empty. Earlier wakes must not turn or translate with the hull.
		global_position = point
	if _pool.size() == _active:
		_pool.append(Mote.new())
	var puff := _pool[_active]
	_active += 1
	var fleck := _random.randf() < (0.28 if profile == EARTH else 0.44)
	var angle := _random.randf_range(0.0, TAU)
	var out := Vector3(cos(angle), 0.0, sin(angle)).slide(normal).normalized()
	puff.origin = point - global_position + normal * 0.034 + out * _random.randf_range(0.06, 0.30)
	puff.normal = normal
	puff.velocity = (out + axis.slide(normal) * 1.7) * _random.randf_range(3.2, 8.0) * sqrt(power)
	puff.life = profile.z * _random.randf_range(0.70, 1.17) * (0.57 if fleck else 1.0)
	puff.age = 0.0
	var light := _random.randf_range(0.68, 1.15)
	puff.tint = tint * Color(light, light, light, 2.2 if fleck else 1.0)
	puff.turn = _random.randf_range(-0.35, 0.35)
	puff.spin = _random.randf_range(-1.4, 1.4)
	puff.lift = profile.y * _random.randf_range(0.45, 1.18)
	if fleck and profile == SPRAY:
		puff.lift *= 2.8
	puff.width = _random.randf_range(0.68, 1.26) * (0.037 if fleck else profile.x)
	puff.seed = -1.0 if fleck else _random.randf_range(1.0, 90.0)


func _drift(delta: float) -> void:
	var i := 0
	while i < _active:
		var puff := _pool[i]
		puff.age += delta
		var t := puff.age / puff.life
		if t >= 1.0:
			_active -= 1
			_pool[i] = _pool[_active]
			_pool[_active] = puff
			continue
		var fleck := puff.seed < 0.0
		var run := (1.0 - exp(-3.0 * puff.age)) / 3.0
		var rise := puff.lift * puff.age * (1.0 - t if fleck else 1.0 - 0.58 * t)
		var at := puff.origin + puff.velocity * run + puff.normal * rise
		var size := puff.width * (1.0 if fleck else 0.25 + t)
		var color := puff.tint
		color.a *= smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.28, 1.0, t))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		multimesh.set_instance_color(i, color)
		multimesh.set_instance_custom_data(i, Color(size, puff.turn + t * puff.spin, t, puff.seed))
		i += 1
	multimesh.visible_instance_count = _active
	visible = _active > 0

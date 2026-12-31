# =============================================================================
# city_traffic_and_patrol_system.gd — CityTrafficAndPatrolSystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for:
#   - 13 stratified BRPD air patrol cruisers (BrpdCruiser), subscribed to
#     IncidentRegistry.incident_reported:
#       * Doggerland (Y = 180..260 m): 2 sparse peripheral cruisers (keeps
#         caldera spawn / DoggerlandCrowdBlock low-surveillance per core_loop §11).
#       * Manifold   (Y = 1350..1950 m): 5 regular cruisers.
#       * Glare      (Y = 2750..3450 m): 6 dense cruisers.
#
# Everybody else in the air is AirTraffic, by the decks, and ArteryTraffic, all over the
# city.
#
# Physics layers use CollisionLayers constants exclusively.
# =============================================================================
class_name CityTrafficAndPatrolSystem
extends Node3D

## A cruiser takes a call, is over the place, has had enough of it. Where.
signal cruiser_sent(at: Vector3)
signal cruiser_arrived(at: Vector3)
signal cruiser_left(at: Vector3)

const SUMMIT_XZ: Vector2 = Vector2(-2.426, 37.574)

const DIRECT_DISPATCH_RADIUS: float = 450.0
## Seconds a cruiser spends at the scene; the way there and back comes on top.
const DISPATCH_DURATION_SEC: float = 25.0
const DISPATCH_HOVER_ALTITUDE: float = 28.0

## The ring boulevard tools/city_generator/city_layout.gd leaves open: the only
## circle round the island with no tower on it below the clouds.
const BOULEVARD_RADIUS: float = 1650.0

var _player: Node3D = null
## Null until the towers stand.
var _air: AirRoutes = null
var _cruisers: Array[BrpdCruiser] = []
var _motes: GPUParticles3D = null


func _ready() -> void:
	add_to_group(Heard.GROUP)
	name = "CityTrafficAndPatrolSystem"
	_spawn_brpd_patrols()
	_build_atmosphere_motes()
	print("[CityTrafficAndPatrolSystem] Ready: %d BRPD cruisers" % _cruisers.size())


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	StreamingSystems.initialized.connect(_on_ring0_spawned)
	for cruiser in _cruisers:
		cruiser.controller.set_anchor_reference(_player)
	var lighting := context.get_system(EnvironmentLightingSystem) as EnvironmentLightingSystem
	lighting.city_lights_changed.connect(_on_city_lights_changed)
	_on_city_lights_changed(lighting.city_lights)

	var registry := context.get_system(IncidentRegistry) as IncidentRegistry
	if registry != null:
		registry.incident_reported.connect(_on_incident_reported)
	else:
		push_warning("[CityTrafficAndPatrolSystem] IncidentRegistry not found; BRPD dispatch disabled")


func _process(_delta: float) -> void:
	_update_atmosphere_motes()


# ── Stratified BRPD Air Patrols ───────────────────────────────────────────────

func _spawn_brpd_patrols() -> void:
	# Doggerland: 2 sparse peripheral cruisers (keeping spawn/crowd low-surveillance).
	_add_patrol_ring_unit("BRPD_Doggerland_0", WorldSystems.Stratum.DOGGERLAND,
			BOULEVARD_RADIUS, 195.0, 0.0, 1.0, 1)
	_add_patrol_ring_unit("BRPD_Doggerland_1", WorldSystems.Stratum.DOGGERLAND,
			BOULEVARD_RADIUS, 240.0, PI, 1.0, -1)

	# Manifold: 5 regular cruisers across the mid-city sky ring.
	for i: int in 5:
		var phase: float = TAU * float(i) / 5.0
		var alt: float = 1350.0 + float(i) * 140.0
		_add_patrol_ring_unit("BRPD_Manifold_%d" % i, WorldSystems.Stratum.MANIFOLD,
				BOULEVARD_RADIUS if i % 2 == 1 else 1260.0, alt, phase, 0.95, 1 if (i % 2 == 0) else -1)

	# Glare: 6 dense cruisers round the forest of towers. Nearer than 960 m one flies into it (GrowthPlanner).
	for i: int in 6:
		var phase: float = TAU * float(i) / 6.0
		var alt: float = 2750.0 + float(i) * 135.0
		_add_patrol_ring_unit("BRPD_Glare_%d" % i, WorldSystems.Stratum.GLARE,
				980.0 + float(i % 3) * 170.0, alt, phase, 1.15, 1 if (i % 2 == 0) else -1)


func _add_patrol_ring_unit(unit_name: String, stratum: WorldSystems.Stratum,
		radius: float, altitude: float, phase: float, arc_span: float, dir: int) -> void:
	var pts := PackedVector3Array()
	## Enough corners for the chords to keep within 5 m of the circle: the
	## boulevard is 36 m wide.
	var steps: int = ceili(PI / acos(1.0 - 5.0 / radius))
	for i: int in steps:
		var a: float = phase + float(dir) * (TAU * float(i) / float(steps)) * arc_span
		pts.append(Vector3(
			SUMMIT_XZ.x + cos(a) * radius,
			altitude,
			SUMMIT_XZ.y + sin(a) * radius,
		))

	var cruiser := BrpdCruiser.new(stratum, pts)
	cruiser.name = unit_name
	cruiser.controller.reached_the_scene.connect(func() -> void: cruiser_arrived.emit(cruiser.global_position))
	cruiser.controller.left_the_scene.connect(func() -> void: cruiser_left.emit(cruiser.global_position))
	add_child(cruiser)
	_cruisers.append(cruiser)


## A cruiser on its round only hums. One that has been sent for somebody is heard far off.
func tell(heard: Heard) -> void:
	for cruiser in _cruisers:
		heard.hum(cruiser.get_instance_id(), &"cruiser", cruiser.global_position, cruiser.velocity, 1.0, 0.82)
		if cruiser.controller.is_answering():
			heard.hum(-cruiser.get_instance_id(), &"wail", cruiser.global_position, cruiser.velocity)


func _on_city_lights_changed(brightness: float) -> void:
	for cruiser in _cruisers:
		cruiser.night = smoothstep(0.0, LampLights.DUSK, brightness)


func _on_ring0_spawned(_cell_count: int) -> void:
	_air = AirRoutes.new(get_tree())


## Every stratum answers its own calls: a cruiser from above the clouds would take
## a minute just to come down.
func _on_incident_reported(incident: Incident) -> void:
	if incident == null or _air == null:
		return
	var inc_pos: Vector3 = incident.position
	var inc_stratum: WorldSystems.Stratum = WorldSystems.get_stratum_by_height(inc_pos.y)
	var is_witness_report: bool = incident.source == Incident.Source.WITNESS_REPORT

	var best: BrpdCruiser = null
	var best_dist: float = INF if is_witness_report else DIRECT_DISPATCH_RADIUS
	for cruiser in _cruisers:
		if cruiser.controller.is_dispatched() or cruiser.stratum != inc_stratum:
			continue
		var dist: float = cruiser.global_position.distance_to(inc_pos)
		if dist < best_dist:
			best_dist = dist
			best = cruiser

	if best != null:
		var over: Vector3 = inc_pos + Vector3(0.0, DISPATCH_HOVER_ALTITUDE, 0.0)
		best.answer(inc_pos, _air.between(best.global_position, over), DISPATCH_DURATION_SEC)
		cruiser_sent.emit(inc_pos)
		print("[CityTrafficAndPatrolSystem] Dispatched BRPD cruiser to %s (witness=%s)"
				% [inc_pos, str(is_witness_report)])


# ── Player-Following Soft Frost / Inversion Motes (1 GPUParticles3D) ─────────

func _build_atmosphere_motes() -> void:
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(26.0, 14.0, 26.0)
	proc.gravity = Vector3(0.45, -0.55, 0.22)
	proc.initial_velocity_min = 0.3
	proc.initial_velocity_max = 1.2
	proc.scale_min = 0.65
	proc.scale_max = 1.35
	proc.color = Color(0.84, 0.90, 0.96, 0.34)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var soft_tex := GradientTexture2D.new()
	soft_tex.gradient = grad
	soft_tex.width = 32
	soft_tex.height = 32
	soft_tex.fill = GradientTexture2D.FILL_RADIAL
	soft_tex.fill_from = Vector2(0.5, 0.5)
	soft_tex.fill_to = Vector2(1.0, 0.5)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft_tex
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	## Right in front of the lens a mote is a white blot across the picture.
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 2.0
	mat.distance_fade_max_distance = 5.0

	_motes = GPUParticles3D.new()
	_motes.name = "AtmosphereMotes"
	_motes.amount = 140
	_motes.lifetime = 6.5
	_motes.preprocess = 2.0
	_motes.process_material = proc
	_motes.draw_pass_1 = quad
	_motes.material_override = mat
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.visibility_aabb = AABB(Vector3(-40.0, -25.0, -40.0), Vector3(80.0, 50.0, 80.0))
	add_child(_motes)


func _update_atmosphere_motes() -> void:
	if _motes == null:
		return
	var anchor: Node3D = PlayerState.current_hover if is_instance_valid(PlayerState.current_hover) else _player
	if is_instance_valid(anchor):
		_motes.global_position = anchor.global_position + Vector3(0.0, 4.0, 0.0)

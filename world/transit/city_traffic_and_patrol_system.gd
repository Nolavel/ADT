# =============================================================================
# city_traffic_and_patrol_system.gd — CityTrafficAndPatrolSystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for:
#   - 4 public HoverBus shuttles (HoverBase + AIHoverController) on open
#     Doggerland / ice-belt avenue loops (Y = 85..185 m).
#   - 13 stratified BRPD air patrol cruisers (HoverBase + AIHoverController),
#     subscribed to IncidentRegistry.incident_reported:
#       * Doggerland (Y = 180..260 m): 2 sparse peripheral cruisers (keeps
#         caldera spawn / DoggerlandCrowdBlock low-surveillance per core_loop §11).
#       * Manifold   (Y = 1350..1950 m): 5 regular cruisers.
#       * Glare      (Y = 2750..3450 m): 6 dense cruisers.
#   - 140 distant sky-lane civilian traffic silhouettes rendered in ONE MultiMesh
#     (1 draw call, zero physics bodies) across Doggerland, Manifold, and Glare.
#
# Physics layers use CollisionLayers constants exclusively.
# =============================================================================
class_name CityTrafficAndPatrolSystem
extends Node3D

const SEARCHLIGHT_SHADER_PATH: String = "res://vfx/shaders/searchlight_cone.gdshader"

const SUMMIT_XZ: Vector2 = Vector2(-2.426, 37.574)
const SPOKE_COUNT: int = 6
const FINGER_REACH: Array[float] = [2700.0, 2000.0, 3400.0, 0.0, 2300.0, 4450.0]

const DIRECT_DISPATCH_RADIUS: float = 450.0
## Seconds a cruiser spends at the scene; the way there and back comes on top.
const DISPATCH_DURATION_SEC: float = 25.0
const DISPATCH_HOVER_ALTITUDE: float = 28.0
const TRAFFIC_AGENT_COUNT: int = 140

## The ring boulevard tools/city_generator/city_layout.gd leaves open: the only
## circle round the island with no tower on it below the clouds.
const BOULEVARD_RADIUS: float = 1650.0
## Past the island's shore on every finger.
const SHORE_RADIUS: float = 1500.0

var _player: Node3D = null
## Null until the towers stand.
var _air: AirRoutes = null
var _patrol_units: Array[Dictionary] = []   # { hover, controller, stratum, cone, phase }
var _bus_controllers: Array[AIHoverController] = []

var _traffic_head_mm: MultiMesh = null
var _traffic_tail_mm: MultiMesh = null
var _traffic_agents: Array[Dictionary] = []

var _beacon_mm: MultiMesh = null
var _beacon_positions: Array[Vector3] = []
var _beacon_phases: PackedFloat32Array = PackedFloat32Array()

var _motes: GPUParticles3D = null
var _anim_time: float = 0.0
var _searchlight_mat: ShaderMaterial = null


func _ready() -> void:
	name = "CityTrafficAndPatrolSystem"
	var sl_shader := load(SEARCHLIGHT_SHADER_PATH) as Shader
	if sl_shader != null:
		_searchlight_mat = ShaderMaterial.new()
		_searchlight_mat.shader = sl_shader

	_spawn_hover_buses()
	_spawn_brpd_patrols()
	_build_distant_traffic()
	_build_atmosphere_motes()
	print("[CityTrafficAndPatrolSystem] Ready: %d buses, %d BRPD cruisers, %d sky-lane agents"
			% [_bus_controllers.size(), _patrol_units.size(), TRAFFIC_AGENT_COUNT])


func on_world_ready(context: WorldContext) -> void:
	_player = context.player
	StreamingSystems.initialized.connect(_on_ring0_spawned)
	for ctrl: AIHoverController in _bus_controllers:
		ctrl.set_anchor_reference(_player)
	for unit: Dictionary in _patrol_units:
		var ctrl: AIHoverController = unit["controller"]
		ctrl.set_anchor_reference(_player)

	var registry := context.get_system(IncidentRegistry) as IncidentRegistry
	if registry != null:
		registry.incident_reported.connect(_on_incident_reported)
	else:
		push_warning("[CityTrafficAndPatrolSystem] IncidentRegistry not found; BRPD dispatch disabled")


func _process(delta: float) -> void:
	_anim_time += delta
	_update_distant_traffic(delta)
	_update_patrol_searchlights()
	_update_aviation_beacons()
	_update_atmosphere_motes()


# ── Public HoverBus Shuttles ──────────────────────────────────────────────────

func _spawn_hover_buses() -> void:
	var bus_routes: Array[PackedVector3Array] = [
		_make_spoke_shuttle_route(0, SHORE_RADIUS, 2550.0, 96.0),
		_make_spoke_shuttle_route(2, SHORE_RADIUS, 3200.0, 108.0),
		_make_spoke_shuttle_route(4, SHORE_RADIUS, 2150.0, 98.0),
		_make_spoke_shuttle_route(5, SHORE_RADIUS, 4200.0, 132.0),
	]

	for i: int in bus_routes.size():
		var pts: PackedVector3Array = bus_routes[i]
		var res: Dictionary = _create_ai_hover(
			"HoverBus_%d" % i,
			pts[0],
			pts,
			Vector3(3.2, 2.4, 9.8),
			Color(0.84, 0.56, 0.16, 1.0),
			Color(0.18, 0.85, 0.96, 1.0),
			false,
			46.0,
			0.72,
			4.5,
			false,
		)
		var ctrl: AIHoverController = res["controller"]
		_bus_controllers.append(ctrl)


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

	# Glare: 6 dense cruisers guarding the upper spires and landmark approaches.
	for i: int in 6:
		var phase: float = TAU * float(i) / 6.0
		var alt: float = 2750.0 + float(i) * 135.0
		_add_patrol_ring_unit("BRPD_Glare_%d" % i, WorldSystems.Stratum.GLARE,
				760.0 + float(i % 3) * 280.0, alt, phase, 1.15, 1 if (i % 2 == 0) else -1)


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

	var res: Dictionary = _create_ai_hover(
		unit_name,
		pts[0],
		pts,
		Vector3(2.6, 1.6, 5.6),
		Color(0.11, 0.14, 0.21, 1.0),
		Color(0.96, 0.18, 0.22, 1.0),
		true,
		58.0,
		0.75,
		0.0,
		true,
	)
	_patrol_units.append({
		"hover": res["hover"],
		"controller": res["controller"],
		"cone": res["cone"],
		"stratum": stratum,
		"phase": phase,
	})


func _create_ai_hover(node_name: String, start_pos: Vector3, waypoints: PackedVector3Array,
		hull_size: Vector3, body_color: Color, accent_color: Color,
		is_loop: bool, max_speed: float, speed_ratio: float, dwell: float,
		is_patrol: bool) -> Dictionary:
	var hover := HoverBase.new()
	hover.name = node_name
	hover.collision_layer = 0
	hover.collision_mask = CollisionLayers.FLOOR | CollisionLayers.WALL
	hover.max_speed = max_speed
	hover.position = start_pos
	hover.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = hull_size
	col.shape = box_shape
	hover.add_child(col)

	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = body_color
	mat_body.metallic = 0.42
	mat_body.roughness = 0.44

	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.08, 0.10, 0.14, 1.0)
	mat_dark.metallic = 0.55
	mat_dark.roughness = 0.30

	var mat_head := StandardMaterial3D.new()
	mat_head.albedo_color = Color(1.0, 0.94, 0.78, 1.0)
	mat_head.emission_enabled = true
	mat_head.emission = Color(1.0, 0.94, 0.78, 1.0)
	mat_head.emission_energy_multiplier = 2.6

	var mat_tail := StandardMaterial3D.new()
	mat_tail.albedo_color = Color(1.0, 0.18, 0.16, 1.0)
	mat_tail.emission_enabled = true
	mat_tail.emission = Color(1.0, 0.18, 0.16, 1.0)
	mat_tail.emission_energy_multiplier = 2.2

	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "BodyMesh"
	var bm := BoxMesh.new()
	bm.size = hull_size
	body_mesh.mesh = bm
	body_mesh.material_override = mat_body
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hover.add_child(body_mesh)
	hover.body_mesh_path = NodePath("BodyMesh")

	var cockpit: MeshInstance3D = _add_craft_part(body_mesh,
			Vector3(hull_size.x * 0.78, hull_size.y * 0.45, hull_size.z * 0.36),
			Vector3(0.0, hull_size.y * 0.48, -hull_size.z * 0.22), mat_dark)
	cockpit.rotation_degrees.x = -12.0

	var nac_size := Vector3(hull_size.x * 0.30, hull_size.y * 0.42, hull_size.z * 0.56)
	_add_craft_part(body_mesh, nac_size,
			Vector3(-hull_size.x * 0.62, -hull_size.y * 0.12, hull_size.z * 0.08), mat_dark)
	_add_craft_part(body_mesh, nac_size,
			Vector3(hull_size.x * 0.62, -hull_size.y * 0.12, hull_size.z * 0.08), mat_dark)

	_add_craft_part(body_mesh, Vector3(hull_size.x * 0.76, 0.24, 0.22),
			Vector3(0.0, -0.15, -hull_size.z * 0.51), mat_head)
	_add_craft_part(body_mesh, Vector3(hull_size.x * 0.76, 0.22, 0.22),
			Vector3(0.0, 0.0, hull_size.z * 0.51), mat_tail)

	var mat_accent := StandardMaterial3D.new()
	mat_accent.albedo_color = accent_color
	mat_accent.emission_enabled = true
	mat_accent.emission = accent_color
	mat_accent.emission_energy_multiplier = 2.2 if is_patrol else 0.75
	_add_craft_part(body_mesh,
			Vector3(hull_size.x * (0.48 if is_patrol else 1.04), 0.28,
					0.5 if is_patrol else hull_size.z * 0.90),
			Vector3(-hull_size.x * 0.26 if is_patrol else 0.0,
					hull_size.y * 0.64 if is_patrol else 0.18, 0.0),
			mat_accent)

	var cone_pivot: Node3D = null
	if is_patrol:
		var mat_blue := StandardMaterial3D.new()
		mat_blue.albedo_color = Color(0.18, 0.56, 1.0, 1.0)
		mat_blue.emission_enabled = true
		mat_blue.emission = Color(0.18, 0.56, 1.0, 1.0)
		mat_blue.emission_energy_multiplier = 2.4
		_add_craft_part(body_mesh, Vector3(hull_size.x * 0.48, 0.28, 0.5),
				Vector3(hull_size.x * 0.26, hull_size.y * 0.64, 0.0), mat_blue)

		if _searchlight_mat != null:
			cone_pivot = Node3D.new()
			cone_pivot.name = "SearchlightPivot"
			cone_pivot.position = Vector3(0.0, -hull_size.y * 0.5, -hull_size.z * 0.28)
			var cone := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.55
			cyl.bottom_radius = 18.0
			cyl.height = 95.0
			cyl.radial_segments = 14
			cyl.rings = 1
			cone.mesh = cyl
			cone.position = Vector3(0.0, -47.5, 0.0)
			cone.material_override = _searchlight_mat
			cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cone_pivot.add_child(cone)
			body_mesh.add_child(cone_pivot)

	var ctrl := AIHoverController.new()
	ctrl.name = "AIHoverController"
	ctrl.hover_path = NodePath("..")
	ctrl.waypoints = waypoints
	ctrl.is_loop = is_loop
	ctrl.cruise_speed_ratio = speed_ratio
	ctrl.dwell_duration = dwell
	ctrl.active_radius = 2200.0 if is_patrol else 1800.0
	hover.add_child(ctrl)

	add_child(hover)
	return {"hover": hover, "controller": ctrl, "cone": cone_pivot}


func _add_craft_part(parent: Node3D, size: Vector3, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


func _update_patrol_searchlights() -> void:
	for unit: Dictionary in _patrol_units:
		var cone: Node3D = unit["cone"]
		if cone == null or not is_instance_valid(cone):
			continue
		var ctrl: AIHoverController = unit["controller"]
		var phase: float = float(unit["phase"])
		if ctrl != null and ctrl.is_dispatched():
			cone.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		else:
			var sway_x: float = -22.0 + sin(_anim_time * 0.85 + phase) * 14.0
			var sway_z: float = cos(_anim_time * 0.62 + phase * 1.3) * 16.0
			cone.rotation_degrees = Vector3(sway_x, 0.0, sway_z)


func _on_ring0_spawned(_cell_count: int) -> void:
	_air = AirRoutes.new(get_tree())
	_try_build_beacons_from_towers()


## Every stratum answers its own calls: a cruiser from above the clouds would take
## a minute just to come down.
func _on_incident_reported(incident: Incident) -> void:
	if incident == null or _air == null:
		return
	var inc_pos: Vector3 = incident.position
	var inc_stratum: WorldSystems.Stratum = WorldSystems.get_stratum_by_height(inc_pos.y)
	var is_witness_report: bool = incident.source == Incident.Source.WITNESS_REPORT

	var best_ctrl: AIHoverController = null
	var best_hover: HoverBase = null
	var best_dist: float = INF if is_witness_report else DIRECT_DISPATCH_RADIUS
	for unit: Dictionary in _patrol_units:
		var ctrl: AIHoverController = unit["controller"]
		var hover: HoverBase = unit["hover"]
		if not is_instance_valid(ctrl) or not is_instance_valid(hover):
			continue
		if ctrl.is_dispatched() or unit["stratum"] != inc_stratum:
			continue
		var dist: float = hover.global_position.distance_to(inc_pos)
		if dist < best_dist:
			best_dist = dist
			best_ctrl = ctrl
			best_hover = hover

	if best_ctrl != null:
		var scene: Vector3 = inc_pos + Vector3(0.0, DISPATCH_HOVER_ALTITUDE, 0.0)
		best_ctrl.set_dispatch_route(
				_air.between(best_hover.global_position, scene), DISPATCH_DURATION_SEC)
		print("[CityTrafficAndPatrolSystem] Dispatched BRPD cruiser to %s (witness=%s)"
				% [inc_pos, str(is_witness_report)])


func _make_spoke_shuttle_route(finger_idx: int, r_start: float, r_end: float,
		altitude: float) -> PackedVector3Array:
	var dir := Vector2.from_angle(TAU * float(finger_idx) / float(SPOKE_COUNT))
	return PackedVector3Array([
		Vector3(SUMMIT_XZ.x + dir.x * r_start, altitude, SUMMIT_XZ.y + dir.y * r_start),
		Vector3(SUMMIT_XZ.x + dir.x * lerpf(r_start, r_end, 0.5), altitude + 12.0,
				SUMMIT_XZ.y + dir.y * lerpf(r_start, r_end, 0.5)),
		Vector3(SUMMIT_XZ.x + dir.x * r_end, altitude, SUMMIT_XZ.y + dir.y * r_end),
	])


# ── Distant Sky-Lane Dual-Color Traffic (2 MultiMesh calls) ──────────────────

func _build_distant_traffic() -> void:
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(2.4, 1.1, 4.4)
	var mat_head := StandardMaterial3D.new()
	mat_head.albedo_color = Color(1.0, 0.90, 0.68, 1.0)
	mat_head.emission_enabled = true
	mat_head.emission = Color(1.0, 0.88, 0.58, 1.0)
	mat_head.emission_energy_multiplier = 1.75

	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(2.2, 0.9, 5.4)
	var mat_tail := StandardMaterial3D.new()
	mat_tail.albedo_color = Color(1.0, 0.24, 0.20, 1.0)
	mat_tail.emission_enabled = true
	mat_tail.emission = Color(1.0, 0.24, 0.20, 1.0)
	mat_tail.emission_energy_multiplier = 1.65

	_traffic_head_mm = _create_dynamic_multimesh("DistantSkyTrafficHeads", head_mesh, mat_head, TRAFFIC_AGENT_COUNT)
	_traffic_tail_mm = _create_dynamic_multimesh("DistantSkyTrafficTails", tail_mesh, mat_tail, TRAFFIC_AGENT_COUNT)

	var lanes: Array[float] = [160.0, 1380.0, 2050.0, 2950.0]
	_traffic_agents.clear()
	for i: int in TRAFFIC_AGENT_COUNT:
		var lane_y: float = lanes[i % lanes.size()]
		var radius: float = SHORE_RADIUS + float((i * 173) % 2400)
		if lane_y >= 2500.0:
			radius = 480.0 + float((i * 131) % 1400)
		elif lane_y >= 1000.0:
			radius = 700.0 + float((i * 157) % 1800)
		var angle: float = TAU * float((i * 37) % TRAFFIC_AGENT_COUNT) / float(TRAFFIC_AGENT_COUNT)
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		var speed_mps: float = 42.0 + float(i % 6) * 8.0
		_traffic_agents.append({
			"y": lane_y + float(i % 5) * 14.0,
			"r": radius,
			"angle": angle,
			"omega": dir * speed_mps / maxf(radius, 120.0),
			"dir": dir,
		})


func _create_dynamic_multimesh(node_name: String, mesh: Mesh, mat: Material,
		count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)
	return mm


func _update_distant_traffic(delta: float) -> void:
	if _traffic_head_mm == null or _traffic_tail_mm == null:
		return
	for i: int in _traffic_agents.size():
		var ag: Dictionary = _traffic_agents[i]
		var angle: float = float(ag["angle"]) + float(ag["omega"]) * delta
		ag["angle"] = angle
		var r: float = float(ag["r"])
		var pos := Vector3(SUMMIT_XZ.x + cos(angle) * r, float(ag["y"]), SUMMIT_XZ.y + sin(angle) * r)
		var tangent := Vector3(-sin(angle), 0.0, cos(angle)) * float(ag["dir"])
		var side: Vector3 = tangent.cross(Vector3.UP).normalized()
		var basis := Basis(side, Vector3.UP, -tangent)
		_traffic_head_mm.set_instance_transform(i, Transform3D(basis, pos + tangent * 2.6))
		_traffic_tail_mm.set_instance_transform(i, Transform3D(basis, pos - tangent * 3.2))


# ── Skyline Aviation Warning Strobes (1 MultiMesh call, snapped to real towers)

func _try_build_beacons_from_towers() -> void:
	if _beacon_mm != null:
		return
	var walls: Array[Node] = get_tree().get_nodes_in_group("wall")
	var tower_tops: Dictionary = {}
	for w: Node in walls:
		if not w is StaticBody3D:
			continue
		var owner_block: Node = w.get_parent()
		if owner_block == null:
			continue
		var best_y: float = -INF
		var best_pos := Vector3.ZERO
		for c: Node in w.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var cs := c as CollisionShape3D
				var box := cs.shape as BoxShape3D
				var top_y: float = cs.global_position.y + box.size.y * 0.5
				if top_y > best_y:
					best_y = top_y
					best_pos = Vector3(cs.global_position.x, top_y + 4.0, cs.global_position.z)
		if best_y > 400.0:
			var bid: int = owner_block.get_instance_id()
			if not tower_tops.has(bid) or best_pos.y > (tower_tops[bid] as Vector3).y:
				tower_tops[bid] = best_pos

	if tower_tops.is_empty():
		return

	var candidates: Array[Vector3] = []
	for p: Variant in tower_tops.values():
		candidates.append(p as Vector3)
	candidates.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)

	_beacon_positions.clear()
	_beacon_phases = PackedFloat32Array()
	var limit: int = mini(72, candidates.size())
	for i: int in limit:
		_beacon_positions.append(candidates[i])
		_beacon_phases.append(float(i) * 0.53)

	var sphere := SphereMesh.new()
	sphere.radius = 5.5
	sphere.height = 11.0
	sphere.radial_segments = 6
	sphere.rings = 3

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.22, 0.16, 1.0)

	_beacon_mm = _create_dynamic_multimesh("SkylineAviationBeacons", sphere, mat, _beacon_positions.size())
	_update_aviation_beacons()
	print("[CityTrafficAndPatrolSystem] Snapped %d aviation beacons to real tower crowns" % _beacon_positions.size())


func _update_aviation_beacons() -> void:
	if _beacon_mm == null:
		return
	for i: int in _beacon_positions.size():
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.1 + _beacon_phases[i])
		var scale_f: float = 0.40 + 1.30 * pow(pulse, 4.0)
		_beacon_mm.set_instance_transform(i,
				Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_f), _beacon_positions[i]))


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

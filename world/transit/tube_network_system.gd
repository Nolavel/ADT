# =============================================================================
# tube_network_system.gd — TubeNetworkSystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for Blackrock's
# Futurama-style pneumatic tube network across the 10 x 10 x 4 km world.
#
# Alignment with Claude Code's transit-finger city layout (city_layout.gd):
#   - SUMMIT = (-2.426, 37.574)
#   - SPOKE_COUNT = 6, FINGER_REACH = [2700, 2000, 3400, 0, 2300, 4450]
#   - Finger 3 is the open bay (no tube); Finger 5 is the NE Axis to sea.
#   - Stations sit at 1650 / 2210 / 2770 / 3330 / 3890 / 4380 m along fingers.
#
# Draw-call budget (~55 FPS on iGPU):
#   - All translucent polymer tube shells merged into ONE ArrayMesh (1 call).
#   - Heavy industrial iron collar clamps every 28 m in ONE MultiMesh (1 call).
#   - 48 ambient passenger capsules gliding smoothly in ONE MultiMesh (1 call).
#   - Zero per-tube or per-capsule OmniLight3D nodes.
#
# Player ride flow reuses HoverEntryTrigger's exact pattern:
#   - PlayerState.set_mode(PlayerState.Mode.TUBE_TRANSIT)
#   - Hide and disable player processing during travel, move player position
#     along Curve3D so StreamingSystems, WorldBorderGuardSystem, and
#     TubeTransitCameraComponent automatically track the ride.
#   - Pressing F during travel schedules exit at the next station; non-loop
#     routes exit cleanly at the terminus.
#
# Where everything stands:
#   - Lines keep to the avenues and are laid over the ground (GroundHeight), so
#     they climb the caldera rim instead of running through it.
#   - A station stands on the ground under its line, or on the deck over it,
#     joined to it by a riser. In the sky it is a platform with a parapet.
#   - The Maruyama hub stands beside the landmark, whose walls are 36 m from
#     the summit.
# =============================================================================
class_name TubeNetworkSystem
extends Node3D

const TUBE_SHADER_PATH: String = "res://vfx/shaders/pneumatic_tube.gdshader"

## Matches tools/city_generator/city_layout.gd exactly.
const SUMMIT_XZ: Vector2 = Vector2(-2.426, 37.574)
const SPOKE_COUNT: int = 6
const FINGER_REACH: Array[float] = [2700.0, 2000.0, 3400.0, 0.0, 2300.0, 4450.0]
const STATION_FIRST_M: float = 1650.0
const STATION_STEP_M: float = 560.0

const SPAWN_STATION_XZ: Vector2 = Vector2(204.0, -108.0)
const HUB_XZ: Vector2 = SUMMIT_XZ + Vector2(56.0, 0.0)
const HUB_SHAFT_XZ: Vector2 = SUMMIT_XZ + Vector2(56.0, 18.0)
## Where a finger's shaft stands against its first station: beyond the ring
## boulevard, which the metro runs along, and beside the finger's own line.
const SHAFT_AHEAD_M: float = 14.0
const SHAFT_ASIDE_M: float = 12.0
## Least height of a line's axis over the ground.
const TUBE_CLEARANCE: float = 10.0
## Height of a tube's axis over a platform it stops at directly.
const TUBE_OVER_PLATFORM: float = 2.5
const FINGER_TUBE_Y: float = 78.0
const MANIFOLD_RING_Y: float = WorldSystems.MANIFOLD_LEVEL + TUBE_OVER_PLATFORM
const MANIFOLD_RING_RADIUS: float = STATION_FIRST_M + SHAFT_AHEAD_M
const GLARE_SHAFT_TOP_Y: float = WorldSystems.GLARE_LEVEL + TUBE_OVER_PLATFORM
const TRANSFER_FINGERS: Array[int] = [0, 2, 5]
const BRIDGE_WIDTH: float = 4.2
## The way through its rail to the lift of the metro.
const METRO_GAP: float = 3.0
const PYLON_SPACING: float = 110.0
## A station's riser carries the tube there; a pylon would stand in its platform.
const PYLON_STATION_GAP: float = 12.0
## A stop no farther than this from the edge of a way belongs to it.
const BESIDE_A_WAY: float = 20.0

const TUBE_SIDES: int = 10
const TUBE_SAMPLE_STEP: float = GroundHeight.LINE_STEP
const CLAMP_SPACING: float = 28.0
const AMBIENT_CAPSULE_COUNT: int = 48

var _routes: Dictionary = {}          # id -> Dictionary {data, curve, length, stations}
var _route_ids: Array[String] = []
var _ground: GroundHeight = null
var _risers: Array[Curve3D] = []
var _ambient_state: Array[Dictionary] = []
var _ambient_multimesh: MultiMesh = null

var _player: CharacterBody3D = null
var _player_pod: MeshInstance3D = null
var _ride_active: bool = false
var _ride_route_id: String = ""
var _ride_offset: float = 0.0
var _ride_direction: float = 1.0
var _ride_speed: float = 95.0
var _ride_origin_station: TubeStation = null
var _exit_at_next_station: bool = false
var _ride_elapsed: float = 0.0


func _ready() -> void:
	name = "TubeNetworkSystem"
	_ground = GroundHeight.new(get_tree())
	_define_routes()
	_build_stations()
	_build_manifold_bridges()
	_build_tube_shell_mesh()
	_build_collar_clamps()
	_build_manifold_bridges()
	_build_support_pylons()
	_build_ambient_capsules()
	_build_player_pod()
	print("[TubeNetworkSystem] Ready: %d routes, %d ambient capsules"
			% [_route_ids.size(), AMBIENT_CAPSULE_COUNT])


func on_world_ready(context: WorldContext) -> void:
	_player = context.player as CharacterBody3D


func _process(delta: float) -> void:
	_update_ambient_capsules(delta)
	if _ride_active:
		_update_player_ride(delta)


## Routed interact claim while riding: press F to disembark at the next station.
func on_interact_claimed() -> void:
	if not _ride_active:
		return
	if not _exit_at_next_station:
		_exit_at_next_station = true
		print("[TubeNetworkSystem] Exit queued at next station")


# ── Route Definitions ─────────────────────────────────────────────────────────

func _define_routes() -> void:
	# 1. Spawn feeder connecting player spawn directly up to the Maruyama Hub.
	var feeder_pts := PackedVector3Array([
		_on_map(SPAWN_STATION_XZ, 0.0),
		Vector3(145.0, 0.0, -52.0),
		Vector3(78.0, 0.0, -4.0),
		_on_map(HUB_XZ, 0.0),
	])
	_register_route(_make_route("spawn_feeder", "Caldera Feeder", 85.0, 2.0, false,
			feeder_pts, PackedInt32Array([0, 3]), Color(0.24, 0.82, 0.90, 1.0)))

	# 2. Five active transit finger tubes (Finger 3 is the open bay).
	for finger: int in FINGER_REACH.size():
		var reach: float = FINGER_REACH[finger]
		if reach <= 0.0:
			continue
		var angle: float = TAU * float(finger) / float(SPOKE_COUNT)
		var dir: Vector2 = Vector2(cos(angle), sin(angle))
		var pts := PackedVector3Array()
		var station_idx := PackedInt32Array()

		# Start at the island core shoulder and slope smoothly out over the ice.
		pts.append(Vector3(SUMMIT_XZ.x + dir.x * 260.0, 168.0, SUMMIT_XZ.y + dir.y * 260.0))
		pts.append(Vector3(SUMMIT_XZ.x + dir.x * 920.0, 128.0, SUMMIT_XZ.y + dir.y * 920.0))
		pts.append(Vector3(SUMMIT_XZ.x + dir.x * 1380.0, FINGER_TUBE_Y, SUMMIT_XZ.y + dir.y * 1380.0))
		station_idx.append(0)

		var dist: float = STATION_FIRST_M
		while dist <= reach - 40.0:
			pts.append(Vector3(SUMMIT_XZ.x + dir.x * dist, FINGER_TUBE_Y, SUMMIT_XZ.y + dir.y * dist))
			station_idx.append(pts.size() - 1)
			dist += STATION_STEP_M

		if pts.size() < 4:
			var end_r: float = maxf(reach - 80.0, STATION_FIRST_M)
			pts.append(Vector3(SUMMIT_XZ.x + dir.x * end_r, FINGER_TUBE_Y, SUMMIT_XZ.y + dir.y * end_r))
			station_idx.append(pts.size() - 1)

		var accent: Color = Color(0.95, 0.66, 0.22, 1.0) if finger == 5 else Color(0.28, 0.78, 0.86, 1.0)
		var title: String = "Axis Express Line" if finger == 5 else "Finger Line %d" % finger
		_register_route(_make_route("finger_%d" % finger, title, 110.0, 2.0, false,
				pts, station_idx, accent))

	# 3. Four vertical express shafts piercing both fog decks (1000 m & 2500 m).
	var shaft_defs: Array[Dictionary] = [
		{"id": "shaft_maruyama", "name": "Maruyama Express Shaft", "xz": HUB_SHAFT_XZ},
		{"id": "shaft_finger_0", "name": "East Ice Express Shaft", "xz": _shaft_xz(0)},
		{"id": "shaft_finger_2", "name": "South-West Express Shaft", "xz": _shaft_xz(2)},
		{"id": "shaft_axis_5", "name": "Axis Spine Express Shaft", "xz": _shaft_xz(5)},
	]
	for sd: Dictionary in shaft_defs:
		var xz: Vector2 = sd["xz"]
		var foot: float = _get_floor(xz).y
		var pts := PackedVector3Array([
			_on_map(xz, foot + TUBE_OVER_PLATFORM),
			_on_map(xz, MANIFOLD_RING_Y),
			_on_map(xz, GLARE_SHAFT_TOP_Y),
		])
		_register_route(_make_route(sd["id"], sd["name"], 135.0, 2.2, false,
				pts, PackedInt32Array([0, 1, 2]), Color(0.95, 0.44, 0.24, 1.0), false))

	# 4. Closed Manifold Sky Ring (Y = 1550 m, r = 1664 m aligned to finger shafts).
	var ring_pts := PackedVector3Array()
	var ring_segments: int = 24
	for i: int in ring_segments:
		var a: float = TAU * float(i) / float(ring_segments)
		ring_pts.append(Vector3(
			SUMMIT_XZ.x + cos(a) * MANIFOLD_RING_RADIUS,
			MANIFOLD_RING_Y,
			SUMMIT_XZ.y + sin(a) * MANIFOLD_RING_RADIUS,
		))
	var ring_stations := PackedInt32Array()
	for finger: int in TRANSFER_FINGERS:
		ring_stations.append(roundi(float(finger * ring_segments) / SPOKE_COUNT))
	_register_route(_make_route("manifold_ring", "Manifold Sky Ring", 115.0, 2.2, true,
			ring_pts, ring_stations, Color(0.88, 0.72, 0.34, 1.0), false))


func _on_map(xz: Vector2, height: float) -> Vector3:
	return Vector3(xz.x, height, xz.y)


func _shaft_xz(finger: int) -> Vector2:
	var along: Vector2 = Vector2.from_angle(TAU * float(finger) / float(SPOKE_COUNT))
	return SUMMIT_XZ + along * (STATION_FIRST_M + SHAFT_AHEAD_M) \
			+ along.orthogonal() * SHAFT_ASIDE_M


func _make_route(id: String, display_name: String, speed: float, radius: float,
		is_loop: bool, points: PackedVector3Array, station_indices: PackedInt32Array,
		accent: Color, follows_ground: bool = true) -> TubeRouteData:
	if follows_ground:
		var kept := PackedInt32Array()
		points = _ground.lay_over(points, TUBE_CLEARANCE, kept)
		for i: int in station_indices.size():
			station_indices[i] = kept[station_indices[i]]
	var data := TubeRouteData.new()
	data.id = id
	data.display_name = display_name
	data.speed = speed
	data.tube_radius = radius
	data.is_loop = is_loop
	data.points = points
	data.station_indices = station_indices
	data.accent_color = accent
	return data


func _register_route(data: TubeRouteData) -> void:
	var curve := Curve3D.new()
	for p: Vector3 in data.points:
		curve.add_point(p)
	if data.is_loop and data.points.size() > 2:
		curve.add_point(data.points[0])

	var length: float = maxf(curve.get_baked_length(), 1.0)
	_routes[data.id] = {
		"data": data,
		"curve": curve,
		"length": length,
		"stations": [],
	}
	_route_ids.append(data.id)


# ── Batched Geometry Builders (3 draw calls total) ───────────────────────────

func _build_tube_shell_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r_id: String in _route_ids:
		var entry: Dictionary = _routes[r_id]
		_append_tube(st, entry["curve"], entry["length"], entry["data"].tube_radius)
	for riser: Curve3D in _risers:
		_append_tube(st, riser, riser.get_baked_length(), 1.8)

	st.generate_normals()
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "TubeShells"
	mesh_inst.mesh = st.commit()
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader := load(TUBE_SHADER_PATH) as Shader
	if shader != null:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mesh_inst.material_override = mat
	add_child(mesh_inst)


func _append_tube(st: SurfaceTool, curve: Curve3D, length: float, radius: float) -> void:
	var steps: int = maxi(2, int(ceil(length / TUBE_SAMPLE_STEP)))

	var rings: Array[PackedVector3Array] = []
	var dists: Array[float] = []
	for i: int in steps + 1:
		var d: float = length * (float(i) / float(steps))
		var pos: Vector3 = curve.sample_baked(d)
		var tangent: Vector3 = _sample_tangent(curve, d, length)
		var ref_up: Vector3 = Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var side: Vector3 = tangent.cross(ref_up).normalized()
		var up_vec: Vector3 = side.cross(tangent).normalized()

		var ring := PackedVector3Array()
		ring.resize(TUBE_SIDES)
		for s: int in TUBE_SIDES:
			var a: float = TAU * float(s) / float(TUBE_SIDES)
			ring[s] = pos + (side * cos(a) + up_vec * sin(a)) * radius
		rings.append(ring)
		dists.append(d)

	for i: int in steps:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var v0: float = dists[i]
		var v1: float = dists[i + 1]
		for s: int in TUBE_SIDES:
			var s_next: int = (s + 1) % TUBE_SIDES
			var u0: float = float(s) / float(TUBE_SIDES)
			var u1: float = float(s + 1) / float(TUBE_SIDES)
			var p00: Vector3 = r0[s]
			var p01: Vector3 = r0[s_next]
			var p10: Vector3 = r1[s]
			var p11: Vector3 = r1[s_next]

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p01)


func _build_collar_clamps() -> void:
	var transforms: Array[Transform3D] = []
	for r_id: String in _route_ids:
		var entry: Dictionary = _routes[r_id]
		var data: TubeRouteData = entry["data"]
		var curve: Curve3D = entry["curve"]
		var length: float = entry["length"]
		var count: int = int(floor(length / CLAMP_SPACING))
		for i: int in count:
			var d: float = float(i) * CLAMP_SPACING
			var pos: Vector3 = curve.sample_baked(d)
			var tangent: Vector3 = _sample_tangent(curve, d, length)
			var ref_up: Vector3 = Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.92 else Vector3.UP
			var side: Vector3 = tangent.cross(ref_up).normalized()
			var up_vec: Vector3 = side.cross(tangent).normalized()
			var basis := Basis(side, tangent, up_vec)
			var scale_r: float = data.tube_radius * 0.5
			basis = basis.scaled_local(Vector3(scale_r, 1.0, scale_r))
			transforms.append(Transform3D(basis, pos))

	if transforms.is_empty():
		return

	var torus := TorusMesh.new()
	torus.inner_radius = 1.98
	torus.outer_radius = 2.42
	torus.rings = 10
	torus.ring_segments = 12

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.20, 0.22, 1.0)
	mat.metallic = 0.55
	mat.roughness = 0.58

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = torus
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TubeCollars"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)


func _build_stations() -> void:
	for r_id: String in _route_ids:
		var entry: Dictionary = _routes[r_id]
		var data: TubeRouteData = entry["data"]
		var curve: Curve3D = entry["curve"]
		var stations_list: Array = entry["stations"]

		for s_i: int in data.station_indices.size():
			var pt_idx: int = data.station_indices[s_i]
			if pt_idx < 0 or pt_idx >= data.points.size():
				continue
			var pt: Vector3 = data.points[pt_idx]
			var offset: float = curve.get_closest_offset(pt)
			var station := TubeStation.new()
			station.name = "Station_%s_%d" % [data.id, s_i]
			station.route_id = data.id
			station.station_index = s_i
			station.station_name = "%s #%d" % [data.display_name, s_i + 1]
			if data.id == "manifold_ring":
				station.station_name = "Sky Ring   /   F%d" % TRANSFER_FINGERS[s_i]
			station.destination_hint = _station_hint_for(data.id, s_i, pt.y)
			station.curve_offset = offset
			station.price = IrisRecords.FARES.shaft if data.id.begins_with("shaft_") or data.id == "manifold_ring" \
					else IrisRecords.FARES.tube
			station.accent_color = data.accent_color

			var ground: Vector2 = _get_floor(Vector2(pt.x, pt.z))
			station.position = Vector3(pt.x, ground.y, pt.z)
			station.foundation_depth += ground.y - ground.x
			if pt.y >= WorldSystems.STRATUM_DOGGERLAND_TOP:
				station.position.y = pt.y - TUBE_OVER_PLATFORM
				station.foundation_depth = TubeStation.SLAB
				station.has_parapet = true
				if is_equal_approx(pt.y, MANIFOLD_RING_Y):
					_face_transfer(station, Vector2(pt.x, pt.z))
				if data.id.begins_with("shaft_") and station.bridge_width == 0.0:
					## To the deck beside it: round Maruyama, or in from the end of a finger.
					station.rotation.y = atan2(SUMMIT_XZ.x - pt.x, 0.0 if data.id == "shaft_maruyama" else SUMMIT_XZ.y - pt.z)
					station.bridge_width = BRIDGE_WIDTH
			elif absf(pt.y - ground.y) > TUBE_OVER_PLATFORM + 1.0:
				var riser := Curve3D.new()
				riser.add_point(station.position)
				riser.add_point(pt)
				_risers.append(riser)
			if data.id == "spawn_feeder" and s_i == 0:
				## The street comes up from the spawn point (world/doggerland/): the
				## sign and the way out look down it.
				var street: Vector3 = WorldSystems.spawn_point - station.position
				station.rotation.y = atan2(street.x, street.z)
			elif data.id.begins_with("shaft_finger") or data.id.begins_with("shaft_axis"):
				if station.position.y < WorldSystems.STRATUM_DOGGERLAND_TOP:
					## Across the finger, to where everybody comes past.
					var out := (Vector2(pt.x, pt.z) - SUMMIT_XZ).angle()
					var across := -Vector2.from_angle(snappedf(out, TAU / SPOKE_COUNT)).orthogonal()
					station.rotation.y = atan2(across.x, across.y)
			else:
				_face_way(station)
			station.exit_position = station.transform * TubeStation.EXIT_OFFSET
			station.boarding_requested.connect(_on_boarding_requested)
			add_child(station)
			stations_list.append(station)


## Lowest and highest floor under a platform: the ground, or the deck over the ice.
func _get_floor(xz: Vector2) -> Vector2:
	const STEP: float = 0.16
	var ground := _ground.under(xz, TubeStation.PLATFORM_HALF)
	if ground.y > WorldSystems.SEA_LEVEL + 1.0:
		return ground
	return Vector2.ONE * (WorldSystems.DECK_LEVEL + STEP)


## A stop beside a way shows it the sign and the way out. The arch behind it would
## otherwise stand wherever north happens to be.
func _face_way(station: TubeStation) -> void:
	for way in WayMap.WAYS:
		var near := way.get_point(way.find(station.position)) - station.position
		if absf(near.y) < 3.0 and WayMap.get_room_beside(way, station.position) < BESIDE_A_WAY:
			station.rotation.y = atan2(near.x, near.z)
			return


## The two matching stations face each other. Non-transfer stops keep all rails.
func _face_transfer(station: TubeStation, point: Vector2) -> void:
	for finger: int in TRANSFER_FINGERS:
		var axis := Vector2.from_angle(TAU * float(finger) / SPOKE_COUNT)
		var ring := SUMMIT_XZ + axis * MANIFOLD_RING_RADIUS
		var shaft := _shaft_xz(finger)
		var heading: Vector2
		if point.distance_to(ring) < 0.1:
			heading = shaft - ring
		elif point.distance_to(shaft) < 0.1:
			heading = ring - shaft
		else:
			continue
		station.rotation.y = atan2(heading.x, heading.y)
		station.bridge_width = BRIDGE_WIDTH
		return


func _station_hint_for(route_id: String, station_idx: int, y_pos: float) -> String:
	if route_id == "spawn_feeder":
		return "→ Maruyama Hub" if station_idx == 0 else "↔ Shaft Transfer / Caldera"
	if route_id.begins_with("shaft_"):
		if y_pos < 500.0:
			return "↑ Manifold 1550m / Glare 2700m"
		if y_pos < 2200.0:
			return "F ↑ Glare   Shift+F ↓ Surface"
		return "↓ Manifold 1550m / Surface"
	if route_id == "manifold_ring":
		var next := TRANSFER_FINGERS[(station_idx + 1) % TRANSFER_FINGERS.size()]
		return "Next stop   →   F%d" % next
	if route_id == "finger_5":
		return "↔ Axis Express · Tange Spine"
	return "↔ Radial Ice Transit · %dm" % int(round(y_pos))


func _build_manifold_bridges() -> void:
	var mat_deck := StandardMaterial3D.new()
	mat_deck.albedo_color = Color(0.21, 0.24, 0.27, 1.0)
	mat_deck.metallic = 0.42
	mat_deck.roughness = 0.62

	var bridge_y: float = MANIFOLD_RING_Y - TUBE_OVER_PLATFORM
	for finger_i: int in TRANSFER_FINGERS:
		var a: float = TAU * float(finger_i) / float(SPOKE_COUNT)
		var ring_xz := SUMMIT_XZ + Vector2(cos(a), sin(a)) * MANIFOLD_RING_RADIUS
		var shaft_xz := _shaft_xz(finger_i)
		var delta: Vector2 = shaft_xz - ring_xz
		var span: float = delta.length() - 2.0 * TubeStation.PLATFORM_HALF
		var mid: Vector2 = (ring_xz + shaft_xz) * 0.5
		var yaw: float = atan2(delta.x, delta.y)

		var body := StaticBody3D.new()
		body.name = "ManifoldBridge_F%d" % finger_i
		body.collision_layer = CollisionLayers.FLOOR
		body.collision_mask = 0
		body.add_to_group("floor")
		body.transform = Transform3D(Basis.IDENTITY.rotated(Vector3.UP, yaw),
				Vector3(mid.x, bridge_y - TubeStation.SLAB * 0.5, mid.y))

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(BRIDGE_WIDTH, TubeStation.SLAB, span)
		col.shape = box
		body.add_child(col)

		var mesh_inst := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		mesh_inst.mesh = bm
		mesh_inst.material_override = mat_deck
		body.add_child(mesh_inst)
		var rails := SurfaceTool.new()
		## Local +X looks at the axis of the metro: there the rail leaves a way through to
		## the lift of its sky ring (HoverMetroSystem).
		for sign_x: float in [-1.0, 1.0]:
			var half := span * 0.5
			var gap := METRO_GAP * 0.5
			for piece: Vector2 in ([Vector2(-half, half)] if sign_x < 0.0 else [Vector2(-half, -gap), Vector2(gap, half)]):
				_add_bridge_rail(body, rails, sign_x * (BRIDGE_WIDTH - 0.12) * 0.5, piece)
		var guards := MeshInstance3D.new()
		guards.mesh = rails.commit()
		guards.material_override = mat_deck
		body.add_child(guards)
		add_child(body)


func _add_bridge_rail(body: StaticBody3D, rails: SurfaceTool, x: float, from_to: Vector2) -> void:
	var long := from_to.y - from_to.x
	var middle := Vector3(x, 0.0, (from_to.x + from_to.y) * 0.5)
	var rail_size := Vector3(0.12, TubeStation.PARAPET.y, long)
	var rail_pos := middle + Vector3.UP * (rail_size.y + TubeStation.SLAB) * 0.5
	var guard := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = rail_size
	guard.shape = shape
	guard.position = rail_pos
	body.add_child(guard)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.12, 0.12, long)
	for height: float in [0.08, 0.55, 1.04]:
		rails.append_from(bar, 0, Transform3D(Basis.IDENTITY,
				middle + Vector3.UP * (TubeStation.SLAB * 0.5 + height)))
	var post := BoxMesh.new()
	post.size = Vector3(0.12, rail_size.y, 0.12)
	var posts := maxi(roundi(long / 1.6), 1)
	for i in posts + 1:
		rails.append_from(post, 0, Transform3D(Basis.IDENTITY,
				rail_pos + Vector3.BACK * lerpf(-0.49, 0.49, float(i) / posts) * long))


func _build_support_pylons() -> void:
	var transforms: Array[Transform3D] = []
	for r_id: String in _route_ids:
		if r_id.begins_with("shaft_") or r_id == "manifold_ring":
			continue
		var entry: Dictionary = _routes[r_id]
		var curve: Curve3D = entry["curve"]
		var length: float = entry["length"]
		var count: int = maxi(1, int(floor(length / PYLON_SPACING)))
		for i: int in count + 1:
			var d: float = minf(float(i) * PYLON_SPACING, length)
			var is_at_station: bool = entry["stations"].any(func(station: TubeStation) -> bool:
				return absf(station.curve_offset - d) < PYLON_STATION_GAP)
			if is_at_station:
				continue
			var pos: Vector3 = curve.sample_baked(d)
			if pos.y > 420.0:
				continue
			var ground_y: float = _ground.under(Vector2(pos.x, pos.z), 1.0).x
			if pos.y - ground_y <= 4.0:
				continue
			var base_y: float = ground_y - 2.0
			var pylon_h: float = (pos.y - 2.0) - base_y
			var basis := Basis.IDENTITY.scaled_local(Vector3(1.0, pylon_h, 1.0))
			transforms.append(Transform3D(basis, Vector3(pos.x, base_y + pylon_h * 0.5, pos.z)))

	if transforms.is_empty():
		return

	var pylon_mesh := CylinderMesh.new()
	pylon_mesh.top_radius = 0.72
	pylon_mesh.bottom_radius = 0.98
	pylon_mesh.height = 1.0
	pylon_mesh.radial_segments = 8
	pylon_mesh.rings = 1

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.20, 0.23, 1.0)
	mat.metallic = 0.45
	mat.roughness = 0.68

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pylon_mesh
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TubeSupportPylons"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)


func _build_ambient_capsules() -> void:
	var pod_mesh := CapsuleMesh.new()
	pod_mesh.radius = 1.25
	pod_mesh.height = 4.6
	pod_mesh.radial_segments = 8
	pod_mesh.rings = 2

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.68, 0.24, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.92, 0.68, 0.24, 1.0)
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.35

	_ambient_multimesh = MultiMesh.new()
	_ambient_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_ambient_multimesh.mesh = pod_mesh
	_ambient_multimesh.instance_count = AMBIENT_CAPSULE_COUNT

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "AmbientTubeCapsules"
	mmi.multimesh = _ambient_multimesh
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)

	_ambient_state.clear()
	for i: int in AMBIENT_CAPSULE_COUNT:
		var r_id: String = _route_ids[i % _route_ids.size()]
		var entry: Dictionary = _routes[r_id]
		var length: float = entry["length"]
		var data: TubeRouteData = entry["data"]
		var start_offset: float = fmod(float(i) * 197.0, length)
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		_ambient_state.append({
			"route_id": r_id,
			"offset": start_offset,
			"dir": dir,
			"speed": data.speed * (0.85 + float(i % 4) * 0.1),
		})


func _build_player_pod() -> void:
	_player_pod = MeshInstance3D.new()
	_player_pod.name = "PlayerTransitPod"
	var mesh := CapsuleMesh.new()
	mesh.radius = 1.35
	mesh.height = 4.8
	mesh.radial_segments = 10
	mesh.rings = 3
	_player_pod.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.82, 0.90, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.24, 0.82, 0.90, 1.0)
	mat.emission_energy_multiplier = 1.2
	mat.roughness = 0.25
	_player_pod.material_override = mat
	_player_pod.visible = false
	_player_pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_player_pod)


# ── Runtime Updates ───────────────────────────────────────────────────────────

func _update_ambient_capsules(delta: float) -> void:
	if _ambient_multimesh == null:
		return
	for i: int in _ambient_state.size():
		var st: Dictionary = _ambient_state[i]
		var entry: Dictionary = _routes[st["route_id"]]
		var data: TubeRouteData = entry["data"]
		var curve: Curve3D = entry["curve"]
		var length: float = entry["length"]

		var offset: float = float(st["offset"]) + float(st["dir"]) * float(st["speed"]) * delta
		if data.is_loop:
			offset = fposmod(offset, length)
		else:
			if offset >= length:
				offset = length
				st["dir"] = -1.0
			elif offset <= 0.0:
				offset = 0.0
				st["dir"] = 1.0
		st["offset"] = offset

		var pos: Vector3 = curve.sample_baked(offset)
		var tangent: Vector3 = _sample_tangent(curve, offset, length) * float(st["dir"])
		var ref_up: Vector3 = Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var side: Vector3 = tangent.cross(ref_up).normalized()
		var up_vec: Vector3 = side.cross(tangent).normalized()
		_ambient_multimesh.set_instance_transform(i, Transform3D(Basis(side, tangent, up_vec), pos))


func _on_boarding_requested(station: TubeStation, rider: CharacterBody3D) -> void:
	if _ride_active or PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return
	if not _routes.has(station.route_id):
		return

	var entry: Dictionary = _routes[station.route_id]
	var data: TubeRouteData = entry["data"]

	_player = rider
	_ride_active = true
	_ride_route_id = station.route_id
	_ride_offset = station.curve_offset
	_ride_speed = data.speed
	_ride_origin_station = station
	_exit_at_next_station = false
	_ride_elapsed = 0.0
	var terminal := station.station_index == data.station_indices.size() - 1
	var reverse := station.station_index > 0 and InputSystems.is_sprint_held()
	_ride_direction = -1.0 if not data.is_loop and (terminal or reverse) else 1.0

	rider.visible = false
	rider.process_mode = Node.PROCESS_MODE_DISABLED
	_player_pod.visible = true
	PlayerState.set_mode(PlayerState.Mode.TUBE_TRANSIT)
	InputSystems.claim_interact(self)
	print("[TubeNetworkSystem] Boarded '%s' (route: %s, dir: %.0f)"
			% [station.station_name, data.id, _ride_direction])


func _update_player_ride(delta: float) -> void:
	if not is_instance_valid(_player) or not _routes.has(_ride_route_id):
		_finish_ride(null)
		return

	var entry: Dictionary = _routes[_ride_route_id]
	var data: TubeRouteData = entry["data"]
	var curve: Curve3D = entry["curve"]
	var length: float = entry["length"]
	var stations_list: Array = entry["stations"]

	_ride_elapsed += delta
	var prev_offset: float = _ride_offset
	_ride_offset += _ride_direction * _ride_speed * delta

	var arrived_station: TubeStation = null
	if data.is_loop:
		_ride_offset = fposmod(_ride_offset, length)
		if _exit_at_next_station and _ride_elapsed > 0.6:
			arrived_station = _find_crossed_station(stations_list, prev_offset, _ride_offset, true)
	else:
		if _ride_offset >= length:
			_ride_offset = length
			arrived_station = _find_nearest_station(stations_list, length)
		elif _ride_offset <= 0.0:
			_ride_offset = 0.0
			arrived_station = _find_nearest_station(stations_list, 0.0)
		elif _exit_at_next_station and _ride_elapsed > 0.6:
			arrived_station = _find_crossed_station(stations_list, prev_offset, _ride_offset, false)

	var pos: Vector3 = curve.sample_baked(_ride_offset)
	var tangent: Vector3 = _sample_tangent(curve, _ride_offset, length) * _ride_direction
	var ref_up: Vector3 = Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var side: Vector3 = tangent.cross(ref_up).normalized()
	var up_vec: Vector3 = side.cross(tangent).normalized()

	_player.global_position = pos
	_player_pod.global_transform = Transform3D(Basis(side, tangent, up_vec), pos)

	if arrived_station != null:
		_finish_ride(arrived_station)


func _finish_ride(dest_station: TubeStation) -> void:
	_ride_active = false
	_player_pod.visible = false
	InputSystems.release_interact(self)

	if is_instance_valid(_player):
		var exit_pos: Vector3 = _player.global_position
		if dest_station != null:
			exit_pos = dest_station.exit_position
		elif _ride_origin_station != null:
			exit_pos = _ride_origin_station.exit_position
		if _player.has_method("teleport_to"):
			_player.call("teleport_to", exit_pos)
		else:
			_player.global_position = exit_pos
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		_player.visible = true

	_ride_origin_station = null
	if PlayerState.mode == PlayerState.Mode.TUBE_TRANSIT:
		PlayerState.set_mode(PlayerState.Mode.ON_FOOT)
	if dest_station != null:
		print("[TubeNetworkSystem] Arrived at '%s'" % dest_station.station_name)


func _find_crossed_station(stations_list: Array, prev_off: float,
		curr_off: float, is_loop: bool) -> TubeStation:
	for s_obj: Variant in stations_list:
		var st := s_obj as TubeStation
		if st == null or st == _ride_origin_station:
			continue
		var off: float = st.curve_offset
		if not is_loop:
			var lo: float = minf(prev_off, curr_off)
			var hi: float = maxf(prev_off, curr_off)
			if off >= lo and off <= hi:
				return st
		else:
			var crossed := prev_off < off and off <= curr_off
			if curr_off < prev_off:
				crossed = off > prev_off or off <= curr_off
			if crossed:
				return st
	return null


func _find_nearest_station(stations_list: Array, target_off: float) -> TubeStation:
	var best: TubeStation = null
	var best_dist: float = INF
	for s_obj: Variant in stations_list:
		var st := s_obj as TubeStation
		if st == null:
			continue
		var d: float = absf(st.curve_offset - target_off)
		if d < best_dist:
			best_dist = d
			best = st
	return best


func _sample_tangent(curve: Curve3D, offset: float, length: float) -> Vector3:
	var a: float = clampf(offset - 2.0, 0.0, length)
	var b: float = clampf(offset + 2.0, 0.0, length)
	var dir: Vector3 = curve.sample_baked(b) - curve.sample_baked(a)
	if dir.length_squared() < 0.0001:
		return Vector3.FORWARD
	return dir.normalized()

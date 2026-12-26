# =============================================================================
# tube_network_system.gd — TubeNetworkSystem
#
# Scene-scoped (WORLD_SYSTEM_SCRIPTS): the pneumatic tubes of Blackrock across the
# 10 x 10 x 4 km world. Where the lines go, where they stop, and what is built of it.
# Who rides: TubeService sends a pod to the player, TubeTraffic keeps the others going.
#
# Alignment with the transit fingers of the city (city_layout.gd):
#   - SUMMIT = (-2.426, 37.574)
#   - SPOKE_COUNT = 6, FINGER_REACH = [2700, 2000, 3400, 0, 2300, 4450]
#   - Finger 3 is the open bay (no tube); Finger 5 is the NE Axis to sea.
#   - Stations sit at 1650 / 2210 / 2770 / 3330 / 3890 m along fingers.
#
# Where everything stands:
#   - Lines keep to the avenues and are laid over the ground (GroundHeight), so
#     they climb the caldera rim instead of running through it.
#   - A station stands on the ground under its line, or on the deck over it, and a LEG
#     joins the two: up from the crown of the gate, or down through its floor. In the
#     sky it is a platform with a parapet.
#   - A shaft goes through its stations. Its tube is left out where the gate stands.
#   - The ring passes over the bridges where people change, not through them.
#   - The Maruyama hub stands beside the landmark, whose walls are 44 m from the summit.
#
# Everything that is drawn many times is one mesh or lies in cells (Copies).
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
## On the shore the decks begin, and there it goes under them, this much over the ground at
## the least.
const SHORE_M: float = 1390.0
const SHORE_CLEARANCE: float = 4.5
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

const TUBE_SIDES: int = 12
const TUBE_SAMPLE_STEP: float = GroundHeight.LINE_STEP
const CLAMP_SPACING: float = 28.0
## A leg from a gate to its line is a tube as wide as those along the fingers.
const LEG_RADIUS: float = 2.0
## Where people change, the ring climbs over their heads and goes round the shaft beside
## it: so high over the platform its axis is, so far out, and over so many metres either way.
const RING_OVER: float = 8.5
const RING_ASIDE: float = 7.5
const RING_FLAT: float = 20.0
const RING_CLIMBS: float = 95.0
## Straight up out of the crown first, then over to the ring.
const RING_LEG_BENDS: float = 3.8
## A line that ends over a stop bends down to it that far from its corner, metres.
const ELBOW: float = 8.0
## Where the axis express of the metro stops as well.
const AXIS_STOPS: Array[String] = ["AXIS GATE", "TANGE", "BRANCH ROW", "MIDWAY", "OUTER ICE"]

## Every stop of every line.
var stops: Array[TubeStation] = []

## By id: { data, path, stations }.
var _routes: Dictionary[String, Dictionary] = {}
var _route_ids: Array[String] = []
var _ground: GroundHeight = null
var _service: TubeService


func _ready() -> void:
	set_meta(Underfoot.META, Underfoot.METAL)
	name = "TubeNetworkSystem"
	_ground = GroundHeight.new(get_tree())
	_define_routes()
	_build_stations()
	_build_manifold_bridges()
	_build_tube_shell_mesh()
	_build_collar_clamps()
	_build_support_pylons()
	_service = TubeService.new(self)
	add_child(_service)
	add_child(TubeTraffic.new(self, _service))
	print("[TubeNetworkSystem] Ready: %d routes, %d stations" % [_route_ids.size(), stops.size()])


func on_world_ready(context: WorldContext) -> void:
	_service.serve(context.player as CharacterBody3D)
	add_to_group(Heard.GROUP)


## The air that stands in a shaft.
func tell(heard: Heard) -> void:
	for stop in stops:
		heard.hum(stop.get_instance_id(), &"station", stop.global_position + Vector3.UP * 2.0)


# ── Finding one's way (TubeService, TubeTraffic) ──────────────────────────────

func get_route_ids() -> Array[String]:
	return _route_ids


func get_line(route_id: String) -> TubePath:
	return _routes[route_id]["path"]


func get_data(route_id: String) -> TubeRouteData:
	return _routes[route_id]["data"]


func get_speed(stop: TubeStation) -> float:
	return get_data(stop.route_id).speed


## Which way along the line one goes from a stop: 1 or -1. From either end inwards.
func get_way(stop: TubeStation, is_back: bool) -> float:
	if get_data(stop.route_id).is_loop:
		return 1.0
	var is_last: bool = stop.station_index == _routes[stop.route_id]["stations"].size() - 1
	return -1.0 if is_last or is_back and stop.station_index > 0 else 1.0


## Where the line ends that way. Round a ring one comes back to where one was.
func get_terminus(stop: TubeStation, is_back: bool) -> TubeStation:
	if get_data(stop.route_id).is_loop:
		return stop
	return _routes[stop.route_id]["stations"][-1 if get_way(stop, is_back) > 0.0 else 0]


## The first stop of the same line at least that far on.
func get_next_stop(from: TubeStation, at: float, way: float, least: float) -> TubeStation:
	var best: TubeStation = null
	var nearest := INF
	for stop: TubeStation in _routes[from.route_id]["stations"]:
		var away := _get_way_to(from.route_id, at, stop.join_at, way)
		if away < least and get_data(from.route_id).is_loop:
			away += get_line(from.route_id).length
		if away >= least and away < nearest:
			nearest = away
			best = stop
	return best


## The middle of a pod all the way from gate to gate.
func find_ride(from: TubeStation, to: TubeStation, way: float) -> PackedVector3Array:
	var points := from.leg.points.duplicate()
	points.append_array(find_way_on(from, from.join_at, to, way))
	return points


## The rest of it from somewhere on the line.
func find_way_on(from: TubeStation, at: float, to: TubeStation, way: float) -> PackedVector3Array:
	var away := _get_way_to(from.route_id, at, to.join_at, way)
	if away < 0.5 and get_data(from.route_id).is_loop:
		away += get_line(from.route_id).length
	var points := _get_line_points(from.route_id, at, away, way)
	var into := to.leg.points.duplicate()
	into.reverse()
	points.append_array(into)
	return points


## Which way along the line an empty pod comes: from where there is more of it.
func get_way_in(to: TubeStation) -> float:
	return 1.0 if get_data(to.route_id).is_loop or to.join_at > get_line(to.route_id).length * 0.5 else -1.0


## Is there that much more line behind the stop?
func goes_on(stop: TubeStation, afar: float) -> bool:
	var on := stop.join_at + get_way_in(stop) * afar
	return get_data(stop.route_id).is_loop or on > 0.0 and on < get_line(stop.route_id).length


## Into a gate from there on the line.
func find_way_in(to: TubeStation, from: float, way: float) -> PackedVector3Array:
	var points := PackedVector3Array([get_line(to.route_id).get_point(from)])
	points.append_array(find_way_on(to, from, to, way))
	return points


## Out of a gate and that far on.
func find_way_out(from: TubeStation, way: float, afar: float) -> PackedVector3Array:
	var points := from.leg.points.duplicate()
	points.append_array(_get_line_points(from.route_id, from.join_at, afar, way))
	points.append(get_line(from.route_id).get_point(keep_on_line(from, from.join_at + way * afar)))
	return points


func keep_on_line(stop: TubeStation, at: float) -> float:
	var length := get_line(stop.route_id).length
	return fposmod(at, length) if get_data(stop.route_id).is_loop else clampf(at, 0.0, length)


## What the board says on the way.
func describe(goal: TubeStation, next: TubeStation, is_getting_out: bool, height: float) -> String:
	var first := "TO " + goal.place
	if is_shaft(goal.route_id):
		first = "%d M   TO %s" % [roundi(height), goal.place]
	elif get_data(goal.route_id).is_loop and not is_getting_out:
		first = "ONCE ROUND THE RING"
	if is_getting_out:
		return first + "\nSTOPS THERE"
	if next == null or next == goal:
		return first + "\nNEXT STOP"
	return first + "\nF   OUT AT " + next.place


## Metres on that way, below 0 for what lies behind. On a ring nothing does.
func _get_way_to(route_id: String, from: float, to: float, way: float) -> float:
	var away := (to - from) * way
	return fposmod(away, get_line(route_id).length) if get_data(route_id).is_loop else away


## Its bends from there on, so many metres, without either end.
func _get_line_points(route_id: String, from: float, away: float, way: float) -> PackedVector3Array:
	var line := get_line(route_id)
	var to := from + way * away
	var points := PackedVector3Array()
	if get_data(route_id).is_loop and to > line.length:
		points = line.get_points(from, line.length + 1.0)
		points.append_array(line.get_points(0.0, to - line.length))
		return points
	points = line.get_points(minf(from, to), maxf(from, to))
	if way < 0.0:
		points.reverse()
	return points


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

		for dist: float in get_finger_stops(finger):
			pts.append(Vector3(SUMMIT_XZ.x + dir.x * dist, FINGER_TUBE_Y, SUMMIT_XZ.y + dir.y * dist))
			station_idx.append(pts.size() - 1)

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

	# 4. Closed Manifold Sky Ring (r = 1664 m aligned to finger shafts).
	var ring_pts := PackedVector3Array()
	var ring_stations := PackedInt32Array()
	const CORNERS: int = 24
	for i in CORNERS:
		var corner := _get_ring_corner(i, CORNERS)
		if i % (CORNERS / SPOKE_COUNT) != 0 or not i / (CORNERS / SPOKE_COUNT) in TRANSFER_FINGERS:
			ring_pts.append(corner)
			continue
		var out := (corner - _on_map(SUMMIT_XZ, corner.y)).normalized()
		var before := corner.direction_to(_get_ring_corner(i - 1, CORNERS))
		var after := corner.direction_to(_get_ring_corner(i + 1, CORNERS))
		for step in range(-7, 8):
			var far := absf(step) / 7.0 * RING_CLIMBS
			var over := 1.0 - smoothstep(RING_FLAT, RING_CLIMBS, far)
			if step == 0:
				ring_stations.append(ring_pts.size())
			ring_pts.append(corner + (before if step < 0 else after) * far
					+ (out * RING_ASIDE + Vector3.UP * (RING_OVER - TUBE_OVER_PLATFORM)) * over)
	_register_route(_make_route("manifold_ring", "Manifold Sky Ring", 115.0, 2.2, true,
			ring_pts, ring_stations, Color(0.88, 0.72, 0.34, 1.0), false))


func _get_ring_corner(i: int, of: int) -> Vector3:
	return _on_map(SUMMIT_XZ + Vector2.from_angle(TAU * i / of) * MANIFOLD_RING_RADIUS, MANIFOLD_RING_Y)


## Of the stops along a finger over the ice, metres from Maruyama. The planner of the
## decks asks as well.
static func get_finger_stops(finger: int) -> PackedFloat32Array:
	var stops := PackedFloat32Array()
	var dist := STATION_FIRST_M
	while dist <= FINGER_REACH[finger] - 40.0:
		stops.append(dist)
		dist += STATION_STEP_M
	return stops


## The stops on the decks over the ice: there is a hole in the deck under each, half of its
## side TubeStation.WELL.
static func get_wells() -> PackedVector3Array:
	var wells := PackedVector3Array()
	for finger in FINGER_REACH.size():
		for away in get_finger_stops(finger):
			var at := SUMMIT_XZ + Vector2.from_angle(TAU * finger / SPOKE_COUNT) * away
			wells.append(Vector3(at.x, WorldSystems.DECK_LEVEL, at.y))
	return wells


## Where something may stand that reaches from the decks down to the ice: beside the tube
## of a finger, which runs under them. `half` is half as wide as it is.
static func step_aside(place: Vector3, half: float) -> Vector3:
	var out := Vector2(place.x, place.z) - SUMMIT_XZ
	var room := LEG_RADIUS + half + 0.2
	for finger in FINGER_REACH.size():
		var stops := get_finger_stops(finger)
		var along := Vector2.from_angle(TAU * finger / SPOKE_COUNT)
		if stops.is_empty() or out.dot(along) < STATION_FIRST_M * 0.5 or out.dot(along) > stops[-1] + room:
			continue
		var aside := out.dot(along.orthogonal())
		if absf(aside) < room:
			var by := along.orthogonal() * (room * (1.0 if aside >= 0.0 else -1.0) - aside)
			return place + Vector3(by.x, 0.0, by.y)
	return place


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
		for i in points.size():
			var on_map := Vector2(points[i].x, points[i].z)
			if on_map.distance_to(SUMMIT_XZ) > SHORE_M:
				points[i].y = maxf(FINGER_TUBE_Y, _ground.at(on_map) + SHORE_CLEARANCE)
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
	var points := data.points
	if data.is_loop:
		points.append(points[0])
	_routes[data.id] = {"data": data, "path": TubePath.new(points), "stations": []}
	_route_ids.append(data.id)


static func is_shaft(route_id: String) -> bool:
	return route_id.begins_with("shaft_")


# ── What is built ─────────────────────────────────────────────────────────────

func _build_tube_shell_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_id in _route_ids:
		var data := get_data(r_id)
		for piece in _get_open_pieces(r_id):
			_append_tube(st, get_line(r_id), piece.x, piece.y, data.tube_radius, data.is_loop)
	for stop in stops:
		var leg := _get_leg_tube(stop)
		if leg != null:
			_append_tube(st, leg, 0.0, leg.length, LEG_RADIUS)
	st.generate_normals()
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "TubeShells"
	mesh_inst.mesh = st.commit()
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load(TUBE_SHADER_PATH) as Shader
	mesh_inst.material_override = mat
	add_child(mesh_inst)


## A shaft is not there where its gates stand, and an elbow is part of the leg.
func _get_open_pieces(route_id: String) -> Array[Vector2]:
	var line := get_line(route_id)
	var along: Array = _routes[route_id]["stations"]
	if get_data(route_id).is_loop:
		return [Vector2(0.0, line.length)]
	if not is_shaft(route_id):
		return [Vector2(along[0].join_at, along[-1].join_at)]
	var pieces: Array[Vector2] = []
	var from := 0.0
	var foot := line.points[0].y
	for stop: TubeStation in along:
		var floor_at := stop.position.y - foot
		if stop.has_well:
			pieces.append(Vector2(from, floor_at - TubeStation.WELL_DEPTH))
		from = floor_at + TubeStation.CROWN
	if line.length > from + 0.1:
		pieces.append(Vector2(from, line.length))
	return pieces


## From the crown up, or from under the well down.
func _get_leg_tube(stop: TubeStation) -> TubePath:
	if is_shaft(stop.route_id):
		return null
	var points := stop.leg.points.duplicate()
	points[0] = stop.position + Vector3.UP * (-TubeStation.WELL_DEPTH if stop.has_well else TubeStation.CROWN)
	return TubePath.new(points)


func _append_tube(st: SurfaceTool, line: TubePath, from: float, to: float, radius: float,
		is_loop: bool = false) -> void:
	var places := PackedFloat32Array([from])
	for mark in line.marks:
		if mark > from + 0.05 and mark < to - 0.05:
			places.append(mark)
	places.append(to)
	var all := PackedFloat32Array()
	for i in places.size() - 1:
		var steps := maxi(ceili((places[i + 1] - places[i]) / TUBE_SAMPLE_STEP), 1)
		for step in steps:
			all.append(lerpf(places[i], places[i + 1], float(step) / steps))
	all.append(to)

	var rings: Array[PackedVector3Array] = []
	for at in all:
		var frame := _get_frame(line, at, is_loop)
		var ring := PackedVector3Array()
		for s in TUBE_SIDES:
			var a := TAU * (s + 0.5) / TUBE_SIDES
			ring.append(frame * (Vector3(cos(a), 0.0, sin(a)) * radius))
		rings.append(ring)
	for i in rings.size() - 1:
		for s in TUBE_SIDES:
			var next := (s + 1) % TUBE_SIDES
			var left := float(s) / TUBE_SIDES
			var right := float(s + 1) / TUBE_SIDES
			for corner: Array in [
					[rings[i][s], left, all[i]], [rings[i + 1][s], left, all[i + 1]], [rings[i + 1][next], right, all[i + 1]],
					[rings[i][s], left, all[i]], [rings[i + 1][next], right, all[i + 1]], [rings[i][next], right, all[i]]]:
				st.set_uv(Vector2(corner[1], corner[2]))
				st.add_vertex(corner[0])


## A place on a line, Y along it.
func _get_frame(line: TubePath, at: float, is_loop: bool = false) -> Transform3D:
	var before := line.get_direction(maxf(at - 0.05, 0.0))
	var after := line.get_direction(minf(at + 0.05, line.length))
	if is_loop and (at < 0.05 or at > line.length - 0.05):
		before = line.get_direction(line.length)
		after = line.get_direction(0.0)
	var along := (before + after).normalized()
	var side := _get_side(line, along)
	return Transform3D(Basis(side, along, side.cross(along)), line.get_point(at))


## Level, and for what goes straight up first the same all the way: it bends in one plane,
## and the glass would be twisted where the side changes.
func _get_side(line: TubePath, along: Vector3) -> Vector3:
	if absf(line.get_direction(0.0).y) < 0.98:
		return along.cross(Vector3.UP).normalized()
	var out := line.points[-1] - line.points[0]
	out.y = 0.0
	return Vector3.RIGHT if out.length() < 0.1 else Vector3.UP.cross(out).normalized()


func _build_collar_clamps() -> void:
	var places: Array[Transform3D] = []
	for r_id in _route_ids:
		var width := get_data(r_id).tube_radius / LEG_RADIUS
		for piece in _get_open_pieces(r_id):
			_add_collars(places, get_line(r_id), piece, width)
	for stop in stops:
		var leg := _get_leg_tube(stop)
		if leg != null:
			_add_collars(places, leg, Vector2(0.0, leg.length), 1.0)
	var model := TubePod.MODEL.instantiate()
	var mesh := Copies.make_mesh((model.get_node(^"Collar") as MeshInstance3D).mesh.surface_get_arrays(0))
	model.free()
	var finish := ShaderMaterial.new()
	finish.shader = HoverFleet.FINISH
	Copies.add(self, "TubeCollars", mesh, places, finish)


func _add_collars(places: Array[Transform3D], line: TubePath, piece: Vector2, width: float) -> void:
	var count := floori((piece.y - piece.x) / CLAMP_SPACING)
	for i in range(1, count):
		var frame := _get_frame(line, piece.x + CLAMP_SPACING * i)
		places.append(frame * Transform3D(Basis.from_scale(Vector3(width, 1.0, width)), Vector3.ZERO))


func _build_stations() -> void:
	for r_id in _route_ids:
		var data := get_data(r_id)
		var line := get_line(r_id)
		for s_i in data.station_indices.size():
			var pt_idx := data.station_indices[s_i]
			var pt := data.points[pt_idx]
			var station := TubeStation.new()
			station.name = "Station_%s_%d" % [data.id, s_i]
			station.route_id = data.id
			station.station_index = s_i
			station.curve_offset = line.marks[pt_idx]
			station.price = IrisRecords.FARES.shaft if is_shaft(data.id) or data.is_loop \
					else IrisRecords.FARES.tube
			station.accent_color = data.accent_color
			var ground := _get_floor(Vector2(pt.x, pt.z))
			station.position = Vector3(pt.x, ground.y, pt.z)
			station.foundation_depth += ground.y - ground.x
			if pt.y >= WorldSystems.STRATUM_DOGGERLAND_TOP:
				_hang_in_the_sky(station, pt)
			elif data.id == "spawn_feeder" and s_i == 0:
				## The street comes up to it from the spawn point (world/doggerland/): the
				## sign and the way out look down it.
				var street := WorldSystems.spawn_point - station.position
				station.rotation.y = atan2(street.x, street.z)
			else:
				var looks_at_a_way := _turn_station(station, pt)
				if station.position.y > WorldSystems.DECK_LEVEL + 1.0:
					if not looks_at_a_way:
						_stand_on_the_slope(station)
					_lead_to_the_ground(station)
			_join(station, pt)
			_name_station(station)
			add_child(station)
			stops.append(station)
			_routes[r_id]["stations"].append(station)


func _hang_in_the_sky(station: TubeStation, pt: Vector3) -> void:
	station.foundation_depth = TubeStation.SLAB
	station.has_parapet = true
	if is_shaft(station.route_id):
		station.position.y = pt.y - TUBE_OVER_PLATFORM
	else:
		## The ring passes to one side, over the platform.
		var finger := TRANSFER_FINGERS[station.station_index]
		var stands := SUMMIT_XZ + Vector2.from_angle(TAU * finger / SPOKE_COUNT) * MANIFOLD_RING_RADIUS
		station.position = _on_map(stands, WorldSystems.MANIFOLD_LEVEL)
	if is_equal_approx(station.position.y, WorldSystems.MANIFOLD_LEVEL):
		_face_transfer(station, Vector2(station.position.x, station.position.z))
	if is_shaft(station.route_id) and station.bridge_width == 0.0:
		## To the deck beside it: round Maruyama, or in from the end of a finger.
		station.rotation.y = atan2(SUMMIT_XZ.x - pt.x, 0.0 if station.route_id == "shaft_maruyama" else SUMMIT_XZ.y - pt.z)
		station.bridge_width = BRIDGE_WIDTH


## To whoever comes by. False where nobody does.
func _turn_station(station: TubeStation, pt: Vector3) -> bool:
	if station.route_id.begins_with("shaft_finger") or station.route_id.begins_with("shaft_axis"):
		## Across the finger, to where everybody comes past.
		var out := (Vector2(pt.x, pt.z) - SUMMIT_XZ).angle()
		var across := -Vector2.from_angle(snappedf(out, TAU / SPOKE_COUNT)).orthogonal()
		station.rotation.y = atan2(across.x, across.y)
		return true
	return _face_way(station)


## Along the slope and not into it: where one comes to its door on the level. And where
## people change, to the same side as the stop they come from.
func _stand_on_the_slope(station: TubeStation) -> void:
	const TURNS: int = 16
	const COMES_FROM: float = 8.0
	const OTHER_SIDE: float = 3.0
	var least := INF
	var best := 0.0
	var hub: TubeStation = _routes["spawn_feeder"]["stations"][1] if station.route_id == "shaft_maruyama" else null
	for i in TURNS:
		var yaw := TAU * i / TURNS
		var heights := PackedFloat32Array()
		for before in range(0, 5):
			heights.append(_get_ground(station, yaw, 0.0, TubeStation.PLATFORM_HALF + COMES_FROM * before / 4.0))
		heights.sort()
		var cost := heights[-1] - heights[0]
		if hub != null:
			cost += OTHER_SIDE * (0.5 - 0.5 * cos(yaw - hub.rotation.y))
		if cost < least:
			least = cost
			best = yaw
	station.rotation.y = best
	## Nothing of the hill comes up through it.
	var under := PackedFloat32Array()
	for x in range(-2, 3):
		for z in range(-2, 3):
			under.append(_get_ground(station, best, x * TubeStation.PLATFORM_HALF * 0.5, z * TubeStation.PLATFORM_HALF * 0.5))
	under.sort()
	station.position.y = under[-1] + 0.03
	station.foundation_depth = TubeStation.SLAB + under[-1] - under[0]


func _lead_to_the_ground(station: TubeStation) -> void:
	const MOST: int = 30
	while station.steps < MOST:
		var foot := _get_ground(station, station.rotation.y, 0.0,
				TubeStation.PLATFORM_HALF + TubeStation.STEP_RUN * station.steps)
		if station.position.y - TubeStation.STEP_RISE * station.steps - foot <= 0.1:
			return
		station.steps += 1


## The height of the ground at a place in the frame of a station that looks that way.
func _get_ground(station: TubeStation, yaw: float, x: float, z: float) -> float:
	var at := station.position + Basis(Vector3.UP, yaw) * Vector3(x, 0.0, z)
	return _ground.at(Vector2(at.x, at.z))


## Its leg: from the middle of a pod that stands in the gate to the line.
func _join(station: TubeStation, pt: Vector3) -> void:
	var line := get_line(station.route_id)
	var from := station.position + Vector3.UP * (TubeStation.FLOOR_AT + TubePod.MIDDLE)
	var points := PackedVector3Array([from])
	if is_shaft(station.route_id):
		station.join_at = maxf(from.y - line.points[0].y, 0.0)
		points.append(line.get_point(station.join_at))
		station.has_cap = station.station_index == _routes[station.route_id]["data"].station_indices.size() - 1
		station.has_well = station.station_index > 0
	else:
		station.join_at = station.curve_offset
		station.has_cap = pt.y < station.position.y
		station.has_well = station.has_cap
		var is_at_end := station.join_at < 1.0 or station.join_at > line.length - 1.0
		if get_data(station.route_id).is_loop:
			var over := _on_map(Vector2(from.x, from.z), pt.y)
			points.append_array(_bend(station.position + Vector3.UP * RING_LEG_BENDS, over, pt))
		elif is_at_end and not station.has_cap:
			station.join_at = clampf(station.join_at, ELBOW, line.length - ELBOW)
			points.append_array(_bend(pt + Vector3.DOWN * ELBOW, pt, line.get_point(station.join_at)))
		else:
			points.append(pt)
	station.leg = TubePath.new(points)


## Round a corner.
func _bend(from: Vector3, corner: Vector3, to: Vector3) -> PackedVector3Array:
	const STEPS: int = 8
	var points := PackedVector3Array()
	for i in STEPS + 1:
		var part := float(i) / STEPS
		points.append(from.lerp(corner, part).lerp(corner.lerp(to, part), part))
	return points


func _name_station(station: TubeStation) -> void:
	var id := station.route_id
	var at := station.station_index
	var last := get_data(id).station_indices.size() - 1
	if is_shaft(id):
		station.place = ["GROUND", "MANIFOLD", "GLARE"][at]
		station.station_name = "%s SHAFT   %s" % [_get_shaft_name(id), station.place]
		station.board = ["F   UP TO THE GLARE", "F   UP TO THE GLARE\nSHIFT + F   DOWN", "F   DOWN TO THE GROUND"][at]
		station.destination_hint = [
			"F  ↑ MANIFOLD, GLARE", "F  ↑ GLARE     SHIFT+F  ↓ GROUND", "F  ↓ MANIFOLD, GROUND"][at]
		if id == "shaft_maruyama" and at == 0:
			station.board += "\nCALDERA LINE   OUT, " + _get_side_of(station, HUB_XZ)
		return
	if get_data(id).is_loop:
		station.place = HoverMetroSystem.FINGER_NAMES[TRANSFER_FINGERS[at]]
		station.station_name = "SKY RING   " + station.place
		var others := PackedStringArray()
		for on in range(1, TRANSFER_FINGERS.size()):
			others.append(HoverMetroSystem.FINGER_NAMES[TRANSFER_FINGERS[(at + on) % TRANSFER_FINGERS.size()]])
		station.destination_hint = "F  → " + ", ".join(others)
		station.board = "F   ROUND THE RING\nBY " + ", ".join(others)
		return
	station.place = _get_place_name(id, at)
	station.station_name = station.place
	var on := _get_place_name(id, last)
	var back := _get_place_name(id, 0)
	if at == 0 or at == last:
		station.destination_hint = "F  → " + (on if at == 0 else back)
		station.board = "F   TO " + (on if at == 0 else back)
		if id == "spawn_feeder" and at == last:
			station.board += "\nSHAFT UP   OUT, " + _get_side_of(station, HUB_SHAFT_XZ)
	else:
		station.destination_hint = "F  → %s     SHIFT+F  ← %s" % [on, back]
		station.board = "F   TO %s\nSHIFT + F   TO %s" % [on, back]


## Of somebody who comes out of its door.
func _get_side_of(station: TubeStation, place: Vector2) -> String:
	var aside := (station.transform.affine_inverse() * _on_map(place, station.position.y)).x
	return "THEN LEFT" if aside > 0.0 else "THEN RIGHT"


func _get_shaft_name(route_id: String) -> String:
	if route_id == "shaft_maruyama":
		return "MARUYAMA"
	return "AXIS" if route_id == "shaft_axis_5" else HoverMetroSystem.FINGER_NAMES[int(route_id.right(1))]


func _get_place_name(route_id: String, at: int) -> String:
	if route_id == "spawn_feeder":
		return ["CALDERA", "MARUYAMA"][at]
	var finger := int(route_id.right(1))
	var is_axis := finger == 5
	var side := "AXIS" if is_axis else HoverMetroSystem.FINGER_NAMES[finger]
	if at == 0:
		return side + " RIM"
	if is_axis:
		return AXIS_STOPS[at - 1]
	return side if at == 1 else "%s %d" % [side, at]


## Lowest and highest floor under a platform: the ground, or the deck over the ice.
func _get_floor(xz: Vector2) -> Vector2:
	const STEP: float = 0.16
	var ground := _ground.under(xz, TubeStation.PLATFORM_HALF)
	if ground.y > WorldSystems.SEA_LEVEL + 1.0:
		return ground
	return Vector2.ONE * (WorldSystems.DECK_LEVEL + STEP)


## A stop beside a way shows it the sign and the way out. The arch behind it would
## otherwise stand wherever north happens to be.
func _face_way(station: TubeStation) -> bool:
	for way in WayMap.WAYS:
		var near := way.get_point(way.find(station.position)) - station.position
		if absf(near.y) < 3.0 and WayMap.get_room_beside(way, station.position) < BESIDE_A_WAY:
			station.rotation.y = atan2(near.x, near.z)
			return true
	return false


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
	for r_id in _route_ids:
		if is_shaft(r_id) or get_data(r_id).is_loop:
			continue
		var line := get_line(r_id)
		var length := line.length
		var count: int = maxi(1, int(floor(length / PYLON_SPACING)))
		for i: int in count + 1:
			var d: float = minf(float(i) * PYLON_SPACING, length)
			var is_at_station: bool = _routes[r_id]["stations"].any(func(station: TubeStation) -> bool:
				return absf(station.curve_offset - d) < PYLON_STATION_GAP)
			if is_at_station:
				continue
			var pos: Vector3 = line.get_point(d)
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

	Copies.add(self, "TubeSupportPylons", pylon_mesh, transforms, mat)

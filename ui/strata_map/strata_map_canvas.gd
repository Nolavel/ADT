# =============================================================================
# strata_map_canvas.gd — Interactive vector drafting chart for the 10-km Strata
# Map Atlas ([M]).
#
# Renders real live world geometry per stratum (0 = Doggerland, 1 = Manifold,
# 2 = Glare) in the project's torn India-ink + warm paper/brass/brick canon
# (docs/visual_language.md §10), harmonized with in-world TubeMap line hues:
#   - Island / frozen-sea drafting rings and walkable WayMap paths
#   - Pneumatic tube lines & bell stops (TubeSystem.plan, muted TubeMap colors)
#   - HoverMetro lines M1/M2/M3, stations, and live moving MetroTrains
#   - Vertical glass lift shafts (ShaftSystem) spanning all three strata
#   - Live player brass chevron & heading (or ghosted XZ projection on other strata)
#   - Smooth wheel zoom, LMB drag pan, dynamic metric scale bar, and N compass
# =============================================================================
class_name StrataMapCanvas
extends Control

signal waypoint_changed(active: bool, xz: Vector2, stratum: int, label: String)

enum PoiKind { FOOD, BED, MED, SPECIAL }

const SUMMIT_XZ := Vector2(-2.426, 37.574)
const RING_RADIUS_M: float = 1650.0
const ISLAND_RADIUS_M: float = 640.0
const OUTER_RING_M: float = 3400.0

const MIN_ZOOM: float = 0.55
const MAX_ZOOM: float = 4.8
const SNAP_RADIUS_PX: float = 18.0
const HOVER_RADIUS_PX: float = 14.0

const COL_SOOT := Color(0.018, 0.014, 0.010, 0.96)
const COL_ISLAND_FILL := Color(0.11, 0.095, 0.075, 0.34)
const COL_GRID := Color(0.94, 0.89, 0.78, 0.085)
const COL_GRID_RING := Color(0.94, 0.89, 0.78, 0.14)
const COL_WAY := Color(0.86, 0.81, 0.71, 0.24)
const COL_PAPER := Color(0.94, 0.89, 0.78, 0.94)
const COL_PAPER_MUTED := Color(0.84, 0.79, 0.69, 0.64)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.98, 0.88, 0.62, 1.0)
const COL_BRICK := Color(0.86, 0.33, 0.22, 0.96)
const COL_M1 := Color(0.89, 0.68, 0.27, 0.96)
const COL_M2 := Color(0.85, 0.39, 0.24, 0.96)
const COL_M3 := Color(0.50, 0.78, 0.79, 0.94)
const COL_SHAFT := Color(0.92, 0.47, 0.26, 0.96)
const COL_POI_FOOD := Color(0.62, 0.80, 0.44, 0.96)
const COL_POI_BED := Color(0.76, 0.68, 0.92, 0.96)
const COL_POI_MED := Color(0.90, 0.34, 0.28, 0.98)
const COL_POI_SPECIAL := Color(0.96, 0.88, 0.68, 0.98)
const COL_PIN := Color(0.96, 0.68, 0.30, 0.98)

## Static landmark anchors on Doggerland (matches docs/NOW.md & city layout).
const DOGGERLAND_LANDMARKS: Array[Dictionary] = [
	{"name": "LOWER DOGGERLAND", "xz": Vector2(180.0, -340.0)},
	{"name": "WEST SHORE", "xz": Vector2(-560.0, -140.0)},
	{"name": "RELAY THREE", "xz": Vector2(1535.7, 285.4)},
	{"name": "WETA TOWER", "xz": Vector2(222.0, -1682.2)},
]

var stratum_level: int = 0
var player_pos: Vector3 = Vector3.ZERO
var player_forward_xz: Vector2 = Vector2(0.0, -1.0)
var player_stratum: int = 0
var metro_lines: Array[Dictionary] = []
## Survival POIs collected passively by StrataMapAtlas: { kind, stratum, xz, label }.
var pois: Array[Dictionary] = []
## Live OnAir bounty price per stratum [Doggerland, Manifold, Glare].
var stratum_wanted_prices: Array[int] = [0, 0, 0]
var eye_is_shut: bool = false

var _pan_world: Vector2 = SUMMIT_XZ + Vector2(240.0, -220.0)
var _zoom: float = 1.0
var _base_px_per_m: float = 0.088
var _dragging: bool = false
var _drag_last_mouse: Vector2 = Vector2.ZERO
var _hover_px: Vector2 = Vector2(-1.0, -1.0)
var _hover_inside: bool = false
var _metro_polylines: Dictionary = {}
var _taken_labels: Array[Rect2] = []
var _placed_names: Array[Dictionary] = []

var _waypoint_active: bool = false
var _waypoint_xz: Vector2 = Vector2.ZERO
var _waypoint_stratum: int = 0
var _waypoint_label: String = "PIN"


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	mouse_exited.connect(func() -> void:
		_hover_inside = false
		queue_redraw()
	)


func configure(lines: Array[Dictionary]) -> void:
	metro_lines = lines
	_metro_polylines.clear()
	for line: Dictionary in metro_lines:
		var axis: MetroAxis = line.get("axis") as MetroAxis
		if axis == null:
			continue
		var pts := PackedVector2Array()
		var steps: int = 96 if axis.is_ring else maxi(24, int(ceili(axis.length / 45.0)))
		for i: int in range(steps + 1):
			var s: float = axis.length * float(i) / float(steps)
			pts.append(axis.get_point(s))
		_metro_polylines[String(line.get("id", ""))] = pts


func set_pois(new_pois: Array[Dictionary]) -> void:
	pois = new_pois
	queue_redraw()


func set_waypoint(xz: Vector2, stratum: int, label: String = "PIN", emit_signal_flag: bool = true) -> void:
	_waypoint_active = true
	_waypoint_xz = xz
	_waypoint_stratum = clampi(stratum, 0, 2)
	_waypoint_label = label if not label.is_empty() else "PIN"
	queue_redraw()
	if emit_signal_flag:
		waypoint_changed.emit(true, _waypoint_xz, _waypoint_stratum, _waypoint_label)


func clear_waypoint(emit_signal_flag: bool = true) -> void:
	if not _waypoint_active:
		return
	_waypoint_active = false
	queue_redraw()
	if emit_signal_flag:
		waypoint_changed.emit(false, Vector2.ZERO, 0, "")


func has_waypoint() -> bool:
	return _waypoint_active


func set_stratum(level: int) -> void:
	stratum_level = clampi(level, 0, 2)
	queue_redraw()


func fit_view_for_stratum(level: int) -> void:
	stratum_level = clampi(level, 0, 2)
	if stratum_level == 0:
		# Show the Caldera island, full M1 Ice Ring, and M2 Axis Express out over the ice.
		_pan_world = SUMMIT_XZ + Vector2(280.0, -340.0)
		_zoom = 1.08
	else:
		# Manifold & Glare are centered symmetrically on the Maruyama hub + 1650m ring.
		_pan_world = SUMMIT_XZ
		_zoom = 1.18
	queue_redraw()


func center_on_player() -> void:
	_pan_world = Vector2(player_pos.x, player_pos.z)
	_zoom = maxf(_zoom, 1.45)
	queue_redraw()


func set_zoom_and_pan(zoom_val: float, world_center: Vector2) -> void:
	_zoom = clampf(zoom_val, MIN_ZOOM, MAX_ZOOM)
	_pan_world = world_center
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.double_click:
					center_on_player()
				else:
					_dragging = true
					_drag_last_mouse = mb.position
				accept_event()
			else:
				_dragging = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_handle_waypoint_click(mb.position)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_around(mb.position, 1.18)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_around(mb.position, 1.0 / 1.18)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		_hover_px = mm.position
		_hover_inside = true
		if _dragging:
			var delta_px: Vector2 = mm.position - _drag_last_mouse
			_drag_last_mouse = mm.position
			var scale_pm: float = _px_per_m()
			if scale_pm > 0.0001:
				_pan_world -= delta_px / scale_pm
				_pan_world = _pan_world.clamp(Vector2(-5200.0, -5200.0), Vector2(5200.0, 5200.0))
			accept_event()
		queue_redraw()


func _handle_waypoint_click(cursor_px: Vector2) -> void:
	if _waypoint_active and _waypoint_stratum == stratum_level:
		var wp_screen: Vector2 = _world_to_screen(_waypoint_xz)
		if wp_screen.distance_to(cursor_px) <= SNAP_RADIUS_PX:
			SoundSystems.play(&"menu_tick")
			clear_waypoint(true)
			return

	var snap: Dictionary = _find_nearest_marker(cursor_px, SNAP_RADIUS_PX)
	SoundSystems.play(&"menu_tick")
	if not snap.is_empty():
		set_waypoint(snap["xz"] as Vector2, stratum_level, String(snap["label"]), true)
	else:
		var world_xz: Vector2 = _screen_to_world(cursor_px).clamp(Vector2(-5000.0, -5000.0), Vector2(5000.0, 5000.0))
		set_waypoint(world_xz, stratum_level, "PIN", true)


func _zoom_around(cursor_px: Vector2, factor: float) -> void:
	var before_world: Vector2 = _screen_to_world(cursor_px)
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	var after_world: Vector2 = _screen_to_world(cursor_px)
	_pan_world += (before_world - after_world)
	_pan_world = _pan_world.clamp(Vector2(-5200.0, -5200.0), Vector2(5200.0, 5200.0))
	queue_redraw()


func _px_per_m() -> float:
	var min_dim: float = minf(size.x, size.y)
	_base_px_per_m = maxf(min_dim / 5200.0, 0.04)
	return _base_px_per_m * _zoom


func _world_to_screen(world_xz: Vector2) -> Vector2:
	return size * 0.5 + (world_xz - _pan_world) * _px_per_m()


func _screen_to_world(screen_px: Vector2) -> Vector2:
	return _pan_world + (screen_px - size * 0.5) / _px_per_m()


func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	_taken_labels.clear()
	_placed_names.clear()

	_draw_drafting_grid()
	_draw_walk_ways()
	_draw_tubes_geometry()
	_draw_metro_lines()
	_draw_tubes_labels()
	_draw_shafts()
	_draw_pois()
	_draw_landmarks()
	_draw_metro_trains()
	_draw_waypoint()
	_draw_player()
	_draw_hud_ornaments()
	_draw_hover_callout()


func _draw_drafting_grid() -> void:
	var center: Vector2 = _world_to_screen(SUMMIT_XZ)
	var ppm: float = _px_per_m()

	# Quiet island caldera footprint on Doggerland so the frozen sea reads immediately.
	if stratum_level == 0:
		draw_circle(center, ISLAND_RADIUS_M * ppm, COL_ISLAND_FILL)
		draw_arc(center, ISLAND_RADIUS_M * ppm, 0.0, TAU, 72, Color(0.86, 0.72, 0.42, 0.24), 1.2, true)
	else:
		draw_arc(center, 160.0 * ppm, 0.0, TAU, 48, Color(0.86, 0.72, 0.42, 0.18), 1.0, true)

	# Concentric range rings (Ice/Manifold ring + outer sea boundary).
	draw_arc(center, RING_RADIUS_M * ppm, 0.0, TAU, 96, COL_GRID_RING, 1.0, true)
	draw_arc(center, OUTER_RING_M * ppm, 0.0, TAU, 96, COL_GRID, 1.0, true)

	# Six radial finger axes from Maruyama hub.
	for finger: int in range(6):
		var dir := Vector2.from_angle(TAU * float(finger) / 6.0)
		var p0: Vector2 = _world_to_screen(SUMMIT_XZ + dir * 240.0)
		var p1: Vector2 = _world_to_screen(SUMMIT_XZ + dir * 4450.0)
		draw_line(p0, p1, COL_GRID, 1.0, true)

	# Faint 1 km drafting ticks near center axes.
	var axis_len: float = 4800.0 * ppm
	draw_line(center + Vector2(-axis_len, 0.0), center + Vector2(axis_len, 0.0), COL_GRID, 1.0)
	draw_line(center + Vector2(0.0, -axis_len), center + Vector2(0.0, axis_len), COL_GRID, 1.0)


func _draw_walk_ways() -> void:
	if stratum_level < 0 or stratum_level >= WayMap.levels.size():
		return
	var target_plates: DeckPlates = WayMap.levels[stratum_level]
	for way: WayLine in WayMap.WAYS:
		if way == null or way.points.is_empty():
			continue
		if WayMap.get_plates(way.points[0].y) != target_plates:
			continue
		var pts := PackedVector2Array()
		var step: int = maxi(1, int(way.points.size() / 64))
		for i: int in range(0, way.points.size(), step):
			var p: Vector3 = way.points[i]
			pts.append(_world_to_screen(Vector2(p.x, p.z)))
		var last_p: Vector3 = way.points[way.points.size() - 1]
		pts.append(_world_to_screen(Vector2(last_p.x, last_p.z)))
		if way.is_ring and pts.size() > 1:
			pts.append(pts[0])
		if pts.size() > 1:
			draw_polyline(pts, COL_WAY, 1.8, true)


func _draw_tubes_geometry() -> void:
	var plan: TubePlan = TubeSystem.plan
	if plan == null:
		return
	var stratum_lines: Array[int] = []
	for line_idx: int in range(plan.levels.size()):
		if plan.levels[line_idx] == stratum_level:
			stratum_lines.append(line_idx)

	# 1. Under-stroke soot halo so crossing arteries stay crisp like lithograph print.
	for line_idx: int in stratum_lines:
		var poly: PackedVector2Array = _tube_line_screen_points(plan, line_idx)
		if poly.size() > 1:
			draw_polyline(poly, COL_SOOT, 5.2, true)

	# 2. Tube lines in muted TubeMap hues harmonized with soot/paper/brass.
	for line_idx: int in stratum_lines:
		var raw_c: Color = TubeMap.get_color(line_idx)
		var col: Color = raw_c.lerp(Color(0.84, 0.77, 0.65, 1.0), 0.30)
		col.a = 0.86
		var poly: PackedVector2Array = _tube_line_screen_points(plan, line_idx)
		if poly.size() > 1:
			draw_polyline(poly, col, 2.6, true)

	# 3. Bell stops (hollow paper rings)
	for line_idx: int in stratum_lines:
		for stop_idx: int in plan.stops[line_idx]:
			var bell: Vector3 = plan.pieces[plan.ways_in[stop_idx]][0]
			var at: Vector2 = _world_to_screen(Vector2(bell.x, bell.z))
			if not Rect2(Vector2(-24.0, -24.0), size + Vector2(48.0, 48.0)).has_point(at):
				continue
			draw_circle(at, 4.8, COL_SOOT)
			draw_circle(at, 3.6, COL_PAPER, false, 1.6, true)
			_taken_labels.append(Rect2(at - Vector2(6.0, 6.0), Vector2(12.0, 12.0)))


func _draw_tubes_labels() -> void:
	var plan: TubePlan = TubeSystem.plan
	if plan == null:
		return
	var show_tube_names: bool = stratum_level > 0 or _zoom >= 1.25
	if not show_tube_names:
		return
	for line_idx: int in range(plan.levels.size()):
		if plan.levels[line_idx] != stratum_level:
			continue
		for stop_idx: int in plan.stops[line_idx]:
			var bell: Vector3 = plan.pieces[plan.ways_in[stop_idx]][0]
			var at: Vector2 = _world_to_screen(Vector2(bell.x, bell.z))
			_draw_label_avoiding(plan.titles[stop_idx].to_upper(), at, 11, COL_PAPER_MUTED, 9.0)


func _tube_line_screen_points(plan: TubePlan, line_idx: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var row_idx: int = line_idx * 2
	if row_idx >= plan.rows.size():
		return pts
	for piece_idx: int in plan.rows[row_idx]:
		var seg: PackedVector3Array = plan.pieces[piece_idx]
		for i: int in range(0, seg.size(), 4):
			pts.append(_world_to_screen(Vector2(seg[i].x, seg[i].z)))
		if not seg.is_empty():
			var tail: Vector3 = seg[seg.size() - 1]
			pts.append(_world_to_screen(Vector2(tail.x, tail.z)))
	return pts


func _metro_stratum(line: Dictionary) -> int:
	var axis: MetroAxis = line.get("axis") as MetroAxis
	if axis == null:
		return 0
	if axis.height >= 2500.0:
		return 2
	if axis.height >= 1000.0:
		return 1
	return 0


func _metro_color(line_id: String) -> Color:
	match line_id:
		"M1":
			return COL_M1
		"M2":
			return COL_M2
		"M3":
			return COL_M3
		_:
			return COL_BRASS


func _draw_metro_lines() -> void:
	for line: Dictionary in metro_lines:
		if _metro_stratum(line) != stratum_level:
			continue
		var lid: String = String(line.get("id", ""))
		var col: Color = _metro_color(lid)
		var world_pts: PackedVector2Array = _metro_polylines.get(lid, PackedVector2Array())
		if world_pts.size() > 1:
			var scr := PackedVector2Array()
			scr.resize(world_pts.size())
			for i: int in range(world_pts.size()):
				scr[i] = _world_to_screen(world_pts[i])
			draw_polyline(scr, COL_SOOT, 7.2, true)
			draw_polyline(scr, col, 3.8, true)

		# Stations
		var stations: Array = line.get("stations", [])
		for st_node in stations:
			var st: MetroStation = st_node as MetroStation
			if st == null:
				continue
			var at: Vector2 = _world_to_screen(Vector2(st.global_position.x, st.global_position.z))
			if not Rect2(Vector2(-32.0, -32.0), size + Vector2(64.0, 64.0)).has_point(at):
				continue
			draw_circle(at, 6.2, COL_SOOT)
			draw_circle(at, 4.6, COL_PAPER)
			draw_circle(at, 4.6, col, false, 2.0, true)
			_taken_labels.append(Rect2(at - Vector2(8.0, 8.0), Vector2(16.0, 16.0)))
			var title: String = _station_display_name(st)
			_draw_label_avoiding(title, at, 12, COL_PAPER, 11.0)


func _station_display_name(st: MetroStation) -> String:
	if not st.title.is_empty():
		return st.title.to_upper()
	var s: String = st.name
	for prefix: String in ["M1_", "M2_", "M3_", "Station_"]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
	return s.replace("_", " ").to_upper()


func _draw_metro_trains() -> void:
	for line: Dictionary in metro_lines:
		if _metro_stratum(line) != stratum_level:
			continue
		var col: Color = _metro_color(String(line.get("id", "")))
		var trains: Array = line.get("trains", [])
		for t_obj in trains:
			var train: MetroTrain = t_obj as MetroTrain
			if train == null or train.run == null:
				continue
			var xf: Transform3D = train.run.place(train.at)
			var at: Vector2 = _world_to_screen(Vector2(xf.origin.x, xf.origin.z))
			if not Rect2(Vector2(-16.0, -16.0), size + Vector2(32.0, 32.0)).has_point(at):
				continue
			var fwd := Vector2(-xf.basis.z.x, -xf.basis.z.z)
			if fwd.length_squared() < 0.0001:
				fwd = Vector2(1.0, 0.0)
			else:
				fwd = fwd.normalized()
			var half_len: float = 7.5
			var p0: Vector2 = at - fwd * half_len
			var p1: Vector2 = at + fwd * half_len
			draw_line(p0, p1, COL_SOOT, 6.4, true)
			draw_line(p0, p1, COL_BRASS_BRIGHT, 3.6, true)
			draw_circle(p1, 2.2, col)


func _draw_shafts() -> void:
	for finger: int in ShaftSystem.NAMES:
		var xz: Vector2 = ShaftSystem.get_place(finger)
		var at: Vector2 = _world_to_screen(xz)
		if not Rect2(Vector2(-24.0, -24.0), size + Vector2(48.0, 48.0)).has_point(at):
			continue
		var outer := Rect2(at - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
		var inner := Rect2(at - Vector2(4.0, 4.0), Vector2(8.0, 8.0))
		draw_rect(outer, COL_SOOT, true)
		draw_rect(inner, COL_SHAFT, true)
		draw_rect(inner, COL_PAPER, false, 1.2)
		_taken_labels.append(Rect2(at - Vector2(8.0, 8.0), Vector2(16.0, 16.0)))
		var shaft_name: String = String(ShaftSystem.NAMES[finger])
		if finger == -1:
			_draw_label_avoiding("LIFT %s" % shaft_name, at, 11, COL_SHAFT, 10.0)
		elif stratum_level == 2:
			_draw_label_avoiding("LIFT %s" % shaft_name, at, 11, COL_SHAFT, 10.0)


func _draw_landmarks() -> void:
	if stratum_level != 0:
		return
	var font: Font = UiTheme.font_mono()
	if font == null:
		return
	for lm: Dictionary in DOGGERLAND_LANDMARKS:
		var xz: Vector2 = lm["xz"]
		var at: Vector2 = _world_to_screen(xz)
		if not Rect2(Vector2(16.0, 16.0), size - Vector2(32.0, 32.0)).has_point(at):
			continue
		draw_circle(at, 2.4, COL_BRASS)
		_draw_label_avoiding(String(lm["name"]), at, 11, Color(0.86, 0.72, 0.42, 0.78), 7.0)


func _draw_pois() -> void:
	var clip := Rect2(Vector2(-24.0, -24.0), size + Vector2(48.0, 48.0))
	var placed_px: Array[Vector2] = []
	var min_sep_sq: float = 12.0 * 12.0
	var priority_order: Array[int] = [PoiKind.SPECIAL, PoiKind.MED, PoiKind.BED, PoiKind.FOOD]

	for target_kind: int in priority_order:
		for poi: Dictionary in pois:
			if int(poi.get("stratum", -1)) != stratum_level:
				continue
			var kind: int = int(poi.get("kind", PoiKind.FOOD))
			if kind != target_kind:
				continue
			var xz: Vector2 = poi["xz"] as Vector2
			var at: Vector2 = _world_to_screen(xz)
			if not clip.has_point(at):
				continue

			# Screen-space declutter: high-priority POIs claim space first; zooming in reveals denser neighbors.
			var crowded: bool = false
			for prev: Vector2 in placed_px:
				if prev.distance_squared_to(at) < min_sep_sq:
					crowded = true
					break
			if crowded:
				continue
			placed_px.append(at)

			var label: String = String(poi.get("label", ""))
			match kind:
				PoiKind.FOOD:
					draw_circle(at, 4.4, COL_SOOT)
					draw_circle(at, 2.9, COL_POI_FOOD)
					if label == "DINING HALL" and _zoom >= 1.15:
						_draw_label_avoiding(label, at, 10, COL_POI_FOOD, 8.0)
				PoiKind.BED:
					var outer := Rect2(at - Vector2(4.8, 4.8), Vector2(9.6, 9.6))
					var inner := Rect2(at - Vector2(3.2, 3.2), Vector2(6.4, 6.4))
					draw_rect(outer, COL_SOOT, true)
					draw_rect(inner, COL_POI_BED, true)
					_taken_labels.append(Rect2(at - Vector2(6.0, 6.0), Vector2(12.0, 12.0)))
					if stratum_level == 0 or (stratum_level == 2 and _zoom >= 1.15):
						_draw_label_avoiding(label, at, 10, COL_POI_BED, 8.0)
				PoiKind.MED:
					draw_circle(at, 5.4, COL_SOOT)
					draw_line(at + Vector2(-3.6, 0.0), at + Vector2(3.6, 0.0), COL_POI_MED, 2.2, true)
					draw_line(at + Vector2(0.0, -3.6), at + Vector2(0.0, 3.6), COL_POI_MED, 2.2, true)
					_taken_labels.append(Rect2(at - Vector2(6.5, 6.5), Vector2(13.0, 13.0)))
					if stratum_level == 0:
						_draw_label_avoiding(label, at, 10, COL_POI_MED, 9.0)
				PoiKind.SPECIAL:
					var ro: float = 6.2
					var ri: float = 4.4
					var outer_d := PackedVector2Array([
						at + Vector2(0.0, -ro), at + Vector2(ro, 0.0),
						at + Vector2(0.0, ro), at + Vector2(-ro, 0.0),
					])
					var inner_d := PackedVector2Array([
						at + Vector2(0.0, -ri), at + Vector2(ri, 0.0),
						at + Vector2(0.0, ri), at + Vector2(-ri, 0.0),
					])
					draw_colored_polygon(outer_d, COL_SOOT)
					draw_colored_polygon(inner_d, COL_POI_SPECIAL)
					draw_circle(at, 1.5, COL_SOOT)
					_taken_labels.append(Rect2(at - Vector2(7.5, 7.5), Vector2(15.0, 15.0)))
					_draw_label_avoiding(label, at, 11, COL_POI_SPECIAL, 10.0)


func _draw_waypoint() -> void:
	if not _waypoint_active:
		return
	var at: Vector2 = _world_to_screen(_waypoint_xz)
	var clamped: Vector2 = at.clamp(Vector2(18.0, 18.0), size - Vector2(18.0, 18.0))
	var same_stratum: bool = (_waypoint_stratum == stratum_level)

	if same_stratum and player_stratum == stratum_level:
		var p_screen: Vector2 = _world_to_screen(Vector2(player_pos.x, player_pos.z))
		draw_dashed_line(p_screen, at, Color(0.96, 0.68, 0.30, 0.52), 1.4, 6.0)

	var r: float = 7.2 if same_stratum else 5.8
	var poly := PackedVector2Array([
		clamped + Vector2(0.0, -r),
		clamped + Vector2(r, 0.0),
		clamped + Vector2(0.0, r),
		clamped + Vector2(-r, 0.0),
	])
	if same_stratum:
		draw_circle(clamped, 12.5, Color(0.96, 0.68, 0.30, 0.16))
		draw_colored_polygon(poly, COL_PIN)
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), COL_SOOT, 1.8, true)
		draw_circle(clamped, 2.0, COL_SOOT)
		var dist_m: float = Vector2(player_pos.x, player_pos.z).distance_to(_waypoint_xz)
		var dist_s: String = "%.1f KM" % (dist_m / 1000.0) if dist_m >= 1000.0 else "%d M" % roundi(dist_m)
		_draw_label_avoiding("%s · %s" % [_waypoint_label, dist_s], clamped, 11, COL_PIN, 11.0)
	else:
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(0.96, 0.68, 0.30, 0.68), 1.6, true)


func _draw_player() -> void:
	var at: Vector2 = _world_to_screen(Vector2(player_pos.x, player_pos.z))
	var clamped: Vector2 = at.clamp(Vector2(16.0, 16.0), size - Vector2(16.0, 16.0))
	var is_here: bool = (player_stratum == stratum_level)

	if is_here:
		var dir: Vector2 = player_forward_xz.normalized() if player_forward_xz.length_squared() > 0.001 else Vector2(0.0, -1.0)
		var perp := Vector2(-dir.y, dir.x)
		# Soft brass ping halo
		draw_circle(clamped, 12.0, Color(0.97, 0.87, 0.62, 0.16))
		draw_arc(clamped, 12.0, 0.0, TAU, 32, Color(0.97, 0.87, 0.62, 0.48), 1.2, true)
		# Sharp brass directional chevron
		var tip: Vector2 = clamped + dir * 9.5
		var left: Vector2 = clamped - dir * 5.5 + perp * 6.0
		var right: Vector2 = clamped - dir * 5.5 - perp * 6.0
		var notch: Vector2 = clamped - dir * 2.5
		var poly := PackedVector2Array([tip, left, notch, right])
		draw_colored_polygon(poly, COL_BRASS_BRIGHT)
		draw_polyline(PackedVector2Array([tip, left, notch, right, tip]), COL_SOOT, 1.5, true)
	else:
		# Ghosted XZ projection when viewing another stratum.
		draw_arc(clamped, 7.5, 0.0, TAU, 24, Color(0.97, 0.87, 0.62, 0.72), 1.6, true)
		draw_circle(clamped, 2.2, COL_BRASS_BRIGHT)
		_draw_label_avoiding("YOU (OTHER STRATUM)", clamped, 10, COL_BRASS, 11.0)


func _draw_hud_ornaments() -> void:
	var mono: Font = UiTheme.font_mono()
	var num_font: Font = UiTheme.font_body_bold()
	if mono == null:
		return

	# Top-left minimal North compass mark
	var n_pos := Vector2(22.0, 26.0)
	draw_line(n_pos + Vector2(0.0, 12.0), n_pos + Vector2(0.0, -8.0), COL_BRASS, 1.5, true)
	var arrow := PackedVector2Array([
		n_pos + Vector2(0.0, -11.0),
		n_pos + Vector2(-4.0, -3.0),
		n_pos + Vector2(4.0, -3.0),
	])
	draw_colored_polygon(arrow, COL_BRASS)
	draw_string_outline(mono, n_pos + Vector2(-4.5, 25.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 3, COL_SOOT)
	draw_string(mono, n_pos + Vector2(-4.5, 25.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COL_PAPER)

	# Top-right live OnAir / Eye refusal cue when this stratum is hot
	var price_here: int = stratum_wanted_prices[stratum_level] if stratum_level < stratum_wanted_prices.size() else 0
	var shut_here: bool = eye_is_shut and stratum_level > 0
	if price_here > 0 or shut_here:
		var badge: String = ""
		if price_here > 0 and shut_here:
			badge = "ON AIR · %d  |  EYE REFUSED" % price_here
		elif price_here > 0:
			badge = "ON AIR · %d" % price_here
		else:
			badge = "EYE REFUSED"
		var bsz: Vector2 = mono.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
		var bx: float = size.x - bsz.x - 16.0
		var by: float = 24.0
		draw_circle(Vector2(bx - 10.0, by - 4.0), 3.6, COL_BRICK)
		draw_string_outline(mono, Vector2(bx, by), badge, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 4, COL_SOOT)
		draw_string(mono, Vector2(bx, by), badge, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COL_BRICK)

	# Bottom-left dynamic drafting metric scale bar
	var ppm: float = _px_per_m()
	var meters: float = 1000.0
	for cand: float in [250.0, 500.0, 1000.0, 2000.0]:
		if cand * ppm >= 58.0 and cand * ppm <= 155.0:
			meters = cand
			break
	var bar_px: float = meters * ppm
	var base := Vector2(18.0, size.y - 14.0)
	draw_line(base, base + Vector2(bar_px, 0.0), COL_PAPER_MUTED, 1.6)
	draw_line(base, base + Vector2(0.0, -6.0), COL_PAPER_MUTED, 1.4)
	draw_line(base + Vector2(bar_px, 0.0), base + Vector2(bar_px, -6.0), COL_PAPER_MUTED, 1.4)
	var lbl: String = "%.0f KM" % (meters / 1000.0) if meters >= 1000.0 else "%.0f M" % meters
	var sf: Font = num_font if num_font != null else mono
	draw_string_outline(sf, base + Vector2(0.0, -10.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 3, COL_SOOT)
	draw_string(sf, base + Vector2(0.0, -10.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COL_PAPER)


func _draw_hover_callout() -> void:
	if not _hover_inside or _dragging:
		return
	var hit: Dictionary = _find_nearest_marker(_hover_px, HOVER_RADIUS_PX)
	if hit.is_empty():
		return
	var mono: Font = UiTheme.font_mono()
	if mono == null:
		return
	var xz: Vector2 = hit["xz"] as Vector2
	var dist_m: float = Vector2(player_pos.x, player_pos.z).distance_to(xz)
	var dist_s: String = "%.1f KM" % (dist_m / 1000.0) if dist_m >= 1000.0 else "%d M" % roundi(dist_m)
	var txt: String = "%s  ·  %s" % [String(hit["label"]), dist_s]
	var sz: Vector2 = mono.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
	var box_sz := Vector2(sz.x + 14.0, sz.y + 8.0)
	var pos: Vector2 = _hover_px + Vector2(14.0, -box_sz.y - 6.0)
	pos.x = clampf(pos.x, 8.0, maxf(8.0, size.x - box_sz.x - 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(8.0, size.y - box_sz.y - 8.0))
	draw_rect(Rect2(pos, box_sz), COL_SOOT, true)
	draw_rect(Rect2(pos, box_sz), Color(0.86, 0.72, 0.42, 0.65), false, 1.0)
	draw_string(mono, pos + Vector2(7.0, sz.y + 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COL_PAPER)


func _find_nearest_marker(cursor_px: Vector2, max_dist_px: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist_px

	for poi: Dictionary in pois:
		if int(poi.get("stratum", -1)) != stratum_level:
			continue
		var xz: Vector2 = poi["xz"] as Vector2
		var d: float = _world_to_screen(xz).distance_to(cursor_px)
		if d < best_d:
			best_d = d
			best = {"xz": xz, "label": String(poi.get("label", "POI"))}

	for finger: int in ShaftSystem.NAMES:
		var xz: Vector2 = ShaftSystem.get_place(finger)
		var d: float = _world_to_screen(xz).distance_to(cursor_px)
		if d < best_d:
			best_d = d
			best = {"xz": xz, "label": "LIFT %s" % String(ShaftSystem.NAMES[finger])}

	for line: Dictionary in metro_lines:
		if _metro_stratum(line) != stratum_level:
			continue
		var stations: Array = line.get("stations", [])
		for st_node in stations:
			var st: MetroStation = st_node as MetroStation
			if st == null:
				continue
			var xz := Vector2(st.global_position.x, st.global_position.z)
			var d: float = _world_to_screen(xz).distance_to(cursor_px)
			if d < best_d:
				best_d = d
				best = {"xz": xz, "label": _station_display_name(st)}

	return best


func _normalize_key(title: String) -> String:
	return title.replace(" ", "").replace("-", "").replace("_", "").to_upper()


func _draw_label_avoiding(title: String, at: Vector2, font_size: int, col: Color, offset_px: float) -> void:
	var font: Font = UiTheme.font_mono()
	if font == null or title.is_empty():
		return
	var norm_key: String = _normalize_key(title)
	for placed: Dictionary in _placed_names:
		var p_key: String = String(placed["key"])
		var p_at: Vector2 = placed["at"]
		if (p_key == norm_key or p_key.contains(norm_key) or norm_key.contains(p_key)) and p_at.distance_to(at) < 76.0:
			return

	var sz: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var candidates: Array[Vector2] = [
		Vector2(offset_px, -sz.y * 0.45),
		Vector2(-sz.x - offset_px, -sz.y * 0.45),
		Vector2(-sz.x * 0.5, -sz.y - offset_px),
		Vector2(-sz.x * 0.5, offset_px + 2.0),
		Vector2(offset_px, offset_px),
		Vector2(-sz.x - offset_px, -sz.y - offset_px * 0.6),
	]
	var bounds := Rect2(Vector2(14.0, 14.0), size - Vector2(28.0, 32.0))
	for off: Vector2 in candidates:
		var rect := Rect2(at + off, Vector2(sz.x + 4.0, sz.y + 2.0))
		if not bounds.encloses(rect):
			continue
		var overlaps: bool = false
		for taken: Rect2 in _taken_labels:
			if rect.intersects(taken):
				overlaps = true
				break
		if not overlaps:
			_taken_labels.append(rect)
			_placed_names.append({"key": norm_key, "at": at})
			var baseline := Vector2(rect.position.x + 2.0, rect.position.y + sz.y * 0.85)
			draw_string_outline(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4, COL_SOOT)
			draw_string(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, col)
			return

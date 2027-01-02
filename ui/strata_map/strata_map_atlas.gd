# =============================================================================
# strata_map_atlas.gd — Live-Street 10-km Strata Map Atlas ([M]).
#
# Follows docs/visual_language.md §10:
# - No fullscreen dark curtain, no pause freeze: wide double-wash torn India-ink
#   atlas centered over the live 3D street so the city keeps moving around it.
# - Three borderless BlackRock stratum tabs (DOGGERLAND / MANIFOLD / GLARE),
#   right-hand 0–4000 m vertical altitude rail, real WayMap/TubeSystem/
#   HoverMetroSystem/ShaftSystem data, live trains, wheel zoom, drag pan,
#   [1-3] stratum shortcuts, and [Space] center on player.
# - Uses InputSystems.register_ui_overlay() so InputSystems remains the sole
#   owner of Input.mouse_mode and [Esc] closes the atlas without opening Pause.
# =============================================================================
class_name StrataMapAtlas
extends Control

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.94)
const COL_PAPER_MUTED := Color(0.84, 0.79, 0.69, 0.56)
const COL_HINT := Color(0.86, 0.81, 0.71, 0.78)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)
const COL_BRICK := Color(0.90, 0.30, 0.22, 0.98)

const STRATUM_SAMPLE_Y: Array[float] = [100.0, 1550.0, 2700.0]
const WAYPOINT_ARRIVAL_M: float = 18.0
const STALL_CLUSTER_M: float = 160.0
const MANIFOLD_CLUSTER_M: float = 220.0
const VEIL_CLUSTER_M: float = 100.0

@export var ink_in_time: float = 0.24
@export var text_in_time: float = 0.16
@export var text_out_time: float = 0.10
@export var ink_out_time: float = 0.18

@onready var _sheet: Control = $Sheet
@onready var _ink_top: ColorRect = $Sheet/InkBlotTop
@onready var _ink_bottom: ColorRect = $Sheet/InkBlotBottom
@onready var _content: VBoxContainer = $Sheet/Content
@onready var _title_lbl: Label = $Sheet/Content/Header/Title
@onready var _tab_dogger: Button = $Sheet/Content/Header/Tabs/TabDoggerland
@onready var _tab_manifold: Button = $Sheet/Content/Header/Tabs/TabManifold
@onready var _tab_glare: Button = $Sheet/Content/Header/Tabs/TabGlare
@onready var _meta_lbl: Label = $Sheet/Content/Header/MetaLabel
@onready var _canvas: StrataMapCanvas = $Sheet/Content/Body/MapCanvas
@onready var _profile_rail: StrataProfileRail = $Sheet/Content/Body/ProfileRail
@onready var _legend_row: HBoxContainer = $Sheet/Content/LegendRow
@onready var _hint_lbl: Label = $Sheet/Content/HintLabel

var _player: Node3D = null
var _camera: Camera3D = null
var _health: HealthComponent = null
var _clock: GameClockSystem = null
var _metro: HoverMetroSystem = null
var _on_air: OnAir = null
var _iris_records: IrisRecords = null
var _way_system: WaySystem = null
var _shop_counters: ShopCounters = null
var _weather: WeatherSystem = null
var _compass: WaypointCompass = null

var _is_open: bool = false
var _selected_stratum: int = 0
var _ink_mats: Array[ShaderMaterial] = []
var _tab_buttons: Array[Button] = []
var _fade_tween: Tween = null

var _waypoint_active: bool = false
var _waypoint_xz: Vector2 = Vector2.ZERO
var _waypoint_y: float = NAN
var _waypoint_stratum: int = 0
var _waypoint_label: String = "PIN"
var _wanted_prices: Array[int] = [0, 0, 0]
var _eye_is_shut: bool = false
var _cached_pois: Array[Dictionary] = []


func _ready() -> void:
	visible = false
	if _sheet != null:
		_sheet.visible = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collect_ink_mats()
	_tab_buttons = [_tab_dogger, _tab_manifold, _tab_glare]
	_apply_typography()
	_build_legend()
	_wire_tabs()
	if _hint_lbl != null:
		_hint_lbl.text = "[M]/[ESC] CLOSE · [1-3] STRATUM · DRAG PAN · WHEEL ZOOM · RMB PIN · [C] CLEAR · [SPACE] CENTER"
	_set_ink_progress(0.0)
	_content.modulate.a = 0.0

	_compass = WaypointCompass.new()
	_compass.name = "WaypointCompass"
	add_child(_compass)

	if _canvas != null:
		_canvas.waypoint_changed.connect(_on_canvas_waypoint_changed)

	InputSystems.map_pressed.connect(_on_map_pressed)
	InputSystems.inventory_pressed.connect(_on_other_overlay_requested)
	PlayerState.mode_changed.connect(_on_player_mode_changed)


func _exit_tree() -> void:
	InputSystems.unregister_ui_overlay(self)
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()


func on_world_ready(context: WorldContext) -> void:
	if context == null:
		return
	_player = context.player
	_camera = context.camera
	if _player != null:
		_health = _player.get_node_or_null(^"HealthComponent") as HealthComponent
		if _health != null:
			_health.died.connect(_on_player_died)
	_clock = context.get_system(GameClockSystem) as GameClockSystem
	_metro = context.get_system(HoverMetroSystem) as HoverMetroSystem
	_on_air = context.get_system(OnAir) as OnAir
	_iris_records = context.get_system(IrisRecords) as IrisRecords
	_way_system = context.get_system(WaySystem) as WaySystem
	_shop_counters = context.get_system(ShopCounters) as ShopCounters
	_weather = context.get_system(WeatherSystem) as WeatherSystem
	if _metro != null and _canvas != null:
		_canvas.configure(_metro.get_lines())


func _collect_ink_mats() -> void:
	_ink_mats.clear()
	for rect: ColorRect in [_ink_top, _ink_bottom]:
		if rect != null and rect.material is ShaderMaterial:
			_ink_mats.append(rect.material as ShaderMaterial)


func _apply_typography() -> void:
	UiTheme.apply_label_style(_title_lbl, UiTheme.font_display(), 26, COL_PAPER)
	UiTheme.apply_label_style(_meta_lbl, UiTheme.font_body_bold(), 15, COL_BRASS)
	UiTheme.apply_label_style(_hint_lbl, UiTheme.font_mono(), 13, COL_HINT)
	for btn: Button in _tab_buttons:
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var disp: Font = UiTheme.font_display()
		if disp != null:
			btn.add_theme_font_override(&"font", disp)
		btn.add_theme_font_size_override(&"font_size", 18)


func _build_legend() -> void:
	if _legend_row == null:
		return
	for ch: Node in _legend_row.get_children():
		ch.queue_free()
	var items: Array[Dictionary] = [
		{"col": StrataMapCanvas.COL_M1, "size": Vector2(14, 3), "text": "M1"},
		{"col": StrataMapCanvas.COL_M2, "size": Vector2(14, 3), "text": "M2"},
		{"col": StrataMapCanvas.COL_M3, "size": Vector2(14, 3), "text": "M3"},
		{"col": StrataMapCanvas.COL_SHAFT, "size": Vector2(8, 8), "text": "LIFT"},
		{"col": StrataMapCanvas.COL_POI_FOOD, "size": Vector2(8, 8), "text": "FOOD"},
		{"col": StrataMapCanvas.COL_POI_BED, "size": Vector2(8, 8), "text": "BED"},
		{"col": StrataMapCanvas.COL_POI_MED, "size": Vector2(8, 8), "text": "MED"},
		{"col": StrataMapCanvas.COL_POI_SPECIAL, "size": Vector2(8, 8), "text": "SPECIAL"},
		{"col": StrataMapCanvas.COL_PIN, "size": Vector2(8, 8), "text": "PIN"},
	]
	for it: Dictionary in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 6)
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = it["size"]
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = it["col"]
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.text = String(it["text"])
		UiTheme.apply_label_style(lbl, UiTheme.font_mono(), 12, COL_PAPER)
		pair.add_child(swatch)
		pair.add_child(lbl)
		_legend_row.add_child(pair)


func _wire_tabs() -> void:
	for i: int in range(_tab_buttons.size()):
		var lvl: int = i
		_tab_buttons[i].pressed.connect(func() -> void:
			SoundSystems.play(&"menu_tick")
			select_stratum(lvl, true)
		)
	if _profile_rail != null:
		_profile_rail.stratum_selected.connect(func(lvl: int) -> void:
			SoundSystems.play(&"menu_tick")
			select_stratum(lvl, true)
		)


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and not k.echo:
			if k.keycode == KEY_1:
				SoundSystems.play(&"menu_tick")
				select_stratum(0, true)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_2:
				SoundSystems.play(&"menu_tick")
				select_stratum(1, true)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_3:
				SoundSystems.play(&"menu_tick")
				select_stratum(2, true)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_SPACE:
				SoundSystems.play(&"menu_tick")
				select_stratum(_compute_player_stratum(), false)
				_canvas.center_on_player()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_C and _waypoint_active:
				SoundSystems.play(&"menu_tick")
				clear_waypoint()
				get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _is_open:
		_sync_live_state()
		if _canvas != null:
			_canvas.queue_redraw()
	if _waypoint_active:
		_update_waypoint_compass()
	elif not _is_open:
		set_process(false)
		visible = false


func _on_map_pressed() -> void:
	if PlayerState.mode == PlayerState.Mode.MENU:
		return
	if _health != null and _health.current_health <= 0.0:
		return
	if _is_open:
		close_overlay()
	else:
		open_overlay()


func _on_other_overlay_requested() -> void:
	if _is_open:
		close_overlay()


func _on_player_mode_changed(_old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	if new_mode == PlayerState.Mode.MENU and _is_open:
		close_overlay()
	if _compass != null and _waypoint_active:
		_update_waypoint_compass()


func _on_player_died() -> void:
	close_overlay()
	clear_waypoint()


func _on_canvas_waypoint_changed(active: bool, xz: Vector2, stratum: int, label: String) -> void:
	_waypoint_active = active
	_waypoint_xz = xz
	_waypoint_stratum = clampi(stratum, 0, 2)
	_waypoint_label = label if not label.is_empty() else "PIN"
	_waypoint_y = _resolve_waypoint_y(_waypoint_xz, _waypoint_stratum) if active else NAN
	_sync_live_state()
	_update_compass_visibility()


func open_overlay() -> void:
	if _is_open:
		return
	if _metro != null and _canvas != null and _canvas.metro_lines.is_empty():
		_canvas.configure(_metro.get_lines())
	_refresh_pois()
	_is_open = true
	visible = true
	if _sheet != null:
		_sheet.visible = true
	if _compass != null:
		_compass.visible = false
	set_process(true)
	InputSystems.register_ui_overlay(self)
	SoundSystems.play(&"menu_tick")

	var cur_stratum: int = _compute_player_stratum()
	_sync_live_state()
	select_stratum(cur_stratum, true)

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_set_ink_progress(0.0)
	_content.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_tween.tween_method(_set_ink_progress, 0.0, 1.0, ink_in_time)
	_fade_tween.tween_property(_content, "modulate:a", 1.0, text_in_time)


func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	InputSystems.unregister_ui_overlay(self)
	SoundSystems.play(&"menu_tick")

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_property(_content, "modulate:a", 0.0, text_out_time)
	_fade_tween.tween_method(_set_ink_progress, 1.0, 0.0, ink_out_time)
	_fade_tween.tween_callback(func() -> void:
		if not _is_open:
			if _sheet != null:
				_sheet.visible = false
			_update_compass_visibility()
			if not _waypoint_active:
				set_process(false)
				visible = false
	)


func is_open() -> bool:
	return _is_open


func select_stratum(level: int, refit_view: bool = true) -> void:
	_selected_stratum = clampi(level, 0, 2)
	_style_tabs()
	if _canvas != null:
		if refit_view:
			_canvas.fit_view_for_stratum(_selected_stratum)
		else:
			_canvas.set_stratum(_selected_stratum)
	_sync_live_state()


func get_map_canvas() -> StrataMapCanvas:
	return _canvas


func get_poi_count() -> int:
	return _cached_pois.size()


func set_waypoint(xz: Vector2, stratum: int, label: String = "PIN", world_y: float = NAN) -> void:
	_waypoint_active = true
	_waypoint_xz = xz
	_waypoint_stratum = clampi(stratum, 0, 2)
	_waypoint_label = label if not label.is_empty() else "PIN"
	_waypoint_y = world_y if not is_nan(world_y) else _resolve_waypoint_y(_waypoint_xz, _waypoint_stratum)
	if _canvas != null:
		_canvas.set_waypoint(_waypoint_xz, _waypoint_stratum, _waypoint_label, false)
	if not _is_open:
		visible = true
		set_process(true)
	_sync_live_state()
	_update_compass_visibility()


func clear_waypoint() -> void:
	_waypoint_active = false
	_waypoint_y = NAN
	if _canvas != null:
		_canvas.clear_waypoint(false)
	_update_compass_visibility()
	if not _is_open:
		set_process(false)
		visible = false
	else:
		_sync_live_state()


func has_waypoint() -> bool:
	return _waypoint_active


func _style_tabs() -> void:
	var base_names: Array[String] = ["DOGGERLAND", "MANIFOLD", "GLARE"]
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var active: bool = (i == _selected_stratum)
		var hot: bool = (_wanted_prices[i] > 0) or (_eye_is_shut and i > 0)
		btn.text = "%s !" % base_names[i] if hot else base_names[i]
		var idle_col: Color = COL_BRICK if (hot and not active) else COL_PAPER_MUTED
		btn.add_theme_color_override(&"font_color", COL_BRASS_BRIGHT if active else idle_col)
		btn.add_theme_color_override(&"font_hover_color", COL_BRASS_BRIGHT if active else (COL_BRICK if hot else COL_PAPER))
		btn.add_theme_color_override(&"font_pressed_color", COL_BRASS)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		sb.border_width_bottom = 2 if active else 0
		sb.border_color = COL_BRICK if (hot and active) else COL_BRASS
		sb.content_margin_bottom = 4.0
		sb.content_margin_left = 4.0
		sb.content_margin_right = 4.0
		for st: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			btn.add_theme_stylebox_override(st, sb)


func _compute_player_stratum() -> int:
	var y: float = _player.global_position.y if _player != null else 0.0
	return _stratum_for_y(y)


func _stratum_for_y(y: float) -> int:
	if y >= 2500.0:
		return 2
	if y >= 1000.0:
		return 1
	return 0


func _refresh_on_air_state() -> bool:
	var next_prices: Array[int] = [0, 0, 0]
	var next_shut: bool = false
	if _player != null and is_instance_valid(_player):
		if _iris_records != null and _player.has_method(&"get_actor_id"):
			# Canon (core_loop.md §4): the player only learns their eye was shut
			# after the first door refuses them — never leak an unrefused shut eye.
			next_shut = _iris_records.knows_it_is_shut(_player.call(&"get_actor_id"))
		if _on_air != null and _player.has_method(&"get_appearance"):
			var looks: AppearanceSignature = _player.call(&"get_appearance") as AppearanceSignature
			if looks != null:
				for s: int in range(3):
					next_prices[s] = _on_air.get_price_on(looks, WitnessReport.ObservationLevel.FACE, STRATUM_SAMPLE_Y[s])
	var changed: bool = (next_shut != _eye_is_shut) or (next_prices != _wanted_prices)
	_wanted_prices = next_prices
	_eye_is_shut = next_shut
	return changed


func _sync_live_state() -> void:
	var alert_changed: bool = _refresh_on_air_state()
	var p_pos: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	var fwd := Vector2(0.0, -1.0)
	if _camera != null and is_instance_valid(_camera):
		var cf: Vector3 = -_camera.global_transform.basis.z
		if Vector2(cf.x, cf.z).length_squared() > 0.0001:
			fwd = Vector2(cf.x, cf.z).normalized()
	elif _player != null:
		var pf: Vector3 = -_player.global_transform.basis.z
		if Vector2(pf.x, pf.z).length_squared() > 0.0001:
			fwd = Vector2(pf.x, pf.z).normalized()

	var p_stratum: int = _compute_player_stratum()
	if _canvas != null:
		_canvas.player_pos = p_pos
		_canvas.player_forward_xz = fwd
		_canvas.player_stratum = p_stratum
		_canvas.stratum_wanted_prices = _wanted_prices
		_canvas.eye_is_shut = _eye_is_shut
	if _profile_rail != null:
		_profile_rail.set_state(_selected_stratum, p_pos.y, _wanted_prices, _eye_is_shut, _waypoint_active, _waypoint_stratum)
	if alert_changed:
		_style_tabs()

	var time_str: String = "00:00"
	if _clock != null:
		var hr: float = _clock.get_hour_of_day()
		var hh: int = int(floor(hr)) % 24
		var mm: int = int(floor((hr - floor(hr)) * 60.0)) % 60
		time_str = "%02d:%02d" % [hh, mm]
	var hot_price: int = _wanted_prices[_selected_stratum]
	var shut_here: bool = _eye_is_shut and _selected_stratum > 0
	if hot_price > 0:
		_meta_lbl.text = "%s  ·  +%d M  ·  ON AIR %d" % [time_str, int(round(p_pos.y)), hot_price]
		_meta_lbl.add_theme_color_override(&"font_color", COL_BRICK)
	elif shut_here:
		_meta_lbl.text = "%s  ·  +%d M  ·  EYE SHUT" % [time_str, int(round(p_pos.y))]
		_meta_lbl.add_theme_color_override(&"font_color", COL_BRICK)
	else:
		var wx_lbl: String = _weather.get_stratum_label(_selected_stratum) if _weather != null else ""
		_meta_lbl.text = "%s  ·  +%d M  ·  %s" % [time_str, int(round(p_pos.y)), wx_lbl] if not wx_lbl.is_empty() else "%s  ·  +%d M" % [time_str, int(round(p_pos.y))]
		_meta_lbl.add_theme_color_override(&"font_color", COL_BRASS)


func _update_compass_visibility() -> void:
	if _compass == null:
		return
	var dead: bool = _health != null and _health.current_health <= 0.0
	var show_cue: bool = _waypoint_active and not _is_open and not dead \
			and PlayerState.mode != PlayerState.Mode.MENU \
			and not InputSystems.has_ui_overlay()
	_compass.visible = show_cue
	if show_cue:
		visible = true
		set_process(true)


func _resolve_waypoint_y(xz: Vector2, stratum: int) -> float:
	var best_y: float = NAN
	var best_d2: float = 16.0 # within 4 m of a known POI
	for poi: Dictionary in _cached_pois:
		if int(poi.get("stratum", -1)) != stratum:
			continue
		if not poi.has("y"):
			continue
		var pxz: Vector2 = poi["xz"] as Vector2
		var d2: float = pxz.distance_squared_to(xz)
		if d2 < best_d2:
			best_d2 = d2
			best_y = float(poi["y"]) + 2.0
	return best_y


func _update_waypoint_compass() -> void:
	_update_compass_visibility()
	if _compass == null or not _compass.visible or _player == null or not is_instance_valid(_player):
		return
	var in_hover: bool = (PlayerState.mode == PlayerState.Mode.HOVER)
	var observer: Node3D = _player
	if in_hover and PlayerState.current_hover != null and is_instance_valid(PlayerState.current_hover):
		observer = PlayerState.current_hover
	var p_pos: Vector3 = observer.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var p_stratum: int = _stratum_for_y(p_pos.y)
	var delta_xz: Vector2 = _waypoint_xz - p_xz
	var dist_m: float = delta_xz.length()
	var arrival_m: float = 32.0 if in_hover else WAYPOINT_ARRIVAL_M
	if p_stratum == _waypoint_stratum and dist_m <= arrival_m:
		SoundSystems.play(&"menu_tick")
		clear_waypoint()
		return

	var cam: Camera3D = _camera if (_camera != null and is_instance_valid(_camera)) else get_viewport().get_camera_3d()
	var fwd := Vector2(0.0, -1.0)
	if cam != null and is_instance_valid(cam):
		var cf: Vector3 = -cam.global_transform.basis.z
		if Vector2(cf.x, cf.z).length_squared() > 0.0001:
			fwd = Vector2(cf.x, cf.z).normalized()
	var heading_deg: float = fposmod(rad_to_deg(atan2(fwd.x, -fwd.y)), 360.0)
	var to_dir: Vector2 = delta_xz.normalized() if dist_m > 0.001 else fwd
	var bearing: float = fwd.angle_to(to_dir)

	var target_y: float = _waypoint_y
	if is_nan(target_y):
		target_y = (p_pos.y + 2.0) if (p_stratum == _waypoint_stratum) else STRATUM_SAMPLE_Y[_waypoint_stratum]
	var wp_world := Vector3(_waypoint_xz.x, target_y, _waypoint_xz.y)
	var in_front: bool = false
	var scr_pos := Vector2.ZERO
	if cam != null and is_instance_valid(cam):
		in_front = not cam.is_position_behind(wp_world)
		if in_front:
			scr_pos = cam.unproject_position(wp_world)

	_compass.update_navigation(heading_deg, bearing, dist_m, _waypoint_label, p_stratum, _waypoint_stratum, in_front, scr_pos, in_hover)


## Passively collects live survival POIs across all three strata without modifying world systems.
func _refresh_pois() -> void:
	var result: Array[Dictionary] = []
	var cluster_seen: Dictionary = {}

	# 1. Doggerland street food stalls from WaySystem (clustered so ring stays crisp)
	if _way_system != null:
		for stall: Stall in _way_system.get_stalls():
			if stall == null or not is_instance_valid(stall):
				continue
			var pos: Vector3 = stall.global_position
			var st: int = _stratum_for_y(pos.y)
			var scell := Vector3i(floori(pos.x / STALL_CLUSTER_M), floori(pos.z / STALL_CLUSTER_M), 40 + st)
			if not cluster_seen.has(scell):
				cluster_seen[scell] = true
				result.append({
					"kind": StrataMapCanvas.PoiKind.FOOD,
					"stratum": st,
					"xz": Vector2(pos.x, pos.z),
					"y": pos.y,
					"label": "STALL",
				})

	# 2. Manifold shops, pawn & lender fronts from ShopCounters (clustered by MANIFOLD_CLUSTER_M cell per kind)
	if _shop_counters != null:
		for shop: ShopCounters.Shop in _shop_counters.get_shops():
			if shop == null or shop.pays:
				continue
			var pos: Vector3 = shop.foot.origin
			var stratum: int = _stratum_for_y(pos.y)
			var kind: int = StrataMapCanvas.PoiKind.FOOD
			var label: String = "FOOD"
			if shop.pawns:
				kind = StrataMapCanvas.PoiKind.SPECIAL
				label = "PAWN"
			elif shop.lends:
				kind = StrataMapCanvas.PoiKind.SPECIAL
				label = "PAY LATER" if shop.is_later else "LOANS"
			else:
				match shop.kind:
					Service.Kind.BED, Service.Kind.BATH, Service.Kind.HEAT:
						kind = StrataMapCanvas.PoiKind.BED
						label = "BED / HEAT"
					Service.Kind.MEND, Service.Kind.CLEAN:
						kind = StrataMapCanvas.PoiKind.MED
						label = "CLINIC"
					_:
						kind = StrataMapCanvas.PoiKind.FOOD
						label = "BROTH / TEA"
			var cell := Vector3i(floori(pos.x / MANIFOLD_CLUSTER_M), floori(pos.z / MANIFOLD_CLUSTER_M), kind * 4 + stratum)
			if not cluster_seen.has(cell):
				cluster_seen[cell] = true
				result.append({"kind": kind, "stratum": stratum, "xz": Vector2(pos.x, pos.z), "y": pos.y, "label": label})

	# 3. Scene-tree scan for LodgingRoom, VendingMachine, NewEyes, GlareHall, Veil, and Doggerland clinics
	var scene_root: Node = get_tree().current_scene
	if scene_root != null:
		var stack: Array[Node] = [scene_root]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is MeshInstance3D or node is MultiMeshInstance3D or node is CollisionShape3D \
					or node is NPCBase or node is Control or node is CanvasLayer or node is AudioStreamPlayer3D:
				continue
			if node is LodgingRoom:
				var p: Vector3 = (node as Node3D).global_position
				result.append({"kind": StrataMapCanvas.PoiKind.BED, "stratum": _stratum_for_y(p.y), "xz": Vector2(p.x, p.z), "y": p.y, "label": "LODGING"})
				continue
			if node is VendingMachine:
				var p: Vector3 = (node as Node3D).global_position
				result.append({"kind": StrataMapCanvas.PoiKind.FOOD, "stratum": _stratum_for_y(p.y), "xz": Vector2(p.x, p.z), "y": p.y, "label": "AUTOMAT"})
				continue
			if node is NewEyes:
				var p: Vector3 = (node as Node3D).global_position
				result.append({"kind": StrataMapCanvas.PoiKind.SPECIAL, "stratum": _stratum_for_y(p.y), "xz": Vector2(p.x, p.z), "y": p.y, "label": "NEW EYES"})
				continue
			if node is GlareHall:
				var hall: GlareHall = node as GlareHall
				var p: Vector3 = hall.global_position
				var is_tables: bool = (hall.look == GlareHall.Look.TABLES)
				result.append({
					"kind": StrataMapCanvas.PoiKind.FOOD if is_tables else StrataMapCanvas.PoiKind.BED,
					"stratum": _stratum_for_y(p.y),
					"xz": Vector2(p.x, p.z),
					"y": p.y,
					"label": "DINING HALL" if is_tables else "QUIET HALL",
				})
				# GlareHall also contains Veil children — continue traversing its children.
			elif node is Veil:
				var p: Vector3 = (node as Node3D).global_position
				var st: int = _stratum_for_y(p.y)
				var vcell := Vector3i(floori(p.x / VEIL_CLUSTER_M), floori(p.z / VEIL_CLUSTER_M), 90 + st)
				if not cluster_seen.has(vcell):
					cluster_seen[vcell] = true
					result.append({"kind": StrataMapCanvas.PoiKind.MED, "stratum": st, "xz": Vector2(p.x, p.z), "y": p.y, "label": "VEIL"})
				continue
			elif node is ShopCounter and not (node.get_parent() is ShopCounters):
				var sc: Node3D = node as Node3D
				if sc.visible:
					var p: Vector3 = sc.global_position
					result.append({"kind": StrataMapCanvas.PoiKind.MED, "stratum": _stratum_for_y(p.y), "xz": Vector2(p.x, p.z), "y": p.y, "label": "CLINIC"})
				continue
			for child: Node in node.get_children():
				stack.append(child)

	_cached_pois = result
	if _canvas != null:
		_canvas.set_pois(_cached_pois)


func _set_ink_progress(p: float) -> void:
	var v: float = clampf(p, 0.0, 1.0)
	for mat: ShaderMaterial in _ink_mats:
		mat.set_shader_parameter(&"progress", v)

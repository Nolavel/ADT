# =============================================================================
# menu_controller.gd — Central Pause Hub + Dual-Input Toss Selector.
#
# Preserves Pause lifecycle (PlayerState.mode_changed, MenuSystem layer 50)
# and Toss physics (DragHandleController + ThreeDotsMorph) while adding:
#   - Live On Person equipment/pockets/weapon dossier
#   - Live City Record (stratum, vitals, needs, Iris credit/tokens, incidents)
#   - Tabbed 10 km Strata Map, Transit lines, and Incident Registry view
#   - Dual-input accessibility (flick Toss, click directly, or keyboard/Esc)
# =============================================================================
extends Control

enum HubTab { GEAR, MAP, TRANSIT, INCIDENTS }

@onready var continue_button: DragTargetButton = $btn_continue
@onready var quit_button: DragTargetButton = $btn_out
@onready var settings_button: DragTargetButton = $btn_settings
@onready var last_save: DragTargetButton = $btn_last_save
@onready var drag_handle: Button = $btn_drag_handle

@onready var _top_bar: PanelContainer = $TopBar
@onready var _tab_gear: Button = $TopBar/TopHBox/Tabs/TabGear
@onready var _tab_map: Button = $TopBar/TopHBox/Tabs/TabMap
@onready var _tab_transit: Button = $TopBar/TopHBox/Tabs/TabTransit
@onready var _tab_incidents: Button = $TopBar/TopHBox/Tabs/TabIncidents
@onready var _tab_settings: Button = $TopBar/TopHBox/Tabs/TabSettings
@onready var _pause_pill: Label = $TopBar/TopHBox/PausePill

@onready var _dossier_columns: HBoxContainer = $DossierColumns
@onready var _left_panel: PanelContainer = $DossierColumns/LeftPanel
@onready var _left_title: Label = $DossierColumns/LeftPanel/LeftVBox/LeftTitle
@onready var _left_list: VBoxContainer = $DossierColumns/LeftPanel/LeftVBox/LeftList
@onready var _center_arena: PanelContainer = $DossierColumns/CenterArena
@onready var _arena_sub: Label = $DossierColumns/CenterArena/CenterVBox/ArenaSub
@onready var _feedback_label: Label = $DossierColumns/CenterArena/CenterVBox/FeedbackLabel
@onready var _right_panel: PanelContainer = $DossierColumns/RightPanel
@onready var _right_title: Label = $DossierColumns/RightPanel/RightVBox/RightTitle
@onready var _right_list: VBoxContainer = $DossierColumns/RightPanel/RightVBox/RightList

@onready var _sub_tab_view: PanelContainer = $SubTabView
@onready var _sub_header: Label = $SubTabView/SubVBox/SubHeader
@onready var _map_canvas: StrataMapCanvas = $SubTabView/SubVBox/MapCanvas
@onready var _sub_body: VBoxContainer = $SubTabView/SubVBox/SubBody

var _drag := DragHandleController.new()

@export var settings_scene: PackedScene

var _settings: Control = null
var _in_settings: bool = false
var _active_tab: HubTab = HubTab.GEAR


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	_apply_theme()

	PlayerState.mode_changed.connect(_on_player_state_mode_changed)
	_drag.process_mode = Node.PROCESS_MODE_ALWAYS

	var morph: MorphIcon = MorphIcon.find_in(drag_handle)
	_drag.setup(drag_handle, [continue_button, quit_button, settings_button, last_save], morph, true)
	_drag.target_interacted.connect(_on_target_interacted)
	add_child(_drag)

	_tab_gear.pressed.connect(func() -> void: _switch_tab(HubTab.GEAR))
	_tab_map.pressed.connect(func() -> void: _switch_tab(HubTab.MAP))
	_tab_transit.pressed.connect(func() -> void: _switch_tab(HubTab.TRANSIT))
	_tab_incidents.pressed.connect(func() -> void: _switch_tab(HubTab.INCIDENTS))
	_tab_settings.pressed.connect(_open_settings)


func _apply_theme() -> void:
	_top_bar.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(Color(0.035, 0.043, 0.055, 0.94), UiTheme.INK_EDGE, 1, 42, 12))
	_left_panel.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_PANEL, UiTheme.INK_EDGE, 1, 20, 18))
	_center_arena.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_PANEL, UiTheme.INK_EDGE, 1, 22, 20))
	_right_panel.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_PANEL, UiTheme.INK_EDGE, 1, 20, 18))
	_sub_tab_view.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_PANEL, UiTheme.INK_EDGE, 1, 24, 20))

	UiTheme.apply_label_style(_pause_pill, UiTheme.font_mono(), 13, UiTheme.AMBER)
	UiTheme.apply_label_style(_left_title, UiTheme.font_display(), 28, UiTheme.AMBER)
	UiTheme.apply_label_style(_right_title, UiTheme.font_display(), 28, UiTheme.AMBER)
	UiTheme.apply_label_style(_sub_header, UiTheme.font_display(), 30, UiTheme.AMBER)
	UiTheme.apply_label_style(_arena_sub, UiTheme.font_mono(), 13, UiTheme.TEXT_MUTED)
	UiTheme.apply_label_style(_feedback_label, UiTheme.font_mono(), 13, UiTheme.AMBER)

	UiTheme.style_button(continue_button, UiTheme.CYAN, UiTheme.font_display(), 24)
	UiTheme.style_button(last_save, UiTheme.TEXT_PRIMARY, UiTheme.font_display(), 21)
	UiTheme.style_button(settings_button, UiTheme.TEXT_PRIMARY, UiTheme.font_display(), 21)
	UiTheme.style_button(quit_button, UiTheme.CRIMSON_SOFT, UiTheme.font_display(), 21)
	quit_button.idle_color = UiTheme.CRIMSON_SOFT
	quit_button.awaiting_color = UiTheme.CRIMSON
	_style_tabs()


func _style_tabs() -> void:
	var entries: Array[Array] = [
		[_tab_gear, HubTab.GEAR],
		[_tab_map, HubTab.MAP],
		[_tab_transit, HubTab.TRANSIT],
		[_tab_incidents, HubTab.INCIDENTS],
	]
	for pair: Array in entries:
		var btn: Button = pair[0] as Button
		var active: bool = (_active_tab == (pair[1] as HubTab))
		UiTheme.style_button(
			btn,
			UiTheme.AMBER if active else UiTheme.TEXT_MUTED,
			UiTheme.font_mono(),
			14,
			UiTheme.AMBER_DIM if active else UiTheme.INK_ROW
		)
		if active:
			btn.add_theme_color_override(&"font_color", UiTheme.AMBER)
	UiTheme.style_button(_tab_settings, UiTheme.TEXT_MUTED, UiTheme.font_mono(), 14, UiTheme.INK_ROW)


func _switch_tab(tab: HubTab) -> void:
	_active_tab = tab
	SoundSystems.play(&"menu_tick")
	_style_tabs()
	var is_gear: bool = (tab == HubTab.GEAR)
	_dossier_columns.visible = is_gear
	_sub_tab_view.visible = not is_gear
	_set_toss_controls_visible(is_gear)
	if not is_gear:
		_populate_sub_tab()


func _set_toss_controls_visible(show_them: bool) -> void:
	continue_button.visible = show_them
	quit_button.visible = show_them
	settings_button.visible = show_them
	last_save.visible = show_them
	drag_handle.visible = show_them


func _on_target_interacted(target: DragTargetButton) -> void:
	match target:
		continue_button:
			_on_continue_pressed()
		quit_button:
			_on_quit_pressed()
		settings_button:
			_open_settings()
		last_save:
			_on_last_save_pressed()


func _on_player_state_mode_changed(_old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	if new_mode == PlayerState.Mode.MENU:
		_fade_in()
	elif _in_settings:
		if _settings != null:
			await _settings.call(&"fade_out")
		_in_settings = false
		_drag.set_locked(false)
		visible = false
	elif visible:
		_fade_out()


func _on_continue_pressed() -> void:
	PlayerState.close_menu()


func _on_last_save_pressed() -> void:
	var save_sys := get_tree().get_first_node_in_group(SaveSystem.GROUP_SAVE_SYSTEM) as SaveSystem
	if save_sys == null:
		_feedback_label.text = "SAVESYSTEM UNAVAILABLE"
		_drag.reset_handle(false)
		return
	var ok: bool = save_sys.load_from_slot(0)
	if ok:
		_feedback_label.text = "SLOT 0 RESTORED · RESUMING"
		PlayerState.close_menu()
	else:
		_feedback_label.text = "NO SAVE IN SLOT 0 YET — SLEEP IN A ROOM OR PRESS [K]"
		_drag.reset_handle(false)


func _on_quit_pressed() -> void:
	_drag.set_locked(true)
	quit_button.text = "LEAVING..."
	await _fade_out()
	await get_tree().create_timer(0.6, true).timeout
	get_tree().quit()


func _fade_in() -> void:
	_active_tab = HubTab.GEAR
	_style_tabs()
	_dossier_columns.visible = true
	_sub_tab_view.visible = false
	_set_toss_controls_visible(true)
	_feedback_label.text = "FLICK PUCK TO PICK A TARGET OR CLICK DIRECTLY"
	_refresh_live_dossier()
	visible = true
	_drag.refresh_home()
	_drag.reset_handle(true)
	_drag.set_locked(false)
	modulate.a = 0.0
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "modulate:a", 1.0, 0.28)


func _fade_out() -> void:
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "modulate:a", 0.0, 0.24)
	await tween.finished
	visible = false


func _open_settings() -> void:
	if _in_settings:
		return
	if settings_scene == null:
		push_error("menu_controller: settings_scene not assigned")
		return

	_in_settings = true
	_drag.set_locked(true)

	if _settings == null:
		_settings = settings_scene.instantiate() as Control
		_settings.process_mode = Node.PROCESS_MODE_ALWAYS
		get_parent().add_child(_settings)
		_settings.connect(&"back_requested", _close_settings)

	await _fade_out()
	await _settings.call(&"fade_in")


func _close_settings() -> void:
	if not _in_settings:
		return
	if _settings != null:
		await _settings.call(&"fade_out")
	await _fade_in()
	_in_settings = false
	_drag.set_locked(false)


func _refresh_live_dossier() -> void:
	for child: Node in _left_list.get_children():
		child.queue_free()
	for child: Node in _right_list.get_children():
		child.queue_free()

	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var clock := _find_clock()
	var time_str: String = clock.get_formatted_time() if clock != null else "--:--"
	_pause_pill.text = "WORLD PAUSED · LOCAL DOSSIER · %s" % time_str

	# --- ON PERSON (Equipment + Weapon + Pockets + Inventory) ---
	if player != null:
		var equip := player.get_node_or_null(^"EquipmentComponent") as EquipmentComponent
		var weapon := player.get_node_or_null(^"WeaponComponent") as WeaponComponent
		var inv := player.get_node_or_null(^"InventoryComponent") as InventoryComponent
		if equip != null:
			var drawn_id: StringName = equip.get_drawn()
			if drawn_id != &"":
				var cap: int = weapon.get_capacity(drawn_id) if weapon != null else 0
				var ammo_txt: String = "%d / %d" % [weapon.get_rounds(drawn_id), weapon.get_reserve(drawn_id)] if cap > 0 else "IN HANDS"
				_add_gear_card("DRAWN (%s)" % String(equip.get_drawn_from()).to_upper(), _item_label(drawn_id), ammo_txt, true)
			else:
				_add_gear_card("HANDS", "Empty Hands", "PEACE" if PlayerState.stance == PlayerState.Stance.PEACE else "READY", false)

			for body_slot: StringName in [&"torso", &"feet", &"back_pack", &"back_unique"]:
				var item_id: StringName = equip.get_equipped(body_slot)
				if item_id != &"":
					_add_gear_card(String(body_slot).to_upper(), _item_label(item_id), "EQUIPPED", false)

			var pockets: Array[Dictionary] = equip.get_available_pockets()
			var free_count: int = 0
			for p: Dictionary in pockets:
				var body_id: StringName = p.get("body_slot", &"")
				var p_id: StringName = p.get("pocket", &"")
				var p_item: StringName = equip.get_pocket_item(body_id, p_id)
				if p_item == &"":
					free_count += 1
				else:
					_add_gear_card("POCKET · %s" % String(p_id).to_upper(), _item_label(p_item), "STOWED", false)
			_add_gear_card("POCKETS CAPACITY", "%d / %d FREE" % [free_count, pockets.size()], "QUICK DRAW", false)

		if inv != null:
			var tokens: int = inv.get_count(FareGates.TOKEN)
			_add_gear_card("TRANSIT TOKENS", "Brass Gate Tokens", "×%d" % tokens, false)

	# --- CITY RECORD (World + Vitals + Needs + IrisRecords + IncidentRegistry) ---
	var district: String = WorldSystems.current_district if not WorldSystems.current_district.is_empty() else "CALDERA 01"
	var alt_m: int = roundi(player.global_position.y) if player != null else 0
	var stratum_name: String = "I · DOGGERLAND"
	if player != null:
		if player.global_position.y >= WorldSystems.STRATUM_MANIFOLD_TOP:
			stratum_name = "III · GLARE"
		elif player.global_position.y >= WorldSystems.STRATUM_DOGGERLAND_TOP:
			stratum_name = "II · MANIFOLD"
	_add_kv_row(_right_list, "STRATUM / DECK", "%s (%+dm)" % [stratum_name, alt_m], UiTheme.TEXT_PRIMARY)
	_add_kv_row(_right_list, "DISTRICT", district.to_upper(), UiTheme.AMBER)

	if player != null:
		var hp := player.get_node_or_null(^"HealthComponent") as HealthComponent
		if hp != null:
			var hp_pct: int = roundi((hp.current_health / maxf(hp.max_health, 1.0)) * 100.0)
			var conds: PackedStringArray = hp.get_condition_names()
			var cond_txt: String = ", ".join(conds).to_upper() if not conds.is_empty() else "STABLE"
			_add_kv_row(_right_list, "BODY", "%d%% · %s" % [hp_pct, cond_txt], UiTheme.CRIMSON_SOFT if not conds.is_empty() else UiTheme.TEXT_PRIMARY)

		var needs := player.get_node_or_null(^"NeedsComponent") as NeedsComponent
		if needs != null:
			const FOOD_W: PackedStringArray = ["FED", "HUNGRY", "STARVING"]
			const SLEEP_W: PackedStringArray = ["RESTED", "TIRED", "WORN OUT"]
			var f_band: int = clampi(int(needs.get_band(NeedsComponent.Need.FOOD)), 0, 2)
			var s_band: int = clampi(int(needs.get_band(NeedsComponent.Need.SLEEP)), 0, 2)
			_add_kv_row(_right_list, "NEEDS", "%s · %s" % [FOOD_W[f_band], SLEEP_W[s_band]], UiTheme.AMBER if f_band > 0 or s_band > 0 else UiTheme.TEXT_PRIMARY)

		var records := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
		if records != null and player.has_method(&"get_actor_id"):
			var aid: StringName = player.call(&"get_actor_id")
			_add_kv_row(_right_list, "IRIS CREDIT / OWED", "◉ %d  ·  OWED %d" % [records.get_credit(aid), records.get_owed(aid)], UiTheme.CYAN)

	var reg := get_tree().get_first_node_in_group(IncidentRegistry.GROUP_INCIDENT_REGISTRY) as IncidentRegistry
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(Color(0.68, 0.10, 0.08, 0.12), UiTheme.CRIMSON, 1, 12, 10))
	var box_lbl := Label.new()
	box_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if reg != null and reg.get_latest_incident() != null:
		var inc: Incident = reg.get_latest_incident()
		var src_name: String = "WITNESS VOTIVE (FACE CEILING)" if inc.source == Incident.Source.WITNESS_REPORT else "DIRECT SENSOR"
		box_lbl.text = "INCIDENT REGISTRY · ACTIVE ENTRY\nSource: %s\nLocation: (%d, %d, %d)" % [
			src_name, roundi(inc.position.x), roundi(inc.position.y), roundi(inc.position.z)
		]
	else:
		box_lbl.text = "INCIDENT REGISTRY · CLEAR\nNo recent assaults recorded on city network. Human Clerks carry Votive (FACE); Machines read IRIS < 3 m."
	UiTheme.apply_label_style(box_lbl, UiTheme.font_mono(), 10, UiTheme.TEXT_CREAM)
	box.add_child(box_lbl)
	_right_list.add_child(box)


func _populate_sub_tab() -> void:
	for child: Node in _sub_body.get_children():
		child.queue_free()

	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	_map_canvas.visible = (_active_tab == HubTab.MAP)
	_sub_body.visible = (_active_tab != HubTab.MAP)

	match _active_tab:
		HubTab.MAP:
			_sub_header.text = "STRATA MAP (10 KM WORLD)"
			if player != null:
				_map_canvas.update_player(player.global_position, player.rotation.y)
		HubTab.TRANSIT:
			_sub_header.text = "TRANSIT NETWORK"
			_add_kv_row(_sub_body, "M1 · CALDERA RING", "Inner orbital deck · 4 stations · Elevated viaduct", UiTheme.AMBER)
			_add_kv_row(_sub_body, "M2 · CROSS DIAMETER", "Caldera 01 <-> Outer shelf · Visible above spawn", UiTheme.AMBER)
			_add_kv_row(_sub_body, "M3 · MANIFOLD RING", "Stratum II (+1547.5 m) · Connects upper decks", UiTheme.CYAN)
			_add_kv_row(_sub_body, "M5 · GLARE ORBIT", "Outer r=1650 m elevated ring · Zero tower clash", UiTheme.CYAN)
			_add_kv_row(_sub_body, "B1 / B2 HOVER BUS", "Doggerland Lower Loop <-> West Shore Greenhouse", UiTheme.TEXT_PRIMARY)
			_add_kv_row(_sub_body, "MANIFOLD PNEUMO TUBES", "Vertical transit shafts & F-gates across strata", UiTheme.TEXT_PRIMARY)
		HubTab.INCIDENTS:
			_sub_header.text = "INCIDENT REGISTRY"
			var reg := get_tree().get_first_node_in_group(IncidentRegistry.GROUP_INCIDENT_REGISTRY) as IncidentRegistry
			if reg == null or reg.get_latest_incident() == null:
				_add_kv_row(_sub_body, "CITY RECORD", "No incidents logged in the current 24h window.", UiTheme.TEXT_PRIMARY)
			elif player != null:
				var list: Array[Incident] = reg.get_incidents_near(player.global_position, 15000.0, 24.0)
				_add_kv_row(_sub_body, "RECENT ENTRIES", "%d active facts" % list.size(), UiTheme.CRIMSON_SOFT)
				for inc: Incident in list:
					var src: String = "WITNESS_REPORT (Clerk Votive)" if inc.source == Incident.Source.WITNESS_REPORT else "DIRECT (Assault)"
					_add_kv_row(_sub_body, src, "at (%d, %d, %d) · %.1fh" % [roundi(inc.position.x), roundi(inc.position.y), roundi(inc.position.z), inc.timestamp], UiTheme.TEXT_CREAM)


func _add_gear_card(slot_txt: String, title_txt: String, right_txt: String, active: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(
		&"panel",
		UiTheme.make_panel_style(
			UiTheme.AMBER_DIM if active else UiTheme.INK_ROW,
			UiTheme.AMBER if active else UiTheme.INK_EDGE_SOFT,
			1, 12, 9
		)
	)
	var h := HBoxContainer.new()
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := Label.new()
	s.text = slot_txt
	UiTheme.apply_label_style(s, UiTheme.font_mono(), 9, UiTheme.TEXT_MUTED)
	var t := Label.new()
	t.text = title_txt
	UiTheme.apply_label_style(t, UiTheme.font_body_bold(), 14, UiTheme.TEXT_PRIMARY)
	v.add_child(s)
	v.add_child(t)
	var r := Label.new()
	r.text = right_txt
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_label_style(r, UiTheme.font_mono(), 11, UiTheme.AMBER)
	h.add_child(v)
	h.add_child(r)
	p.add_child(h)
	_left_list.add_child(p)


func _add_kv_row(parent_box: VBoxContainer, key_txt: String, val_txt: String, val_col: Color) -> void:
	var h := HBoxContainer.new()
	var k := Label.new()
	k.text = key_txt
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label_style(k, UiTheme.font_mono(), 11, UiTheme.TEXT_MUTED)
	var v := Label.new()
	v.text = val_txt
	UiTheme.apply_label_style(v, UiTheme.font_body_bold(), 13, val_col)
	h.add_child(k)
	h.add_child(v)
	parent_box.add_child(h)


func _item_label(item_id: StringName) -> String:
	var catalog: ItemCatalog = ItemCatalog.shared()
	var item: ItemResource = catalog.find(item_id) if catalog != null else null
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return String(item_id).capitalize()


func _find_clock() -> GameClockSystem:
	for n: Node in get_tree().root.get_children():
		var found := n.find_child("GameClockSystem", true, false) as GameClockSystem
		if found != null:
			return found
	return null

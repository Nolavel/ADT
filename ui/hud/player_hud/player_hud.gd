# =============================================================================
# player_hud.gd — PlayerHUD: Option 1 Outer-Shoulder CoD Anchor + Hover HUD.
#
# Renders tactical vitals, stamina, active firearm magazine, and transient
# needs/purse on a compact Noir ink plate anchored beside the player's outer
# (non-aiming) shoulder via Camera3D.unproject_position(), never intruding on
# the central aim cone, floor sightline, HoldPrompt, or Subtitles lane.
#
# Switches seamlessly into Hover Flight telemetry in PlayerState.Mode.HOVER,
# auto-fades during calm full-health traversal, and supports CORNER/OFF modes
# via GameSettings.
#
# Dependencies: WorldContext (via on_world_ready), GameSettings, UiTheme.
# =============================================================================
class_name PlayerHUD
extends Control

const CARD_ANCHOR_SMOOTH: float = 18.0
const ALPHA_SMOOTH: float = 10.0
const STRIP_ALPHA_SMOOTH: float = 6.0
const CORNER_MARGIN := Vector2(24.0, 24.0)
const RETICLE_GUARD_PX: float = 22.0
const VIEWPORT_MARGIN_PX: float = 16.0
const SHOULDER_GAP_PX: float = 18.0
const STRATUM_WAKE_TIME: float = 4.0

@export var margin: Vector2 = CORNER_MARGIN
@export var gauge_spacing: float = 6.0

@onready var _stratum_strip: PanelContainer = $StratumStrip
@onready var _stratum_label: Label = $StratumStrip/StratumLabel
@onready var _shoulder_card: PanelContainer = $ShoulderCard
@onready var _spine_bar: ColorRect = $ShoulderCard/CardHBox/SpineBar
@onready var _status_stack: VBoxContainer = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack
@onready var _stamina_gauge: StaminaGauge = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/HealthRow/StaminaGauge
@onready var _health_bar: StatusBarWidget = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/HealthRow/VitalsCol/HealthBar
@onready var _body_label: Label = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/HealthRow/VitalsCol/BodyHeader/BodyLabel
@onready var _cond_label: Label = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/HealthRow/VitalsCol/BodyHeader/CondLabel
@onready var _stance_indicator: Control = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/HealthRow/StanceIndicator
@onready var _needs_readout: NeedsReadout = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/NeedsReadout
@onready var _ammo_row: HBoxContainer = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/AmmoRow
@onready var _weapon_tag: Label = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/AmmoRow/WeaponTag
@onready var _ammo: AmmoIndicator = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/AmmoRow/AmmoIndicator
@onready var _purse_readout: PurseReadout = $ShoulderCard/CardHBox/Padding/CardVBox/StatusStack/PurseReadout
@onready var _hover_panel: VBoxContainer = $ShoulderCard/CardHBox/Padding/CardVBox/HoverPanel
@onready var _hover_speed: Label = $ShoulderCard/CardHBox/Padding/CardVBox/HoverPanel/HoverTop/HoverSpeed
@onready var _hover_trim: Label = $ShoulderCard/CardHBox/Padding/CardVBox/HoverPanel/HoverTop/HoverTrim
@onready var _hover_meta: Label = $ShoulderCard/CardHBox/Padding/CardVBox/HoverPanel/HoverMeta
@onready var _hover_hint: Label = $ShoulderCard/CardHBox/Padding/CardVBox/HoverPanel/HoverHint
@onready var _key_strip: PanelContainer = $KeyStrip
@onready var _key_strip_label: Label = $KeyStrip/KeyStripLabel
@onready var _key_hints_panel: KeyHintsPanel = $KeyHintsPanel

var _player: Node3D = null
var _health: HealthComponent = null
var _stamina: StaminaComponent = null
var _weapon: WeaponComponent = null
var _equipment: EquipmentComponent = null
var _clock: GameClockSystem = null

var _card_pos: Vector2 = CORNER_MARGIN
var _card_pos_initialized: bool = false
var _card_alpha: float = 1.0
var _strip_alpha: float = 0.85
var _strip_wake_timer: float = STRATUM_WAKE_TIME
var _tether_active: bool = false
var _tether_start: Vector2 = Vector2.ZERO
var _tether_end: Vector2 = Vector2.ZERO
var _tether_color: Color = UiTheme.AMBER
var _has_firearm_drawn: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_visual_styles()

	PlayerState.mode_changed.connect(_on_player_state_changed)
	PlayerState.stance_changed.connect(_on_stance_changed)
	InputSystems.status_pressed.connect(_on_status_pressed)
	InputSystems.key_hints_enabled_changed.connect(_on_key_hints_toggled)
	WorldSystems.district_changed.connect(_on_world_landmark_changed)
	WorldSystems.stratum_changed.connect(_on_stratum_changed)
	GameSettings.subscribe(_on_settings_changed)
	_on_settings_changed()
	_refresh_key_strip()


func _exit_tree() -> void:
	GameSettings.unsubscribe(_on_settings_changed)


func _apply_visual_styles() -> void:
	_status_stack.add_theme_constant_override(&"separation", int(gauge_spacing))

	var card_style := UiTheme.make_panel_style(UiTheme.INK_BG, UiTheme.INK_EDGE, 1, 0, 0)
	_shoulder_card.add_theme_stylebox_override(&"panel", card_style)

	var strip_style := StyleBoxFlat.new()
	strip_style.bg_color = Color(0.035, 0.043, 0.055, 0.78)
	strip_style.border_color = Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.75)
	strip_style.border_width_bottom = 2
	strip_style.content_margin_left = 14.0
	strip_style.content_margin_right = 14.0
	strip_style.content_margin_top = 3.0
	strip_style.content_margin_bottom = 3.0
	_stratum_strip.add_theme_stylebox_override(&"panel", strip_style)

	var key_style := StyleBoxFlat.new()
	key_style.bg_color = Color(0.035, 0.043, 0.055, 0.76)
	key_style.border_color = Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.65)
	key_style.border_width_left = 2
	key_style.content_margin_left = 10.0
	key_style.content_margin_right = 10.0
	key_style.content_margin_top = 4.0
	key_style.content_margin_bottom = 4.0
	_key_strip.add_theme_stylebox_override(&"panel", key_style)

	UiTheme.apply_label_style(_stratum_label, UiTheme.font_mono(), 14, UiTheme.AMBER)
	UiTheme.apply_label_style(_body_label, UiTheme.font_mono(), 13, UiTheme.TEXT_MUTED)
	UiTheme.apply_label_style(_cond_label, UiTheme.font_mono(), 12, UiTheme.CRIMSON_SOFT)
	UiTheme.apply_label_style(_weapon_tag, UiTheme.font_display(), 16, UiTheme.AMBER)
	UiTheme.apply_label_style(_hover_speed, UiTheme.font_numeral(), 26, UiTheme.TEXT_PRIMARY)
	UiTheme.apply_label_style(_hover_trim, UiTheme.font_mono(), 13, UiTheme.CYAN)
	UiTheme.apply_label_style(_hover_meta, UiTheme.font_mono(), 13, UiTheme.AMBER)
	UiTheme.apply_label_style(_hover_hint, UiTheme.font_mono(), 12, UiTheme.TEXT_MUTED)
	UiTheme.apply_label_style(_key_strip_label, UiTheme.font_mono(), 13, UiTheme.TEXT_MUTED)


func on_world_ready(context: WorldContext) -> void:
	if not is_node_ready():
		await ready

	_clock = context.get_system(GameClockSystem) as GameClockSystem

	if context.player == null:
		push_warning("[PlayerHUD] no player in context — status bars stay idle")
		return

	_player = context.player
	_health = _player.get_node_or_null(^"HealthComponent") as HealthComponent
	if _health == null:
		push_warning("[PlayerHUD] player has no HealthComponent — status bars stay idle")
		return

	_stamina = _player.get_node_or_null(^"StaminaComponent") as StaminaComponent
	_health.health_changed.connect(_on_health_changed)
	_health.condition_changed.connect(_on_condition_changed)

	_on_health_changed(_health.current_health, _health.max_health)
	_on_condition_changed(_health.conditions)

	_bind_ammo(context)
	_stamina_gauge.bind(_player)
	_key_hints_panel.bind(_player)
	_purse_readout.bind(_player)
	_needs_readout.bind(_player)
	_update_stratum_strip()
	_refresh_spine_visuals()


func _bind_ammo(context: WorldContext) -> void:
	_weapon = context.player.get_node_or_null(^"WeaponComponent") as WeaponComponent
	_equipment = context.player.get_node_or_null(^"EquipmentComponent") as EquipmentComponent
	if _weapon == null or _equipment == null:
		return

	_weapon.ammo_changed.connect(_on_ammo_changed)
	if context.player.has_signal(&"reload_refused"):
		context.player.reload_refused.connect(_on_reload_refused)
	if context.player.has_signal(&"reload_started"):
		context.player.reload_started.connect(_on_reload_started)
	_equipment.drawn_changed.connect(_on_drawn_changed)
	_on_drawn_changed(_equipment.get_drawn())


func _process(delta: float) -> void:
	if PlayerState.mode == PlayerState.Mode.MENU:
		visible = false
		return
	visible = true

	if _strip_wake_timer > 0.0:
		_strip_wake_timer = maxf(_strip_wake_timer - delta, 0.0)

	_update_stratum_strip()
	_update_hover_telemetry()
	_update_shoulder_card(delta)
	_update_strip_fade(delta)
	queue_redraw()


func _draw() -> void:
	if not _tether_active or not _shoulder_card.visible or _shoulder_card.modulate.a <= 0.05:
		return
	var line_col := Color(_tether_color.r, _tether_color.g, _tether_color.b, 0.72 * _shoulder_card.modulate.a)
	var dot_col := Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.92 * _shoulder_card.modulate.a)
	draw_line(_tether_start, _tether_end, line_col, 1.5, true)
	draw_circle(_tether_end, 3.0, dot_col)


func _update_shoulder_card(delta: float) -> void:
	GameSettings.ensure_loaded()
	if GameSettings.hud_mode == GameSettings.HudMode.OFF:
		_shoulder_card.visible = false
		_tether_active = false
		return

	_shoulder_card.visible = true
	var in_hover: bool = PlayerState.mode == PlayerState.Mode.HOVER
	_status_stack.visible = not in_hover
	_hover_panel.visible = in_hover
	_refresh_spine_visuals()

	var target_alpha: float = _compute_target_alpha(in_hover)
	_card_alpha = lerpf(_card_alpha, target_alpha, 1.0 - exp(-ALPHA_SMOOTH * delta))
	_shoulder_card.modulate.a = _card_alpha

	var vp_size: Vector2 = get_viewport_rect().size
	_shoulder_card.reset_size()
	var card_size: Vector2 = _shoulder_card.get_combined_minimum_size()
	_shoulder_card.size = card_size

	if GameSettings.hud_mode == GameSettings.HudMode.CORNER or _player == null:
		_shoulder_card.position = margin
		_tether_active = false
		return

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		_shoulder_card.position = margin
		_tether_active = false
		return

	var anchor_world: Vector3
	var place_on_left: bool = true
	if in_hover and is_instance_valid(PlayerState.current_hover):
		var hover_node: Node3D = PlayerState.current_hover
		anchor_world = hover_node.global_position + Vector3.UP * 1.1 + cam.global_basis.x * 1.8
		place_on_left = false
	else:
		var shoulder_right: bool = _is_camera_shoulder_right(cam)
		place_on_left = shoulder_right
		var side_sign: float = -1.0 if shoulder_right else 1.0
		var shoulder_h: float = 1.4
		if _player.has_method(&"get_shoulder_height"):
			shoulder_h = float(_player.call(&"get_shoulder_height"))
		anchor_world = _player.global_position + Vector3.UP * shoulder_h + cam.global_basis.x * (0.42 * side_sign)

	if cam.is_position_behind(anchor_world):
		_tether_active = false
		return

	var anchor_px: Vector2 = cam.unproject_position(anchor_world)
	var center_x: float = vp_size.x * 0.5
	var desired: Vector2 = Vector2.ZERO
	if place_on_left:
		desired.x = minf(anchor_px.x - card_size.x - SHOULDER_GAP_PX, center_x - card_size.x - RETICLE_GUARD_PX)
		desired.x = maxf(desired.x, VIEWPORT_MARGIN_PX)
	else:
		desired.x = maxf(anchor_px.x + SHOULDER_GAP_PX, center_x + RETICLE_GUARD_PX)
		desired.x = minf(desired.x, vp_size.x - card_size.x - VIEWPORT_MARGIN_PX)

	desired.y = clampf(anchor_px.y - 18.0, 44.0, vp_size.y - card_size.y - 84.0)

	if not _card_pos_initialized:
		_card_pos = desired
		_card_pos_initialized = true
	else:
		_card_pos = _card_pos.lerp(desired, 1.0 - exp(-CARD_ANCHOR_SMOOTH * delta))
	_shoulder_card.position = _card_pos

	if place_on_left:
		_tether_start = Vector2(_card_pos.x + card_size.x, _card_pos.y + 18.0)
	else:
		_tether_start = Vector2(_card_pos.x, _card_pos.y + 18.0)
	_tether_end = Vector2(
		clampf(anchor_px.x, VIEWPORT_MARGIN_PX, vp_size.x - VIEWPORT_MARGIN_PX),
		clampf(anchor_px.y, 44.0, vp_size.y - 84.0)
	)
	_tether_active = _tether_start.distance_to(_tether_end) <= 140.0


func _compute_target_alpha(in_hover: bool) -> float:
	if in_hover:
		return 0.94
	if PlayerState.is_aiming:
		return 0.65
	if not GameSettings.hud_calm_autofade:
		return 1.0
	var combat: bool = PlayerState.stance == PlayerState.Stance.COMBAT
	var injured: bool = _health != null and (
		_health.current_health < _health.max_health - 0.5 or not _health.get_condition_names().is_empty()
	)
	var low_stamina: bool = _stamina != null and _stamina.get_stamina_ratio() < 0.94
	var transient_open: bool = _needs_readout.visible or _purse_readout.visible
	if combat or _has_firearm_drawn or injured or low_stamina or transient_open:
		return 1.0
	return 0.16


func _refresh_spine_visuals() -> void:
	if PlayerState.mode == PlayerState.Mode.HOVER:
		_spine_bar.color = UiTheme.CYAN
		_tether_color = UiTheme.CYAN
		_stance_indicator.visible = false
	elif PlayerState.stance == PlayerState.Stance.COMBAT:
		_spine_bar.color = UiTheme.CRIMSON
		_tether_color = UiTheme.CRIMSON
		_stance_indicator.visible = (GameSettings.hud_mode == GameSettings.HudMode.CORNER)
	else:
		_spine_bar.color = Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.45)
		_tether_color = UiTheme.AMBER
		# visual_language.md: never show a passive "PEACE" state badge in shoulder mode.
		_stance_indicator.visible = false


func _update_hover_telemetry() -> void:
	if PlayerState.mode != PlayerState.Mode.HOVER:
		return
	var hover := PlayerState.current_hover as HoverBase
	if hover == null:
		return
	var kmh: int = roundi(hover.velocity.length() * 3.6)
	var alt: int = roundi(hover.global_position.y)
	var trim_y: int = roundi(hover.velocity.y)
	_hover_speed.text = "%d" % kmh
	_hover_trim.text = "KM/H · TRIM %+d" % trim_y
	_hover_meta.text = "ALT %+dm · %s" % [alt, _stratum_title_for_y(hover.global_position.y)]


func _update_stratum_strip() -> void:
	var alt_m: int = 0
	var stratum_text: String = "STRATUM I"
	if _player != null:
		alt_m = roundi(_player.global_position.y)
		stratum_text = _stratum_title_for_y(_player.global_position.y)
	var district: String = WorldSystems.current_district
	if district.is_empty():
		district = "CALDERA 01"
	var cam: Camera3D = get_viewport().get_camera_3d()
	var compass: String = "---"
	if cam != null:
		var fwd: Vector3 = -cam.global_basis.z
		var deg: int = posmod(roundi(rad_to_deg(atan2(fwd.x, -fwd.z))), 360)
		compass = "%s %03d°" % [_cardinal_from_deg(deg), deg]
	var clock_str: String = "--:--"
	if _clock != null:
		var h: float = _clock.get_hour_of_day()
		var hh: int = int(floor(h)) % 24
		var mm: int = int(floor((h - floor(h)) * 60.0)) % 60
		clock_str = "%02d:%02d" % [hh, mm]
	_stratum_label.text = "%s  ·  %s · %s  ·  ALT %+dm  ·  %s" % [
		compass, stratum_text, district.to_upper(), alt_m, clock_str
	]


func _update_strip_fade(delta: float) -> void:
	if GameSettings.hud_mode == GameSettings.HudMode.OFF:
		_stratum_strip.visible = false
		return
	_stratum_strip.visible = true
	var want_bright: bool = (
		PlayerState.mode == PlayerState.Mode.HOVER
		or PlayerState.stance == PlayerState.Stance.COMBAT
		or _strip_wake_timer > 0.0
		or not GameSettings.hud_calm_autofade
	)
	var target: float = 0.92 if want_bright else 0.42
	_strip_alpha = lerpf(_strip_alpha, target, 1.0 - exp(-STRIP_ALPHA_SMOOTH * delta))
	_stratum_strip.modulate.a = _strip_alpha


func _refresh_key_strip() -> void:
	GameSettings.ensure_loaded()
	if GameSettings.key_hints_mode != GameSettings.KeyHintsMode.RIBBON:
		_key_strip.visible = false
		return
	_key_strip.visible = not InputSystems.key_hints_enabled
	if PlayerState.mode == PlayerState.Mode.HOVER:
		_key_strip_label.text = "[WASD] FLY  [SPACE/CTRL] ELEV  [V] VIEW  [F] EXIT  [H] CONTROLS  [ESC] PAUSE"
	else:
		_key_strip_label.text = "[TAB] DRAW  [R] RELOAD  [T] STANCE  [Z] SHOULDER  [X] STATUS  [H] CONTROLS  [ESC] PAUSE"


func _is_camera_shoulder_right(cam: Camera3D) -> bool:
	if cam.has_method(&"get_on_foot_component"):
		var on_foot := cam.call(&"get_on_foot_component") as OnFootCameraComponent
		if on_foot != null:
			return on_foot.is_shoulder_right()
	return true


func _stratum_title_for_y(y_pos: float) -> String:
	if y_pos >= WorldSystems.STRATUM_MANIFOLD_TOP:
		return "STRATUM III"
	if y_pos >= WorldSystems.STRATUM_DOGGERLAND_TOP:
		return "STRATUM II"
	return "STRATUM I"


func _cardinal_from_deg(deg: int) -> String:
	const NAMES: PackedStringArray = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx: int = int(floor((float(deg) + 22.5) / 45.0)) % 8
	return NAMES[idx]


func _on_player_state_changed(_old_mode: PlayerState.Mode, _new_mode: PlayerState.Mode) -> void:
	_card_pos_initialized = false
	_strip_wake_timer = STRATUM_WAKE_TIME
	_refresh_key_strip()


func _on_stance_changed(_old_stance: PlayerState.Stance, _new_stance: PlayerState.Stance) -> void:
	_strip_wake_timer = STRATUM_WAKE_TIME
	_refresh_spine_visuals()


func _on_status_pressed() -> void:
	_strip_wake_timer = STRATUM_WAKE_TIME


func _on_world_landmark_changed(_name: String) -> void:
	_strip_wake_timer = STRATUM_WAKE_TIME


func _on_stratum_changed(_old_s: WorldSystems.Stratum, _new_s: WorldSystems.Stratum) -> void:
	_strip_wake_timer = STRATUM_WAKE_TIME


func _on_key_hints_toggled(_enabled: bool) -> void:
	_refresh_key_strip()


func _on_settings_changed() -> void:
	_refresh_spine_visuals()
	_refresh_key_strip()


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.set_ratio(current / maximum)


func _on_condition_changed(_conditions: int) -> void:
	var names: PackedStringArray = _health.get_condition_names()
	_health_bar.set_labels(PackedStringArray())
	_cond_label.text = ", ".join(names).to_upper() if not names.is_empty() else ""


func _on_drawn_changed(item_id: StringName) -> void:
	var capacity: int = _weapon.get_capacity(item_id)
	if capacity <= 0:
		_has_firearm_drawn = false
		_ammo_row.visible = false
		_ammo.clear()
		return
	_has_firearm_drawn = true
	_ammo_row.visible = true
	var catalog: ItemCatalog = ItemCatalog.shared()
	var item_res: ItemResource = catalog.find(item_id) if catalog != null else null
	if item_res != null and not item_res.display_name.is_empty():
		_weapon_tag.text = item_res.display_name.to_upper()
	else:
		_weapon_tag.text = String(item_id).to_upper()
	_ammo.set_ammo(
		_weapon.get_rounds(item_id), capacity, _weapon.get_reserve(item_id)
	)


func _on_reload_refused(_item_id: StringName) -> void:
	if _ammo != null and _ammo.visible:
		_ammo.flash_refusal()


func _on_reload_started(item_id: StringName, fill_time: float) -> void:
	if _ammo == null or not _ammo.visible:
		return
	if _equipment == null or _equipment.get_drawn() != item_id:
		return
	_ammo.begin_reload(fill_time)


func _on_ammo_changed(item_id: StringName, rounds: int, capacity: int, reserve: int) -> void:
	if _equipment.get_drawn() != item_id:
		return
	_ammo.set_ammo(rounds, capacity, reserve)

# =============================================================================
# player_hud.gd — PlayerHUD: Torn India-Ink 2.5D Spatial Shoulder HUD.
#
# Built strictly on docs/visual_language.md & docs/core_loop.md:
#   - ONLY body and hands speak: StaminaGauge, 3-third StatusBarWidget (+ real
#     injuries), and AmmoIndicator (only while a firearm is drawn, with a 1.5 s
#     weapon-name flash on draw). Needs & Purse appear only on change/threshold
#     or [X]. Altitude/speed appear only inside Mode.HOVER.
#   - ZERO boxes, ZERO borders, ZERO tether tails, ZERO cyan, ZERO top/bottom
#     bars. Backed by organic torn India ink (hud_ink_blot.gdshader) tilted in
#     2.5D perspective toward the player's outer shoulder (3d_perspective_2d.gdshader).
#   - Dissolves completely to 0% during calm traversal (ink-in then content;
#     content-out then ink-out) and disables its SubViewport when hidden.
# =============================================================================
class_name PlayerHUD
extends Control

const CORNER_MARGIN := Vector2(24.0, 24.0)
const ANCHOR_SMOOTH: float = 16.0
const ROT_SMOOTH: float = 12.0
const RETICLE_GUARD_PX: float = 24.0
const VIEWPORT_MARGIN_PX: float = 12.0
const SHOULDER_GAP_PX: float = 4.0

const CALM_HOLD_TIME: float = 1.25
const BLOT_APPEAR_TIME: float = 0.24
const CONTENT_IN_TIME: float = 0.16
const CONTENT_OUT_TIME: float = 0.20
const BLOT_DISSOLVE_TIME: float = 0.30
const WEAPON_FLASH_TIME: float = 1.5

const BONE := Color(0.94, 0.89, 0.78, 1.0)
const BRASS := Color(0.86, 0.72, 0.42, 1.0)
const BRICK := Color(0.82, 0.22, 0.16, 1.0)
const COMPACT_VP_SIZE := Vector2i(390, 220)
const DOSSIER_VP_BASE := Vector2i(500, 336)
const DOSSIER_VP_MAX_H := 430

@export var margin: Vector2 = CORNER_MARGIN
@export var perspective_yaw_deg: float = 17.0
@export var perspective_pitch_deg: float = -4.0

@onready var _sub_viewport: SubViewport = $InkSubViewport
@onready var _ink_blot: ColorRect = $InkSubViewport/CanvasRoot/InkBlot
@onready var _content_vbox: VBoxContainer = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox
@onready var _status_stack: VBoxContainer = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack
@onready var _identity_dossier: IdentityDossier = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/IdentityDossier
@onready var _stamina_gauge: StaminaGauge = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/HealthRow/StaminaGauge
@onready var _health_bar: StatusBarWidget = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/HealthRow/HealthBar
@onready var _weapon_flash: Label = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/WeaponFlash
@onready var _ammo: AmmoIndicator = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/AmmoIndicator
@onready var _needs_readout: NeedsReadout = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/NeedsReadout
@onready var _purse_readout: PurseReadout = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/StatusStack/PurseReadout
@onready var _hover_panel: VBoxContainer = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/HoverPanel
@onready var _hover_speed: Label = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/HoverPanel/HoverTop/HoverSpeed
@onready var _hover_trim: Label = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/HoverPanel/HoverTop/HoverTrim
@onready var _hover_meta: Label = $InkSubViewport/CanvasRoot/ContentCenter/ContentMargin/ContentVBox/HoverPanel/HoverMeta
@onready var _display: TextureRect = $PerspectiveDisplay
@onready var _key_hints_panel: KeyHintsPanel = $KeyHintsPanel

var _player: Node3D = null
var _health: HealthComponent = null
var _stamina: StaminaComponent = null
var _weapon: WeaponComponent = null
var _equipment: EquipmentComponent = null

var _card_pos: Vector2 = CORNER_MARGIN
var _card_pos_initialized: bool = false
var _current_rot_y: float = 17.0
var _current_hurt_mix: float = 0.0
var _current_ads_alpha: float = 1.0
var _has_firearm_drawn: bool = false
var _last_hp: float = -1.0
var _impact_pulse: float = 0.0
var _impact_jolt: Vector2 = Vector2.ZERO

var _awake: bool = false
var _calm_timer: float = 0.0
var _status_ping_timer: float = 0.0
var _weapon_flash_timer: float = 0.0
var _visibility_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_typography()
	_set_blot_progress(0.0)
	_content_vbox.modulate.a = 0.0
	_display.visible = false
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	PlayerState.mode_changed.connect(_on_player_mode_changed)
	PlayerState.stance_changed.connect(_on_stance_changed)
	InputSystems.status_pressed.connect(_on_status_pressed)
	GameSettings.subscribe(_on_settings_changed)


func _exit_tree() -> void:
	GameSettings.unsubscribe(_on_settings_changed)
	_kill_visibility_tween()


func _apply_typography() -> void:
	UiTheme.apply_label_style(_weapon_flash, UiTheme.font_display(), 15, BRASS)
	UiTheme.apply_label_style(_hover_speed, UiTheme.font_numeral(), 28, BONE)
	_hover_trim.draw.connect(_draw_hold_lock)
	UiTheme.apply_label_style(_hover_trim, UiTheme.font_mono(), 13, BRASS)
	UiTheme.apply_label_style(_hover_meta, UiTheme.font_mono(), 12, Color(BONE.r, BONE.g, BONE.b, 0.72))


func on_world_ready(context: WorldContext) -> void:
	if not is_node_ready():
		await ready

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
	_identity_dossier.bind(_player)
	_purse_readout.bind(_player)
	_needs_readout.bind(_player)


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
	if PlayerState.mode == PlayerState.Mode.MENU or InputSystems.has_ui_overlay():
		visible = false
		return
	visible = true

	if _status_ping_timer > 0.0:
		_status_ping_timer = maxf(_status_ping_timer - delta, 0.0)

	if _weapon_flash_timer > 0.0:
		_weapon_flash_timer = maxf(_weapon_flash_timer - delta, 0.0)
		_weapon_flash.modulate.a = clampf(_weapon_flash_timer / 0.35, 0.0, 1.0)
		if _weapon_flash_timer <= 0.0:
			_weapon_flash.visible = false

	GameSettings.ensure_loaded()
	var hud_off: bool = (GameSettings.hud_mode == GameSettings.HudMode.OFF)
	var in_hover: bool = (PlayerState.mode == PlayerState.Mode.HOVER)
	_status_stack.visible = not in_hover
	_hover_panel.visible = in_hover

	var should_be_awake: bool = (not hud_off) and _should_wake(in_hover)
	if should_be_awake:
		_calm_timer = 0.0
		if not _awake:
			_begin_wake()
	elif _awake:
		if hud_off:
			_begin_dissolve()
		else:
			_calm_timer += delta
			if _calm_timer >= CALM_HOLD_TIME:
				_begin_dissolve()

	if not _display.visible:
		return

	_sync_viewport_size(in_hover)
	_update_hover_telemetry()
	_update_hurt_tint(delta)
	_update_perspective_placement(delta, in_hover)


func _sync_viewport_size(in_hover: bool) -> void:
	var target_size := COMPACT_VP_SIZE
	if not in_hover and _identity_dossier != null and _identity_dossier.visible:
		var base_h: int = 266
		if _needs_readout.visible:
			base_h += 38
		if _purse_readout.visible:
			base_h += 28
		var h: int = mini(base_h + _identity_dossier.get_extra_height(), DOSSIER_VP_MAX_H)
		target_size = Vector2i(DOSSIER_VP_BASE.x, h)
	elif not in_hover and _needs_readout.visible and _purse_readout.visible:
		target_size = Vector2i(430, 265)
	if _sub_viewport.size == target_size:
		return
	_sub_viewport.size = target_size
	_display.size = Vector2(target_size)
	var mat := _ink_blot.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"rect_size", Vector2(target_size))


func _should_wake(in_hover: bool) -> bool:
	if in_hover:
		return true
	if not GameSettings.hud_calm_autofade:
		return true
	if _status_ping_timer > 0.0:
		return true
	if _identity_dossier != null and _identity_dossier.visible:
		return true
	if PlayerState.stance == PlayerState.Stance.COMBAT:
		return true
	if _has_firearm_drawn:
		return true
	if _health != null and (_health.current_health < _health.max_health - 0.5 or not _health.get_condition_names().is_empty()):
		return true
	if _stamina != null and _stamina.get_stamina_ratio() < 0.97:
		return true
	if _needs_readout.visible or _purse_readout.visible:
		return true
	return false


func _begin_wake() -> void:
	_awake = true
	_kill_visibility_tween()
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_display.visible = true
	var mat := _ink_blot.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"entrance_seed", randf_range(0.0, 100.0))

	var cur_p: float = _get_blot_progress()
	_visibility_tween = create_tween()
	# Ink in, then content — matching key_hints_panel.gd's exact sequence contract.
	_visibility_tween.tween_method(_set_blot_progress, cur_p, 1.0, BLOT_APPEAR_TIME * (1.0 - cur_p)) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_visibility_tween.tween_property(_content_vbox, "modulate:a", 1.0, CONTENT_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _begin_dissolve() -> void:
	_awake = false
	_kill_visibility_tween()
	var cur_p: float = _get_blot_progress()
	_visibility_tween = create_tween()
	# Content out, then ink out.
	_visibility_tween.tween_property(_content_vbox, "modulate:a", 0.0, CONTENT_OUT_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_visibility_tween.tween_method(_set_blot_progress, cur_p, 0.0, BLOT_DISSOLVE_TIME * maxf(cur_p, 0.05)) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_visibility_tween.tween_callback(_finish_dissolve)


func _finish_dissolve() -> void:
	if _awake:
		return
	_display.visible = false
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _kill_visibility_tween() -> void:
	if _visibility_tween != null and _visibility_tween.is_valid():
		_visibility_tween.kill()
	_visibility_tween = null


func _get_blot_progress() -> float:
	var mat := _ink_blot.material as ShaderMaterial
	return float(mat.get_shader_parameter(&"progress")) if mat != null else 0.0


func _set_blot_progress(value: float) -> void:
	var mat := _ink_blot.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"progress", clampf(value, 0.0, 1.0))


func _update_hurt_tint(delta: float) -> void:
	var target_hurt: float = 0.0
	if _health != null:
		if _last_hp >= 0.0 and _health.current_health < _last_hp - 0.1:
			_impact_pulse = 1.0
			_impact_jolt = Vector2(randf_range(-7.0, 7.0), randf_range(-4.0, 5.0))
		_last_hp = _health.current_health
		var ratio: float = _health.current_health / maxf(_health.max_health, 1.0)
		if ratio <= 0.34 or not _health.get_condition_names().is_empty():
			target_hurt = 1.0
		elif ratio <= 0.67:
			target_hurt = 0.4
	_current_hurt_mix = lerpf(_current_hurt_mix, target_hurt, 1.0 - exp(-8.0 * delta))
	if _impact_pulse > 0.001:
		_impact_pulse = maxf(_impact_pulse - delta * 4.4, 0.0)
		_impact_jolt = _impact_jolt.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
	else:
		_impact_pulse = 0.0
		_impact_jolt = Vector2.ZERO
	var mat := _ink_blot.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"hurt_mix", _current_hurt_mix)
		mat.set_shader_parameter(&"impact_pulse", _impact_pulse)


func _update_perspective_placement(delta: float, in_hover: bool) -> void:
	var persp := _display.material as ShaderMaterial
	var vp_size: Vector2 = get_viewport_rect().size
	var disp_size: Vector2 = _display.size

	var target_ads_alpha: float = 0.72 if PlayerState.is_aiming else 1.0
	_current_ads_alpha = lerpf(_current_ads_alpha, target_ads_alpha, 1.0 - exp(-10.0 * delta))
	if persp != null:
		persp.set_shader_parameter(&"alpha", _current_ads_alpha)

	var cam: Camera3D = get_viewport().get_camera_3d()
	# The outside anchor falls behind the eye in a low cockpit. Keeping its
	# last screen position would cover the landing indicators after a V cut.
	var cockpit := in_hover and cam != null and cam.has_method(&"in_fitted_cockpit") \
			and bool(cam.call(&"in_fitted_cockpit"))
	if cockpit or GameSettings.hud_mode == GameSettings.HudMode.CORNER or _player == null:
		if cockpit:
			_card_pos_initialized = false
		_display.position = margin + _impact_jolt
		if persp != null:
			persp.set_shader_parameter(&"rot_y_deg", 0.0)
			persp.set_shader_parameter(&"rot_x_deg", 0.0)
		return

	if cam == null:
		_display.position = margin + _impact_jolt
		return

	var anchor_world: Vector3
	var place_on_left: bool = true
	if in_hover and is_instance_valid(PlayerState.current_hover):
		var hover_node: Node3D = PlayerState.current_hover
		# The expanded pilot controls occupy the right margin in chase view.
		place_on_left = InputSystems.key_hints_enabled and hover_node.has_method(&"get_pilot_hints")
		var lateral := -1.9 if place_on_left else 1.9
		anchor_world = hover_node.global_position + Vector3.UP * 1.1 + cam.global_basis.x * lateral
	else:
		var shoulder_right: bool = _is_camera_shoulder_right(cam)
		place_on_left = shoulder_right
		var side_sign: float = -1.0 if shoulder_right else 1.0
		var shoulder_h: float = 1.38
		if _player.has_method(&"get_shoulder_height"):
			shoulder_h = float(_player.call(&"get_shoulder_height"))
		anchor_world = _player.global_position + Vector3.UP * shoulder_h + cam.global_basis.x * (0.40 * side_sign)

	if cam.is_position_behind(anchor_world):
		return

	var anchor_px: Vector2 = cam.unproject_position(anchor_world)
	var center_x: float = vp_size.x * 0.5
	var desired: Vector2 = Vector2.ZERO
	if place_on_left:
		desired.x = minf(anchor_px.x - disp_size.x - SHOULDER_GAP_PX, center_x - disp_size.x - RETICLE_GUARD_PX)
		desired.x = maxf(desired.x, VIEWPORT_MARGIN_PX)
	else:
		desired.x = maxf(anchor_px.x + SHOULDER_GAP_PX, center_x + RETICLE_GUARD_PX)
		desired.x = minf(desired.x, vp_size.x - disp_size.x - VIEWPORT_MARGIN_PX)

	desired.y = clampf(anchor_px.y - disp_size.y * 0.42, 24.0, vp_size.y - disp_size.y - 76.0)

	if not _card_pos_initialized:
		_card_pos = desired
		_card_pos_initialized = true
	else:
		_card_pos = _card_pos.lerp(desired, 1.0 - exp(-ANCHOR_SMOOTH * delta))
	_display.position = _card_pos + _impact_jolt

	# 2.5D spatial tilt: inner edge leans toward the player's shoulder, mirrors cleanly on [Z].
	var target_rot_y: float = perspective_yaw_deg if place_on_left else -perspective_yaw_deg
	_current_rot_y = lerpf(_current_rot_y, target_rot_y, 1.0 - exp(-ROT_SMOOTH * delta))
	if persp != null:
		persp.set_shader_parameter(&"rot_y_deg", _current_rot_y)
		persp.set_shader_parameter(&"rot_x_deg", perspective_pitch_deg)


func _update_hover_telemetry() -> void:
	if PlayerState.mode != PlayerState.Mode.HOVER:
		return
	var hover := PlayerState.current_hover as HoverBase
	if hover == null:
		return
	var kmh: int = roundi(hover.indicated_speed() * 3.6)
	var alt: int = roundi(hover.global_position.y)
	var trim_y: int = roundi(hover.velocity.y)
	_hover_speed.text = "%d" % kmh
	var trim := "KM/H  %+d" % trim_y
	if hover.cruise_speed > 0.0:
		trim += "     HOLD %d" % roundi(hover.cruise_speed * 3.6)
	_hover_trim.text = trim
	var meta := "ALT %+dm" % alt
	if not hover.equipment_readout.is_empty():
		meta += "   " + hover.equipment_readout
	_hover_meta.text = meta


func _draw_hold_lock() -> void:
	var text := _hover_trim.text
	var marker := text.find("HOLD")
	if marker < 0:
		return
	var size := _hover_trim.get_theme_font_size(&"font_size")
	var font := _hover_trim.get_theme_font(&"font")
	var offset := font.get_string_size(text.left(marker), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var centre := Vector2(offset - 10.0, _hover_trim.size.y * 0.5)
	_hover_trim.draw_arc(centre - Vector2(0, 1), 3.0, PI, TAU, 12, BRASS, 1.5, true)
	_hover_trim.draw_rect(Rect2(centre - Vector2(4, 1), Vector2(8, 6)), BRASS)


func _is_camera_shoulder_right(cam: Camera3D) -> bool:
	if cam.has_method(&"get_on_foot_component"):
		var on_foot := cam.call(&"get_on_foot_component") as OnFootCameraComponent
		if on_foot != null:
			return on_foot.is_shoulder_right()
	return true


func _on_player_mode_changed(_old_mode: PlayerState.Mode, _new_mode: PlayerState.Mode) -> void:
	_card_pos_initialized = false


func _on_stance_changed(_old_stance: PlayerState.Stance, _new_stance: PlayerState.Stance) -> void:
	pass


func _on_status_pressed() -> void:
	_status_ping_timer = 5.0


func _on_settings_changed() -> void:
	pass


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.set_ratio(current / maximum)


func _on_condition_changed(_conditions: int) -> void:
	_health_bar.set_labels(_health.get_condition_names())


func _on_drawn_changed(item_id: StringName) -> void:
	var capacity: int = _weapon.get_capacity(item_id)
	if capacity <= 0:
		_has_firearm_drawn = false
		_weapon_flash.visible = false
		_weapon_flash_timer = 0.0
		_ammo.clear()
		return
	_has_firearm_drawn = true
	var catalog: ItemCatalog = ItemCatalog.shared()
	var item_res: ItemResource = catalog.find(item_id) if catalog != null else null
	if item_res != null and not item_res.display_name.is_empty():
		_weapon_flash.text = item_res.display_name.to_upper()
	else:
		_weapon_flash.text = String(item_id).to_upper()
	_weapon_flash.visible = true
	_weapon_flash.modulate.a = 1.0
	_weapon_flash_timer = WEAPON_FLASH_TIME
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

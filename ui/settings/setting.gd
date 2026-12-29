# =============================================================================
# setting.gd — Settings controller (4 strictly separated tabs + Inspector).
#
# Preserves back_requested signal, fade_in()/fade_out(), and DragHandleController
# (now wired with ThreeDotsMorph AND direct click/keyboard support).
# Tabs: AUDIO | HUD & CAMERA | FORWARD+ VIDEO | CONTROLS.
# =============================================================================
extends Control

signal back_requested

enum Tab { AUDIO, HUD_CAMERA, VIDEO, CONTROLS }

@export var fade_time: float = 0.28

@onready var _frame: PanelContainer = $Frame
@onready var _title: Label = $Frame/Shell/Header/Title
@onready var _tab_audio: Button = $Frame/Shell/Header/Tabs/TabAudio
@onready var _tab_hud: Button = $Frame/Shell/Header/Tabs/TabHud
@onready var _tab_video: Button = $Frame/Shell/Header/Tabs/TabVideo
@onready var _tab_controls: Button = $Frame/Shell/Header/Tabs/TabControls
@onready var _volume_rows: VBoxContainer = $Frame/Shell/Body/LeftScroll/LeftStack/VolumeRows
@onready var _dynamic_rows: VBoxContainer = $Frame/Shell/Body/LeftScroll/LeftStack/DynamicRows
@onready var _inspector: PanelContainer = $Frame/Shell/Body/Inspector
@onready var _insp_kicker: Label = $Frame/Shell/Body/Inspector/InspVBox/InspKicker
@onready var _insp_title: Label = $Frame/Shell/Body/Inspector/InspVBox/InspTitle
@onready var _insp_desc: Label = $Frame/Shell/Body/Inspector/InspVBox/InspDesc
@onready var _insp_cost: Label = $Frame/Shell/Body/Inspector/InspVBox/InspCost
@onready var _toss_hint: Label = $Frame/Shell/Footer/TossHint
@onready var _btn_defaults: Button = $Frame/Shell/Footer/BtnDefaults
@onready var back_button: DragTargetButton = $btn_back
@onready var apply_button: DragTargetButton = $btn_apply
@onready var drag_handle: Button = $btn_drag_handle

var _drag := DragHandleController.new()
var _active_tab: Tab = Tab.HUD_CAMERA


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	GameSettings.ensure_loaded()
	_apply_theme()

	add_child(_drag)
	_drag.process_mode = Node.PROCESS_MODE_ALWAYS
	var morph: MorphIcon = MorphIcon.find_in(drag_handle)
	_drag.setup(drag_handle, [back_button, apply_button], morph, true)
	_drag.target_interacted.connect(_on_target_interacted)

	_tab_audio.pressed.connect(func() -> void: _switch_tab(Tab.AUDIO))
	_tab_hud.pressed.connect(func() -> void: _switch_tab(Tab.HUD_CAMERA))
	_tab_video.pressed.connect(func() -> void: _switch_tab(Tab.VIDEO))
	_tab_controls.pressed.connect(func() -> void: _switch_tab(Tab.CONTROLS))
	_btn_defaults.pressed.connect(_on_defaults_pressed)

	_switch_tab(Tab.HUD_CAMERA)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_trigger_back()


func _apply_theme() -> void:
	_frame.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_PANEL, UiTheme.TEXT_PRIMARY, 2, 26, 22))
	_inspector.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_ROW, UiTheme.INK_EDGE, 1, 18, 18))
	UiTheme.apply_label_style(_title, UiTheme.font_display(), 36, UiTheme.TEXT_PRIMARY)
	UiTheme.apply_label_style(_insp_kicker, UiTheme.font_mono(), 12, UiTheme.AMBER)
	UiTheme.apply_label_style(_insp_title, UiTheme.font_display(), 26, UiTheme.TEXT_PRIMARY)
	UiTheme.apply_label_style(_insp_desc, UiTheme.font_body(), 17, UiTheme.TEXT_PRIMARY)
	UiTheme.apply_label_style(_insp_cost, UiTheme.font_mono(), 13, UiTheme.CYAN)
	UiTheme.apply_label_style(_toss_hint, UiTheme.font_mono(), 13, UiTheme.TEXT_MUTED)
	UiTheme.style_button(_btn_defaults, UiTheme.AMBER, UiTheme.font_mono(), 13)
	UiTheme.style_button(back_button, UiTheme.TEXT_PRIMARY, UiTheme.font_display(), 20)
	UiTheme.style_button(apply_button, UiTheme.AMBER, UiTheme.font_display(), 20)


func _on_target_interacted(target: DragTargetButton) -> void:
	match target.name:
		"btn_back":
			_trigger_back()
		"btn_apply":
			GameSettings.save()
			GameSettings.notify_changed()
			_set_inspector("CHANGES SAVED", "Configuration applied live to HUD, camera, lighting, and input.", "STATUS: WRITTEN TO DISK")
			_drag.reset_handle(false)
		_:
			push_warning("settings_controller: unhandled target %s" % target.name)


func _trigger_back() -> void:
	_drag.set_locked(true)
	back_requested.emit()


func _on_defaults_pressed() -> void:
	SoundSystems.play(&"menu_tick")
	GameSettings.reset_defaults()
	_rebuild_tab()
	_set_inspector("DEFAULTS RESTORED", "Restored Shoulder CoD anchor, 75 deg FOV, and Tuned Forward+ lighting.", "STATUS: RESET")


func _switch_tab(tab: Tab) -> void:
	_active_tab = tab
	SoundSystems.play(&"menu_tick")
	_style_tab_buttons()
	_rebuild_tab()


func _style_tab_buttons() -> void:
	var pairs: Array[Array] = [
		[_tab_audio, Tab.AUDIO],
		[_tab_hud, Tab.HUD_CAMERA],
		[_tab_video, Tab.VIDEO],
		[_tab_controls, Tab.CONTROLS],
	]
	for pair: Array in pairs:
		var btn: Button = pair[0] as Button
		var t: Tab = pair[1] as Tab
		var active: bool = t == _active_tab
		var accent: Color = UiTheme.AMBER if active else UiTheme.TEXT_MUTED
		var bg: Color = UiTheme.AMBER_DIM if active else UiTheme.INK_ROW
		UiTheme.style_button(btn, accent, UiTheme.font_mono(), 13, bg)
		if active:
			btn.add_theme_color_override(&"font_color", UiTheme.AMBER)


func _rebuild_tab() -> void:
	for child: Node in _dynamic_rows.get_children():
		child.queue_free()

	_volume_rows.visible = (_active_tab == Tab.AUDIO)
	_dynamic_rows.visible = (_active_tab != Tab.AUDIO)

	match _active_tab:
		Tab.AUDIO:
			_set_inspector(
				"SOUND & SUBTITLES",
				"Adjusts SoundSystems buses (Master, City ambient, Close By actors) and floating voice subtitles.",
				"CPU COST: NEGLIGIBLE"
			)
		Tab.HUD_CAMERA:
			_set_inspector(
				"SHOULDER ANCHOR",
				"Unprojects outer non-aiming shoulder to 2D HUD. Mirrors automatically on [Z], zero reticle overlap.",
				"GPU COST: 0.04 MS"
			)
			_add_choice_row(
				"HUD ANCHOR MODE",
				"Where vitals & active magazine attach",
				["SHOULDER (COD)", "CORNER", "OFF"],
				GameSettings.hud_mode,
				func(idx: int) -> void:
					GameSettings.hud_mode = idx
					GameSettings.notify_changed(),
				"Unprojects outer non-aiming shoulder to 2D HUD. Mirrors automatically on [Z], zero reticle overlap.",
				"GPU COST: 0.04 MS"
			)
			_add_choice_row(
				"CALM AUTO-FADE",
				"Dim HUD spine at full HP & calm stance",
				["ON", "ALWAYS SHOW"],
				0 if GameSettings.hud_calm_autofade else 1,
				func(idx: int) -> void:
					GameSettings.hud_calm_autofade = (idx == 0)
					GameSettings.notify_changed(),
				"Fades HUD to 16% ghost while walking calmly; snaps to 100% on sprint, draw, injury, or [X].",
				"VISIBILITY: HIGH"
			)
			_add_choice_row(
				"COMIC ONOMATOPOEIA",
				"Floating ink plates (THUD, EYES, CALL)",
				["ALL", "COMBAT ONLY", "OFF"],
				GameSettings.comic_mode,
				func(idx: int) -> void:
					GameSettings.comic_mode = idx
					GameSettings.notify_changed(),
				"Filters ComicEffectSystem visual plates without muting world sound effects.",
				"POOL: 12 STATIC LABELS"
			)
			_add_choice_row(
				"KEY HINTS MODE [H]",
				"Bottom control strip density",
				["RIBBON", "CATALOG", "OFF"],
				GameSettings.key_hints_mode,
				func(idx: int) -> void:
					GameSettings.key_hints_mode = idx
					GameSettings.notify_changed(),
				"RIBBON keeps a single bottom bar until [H] expands the full KeyHintsPanel.",
				"CLEARANCE: +24% SCREEN"
			)
			_add_choice_row(
				"DEFAULT FRAMING [V]",
				"TPS distance & shoulder framing",
				["TPS", "TPS WIDE"],
				GameSettings.default_view_mode,
				func(idx: int) -> void:
					GameSettings.default_view_mode = idx
					GameSettings.notify_changed(),
				"TPS centres behind the shoulder (2.2 m); TPS WIDE pulls closer (1.3 m) to one side.",
				"CAMERA: SAME OCCLUSION"
			)
			_add_slider_row(
				"BASE CAMERA FOV",
				"On-foot field of view (widens in hover flight)",
				60.0, 95.0, 1.0, GameSettings.base_fov,
				func(v: float) -> String: return "%d°" % roundi(v),
				func(v: float) -> void:
					GameSettings.base_fov = v
					GameSettings.notify_changed(),
				"Controls OnFootCameraComponent base perspective FOV across 10 km strata views.",
				"GPU COST: ~0.2 MS AT 90°+"
			)
		Tab.VIDEO:
			_add_choice_row(
				"DIRECTIONAL SHADOWS",
				"Sun / opposing Moon single-caster shadows",
				["ENABLED", "OFF"],
				0 if GameSettings.shadows_enabled else 1,
				func(idx: int) -> void:
					GameSettings.shadows_enabled = (idx == 0)
					GameSettings.notify_changed(),
				"Toggles Forward+ directional shadow maps while preserving skylight and city glow.",
				"GPU SAVINGS: ~1.8-3.0 MS"
			)
			_add_choice_row(
				"STRATA FOG DENSITY",
				"Exponential mist between Doggerland / Manifold / Glare",
				["LOW", "TUNED", "HIGH"],
				GameSettings.fog_quality,
				func(idx: int) -> void:
					GameSettings.fog_quality = idx
					GameSettings.notify_changed(),
				"Scales inter-stratum atmospheric haze density cleanly without breaking LUT grading.",
				"GPU COST: 0.1 MS"
			)
			_add_choice_row(
				"FILM GRAIN VIGNETTE",
				"Edge print texture on 3D camera",
				["ON", "OFF"],
				0 if GameSettings.film_grain_enabled else 1,
				func(idx: int) -> void:
					GameSettings.film_grain_enabled = (idx == 0)
					GameSettings.notify_changed(),
				"Drives GrainEffect shader under HUD layer so typography remains razor-sharp.",
				"GPU COST: 0.15 MS"
			)
			_add_slider_row(
				"GRAIN INTENSITY",
				"Subtle print noise amount along frame corners",
				0.0, 0.35, 0.02, GameSettings.film_grain_strength,
				func(v: float) -> String: return "%d%%" % roundi(v * 100.0),
				func(v: float) -> void:
					GameSettings.film_grain_strength = v
					GameSettings.notify_changed(),
				"Balances crime-comic print grit against crisp dark-alley legibility.",
				"CENTER HOLE: CLEAR"
			)
			_add_choice_row(
				"SCREEN-SPACE AA",
				"Edge smoothing on thin catwalks & railings",
				["FXAA", "OFF"],
				0 if GameSettings.ssaa_enabled else 1,
				func(idx: int) -> void:
					GameSettings.ssaa_enabled = (idx == 0)
					GameSettings.notify_changed(),
				"Controls Viewport screen-space antialiasing on Forward+ frames.",
				"GPU COST: ~0.35 MS"
			)
		Tab.CONTROLS:
			_add_slider_row(
				"MOUSE SENSITIVITY",
				"Multiplier applied to on-foot & hover camera look",
				0.3, 2.5, 0.05, GameSettings.mouse_sensitivity,
				func(v: float) -> String: return "%.2fx" % v,
				func(v: float) -> void:
					GameSettings.mouse_sensitivity = v
					GameSettings.notify_changed(),
				"Scales InputSystems mouse delta cleanly without modifying camera pitch ratios.",
				"INPUT: RAW DELTA"
			)
			_add_choice_row(
				"INVERT LOOK Y",
				"Vertical camera pitch direction",
				["NORMAL", "INVERTED"],
				1 if GameSettings.invert_y else 0,
				func(idx: int) -> void:
					GameSettings.invert_y = (idx == 1)
					GameSettings.notify_changed(),
				"Inverts vertical look axis in OnFootCameraComponent.",
				"INPUT: AXIS FLIP"
			)
			_add_info_row("MOVEMENT / SPRINT / JUMP", "W A S D  ·  SHIFT  ·  SPACE")
			_add_info_row("INTERACT / DRAW / STANCE", "F  ·  TAB  ·  T  ·  R RELOAD")
			_add_info_row("CAMERA / STATUS / HINTS", "Z SHOULDER  ·  V FRAMING  ·  X STATUS  ·  H KEYS")


func _add_choice_row(
		title: String,
		subtitle: String,
		options: Array[String],
		selected_idx: int,
		on_select: Callable,
		desc: String,
		cost: String
) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_ROW, UiTheme.INK_EDGE_SOFT, 1, 12, 9))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 12)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl_t := Label.new()
	lbl_t.text = title
	UiTheme.apply_label_style(lbl_t, UiTheme.font_body_bold(), 14, UiTheme.TEXT_PRIMARY)
	var lbl_s := Label.new()
	lbl_s.text = subtitle
	UiTheme.apply_label_style(lbl_s, UiTheme.font_mono(), 10, UiTheme.TEXT_MUTED)
	left.add_child(lbl_t)
	left.add_child(lbl_s)
	hbox.add_child(left)

	var pill_box := HBoxContainer.new()
	pill_box.add_theme_constant_override(&"separation", 6)
	var buttons: Array[Button] = []
	for i: int in options.size():
		var b := Button.new()
		b.text = options[i]
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var idx: int = i
		b.pressed.connect(func() -> void:
			SoundSystems.play(&"menu_tick")
			on_select.call(idx)
			_highlight_pills(buttons, idx)
			_set_inspector(title, desc, cost)
		)
		pill_box.add_child(b)
		buttons.append(b)
	_highlight_pills(buttons, selected_idx)
	hbox.add_child(pill_box)
	panel.add_child(hbox)
	panel.mouse_entered.connect(func() -> void: _set_inspector(title, desc, cost))
	_dynamic_rows.add_child(panel)


func _highlight_pills(buttons: Array[Button], active_idx: int) -> void:
	for i: int in buttons.size():
		var b: Button = buttons[i]
		var on: bool = (i == active_idx)
		UiTheme.style_button(
			b,
			UiTheme.AMBER if on else UiTheme.TEXT_MUTED,
			UiTheme.font_mono(),
			10,
			UiTheme.AMBER_DIM if on else UiTheme.INK_PANEL
		)
		if on:
			b.add_theme_color_override(&"font_color", UiTheme.AMBER)


func _add_slider_row(
		title: String,
		subtitle: String,
		min_v: float,
		max_v: float,
		step_v: float,
		current_v: float,
		fmt: Callable,
		on_change: Callable,
		desc: String,
		cost: String
) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_ROW, UiTheme.INK_EDGE_SOFT, 1, 12, 9))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 12)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl_t := Label.new()
	lbl_t.text = title
	UiTheme.apply_label_style(lbl_t, UiTheme.font_body_bold(), 14, UiTheme.TEXT_PRIMARY)
	var lbl_s := Label.new()
	lbl_s.text = subtitle
	UiTheme.apply_label_style(lbl_s, UiTheme.font_mono(), 10, UiTheme.TEXT_MUTED)
	left.add_child(lbl_t)
	left.add_child(lbl_s)
	hbox.add_child(left)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = current_v
	slider.custom_minimum_size = Vector2(160.0, 24.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.text = String(fmt.call(current_v))
	UiTheme.apply_label_style(val_lbl, UiTheme.font_mono(), 12, UiTheme.AMBER)

	slider.value_changed.connect(func(v: float) -> void:
		SoundSystems.play(&"menu_tick")
		val_lbl.text = String(fmt.call(v))
		on_change.call(v)
		_set_inspector(title, desc, cost)
	)
	hbox.add_child(slider)
	hbox.add_child(val_lbl)
	panel.add_child(hbox)
	panel.mouse_entered.connect(func() -> void: _set_inspector(title, desc, cost))
	_dynamic_rows.add_child(panel)


func _add_info_row(title: String, keys: String) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_ROW, UiTheme.INK_EDGE_SOFT, 1, 12, 8))
	var hbox := HBoxContainer.new()
	var lbl_t := Label.new()
	lbl_t.text = title
	lbl_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label_style(lbl_t, UiTheme.font_mono(), 11, UiTheme.TEXT_MUTED)
	var lbl_k := Label.new()
	lbl_k.text = keys
	UiTheme.apply_label_style(lbl_k, UiTheme.font_mono(), 11, UiTheme.AMBER)
	hbox.add_child(lbl_t)
	hbox.add_child(lbl_k)
	panel.add_child(hbox)
	_dynamic_rows.add_child(panel)


func _set_inspector(title: String, desc: String, cost: String) -> void:
	_insp_title.text = title.to_upper()
	_insp_desc.text = desc
	_insp_cost.text = cost


func fade_in() -> void:
	_drag.refresh_home()
	_drag.reset_handle(true)
	_drag.set_locked(false)
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "modulate:a", 1.0, fade_time)
	await tw.finished


func fade_out() -> void:
	var tw := create_tween()
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "modulate:a", 0.0, fade_time)
	await tw.finished
	visible = false

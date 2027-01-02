# =============================================================================
# setting.gd — Torn India-ink Settings controller.
#
# Preserves back_requested signal, fade_in()/fade_out(), and dual-input Toss
# (ThreeDotsMorph flick + direct click flying puck + [Esc] back).
#
# Visual language matches PlayerHUD & Pause (docs/visual_language.md):
# - Zero dark curtain, zero rectangular cards, zero cyan.
# - Live 3D street remains visible on the left so FOV, fog, shadows, and film
#   grain preview immediately in place.
# - All changes apply live and save automatically to disk.
# =============================================================================
extends Control

signal back_requested

enum Tab { SOUND, VIEW, VIDEO, CONTROLS }

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.94)
const COL_PAPER_MUTED := Color(0.78, 0.73, 0.63, 0.56)
const COL_HINT := Color(0.86, 0.81, 0.71, 0.82)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)
const COL_BRICK := Color(0.82, 0.22, 0.16, 0.94)
const COL_BRICK_BRIGHT := Color(0.94, 0.36, 0.26, 1.0)

@export var ink_in_time: float = 0.28
@export var text_in_time: float = 0.18
@export var text_out_time: float = 0.12
@export var ink_out_time: float = 0.20

@onready var _ink_top: ColorRect = $Sheet/InkBlotTop
@onready var _ink_bottom: ColorRect = $Sheet/InkBlotBottom
@onready var _content: VBoxContainer = $Sheet/Content
@onready var _tab_sound: Button = $Sheet/Content/Tabs/TabSound
@onready var _tab_view: Button = $Sheet/Content/Tabs/TabView
@onready var _tab_video: Button = $Sheet/Content/Tabs/TabVideo
@onready var _tab_controls: Button = $Sheet/Content/Tabs/TabControls
@onready var _volume_rows: VolumeRows = $Sheet/Content/Body/VolumeRows
@onready var _dynamic_rows: VBoxContainer = $Sheet/Content/Body/DynamicRows
@onready var _hint_label: Label = $Sheet/Content/HintLabel
@onready var back_button: DragTargetButton = $btn_back
@onready var reset_button: DragTargetButton = $btn_reset
@onready var drag_handle: Button = $btn_drag_handle

var _drag := DragHandleController.new()
var _active_tab: Tab = Tab.VIEW
var _ink_mats: Array[ShaderMaterial] = []
var _fade_tween: Tween
var _rebinding_action: StringName = &""
var _rebind_buttons: Dictionary = {}
var _preset_buttons: Array[Button] = []


func _ready() -> void:
	visible = false
	modulate.a = 1.0
	GameSettings.ensure_loaded()
	_collect_ink_materials()
	_apply_theme()

	add_child(_drag)
	_drag.process_mode = Node.PROCESS_MODE_ALWAYS
	var morph: MorphIcon = MorphIcon.find_in(drag_handle)
	_drag.setup(drag_handle, [back_button, reset_button], morph, true)
	_drag.target_interacted.connect(_on_target_interacted)

	for tab_btn: Button in [_tab_sound, _tab_view, _tab_video, _tab_controls]:
		tab_btn.mouse_entered.connect(func() -> void: SoundSystems.play(&"menu_tick"))
	_tab_sound.pressed.connect(func() -> void: _switch_tab(Tab.SOUND))
	_tab_view.pressed.connect(func() -> void: _switch_tab(Tab.VIEW))
	_tab_video.pressed.connect(func() -> void: _switch_tab(Tab.VIDEO))
	_tab_controls.pressed.connect(func() -> void: _switch_tab(Tab.CONTROLS))
	_volume_rows.hint_requested.connect(_set_hint)

	_set_ink_progress(0.0)
	_set_content_alpha(0.0)
	_switch_tab(Tab.VIEW, false)


func _exit_tree() -> void:
	_cancel_rebind(false)


func _input(event: InputEvent) -> void:
	if not visible or _rebinding_action == &"":
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_ESCAPE or ke.physical_keycode == KEY_ESCAPE:
			_cancel_rebind(true)
			return
		_apply_rebind(_rebinding_action, ke)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		get_viewport().set_input_as_handled()
		_apply_rebind(_rebinding_action, mb)
		return


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _rebinding_action != &"":
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_trigger_back()
		return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		match jb.button_index:
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				_trigger_back()
			JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				_switch_tab((posmod(int(_active_tab) - 1, 4)) as Tab)
			JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				_switch_tab((posmod(int(_active_tab) + 1, 4)) as Tab)


func _collect_ink_materials() -> void:
	_ink_mats.clear()
	for rect: ColorRect in [
		_ink_top,
		_ink_bottom,
		back_button.get_node_or_null("InkBlot") as ColorRect,
		reset_button.get_node_or_null("InkBlot") as ColorRect,
		drag_handle.get_node_or_null("InkBlot") as ColorRect,
	]:
		if rect != null and rect.material is ShaderMaterial:
			_ink_mats.append(rect.material as ShaderMaterial)


func _apply_theme() -> void:
	var display_font: Font = UiTheme.font_display()
	var mono_font: Font = UiTheme.font_mono()
	for tab_btn: Button in [_tab_sound, _tab_view, _tab_video, _tab_controls]:
		if display_font != null:
			tab_btn.add_theme_font_override(&"font", display_font)
		tab_btn.add_theme_font_size_override(&"font_size", 26)
	UiTheme.apply_label_style(_hint_label, mono_font, 13, COL_HINT)

	_style_toss_target(back_button, COL_PAPER, COL_BRASS, COL_BRASS_BRIGHT)
	_style_toss_target(reset_button, Color(0.92, 0.72, 0.66, 0.92), COL_BRICK, COL_BRICK_BRIGHT)


func _style_toss_target(btn: DragTargetButton, idle_c: Color, near_c: Color, active_c: Color) -> void:
	var display_font: Font = UiTheme.font_display()
	if display_font != null:
		btn.add_theme_font_override(&"font", display_font)
	btn.add_theme_font_size_override(&"font_size", 24)
	btn.idle_color = idle_c
	btn.awaiting_color = Color(idle_c.r, idle_c.g, idle_c.b, 0.56)
	btn.nearest_color = near_c
	btn.active_color = active_c
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		btn.add_theme_color_override(state, Color.WHITE)
	btn.self_modulate = idle_c


func _on_target_interacted(target: DragTargetButton) -> void:
	_cancel_rebind(false)
	match target.name:
		"btn_back":
			_trigger_back()
		"btn_reset":
			SoundSystems.play(&"menu_tick")
			GameSettings.reset_defaults()
			SoundSystems.reset_defaults()
			_volume_rows.refresh_from_settings()
			_rebuild_tab()
			_set_hint("Defaults & bindings restored — saved automatically.")
			_drag.reset_handle(false)
		_:
			push_warning("settings_controller: unhandled target %s" % target.name)


func _trigger_back() -> void:
	_cancel_rebind(false)
	GameSettings.save()
	SoundSystems.save_settings_now()
	_drag.set_locked(true)
	back_requested.emit()


func _switch_tab(tab: Tab, play_sound: bool = true) -> void:
	_cancel_rebind(false)
	_active_tab = tab
	if play_sound:
		SoundSystems.play(&"menu_tick")
	_style_tab_buttons()
	_rebuild_tab()


func _style_tab_buttons() -> void:
	var pairs: Array[Array] = [
		[_tab_sound, Tab.SOUND],
		[_tab_view, Tab.VIEW],
		[_tab_video, Tab.VIDEO],
		[_tab_controls, Tab.CONTROLS],
	]
	for pair: Array in pairs:
		var btn: Button = pair[0] as Button
		var active: bool = (pair[1] as Tab) == _active_tab
		btn.flat = false
		btn.add_theme_color_override(&"font_color", COL_BRASS_BRIGHT if active else COL_PAPER_MUTED)
		btn.add_theme_color_override(&"font_hover_color", COL_BRASS_BRIGHT if active else COL_PAPER)
		btn.add_theme_color_override(&"font_pressed_color", COL_BRASS_BRIGHT)

		var sb_normal := StyleBoxFlat.new()
		sb_normal.bg_color = Color(0.86, 0.72, 0.42, 0.14) if active else Color(0.0, 0.0, 0.0, 0.0)
		sb_normal.border_width_bottom = 2 if active else 0
		sb_normal.border_color = COL_BRASS_BRIGHT if active else Color(0.0, 0.0, 0.0, 0.0)
		sb_normal.content_margin_left = 10.0
		sb_normal.content_margin_right = 10.0
		sb_normal.content_margin_top = 4.0
		sb_normal.content_margin_bottom = 6.0

		var sb_hover := StyleBoxFlat.new()
		sb_hover.bg_color = Color(0.86, 0.72, 0.42, 0.22) if active else Color(0.86, 0.72, 0.42, 0.10)
		sb_hover.border_width_bottom = 2
		sb_hover.border_color = COL_BRASS_BRIGHT if active else COL_BRASS
		sb_hover.content_margin_left = 10.0
		sb_hover.content_margin_right = 10.0
		sb_hover.content_margin_top = 4.0
		sb_hover.content_margin_bottom = 6.0

		btn.add_theme_stylebox_override(&"normal", sb_normal)
		btn.add_theme_stylebox_override(&"hover", sb_hover)
		btn.add_theme_stylebox_override(&"pressed", sb_hover)
		btn.add_theme_stylebox_override(&"focus", sb_normal)


func _rebuild_tab() -> void:
	for child: Node in _dynamic_rows.get_children():
		child.queue_free()

	_volume_rows.visible = (_active_tab == Tab.SOUND)
	_dynamic_rows.visible = (_active_tab != Tab.SOUND)

	match _active_tab:
		Tab.SOUND:
			_set_hint("Adjust city and close-by mix levels — saved immediately.")
		Tab.VIEW:
			_set_hint("Outer shoulder ink blot — mirrors automatically on [Z].")
			_add_choice_row(
				"HUD ANCHOR",
				["SHOULDER", "CORNER", "OFF"],
				GameSettings.hud_mode,
				func(idx: int) -> void:
					GameSettings.hud_mode = idx
					_commit_setting(),
				"Attaches the ink-blot HUD beside your outer shoulder, corner, or hides it."
			)
			_add_choice_row(
				"CALM FADE",
				["DISSOLVE", "ALWAYS ON"],
				0 if GameSettings.hud_calm_autofade else 1,
				func(idx: int) -> void:
					GameSettings.hud_calm_autofade = (idx == 0)
					_commit_setting(),
				"Dissolves the HUD to 0% while walking calmly; blooms on sprint, draw, injury, or [X]."
			)
			_add_choice_row(
				"COMIC WORDS",
				["ALL", "COMBAT", "OFF"],
				GameSettings.comic_mode,
				func(idx: int) -> void:
					GameSettings.comic_mode = idx
					_commit_setting(),
				"Controls floating comic ink plates (THUD, EYES, CALL) without muting sound."
			)
			_add_choice_row(
				"FRAMING [V]",
				["TPS", "WIDE"],
				GameSettings.default_view_mode,
				func(idx: int) -> void:
					GameSettings.default_view_mode = idx
					_commit_setting(),
				"Default third-person framing behind the shoulder (2.2 m) or tighter wide offset (1.3 m)."
			)
			_add_slider_row(
				"BASE FOV",
				60.0, 95.0, 1.0, GameSettings.base_fov,
				func(v: float) -> String: return "%d°" % roundi(v),
				func(v: float) -> void:
					GameSettings.base_fov = v
					_commit_setting(),
				"On-foot camera field of view — updates live on the street behind."
			)
		Tab.VIDEO:
			_preset_buttons.clear()
			var active_preset: int = GameSettings.detect_video_preset()
			_set_hint("Live Forward+ rendering & display controls — preview immediately on the street.")
			_preset_buttons = _add_choice_row(
				"QUALITY PRESET",
				["LOW-END", "BALANCED", "HIGH"],
				active_preset if active_preset <= GameSettings.VideoPreset.HIGH else -1,
				func(idx: int) -> void:
					GameSettings.apply_video_preset(idx)
					_rebuild_tab(),
				"One-click GPU profile (keeps your display mode and VSync). LOW-END targets integrated laptop GPUs."
			)
			var video_sep := ColorRect.new()
			video_sep.custom_minimum_size = Vector2(0.0, 1.0)
			video_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			video_sep.color = Color(0.94, 0.89, 0.78, 0.14)
			_dynamic_rows.add_child(video_sep)

			var video_scroll := ScrollContainer.new()
			video_scroll.custom_minimum_size = Vector2(0.0, 140.0)
			video_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			video_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			video_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

			var vlist := VBoxContainer.new()
			vlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vlist.add_theme_constant_override(&"separation", 12)
			video_scroll.add_child(vlist)
			_dynamic_rows.add_child(video_scroll)

			_add_choice_row(
				"DISPLAY",
				["BORDERLESS", "FULLSCREEN", "WINDOWED"],
				GameSettings.window_mode,
				func(idx: int) -> void:
					GameSettings.window_mode = idx
					_commit_setting(),
				"Borderless fullscreen (default), exclusive fullscreen, or resizable desktop window.",
				vlist
			)
			_add_choice_row(
				"VSYNC",
				["ON", "ADAPTIVE", "OFF"],
				GameSettings.vsync_mode,
				func(idx: int) -> void:
					GameSettings.vsync_mode = idx
					_commit_setting(),
				"Vertical sync: ON prevents tearing, ADAPTIVE unlocks below refresh rate, OFF minimizes latency.",
				vlist
			)
			_add_choice_row(
				"FPS CAP",
				["UNLIMITED", "60", "45", "30"],
				GameSettings.fps_cap,
				func(idx: int) -> void:
					GameSettings.fps_cap = idx
					_commit_setting(),
				"Caps frame rate for steadier frame pacing and lower heat on thin laptops.",
				vlist
			)
			_add_choice_row(
				"RENDER SCALE",
				["AUTO", "100%", "75%", "50%"],
				GameSettings.render_scale,
				func(idx: int) -> void:
					GameSettings.render_scale = idx
					_commit_video_knob(),
				"How large the street is drawn; lettering stays sharp. AUTO draws less on integrated GPUs.",
				vlist
			)
			_add_choice_row(
				"SHADOWS",
				["FULL", "NEAR", "OFF"],
				GameSettings.shadow_quality,
				func(idx: int) -> void:
					GameSettings.shadow_quality = idx
					GameSettings.shadows_enabled = (idx != GameSettings.ShadowQuality.OFF)
					_commit_video_knob(),
				"Sun/Moon shadows: NEAR halves shadow distance for ~2× less shadow geometry; OFF saves ~2–3 ms.",
				vlist
			)
			_add_choice_row(
				"MESH DETAIL",
				["HIGH", "MEDIUM", "LOW"],
				GameSettings.mesh_detail,
				func(idx: int) -> void:
					GameSettings.mesh_detail = idx
					_commit_video_knob(),
				"Controls mesh LOD bias across towers, terrain pieces, and transit tubes. LOW cuts vertex load.",
				vlist
			)
			_add_choice_row(
				"BLOOM / GLOW",
				["ON", "OFF"],
				0 if GameSettings.glow_enabled else 1,
				func(idx: int) -> void:
					GameSettings.glow_enabled = (idx == 0)
					_commit_video_knob(),
				"HDR bloom on beacons and streetlamps — turning OFF skips the multi-pass glow pyramid.",
				vlist
			)
			_add_choice_row(
				"STRATA FOG",
				["LOW", "TUNED", "HIGH"],
				GameSettings.fog_quality,
				func(idx: int) -> void:
					GameSettings.fog_quality = idx
					_commit_video_knob(),
				"Exponential haze separating Doggerland, Manifold, and Glare layers.",
				vlist
			)
			_add_choice_row(
				"EDGE AA",
				["FXAA", "OFF"],
				0 if GameSettings.ssaa_enabled else 1,
				func(idx: int) -> void:
					GameSettings.ssaa_enabled = (idx == 0)
					_commit_video_knob(),
				"Screen-space edge smoothing for distant catwalks, wires, and tower silhouettes.",
				vlist
			)
			_add_choice_row(
				"FILM GRAIN",
				["ON", "OFF"],
				0 if GameSettings.film_grain_enabled else 1,
				func(idx: int) -> void:
					GameSettings.film_grain_enabled = (idx == 0)
					_commit_video_knob(),
				"Print-paper edge grain and pause vignette over the 3D viewport.",
				vlist
			)
			_add_slider_row(
				"GRAIN AMOUNT",
				0.0, 0.35, 0.02, GameSettings.film_grain_strength,
				func(v: float) -> String: return "%d%%" % roundi(v * 100.0),
				func(v: float) -> void:
					GameSettings.film_grain_strength = v
					_commit_setting(),
				"Strength of film print noise along frame corners while keeping the center crisp.",
				vlist
			)
		Tab.CONTROLS:
			_rebind_buttons.clear()
			_set_hint("Click any binding to rebind (Esc cancels). Gamepad switches glyphs automatically.")
			var ctrl_scroll := ScrollContainer.new()
			ctrl_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ctrl_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ctrl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

			var clist := VBoxContainer.new()
			clist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clist.add_theme_constant_override(&"separation", 10)
			ctrl_scroll.add_child(clist)
			_dynamic_rows.add_child(ctrl_scroll)

			_add_slider_row(
				"MOUSE LOOK",
				0.3, 2.5, 0.05, GameSettings.mouse_sensitivity,
				func(v: float) -> String: return "%.2fx" % v,
				func(v: float) -> void:
					GameSettings.mouse_sensitivity = v
					_commit_setting(),
				"Mouse look sensitivity multiplier for on-foot exploration and hover flight.",
				clist
			)
			_add_slider_row(
				"GAMEPAD LOOK",
				0.3, 2.5, 0.05, GameSettings.gamepad_sensitivity,
				func(v: float) -> String: return "%.2fx" % v,
				func(v: float) -> void:
					GameSettings.gamepad_sensitivity = v
					_commit_setting(),
				"Right thumbstick look speed multiplier.",
				clist
			)
			_add_slider_row(
				"STICK DEADZONE",
				0.05, 0.35, 0.01, GameSettings.gamepad_deadzone,
				func(v: float) -> String: return "%d%%" % roundi(v * 100.0),
				func(v: float) -> void:
					GameSettings.gamepad_deadzone = v
					_commit_setting(),
				"Inner deadzone for right-stick camera and QuickWheel selection.",
				clist
			)
			_add_choice_row(
				"INVERT Y",
				["NORMAL", "INVERTED"],
				1 if GameSettings.invert_y else 0,
				func(idx: int) -> void:
					GameSettings.invert_y = (idx == 1)
					_commit_setting(),
				"Flips vertical camera pitch direction for mouse and gamepad.",
				clist
			)
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(0.0, 1.0)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.color = Color(0.94, 0.89, 0.78, 0.14)
			clist.add_child(sep)
			for entry: Array in GameSettings.REBINDABLE_ACTIONS:
				var action: StringName = entry[0] as StringName
				var label_txt: String = String(entry[1])
				_add_rebind_row(clist, action, label_txt)


func _add_rebind_row(parent: VBoxContainer, action: StringName, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)

	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size.x = VolumeRows.LABEL_WIDTH
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.apply_label_style(lbl, UiTheme.font_mono(), 13, COL_PAPER_MUTED)
	row.add_child(lbl)

	var btn := VolumeRows.make_flat_choice(GameSettings.format_action_label(action, false))
	btn.custom_minimum_size = Vector2(148.0, 28.0)
	VolumeRows.style_flat_choice(btn, false)
	btn.pressed.connect(func() -> void: _begin_rebind(action))
	btn.mouse_entered.connect(func() -> void:
		if _rebinding_action == &"":
			_set_hint("Click to rebind %s — press any key or mouse button (Esc cancels)." % title))
	row.add_child(btn)
	_rebind_buttons[action] = btn

	var pad_txt: String = GameSettings.format_action_label(action, true)
	var pad_lbl := Label.new()
	pad_lbl.text = ("PAD: " + pad_txt) if pad_txt != "—" else ""
	pad_lbl.custom_minimum_size.x = 104.0
	UiTheme.apply_label_style(pad_lbl, UiTheme.font_mono(), 12, Color(0.86, 0.72, 0.42, 0.72))
	row.add_child(pad_lbl)

	parent.add_child(row)


func _begin_rebind(action: StringName) -> void:
	_cancel_rebind(false)
	_rebinding_action = action
	InputSystems.is_rebinding = true
	SoundSystems.play(&"menu_tick")
	var btn := _rebind_buttons.get(action) as Button
	if is_instance_valid(btn):
		btn.text = "[ PRESS KEY... ]"
		VolumeRows.style_flat_choice(btn, true)
	_set_hint("Listening for %s — press a key or mouse button (Esc cancels)." % String(action).to_upper())


func _apply_rebind(action: StringName, event: InputEvent) -> void:
	_rebinding_action = &""
	InputSystems.is_rebinding = false
	if GameSettings.rebind_action(action, event):
		SoundSystems.play(&"menu_tick")
		var label_s: String = GameSettings.format_action_label(action, false)
		var btn := _rebind_buttons.get(action) as Button
		if is_instance_valid(btn):
			btn.text = label_s
			VolumeRows.style_flat_choice(btn, false)
		_set_hint("Bound %s to [%s] — saved automatically." % [String(action).to_upper(), label_s])
	else:
		_cancel_rebind(true)


func _cancel_rebind(play_sound: bool) -> void:
	if _rebinding_action != &"":
		var prev: StringName = _rebinding_action
		_rebinding_action = &""
		var btn := _rebind_buttons.get(prev) as Button
		if is_instance_valid(btn):
			btn.text = GameSettings.format_action_label(prev, false)
			VolumeRows.style_flat_choice(btn, false)
		if play_sound:
			SoundSystems.play(&"menu_tick")
			_set_hint("Rebind cancelled.")
	InputSystems.is_rebinding = false


func _commit_setting() -> void:
	GameSettings.save()
	GameSettings.notify_changed()


func _commit_video_knob() -> void:
	_commit_setting()
	_refresh_preset_buttons()


func _refresh_preset_buttons() -> void:
	var active_preset: int = GameSettings.detect_video_preset()
	for j: int in _preset_buttons.size():
		if is_instance_valid(_preset_buttons[j]):
			VolumeRows.style_flat_choice(_preset_buttons[j], j == active_preset)


func _add_choice_row(
		title: String,
		options: Array[String],
		selected_idx: int,
		on_select: Callable,
		hint_text: String,
		parent_box: VBoxContainer = null
) -> Array[Button]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	var lbl := _make_row_label(title)
	row.add_child(lbl)

	var choices := HBoxContainer.new()
	choices.add_theme_constant_override(&"separation", 10)
	choices.custom_minimum_size.x = VolumeRows.SLIDER_WIDTH + VolumeRows.VALUE_WIDTH + 24.0

	var buttons: Array[Button] = []
	for i: int in options.size():
		var b := VolumeRows.make_flat_choice(options[i])
		var idx: int = i
		b.pressed.connect(func() -> void:
			SoundSystems.play(&"menu_tick")
			on_select.call(idx)
			for j: int in buttons.size():
				if is_instance_valid(buttons[j]):
					VolumeRows.style_flat_choice(buttons[j], j == idx)
			_set_hint(hint_text))
		b.mouse_entered.connect(func() -> void: _set_hint(hint_text))
		choices.add_child(b)
		buttons.append(b)
	for j: int in buttons.size():
		VolumeRows.style_flat_choice(buttons[j], j == selected_idx)

	row.mouse_entered.connect(func() -> void: _set_hint(hint_text))
	row.add_child(choices)
	(parent_box if parent_box != null else _dynamic_rows).add_child(row)
	return buttons


func _add_slider_row(
		title: String,
		min_v: float,
		max_v: float,
		step_v: float,
		current_v: float,
		fmt: Callable,
		on_change: Callable,
		hint_text: String,
		parent_box: VBoxContainer = null
) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	row.add_child(_make_row_label(title))

	var slider := VolumeRows.make_ink_slider(min_v, max_v, step_v, current_v)
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size.x = VolumeRows.VALUE_WIDTH
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	val_lbl.text = String(fmt.call(current_v))
	UiTheme.apply_label_style(val_lbl, UiTheme.font_body_bold(), 16, COL_BRASS)

	slider.value_changed.connect(func(v: float) -> void:
		SoundSystems.play(&"menu_tick")
		val_lbl.text = String(fmt.call(v))
		on_change.call(v)
		_set_hint(hint_text))
	slider.mouse_entered.connect(func() -> void: _set_hint(hint_text))
	row.mouse_entered.connect(func() -> void: _set_hint(hint_text))

	row.add_child(slider)
	row.add_child(val_lbl)
	(parent_box if parent_box != null else _dynamic_rows).add_child(row)


func _make_row_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.custom_minimum_size.x = VolumeRows.LABEL_WIDTH
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.apply_label_style(lbl, UiTheme.font_mono(), 15, COL_PAPER)
	return lbl


func _set_hint(text: String) -> void:
	_hint_label.text = text


func _set_ink_progress(p: float) -> void:
	var v: float = clampf(p, 0.0, 1.0)
	for mat: ShaderMaterial in _ink_mats:
		mat.set_shader_parameter(&"progress", v)


func _set_content_alpha(a: float) -> void:
	var v: float = clampf(a, 0.0, 1.0)
	_content.modulate.a = v
	back_button.self_modulate.a = back_button.idle_color.a * v
	reset_button.self_modulate.a = reset_button.idle_color.a * v
	var morph := drag_handle.get_node_or_null("Morph") as Control
	if morph != null:
		morph.modulate.a = v


func fade_in() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _volume_rows != null:
		_volume_rows.refresh_from_settings()
	visible = true
	modulate.a = 1.0
	_drag.refresh_home()
	_drag.reset_handle(true)
	_drag.set_locked(false)
	_set_ink_progress(0.0)
	_set_content_alpha(0.0)

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_tween.tween_method(_set_ink_progress, 0.0, 1.0, ink_in_time)
	_fade_tween.tween_method(_set_content_alpha, 0.0, 1.0, text_in_time)
	await _fade_tween.finished


func fade_out() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_method(_set_content_alpha, 1.0, 0.0, text_out_time)
	_fade_tween.tween_method(_set_ink_progress, 1.0, 0.0, ink_out_time)
	await _fade_tween.finished
	visible = false

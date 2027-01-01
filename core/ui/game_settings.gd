# =============================================================================
# game_settings.gd — GameSettings: static persistent UI/Camera/Video/Controls config.
#
# Stores non-audio player preferences and custom key bindings in
# user://ui_settings.cfg (mirroring SoundSystems' user://sound.cfg without
# adding a new autoload to the closed set). Also registers default gamepad
# bindings on InputMap once at startup and provides unified keyboard/gamepad
# glyph formatting for Settings, KeyHintsPanel, and HoldPrompt.
# =============================================================================
class_name GameSettings
extends RefCounted

const CONFIG_PATH := "user://ui_settings.cfg"

enum HudMode { SHOULDER, CORNER, OFF }
enum ComicMode { ALL, COMBAT_ONLY, OFF }
enum FogQuality { LOW, TUNED, HIGH }
## How large the 3D picture is drawn before it is stretched over the window. The HUD is always sharp.
enum RenderScale { AUTO, FULL, THREE_QUARTERS, HALF }
## Display window mode; BORDERLESS matches project.godot default (mode=3, borderless=true).
enum WindowMode { BORDERLESS, FULLSCREEN, WINDOWED }
enum VsyncMode { ON, ADAPTIVE, OFF }
enum FpsCap { UNLIMITED, CAP_60, CAP_45, CAP_30 }
enum ShadowQuality { FULL, NEAR, OFF }
## Controls Viewport.mesh_lod_threshold (1.0 / 2.0 / 4.0) across all Copies and world meshes.
enum MeshDetail { HIGH, MEDIUM, LOW }
enum VideoPreset { LOW_END, BALANCED, HIGH, CUSTOM }
## What AUTO draws on a GPU that shares its memory with the processor, lines.
const LINES_ON_INTEGRATED: float = 648.0

## Ordered list of player-rebindable actions surfaced in Settings -> CONTROLS.
## Each entry is [action_name: StringName, label: String].
const REBINDABLE_ACTIONS: Array[Array] = [
	[&"move_forward", "MOVE FORWARD"],
	[&"move_backward", "MOVE BACK"],
	[&"move_left", "STRAFE LEFT"],
	[&"move_right", "STRAFE RIGHT"],
	[&"sprint", "SPRINT"],
	[&"jump", "JUMP"],
	[&"interact", "INTERACT"],
	[&"mouse_left_button", "ATTACK / FIRE"],
	[&"mouse_right_button", "AIM"],
	[&"toggle_stance", "STANCE"],
	[&"draw_holster", "DRAW / WHEEL"],
	[&"weapon_reload", "RELOAD"],
	[&"inventory", "INVENTORY"],
	[&"map", "STRATA MAP"],
	[&"status", "STATUS"],
	[&"toggle_votive_light", "VOTIVE LAMP"],
	[&"look_behind", "LOOK BEHIND"],
	[&"toggle_view", "FRAMING"],
	[&"switch_shoulder", "SHOULDER"],
]

const _KEY_LABEL_SUFFIXES: Array[String] = [" - Physical", " (Physical)"]

const _MOUSE_BUTTON_LABELS: Dictionary = {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "Wheel Up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel Dn",
	MOUSE_BUTTON_WHEEL_LEFT: "Wheel L",
	MOUSE_BUTTON_WHEEL_RIGHT: "Wheel R",
	MOUSE_BUTTON_XBUTTON1: "MB4",
	MOUSE_BUTTON_XBUTTON2: "MB5",
}

const _JOY_BUTTON_LABELS: Dictionary = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "VIEW",
	JOY_BUTTON_START: "MENU",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-UP",
	JOY_BUTTON_DPAD_DOWN: "D-DN",
	JOY_BUTTON_DPAD_LEFT: "D-L",
	JOY_BUTTON_DPAD_RIGHT: "D-R",
}

static var _loaded: bool = false
static var _bindings_initialized: bool = false
static var _listeners: Array[Callable] = []

## Snapshot of project.godot keyboard/mouse bindings taken before any overrides.
static var _default_kb_bindings: Dictionary = {}
## User overrides persisted to [bindings] as "key:<phys>" or "mb:<idx>".
static var key_overrides: Dictionary = {}

static var _applied_window_mode: int = -1
static var _applied_vsync_mode: int = -1
static var _applied_fps_cap: int = -1

static var hud_mode: int = HudMode.SHOULDER
static var hud_calm_autofade: bool = true
static var comic_mode: int = ComicMode.ALL
static var default_view_mode: int = 0  # 0 = TPS, 1 = TPS_WIDE
static var base_fov: float = 75.0
static var mouse_sensitivity: float = 1.0
static var gamepad_sensitivity: float = 1.0
static var gamepad_deadzone: float = 0.16
static var invert_y: bool = false
static var shadows_enabled: bool = true
static var shadow_quality: int = ShadowQuality.FULL
static var fog_quality: int = FogQuality.TUNED
static var film_grain_enabled: bool = true
static var film_grain_strength: float = 0.14
static var ssaa_enabled: bool = true
static var glow_enabled: bool = true
static var mesh_detail: int = MeshDetail.HIGH
static var render_scale: int = RenderScale.AUTO
static var window_mode: int = WindowMode.BORDERLESS
static var vsync_mode: int = VsyncMode.ON
static var fps_cap: int = FpsCap.UNLIMITED


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_init_input_bindings_once()
	# Match engine defaults until a saved override or live Settings edit requests a change.
	_applied_window_mode = window_mode
	_applied_vsync_mode = vsync_mode
	_applied_fps_cap = fps_cap
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	hud_mode = clampi(int(cfg.get_value("hud", "mode", HudMode.SHOULDER)), 0, 2)
	hud_calm_autofade = bool(cfg.get_value("hud", "calm_autofade", true))
	comic_mode = clampi(int(cfg.get_value("hud", "comic_mode", ComicMode.ALL)), 0, 2)
	default_view_mode = clampi(int(cfg.get_value("camera", "default_view_mode", 0)), 0, 1)
	base_fov = clampf(float(cfg.get_value("camera", "base_fov", 75.0)), 60.0, 95.0)
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 1.0)), 0.3, 2.5)
	gamepad_sensitivity = clampf(float(cfg.get_value("controls", "gamepad_sensitivity", 1.0)), 0.3, 2.5)
	gamepad_deadzone = clampf(float(cfg.get_value("controls", "gamepad_deadzone", 0.16)), 0.05, 0.35)
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	shadows_enabled = bool(cfg.get_value("video", "shadows_enabled", true))
	if cfg.has_section_key("video", "shadow_quality"):
		shadow_quality = clampi(int(cfg.get_value("video", "shadow_quality", ShadowQuality.FULL)), 0, 2)
		shadows_enabled = (shadow_quality != ShadowQuality.OFF)
	else:
		shadow_quality = ShadowQuality.FULL if shadows_enabled else ShadowQuality.OFF
	fog_quality = clampi(int(cfg.get_value("video", "fog_quality", FogQuality.TUNED)), 0, 2)
	film_grain_enabled = bool(cfg.get_value("video", "film_grain_enabled", true))
	film_grain_strength = clampf(float(cfg.get_value("video", "film_grain_strength", 0.14)), 0.0, 0.35)
	ssaa_enabled = bool(cfg.get_value("video", "ssaa_enabled", true))
	glow_enabled = bool(cfg.get_value("video", "glow_enabled", true))
	mesh_detail = clampi(int(cfg.get_value("video", "mesh_detail", MeshDetail.HIGH)), 0, 2)
	render_scale = clampi(int(cfg.get_value("video", "render_scale", RenderScale.AUTO)), 0, 3)
	if cfg.has_section_key("video", "window_mode"):
		window_mode = clampi(int(cfg.get_value("video", "window_mode", WindowMode.BORDERLESS)), 0, 2)
		_applied_window_mode = -1
	if cfg.has_section_key("video", "vsync_mode"):
		vsync_mode = clampi(int(cfg.get_value("video", "vsync_mode", VsyncMode.ON)), 0, 2)
		_applied_vsync_mode = -1
	if cfg.has_section_key("video", "fps_cap"):
		fps_cap = clampi(int(cfg.get_value("video", "fps_cap", FpsCap.UNLIMITED)), 0, 3)
		_applied_fps_cap = -1

	key_overrides.clear()
	if cfg.has_section("bindings"):
		for action_key: String in cfg.get_section_keys("bindings"):
			var encoded: String = String(cfg.get_value("bindings", action_key, ""))
			var ev: InputEvent = _deserialize_binding(encoded)
			if ev != null and InputMap.has_action(StringName(action_key)):
				key_overrides[action_key] = encoded
				_replace_kb_binding(StringName(action_key), ev)

	apply_display_settings()


static func save() -> void:
	ensure_loaded()
	var cfg := ConfigFile.new()
	cfg.set_value("hud", "mode", hud_mode)
	cfg.set_value("hud", "calm_autofade", hud_calm_autofade)
	cfg.set_value("hud", "comic_mode", comic_mode)
	cfg.set_value("camera", "default_view_mode", default_view_mode)
	cfg.set_value("camera", "base_fov", base_fov)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "gamepad_sensitivity", gamepad_sensitivity)
	cfg.set_value("controls", "gamepad_deadzone", gamepad_deadzone)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("video", "shadows_enabled", shadows_enabled)
	cfg.set_value("video", "shadow_quality", shadow_quality)
	cfg.set_value("video", "fog_quality", fog_quality)
	cfg.set_value("video", "film_grain_enabled", film_grain_enabled)
	cfg.set_value("video", "film_grain_strength", film_grain_strength)
	cfg.set_value("video", "ssaa_enabled", ssaa_enabled)
	cfg.set_value("video", "glow_enabled", glow_enabled)
	cfg.set_value("video", "mesh_detail", mesh_detail)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "window_mode", window_mode)
	cfg.set_value("video", "vsync_mode", vsync_mode)
	cfg.set_value("video", "fps_cap", fps_cap)
	for action_key: String in key_overrides.keys():
		cfg.set_value("bindings", action_key, String(key_overrides[action_key]))
	cfg.save(CONFIG_PATH)


static func reset_defaults() -> void:
	_loaded = true
	_init_input_bindings_once()
	hud_mode = HudMode.SHOULDER
	hud_calm_autofade = true
	comic_mode = ComicMode.ALL
	default_view_mode = 0
	base_fov = 75.0
	mouse_sensitivity = 1.0
	gamepad_sensitivity = 1.0
	gamepad_deadzone = 0.16
	invert_y = false
	shadows_enabled = true
	shadow_quality = ShadowQuality.FULL
	fog_quality = FogQuality.TUNED
	film_grain_enabled = true
	film_grain_strength = 0.14
	ssaa_enabled = true
	glow_enabled = true
	mesh_detail = MeshDetail.HIGH
	render_scale = RenderScale.AUTO
	window_mode = WindowMode.BORDERLESS
	vsync_mode = VsyncMode.ON
	fps_cap = FpsCap.UNLIMITED
	_restore_default_kb_bindings()
	save()
	notify_changed()


static func reset_bindings() -> void:
	ensure_loaded()
	_restore_default_kb_bindings()
	save()
	notify_changed()


## Replaces the keyboard/mouse binding for an action while preserving gamepad
## events on that action, persists the override, and notifies live UI listeners.
static func rebind_action(action: StringName, new_event: InputEvent) -> bool:
	ensure_loaded()
	if not InputMap.has_action(action) or new_event == null:
		return false
	var encoded: String = _serialize_binding(new_event)
	if encoded.is_empty():
		return false
	var normalized: InputEvent = _deserialize_binding(encoded)
	if normalized == null:
		return false
	_replace_kb_binding(action, normalized)
	key_overrides[String(action)] = encoded
	save()
	notify_changed()
	return true


static func subscribe(cb: Callable) -> void:
	ensure_loaded()
	if not _listeners.has(cb):
		_listeners.append(cb)


static func unsubscribe(cb: Callable) -> void:
	_listeners.erase(cb)


static func notify_changed() -> void:
	apply_display_settings()
	var alive: Array[Callable] = []
	for cb: Callable in _listeners:
		if cb.is_valid():
			alive.append(cb)
			cb.call()
	_listeners = alive


## Applies DisplayServer window mode, VSync, and Engine.max_fps when changed.
## No-ops in headless mode so CI and CLI probes are never disturbed.
static func apply_display_settings(force: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if force or window_mode != _applied_window_mode:
		_applied_window_mode = window_mode
		match window_mode:
			WindowMode.BORDERLESS:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			WindowMode.FULLSCREEN:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			WindowMode.WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	if force or vsync_mode != _applied_vsync_mode:
		_applied_vsync_mode = vsync_mode
		match vsync_mode:
			VsyncMode.ON:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			VsyncMode.ADAPTIVE:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE)
			VsyncMode.OFF:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if force or fps_cap != _applied_fps_cap:
		_applied_fps_cap = fps_cap
		Engine.max_fps = get_fps_cap_value()


## Applies a named quality preset without changing the player's window or VSync choice.
static func apply_video_preset(preset: int) -> void:
	ensure_loaded()
	match preset:
		VideoPreset.LOW_END:
			render_scale = RenderScale.HALF
			shadow_quality = ShadowQuality.OFF
			shadows_enabled = false
			glow_enabled = false
			mesh_detail = MeshDetail.LOW
			ssaa_enabled = false
			fog_quality = FogQuality.LOW
			film_grain_enabled = false
			fps_cap = FpsCap.CAP_30
		VideoPreset.BALANCED:
			render_scale = RenderScale.AUTO
			shadow_quality = ShadowQuality.NEAR
			shadows_enabled = true
			glow_enabled = true
			mesh_detail = MeshDetail.MEDIUM
			ssaa_enabled = true
			fog_quality = FogQuality.TUNED
			film_grain_enabled = true
			fps_cap = FpsCap.UNLIMITED
		VideoPreset.HIGH:
			render_scale = RenderScale.FULL
			shadow_quality = ShadowQuality.FULL
			shadows_enabled = true
			glow_enabled = true
			mesh_detail = MeshDetail.HIGH
			ssaa_enabled = true
			fog_quality = FogQuality.HIGH
			film_grain_enabled = true
			fps_cap = FpsCap.UNLIMITED
		_:
			return
	save()
	notify_changed()


## Returns the matching VideoPreset enum if current rendering knobs match a preset, else CUSTOM.
static func detect_video_preset() -> int:
	ensure_loaded()
	if render_scale == RenderScale.HALF \
			and shadow_quality == ShadowQuality.OFF \
			and not glow_enabled \
			and mesh_detail == MeshDetail.LOW \
			and not ssaa_enabled \
			and fog_quality == FogQuality.LOW \
			and not film_grain_enabled:
		return VideoPreset.LOW_END
	if render_scale == RenderScale.AUTO \
			and shadow_quality == ShadowQuality.NEAR \
			and glow_enabled \
			and mesh_detail == MeshDetail.MEDIUM \
			and ssaa_enabled \
			and fog_quality == FogQuality.TUNED \
			and film_grain_enabled:
		return VideoPreset.BALANCED
	if render_scale == RenderScale.FULL \
			and shadow_quality == ShadowQuality.FULL \
			and glow_enabled \
			and mesh_detail == MeshDetail.HIGH \
			and ssaa_enabled \
			and fog_quality == FogQuality.HIGH \
			and film_grain_enabled:
		return VideoPreset.HIGH
	return VideoPreset.CUSTOM


static func allows_comic_visual(id: StringName) -> bool:
	ensure_loaded()
	if comic_mode == ComicMode.OFF:
		return false
	if comic_mode == ComicMode.COMBAT_ONLY:
		return id in [
			&"npc_knockdown", &"npc_hit", &"npc_death",
			&"player_hurt", &"player_death", &"player_combat"
		]
	return true


static func fog_density_multiplier() -> float:
	ensure_loaded()
	match fog_quality:
		FogQuality.LOW:
			return 0.55
		FogQuality.HIGH:
			return 1.25
		_:
			return 1.0


static func get_shadow_distance_scale() -> float:
	ensure_loaded()
	if not shadows_enabled or shadow_quality == ShadowQuality.OFF:
		return 0.0
	if shadow_quality == ShadowQuality.NEAR:
		return 0.5
	return 1.0


static func get_mesh_lod_threshold() -> float:
	ensure_loaded()
	match mesh_detail:
		MeshDetail.LOW:
			return 4.0
		MeshDetail.MEDIUM:
			return 2.0
		_:
			return 1.0


static func get_fps_cap_value() -> int:
	ensure_loaded()
	match fps_cap:
		FpsCap.CAP_60:
			return 60
		FpsCap.CAP_45:
			return 45
		FpsCap.CAP_30:
			return 30
		_:
			return 0


## Of a window that many lines high.
static func get_render_scale(lines: int) -> float:
	ensure_loaded()
	match render_scale:
		RenderScale.FULL:
			return 1.0
		RenderScale.THREE_QUARTERS:
			return 0.75
		RenderScale.HALF:
			return 0.5
	var is_weak := RenderingServer.get_video_adapter_type() in [
			RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]
	return clampf(LINES_ON_INTEGRATED / maxi(lines, 1), 0.5, 1.0) if is_weak else 1.0


## Formats the active key or gamepad glyph for an InputMap action.
static func format_action_label(action: StringName, prefer_gamepad: bool = false) -> String:
	ensure_loaded()
	if action == &"" or not InputMap.has_action(action):
		return "?"
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		return "—"
	var picked: InputEvent = _pick_event_for_device(events, prefer_gamepad)
	if picked == null:
		return "—"
	return format_event_label(picked)


static func format_event_label(event: InputEvent) -> String:
	if event is InputEventKey:
		var text: String = (event as InputEventKey).as_text()
		for suffix: String in _KEY_LABEL_SUFFIXES:
			var idx: int = text.rfind(suffix)
			if idx != -1:
				text = text.substr(0, idx)
				break
		var paren_idx: int = text.find(" (")
		if paren_idx != -1:
			text = text.substr(0, paren_idx)
		return text.strip_edges()
	if event is InputEventMouseButton:
		var btn_idx: int = (event as InputEventMouseButton).button_index
		return String(_MOUSE_BUTTON_LABELS.get(btn_idx, "MB%d" % btn_idx))
	if event is InputEventJoypadButton:
		var jb: int = (event as InputEventJoypadButton).button_index
		return String(_JOY_BUTTON_LABELS.get(jb, "PAD%d" % jb))
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		match jm.axis:
			JOY_AXIS_LEFT_X:
				return "LS ←" if jm.axis_value < 0.0 else "LS →"
			JOY_AXIS_LEFT_Y:
				return "LS ↑" if jm.axis_value < 0.0 else "LS ↓"
			JOY_AXIS_RIGHT_X:
				return "RS ←" if jm.axis_value < 0.0 else "RS →"
			JOY_AXIS_RIGHT_Y:
				return "RS ↑" if jm.axis_value < 0.0 else "RS ↓"
			JOY_AXIS_TRIGGER_LEFT:
				return "LT"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT"
		return "AXIS %d" % jm.axis
	return event.as_text().strip_edges()


static func _pick_event_for_device(events: Array[InputEvent], prefer_gamepad: bool) -> InputEvent:
	if prefer_gamepad:
		for ev: InputEvent in events:
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				return ev
		return null
	for ev: InputEvent in events:
		if ev is InputEventKey:
			return ev
	for ev: InputEvent in events:
		if ev is InputEventMouseButton:
			return ev
	return events[0]


static func _init_input_bindings_once() -> void:
	if _bindings_initialized:
		return
	_bindings_initialized = true
	_default_kb_bindings.clear()
	for entry: Array in REBINDABLE_ACTIONS:
		var act: StringName = entry[0] as StringName
		if not InputMap.has_action(act):
			continue
		var saved_list: Array[InputEvent] = []
		for ev: InputEvent in InputMap.action_get_events(act):
			if ev is InputEventKey or ev is InputEventMouseButton:
				saved_list.append(ev.duplicate())
		_default_kb_bindings[act] = saved_list
	_ensure_default_gamepad_bindings()


static func _restore_default_kb_bindings() -> void:
	key_overrides.clear()
	for act: StringName in _default_kb_bindings.keys():
		if not InputMap.has_action(act):
			continue
		var joy_events: Array[InputEvent] = _collect_joypad_events(act)
		InputMap.action_erase_events(act)
		for ev: InputEvent in _default_kb_bindings[act]:
			InputMap.action_add_event(act, ev.duplicate())
		for jev: InputEvent in joy_events:
			InputMap.action_add_event(act, jev)
	_ensure_default_gamepad_bindings()


static func _replace_kb_binding(action: StringName, new_event: InputEvent) -> void:
	var joy_events: Array[InputEvent] = _collect_joypad_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, new_event)
	for jev: InputEvent in joy_events:
		InputMap.action_add_event(action, jev)


static func _collect_joypad_events(action: StringName) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			out.append(ev)
	return out


static func _serialize_binding(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		var code: int = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		if code == KEY_NONE:
			return ""
		return "key:%d" % code
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		return "mb:%d" % mb.button_index
	return ""


static func _deserialize_binding(encoded: String) -> InputEvent:
	if encoded.begins_with("key:"):
		var code: int = int(encoded.substr(4))
		if code <= 0:
			return null
		var ke := InputEventKey.new()
		ke.physical_keycode = code as Key
		return ke
	if encoded.begins_with("mb:"):
		var idx: int = int(encoded.substr(3))
		if idx <= 0:
			return null
		var mb := InputEventMouseButton.new()
		mb.button_index = idx as MouseButton
		return mb
	return null


static func _ensure_default_gamepad_bindings() -> void:
	_add_joy_axis_if_missing(&"move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis_if_missing(&"move_backward", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_axis_if_missing(&"move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis_if_missing(&"move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_button_if_missing(&"sprint", JOY_BUTTON_LEFT_STICK)
	_add_joy_button_if_missing(&"jump", JOY_BUTTON_A)
	_add_joy_button_if_missing(&"hover_up", JOY_BUTTON_A)
	_add_joy_button_if_missing(&"hover_down", JOY_BUTTON_B)
	_add_joy_button_if_missing(&"interact", JOY_BUTTON_X)
	_add_joy_axis_if_missing(&"mouse_left_button", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_joy_axis_if_missing(&"mouse_right_button", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy_button_if_missing(&"draw_holster", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_button_if_missing(&"toggle_stance", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy_button_if_missing(&"weapon_reload", JOY_BUTTON_Y)
	_add_joy_button_if_missing(&"toggle_view", JOY_BUTTON_DPAD_UP)
	_add_joy_button_if_missing(&"look_behind", JOY_BUTTON_DPAD_DOWN)
	_add_joy_button_if_missing(&"switch_shoulder", JOY_BUTTON_RIGHT_STICK)
	_add_joy_button_if_missing(&"inventory", JOY_BUTTON_BACK)
	_add_joy_button_if_missing(&"map", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_button_if_missing(&"status", JOY_BUTTON_DPAD_LEFT)
	_add_joy_button_if_missing(&"pause", JOY_BUTTON_START)
	_add_joy_button_if_missing(&"lodging_hours_up", JOY_BUTTON_DPAD_UP)
	_add_joy_button_if_missing(&"lodging_hours_down", JOY_BUTTON_DPAD_DOWN)


static func _add_joy_button_if_missing(action: StringName, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return
	var jb := InputEventJoypadButton.new()
	jb.button_index = button
	InputMap.action_add_event(action, jb)


static func _add_joy_axis_if_missing(action: StringName, axis: JoyAxis, value: float) -> void:
	if not InputMap.has_action(action):
		return
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return
	var jm := InputEventJoypadMotion.new()
	jm.axis = axis
	jm.axis_value = value
	InputMap.action_add_event(action, jm)

# =============================================================================
# game_settings.gd — GameSettings: static persistent UI/Camera/Video config.
#
# Stores non-audio player preferences in user://ui_settings.cfg (mirroring
# SoundSystems' user://sound.cfg without adding a new autoload to the closed set).
# Notifies registered listeners when settings change so HUD, camera, lighting,
# grain, and comic layers react live.
# =============================================================================
class_name GameSettings
extends RefCounted

const CONFIG_PATH := "user://ui_settings.cfg"

enum HudMode { SHOULDER, CORNER, OFF }
enum ComicMode { ALL, COMBAT_ONLY, OFF }
enum KeyHintsMode { RIBBON, CATALOG, OFF }
enum FogQuality { LOW, TUNED, HIGH }

static var _loaded: bool = false
static var _listeners: Array[Callable] = []

static var hud_mode: int = HudMode.SHOULDER
static var hud_calm_autofade: bool = true
static var comic_mode: int = ComicMode.ALL
static var key_hints_mode: int = KeyHintsMode.RIBBON
static var default_view_mode: int = 0  # 0 = TPS, 1 = TPS_WIDE
static var base_fov: float = 75.0
static var mouse_sensitivity: float = 1.0
static var invert_y: bool = false
static var shadows_enabled: bool = true
static var fog_quality: int = FogQuality.TUNED
static var film_grain_enabled: bool = true
static var film_grain_strength: float = 0.14
static var ssaa_enabled: bool = true


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	hud_mode = clampi(int(cfg.get_value("hud", "mode", HudMode.SHOULDER)), 0, 2)
	hud_calm_autofade = bool(cfg.get_value("hud", "calm_autofade", true))
	comic_mode = clampi(int(cfg.get_value("hud", "comic_mode", ComicMode.ALL)), 0, 2)
	key_hints_mode = clampi(int(cfg.get_value("hud", "key_hints_mode", KeyHintsMode.RIBBON)), 0, 2)
	default_view_mode = clampi(int(cfg.get_value("camera", "default_view_mode", 0)), 0, 1)
	base_fov = clampf(float(cfg.get_value("camera", "base_fov", 75.0)), 60.0, 95.0)
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 1.0)), 0.3, 2.5)
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	shadows_enabled = bool(cfg.get_value("video", "shadows_enabled", true))
	fog_quality = clampi(int(cfg.get_value("video", "fog_quality", FogQuality.TUNED)), 0, 2)
	film_grain_enabled = bool(cfg.get_value("video", "film_grain_enabled", true))
	film_grain_strength = clampf(float(cfg.get_value("video", "film_grain_strength", 0.14)), 0.0, 0.35)
	ssaa_enabled = bool(cfg.get_value("video", "ssaa_enabled", true))


static func save() -> void:
	ensure_loaded()
	var cfg := ConfigFile.new()
	cfg.set_value("hud", "mode", hud_mode)
	cfg.set_value("hud", "calm_autofade", hud_calm_autofade)
	cfg.set_value("hud", "comic_mode", comic_mode)
	cfg.set_value("hud", "key_hints_mode", key_hints_mode)
	cfg.set_value("camera", "default_view_mode", default_view_mode)
	cfg.set_value("camera", "base_fov", base_fov)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("video", "shadows_enabled", shadows_enabled)
	cfg.set_value("video", "fog_quality", fog_quality)
	cfg.set_value("video", "film_grain_enabled", film_grain_enabled)
	cfg.set_value("video", "film_grain_strength", film_grain_strength)
	cfg.set_value("video", "ssaa_enabled", ssaa_enabled)
	cfg.save(CONFIG_PATH)


static func reset_defaults() -> void:
	_loaded = true
	hud_mode = HudMode.SHOULDER
	hud_calm_autofade = true
	comic_mode = ComicMode.ALL
	key_hints_mode = KeyHintsMode.RIBBON
	default_view_mode = 0
	base_fov = 75.0
	mouse_sensitivity = 1.0
	invert_y = false
	shadows_enabled = true
	fog_quality = FogQuality.TUNED
	film_grain_enabled = true
	film_grain_strength = 0.14
	ssaa_enabled = true
	save()
	notify_changed()


static func subscribe(cb: Callable) -> void:
	ensure_loaded()
	if not _listeners.has(cb):
		_listeners.append(cb)


static func unsubscribe(cb: Callable) -> void:
	_listeners.erase(cb)


static func notify_changed() -> void:
	var alive: Array[Callable] = []
	for cb: Callable in _listeners:
		if cb.is_valid():
			alive.append(cb)
			cb.call()
	_listeners = alive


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

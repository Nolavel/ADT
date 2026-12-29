# =============================================================================
# main_menu_stand.gd — Vertical Trespass Main Menu + Revolver Showcase.
#
# Renders procedural Doggerland dusk tower skyline, VERTICAL TRESPASS title,
# real Slot 0 save summary (user://saves/slot_0.json), and connects RevolverMenu
# chambers to world launch, Settings overlay, and clean exit.
# =============================================================================
extends Control

const FADE_TIME: float = 0.28
const QUIT_DELAY: float = 0.7
const WORLD_SCENE_PATH: String = "res://world/world.tscn"

@export var settings_scene: PackedScene

@onready var _revolver: RevolverMenu = $RevolverMenu
@onready var _kicker: Label = $LeftColumn/Kicker
@onready var _title: Label = $LeftColumn/Title
@onready var _dossier: PanelContainer = $LeftColumn/DossierCard
@onready var _dos_kicker: Label = $LeftColumn/DossierCard/DosVBox/DosKicker
@onready var _dos_loc: Label = $LeftColumn/DossierCard/DosVBox/DosLoc
@onready var _dos_meta: Label = $LeftColumn/DossierCard/DosVBox/DosMeta
@onready var _footer: Label = $FooterHints

var _closing: bool = false
var _settings: Control = null


func _ready() -> void:
	_apply_theme()
	_populate_save_summary()
	_revolver.slot_focused.connect(_on_slot_focused)
	_revolver.slot_fired.connect(_on_slot_fired)
	var hammer_cue := _revolver.get_node_or_null(^"Hammer/HammerCue") as Label
	if hammer_cue != null:
		UiTheme.apply_label_style(hammer_cue, UiTheme.font_mono(), 14, UiTheme.AMBER)


func _apply_theme() -> void:
	UiTheme.apply_label_style(_kicker, UiTheme.font_mono(), 15, UiTheme.AMBER)
	UiTheme.apply_label_style(_title, UiTheme.font_display(), 88, UiTheme.TEXT_PRIMARY)
	_dossier.add_theme_stylebox_override(&"panel", UiTheme.make_panel_style(UiTheme.INK_BG, UiTheme.AMBER, 2, 20, 16))
	UiTheme.apply_label_style(_dos_kicker, UiTheme.font_mono(), 13, UiTheme.TEXT_MUTED)
	UiTheme.apply_label_style(_dos_loc, UiTheme.font_body_bold(), 21, UiTheme.TEXT_PRIMARY)
	UiTheme.apply_label_style(_dos_meta, UiTheme.font_mono(), 14, UiTheme.AMBER)
	UiTheme.apply_label_style(_footer, UiTheme.font_mono(), 14, UiTheme.TEXT_MUTED)


func _draw() -> void:
	# Atmospheric dusk Doggerland skyline silhouette behind RevolverMenu.
	var w: float = size.x
	var h: float = size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.031, 0.039, 0.055, 1.0), true)
	draw_rect(Rect2(0.0, h * 0.62, w, h * 0.38), Color(0.045, 0.055, 0.072, 1.0), true)

	var towers: Array[Array] = [
		[0.48, 0.14, 0.07],
		[0.57, 0.08, 0.09],
		[0.68, 0.22, 0.08],
		[0.77, 0.12, 0.11],
		[0.89, 0.26, 0.09],
	]
	for t: Array in towers:
		var tx: float = w * float(t[0])
		var ty: float = h * float(t[1])
		var tw: float = w * float(t[2])
		var rect := Rect2(tx, ty, tw, h * 0.64 - ty)
		draw_rect(rect, Color(0.055, 0.068, 0.088, 0.92), true)
		draw_rect(Rect2(tx + 8.0, ty + 18.0, tw * 0.25, 4.0), Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.45), true)
		draw_rect(Rect2(tx + tw * 0.55, ty + 44.0, tw * 0.22, 4.0), Color(UiTheme.CYAN.r, UiTheme.CYAN.g, UiTheme.CYAN.b, 0.28), true)


func _populate_save_summary() -> void:
	var slot_path: String = "%s/slot_0.json" % SaveSystem.SAVE_DIRECTORY
	if not FileAccess.file_exists(slot_path):
		_dos_loc.text = "ICE INNER · CALDERA 01 (+118 m)"
		_dos_meta.text = "NO SLOT 0 SAVE · READY TO ENTER CITY"
		return
	var file := FileAccess.open(slot_path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	var systems: Dictionary = (parsed as Dictionary).get("systems", {})
	var clock_dict: Dictionary = systems.get("game_clock", {})
	var hours: float = float(clock_dict.get("total_game_hours", 16.0))
	var hh: int = int(floor(hours)) % 24
	var mm: int = int(floor((hours - floor(hours)) * 60.0)) % 60
	var inc_dict: Dictionary = systems.get("incident_registry", {})
	var inc_arr: Array = inc_dict.get("incidents", [])
	_dos_loc.text = "SLOT 0 · DOGGERLAND SECTOR"
	_dos_meta.text = "CLOCK %02d:%02d  ·  %d ACTIVE CITY INCIDENTS" % [hh, mm, inc_arr.size()]


func _on_slot_focused(_index: int, _slot_id: StringName) -> void:
	pass


func _on_slot_fired(_index: int, slot_id: StringName) -> void:
	match slot_id:
		&"continue", &"new_game", &"load_game":
			get_tree().change_scene_to_file(WORLD_SCENE_PATH)
		&"settings":
			_open_settings()
		&"credits":
			_dos_loc.text = "VERTICAL TRESPASS · NOLAVEL"
			_dos_meta.text = "GDSCRIPT · GODOT 4.8 FORWARD+ · 10 KM STRATA"
		&"quit":
			_close()


func _open_settings() -> void:
	if settings_scene == null:
		return
	if _settings == null:
		_settings = settings_scene.instantiate() as Control
		add_child(_settings)
		_settings.connect(&"back_requested", _close_settings)
	_revolver.visible = false
	await _settings.call(&"fade_in")


func _close_settings() -> void:
	if _settings != null:
		await _settings.call(&"fade_out")
	_revolver.visible = true


func _close() -> void:
	if _closing:
		return
	_closing = true

	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	await get_tree().create_timer(QUIT_DELAY, true).timeout
	get_tree().quit()

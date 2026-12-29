# =============================================================================
# main_menu_stand.gd — Another Digital Thriller Main Menu + Revolver Showcase.
#
# Uses pure comic-noir shader backdrop (main_menu_noir.gdshader), BlackRock
# title typography on a soft ink wash, real Slot 0 save summary without boxed
# cards, and connects all 6 RevolverMenu chambers to world launch, Settings
# overlay, credits readout, and clean exit.
# =============================================================================
extends Control

const FADE_TIME: float = 0.28
const QUIT_DELAY: float = 0.7
const WORLD_SCENE_PATH: String = "res://world/world.tscn"

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.98)
const COL_PAPER_SOFT := Color(0.86, 0.81, 0.71, 0.86)
const COL_PAPER_HINT := Color(0.84, 0.79, 0.69, 0.72)
const COL_BRASS := Color(0.86, 0.72, 0.42, 0.92)

@export var settings_scene: PackedScene

@onready var _noir_canvas: ColorRect = $NoirCanvas
@onready var _revolver: RevolverMenu = $RevolverMenu
@onready var _kicker: Label = $TitleBlock/VBox/Kicker
@onready var _title: Label = $TitleBlock/VBox/Title
@onready var _status_line: Label = $TitleBlock/VBox/StatusLine
@onready var _footer: Label = $FooterHints

var _closing: bool = false
var _settings: Control = null


func _ready() -> void:
	_apply_theme()
	_populate_save_summary()
	_sync_shader_size()
	resized.connect(_sync_shader_size)
	_revolver.slot_focused.connect(_on_slot_focused)
	_revolver.slot_fired.connect(_on_slot_fired)


func _apply_theme() -> void:
	UiTheme.apply_label_style(_kicker, UiTheme.font_mono(), 13, COL_BRASS)
	UiTheme.apply_label_style(_title, UiTheme.font_display(), 74, COL_PAPER)
	UiTheme.apply_label_style(_status_line, UiTheme.font_mono(), 14, COL_PAPER_SOFT)
	UiTheme.apply_label_style(_footer, UiTheme.font_mono(), 13, COL_PAPER_HINT)


func _sync_shader_size() -> void:
	if _noir_canvas != null and _noir_canvas.material is ShaderMaterial:
		(_noir_canvas.material as ShaderMaterial).set_shader_parameter(&"rect_size", size)


func _populate_save_summary() -> void:
	var slot_path: String = "%s/slot_0.json" % SaveSystem.SAVE_DIRECTORY
	if not FileAccess.file_exists(slot_path):
		_status_line.text = "NEW ARRIVAL  ·  CALDERA 01"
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
	_status_line.text = "SLOT 0  ·  DOGGERLAND  ·  %02d:%02d  ·  %d INCIDENTS" % [hh, mm, inc_arr.size()]


func _on_slot_focused(_index: int, _slot_id: StringName) -> void:
	pass


func _on_slot_fired(_index: int, slot_id: StringName) -> void:
	match slot_id:
		&"continue", &"new_game", &"load_game":
			get_tree().change_scene_to_file(WORLD_SCENE_PATH)
		&"settings":
			_open_settings()
		&"credits":
			_status_line.text = "ANOTHER DIGITAL THRILLER  ·  NOLAVEL  ·  GODOT 4.8 FORWARD+"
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
	_footer.visible = false
	await _settings.call(&"fade_in")


func _close_settings() -> void:
	if _settings != null:
		await _settings.call(&"fade_out")
	_revolver.visible = true
	_footer.visible = true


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

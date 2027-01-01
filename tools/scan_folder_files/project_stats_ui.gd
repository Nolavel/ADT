# ✅ Script: ProjectStatsUI.gd
@tool
extends Control
@export var exit_scene: bool = true

# === UI ЭЛЕМЕНТЫ ===
@onready var label_folders: Label = $PS_PanelUI/VBoxContainer/FoldersLabel
@onready var label_files: Label = $PS_PanelUI/VBoxContainer/FilesLabel
@onready var label_lines: Label = $PS_PanelUI/VBoxContainer/LinesLabel
@onready var label_scenes: Label = $PS_PanelUI/VBoxContainer/ScenesLabel
@onready var label_size: Label = $PS_PanelUI/VBoxContainer/SizeLabel
@onready var countdown_label: Label = $LabelCountdown
@onready var label_exit_scene: Label = $LabelExitScene

# === ССЫЛКА НА СКАНЕР ===
var scanner: Node = null
var _scan_triggered: bool = false

func _ready():
	# Если выключено — скрываем лейбл выхода
	label_exit_scene.visible = exit_scene
	
	countdown_label.visible = false
	
	# Инициализируем UI
	label_folders.text = "📁 Folders: ..."
	label_files.text = "📄 Files: ..."
	
	find_scanner()
	
	# Подключаем сигналы ТОЛЬКО если сканер найден
	if scanner:
		scanner.connect("scan_completed", Callable(self, "_on_scan_completed"))
		scanner.connect("line_count_completed", Callable(self, "_on_line_count_completed"))
		scanner.connect("scene_stats_completed", Callable(self, "_on_scene_stats_completed"))
		print("✅ Сканер найден и подключен")
	else:
		print("❌ Сканер не найден - сигнал не подключен")

	visibility_changed.connect(_on_visibility_changed)
	# Defer the initial check so world.gd._ready() can hide the panel before we scan.
	call_deferred(&"_on_visibility_changed")


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_trigger_scan_once()


func _trigger_scan_once() -> void:
	if _scan_triggered or scanner == null or not scanner.has_method(&"start_scan"):
		return
	_scan_triggered = true
	scanner.call_deferred(&"start_scan")
		
func find_scanner():
	"""Ищет ProjectScanner в дереве сцены"""
	scanner = get_tree().get_first_node_in_group("project_scanner")
		
# === ОБРАБОТЧИКИ СИГНАЛОВ ===
func _on_scan_completed(folder_count: int, file_count: int):
	label_folders.text = "📁 Folders in Project: %d" % folder_count
	label_files.text = "📄 Files in Project: %d" % file_count
	
func _on_line_count_completed(script_file_count: int, total_line_count: int):
	label_lines.text = "🧾 Scripts: %d , lines of code: %d" % [script_file_count, total_line_count]
	
func _on_scene_stats_completed(scene_count: int, project_size_bytes: int):
	label_scenes.text = "🎬 Scenes in Project: %d" % scene_count
	label_size.text = "📦 Project Size: %.2f MB" % (project_size_bytes / 1024.0 / 1024.0)
	

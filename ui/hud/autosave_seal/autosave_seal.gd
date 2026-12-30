# =============================================================================
# autosave_seal.gd — Quiet corner brass autosave seal (Step 4C).
#
# Follows docs/visual_language.md §10:
# - Zero text, zero toast banner, zero cyan.
# - Subscribes to SaveSystem.saved(slot) via on_world_ready().
# - Blooms a tiny torn India-ink soot puff in the bottom-right corner and spins
#   a warm brass ThreeDotsMorph in a quiet circle for ~1.5 s, then dissolves
#   completely to hidden (0.00 ms idle cost).
# =============================================================================
class_name AutosaveSeal
extends Control

const INK_IN_TIME: float = 0.20
const HOLD_TIME: float = 1.05
const INK_OUT_TIME: float = 0.26

@onready var _ink: ColorRect = $SealRoot/InkBlot
@onready var _morph: ThreeDotsMorph = $SealRoot/Morph

var _ink_mat: ShaderMaterial = null
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if _ink != null and _ink.material is ShaderMaterial:
		_ink_mat = _ink.material as ShaderMaterial
	if _morph != null:
		_morph.set_process(false)
		_morph.modulate.a = 0.0
	_set_ink_progress(0.0)


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func on_world_ready(context: WorldContext) -> void:
	if context == null:
		return
	var save_sys := context.get_system(SaveSystem) as SaveSystem
	if save_sys != null:
		save_sys.saved.connect(_on_saved)


func _on_saved(_slot: int) -> void:
	trigger_seal()


func trigger_seal() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	visible = true
	if _ink_mat != null:
		_ink_mat.set_shader_parameter(&"entrance_seed", randf_range(1.0, 99.0))
	_set_ink_progress(0.0)
	if _morph != null:
		_morph.modulate.a = 0.0
		_morph.set_process(true)
		_morph.to_circle()

	_tween = create_tween()
	_tween.tween_method(_set_ink_progress, 0.0, 1.0, INK_IN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if _morph != null:
		_tween.parallel().tween_property(_morph, "modulate:a", 1.0, INK_IN_TIME) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_callback(func() -> void:
		if _morph != null:
			_morph.to_line()
	)
	if _morph != null:
		_tween.tween_property(_morph, "modulate:a", 0.0, INK_OUT_TIME * 0.7) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.parallel().tween_method(_set_ink_progress, 1.0, 0.0, INK_OUT_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(func() -> void:
		visible = false
		if _morph != null:
			_morph.set_process(false)
	)


func _set_ink_progress(p: float) -> void:
	if _ink_mat != null:
		_ink_mat.set_shader_parameter(&"progress", clampf(p, 0.0, 1.0))

# =============================================================================
# grey_world.gd — GreyWorld: what he sees without the colours he has pawned.
#
# Everything is grey but the pink of those who have them: it is their sign, and the only one he still finds.
# =============================================================================
extends CanvasLayer
class_name GreyWorld

const SHADER: Shader = preload("res://vfx/shaders/grey_world.gdshader")
## Over the HUD and the comic words, under the menu.
const LAYER: int = 45
const FADES: float = 1.4

var _look := ShaderMaterial.new()


func _ready() -> void:
	layer = LAYER
	var pane := ColorRect.new()
	pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = SHADER
	pane.material = _look
	add_child(pane)
	_fade(0.0, 1.0)


func fade_out() -> void:
	_fade(1.0, 0.0).tween_callback(queue_free)


func _fade(from: float, to: float) -> Tween:
	var tween := create_tween()
	tween.tween_method(func(part: float) -> void: _look.set_shader_parameter(&"gone", part), from, to, FADES)
	return tween

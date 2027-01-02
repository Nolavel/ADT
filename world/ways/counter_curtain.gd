# =============================================================================
# counter_curtain.gd — CounterCurtain: light that comes down between a counter and whoever is before it.
#
# When everybody has run nobody has to shut a stall, it does so itself (Uproar). Below the thing is old
# and comes down by jerks. How far it is down is all the clock there is.
#
# The origin is the middle of its upper edge, +Z out to where people stand.
# =============================================================================
extends MeshInstance3D
class_name CounterCurtain

const SHADER: Shader = preload("res://vfx/shaders/counter_curtain.gdshader")
const JERKS: int = 7
const A_JERK: float = 0.35
const GOES_UP_IN: float = 1.4
const SEEN_FROM: float = 90.0

## 0 up, 1 down.
var part: float = 0.0
var _look := ShaderMaterial.new()
var _begins: float = 0.0
var _takes: float = 1.0
var _by_jerks: bool = false
var _time: float = 0.0
var _is_falling: bool = false


func _init(size: Vector2) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0.0, -size.y * 0.5, 0.0)
	mesh = quad
	_look.shader = SHADER
	_look.set_shader_parameter(&"size", size)
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = SEEN_FROM
	hide()
	set_process(false)


func fall(begins: float, takes: float, by_jerks: bool) -> void:
	if _is_falling or part > 0.0:
		return
	_begins = begins
	_takes = maxf(takes, 0.01)
	_by_jerks = by_jerks
	_time = 0.0
	_is_falling = true
	show()
	set_process(true)


func rise() -> void:
	if not _is_falling and part <= 0.0:
		return
	_is_falling = false
	set_process(true)


## Nobody is there to see it.
func be_up() -> void:
	_is_falling = false
	part = 0.0
	hide()
	set_process(false)


func is_down() -> bool:
	return part >= 0.9


func is_up() -> bool:
	return part <= 0.0 and not _is_falling


func _process(delta: float) -> void:
	_time += delta
	if not _is_falling:
		part = maxf(part - delta / GOES_UP_IN, 0.0)
		if part <= 0.0:
			be_up()
	else:
		var wanted := clampf((_time - _begins) / _takes, 0.0, 1.0)
		if _by_jerks:
			wanted = ceilf(wanted * JERKS) / JERKS
		if wanted > part:
			if part == 0.0 or _by_jerks and is_equal_approx(part * JERKS, roundf(part * JERKS)):
				SoundSystems.play_at(&"curtain_drops", global_position)
			part = move_toward(part, wanted, delta / (JERKS * A_JERK)) if _by_jerks else wanted
		elif part >= 1.0:
			set_process(false)
	_look.set_shader_parameter(&"part", part)
	## It catches for a moment before it goes on.
	_look.set_shader_parameter(&"strain", 1.0 if _is_falling and part < 1.0 else 0.0)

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
## Where it goes back to: 0, or lower where somebody has reason to (Yesterday).
var _rests_at: float = 0.0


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
	if _is_falling or part >= 1.0:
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


## So far down and no farther, and there it stays. `at_once`: nobody is there to see it.
func stay(how_far: float, at_once: bool) -> void:
	_rests_at = how_far
	if at_once:
		_is_falling = false
		part = how_far
		_look.set_shader_parameter(&"part", part)
		_look.set_shader_parameter(&"strain", 0.0)
		visible = how_far > 0.0
		set_process(false)
	elif not _is_falling and not is_equal_approx(part, how_far):
		show()
		set_process(true)


## Nobody is there to see it.
func be_up() -> void:
	_rests_at = 0.0
	_is_falling = false
	part = 0.0
	hide()
	set_process(false)


func is_down() -> bool:
	return part >= 0.9


func is_up() -> bool:
	return part <= _rests_at and not _is_falling


func _process(delta: float) -> void:
	_time += delta
	if not _is_falling:
		part = move_toward(part, _rests_at, delta / GOES_UP_IN)
		if part <= 0.0:
			be_up()
		elif is_equal_approx(part, _rests_at):
			set_process(false)
	else:
		var wanted := clampf((_time - _begins) / _takes, 0.0, 1.0)
		if _by_jerks:
			wanted = ceilf(wanted * JERKS) / JERKS
		if wanted > part:
			if is_equal_approx(part, _rests_at) or _by_jerks and is_equal_approx(part * JERKS, roundf(part * JERKS)):
				SoundSystems.play_at(&"curtain_drops", global_position)
			part = move_toward(part, wanted, delta / (JERKS * A_JERK)) if _by_jerks else wanted
		elif part >= 1.0:
			set_process(false)
	_look.set_shader_parameter(&"part", part)
	## It catches for a moment before it goes on.
	_look.set_shader_parameter(&"strain", 1.0 if _is_falling and part < 1.0 else 0.0)

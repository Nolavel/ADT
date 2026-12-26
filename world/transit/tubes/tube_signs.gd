# =============================================================================
# tube_signs.gd — TubeSigns: what stands in the air before whoever flies through a tube:
# where the next fork leads, how to get out, when to jump.
# =============================================================================
extends Node3D
class_name TubeSigns

## So far ahead, and how high and how far aside: over what one looks at. The keys stand
## under what they do.
const AHEAD: float = 8.0
const ASIDE: float = 0.55
const ABOVE: float = 2.35
const KEYS: float = 1.8
const PIXEL: float = 0.0056
const SMALL: float = 0.0042
const FADES: float = 6.0

var _left: Label3D
var _right: Label3D
var _middle: Label3D
var _keys: Label3D
var _wanted: Dictionary[Label3D, float] = {}


func _ready() -> void:
	name = "Signs"
	_left = _add(Vector3(-ASIDE, ABOVE, -AHEAD), HORIZONTAL_ALIGNMENT_RIGHT, PIXEL)
	_right = _add(Vector3(ASIDE, ABOVE, -AHEAD), HORIZONTAL_ALIGNMENT_LEFT, PIXEL)
	_middle = _add(Vector3(0.0, ABOVE, -AHEAD), HORIZONTAL_ALIGNMENT_CENTER, PIXEL)
	_keys = _add(Vector3(0.0, KEYS, -AHEAD), HORIZONTAL_ALIGNMENT_CENTER, SMALL)
	clear()


func show_fork(to_the_left: String, to_the_right: String, chosen: int) -> void:
	_put(_left, "%s  ←  A" % to_the_left, chosen < 0, 1.0 if chosen < 0 else 0.5)
	_put(_right, "D  →  %s" % to_the_right, chosen > 0, 1.0 if chosen > 0 else 0.5)
	_wanted[_middle] = 0.0
	_put(_keys, "LEAN", false, 0.6)


func show_way(next_stop: String, wants_out: bool) -> void:
	_wanted[_left] = 0.0
	_wanted[_right] = 0.0
	_put(_middle, ("OUT AT  %s" if wants_out else "NEXT  %s") % next_stop, wants_out, 0.8)
	_put(_keys, "F   STAY IN" if wants_out else "F   OUT THERE", false, 0.6)


func show_landing(stop: String, seconds: float, is_ready: bool) -> void:
	const SOON: float = 2.4
	_wanted[_left] = 0.0
	_wanted[_right] = 0.0
	_put(_middle, "OUT AT  %s" % stop, true, 0.9)
	var is_time := seconds < TubeFlight.IN_TIME
	_put(_keys, "SPACE   LAND ON YOUR FEET", is_time, 1.0 if is_time else (0.6 if seconds < SOON else 0.0))
	if is_ready:
		_keys.modulate = Color(IrisAccess.GOOD, _keys.modulate.a)


func fade(delta: float) -> void:
	for sign_ in _wanted:
		sign_.modulate.a = move_toward(sign_.modulate.a, _wanted[sign_], FADES * delta)
		sign_.outline_modulate.a = sign_.modulate.a * 0.8
		sign_.visible = sign_.modulate.a > 0.01


func clear() -> void:
	for sign_ in _wanted:
		_wanted[sign_] = 0.0
		sign_.modulate.a = 0.0
		sign_.visible = false


func _put(sign_: Label3D, text: String, is_bright: bool, strength: float) -> void:
	_wanted[sign_] = strength
	sign_.text = text
	sign_.modulate = Color(IrisAccess.BRASS if is_bright else TubeBell.LETTERS, sign_.modulate.a)


func _add(at: Vector3, side: HorizontalAlignment, pixel: float) -> Label3D:
	var sign_ := IrisAccess.make_sign("", pixel, 0.0)
	sign_.position = at
	sign_.horizontal_alignment = side
	sign_.no_depth_test = true
	sign_.render_priority = 20
	sign_.outline_size = 22
	sign_.outline_modulate = Color(0.02, 0.04, 0.05)
	sign_.shaded = false
	sign_.layers = ShaftCabin.OWN_LAMPS
	sign_.outline_render_priority = 19
	add_child(sign_)
	_wanted[sign_] = 0.0
	return sign_

# =============================================================================
# hold_prompt.gd — HoldPrompt (GTA-6 pinned spatial callout in torn India ink).
#
# Pins a brass/paper dot directly onto the 3D interactable anchor, shoots an
# angled leader stem up-and-right so the badge never obscures the object,
# display screen, or hero silhouette, and presents the tapered [F] shield +
# factual 1–2 word label over a soft torn India-ink blot (hud_ink_blot.gdshader).
#
# Holding F runs the signature F → circle → dot morph AND traces a bright warm
# brass progress stroke clockwise around the tapered shield perimeter.
#
# Palette matches PlayerHUD, Pause, Settings, and Main Menu:
# - Idle: warm paper (#f0e3c7) on soot India ink (#050403)
# - Active / Hold: warm brass (#dbb86b → #f7de9e)
#
# REFLECTS, NEVER OWNS. Backward-compatible show_prompt(follow, caption = "").
# =============================================================================
class_name HoldPrompt
extends Control

const GROUP_HOLD_PROMPT: StringName = &"hold_prompt"

const APPEAR_STIFFNESS: float = 175.0
const APPEAR_DAMPING: float = 21.0
const SHAKE_STIFFNESS: float = 420.0
const SHAKE_DAMPING: float = 13.0

const RISE_RATE: float = 1.0 / 0.12
const FALL_RATE: float = 2.2
const COMMIT_HOLD_TIME: float = 0.12

const F_FADE_END: float = 0.45
const CIRCLE_FADE_END: float = 0.35
const DOT_START: float = 0.5

const PRESS_PUNCH: float = 0.14
const PRESS_PUNCH_RATE: float = 7.0
const BURST_RADIUS_SCALE: float = 4.0
const BURST_TIME: float = 0.28
const CORNER_SAMPLES: int = 6

## Anchor pin coordinates inside the 520x232 SubViewport. Sprite3D.offset shifts
## this exact pixel onto `_billboard.global_position` (the 3D object point).
const PIN_POS := Vector2(42.0, 192.0)
const ELBOW_POS := Vector2(96.0, 122.0)
const FOOT_POS := Vector2(114.0, 122.0)
const SHIELD_CENTER := Vector2(150.0, 118.0)
const LABEL_X: float = 194.0

@export_group("Plate")
@export var box_size: Vector2 = Vector2(58.0, 58.0)
@export var corner_radius: float = 10.5
@export var line_width: float = 2.8
@export var bottom_taper: float = 7.5

@export_group("Colour")
@export var idle_color: Color = Color(0.94, 0.89, 0.78, 0.96)
@export var brass_color: Color = Color(0.86, 0.72, 0.42, 0.96)
@export var active_color: Color = Color(0.97, 0.87, 0.62, 1.0)
@export var sub_color: Color = Color(0.84, 0.76, 0.59, 0.90)
@export var alert_color: Color = Color(0.95, 0.36, 0.28, 0.98)
@export var ink_fill_color: Color = Color(0.02, 0.015, 0.01, 0.68)

@export_group("Type")
@export var key_label: String = "F"
@export var key_font_size: int = 28

@export_group("World placement")
@export var canvas_size: Vector2i = Vector2i(560, 232)
@export var billboard_pixel_size: float = 0.0042
## Tiny vertical lift off the physical mesh origin so the pin sits right on the object.
@export var anchor_offset: Vector3 = Vector3(0.0, 0.05, 0.0)
@export var billboard_path: NodePath = ^"../../Billboard"
@export var ink_blot_path: NodePath = ^"../InkBlot"

var _follow: Node3D = null
var _face: SubViewport = null
var _billboard: Sprite3D = null
var _ink_blot: ColorRect = null
var _ink_mat: ShaderMaterial = null

var _caption: String = ""
var _sub_caption: String = ""
var _sub_alert: bool = false
var _shown: bool = false
var _appear: float = 0.0
var _appear_vel: float = 0.0
var _shake_x: float = 0.0
var _shake_vel: float = 0.0
var _pulse_t: float = 0.0
var _rot: float = 0.0

var _holding: bool = false
var _progress: float = 0.0
var _progress_target: float = 0.0
var _commit_lock: float = 0.0
var _hide_pending: bool = false
var _punch: float = 0.0
var _burst: float = -1.0

var _font_key: Font = null
var _font_display: Font = null
var _font_mono: Font = null


func _ready() -> void:
	add_to_group(GROUP_HOLD_PROMPT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = Vector2(canvas_size)
	pivot_offset = size * 0.5
	position = Vector2.ZERO

	_font_key = UiTheme.font_body_bold()
	_font_display = UiTheme.font_display()
	_font_mono = UiTheme.font_mono()

	_face = get_parent() as SubViewport
	if _face != null:
		_face.size = canvas_size
	_ink_blot = get_node_or_null(ink_blot_path) as ColorRect
	if _ink_blot != null and _ink_blot.material is ShaderMaterial:
		_ink_mat = _ink_blot.material as ShaderMaterial
		_ink_mat.set_shader_parameter(&"progress", 0.0)

	_billboard = get_node_or_null(billboard_path) as Sprite3D
	if _billboard != null:
		VotiveCamera.keep_out(_billboard)
	if _billboard == null:
		push_warning("[HoldPrompt] no Sprite3D at billboard_path — the prompt will not be visible")
	else:
		if _face != null:
			_billboard.texture = _face.get_texture()
		_billboard.pixel_size = billboard_pixel_size
		_billboard.offset = Vector2(
			float(canvas_size.x) * 0.5 - PIN_POS.x,
			PIN_POS.y - float(canvas_size.y) * 0.5
		)
		_billboard.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_billboard.visible = false

	visible = true
	_set_face_rendering(false)
	GameSettings.subscribe(_refresh_interact_glyph)
	InputSystems.input_device_changed.connect(_on_input_device_changed)
	_refresh_interact_glyph()


func _exit_tree() -> void:
	GameSettings.unsubscribe(_refresh_interact_glyph)
	if InputSystems.input_device_changed.is_connected(_on_input_device_changed):
		InputSystems.input_device_changed.disconnect(_on_input_device_changed)


func _on_input_device_changed(_using_gamepad: bool) -> void:
	_refresh_interact_glyph()


func _refresh_interact_glyph() -> void:
	var resolved: String = GameSettings.format_action_label(&"interact", InputSystems.using_gamepad)
	if not resolved.is_empty() and resolved != "?" and resolved != "—":
		key_label = resolved.to_upper()
		queue_redraw()


func _set_face_rendering(on: bool) -> void:
	if _face == null:
		return
	_face.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	)


func show_prompt(follow: Node3D, caption: String = "", sub_caption: String = "", sub_alert: bool = false) -> void:
	if _commit_lock > 0.0:
		return
	if not is_instance_valid(follow):
		return
	var resolved_caption: String = _resolve_caption(follow, caption)
	var resolved_sub: String = sub_caption.strip_edges().to_upper()
	if _shown and follow == _follow:
		if resolved_caption != _caption or resolved_sub != _sub_caption or sub_alert != _sub_alert:
			_caption = resolved_caption
			_sub_caption = resolved_sub
			_sub_alert = sub_alert
			_layout_ink_blot()
		return

	_follow = follow
	_caption = resolved_caption
	_sub_caption = resolved_sub
	_sub_alert = sub_alert
	_shown = true
	_hide_pending = false
	_appear = 0.0
	_appear_vel = 0.0
	_shake_x = (1.0 if randf() > 0.5 else -1.0) * randf_range(16.0, 28.0)
	_shake_vel = (1.0 if randf() > 0.5 else -1.0) * randf_range(420.0, 620.0)
	_progress = 0.0
	_progress_target = 0.0
	_holding = false
	_rot = 0.0
	_layout_ink_blot()
	visible = true


func hide_prompt() -> void:
	if _commit_lock > 0.0:
		_hide_pending = true
		return
	if not _shown:
		return
	_shown = false
	_holding = false
	_sub_caption = ""
	_sub_alert = false
	_follow = null


func set_holding(on: bool) -> void:
	if on and not _holding:
		_punch = 1.0
	_holding = on


func set_progress(t: float) -> void:
	_progress_target = clampf(t, 0.0, 1.0)


func pulse_tap() -> void:
	if not _shown:
		return
	_punch = 1.0
	_burst = 0.0


func instant_complete() -> void:
	if not _shown:
		return
	_progress_target = 1.0
	_commit_lock = (1.0 / RISE_RATE) + COMMIT_HOLD_TIME
	_holding = true
	_punch = 1.0


func is_showing() -> bool:
	return _shown


func _resolve_caption(follow: Node3D, explicit: String) -> String:
	var cleaned: String = explicit.strip_edges().to_upper()
	if not cleaned.is_empty():
		return cleaned
	if follow is InteractableObject:
		var obj := follow as InteractableObject
		if obj.item != null and not obj.item.display_name.is_empty():
			return obj.item.display_name.to_upper()
		if not obj.name_interactable_object.is_empty():
			return obj.name_interactable_object.to_upper()
	if follow is HoldSpot:
		var spot := follow as HoldSpot
		if not spot.prompt_label.is_empty():
			return spot.prompt_label.to_upper()
	return ""


func _is_pure_blackrock(text: String) -> bool:
	if text.is_empty():
		return false
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		var is_upper: bool = (code >= 65 and code <= 90)
		if not is_upper and code != 32:
			return false
	return true


func _caption_font_and_size() -> Array:
	if _is_pure_blackrock(_caption) and _font_display != null:
		return [_font_display, 26]
	var f: Font = _font_mono if _font_mono != null else get_theme_default_font()
	return [f, 18]


func _sub_caption_font_and_size() -> Array:
	var f: Font = _font_mono if _font_mono != null else get_theme_default_font()
	return [f, 13]


func _layout_ink_blot() -> void:
	if _ink_blot == null:
		return
	var text_w: float = 0.0
	if not _caption.is_empty():
		var pair: Array = _caption_font_and_size()
		var f: Font = pair[0] as Font
		var fs: int = int(pair[1])
		if f != null:
			text_w = maxf(text_w, f.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x)
	if not _sub_caption.is_empty():
		var spair: Array = _sub_caption_font_and_size()
		var sf: Font = spair[0] as Font
		var sfs: int = int(spair[1])
		if sf != null:
			text_w = maxf(text_w, sf.get_string_size(_sub_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sfs).x)

	var left: float = SHIELD_CENTER.x - 68.0
	var right: float = (LABEL_X + text_w + 56.0) if text_w > 0.0 else (SHIELD_CENTER.x + 68.0)
	right = minf(right, float(canvas_size.x) - 6.0)
	var pad_y: float = 68.0 if not _sub_caption.is_empty() else 62.0
	var top: float = SHIELD_CENTER.y - pad_y
	var bottom: float = SHIELD_CENTER.y + pad_y
	_ink_blot.position = Vector2(left, top)
	_ink_blot.size = Vector2(maxf(136.0, right - left), bottom - top)
	if _ink_mat != null:
		_ink_mat.set_shader_parameter(&"rect_size", _ink_blot.size)


func _process(delta: float) -> void:
	if not _shown and _appear <= 0.01:
		_billboard_visible(false)
		return

	if _shown and not is_instance_valid(_follow):
		hide_prompt()

	_advance_commit_lock(delta)
	_advance_springs(delta)
	_advance_progress(delta)
	_advance_juice(delta)

	if not _update_billboard():
		_billboard_visible(false)
		return

	if _ink_mat != null:
		_ink_mat.set_shader_parameter(&"progress", clampf(_appear * 1.12, 0.0, 1.0))

	_billboard_visible(true)
	queue_redraw()


func _billboard_visible(on: bool) -> void:
	if _billboard == null:
		return
	if _billboard.visible == on:
		return
	_billboard.visible = on
	_set_face_rendering(on)


func _advance_commit_lock(delta: float) -> void:
	if _commit_lock <= 0.0:
		return
	_commit_lock = maxf(_commit_lock - delta, 0.0)
	if _commit_lock > 0.0:
		return
	_holding = false
	if _hide_pending:
		_hide_pending = false
		hide_prompt()


func _advance_juice(delta: float) -> void:
	if _punch > 0.0:
		_punch = maxf(_punch - PRESS_PUNCH_RATE * delta, 0.0)

	if _burst < 0.0 and _progress >= 0.999 and _progress_target >= 0.999:
		_burst = 0.0
	elif _burst >= 0.0:
		_burst += delta
		if _burst >= BURST_TIME:
			_burst = -1.0


func _advance_springs(delta: float) -> void:
	var step: float = minf(delta, SpringPoint.MAX_STEP)
	var appear_target: float = 1.0 if _shown else 0.0
	var a_acc: float = (appear_target - _appear) * APPEAR_STIFFNESS - _appear_vel * APPEAR_DAMPING
	_appear_vel += a_acc * step
	_appear = clampf(_appear + _appear_vel * step, 0.0, 1.0)

	var s_acc: float = (0.0 - _shake_x) * SHAKE_STIFFNESS - _shake_vel * SHAKE_DAMPING
	_shake_vel += s_acc * step
	_shake_x += _shake_vel * step
	if absf(_shake_x) < 0.04 and absf(_shake_vel) < 0.8:
		_shake_x = 0.0
		_shake_vel = 0.0

	_pulse_t += delta


func _advance_progress(delta: float) -> void:
	var rate: float = RISE_RATE if _progress_target > _progress else FALL_RATE
	_progress = move_toward(_progress, _progress_target, rate * delta)

	if _holding or _progress > 0.02:
		_rot += (2.5 + _progress * 4.5) * delta
	else:
		_rot += (0.0 - _rot) * minf(1.0, 6.0 * delta)


func _update_billboard() -> bool:
	if _billboard == null or not is_instance_valid(_follow):
		return false
	_billboard.global_position = _follow.get_global_transform_interpolated().origin + anchor_offset
	_billboard.scale = Vector3.ONE
	return true


func _draw() -> void:
	if _appear < 0.01:
		return
	var key_font: Font = _font_key if _font_key != null else get_theme_default_font()
	if key_font == null:
		return

	var settled: bool = absf(_shake_x) < 0.6
	var pulse: float = 1.0
	if not _holding and settled:
		pulse = 1.0 + sin(_pulse_t * 2.4) * 0.035
	if _punch > 0.0:
		pulse *= 1.0 - PRESS_PUNCH * (_punch * _punch)

	var sharp: float = pow(minf(1.0, _appear * 0.96), 1.6)
	var alpha: float = _appear * (0.45 + 0.55 * sharp)
	var is_active: bool = _holding or _progress > 0.02
	var col: Color = active_color if is_active else idle_color
	var line_col: Color = active_color if is_active else brass_color

	# 1. GTA-6 3D object anchor pin + angled brass leader stem
	_draw_pin_and_leader(line_col, alpha)

	# 2. Tapered [F] shield (ink-backed, warm paper idle / brass active)
	var center: Vector2 = SHIELD_CENTER + Vector2(_shake_x, 0.0)
	var outline: PackedVector2Array = _plate_outline(center, pulse)
	if outline.size() >= 4:
		var fill_poly := outline.slice(0, outline.size() - 1)
		draw_colored_polygon(fill_poly, Color(ink_fill_color, ink_fill_color.a * alpha))

	if sharp < 0.96:
		_draw_entrance_ghost(outline, center, col, sharp, pulse, key_font)

	var base_outline_alpha: float = alpha * (0.42 if _progress > 0.01 else 0.95)
	draw_polyline(outline, Color(col, base_outline_alpha), line_width, true)

	# 3. Perimeter brass hold-progress trace clockwise from top-center
	if _progress > 0.01:
		_draw_perimeter_progress(outline, Color(active_color, alpha), _progress)

	# 4. Signature F → circle → dot morph + completion ring burst
	_draw_morph(center, col, alpha, pulse, key_font)
	_draw_commit_burst(center, active_color, alpha)

	# 5. Factual 1–2 word label beside the shield on the torn ink blot
	if not _caption.is_empty():
		_draw_caption(center.y, col, line_col, alpha)


func _draw_pin_and_leader(line_col: Color, alpha: float) -> void:
	var pin_a: float = clampf(_appear * 1.5, 0.0, 1.0)
	var stem_t: float = clampf((_appear - 0.08) / 0.65, 0.0, 1.0)
	stem_t = 1.0 - (1.0 - stem_t) * (1.0 - stem_t)

	# Soft soot halo under the pin dot so it reads on bright ice/walls
	draw_circle(PIN_POS, 9.5, Color(0.018, 0.014, 0.01, 0.72 * pin_a))
	draw_arc(PIN_POS, 6.2, 0.0, TAU, 24, Color(line_col, 0.95 * pin_a), 1.8, true)
	draw_circle(PIN_POS, 2.8, Color(idle_color, pin_a))

	if stem_t <= 0.01:
		return

	var seg1_len: float = PIN_POS.distance_to(ELBOW_POS)
	var seg2_len: float = ELBOW_POS.distance_to(FOOT_POS)
	var total: float = seg1_len + seg2_len
	var dist: float = total * stem_t

	var pts := PackedVector2Array([PIN_POS])
	if dist <= seg1_len:
		pts.append(PIN_POS.lerp(ELBOW_POS, dist / maxf(seg1_len, 0.001)))
	else:
		pts.append(ELBOW_POS)
		pts.append(ELBOW_POS.lerp(FOOT_POS, (dist - seg1_len) / maxf(seg2_len, 0.001)))

	# Dark soot under-stroke + crisp brass hairline on top
	draw_polyline(pts, Color(0.018, 0.014, 0.01, 0.65 * alpha), 4.2, true)
	draw_polyline(pts, Color(line_col, 0.92 * alpha), 1.8, true)


func _draw_caption(center_y: float, text_col: Color, rule_col: Color, alpha: float) -> void:
	var pair: Array = _caption_font_and_size()
	var f: Font = pair[0] as Font
	var fs: int = int(pair[1])
	if f == null:
		return
	var text_size: Vector2 = f.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	var has_sub: bool = not _sub_caption.is_empty()
	var main_y_offset: float = -10.0 if has_sub else 0.0
	var baseline := Vector2(
		LABEL_X + _shake_x * 0.4,
		center_y + main_y_offset + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	)
	draw_string(f, baseline + Vector2(1.5, 1.5), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(0.01, 0.01, 0.01, 0.72 * alpha))
	draw_string(f, baseline, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(text_col, alpha))

	# Subtle brass editorial hairline below the factual label
	var sub_w: float = 0.0
	var sf: Font = null
	var sfs: int = 13
	if has_sub:
		var spair: Array = _sub_caption_font_and_size()
		sf = spair[0] as Font
		sfs = int(spair[1])
		if sf != null:
			sub_w = sf.get_string_size(_sub_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sfs).x

	var rule_y: float = baseline.y + (7.0 if has_sub else 8.0)
	var rule_a: float = alpha * (0.85 if (_holding or _progress > 0.02) else 0.48)
	var effective_rule_col: Color = alert_color if _sub_alert else rule_col
	draw_line(
		Vector2(baseline.x, rule_y),
		Vector2(baseline.x + maxf(maxf(text_size.x, sub_w), 42.0), rule_y),
		Color(effective_rule_col, rule_a),
		1.6,
		true
	)

	if has_sub and sf != null:
		var sub_base := Vector2(baseline.x, rule_y + sf.get_ascent(sfs) + 5.0)
		var scol: Color = alert_color if _sub_alert else sub_color
		draw_string(sf, sub_base + Vector2(1.2, 1.2), _sub_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sfs, Color(0.01, 0.01, 0.01, 0.72 * alpha))
		draw_string(sf, sub_base, _sub_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sfs, Color(scol, alpha * scol.a))


func _draw_perimeter_progress(outline: PackedVector2Array, col: Color, progress: float) -> void:
	if outline.size() < 4:
		return
	# Reorder perimeter so progress starts cleanly at top-center and runs clockwise
	var open_pts := outline.slice(0, outline.size() - 1)
	var top_start: Vector2 = open_pts[0].lerp(open_pts[1], 0.5)
	var loop := PackedVector2Array([top_start])
	for i: int in range(1, open_pts.size()):
		loop.append(open_pts[i])
	loop.append(open_pts[0])
	loop.append(top_start)

	var total_len: float = 0.0
	for i: int in loop.size() - 1:
		total_len += loop[i].distance_to(loop[i + 1])
	var target_len: float = total_len * clampf(progress, 0.0, 1.0)
	if target_len <= 0.5:
		return

	var seg := PackedVector2Array([loop[0]])
	var accum: float = 0.0
	for i: int in loop.size() - 1:
		var d: float = loop[i].distance_to(loop[i + 1])
		if accum + d >= target_len:
			var frac: float = (target_len - accum) / maxf(d, 0.001)
			seg.append(loop[i].lerp(loop[i + 1], frac))
			break
		seg.append(loop[i + 1])
		accum += d
	draw_polyline(seg, col, line_width + 1.6, true)


func _draw_commit_burst(center: Vector2, col: Color, alpha: float) -> void:
	if _burst < 0.0 or _burst >= BURST_TIME:
		return
	var t: float = _burst / BURST_TIME
	var radius: float = 10.0 * (1.0 + (BURST_RADIUS_SCALE - 1.0) * (1.0 - (1.0 - t) * (1.0 - t)))
	var burst_alpha: float = alpha * (1.0 - t) * (1.0 - t)
	if burst_alpha <= 0.01:
		return
	draw_arc(center, radius, 0.0, TAU, 40, Color(col, burst_alpha), 2.5 * (1.0 - t * 0.6), true)


func _draw_entrance_ghost(
		outline: PackedVector2Array, center: Vector2, col: Color, sharp: float, pulse: float, key_font: Font
	) -> void:
	var spread: float = (1.0 - sharp) * 18.0
	var copies: int = 6 if sharp < 0.5 else 3
	var ghost_a: float = _appear * (0.07 + 0.09 * sharp)
	var letter_a: float = _appear * (0.05 + 0.07 * sharp)
	for _i in copies:
		var off := Vector2(
			randf_range(-0.5, 0.5) * spread,
			randf_range(-0.5, 0.5) * spread * 0.45
		)
		var ghost := PackedVector2Array()
		for p in outline:
			ghost.append(p + off)
		draw_polyline(ghost, Color(col, ghost_a), line_width, true)
		_draw_key_letter(center + off, 0.0, Color(col, letter_a), pulse, key_font)


func _draw_morph(center: Vector2, col: Color, alpha: float, pulse: float, key_font: Font) -> void:
	var t: float = _progress
	var f_alpha: float = 0.0 if t >= F_FADE_END else maxf(0.0, 1.0 - t / F_FADE_END)
	var circle_alpha: float = minf(1.0, t / CIRCLE_FADE_END)
	var dot_t: float = maxf(0.0, (t - DOT_START) / (1.0 - DOT_START))

	if f_alpha > 0.01:
		_draw_key_letter(center, _rot, Color(col, alpha * f_alpha), pulse, key_font)

	if circle_alpha > 0.02:
		var cr: float = 13.0 * pulse * (0.85 + 0.15 * circle_alpha)
		draw_arc(
			center, cr, 0.0, TAU, 32,
			Color(col, alpha * circle_alpha * (1.0 - dot_t * 0.15)), 2.8, true
		)

	if dot_t > 0.01:
		var dr: float = (3.5 + 5.0 * dot_t) * pulse
		draw_circle(center, dr, Color(col, alpha * minf(1.0, dot_t * 1.4)))


func _draw_key_letter(at: Vector2, rotation_rad: float, col: Color, pulse: float, key_font: Font) -> void:
	var length_scale: float = 1.0 if key_label.length() <= 1 else (0.76 if key_label.length() == 2 else 0.56)
	var fs: int = maxi(1, roundi(key_font_size * length_scale * pulse))
	var extent: Vector2 = key_font.get_string_size(
		key_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs
	)
	var baseline := Vector2(
		-extent.x * 0.5,
		(key_font.get_ascent(fs) - key_font.get_descent(fs)) * 0.5
	)
	draw_set_transform(at, rotation_rad, Vector2.ONE)
	draw_string(key_font, baseline, key_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _plate_outline(center: Vector2, pulse: float) -> PackedVector2Array:
	var half: Vector2 = box_size * pulse * 0.5
	var taper: float = bottom_taper * pulse
	var corners := PackedVector2Array([
		center + Vector2(-half.x, -half.y),
		center + Vector2(half.x, -half.y),
		center + Vector2(half.x - taper, half.y),
		center + Vector2(-half.x + taper, half.y),
	])
	var rounded: PackedVector2Array = _round_corners(corners, corner_radius * pulse)
	rounded.append(rounded[0])
	return rounded


static func _round_corners(points: PackedVector2Array, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = points.size()
	for i in n:
		var p: Vector2 = points[i]
		var prev: Vector2 = points[(i - 1 + n) % n]
		var next: Vector2 = points[(i + 1) % n]
		var enter: Vector2 = p + (prev - p).normalized() * minf(radius, p.distance_to(prev) * 0.45)
		var exit: Vector2 = p + (next - p).normalized() * minf(radius, p.distance_to(next) * 0.45)
		out.append(enter)
		for s in range(1, CORNER_SAMPLES):
			var t: float = float(s) / float(CORNER_SAMPLES)
			out.append(enter.lerp(p, t).lerp(p.lerp(exit, t), t))
		out.append(exit)
	return out

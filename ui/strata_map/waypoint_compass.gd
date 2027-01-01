# =============================================================================
# waypoint_compass.gd — AAA Watchmaker Navigation HUD for the Strata Map [M].
#
# Follows docs/visual_language.md §10 (India-ink wash, warm paper, brass,
# brick-red North, BlackRock / AveriaLibre-Bold / SpecialElite typography,
# zero boxes, zero cyan):
#   - ON_FOOT: 80%-wide shallow curved Chronometer Sextant Arc across the upper
#     horizon + diegetic 3D Spatial Waypoint Pin (HoldPrompt brass leader DNA)
#     whenever the same-stratum destination is inside the camera view.
#   - HOVER (piloting an Ordinata/hover vehicle): automatically switches the
#     horizon arc to a compact top-right 36-tick Watchmaker Azimuth Dial
#     with rotating North bezel, tapered bearing needle, and orbiting rim
#     pointer, paired with the 3D spatial pin ahead.
#
# Owned by StrataMapAtlas — zero new autoloads, zero world.tscn changes.
# =============================================================================
class_name WaypointCompass
extends Control

const COL_SOOT := Color(0.018, 0.014, 0.010, 0.96)
const COL_PAPER := Color(0.95, 0.90, 0.80, 0.98)
const COL_PAPER_AGED := Color(0.93, 0.86, 0.72, 1.0)
const COL_PAPER_MUTED := Color(0.86, 0.80, 0.69, 0.74)
const COL_BRASS := Color(0.86, 0.72, 0.42, 0.98)
const COL_BRASS_BRIGHT := Color(0.98, 0.88, 0.62, 1.0)
const COL_BRICK := Color(0.86, 0.28, 0.20, 1.0)
const COL_PIN := Color(0.96, 0.68, 0.30, 1.0)

const STRATUM_NAMES: Array[String] = ["DOGGERLAND", "MANIFOLD", "GLARE"]
const INK_BLOT_SHADER_PATH: String = "res://vfx/shaders/hud_ink_blot.gdshader"

const ARC_WIDTH_RATIO: float = 0.80
const ARC_SAGITTA_BASE: float = 28.0
const ARC_FOV_HALF_DEG: float = 95.0
const ARC_CROWN_Y_BASE: float = 34.0

var _heading_deg: float = 0.0
var _bearing_rad: float = 0.0
var _distance_m: float = 0.0
var _label: String = "PIN"
var _delta_stratum: int = 0
var _target_stratum: int = 0
var _screen_pos: Vector2 = Vector2.ZERO
var _in_front: bool = false
var _hover_mode: bool = false

var _arc_blot: ColorRect = null
var _arc_blot_mat: ShaderMaterial = null
var _pin_blot: ColorRect = null
var _pin_blot_mat: ShaderMaterial = null
var _fg: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var sh: Shader = load(INK_BLOT_SHADER_PATH) as Shader
	if sh != null:
		_arc_blot_mat = _make_blot_mat(sh, 23.0, 0.64)
		_arc_blot = ColorRect.new()
		_arc_blot.material = _arc_blot_mat
		_arc_blot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_arc_blot)

		_pin_blot_mat = _make_blot_mat(sh, 67.0, 0.78)
		_pin_blot = ColorRect.new()
		_pin_blot.material = _pin_blot_mat
		_pin_blot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pin_blot.visible = false
		add_child(_pin_blot)

	_fg = Control.new()
	_fg.name = "CompassForeground"
	_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fg.draw.connect(_on_fg_draw)
	add_child(_fg)


func _make_blot_mat(sh: Shader, seed_val: float, alpha_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter(&"progress", 1.0)
	mat.set_shader_parameter(&"stagger", 0.0)
	mat.set_shader_parameter(&"entrance_seed", seed_val)
	mat.set_shader_parameter(&"blob_color", Color(0.018, 0.014, 0.010, alpha_val))
	mat.set_shader_parameter(&"radius_scale", 1.14)
	mat.set_shader_parameter(&"edge_ragged", 0.048)
	mat.set_shader_parameter(&"warp_scale", 4.6)
	return mat


func _ui_scale() -> float:
	return clampf(size.y / 720.0, 0.85, 1.8)


func update_navigation(
		heading_deg: float,
		bearing_rad: float,
		distance_m: float,
		label: String,
		player_stratum: int,
		target_stratum: int,
		in_front: bool,
		screen_pos: Vector2,
		in_hover: bool
) -> void:
	_heading_deg = fposmod(heading_deg, 360.0)
	_bearing_rad = bearing_rad
	_distance_m = maxf(distance_m, 0.0)
	_label = label if not label.is_empty() else "PIN"
	_target_stratum = clampi(target_stratum, 0, 2)
	_delta_stratum = _target_stratum - clampi(player_stratum, 0, 2)
	_in_front = in_front
	_screen_pos = screen_pos
	_hover_mode = in_hover
	_layout_blots()
	if _fg != null:
		_fg.queue_redraw()


func _spatial_alpha(view_size: Vector2) -> float:
	if _delta_stratum != 0 or not _in_front:
		return 0.0
	var s: float = _ui_scale()
	var pad_x: float = 76.0 * s
	var pad_top: float = (116.0 if not _hover_mode else 72.0) * s
	var pad_bot: float = 68.0 * s
	if _screen_pos.x < pad_x or _screen_pos.x > view_size.x - pad_x:
		return 0.0
	if _screen_pos.y < pad_top or _screen_pos.y > view_size.y - pad_bot:
		return 0.0
	if _hover_mode and _screen_pos.x > view_size.x - 320.0 * s and _screen_pos.y < 140.0 * s:
		return 0.0
	var dist_fade: float = clampf((_distance_m - 17.0) / 10.0, 0.0, 1.0)
	var ex: float = minf(_screen_pos.x - pad_x, view_size.x - pad_x - _screen_pos.x)
	var ey: float = minf(_screen_pos.y - pad_top, view_size.y - pad_bot - _screen_pos.y)
	var edge_fade: float = clampf(minf(ex, ey) / (38.0 * s), 0.0, 1.0)
	return dist_fade * edge_fade


func _layout_blots() -> void:
	var vs: Vector2 = size
	if vs.x < 64.0 or vs.y < 64.0:
		return
	var s: float = _ui_scale()

	if _arc_blot != null and _arc_blot_mat != null:
		_arc_blot.visible = true
		if _hover_mode:
			_arc_blot.position = Vector2(vs.x - 324.0 * s, -8.0 * s)
			_arc_blot.size = Vector2(318.0 * s, 134.0 * s)
			_arc_blot_mat.set_shader_parameter(&"blob_color", Color(0.018, 0.014, 0.010, 0.80))
			_arc_blot_mat.set_shader_parameter(&"rect_size", _arc_blot.size)
			_arc_blot_mat.set_shader_parameter(&"radius_scale", 1.18)
		else:
			var blot_w: float = vs.x * minf(ARC_WIDTH_RATIO + 0.08, 0.94)
			_arc_blot.position = Vector2((vs.x - blot_w) * 0.5, -24.0 * s)
			_arc_blot.size = Vector2(blot_w, 138.0 * s)
			_arc_blot_mat.set_shader_parameter(&"blob_color", Color(0.018, 0.014, 0.010, 0.56))
			_arc_blot_mat.set_shader_parameter(&"rect_size", _arc_blot.size)
			_arc_blot_mat.set_shader_parameter(&"radius_scale", 1.10)

	if _pin_blot != null and _pin_blot_mat != null:
		var sp_alpha: float = _spatial_alpha(vs)
		if sp_alpha > 0.03:
			var leader_dir: float = -1.0 if _screen_pos.x > vs.x * 0.72 else 1.0
			var stem_end: Vector2 = _screen_pos + Vector2(32.0 * s * leader_dir, -26.0 * s)
			var bx: float = (stem_end.x - 16.0 * s) if leader_dir > 0.0 else (stem_end.x - 140.0 * s)
			_pin_blot.visible = true
			_pin_blot.position = Vector2(bx, stem_end.y - 32.0 * s)
			_pin_blot.size = Vector2(156.0 * s, 66.0 * s)
			_pin_blot_mat.set_shader_parameter(&"blob_color", Color(0.018, 0.014, 0.010, 0.56 * sp_alpha))
			_pin_blot_mat.set_shader_parameter(&"rect_size", _pin_blot.size)
		else:
			_pin_blot.visible = false


func _dist_text() -> String:
	return "%.1f KM" % (_distance_m / 1000.0) if _distance_m >= 1000.0 else "%d M" % roundi(_distance_m)


func _cardinal_short(deg_in: float) -> String:
	var d: float = fposmod(deg_in, 360.0)
	var dirs: Array[String] = [
		"N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
		"S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW",
	]
	return dirs[int(floor((d + 11.25) / 22.5)) % 16]


func _display_title_font_and_text(raw: String) -> Dictionary:
	# BlackRock supports uppercase ASCII A-Z + spaces only; fall back cleanly if digits/symbols appear.
	var up: String = raw.to_upper()
	var pure_az: bool = not up.is_empty()
	for i: int in range(up.length()):
		var ch: int = up.unicode_at(i)
		if not ((ch >= 65 and ch <= 90) or ch == 32):
			pure_az = false
			break
	var disp: Font = UiTheme.font_display()
	var mono: Font = UiTheme.font_mono()
	return {
		"font": disp if (pure_az and disp != null) else mono,
		"text": up,
	}


func _on_fg_draw() -> void:
	if _fg == null or size.x < 64.0 or size.y < 64.0:
		return
	var disp: Font = UiTheme.font_display()
	var mono: Font = UiTheme.font_mono()
	var bold: Font = UiTheme.font_body_bold()
	if disp == null or mono == null or bold == null:
		return

	if _hover_mode:
		_draw_hover_azimuth_dial(_fg, disp, mono, bold)
	else:
		_draw_sextant_arc(_fg, disp, mono, bold)

	var sp_alpha: float = _spatial_alpha(size)
	if sp_alpha > 0.03:
		_draw_spatial_beacon(_fg, bold, sp_alpha)


# =============================================================================
# ON_FOOT — 80%-wide shallow curved Chronometer Sextant Arc (Variant B)
# =============================================================================
func _draw_sextant_arc(c: Control, disp: Font, mono: Font, bold: Font) -> void:
	var s: float = _ui_scale()
	var vw: float = size.x
	var cx: float = vw * 0.5
	var crown_y: float = ARC_CROWN_Y_BASE * s
	var half_w: float = vw * ARC_WIDTH_RATIO * 0.5
	var sagitta: float = ARC_SAGITTA_BASE * s
	var radius: float = (half_w * half_w + sagitta * sagitta) / (2.0 * sagitta)
	var half_sweep: float = asin(clampf(half_w / radius, 0.01, 0.95))
	var arc_center := Vector2(cx, crown_y + radius)

	# 1. Twin concentric shallow brass & paper horizon curves fading smoothly to 0% at edges
	var segs: int = 72
	for i: int in range(segs):
		var u0: float = -1.0 + 2.0 * float(i) / float(segs)
		var u1: float = -1.0 + 2.0 * float(i + 1) / float(segs)
		var um: float = (u0 + u1) * 0.5
		var fade: float = pow(clampf(1.0 - absf(um), 0.0, 1.0), 1.45)
		if fade < 0.02:
			continue
		var a0: float = -PI * 0.5 + u0 * half_sweep
		var a1: float = -PI * 0.5 + u1 * half_sweep
		var p0: Vector2 = arc_center + Vector2.from_angle(a0) * radius
		var p1: Vector2 = arc_center + Vector2.from_angle(a1) * radius
		var q0: Vector2 = arc_center + Vector2.from_angle(a0) * (radius - 7.5 * s)
		var q1: Vector2 = arc_center + Vector2.from_angle(a1) * (radius - 7.5 * s)
		c.draw_line(p0, p1, Color(COL_SOOT.r, COL_SOOT.g, COL_SOOT.b, 0.80 * fade), 4.0 * s, true)
		c.draw_line(p0, p1, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.78 * fade), 1.5 * s, true)
		c.draw_line(q0, q1, Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.22 * fade), 1.0 * s, true)

	# 2. Scrolling radial ticks (5 / 15 / 45 / 90 deg) + BlackRock cardinals
	var start_deg: int = int(floor((_heading_deg - ARC_FOV_HALF_DEG) / 5.0)) * 5
	var end_deg: int = int(ceil((_heading_deg + ARC_FOV_HALF_DEG) / 5.0)) * 5
	var card_sz: int = roundi(16.0 * s)
	var ic_font_sz: int = roundi(10.0 * s)
	var out_l: int = maxi(3, roundi(4.0 * s))
	var out_s: int = maxi(2, roundi(3.0 * s))

	for deg: int in range(start_deg, end_deg + 1, 5):
		var rel: float = float(deg) - _heading_deg
		var u: float = rel / ARC_FOV_HALF_DEG
		if absf(u) > 1.0:
			continue
		var fade: float = pow(clampf(1.0 - absf(u), 0.0, 1.0), 1.35)
		if fade < 0.04:
			continue
		var ang: float = -PI * 0.5 + u * half_sweep
		var radial := Vector2.from_angle(ang)
		var norm_deg: int = posmod(deg, 360)

		if norm_deg % 90 == 0:
			c.draw_line(arc_center + radial * (radius - 11.0 * s), arc_center + radial * (radius + 4.5 * s), Color(COL_SOOT.r, COL_SOOT.g, COL_SOOT.b, 0.86 * fade), 3.6 * s, true)
			c.draw_line(arc_center + radial * (radius - 10.5 * s), arc_center + radial * (radius + 4.0 * s), Color(COL_BRASS_BRIGHT.r, COL_BRASS_BRIGHT.g, COL_BRASS_BRIGHT.b, 0.94 * fade), 1.7 * s, true)
			var is_n: bool = (norm_deg == 0)
			var c_txt: String = "N" if norm_deg == 0 else ("E" if norm_deg == 90 else ("S" if norm_deg == 180 else "W"))
			var c_sz: Vector2 = disp.get_string_size(c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, card_sz)
			var lbl_pt: Vector2 = arc_center + radial * (radius + 17.5 * s)
			var pos := Vector2(lbl_pt.x - c_sz.x * 0.5, lbl_pt.y + c_sz.y * 0.35)
			var c_col: Color = COL_BRICK if is_n else COL_PAPER
			c.draw_string_outline(disp, pos, c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, card_sz, out_l, Color(COL_SOOT.r, COL_SOOT.g, COL_SOOT.b, 0.92 * fade))
			c.draw_string(disp, pos, c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, card_sz, Color(c_col.r, c_col.g, c_col.b, c_col.a * fade))
		elif norm_deg % 45 == 0:
			c.draw_line(arc_center + radial * (radius - 9.0 * s), arc_center + radial * (radius + 2.5 * s), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.68 * fade), 1.3 * s, true)
			if absf(rel) > 10.0:
				var ic: String = "NE" if norm_deg == 45 else ("SE" if norm_deg == 135 else ("SW" if norm_deg == 225 else "NW"))
				var ic_sz: Vector2 = mono.get_string_size(ic, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ic_font_sz)
				var lbl_pt: Vector2 = arc_center + radial * (radius + 15.0 * s)
				var pos := Vector2(lbl_pt.x - ic_sz.x * 0.5, lbl_pt.y + ic_sz.y * 0.35)
				c.draw_string_outline(mono, pos, ic, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ic_font_sz, out_s, Color(COL_SOOT.r, COL_SOOT.g, COL_SOOT.b, 0.85 * fade))
				c.draw_string(mono, pos, ic, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ic_font_sz, Color(COL_PAPER_MUTED.r, COL_PAPER_MUTED.g, COL_PAPER_MUTED.b, 0.80 * fade))
		elif norm_deg % 15 == 0:
			c.draw_line(arc_center + radial * (radius - 7.5 * s), arc_center + radial * (radius + 1.5 * s), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.50 * fade), 1.2 * s, true)
		else:
			c.draw_line(arc_center + radial * (radius - 4.8 * s), arc_center + radial * radius, Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.25 * fade), 1.0 * s, true)

	# 3. Twin-prong brass vernier crown at 12 o'clock
	c.draw_line(Vector2(cx - 12.0 * s, crown_y - 10.0 * s), Vector2(cx - 3.5 * s, crown_y - 3.0 * s), COL_SOOT, 3.4 * s, true)
	c.draw_line(Vector2(cx + 12.0 * s, crown_y - 10.0 * s), Vector2(cx + 3.5 * s, crown_y - 3.0 * s), COL_SOOT, 3.4 * s, true)
	c.draw_line(Vector2(cx - 12.0 * s, crown_y - 10.0 * s), Vector2(cx - 3.5 * s, crown_y - 3.0 * s), COL_BRASS_BRIGHT, 1.5 * s, true)
	c.draw_line(Vector2(cx + 12.0 * s, crown_y - 10.0 * s), Vector2(cx + 3.5 * s, crown_y - 3.0 * s), COL_BRASS_BRIGHT, 1.5 * s, true)
	c.draw_circle(Vector2(cx, crown_y - 2.0 * s), 2.4 * s, COL_BRASS_BRIGHT)

	# 4. Aged-paper watchmaker diamond gliding along the 80% curved bezel
	var bearing_deg: float = rad_to_deg(_bearing_rad)
	var clamped: bool = absf(bearing_deg) > ARC_FOV_HALF_DEG
	var u_wp: float = clampf(bearing_deg / ARC_FOV_HALF_DEG, -0.94, 0.94)
	var wp_ang: float = -PI * 0.5 + u_wp * half_sweep
	var wp_at: Vector2 = arc_center + Vector2.from_angle(wp_ang) * (radius - 3.6 * s)

	c.draw_circle(wp_at, 13.5 * s, Color(COL_PIN.r, COL_PIN.g, COL_PIN.b, 0.24))
	var ro: float = 8.6 * s
	var ri: float = 5.2 * s
	var d_out := PackedVector2Array([wp_at + Vector2(0.0, -ro), wp_at + Vector2(ro, 0.0), wp_at + Vector2(0.0, ro), wp_at + Vector2(-ro, 0.0)])
	var d_in := PackedVector2Array([wp_at + Vector2(0.0, -ri), wp_at + Vector2(ri, 0.0), wp_at + Vector2(0.0, ri), wp_at + Vector2(-ri, 0.0)])
	c.draw_colored_polygon(d_out, COL_SOOT)
	c.draw_colored_polygon(d_in, COL_PAPER_AGED)
	c.draw_polyline(PackedVector2Array([d_out[0], d_out[1], d_out[2], d_out[3], d_out[0]]), COL_PIN, 2.0 * s, true)
	c.draw_circle(wp_at, 2.0 * s, COL_SOOT)

	if clamped:
		var sgn: float = signf(bearing_deg)
		var tang := Vector2.from_angle(wp_ang + PI * 0.5) * sgn
		var norm_v := Vector2(-tang.y, tang.x)
		for k: int in range(2):
			var base_pt: Vector2 = wp_at + tang * ((13.0 + float(k) * 5.5) * s)
			var chev := PackedVector2Array([
				base_pt - tang * (3.5 * s) - norm_v * (4.2 * s),
				base_pt + tang * (2.5 * s),
				base_pt - tang * (3.5 * s) + norm_v * (4.2 * s),
			])
			c.draw_polyline(chev, COL_SOOT, 3.6 * s, true)
			c.draw_polyline(chev, COL_BRASS_BRIGHT, 1.7 * s, true)

	# 5. Centered editorial telemetry neatly tucked under the crown
	var title_info: Dictionary = _display_title_font_and_text(_label)
	var title_font: Font = title_info["font"] as Font
	var title_txt: String = String(title_info["text"])
	var dist_s: String = _dist_text()
	var strat_s: String = ""
	if _delta_stratum > 0:
		strat_s = "  ▲ %s" % STRATUM_NAMES[_target_stratum]
	elif _delta_stratum < 0:
		strat_s = "  ▼ %s" % STRATUM_NAMES[_target_stratum]

	var t_sz: int = roundi(15.0 * s)
	var st_sz: int = roundi(11.0 * s)
	var name_sz: Vector2 = title_font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, t_sz)
	var dist_sz: Vector2 = bold.get_string_size(dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, t_sz)
	var strat_sz: Vector2 = mono.get_string_size(strat_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, st_sz) if not strat_s.is_empty() else Vector2.ZERO
	var gap: float = 16.0 * s
	var total_w: float = name_sz.x + gap + dist_sz.x + strat_sz.x
	var tx: float = cx - total_w * 0.5
	var ty: float = crown_y + 34.0 * s

	c.draw_line(Vector2(tx - 8.0 * s, ty + 6.5 * s), Vector2(tx + total_w + 8.0 * s, ty + 6.5 * s), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.44), 1.1 * s)
	c.draw_circle(Vector2(cx, ty + 6.5 * s), 2.1 * s, COL_BRASS_BRIGHT)

	c.draw_string_outline(title_font, Vector2(tx, ty), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, t_sz, out_l, COL_SOOT)
	c.draw_string(title_font, Vector2(tx, ty), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, t_sz, COL_PAPER)
	var sep_x: float = tx + name_sz.x + gap * 0.5
	c.draw_line(Vector2(sep_x, ty - 11.0 * s), Vector2(sep_x, ty + 1.0 * s), COL_BRASS, 1.2 * s)
	var dx: float = tx + name_sz.x + gap
	c.draw_string_outline(bold, Vector2(dx, ty), dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, t_sz, out_l, COL_SOOT)
	c.draw_string(bold, Vector2(dx, ty), dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, t_sz, COL_BRASS_BRIGHT)
	if not strat_s.is_empty():
		c.draw_string_outline(mono, Vector2(dx + dist_sz.x, ty - 1.0 * s), strat_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, st_sz, out_s, COL_SOOT)
		c.draw_string(mono, Vector2(dx + dist_sz.x, ty - 1.0 * s), strat_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, st_sz, COL_PIN)

	if absf(bearing_deg) > 8.0:
		var sgn: float = signf(bearing_deg)
		var ax: float = (tx + total_w + 17.0 * s) if sgn > 0.0 else (tx - 17.0 * s)
		var ay: float = ty - 5.0 * s
		var arrow := PackedVector2Array([
			Vector2(ax + sgn * 5.2 * s, ay),
			Vector2(ax - sgn * 2.4 * s, ay - 4.6 * s),
			Vector2(ax - sgn * 1.0 * s, ay),
			Vector2(ax - sgn * 2.4 * s, ay + 4.6 * s),
		])
		c.draw_colored_polygon(arrow, COL_PIN)
		c.draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), COL_SOOT, 1.3 * s, true)


# =============================================================================
# HOVER — Corner Watchmaker Azimuth Dial ("приборная роза", Variant C)
# =============================================================================
func _draw_hover_azimuth_dial(c: Control, _disp: Font, mono: Font, bold: Font) -> void:
	var s: float = _ui_scale()
	var dial_c := Vector2(size.x - 62.0 * s, 58.0 * s)
	var r_out: float = 31.0 * s
	var r_in: float = 23.0 * s
	var out_l: int = maxi(3, roundi(4.0 * s))
	var out_s: int = maxi(2, roundi(3.0 * s))

	c.draw_circle(dial_c, r_out + 2.5 * s, Color(COL_SOOT.r, COL_SOOT.g, COL_SOOT.b, 0.88))
	c.draw_arc(dial_c, r_out, 0.0, TAU, 64, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.78), 1.5 * s, true)
	c.draw_arc(dial_c, r_in, 0.0, TAU, 48, Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.18), 1.0 * s, true)

	# 36 rotating bezel ticks locked to true world North
	var north_rel_rad: float = -deg_to_rad(_heading_deg)
	for i: int in range(36):
		var a: float = -PI * 0.5 + north_rel_rad + TAU * float(i) / 36.0
		var dir := Vector2.from_angle(a)
		if i == 0:
			var tip: Vector2 = dial_c + dir * (r_out - 0.5 * s)
			var base_c: Vector2 = dial_c + dir * (r_in - 1.5 * s)
			var perp := Vector2(-dir.y, dir.x)
			c.draw_colored_polygon(PackedVector2Array([tip, base_c + perp * (4.2 * s), base_c - perp * (4.2 * s)]), COL_BRICK)
		elif i % 9 == 0:
			c.draw_line(dial_c + dir * (r_in + 0.5 * s), dial_c + dir * (r_out - 1.0 * s), COL_BRASS, 1.6 * s, true)
		elif i % 3 == 0:
			c.draw_line(dial_c + dir * (r_out - 6.0 * s), dial_c + dir * (r_out - 1.2 * s), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.52), 1.1 * s, true)
		else:
			c.draw_line(dial_c + dir * (r_out - 3.5 * s), dial_c + dir * (r_out - 1.2 * s), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.25), 1.0 * s, true)

	# Fixed 12-o'clock nose lubber triangle
	var lubber := PackedVector2Array([
		dial_c + Vector2(0.0, -r_out - 4.5 * s),
		dial_c + Vector2(-3.6 * s, -r_out - 9.5 * s),
		dial_c + Vector2(3.6 * s, -r_out - 9.5 * s),
	])
	c.draw_colored_polygon(lubber, COL_PAPER)
	c.draw_polyline(PackedVector2Array([lubber[0], lubber[1], lubber[2], lubber[0]]), COL_SOOT, 1.2 * s, true)

	# Tapered brass bearing hand + orbiting outer diamond
	var wp_ang: float = -PI * 0.5 + _bearing_rad
	var wp_dir := Vector2.from_angle(wp_ang)
	var wp_perp := Vector2(-wp_dir.y, wp_dir.x)
	var needle := PackedVector2Array([
		dial_c + wp_dir * (r_in - 1.5 * s),
		dial_c + wp_perp * (3.0 * s),
		dial_c - wp_dir * (7.0 * s),
		dial_c - wp_perp * (3.0 * s),
	])
	c.draw_colored_polygon(needle, COL_PIN)
	c.draw_polyline(PackedVector2Array([needle[0], needle[1], needle[2], needle[3], needle[0]]), COL_SOOT, 1.3 * s, true)
	c.draw_circle(dial_c, 4.0 * s, COL_SOOT)
	c.draw_circle(dial_c, 2.5 * s, COL_PAPER_AGED)
	c.draw_circle(dial_c, 1.0 * s, COL_SOOT)

	var rim_pt: Vector2 = dial_c + wp_dir * (r_out + 4.5 * s)
	var rim_tip: Vector2 = dial_c + wp_dir * (r_out + 10.5 * s)
	var rim_poly := PackedVector2Array([rim_tip, rim_pt + wp_perp * (4.5 * s), dial_c + wp_dir * (r_out + 0.5 * s), rim_pt - wp_perp * (4.5 * s)])
	c.draw_colored_polygon(rim_poly, COL_BRASS_BRIGHT)
	c.draw_polyline(PackedVector2Array([rim_poly[0], rim_poly[1], rim_poly[2], rim_poly[3], rim_poly[0]]), COL_SOOT, 1.5 * s, true)

	# Right-aligned editorial telemetry beside dial
	var right_x: float = dial_c.x - r_out - 20.0 * s
	var title_info: Dictionary = _display_title_font_and_text(_label)
	var title_font: Font = title_info["font"] as Font
	var title_txt: String = String(title_info["text"])
	var name_fs: int = roundi(18.0 * s)
	var dist_fs: int = roundi(16.0 * s)
	var tail_fs: int = roundi(13.0 * s)
	var name_sz: Vector2 = title_font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_fs)
	var name_y: float = dial_c.y - 4.0 * s
	c.draw_string_outline(title_font, Vector2(right_x - name_sz.x, name_y), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_fs, out_l, COL_SOOT)
	c.draw_string(title_font, Vector2(right_x - name_sz.x, name_y), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_fs, COL_PAPER)

	var rule_y: float = dial_c.y + 4.0 * s
	var rule_len: float = maxf(name_sz.x + 10.0 * s, 128.0 * s)
	c.draw_line(Vector2(right_x - rule_len, rule_y), Vector2(right_x, rule_y), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.65), 1.2 * s)
	c.draw_circle(Vector2(right_x, rule_y), 2.3 * s, COL_BRASS_BRIGHT)

	var wp_world_deg: float = fposmod(_heading_deg + rad_to_deg(_bearing_rad), 360.0)
	var dist_s: String = _dist_text()
	var tail_s: String = "  ·  %s" % _cardinal_short(wp_world_deg)
	if _delta_stratum > 0:
		tail_s = "  ·  ▲ %s" % STRATUM_NAMES[_target_stratum]
	elif _delta_stratum < 0:
		tail_s = "  ·  ▼ %s" % STRATUM_NAMES[_target_stratum]

	var dist_sz: Vector2 = bold.get_string_size(dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, dist_fs)
	var tail_sz: Vector2 = mono.get_string_size(tail_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tail_fs)
	var line2_y: float = dial_c.y + 23.0 * s
	var line2_x: float = right_x - (dist_sz.x + tail_sz.x)
	c.draw_string_outline(bold, Vector2(line2_x, line2_y), dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, dist_fs, out_l, COL_SOOT)
	c.draw_string(bold, Vector2(line2_x, line2_y), dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, dist_fs, COL_BRASS_BRIGHT)
	c.draw_string_outline(mono, Vector2(line2_x + dist_sz.x, line2_y - 1.0 * s), tail_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tail_fs, out_s, COL_SOOT)
	var tail_col: Color = COL_PIN if _delta_stratum != 0 else Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.84)
	c.draw_string(mono, Vector2(line2_x + dist_sz.x, line2_y - 1.0 * s), tail_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tail_fs, tail_col)


# =============================================================================
# 3D SPATIAL BEACON — Watchmaker Double-Diamond + HoldPrompt Leader (Variant D)
# =============================================================================
func _draw_spatial_beacon(c: Control, bold: Font, alpha: float) -> void:
	var s: float = _ui_scale()
	var anchor: Vector2 = _screen_pos
	var leader_dir: float = -1.0 if anchor.x > size.x * 0.72 else 1.0
	var out_l: int = maxi(3, roundi(4.0 * s))

	var col_soot := Color(COL_SOOT.r, COL_SOOT.g, COL_SOOT.b, COL_SOOT.a * alpha)
	var col_paper := Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, COL_PAPER.a * alpha)
	var col_aged := Color(COL_PAPER_AGED.r, COL_PAPER_AGED.g, COL_PAPER_AGED.b, alpha)
	var col_brass := Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, COL_BRASS.a * alpha)
	var col_bright := Color(COL_BRASS_BRIGHT.r, COL_BRASS_BRIGHT.g, COL_BRASS_BRIGHT.b, alpha)
	var col_pin := Color(COL_PIN.r, COL_PIN.g, COL_PIN.b, alpha)

	c.draw_circle(anchor, 18.0 * s, Color(COL_PIN.r, COL_PIN.g, COL_PIN.b, 0.15 * alpha))
	c.draw_arc(anchor, 14.5 * s, 0.0, TAU, 36, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.46 * alpha), 1.1 * s, true)
	for k: int in range(4):
		var d := Vector2.from_angle(TAU * float(k) / 4.0)
		c.draw_line(anchor + d * (12.0 * s), anchor + d * (17.0 * s), col_brass, 1.2 * s, true)

	var ro: float = 9.0 * s
	var ri: float = 5.2 * s
	var d_out := PackedVector2Array([anchor + Vector2(0.0, -ro), anchor + Vector2(ro, 0.0), anchor + Vector2(0.0, ro), anchor + Vector2(-ro, 0.0)])
	var d_in := PackedVector2Array([anchor + Vector2(0.0, -ri), anchor + Vector2(ri, 0.0), anchor + Vector2(0.0, ri), anchor + Vector2(-ri, 0.0)])
	c.draw_colored_polygon(d_out, col_soot)
	c.draw_polyline(PackedVector2Array([d_out[0], d_out[1], d_out[2], d_out[3], d_out[0]]), col_pin, 2.0 * s, true)
	c.draw_colored_polygon(d_in, col_aged)
	c.draw_circle(anchor, 1.9 * s, col_soot)

	var title_info: Dictionary = _display_title_font_and_text(_label)
	var title_font: Font = title_info["font"] as Font
	var title_txt: String = String(title_info["text"])
	var name_fs: int = roundi(15.0 * s)
	var dist_fs: int = roundi(14.0 * s)
	var name_sz: Vector2 = title_font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_fs)
	var dist_s: String = _dist_text()
	var dist_sz: Vector2 = bold.get_string_size(dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, dist_fs)
	var rule_w: float = maxf(maxf(name_sz.x, dist_sz.x) + 14.0 * s, 102.0 * s)

	var knee: Vector2 = anchor + Vector2(18.0 * s * leader_dir, -19.0 * s)
	var stem_end: Vector2 = anchor + Vector2(32.0 * s * leader_dir, -26.0 * s)
	var rule_end: Vector2 = stem_end + Vector2(rule_w * leader_dir, 0.0)
	var leader := PackedVector2Array([anchor + Vector2(7.0 * s * leader_dir, -7.0 * s), knee, stem_end, rule_end])
	c.draw_polyline(leader, col_soot, 3.6 * s, true)
	c.draw_polyline(leader, col_brass, 1.4 * s, true)
	c.draw_circle(rule_end, 2.1 * s, col_bright)

	var tx_name: float = (stem_end.x + 5.0 * s) if leader_dir > 0.0 else (stem_end.x - name_sz.x - 5.0 * s)
	var tx_dist: float = (stem_end.x + 5.0 * s) if leader_dir > 0.0 else (stem_end.x - dist_sz.x - 5.0 * s)
	c.draw_string_outline(title_font, Vector2(tx_name, stem_end.y - 6.0 * s), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_fs, out_l, col_soot)
	c.draw_string(title_font, Vector2(tx_name, stem_end.y - 6.0 * s), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_fs, col_paper)
	c.draw_string_outline(bold, Vector2(tx_dist, stem_end.y + 16.0 * s), dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, dist_fs, out_l, col_soot)
	c.draw_string(bold, Vector2(tx_dist, stem_end.y + 16.0 * s), dist_s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, dist_fs, col_bright)

# =============================================================================
# target_contour.gd
# ## RU: Общий словарь отрисовки контура цели: пунктир → уголки → рамка.
#        Чистые статические функции, состояния не знают — рисуют то, что просят.
#        Вынесено из drag_target_button.gd, чтобы паузное меню и барабан
#        главного меню говорили одним визуальным языком из одного файла.
# ## ENG: Shared target-contour drawing vocabulary: dashes → corners → frame.
#         Pure static helpers, stateless. Extracted from drag_target_button.gd
#         so the pause menu and the main-menu drum share one visual language
#         from one file.
#
# Источник рисунка — drag_target_button.gd (этот проект), логика сохранена
# без изменений, вынесена дословно.
# =============================================================================
extends RefCounted
class_name TargetContour


## RU: Пунктирный прямоугольник. dash_offset гонит пунктир по кругу.
static func draw_dashed_rect(
	ci: CanvasItem, r: Rect2, col: Color,
	width: float, dash_length: float, dash_gap: float, dash_offset: float
) -> void:
	var pts: Array[Vector2] = [
		r.position,
		r.position + Vector2(r.size.x, 0.0),
		r.position + r.size,
		r.position + Vector2(0.0, r.size.y),
	]
	for i in 4:
		_dashed_line(ci, pts[i], pts[(i + 1) % 4], col, width, dash_length, dash_gap, dash_offset)


## RU: Уголки. length подрезается, чтобы не сомкнуться на узкой цели.
static func draw_corners(ci: CanvasItem, r: Rect2, col: Color, width: float, length: float) -> void:
	var l: float = minf(length, minf(r.size.x, r.size.y) * 0.45)
	var top_left: Vector2 = r.position
	var top_right: Vector2 = r.position + Vector2(r.size.x, 0.0)
	var bottom_right: Vector2 = r.position + r.size
	var bottom_left: Vector2 = r.position + Vector2(0.0, r.size.y)

	ci.draw_line(top_left, top_left + Vector2(l, 0.0), col, width)
	ci.draw_line(top_left, top_left + Vector2(0.0, l), col, width)
	ci.draw_line(top_right, top_right - Vector2(l, 0.0), col, width)
	ci.draw_line(top_right, top_right + Vector2(0.0, l), col, width)
	ci.draw_line(bottom_right, bottom_right - Vector2(l, 0.0), col, width)
	ci.draw_line(bottom_right, bottom_right - Vector2(0.0, l), col, width)
	ci.draw_line(bottom_left, bottom_left + Vector2(l, 0.0), col, width)
	ci.draw_line(bottom_left, bottom_left - Vector2(0.0, l), col, width)


## RU: Сплошная рамка с лёгкой заливкой — состояние «попали».
static func draw_frame(ci: CanvasItem, r: Rect2, col: Color, width: float) -> void:
	ci.draw_rect(r, col, false, width)
	ci.draw_rect(r, Color(col.r, col.g, col.b, 0.12), true)


## AAA noir button plate: deep soot backing, warm accent wash, clipped diagonal
## specular sheen sweep, tactile left spine, and crisp outer hairline.
static func draw_aaa_plate(
	ci: CanvasItem,
	r: Rect2,
	accent: Color,
	energy: float,
	sheen_t: float,
	bg_alpha: float = 0.88
) -> void:
	var e: float = clampf(energy, 0.0, 1.0)
	ci.draw_rect(r, Color(0.022, 0.018, 0.014, bg_alpha), true)
	ci.draw_rect(r, Color(accent.r, accent.g, accent.b, lerpf(0.055, 0.15, e)), true)

	# Clipped diagonal brass sheen sweep across the plate surface.
	if sheen_t >= 0.0 and sheen_t <= 1.0:
		var sx: float = lerpf(r.position.x - 24.0, r.end.x + 48.0, sheen_t)
		var x_tl: float = clampf(sx - 18.0, r.position.x, r.end.x)
		var x_tr: float = clampf(sx + 16.0, r.position.x, r.end.x)
		var x_br: float = clampf(sx - 8.0, r.position.x, r.end.x)
		var x_bl: float = clampf(sx - 42.0, r.position.x, r.end.x)
		if x_tr > x_tl + 0.5 or x_br > x_bl + 0.5:
			var sheen := PackedVector2Array([
				Vector2(x_tl, r.position.y),
				Vector2(x_tr, r.position.y),
				Vector2(x_br, r.end.y),
				Vector2(x_bl, r.end.y),
			])
			var fade: float = sin(sheen_t * PI)
			ci.draw_colored_polygon(
				sheen,
				Color(minf(accent.r + 0.12, 1.0), minf(accent.g + 0.14, 1.0), minf(accent.b + 0.18, 1.0), fade * lerpf(0.07, 0.14, e))
			)

	# Tactile left spine + fine outer frame.
	var spine_w: float = lerpf(2.8, 3.8, e)
	ci.draw_rect(Rect2(r.position.x, r.position.y, spine_w, r.size.y), Color(accent.r, accent.g, accent.b, lerpf(0.76, 1.0, e)), true)
	ci.draw_rect(r, Color(accent.r, accent.g, accent.b, lerpf(0.22, 0.46, e)), false, 1.2)


## Kinetic brass-bone tracer comet shooting along a path from handle -> target.
static func draw_kinetic_tracer(
	ci: CanvasItem,
	from: Vector2,
	to: Vector2,
	accent: Color,
	bright: Color,
	progress: float,
	tail_px: float = 105.0,
	energy: float = 1.0
) -> void:
	if progress < 0.0 or progress > 1.0:
		return
	var delta: Vector2 = to - from
	var total_len: float = delta.length()
	if total_len < 12.0:
		return
	var dir: Vector2 = delta / total_len
	var perp := Vector2(-dir.y, dir.x)
	var head_dist: float = lerpf(0.0, total_len, progress)
	var eff_tail: float = minf(tail_px, total_len * 0.62)
	var alpha_env: float = clampf(minf(progress * 6.0, (1.0 - progress) * 8.0 + 0.35), 0.0, 1.0) * energy

	var steps: int = 16
	for s: int in steps:
		var u0: float = float(s) / float(steps)
		var u1: float = float(s + 1) / float(steps)
		var d0: float = maxf(0.0, head_dist - eff_tail * (1.0 - u0))
		var d1: float = maxf(0.0, head_dist - eff_tail * (1.0 - u1))
		if d1 <= d0 + 0.2:
			continue
		var p0: Vector2 = from + dir * d0
		var p1: Vector2 = from + dir * d1
		var a: float = pow(u1, 1.8) * 0.92 * alpha_env
		var w: float = lerpf(1.1, 3.6, u1)
		var seg_col: Color = accent.lerp(bright, u1)
		ci.draw_line(p0, p1, Color(seg_col.r, seg_col.g, seg_col.b, a * 0.28), w + 5.0, true)
		ci.draw_line(p0, p1, Color(seg_col.r, seg_col.g, seg_col.b, a), w, true)

	var head: Vector2 = from + dir * head_dist
	ci.draw_circle(head, 9.5, Color(bright.r, bright.g, bright.b, 0.24 * alpha_env))
	ci.draw_circle(head, 3.4, Color(1.0, 0.97, 0.88, alpha_env))
	ci.draw_polyline(
		PackedVector2Array([
			head - dir * 5.5 - perp * 5.2,
			head + dir * 3.2,
			head - dir * 5.5 + perp * 5.2,
		]),
		Color(bright.r, bright.g, bright.b, alpha_env),
		1.9,
		true
	)


## Subtle dashed quadratic Bézier guide curve from handle toward a secondary target.
static func draw_ghost_curve(
	ci: CanvasItem,
	from: Vector2,
	to: Vector2,
	col: Color,
	segments: int = 16
) -> void:
	if col.a <= 0.01:
		return
	var ctrl := Vector2(lerpf(from.x, to.x, 0.55), from.y)
	var prev: Vector2 = from
	for i: int in range(1, segments + 1):
		var t: float = float(i) / float(segments)
		var p: Vector2 = from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t)
		if i % 2 == 1:
			ci.draw_line(prev, p, col, 1.1, true)
		prev = p


static func _dashed_line(
	ci: CanvasItem, from: Vector2, to: Vector2, col: Color,
	width: float, dash_length: float, dash_gap: float, dash_offset: float
) -> void:
	var total: float = from.distance_to(to)
	var dir: Vector2 = (to - from).normalized()
	var step: float = dash_length + dash_gap
	var t: float = -dash_offset
	while t < total:
		var a: float = maxf(t, 0.0)
		var b: float = minf(t + dash_length, total)
		if b > a:
			ci.draw_line(from + dir * a, from + dir * b, col, width)
		t += step

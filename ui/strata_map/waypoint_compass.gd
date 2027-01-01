# =============================================================================
# waypoint_compass.gd — Quiet top-center brass bearing cue for the Strata Map
# custom waypoint (docs/visual_language.md §10: no box, no cyan, hairline + pip).
#
# Owned by StrataMapAtlas so it adds zero autoloads and zero world.tscn changes.
# Hidden automatically when no waypoint is active, while any UI overlay or menu
# is open, or when the player is dead.
# =============================================================================
class_name WaypointCompass
extends Control

const COL_SOOT := Color(0.018, 0.014, 0.010, 0.94)
const COL_PAPER := Color(0.96, 0.91, 0.80, 0.96)
const COL_HAIRLINE := Color(0.94, 0.89, 0.78, 0.48)
const COL_BRASS := Color(0.86, 0.72, 0.42, 0.96)
const COL_BRASS_BRIGHT := Color(0.98, 0.88, 0.62, 1.0)
const COL_PIN := Color(0.96, 0.68, 0.30, 0.98)

const STRATUM_NAMES: Array[String] = ["DOGGERLAND", "MANIFOLD", "GLARE"]
const TRACK_HALF_PX: float = 152.0

var _bearing_rad: float = 0.0
var _distance_m: float = 0.0
var _label: String = "PIN"
var _delta_stratum: int = 0
var _target_stratum: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -220.0
	offset_right = 220.0
	offset_top = 24.0
	offset_bottom = 84.0
	visible = false


func update_bearing(bearing_rad: float, distance_m: float, label: String, player_stratum: int, target_stratum: int) -> void:
	_bearing_rad = bearing_rad
	_distance_m = maxf(distance_m, 0.0)
	_label = label if not label.is_empty() else "PIN"
	_target_stratum = clampi(target_stratum, 0, 2)
	_delta_stratum = _target_stratum - clampi(player_stratum, 0, 2)
	queue_redraw()


func _draw() -> void:
	if size.x < 40.0 or size.y < 20.0:
		return
	var mono: Font = UiTheme.font_mono()
	if mono == null:
		return

	var cx: float = size.x * 0.5
	var y_line: float = 14.0

	# Minimal drafting hairline + center facing tick with soot under-stroke for contrast over any sky or facade
	draw_line(Vector2(cx - TRACK_HALF_PX - 2.0, y_line), Vector2(cx + TRACK_HALF_PX + 2.0, y_line), COL_SOOT, 4.0)
	draw_line(Vector2(cx, y_line - 6.0), Vector2(cx, y_line + 6.0), COL_SOOT, 3.6)
	draw_line(Vector2(cx - TRACK_HALF_PX, y_line), Vector2(cx + TRACK_HALF_PX, y_line), COL_HAIRLINE, 1.6)
	draw_line(Vector2(cx, y_line - 5.0), Vector2(cx, y_line + 5.0), Color(0.94, 0.89, 0.78, 0.74), 1.6)
	draw_line(Vector2(cx - TRACK_HALF_PX, y_line - 3.5), Vector2(cx - TRACK_HALF_PX, y_line + 3.5), COL_HAIRLINE, 1.4)
	draw_line(Vector2(cx + TRACK_HALF_PX, y_line - 3.5), Vector2(cx + TRACK_HALF_PX, y_line + 3.5), COL_HAIRLINE, 1.4)

	# Signed bearing maps [-100 deg, +100 deg] across the hairline; behind-player clamps to edge.
	var norm: float = clampf(_bearing_rad / (PI * 0.55), -1.0, 1.0)
	var px: float = cx + norm * TRACK_HALF_PX
	var pin_at := Vector2(px, y_line)

	draw_circle(pin_at, 10.5, Color(0.96, 0.68, 0.30, 0.22))
	var r: float = 6.5
	var poly := PackedVector2Array([
		pin_at + Vector2(0.0, -r),
		pin_at + Vector2(r, 0.0),
		pin_at + Vector2(0.0, r),
		pin_at + Vector2(-r, 0.0),
	])
	draw_colored_polygon(poly, COL_PIN)
	draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), COL_SOOT, 2.0, true)
	draw_circle(pin_at, 1.8, COL_SOOT)

	# Compact distance & stratum cue directly beneath the hairline
	var dist_txt: String = "%.1f KM" % (_distance_m / 1000.0) if _distance_m >= 1000.0 else "%d M" % roundi(_distance_m)
	var text: String = "%s  ·  %s" % [_label, dist_txt]
	if _delta_stratum > 0:
		text += "  ·  ▲ %s" % STRATUM_NAMES[_target_stratum]
	elif _delta_stratum < 0:
		text += "  ·  ▼ %s" % STRATUM_NAMES[_target_stratum]

	var font_sz: int = 15
	var sz: Vector2 = mono.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_sz)
	var tx: float = cx - sz.x * 0.5
	var ty: float = y_line + 25.0
	draw_string_outline(mono, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_sz, 5, COL_SOOT)
	draw_string(mono, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_sz, COL_PAPER if _delta_stratum == 0 else COL_BRASS_BRIGHT)

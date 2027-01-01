# =============================================================================
# strata_profile_rail.gd — Vertical 0–4000 m altitude cross-section rail on the
# right edge of the Strata Map Atlas ([M]).
#
# Shows the three atmospheric strata (Doggerland, Manifold, Glare), both fog
# inversion decks (1000 m & 2500 m), and a live warm-brass altitude tick for
# the player. Clicking any band switches the active map stratum.
# =============================================================================
class_name StrataProfileRail
extends Control

signal stratum_selected(level: int)

const MAX_ALT_M: float = 4000.0
const LOWER_DECK_M: float = 1000.0
const UPPER_DECK_M: float = 2500.0

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.90)
const COL_PAPER_MUTED := Color(0.84, 0.79, 0.69, 0.48)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.98, 0.88, 0.62, 1.0)
const COL_BRICK := Color(0.90, 0.30, 0.22, 0.98)
const COL_PIN := Color(0.96, 0.68, 0.30, 0.98)
const COL_DECK := Color(0.94, 0.89, 0.78, 0.24)
const COL_SPINE := Color(0.94, 0.89, 0.78, 0.20)

var selected_stratum: int = 0
var player_altitude_m: float = 90.0
var wanted_prices: Array[int] = [0, 0, 0]
var eye_is_shut: bool = false
var waypoint_active: bool = false
var waypoint_stratum: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_state(
		selected: int,
		altitude_m: float,
		prices: Array[int] = [],
		eye_shut: bool = false,
		wp_active: bool = false,
		wp_stratum: int = 0
) -> void:
	selected_stratum = clampi(selected, 0, 2)
	player_altitude_m = clampf(altitude_m, 0.0, MAX_ALT_M)
	if prices.size() == 3:
		wanted_prices = [prices[0], prices[1], prices[2]]
	else:
		wanted_prices = [0, 0, 0]
	eye_is_shut = eye_shut
	waypoint_active = wp_active
	waypoint_stratum = clampi(wp_stratum, 0, 2)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var alt: float = _y_to_alt(mb.position.y)
			var picked: int = 2 if alt >= UPPER_DECK_M else (1 if alt >= LOWER_DECK_M else 0)
			stratum_selected.emit(picked)
			accept_event()


func _alt_to_y(alt_m: float) -> float:
	var pad_top: float = 18.0
	var pad_bot: float = 18.0
	var span: float = maxf(size.y - pad_top - pad_bot, 10.0)
	var t: float = clampf(alt_m / MAX_ALT_M, 0.0, 1.0)
	return pad_top + span * (1.0 - t)


func _y_to_alt(py: float) -> float:
	var pad_top: float = 18.0
	var pad_bot: float = 18.0
	var span: float = maxf(size.y - pad_top - pad_bot, 10.0)
	var t: float = 1.0 - clampf((py - pad_top) / span, 0.0, 1.0)
	return t * MAX_ALT_M


func _draw() -> void:
	if size.x < 10.0 or size.y < 40.0:
		return
	var mono: Font = UiTheme.font_mono()
	var num_font: Font = UiTheme.font_body_bold()
	if mono == null:
		return

	var spine_x: float = 14.0
	var y_top: float = _alt_to_y(MAX_ALT_M)
	var y_bot: float = _alt_to_y(0.0)
	var y_upper: float = _alt_to_y(UPPER_DECK_M)
	var y_lower: float = _alt_to_y(LOWER_DECK_M)

	# Vertical spine hairline
	draw_line(Vector2(spine_x, y_top), Vector2(spine_x, y_bot), COL_SPINE, 1.4)

	# Active stratum brass bracket along the spine
	var band_y0: float = y_lower if selected_stratum == 0 else (y_upper if selected_stratum == 1 else y_top)
	var band_y1: float = y_bot if selected_stratum == 0 else (y_lower if selected_stratum == 1 else y_upper)
	draw_line(Vector2(spine_x, band_y0 + 3.0), Vector2(spine_x, band_y1 - 3.0), COL_BRASS, 3.0)

	# Fog inversion deck dividers (1000 m and 2500 m)
	for deck_y: float in [y_upper, y_lower]:
		draw_dashed_line(Vector2(spine_x - 4.0, deck_y), Vector2(size.x - 4.0, deck_y), COL_DECK, 1.2, 4.0)

	# Stratum band titles + live OnAir heat / eye refusal cue
	var bands: Array[Dictionary] = [
		{"level": 2, "name": "GLARE", "alt": "2.5-4 KM", "mid": (y_top + y_upper) * 0.5},
		{"level": 1, "name": "MANIFOLD", "alt": "1-2.5 KM", "mid": (y_upper + y_lower) * 0.5},
		{"level": 0, "name": "DOGGER", "alt": "0-1 KM", "mid": (y_lower + y_bot) * 0.5},
	]
	for b: Dictionary in bands:
		var lvl: int = int(b["level"])
		var active: bool = lvl == selected_stratum
		var col: Color = COL_BRASS_BRIGHT if active else COL_PAPER_MUTED
		var mid_y: float = float(b["mid"])
		draw_string(mono, Vector2(spine_x + 9.0, mid_y - 2.0), String(b["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, col)
		var sf: Font = num_font if num_font != null else mono
		draw_string(sf, Vector2(spine_x + 9.0, mid_y + 13.0), String(b["alt"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, COL_PAPER_MUTED)

		var price: int = wanted_prices[lvl] if lvl < wanted_prices.size() else 0
		var shut_here: bool = eye_is_shut and lvl > 0
		if price > 0 or shut_here:
			var alert_txt: String = "ON AIR %d" % price if price > 0 else "EYE SHUT"
			draw_circle(Vector2(spine_x + 12.0, mid_y + 24.0), 2.8, COL_BRICK)
			draw_string(mono, Vector2(spine_x + 18.0, mid_y + 28.0), alert_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, COL_BRICK)

		if waypoint_active and lvl == waypoint_stratum:
			var wp_at := Vector2(size.x - 10.0, mid_y - 5.0)
			var r: float = 4.6
			var wp_poly := PackedVector2Array([
				wp_at + Vector2(0.0, -r),
				wp_at + Vector2(r, 0.0),
				wp_at + Vector2(0.0, r),
				wp_at + Vector2(-r, 0.0),
			])
			draw_colored_polygon(wp_poly, COL_PIN)
			draw_polyline(PackedVector2Array([wp_poly[0], wp_poly[1], wp_poly[2], wp_poly[3], wp_poly[0]]), Color(0.018, 0.014, 0.010, 0.95), 1.4, true)

	# Live player elevation needle
	var py: float = _alt_to_y(player_altitude_m)
	var tri := PackedVector2Array([
		Vector2(spine_x - 2.0, py),
		Vector2(spine_x - 9.0, py - 4.5),
		Vector2(spine_x - 9.0, py + 4.5),
	])
	draw_colored_polygon(tri, COL_BRASS_BRIGHT)
	draw_line(Vector2(spine_x - 2.0, py), Vector2(spine_x + 7.0, py), COL_BRASS_BRIGHT, 1.6)

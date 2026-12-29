# =============================================================================
# strata_map_canvas.gd — StrataMapCanvas: crisp 10x10 km Doggerland schematic.
#
# Draws the 10 km world border, 3.5 km island footprint, metro ring guides,
# key landmarks (Caldera 01, Weta Podium 164, Relay Three, Maruyama), and the
# player's live XZ position & heading on the Pause Hub's STRATA MAP tab.
# =============================================================================
class_name StrataMapCanvas
extends Control

var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var has_player: bool = false


func update_player(pos: Vector3, yaw: float) -> void:
	player_pos = pos
	player_yaw = yaw
	has_player = true
	queue_redraw()


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(r, UiTheme.INK_PANEL, true)
	draw_rect(r, UiTheme.INK_EDGE, false, 1.5)

	var pad: float = 28.0
	var side: float = minf(size.x, size.y) - pad * 2.0
	if side <= 20.0:
		return
	var map_origin := Vector2((size.x - side) * 0.5, (size.y - side) * 0.5)
	var world_half: float = WorldSystems.WORLD_ZONE_SIZE.x * 0.5
	var scale_px: float = side / WorldSystems.WORLD_ZONE_SIZE.x

	# 10 km Sea Shelf grid
	draw_rect(Rect2(map_origin, Vector2(side, side)), Color(0.06, 0.08, 0.10, 0.9), true)
	for g: int in 5:
		var t: float = float(g) / 4.0
		var gx: float = map_origin.x + side * t
		var gy: float = map_origin.y + side * t
		draw_line(Vector2(gx, map_origin.y), Vector2(gx, map_origin.y + side), Color(1, 1, 1, 0.06), 1.0)
		draw_line(Vector2(map_origin.x, gy), Vector2(map_origin.x + side, gy), Color(1, 1, 1, 0.06), 1.0)
	draw_rect(Rect2(map_origin, Vector2(side, side)), UiTheme.INK_EDGE_SOFT, false, 1.0)

	var map_center: Vector2 = map_origin + Vector2(side * 0.5, side * 0.5)

	# Island extent (~3500 m)
	var island_px: float = WorldSystems.ISLAND_EXTENT_M * scale_px
	draw_rect(
		Rect2(map_center - Vector2(island_px * 0.5, island_px * 0.5), Vector2(island_px, island_px)),
		Color(0.12, 0.15, 0.18, 0.85),
		true
	)
	draw_rect(
		Rect2(map_center - Vector2(island_px * 0.5, island_px * 0.5), Vector2(island_px, island_px)),
		Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.35),
		false,
		1.0
	)

	# Transit loop rings (M1/M3/M5 aesthetic guides)
	draw_arc(map_center, 850.0 * scale_px, 0.0, TAU, 48, Color(UiTheme.AMBER.r, UiTheme.AMBER.g, UiTheme.AMBER.b, 0.40), 1.2)
	draw_arc(map_center, 1650.0 * scale_px, 0.0, TAU, 64, Color(UiTheme.CYAN.r, UiTheme.CYAN.g, UiTheme.CYAN.b, 0.35), 1.2)

	var font: Font = UiTheme.font_mono()
	var to_px := func(world_xz: Vector2) -> Vector2:
		return map_center + Vector2(world_xz.x / world_half, world_xz.y / world_half) * (side * 0.5)

	var landmarks: Array[Array] = [
		["CALDERA 01", Vector2(0.0, 0.0), UiTheme.AMBER],
		["ICE 164 (WETA)", Vector2(222.04, -1682.23), UiTheme.TEXT_PRIMARY],
		["RELAY THREE", Vector2(1535.72, 285.38), UiTheme.TEXT_PRIMARY],
		["MARUYAMA", Vector2(-380.0, -420.0), UiTheme.TEXT_MUTED],
	]
	for lm: Array in landmarks:
		var pt: Vector2 = to_px.call(lm[1])
		var col: Color = lm[2]
		draw_circle(pt, 3.5, col)
		if font != null:
			draw_string(font, pt + Vector2(7.0, 4.0), String(lm[0]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, col)

	# Live player dot
	if has_player:
		var pp: Vector2 = to_px.call(Vector2(player_pos.x, player_pos.z))
		draw_circle(pp, 6.0, UiTheme.CYAN)
		draw_circle(pp, 10.0, Color(UiTheme.CYAN.r, UiTheme.CYAN.g, UiTheme.CYAN.b, 0.35))
		var fwd := Vector2(sin(player_yaw), cos(player_yaw))
		draw_line(pp, pp - fwd * 14.0, UiTheme.TEXT_PRIMARY, 2.0)
		if font != null:
			draw_string(font, pp + Vector2(10.0, -8.0), "YOU (+%dm)" % roundi(player_pos.y), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, UiTheme.CYAN)

# =============================================================================
# save_dossier_card.gd — Featured Save Run Dossier Card for the Main Menu.
#
# Renders the currently selected run slot (RUN I–III) as a tactile comic-noir
# dossier plate: 16:9 sleep screenshot thumbnail (from user://saves/slot_<N>.jpg)
# with stratum stamp on the left, live IrisRecords holder name / day / clock /
# credit / coupons / incidents / integrity badge on the right, and AAA hover
# sheen + corner brackets. Clicking an occupied card emits `activated`.
# =============================================================================
extends Control
class_name SaveDossierCard

signal activated

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.98)
const COL_PAPER_SOFT := Color(0.86, 0.81, 0.71, 0.88)
const COL_PAPER_DIM := Color(0.84, 0.79, 0.69, 0.46)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.98, 0.89, 0.64, 1.0)
const COL_BRICK := Color(0.90, 0.30, 0.22, 1.0)
const COL_VERIFIED := Color(0.62, 0.84, 0.68, 0.90)

enum State { EMPTY, OCCUPIED, CORRUPT }

var _state: int = State.EMPTY
var _slot: int = 0
var _thumbnail: Texture2D = null
var _holder: String = "SYD FORTUNE"
var _day_time: String = "DAY 1  ·  08:00"
var _stratum: String = "DOGGERLAND"
var _meta: String = ""
var _from_backup: bool = false
var _eye_shut: bool = false
var _on_air: bool = false

var _hovered: bool = false
var _hover_mix: float = 0.0
var _sheen_t: float = 1.4


func _ready() -> void:
	custom_minimum_size = Vector2(448.0, 136.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	set_process(false)


func set_slot_state(slot: int, info: Dictionary, thumbnail: Texture2D = null) -> void:
	_slot = slot
	_thumbnail = thumbnail
	_from_backup = false
	_eye_shut = false
	_on_air = false
	_sheen_t = 0.0

	if not bool(info.get("exists", false)):
		_state = State.EMPTY
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	elif not bool(info.get("ok", false)):
		_state = State.CORRUPT
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		_state = State.OCCUPIED
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_from_backup = bool(info.get("from_backup", false))
		var payload: Dictionary = info.get("payload", {})
		var summary: Dictionary = SaveSystem.summarize_slot_payload(payload)
		_holder = String(summary.get("holder", "SYD FORTUNE")).to_upper()
		var day: int = int(summary.get("day", 1))
		var hh: int = int(summary.get("hour", 8))
		var mm: int = int(summary.get("minute", 0))
		_day_time = "DAY %d  ·  %02d:%02d" % [day, hh, mm]
		_stratum = String(summary.get("stratum", "DOGGERLAND"))
		_eye_shut = bool(summary.get("eye_shut", false))
		_on_air = bool(summary.get("on_air", false))

		var credit: int = int(summary.get("credit", 0))
		var coupons: int = int(summary.get("coupons", 0))
		var incidents: int = int(summary.get("incidents", 0))
		var eye_part: String = "EYE SHUT" if _eye_shut else "%d EYE" % credit
		var tail_part: String = "ON AIR" if _on_air else "%d INC." % incidents
		_meta = "%s  ·  %d COUPONS  ·  %s" % [eye_part, coupons, tail_part]

	set_process(true)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _state != State.OCCUPIED:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			SoundSystems.play(&"menu_tick")
			activated.emit()
			accept_event()


func _on_mouse_entered() -> void:
	_hovered = true
	if _state == State.OCCUPIED:
		_sheen_t = 0.0
		SoundSystems.play(&"menu_tick")
	set_process(true)
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	set_process(true)


func _process(delta: float) -> void:
	var target: float = 1.0 if (_hovered and _state == State.OCCUPIED) else 0.0
	_hover_mix = lerpf(_hover_mix, target, minf(1.0, delta * 12.0))
	if _sheen_t <= 1.15:
		_sheen_t += delta * 1.9
	if absf(_hover_mix - target) <= 0.006 and _sheen_t > 1.15:
		_hover_mix = target
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var is_corrupt: bool = (_state == State.CORRUPT)
	var accent: Color = COL_BRICK if is_corrupt else COL_BRASS.lerp(COL_BRASS_BRIGHT, _hover_mix)

	# 1. AAA dark ink dossier plate + warm accent wash + diagonal sheen + left spine.
	TargetContour.draw_aaa_plate(
		self,
		r,
		accent,
		0.18 + _hover_mix * 0.72 if _state == State.OCCUPIED else 0.10,
		_sheen_t if _state != State.EMPTY else 1.4,
		0.90
	)

	# Right-side machined corner brackets.
	var bracket_col := Color(accent.r, accent.g, accent.b, lerpf(0.62, 1.0, _hover_mix))
	var cl: float = 10.0
	draw_line(Vector2(size.x - cl, 0.0), Vector2(size.x, 0.0), bracket_col, 1.6)
	draw_line(Vector2(size.x, 0.0), Vector2(size.x, cl), bracket_col, 1.6)
	draw_line(Vector2(size.x - cl, size.y), Vector2(size.x, size.y), bracket_col, 1.6)
	draw_line(Vector2(size.x, size.y - cl), Vector2(size.x, size.y), bracket_col, 1.6)

	var font_display: Font = UiTheme.font_display()
	var font_mono: Font = UiTheme.font_mono()
	var font_body: Font = UiTheme.font_body()
	if font_display == null or font_mono == null or font_body == null:
		return

	var thumb_rect := Rect2(12.0, 12.0, 186.0, size.y - 24.0)
	var tx: float = thumb_rect.end.x + 16.0
	var max_w: float = maxf(60.0, size.x - tx - 14.0)

	match _state:
		State.EMPTY:
			_draw_empty_thumb(thumb_rect, font_mono)
			draw_string(font_display, Vector2(tx, 38.0), "NEW ARRIVAL", HORIZONTAL_ALIGNMENT_LEFT, max_w, 19, COL_PAPER)
			draw_string(font_body, Vector2(tx, 60.0), "CALDERA 01  ·  DOGGERLAND", HORIZONTAL_ALIGNMENT_LEFT, max_w, 13, COL_BRASS)
			draw_line(Vector2(tx, 70.0), Vector2(size.x - 14.0, 70.0), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.14), 1.0)
			draw_string(font_mono, Vector2(tx, 93.0), "EMPTY RECORD", HORIZONTAL_ALIGNMENT_LEFT, max_w, 11, COL_PAPER_SOFT)
			draw_string(font_mono, Vector2(tx, 113.0), "SLEEP IN A ROOM TO SAVE", HORIZONTAL_ALIGNMENT_LEFT, max_w, 11, COL_PAPER_DIM)
		State.CORRUPT:
			_draw_corrupt_thumb(thumb_rect, font_mono)
			draw_string(font_display, Vector2(tx, 38.0), "CORRUPT RECORD", HORIZONTAL_ALIGNMENT_LEFT, max_w, 19, COL_BRICK)
			draw_string(font_body, Vector2(tx, 60.0), "RUN %s  ·  UNREADABLE" % SaveSystem.slot_label(_slot), HORIZONTAL_ALIGNMENT_LEFT, max_w, 13, COL_PAPER_SOFT)
			draw_line(Vector2(tx, 70.0), Vector2(size.x - 14.0, 70.0), Color(COL_BRICK.r, COL_BRICK.g, COL_BRICK.b, 0.28), 1.0)
			draw_string(font_mono, Vector2(tx, 96.0), "ERASE OR START NEW RUN", HORIZONTAL_ALIGNMENT_LEFT, max_w, 11, COL_PAPER_SOFT)
		State.OCCUPIED:
			_draw_occupied_thumb(thumb_rect, font_mono)
			draw_string(font_display, Vector2(tx, 36.0), _holder, HORIZONTAL_ALIGNMENT_LEFT, max_w, 19, COL_PAPER)
			draw_string(font_body, Vector2(tx, 58.0), _day_time, HORIZONTAL_ALIGNMENT_LEFT, max_w, 14, COL_BRASS_BRIGHT)
			draw_line(Vector2(tx, 68.0), Vector2(size.x - 14.0, 68.0), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.16), 1.0)
			var meta_col: Color = Color(0.95, 0.56, 0.44, 0.96) if (_eye_shut or _on_air) else COL_PAPER_SOFT
			draw_string(font_body, Vector2(tx, 89.0), _meta, HORIZONTAL_ALIGNMENT_LEFT, max_w, 12, meta_col)
			if _from_backup:
				var pill := Rect2(tx, 100.0, 126.0, 20.0)
				draw_rect(pill, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.18), true)
				draw_rect(pill, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.68), false, 1.0)
				draw_string(font_mono, Vector2(tx + 7.0, 114.0), "BACKUP READY", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_BRASS_BRIGHT)
			else:
				draw_string(font_mono, Vector2(tx, 114.0), "LAST SLEEP · VERIFIED", HORIZONTAL_ALIGNMENT_LEFT, max_w, 11, COL_VERIFIED)


func _draw_occupied_thumb(thumb_rect: Rect2, font_mono: Font) -> void:
	if _thumbnail != null:
		draw_texture_rect(_thumbnail, thumb_rect, false, Color(0.94, 0.91, 0.86, 0.98))
	else:
		draw_rect(thumb_rect, Color(0.045, 0.040, 0.034, 0.96), true)
		# Minimal architectural horizon lines for legacy saves without a JPEG thumbnail.
		var mid_y: float = thumb_rect.position.y + thumb_rect.size.y * 0.52
		draw_line(Vector2(thumb_rect.position.x + 10.0, mid_y), Vector2(thumb_rect.end.x - 10.0, mid_y), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.22), 1.0)
		draw_rect(Rect2(thumb_rect.position.x + 22.0, thumb_rect.position.y + 20.0, 28.0, 38.0), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.07), true)
		draw_rect(Rect2(thumb_rect.position.x + 56.0, thumb_rect.position.y + 12.0, 44.0, 46.0), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.09), true)
		draw_rect(Rect2(thumb_rect.position.x + 108.0, thumb_rect.position.y + 26.0, 52.0, 32.0), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.06), true)
		var note := "SLEEP CAPTURE PENDING"
		var nw: float = font_mono.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font_mono, Vector2(thumb_rect.position.x + (thumb_rect.size.x - nw) * 0.5, mid_y + 18.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_PAPER_DIM)

	# Bottom dark translucent stratum stamp band.
	draw_rect(Rect2(thumb_rect.position.x, thumb_rect.end.y - 22.0, thumb_rect.size.x, 22.0), Color(0.015, 0.012, 0.010, 0.84), true)
	draw_string(font_mono, Vector2(thumb_rect.position.x + 7.0, thumb_rect.end.y - 7.0), _stratum, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_BRASS_BRIGHT)
	draw_rect(thumb_rect, Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, lerpf(0.32, 0.58, _hover_mix)), false, 1.2)


func _draw_empty_thumb(thumb_rect: Rect2, font_mono: Font) -> void:
	draw_rect(thumb_rect, Color(0.036, 0.031, 0.026, 0.88), true)
	draw_rect(thumb_rect, Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.16), false, 1.0)
	var cx: float = thumb_rect.get_center().x
	var cy: float = thumb_rect.get_center().y
	draw_arc(Vector2(cx, cy - 6.0), 28.0, 0.0, TAU, 36, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.28), 1.2, true)
	var stamp: String = "RUN %s" % SaveSystem.slot_label(_slot)
	var sw: float = font_mono.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font_mono, Vector2(cx - sw * 0.5, cy - 2.0), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_BRASS)
	var sub := "UNRECORDED"
	var subw: float = font_mono.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(font_mono, Vector2(cx - subw * 0.5, thumb_rect.end.y - 12.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_PAPER_DIM)


func _draw_corrupt_thumb(thumb_rect: Rect2, font_mono: Font) -> void:
	draw_rect(thumb_rect, Color(0.08, 0.022, 0.018, 0.92), true)
	draw_rect(thumb_rect, Color(COL_BRICK.r, COL_BRICK.g, COL_BRICK.b, 0.55), false, 1.2)
	var cx: float = thumb_rect.get_center().x
	var cy: float = thumb_rect.get_center().y
	draw_line(thumb_rect.position + Vector2(18.0, 18.0), thumb_rect.end - Vector2(18.0, 18.0), Color(COL_BRICK.r, COL_BRICK.g, COL_BRICK.b, 0.35), 1.4, true)
	draw_line(Vector2(thumb_rect.end.x - 18.0, thumb_rect.position.y + 18.0), Vector2(thumb_rect.position.x + 18.0, thumb_rect.end.y - 18.0), Color(COL_BRICK.r, COL_BRICK.g, COL_BRICK.b, 0.35), 1.4, true)
	var tag := "DATA FAULT"
	var tw: float = font_mono.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font_mono, Vector2(cx - tw * 0.5, cy + 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_BRICK)

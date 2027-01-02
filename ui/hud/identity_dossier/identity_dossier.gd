# =============================================================================
# identity_dossier.gd — IdentityDossier: unified [X] identity & standing header
# inside PlayerHUD's torn India-ink blot (Variant C).
#
# Hidden during normal combat/traversal so only body & hands speak in a fight.
# Opens for a few seconds on [X] (status_pressed), on world entry, or when
# OnAir / IrisRecords / Pledges / Tips change. Displays:
#   - Holder name (IrisRecords.get_holder() — live after NewEyes) + live green
#     directional needle when Tips points to a door
#   - Standing line (NOBODY LOOKS FOR YOU / NOT KNOWN TO BE YOU / THEY LOOK FOR
#     YOU / THE CITY HAS YOUR NAME, plus BLOOD ON YOU when bloody)
#   - Optional compact notes (Tips, Loans debt, Pledges) only when non-empty
#   - Hairline divider separating identity from body gauges below
# =============================================================================
extends VBoxContainer
class_name IdentityDossier

const SHOWN_FOR: float = 5.0
const BOOT_SHOWN_FOR: float = 3.6
const FADE: float = 0.45

const BONE := Color(0.94, 0.89, 0.78, 1.0)
const BRASS := Color(0.86, 0.72, 0.42, 0.94)
const AMBER := Color(0.95, 0.68, 0.28, 0.98)
const ALERT := Color(0.96, 0.34, 0.26, 1.0)
const NOTE_TINT := Color(0.94, 0.82, 0.78, 0.88)
const RULE_TINT := Color(0.94, 0.89, 0.78, 0.24)
const NEEDLE_GREEN := Color(0.38, 0.92, 0.54, 0.96)

const STANDING_LINES: Dictionary[int, String] = {
	StandingCard.Standing.NOBODY: "NOBODY LOOKS FOR YOU",
	StandingCard.Standing.NOT_LIKE_HIM: "NOT KNOWN TO BE YOU",
	StandingCard.Standing.HIM: "THEY LOOK FOR YOU",
}
const KNOWN_LABELS: Array[String] = ["SOMEBODY", "WHAT WAS IN HAND", "THE CARBINE", "YOUR FACE"]

var _player: Node3D = null
var _on_air: OnAir = null
var _records: IrisRecords = null
var _left: float = 0.0
var _boot_pending: bool = false
var _goal: Vector3 = Vector3.INF
var _note_lines_count: int = 0

var _header_row: HBoxContainer = null
var _name_label: Label = null
var _tip_needle: _TipNeedle = null
var _standing_label: Label = null
var _notes_label: Label = null
var _rule: ColorRect = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 3)
	visible = false

	_header_row = HBoxContainer.new()
	_header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_row.add_theme_constant_override(&"separation", 8)
	add_child(_header_row)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label_style(_name_label, UiTheme.font_display(), 17, BONE)
	_header_row.add_child(_name_label)

	_tip_needle = _TipNeedle.new()
	_tip_needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_needle.custom_minimum_size = Vector2(20.0, 20.0)
	_tip_needle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tip_needle.visible = false
	_header_row.add_child(_tip_needle)

	_standing_label = Label.new()
	_standing_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_label_style(_standing_label, UiTheme.font_body_bold(), 12, BRASS)
	add_child(_standing_label)

	_notes_label = Label.new()
	_notes_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes_label.custom_minimum_size = Vector2(290.0, 0.0)
	_notes_label.visible = false
	UiTheme.apply_label_style(_notes_label, UiTheme.font_mono(), 11, NOTE_TINT)
	add_child(_notes_label)

	_rule = ColorRect.new()
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule.custom_minimum_size = Vector2(260.0, 1.0)
	_rule.color = RULE_TINT
	add_child(_rule)


func bind(player: Node3D) -> void:
	_player = player
	_on_air = get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir
	_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	InputSystems.status_pressed.connect(open)
	if _on_air != null and _on_air.has_signal(&"dossier_changed"):
		_on_air.dossier_changed.connect(open)
	_boot_pending = true


func open(duration: float = SHOWN_FOR) -> void:
	if _player == null:
		return
	refresh()
	_left = maxf(_left, duration)
	modulate.a = 1.0
	visible = true


func get_extra_height() -> int:
	if not visible:
		return 0
	var extra: int = 0
	if _notes_label != null and _notes_label.visible:
		extra += 18 * maxi(_note_lines_count, 1) + 6
	return extra


func refresh() -> void:
	if _player == null:
		return
	var snap: Dictionary = {}
	if _on_air != null and _on_air.has_method(&"get_player_standing"):
		snap = _on_air.get_player_standing()
	var who: StringName = _player.get_actor_id() if _player.has_method(&"get_actor_id") else &"player"
	var holder: String = String(snap.get("holder", ""))
	if holder.is_empty() and _records != null:
		holder = _records.get_holder(who)
	if holder.is_empty():
		holder = "SYD FORTUNE"
	_name_label.text = holder.to_upper()

	var is_shut: bool = bool(snap.get("is_shut", false))
	var is_bloody: bool = bool(snap.get("is_bloody", false))
	var standing: int = int(snap.get("standing", StandingCard.Standing.NOBODY))
	var known: int = int(snap.get("known", 0))
	var hours: float = float(snap.get("hours", 0.0))

	var standing_text: String
	var standing_col: Color
	if is_shut and standing != StandingCard.Standing.HIM:
		standing_text = "THE CITY HAS YOUR NAME"
		standing_col = ALERT
	else:
		standing_text = STANDING_LINES.get(standing, "NOBODY LOOKS FOR YOU")
		if standing != StandingCard.Standing.NOBODY:
			var known_str: String = KNOWN_LABELS[clampi(known, 0, KNOWN_LABELS.size() - 1)]
			standing_text += "  ·  %s  %dH" % [known_str, ceili(hours)]
		standing_col = ALERT if standing == StandingCard.Standing.HIM \
				else (AMBER if standing == StandingCard.Standing.NOT_LIKE_HIM else BRASS)

	if is_bloody:
		standing_text += "  ·  BLOOD ON YOU"
		if standing == StandingCard.Standing.NOBODY and not is_shut:
			standing_col = ALERT

	_standing_label.text = standing_text
	_standing_label.add_theme_color_override(&"font_color", standing_col)

	var notes: PackedStringArray = snap.get("notes", PackedStringArray()) as PackedStringArray
	if notes.is_empty():
		_notes_label.visible = false
		_notes_label.text = ""
		_note_lines_count = 0
	else:
		_notes_label.text = "\n".join(notes)
		_notes_label.visible = true
		_note_lines_count = _notes_label.text.count("\n") + 1

	var goal_val: Variant = snap.get("goal", Vector3.INF)
	_goal = goal_val if goal_val is Vector3 else Vector3.INF
	_tip_needle.visible = _goal.is_finite()


func _process(delta: float) -> void:
	if _boot_pending and _player != null:
		if PlayerState.mode != PlayerState.Mode.MENU and not InputSystems.has_ui_overlay() and not Blackout.is_going_on():
			_boot_pending = false
			open(BOOT_SHOWN_FOR)

	if not visible:
		return

	if _tip_needle.visible and _goal.is_finite() and _player != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var to: Vector3 = _goal - _player.global_position
			var ahead: Vector3 = -cam.global_basis.z
			_tip_needle.angle = Vector2(ahead.x, -ahead.z).angle_to(Vector2(to.x, -to.z))
			_tip_needle.queue_redraw()

	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	if _left <= 0.0:
		visible = false
		_tip_needle.visible = false


class _TipNeedle extends Control:
	var angle: float = 0.0

	func _draw() -> void:
		var center := size * 0.5
		var pts := PackedVector2Array([
			Vector2(0.0, -7.5),
			Vector2(5.2, 6.0),
			Vector2(0.0, 3.2),
			Vector2(-5.2, 6.0),
		])
		var rotated := PackedVector2Array()
		for p in pts:
			rotated.append(center + p.rotated(-angle))
		draw_colored_polygon(rotated, NEEDLE_GREEN)

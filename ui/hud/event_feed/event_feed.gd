# =============================================================================
# event_feed.gd — Compact Blackrock Torn-Ink Action Feed (Bottom-Left).
#
# Follows docs/visual_language.md §10:
# - Pure signal observer (zero new autoloads, zero polling, 0.00 ms idle).
# - Subscribes via on_world_ready() to live player economy, pack, and needs
#   signals (InventoryComponent, IrisRecords, NeedsComponent) so vending buys,
#   QuickWheel snacks, credit charges, pickups, and overweight refusals give
#   crisp in-frame feedback instead of console-only print() lines.
# - Max 3 stacked torn-ink strips; each fades out automatically after 2.8 s.
# =============================================================================
class_name EventFeed
extends Control

enum Tone { BRASS, PAPER, BRICK }

const MAX_ROWS: int = 3
const ROW_HOLD_TIME: float = 2.65
const ROW_IN_TIME: float = 0.18
const ROW_OUT_TIME: float = 0.28

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.96)
const COL_PAPER_SOFT := Color(0.84, 0.79, 0.69, 0.82)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)
const COL_BRICK := Color(0.88, 0.30, 0.22, 0.98)

const BLOT_SHADER: Shader = preload("res://vfx/shaders/hud_ink_blot.gdshader")

@onready var _stack: VBoxContainer = $Anchor/Rows

var _player: Node3D = null
var _player_actor_id: StringName = &""
var _inventory: InventoryComponent = null
var _needs: NeedsComponent = null
var _iris_records: IrisRecords = null

var _last_removed_item: ItemResource = null
var _last_removed_usec: int = 0
var _active_rows: Array[Control] = []
var _suppress_initial: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func on_world_ready(context: WorldContext) -> void:
	if context == null or context.player == null:
		return
	_player = context.player
	if _player.has_method(&"get_actor_id"):
		_player_actor_id = _player.call(&"get_actor_id")
	_inventory = _player.get_node_or_null(^"InventoryComponent") as InventoryComponent
	_needs = _player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	_iris_records = context.get_system(IrisRecords) as IrisRecords
	if _iris_records == null and is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords

	if _inventory != null:
		_inventory.item_added.connect(_on_item_added)
		_inventory.item_removed.connect(_on_item_removed)
		_inventory.add_rejected.connect(_on_add_rejected)
	if _needs != null:
		_needs.ate.connect(_on_ate)
	if _iris_records != null:
		_iris_records.credit_changed.connect(_on_credit_changed)
		_iris_records.lent_changed.connect(_on_lent_changed)

	# Ignore any starter-kit population events fired during world boot frame.
	call_deferred(&"_arm_feed")


func _arm_feed() -> void:
	_suppress_initial = false


func _on_item_added(item: ItemResource, count_total: int) -> void:
	if _suppress_initial or item == null:
		return
	var detail: String = item.display_name.to_upper()
	if count_total > 1:
		detail += "  (×%d)" % count_total
	push_notice("+1 PACK", detail, Tone.PAPER)


func _on_item_removed(item: ItemResource, _count_total: int) -> void:
	if item != null:
		_last_removed_item = item
		_last_removed_usec = Time.get_ticks_usec()


func _on_add_rejected(item: ItemResource, reason: String) -> void:
	if _suppress_initial:
		return
	var tag: String = "OVERWEIGHT" if reason == "overweight" else "REFUSED"
	var detail: String = item.display_name.to_upper() if item != null else "PACK FULL"
	push_notice(tag, detail, Tone.BRICK)


func _on_ate() -> void:
	if _suppress_initial:
		return
	var now_usec: int = Time.get_ticks_usec()
	var item: ItemResource = _last_removed_item if (now_usec - _last_removed_usec) < 350000 else null
	if item != null:
		var effect: String = _consume_effect_tag(item)
		push_notice(effect, item.display_name.to_upper(), Tone.BRASS)
	else:
		push_notice("PROVISION", "CONSUMED", Tone.BRASS)


func _on_credit_changed(identity: StringName, credit: int, by: int) -> void:
	if _suppress_initial or by == 0:
		return
	if _player_actor_id != &"" and identity != _player_actor_id:
		return
	var sign_s: String = "+" if by > 0 else ""
	var tag: String = "EYE %s%d" % [sign_s, by]
	var detail: String = "BALANCE  %d" % credit
	push_notice(tag, detail, Tone.BRASS if by > 0 else Tone.PAPER)


func _on_lent_changed(identity: StringName, left: int, by: int) -> void:
	if _suppress_initial or identity != _player_actor_id:
		return
	push_notice("LENDER %+d" % -by if by < 0 else "BORROWED", "YOU OWE  %d" % left if left > 0 else "YOU OWE NOTHING", Tone.BRICK if left > 0 else Tone.BRASS)


func push_notice(tag: String, detail: String, tone: Tone = Tone.PAPER) -> void:
	if _stack == null:
		return
	visible = true

	while _active_rows.size() >= MAX_ROWS:
		var oldest: Control = _active_rows.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var row: Control = _build_row(tag, detail, tone)
	_stack.add_child(row)
	_active_rows.append(row)

	var mat: ShaderMaterial = row.get_meta(&"ink_mat") as ShaderMaterial
	var content: Control = row.get_meta(&"content") as Control
	if mat != null:
		mat.set_shader_parameter(&"progress", 0.0)
	if content != null:
		content.modulate.a = 0.0
		content.position.x = -12.0

	var tw: Tween = row.create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if mat != null:
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), 0.0, 1.0, ROW_IN_TIME)
	if content != null:
		tw.parallel().tween_property(content, "modulate:a", 1.0, ROW_IN_TIME)
		tw.parallel().tween_property(content, "position:x", 0.0, ROW_IN_TIME)
	tw.tween_interval(ROW_HOLD_TIME)
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if content != null:
		tw.tween_property(content, "modulate:a", 0.0, ROW_OUT_TIME)
	if mat != null:
		tw.parallel().tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), 1.0, 0.0, ROW_OUT_TIME)
	tw.tween_callback(func() -> void:
		_active_rows.erase(row)
		if is_instance_valid(row):
			row.queue_free()
		if _active_rows.is_empty():
			visible = false
	)


func _build_row(tag: String, detail: String, tone: Tone) -> Control:
	var accent: Color = COL_BRASS_BRIGHT if tone == Tone.BRASS else (COL_BRICK if tone == Tone.BRICK else COL_BRASS)
	var detail_col: Color = COL_BRICK if tone == Tone.BRICK else COL_PAPER

	var root := Control.new()
	root.custom_minimum_size = Vector2(336.0, 36.0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var ink := ColorRect.new()
	ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	ink.offset_left = -36.0
	ink.offset_top = -18.0
	ink.offset_right = 44.0
	ink.offset_bottom = 18.0
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = BLOT_SHADER
	mat.set_shader_parameter(&"progress", 0.0)
	mat.set_shader_parameter(&"stagger", 0.18)
	mat.set_shader_parameter(&"entrance_seed", randf_range(1.0, 99.0))
	mat.set_shader_parameter(&"blob_color", Color(0.016, 0.013, 0.010, 0.90))
	mat.set_shader_parameter(&"hurt_mix", 0.45 if tone == Tone.BRICK else 0.0)
	mat.set_shader_parameter(&"radius_scale", 1.38)
	mat.set_shader_parameter(&"edge_ragged", 0.042)
	mat.set_shader_parameter(&"warp_scale", 3.6)
	mat.set_shader_parameter(&"rect_size", Vector2(210.0, 110.0))
	ink.material = mat
	root.add_child(ink)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 10.0
	hbox.offset_right = -10.0
	hbox.add_theme_constant_override(&"separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(3.0, 18.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.color = accent
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(bar)

	var tag_lbl := Label.new()
	tag_lbl.text = tag
	tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_label_style(tag_lbl, UiTheme.font_body_bold(), 13, accent)
	hbox.add_child(tag_lbl)

	var det_lbl := Label.new()
	det_lbl.text = detail
	det_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	det_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_label_style(det_lbl, UiTheme.font_mono(), 13, detail_col)
	hbox.add_child(det_lbl)

	root.add_child(hbox)
	root.set_meta(&"ink_mat", mat)
	root.set_meta(&"content", hbox)
	return root


static func _consume_effect_tag(item: ItemResource) -> String:
	if item.food_restore_hours > 0.0:
		return "+%dH FOOD" % int(roundf(item.food_restore_hours))
	if item.rest_restore_hours > 0.0:
		return "+%dH REST" % int(roundf(item.rest_restore_hours))
	if item.stamina_restore > 0.0:
		return "+%d STAM" % int(roundf(item.stamina_restore))
	if item.health_restore > 0.0:
		return "+%d HP" % int(roundf(item.health_restore))
	return item.consume_verb.to_upper()

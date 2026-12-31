# =============================================================================
# inventory_sheet.gd — Live-street Torn India-Ink Inventory & Pockets ([I]).
#
# Follows docs/visual_language.md §10:
# - No dark curtain, no pause freeze, no RPG slot grid, no boxes, no cyan.
# - Hero and live street stay visible on the left; a double-wash torn ink sheet
#   blooms on the right in the exact column language of Settings / VolumeRows.
# - Displays ON BODY (drawn hands, body garments/back gear, garment pockets)
#   and PACK & CREDIT (IrisRecords eye credit, transit tokens, weighted pack).
# - Clicking any drawable item draws or holsters it directly via EquipmentComponent.
# =============================================================================
class_name InventorySheet
extends Control

const COL_PAPER := Color(0.94, 0.89, 0.78, 0.94)
const COL_PAPER_MUTED := Color(0.78, 0.73, 0.63, 0.62)
const COL_PAPER_DIM := Color(0.78, 0.73, 0.63, 0.36)
const COL_HINT := Color(0.86, 0.81, 0.71, 0.80)
const COL_BRASS := Color(0.86, 0.72, 0.42, 1.0)
const COL_BRASS_BRIGHT := Color(0.97, 0.87, 0.62, 1.0)
const COL_BRICK := Color(0.86, 0.28, 0.20, 0.95)
const SLOT_COL_W: float = 128.0

@export var ink_in_time: float = 0.24
@export var text_in_time: float = 0.15
@export var text_out_time: float = 0.10
@export var ink_out_time: float = 0.18

@onready var _ink_top: ColorRect = $Sheet/InkBlotTop
@onready var _ink_bottom: ColorRect = $Sheet/InkBlotBottom
@onready var _content: VBoxContainer = $Sheet/Content
@onready var _title_lbl: Label = $Sheet/Content/Header/Title
@onready var _weight_lbl: Label = $Sheet/Content/Header/WeightLabel
@onready var _weight_fill: ColorRect = $Sheet/Content/WeightTrack/WeightFill
@onready var _body_header: Label = $Sheet/Content/BodyHeader
@onready var _body_rows: VBoxContainer = $Sheet/Content/BodyRows
@onready var _pack_header: Label = $Sheet/Content/PackHeader
@onready var _credit_lbl: Label = $Sheet/Content/CreditRow/EyeLabel
@onready var _tokens_lbl: Label = $Sheet/Content/CreditRow/TokensLabel
@onready var _pack_rows: VBoxContainer = $Sheet/Content/PackRows
@onready var _hint_lbl: Label = $Sheet/Content/HintLabel

var _player: Node3D = null
var _equipment: EquipmentComponent = null
var _inventory: InventoryComponent = null
var _health: HealthComponent = null
var _iris_records: IrisRecords = null
var _is_open: bool = false
var _ink_mats: Array[ShaderMaterial] = []
var _fade_tween: Tween = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collect_ink_mats()
	_apply_typography()
	_set_ink_progress(0.0)
	_content.modulate.a = 0.0

	InputSystems.inventory_pressed.connect(_on_inventory_pressed)
	InputSystems.map_pressed.connect(_on_other_overlay_requested)
	PlayerState.mode_changed.connect(_on_player_mode_changed)


func _exit_tree() -> void:
	InputSystems.unregister_ui_overlay(self)
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()


func on_world_ready(context: WorldContext) -> void:
	if context == null or context.player == null:
		return
	_player = context.player
	_equipment = _player.get_node_or_null(^"EquipmentComponent") as EquipmentComponent
	_inventory = _player.get_node_or_null(^"InventoryComponent") as InventoryComponent
	_health = _player.get_node_or_null(^"HealthComponent") as HealthComponent
	if is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords

	if _equipment != null:
		_equipment.slot_changed.connect(_on_gear_changed)
		_equipment.drawn_changed.connect(_on_drawn_changed)
	if _inventory != null:
		_inventory.item_added.connect(_on_pack_changed)
		_inventory.item_removed.connect(_on_pack_changed)
	if _health != null:
		_health.died.connect(close_overlay)


func _collect_ink_mats() -> void:
	_ink_mats.clear()
	for rect: ColorRect in [_ink_top, _ink_bottom]:
		if rect != null and rect.material is ShaderMaterial:
			_ink_mats.append(rect.material as ShaderMaterial)


func _apply_typography() -> void:
	UiTheme.apply_label_style(_title_lbl, UiTheme.font_display(), 28, COL_PAPER)
	UiTheme.apply_label_style(_weight_lbl, UiTheme.font_body_bold(), 15, COL_BRASS)
	UiTheme.apply_label_style(_body_header, UiTheme.font_display(), 18, COL_BRASS)
	UiTheme.apply_label_style(_pack_header, UiTheme.font_display(), 18, COL_BRASS)
	UiTheme.apply_label_style(_credit_lbl, UiTheme.font_body_bold(), 15, COL_BRASS)
	UiTheme.apply_label_style(_tokens_lbl, UiTheme.font_body_bold(), 15, COL_PAPER)
	UiTheme.apply_label_style(_hint_lbl, UiTheme.font_mono(), 13, COL_HINT)


func _on_inventory_pressed() -> void:
	if PlayerState.mode == PlayerState.Mode.MENU:
		return
	if _health != null and _health.current_health <= 0.0:
		return
	if _is_open:
		close_overlay()
	else:
		open_overlay()


func _on_other_overlay_requested() -> void:
	if _is_open:
		close_overlay()


func _on_player_mode_changed(_old_mode: PlayerState.Mode, new_mode: PlayerState.Mode) -> void:
	if new_mode == PlayerState.Mode.MENU and _is_open:
		close_overlay()


func open_overlay() -> void:
	if _is_open:
		return
	_is_open = true
	visible = true
	InputSystems.register_ui_overlay(self)
	SoundSystems.play(&"menu_tick")
	_rebuild()

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_set_ink_progress(0.0)
	_content.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_tween.tween_method(_set_ink_progress, 0.0, 1.0, ink_in_time)
	_fade_tween.tween_property(_content, "modulate:a", 1.0, text_in_time)


func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	InputSystems.unregister_ui_overlay(self)
	SoundSystems.play(&"menu_tick")

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_property(_content, "modulate:a", 0.0, text_out_time)
	_fade_tween.tween_method(_set_ink_progress, 1.0, 0.0, ink_out_time)
	_fade_tween.tween_callback(func() -> void:
		if not _is_open:
			visible = false
	)


func is_open() -> bool:
	return _is_open


func _on_gear_changed(_slot_path: StringName, _item_id: StringName) -> void:
	if _is_open:
		_rebuild()


func _on_drawn_changed(_item_id: StringName) -> void:
	if _is_open:
		_rebuild()


func _on_pack_changed(_item: ItemResource, _count_total: int) -> void:
	if _is_open:
		_rebuild()


func _rebuild() -> void:
	for child: Node in _body_rows.get_children():
		child.queue_free()
	for child: Node in _pack_rows.get_children():
		child.queue_free()

	_update_weight_and_credit()
	_build_body_rows()
	_build_pack_rows()
	_hint_lbl.text = "[I] / [ESC] CLOSE  ·  CLICK ITEM TO DRAW, HOLSTER OR CONSUME"


func _update_weight_and_credit() -> void:
	var weight: float = _inventory.get_total_weight() if _inventory != null else 0.0
	var max_w: float = _inventory.max_carry_weight if _inventory != null else 30.0
	var ratio: float = clampf(weight / maxf(max_w, 0.1), 0.0, 1.0)
	_weight_lbl.text = "%.1f / %.0f KG" % [weight, max_w]
	var bar_col: Color = COL_BRICK if ratio >= 0.85 else COL_BRASS
	_weight_lbl.add_theme_color_override(&"font_color", bar_col)
	_weight_fill.anchor_right = maxf(ratio, 0.005)
	_weight_fill.color = bar_col

	if _iris_records == null and is_inside_tree():
		_iris_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var eye_credit: int = 0
	if _iris_records != null and _player != null and _player.has_method(&"get_actor_id"):
		eye_credit = _iris_records.get_credit(_player.call(&"get_actor_id"))
	var tokens: int = _inventory.get_count(FareGates.TOKEN) if _inventory != null else 0
	_credit_lbl.text = "EYE  %d" % eye_credit
	_tokens_lbl.text = "TOKENS  %d" % tokens


func _build_body_rows() -> void:
	if _equipment == null:
		_add_static_row(_body_rows, "BODY", "UNAVAILABLE", "", COL_PAPER_DIM)
		return

	# 1. Drawn hands row
	var drawn_id: StringName = _equipment.get_drawn()
	if drawn_id != &"":
		var drawn_item: ItemResource = ItemCatalog.get_item(drawn_id)
		var label_name: String = _item_title(drawn_item, drawn_id)
		_add_action_row(
			_body_rows,
			"HANDS",
			label_name,
			"HOLSTER",
			true,
			func() -> void:
				SoundSystems.play(&"menu_tick")
				_equipment.holster(),
			_item_hint(drawn_item, "In hands — click to holster back into slot.")
		)
	else:
		_add_static_row(_body_rows, "HANDS", "EMPTY", "", COL_PAPER_DIM)

	# 2. Body slots (garments & back gear)
	if _equipment.layout != null:
		for slot_def in _equipment.layout.body_slots:
			if slot_def == null:
				continue
			var sid: StringName = slot_def.id
			var iid: StringName = _equipment.get_equipped(sid)
			var slot_title: String = String(sid).replace("_", " ").to_upper()
			if iid == &"":
				if slot_def.accepts_non_garment:
					_add_static_row(_body_rows, slot_title, "—", "", COL_PAPER_DIM)
				continue
			var item: ItemResource = ItemCatalog.get_item(iid)
			var item_name: String = _item_title(item, iid)
			if item != null and item.can_use_in_hands:
				var path_copy: StringName = sid
				_add_action_row(
					_body_rows,
					slot_title,
					item_name,
					"DRAW",
					false,
					func() -> void: _toggle_draw_slot(path_copy),
					_item_hint(item, "Click to draw into hands.")
				)
			else:
				_add_static_row(
					_body_rows,
					slot_title,
					item_name,
					"WORN",
					COL_PAPER,
					_item_hint(item, "Worn garment — provides pocket capacity.")
				)

	# 3. Available garment pockets (show occupied pockets + compact empty count)
	var pockets: Array[Dictionary] = _equipment.get_available_pockets()
	var empty_pockets: int = 0
	for p: Dictionary in pockets:
		var iid: StringName = p.get("item_id", &"")
		if iid == &"":
			empty_pockets += 1
			continue
		var body_slot: StringName = p.get("body_slot", &"")
		var pocket_id: StringName = p.get("pocket", &"")
		var path: StringName = _equipment.pocket_path(body_slot, pocket_id)
		var item: ItemResource = ItemCatalog.get_item(iid)
		var slot_title: String = String(pocket_id).replace("_", " ").to_upper()
		var item_name: String = _item_title(item, iid)
		if item != null and item.can_use_in_hands:
			_add_action_row(
				_body_rows,
				slot_title,
				item_name,
				"DRAW",
				false,
				func() -> void: _toggle_draw_slot(path),
				_item_hint(item, "Stowed in pocket — click to draw.")
			)
		else:
			_add_static_row(_body_rows, slot_title, item_name, "POCKET", COL_PAPER, _item_hint(item, "Stowed in garment pocket."))

	if empty_pockets > 0:
		_add_static_row(
			_body_rows,
			"POCKETS",
			"%d FREE" % empty_pockets,
			"",
			COL_PAPER_DIM,
			"Free pockets carried by your current garments."
		)


func _build_pack_rows() -> void:
	if _inventory == null:
		_add_static_row(_pack_rows, "PACK", "EMPTY", "", COL_PAPER_DIM)
		return
	var stacks: Array[Dictionary] = _inventory.get_stacks()
	var shown: int = 0
	for st: Dictionary in stacks:
		var item: ItemResource = st.get("item") as ItemResource
		var cnt: int = int(st.get("count", 0))
		if item == null or cnt <= 0:
			continue
		shown += 1
		var total_w: float = item.weight * float(cnt)
		var item_ref: ItemResource = item
		if not item.consume_verb.is_empty():
			var title_str: String = "%s  ×%d" % [item.display_name.to_upper(), cnt]
			var hint: String = _item_hint(item, item.vending_tagline if not item.vending_tagline.is_empty() else "Click to consume, or DROP to shed weight.")
			var row := _add_action_row(
				_pack_rows,
				"PACK",
				title_str,
				item.consume_verb,
				false,
				func() -> void: _consume_pack_item(item_ref),
				hint
			)
			row.add_child(_make_drop_button(item_ref))
		else:
			var qty_str: String = "×%d  ·  %.1f KG" % [cnt, total_w] if total_w >= 0.05 else "×%d" % cnt
			var row := _add_static_row(
				_pack_rows,
				"PACK",
				item.display_name.to_upper(),
				qty_str,
				COL_PAPER,
				_item_hint(item, "Carried in pack — click DROP to place on the ground.")
			)
			row.add_child(_make_drop_button(item_ref))
	if shown == 0:
		_add_static_row(_pack_rows, "PACK", "NO LOOSE ITEMS", "", COL_PAPER_DIM, "Buy provisions at vending machines or pick up items.")


func _consume_pack_item(item: ItemResource) -> void:
	if _inventory == null or _player == null or item == null:
		return
	var taken: ItemResource = _inventory.take(item.id)
	if taken == null:
		return
	SoundSystems.play(&"menu_tick")
	var needs := _player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	if needs != null:
		needs.consume_item(taken, _player)
	_rebuild()


func _drop_pack_item(item: ItemResource) -> void:
	if _inventory == null or _player == null or item == null:
		return
	var taken: ItemResource = _inventory.take(item.id)
	if taken == null:
		return
	SoundSystems.play(&"menu_tick")
	var drop_parent: Node = _player.get_parent() if _player.get_parent() != null else _player
	InteractableObject.spawn_dropped(taken, _player.global_position, _player.global_transform.basis.z, drop_parent)
	_rebuild()


func _make_drop_button(item: ItemResource) -> Button:
	var btn := Button.new()
	btn.text = "DROP"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mono: Font = UiTheme.font_mono()
	if mono != null:
		btn.add_theme_font_override(&"font", mono)
	btn.add_theme_font_size_override(&"font_size", 11)
	btn.add_theme_color_override(&"font_color", COL_PAPER_MUTED)
	btn.add_theme_color_override(&"font_hover_color", COL_BRICK)
	btn.add_theme_color_override(&"font_pressed_color", COL_BRICK)
	var item_ref: ItemResource = item
	btn.pressed.connect(func() -> void: _drop_pack_item(item_ref))
	btn.mouse_entered.connect(func() -> void:
		_hint_lbl.text = "DROP 1× %s ONTO THE GROUND" % item_ref.display_name.to_upper()
	)
	return btn


func _toggle_draw_slot(slot_path: StringName) -> void:
	if _equipment == null:
		return
	SoundSystems.play(&"menu_tick")
	if _equipment.get_drawn() != &"":
		_equipment.holster()
	_equipment.draw(slot_path)


func _add_action_row(
		parent_box: VBoxContainer,
		slot_name: String,
		item_name: String,
		action_tag: String,
		is_drawn: bool,
		on_click: Callable,
		hint_text: String
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)

	var left := _make_slot_label(slot_name, COL_BRASS if is_drawn else COL_PAPER_MUTED)
	var btn := Button.new()
	btn.text = item_name
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mono: Font = UiTheme.font_mono()
	if mono != null:
		btn.add_theme_font_override(&"font", mono)
	btn.add_theme_font_size_override(&"font_size", 15)
	var base_c: Color = COL_BRASS_BRIGHT if is_drawn else COL_PAPER
	btn.add_theme_color_override(&"font_color", base_c)
	btn.add_theme_color_override(&"font_hover_color", COL_BRASS_BRIGHT)
	btn.add_theme_color_override(&"font_pressed_color", COL_BRASS)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.border_width_bottom = 2 if is_drawn else 1
	sb.border_color = COL_BRASS if is_drawn else Color(0.86, 0.72, 0.42, 0.35)
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 3.0
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		btn.add_theme_stylebox_override(state, sb)
	btn.pressed.connect(on_click)
	btn.mouse_entered.connect(func() -> void: _hint_lbl.text = hint_text)

	var tag := Label.new()
	tag.text = action_tag
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.apply_label_style(tag, UiTheme.font_mono(), 12, COL_BRASS)

	row.mouse_entered.connect(func() -> void: _hint_lbl.text = hint_text)
	row.add_child(left)
	row.add_child(btn)
	row.add_child(tag)
	parent_box.add_child(row)
	return row


func _add_static_row(
		parent_box: VBoxContainer,
		slot_name: String,
		item_name: String,
		meta: String,
		text_col: Color,
		hint_text: String = ""
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	var left := _make_slot_label(slot_name, COL_PAPER_MUTED)
	var mid := Label.new()
	mid.text = item_name
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label_style(mid, UiTheme.font_mono(), 15, text_col)
	row.add_child(left)
	row.add_child(mid)
	if not meta.is_empty():
		var right := Label.new()
		right.text = meta
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiTheme.apply_label_style(right, UiTheme.font_body_bold(), 13, COL_PAPER_MUTED)
		row.add_child(right)
	if not hint_text.is_empty():
		row.mouse_entered.connect(func() -> void: _hint_lbl.text = hint_text)
	parent_box.add_child(row)
	return row


func _make_slot_label(text: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.custom_minimum_size.x = SLOT_COL_W
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.apply_label_style(lbl, UiTheme.font_mono(), 13, col)
	return lbl


func _item_title(item: ItemResource, fallback_id: StringName) -> String:
	if item != null and not item.display_name.is_empty():
		return item.display_name.to_upper()
	return String(fallback_id).replace("_", " ").to_upper()


func _item_hint(item: ItemResource, fallback: String) -> String:
	if item == null:
		return fallback
	if item.weight >= 0.05:
		return "%s  ·  %.1f KG  —  %s" % [item.display_name.to_upper(), item.weight, fallback]
	return "%s  —  %s" % [item.display_name.to_upper(), fallback]


func _set_ink_progress(p: float) -> void:
	var v: float = clampf(p, 0.0, 1.0)
	for mat: ShaderMaterial in _ink_mats:
		mat.set_shader_parameter(&"progress", v)

# =============================================================================
# vending_machine.gd — VendingMachine: 30th-century cashless eye-scan automat
# with 100% diegetic look-at-product selection (Hoarbound pattern, zero menu).
#
# Six distinct physical snacks & drinks sit behind illuminated showcase glass
# in a 2×3 bay grid. Standing in front of the machine and turning the camera /
# head glides focus directly from one physical bay to another:
#   - Warm brass highlight lights up the focused compartment behind the glass
#   - Player's head tracks the focused physical item (set_head_look_point)
#   - Pinned GTA-style HoldPrompt anchors right onto that product showing ONLY
#     its name, stratum EYE price, and Tap/Hold action:
#       Tap  [F]        -> buy & stow into InventoryComponent (eat later in [I])
#       Hold [F] (0.55s)-> buy & consume immediately (NeedsComponent + GULP)
#
# Cashless by design (docs/architecture/money.md): charges EYE exclusively via
# IrisAccess.read(player) — coupons stay with human street Stalls and
# ExchangeMachines.
#
# Origin sits at floor center, front faces +Z.
# =============================================================================
extends Node3D
class_name VendingMachine

const SIZE: Vector3 = Vector3(1.44, 2.16, 0.74)
const DETAIL_RANGE: float = 220.0

const REACH_XZ: float = 2.35
const REACH_Y: float = 1.80
const FRONT_MIN_Z: float = 0.14
const FACE_DOT_MIN: float = 0.25

const GLASS_LOCAL_Z: float = SIZE.z * 0.5 - 0.04
const CAPTURE_MIN := Vector2(-0.92, 0.46)
const CAPTURE_MAX := Vector2(0.58, 2.12)
const HYSTERESIS_BONUS: float = 0.055
const ANCHOR_GLIDE_RATE: float = 18.0
const HOLD_CONSUME_TIME: float = 0.55
const FEEDBACK_DURATION: float = 1.65

const CHASSIS: Color = Color("202d35")
const STEEL: Color = Color("384856")
const TEAL_ENAMEL: Color = Color("2d4b52")
const BRASS: Color = Color("d8b263")
const WARM_LAMP: Color = Color("ffd9a0")
const UDON_BOX: Color = Color("ede0c2")
const SYRUP_CAN: Color = Color("cf3d2d")
const VOLT_CAN: Color = Color("ebb03a")
const KELP_BAR: Color = Color("7b9158")
const TUNA_PACK: Color = Color("5ca6b2")
const GUM_BLISTER: Color = Color("e2be6e")

## 2 columns × 3 rows inside the illuminated glass showcase (top-left to bottom-right).
const STOCK_IDS: Array[StringName] = [
	&"thermo_udon",
	&"kelp_crumb",
	&"vermilion_syrup",
	&"volt_sludge",
	&"abyssal_tuna",
	&"spark_chew",
]

const BAY_SHORT_CODES: Array[String] = [
	"N-09",
	"KELP",
	"SYRP",
	"VOLT",
	"TUNA",
	"CHEW",
]

## Local centers of the 6 physical bays inside the showcase glass.
const BAY_LOCAL_POS: Array[Vector3] = [
	Vector3(-0.41, 1.63, SIZE.z * 0.5 - 0.11),
	Vector3(0.05, 1.63, SIZE.z * 0.5 - 0.11),
	Vector3(-0.41, 1.27, SIZE.z * 0.5 - 0.11),
	Vector3(0.05, 1.27, SIZE.z * 0.5 - 0.11),
	Vector3(-0.41, 0.91, SIZE.z * 0.5 - 0.11),
	Vector3(0.05, 0.91, SIZE.z * 0.5 - 0.11),
]

var _reader := IrisAccess.new()
var _stock: Array[ItemResource] = []
var _player: CharacterBody3D = null
var _prompt: HoldPrompt = null

var _focus_anchor: Node3D = null
var _interact_anchor: InteractAnchor = null
var _bay_highlight: Node3D = null
var _focused_bay: int = -1
var _has_key: bool = false
var _press_started: bool = false
var _hold_fired: bool = false

var _feedback_text: String = ""
var _feedback_alert: bool = false
var _feedback_timer: float = 0.0

static var _built: Dictionary[bool, MassBuilder] = {}
var field_stock: bool = false
static var _highlight_mat: StandardMaterial3D = null


func _ready() -> void:
	name = "VendingMachine"
	set_meta(Underfoot.META, Underfoot.METAL)
	if not _built.has(field_stock):
		_built[field_stock] = MassBuilder.new()
		_build(_built[field_stock], field_stock)

	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	add_child(body)
	_built[field_stock].furnish(self, body).visibility_range_end = DETAIL_RANGE

	_stock = get_stock()

	# Header signage above illuminated product showcase
	var header := IrisAccess.make_sign("PROVISIONS", 0.0024, 65.0)
	header.position = Vector3(-0.18, SIZE.y - 0.13, SIZE.z * 0.5 + 0.015)
	header.modulate = WARM_LAMP
	add_child(header)

	# Physical micro price tags along each shelf lip directly under the 6 products
	_build_shelf_price_tags()

	# Cashless IrisAccess reader & live 3D status sign on right column
	_reader.price = 0
	_reader.idle_text = "EYE ONLY"
	_reader.idle_color = IrisAccess.EYE
	_reader.scanner_offset = Vector3(0.49, 1.26, SIZE.z * 0.5 + 0.025)
	_reader.label = IrisAccess.make_sign("", 0.00084, 36.0)
	_reader.label.position = Vector3(0.49, 1.54, SIZE.z * 0.5 + 0.016)
	_reader.add_child(_reader.label)
	add_child(_reader)

	# Smooth-gliding 3D anchor on the showcase glass for the GTA-style HoldPrompt
	_focus_anchor = Node3D.new()
	_focus_anchor.name = "FocusAnchor"
	_focus_anchor.position = Vector3(-0.41, 1.63, SIZE.z * 0.5 + 0.03)
	add_child(_focus_anchor)

	# GTA-style standing & facing anchor cleanly aligned to showcase + iris lens
	_interact_anchor = InteractAnchor.new()
	_interact_anchor.name = "InteractAnchor"
	_interact_anchor.position = Vector3(0.22, 1.26, SIZE.z * 0.5)
	_interact_anchor.stand_offset = Vector3(0.0, 0.0, 0.84)
	_interact_anchor.face_offset = Vector3(0.16, 0.0, 0.0)
	add_child(_interact_anchor)

	# Glowing warm-brass frame inside the glass that illuminates the looked-at bay
	_bay_highlight = _make_bay_highlight()
	_bay_highlight.visible = false
	add_child(_bay_highlight)


func _exit_tree() -> void:
	_clear_focus()


func get_stock() -> Array[ItemResource]:
	var items: Array[ItemResource] = []
	var ids: Array[StringName] = STOCK_IDS.duplicate()
	if field_stock:
		ids[4] = &"seal_kit"
		ids[5] = &"carbine_pack"
	for iid: StringName in ids:
		var item: ItemResource = ItemCatalog.get_item(iid)
		if item != null:
			items.append(item)
	return items


func get_bay_world_pos(index: int) -> Vector3:
	if index < 0 or index >= BAY_LOCAL_POS.size():
		return global_position + Vector3(0.0, 1.25, 0.0)
	return to_global(BAY_LOCAL_POS[index])


func get_focused_bay() -> int:
	return _focused_bay


func get_stratum_title() -> String:
	if global_position.y >= WorldSystems.STRATUM_MANIFOLD_TOP:
		return "GLARE"
	if global_position.y >= WorldSystems.STRATUM_DOGGERLAND_TOP:
		return "MANIFOLD"
	return "DOGGERLAND"


func get_price(item: ItemResource) -> int:
	if item == null:
		return 0
	if global_position.y >= WorldSystems.STRATUM_MANIFOLD_TOP:
		return maxi(item.vending_price_glare, 1)
	if global_position.y >= WorldSystems.STRATUM_DOGGERLAND_TOP:
		return maxi(item.vending_price_manifold, 1)
	return maxi(item.vending_price_dogger, 1)


func purchase(player: CharacterBody3D, item: ItemResource, consume_now: bool) -> Dictionary:
	if player == null or item == null:
		return {"ok": false, "reason": "UNAVAILABLE"}

	var needs := player.get_node_or_null(^"NeedsComponent") as NeedsComponent
	if consume_now:
		var reason := needs.use_refusal(item) if needs != null else "UNAVAILABLE"
		if not reason.is_empty():
			return {"ok": false, "reason": reason}
	var inv := player.get_node_or_null(^"InventoryComponent") as InventoryComponent
	if not consume_now:
		if inv == null or not inv.can_add(item):
			_reader.say("PACK FULL", IrisAccess.BAD)
			return {"ok": false, "reason": "PACK FULL"}

	var price: int = get_price(item)
	_reader.price = price
	var ans: IrisRecords.Answer = _reader.read(player)
	if ans == IrisRecords.Answer.NO_CREDIT:
		return {"ok": false, "reason": "NEED %d TOKENS" % price}
	if ans == IrisRecords.Answer.SHUT:
		return {"ok": false, "reason": "YOUR EYE IS SHUT"}
	if ans == IrisRecords.Answer.OWES:
		var rec := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
		var owed: int = rec.get_owed(player.get_actor_id()) if rec != null else 0
		return {"ok": false, "reason": "OWES %d · REFUSED" % owed}

	if consume_now:
		needs.consume_item(item, player)
		if player.has_method(&"play_pickup_gesture"):
			player.call(&"play_pickup_gesture", to_global(Vector3(-0.18, 0.92, SIZE.z * 0.5)))
		return {"ok": true, "reason": "-%d EYE · %s" % [price, _consumed_label(item)]}

	if inv != null and inv.try_add(item):
		if player.has_method(&"play_pickup_gesture"):
			player.call(&"play_pickup_gesture", to_global(Vector3(-0.18, 0.92, SIZE.z * 0.5)))
		return {"ok": true, "reason": "-%d EYE · PACKED IN [I]" % price}
	return {"ok": false, "reason": "PACK FULL"}


# =============================================================================
# DIEGETIC LOOK-AT-BAY SELECTION (HOARBOUND PATTERN)
# =============================================================================

func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(_feedback_timer - delta, 0.0)
		if _feedback_timer <= 0.0 and _focused_bay >= 0:
			_feedback_text = ""
			_feedback_alert = false
			_refresh_prompt()

	# Distant unfocused machines only re-check eligibility every 12 frames (staggered).
	if _focused_bay < 0 and _feedback_timer <= 0.0 \
			and (Engine.get_process_frames() + get_instance_id()) % 12 != 0:
		return

	if not _is_player_eligible():
		_clear_focus()
		return

	var bay: int = _pick_looked_at_bay()
	if bay < 0:
		_clear_focus()
		return

	if not _has_key:
		if not _is_key_free():
			return
		_has_key = true
		InputSystems.claim_interact(self)

	var bay_changed: bool = (bay != _focused_bay)
	if bay_changed:
		_focused_bay = bay
		_press_started = false
		_hold_fired = false
		_feedback_text = ""
		_feedback_alert = false
		_feedback_timer = 0.0
		_bay_highlight.position = BAY_LOCAL_POS[bay]
		_bay_highlight.visible = true
		if _focus_anchor.position.distance_to(_anchor_target(bay)) > 0.65:
			_focus_anchor.position = _anchor_target(bay)
		_refresh_prompt()

	# Smoothly glide the 3D prompt anchor onto the focused physical product
	_focus_anchor.position = _focus_anchor.position.lerp(
		_anchor_target(_focused_bay),
		minf(1.0, ANCHOR_GLIDE_RATE * delta)
	)

	# Hero's head physically tracks the inspected snack/drink inside the glass
	if is_instance_valid(_player) and _player.has_method(&"set_head_look_point"):
		_player.call(&"set_head_look_point", get_bay_world_pos(_focused_bay))


func _anchor_target(bay: int) -> Vector3:
	var p: Vector3 = BAY_LOCAL_POS[bay]
	return Vector3(p.x, p.y + 0.02, SIZE.z * 0.5 + 0.03)


func _is_player_eligible() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if _player == null or PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return false
	if not _player.is_movement_enabled() or InputSystems.has_ui_overlay():
		return false
	var away: Vector3 = _player.global_position - global_position
	if absf(away.y) > REACH_Y or Vector2(away.x, away.z).length() > REACH_XZ:
		return false
	var local_p: Vector3 = to_local(_player.global_position)
	return local_p.z >= FRONT_MIN_Z


func _is_key_free() -> bool:
	var interact := _player.get_node_or_null(^"InteractComponent") as InteractComponent
	return not InputSystems.is_interact_claimed() \
			and not (interact != null and interact.is_target_in_prompt_range())


func _pick_looked_at_bay() -> int:
	if _stock.is_empty():
		return -1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return -1
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var front_world: Vector3 = global_transform.basis.z.normalized()
	if cam_fwd.dot(-front_world) < FACE_DOT_MIN:
		return -1

	var inv_xf: Transform3D = global_transform.affine_inverse()
	var ro: Vector3 = inv_xf * cam.global_position
	var rd: Vector3 = (inv_xf.basis * cam_fwd).normalized()
	if rd.z >= -0.05:
		return -1

	var t: float = (GLASS_LOCAL_Z - ro.z) / rd.z
	if t <= 0.05 or t > 6.0:
		return -1
	var hit: Vector3 = ro + rd * t
	if hit.x < CAPTURE_MIN.x or hit.x > CAPTURE_MAX.x or hit.y < CAPTURE_MIN.y or hit.y > CAPTURE_MAX.y:
		return -1

	var hit_xy := Vector2(hit.x, hit.y)
	var best_idx: int = -1
	var best_score: float = INF
	var count: int = mini(_stock.size(), BAY_LOCAL_POS.size())
	for i: int in range(count):
		var b := BAY_LOCAL_POS[i]
		var dist: float = hit_xy.distance_to(Vector2(b.x, b.y))
		if i == _focused_bay:
			dist -= HYSTERESIS_BONUS
		if dist < best_score:
			best_score = dist
			best_idx = i
	return best_idx


func _clear_focus() -> void:
	if _focused_bay < 0 and not _has_key:
		return
	_focused_bay = -1
	_press_started = false
	_hold_fired = false
	_feedback_text = ""
	_feedback_alert = false
	_feedback_timer = 0.0
	if is_instance_valid(_bay_highlight):
		_bay_highlight.visible = false
	if is_instance_valid(_player) and _player.has_method(&"clear_head_look_point"):
		_player.call(&"clear_head_look_point")
	if _has_key:
		_has_key = false
		InputSystems.release_interact(self)
		var prompt: HoldPrompt = _get_prompt()
		if prompt != null:
			prompt.set_holding(false)
			prompt.set_progress(0.0)
			prompt.hide_prompt()


func _refresh_prompt() -> void:
	if _focused_bay < 0 or _focused_bay >= _stock.size():
		return
	var prompt: HoldPrompt = _get_prompt()
	if prompt == null:
		return
	var item: ItemResource = _stock[_focused_bay]
	var price: int = get_price(item)
	var line1: String = "%s · %d EYE" % [_short_title(item), price]
	var line2: String = _feedback_text if not _feedback_text.is_empty() else _action_hint(item)
	prompt.show_prompt(_focus_anchor, line1, line2, _feedback_alert)


func _short_title(item: ItemResource) -> String:
	var n: String = item.display_name.to_upper()
	if n.length() <= 16:
		return n
	return n.replace(" N-09", "").replace(" 440", "").replace(" PACK", "").replace("-BLOCK", "")


func _action_hint(item: ItemResource) -> String:
	var verb: String = item.consume_verb.to_upper() if not item.consume_verb.is_empty() else "EAT"
	var stat: String = _compact_stat(item)
	if stat.is_empty():
		return "TAP PACK · HOLD %s" % verb
	return "TAP PACK · HOLD %s · %s" % [verb, stat]


func _compact_stat(item: ItemResource) -> String:
	if item.id == &"carbine_pack":
		return "+8 RESERVE"
	if item.id == &"seal_kit":
		return "BLEED / HP TO 50%"
	if item.food_restore_hours > 0.0 and item.rest_restore_hours > 0.0:
		return "FOOD +%dH" % roundi(item.food_restore_hours)
	if item.food_restore_hours > 0.0:
		return "FOOD +%dH" % roundi(item.food_restore_hours)
	if item.rest_restore_hours > 0.0:
		return "REST +%dH" % roundi(item.rest_restore_hours)
	if item.stamina_restore > 0.0:
		return "STAM +%d" % roundi(item.stamina_restore)
	return ""


# =============================================================================
# INPUTSYSTEMS INTERACT CLAIM — HOARBOUND DUAL TAP (PACK) / HOLD (CONSUME)
# =============================================================================

func on_interact_claimed() -> void:
	if not _has_key or _focused_bay < 0 or _focused_bay >= _stock.size():
		return
	_press_started = true
	_hold_fired = false
	var prompt: HoldPrompt = _get_prompt()
	if prompt != null:
		prompt.set_holding(true)
		prompt.set_progress(0.0)


func on_interact_held(duration: float) -> void:
	if not _has_key or not _press_started or _hold_fired:
		return
	if _focused_bay < 0 or _focused_bay >= _stock.size():
		return
	var prompt: HoldPrompt = _get_prompt()
	if prompt != null:
		prompt.set_progress(clampf(duration / HOLD_CONSUME_TIME, 0.0, 1.0))
	if duration < HOLD_CONSUME_TIME:
		return

	_hold_fired = true
	var item: ItemResource = _stock[_focused_bay]
	var buyer: CharacterBody3D = _player
	_align_and_purchase(buyer, item, true)


func on_interact_released(duration: float) -> void:
	var prompt: HoldPrompt = _get_prompt()
	if prompt != null:
		prompt.set_holding(false)
		prompt.set_progress(0.0)

	if not _has_key or not _press_started or _hold_fired:
		_press_started = false
		return

	_press_started = false
	if duration < HOLD_CONSUME_TIME and _focused_bay >= 0 and _focused_bay < _stock.size():
		var item: ItemResource = _stock[_focused_bay]
		var buyer: CharacterBody3D = _player
		_align_and_purchase(buyer, item, false)


func _align_and_purchase(buyer: CharacterBody3D, item: ItemResource, consume_now: bool) -> void:
	if not is_instance_valid(buyer) or item == null:
		return
	var finish := func() -> void:
		if not is_inside_tree() or not is_instance_valid(buyer):
			return
		var res: Dictionary = purchase(buyer, item, consume_now)
		_show_feedback(String(res.get("reason", "")), not bool(res.get("ok", false)))
		var prompt: HoldPrompt = _get_prompt()
		if prompt != null:
			if bool(res.get("ok", false)):
				if consume_now:
					prompt.instant_complete()
				else:
					prompt.pulse_tap()
			else:
				prompt.set_holding(false)
				prompt.set_progress(0.0)

	if is_instance_valid(_interact_anchor):
		_interact_anchor.align_player(buyer, finish)
	else:
		finish.call()


func _show_feedback(text: String, is_alert: bool) -> void:
	_feedback_text = text
	_feedback_alert = is_alert
	_feedback_timer = FEEDBACK_DURATION
	_refresh_prompt()


func _consumed_label(item: ItemResource) -> String:
	match item.consume_verb:
		"DRINK":
			return "DRANK"
		"SEAL":
			return "SEALED"
		"UNPACK":
			return "+8 RESERVE"
		"CHEW":
			return "CHEWED"
		_:
			return "ATE"


func _get_prompt() -> HoldPrompt:
	if not is_instance_valid(_prompt) and is_inside_tree():
		_prompt = get_tree().get_first_node_in_group(HoldPrompt.GROUP_HOLD_PROMPT) as HoldPrompt
	return _prompt if is_instance_valid(_prompt) else null


# =============================================================================
# PHYSICAL CABINET, ILLUMINATED 6-BAY SHOWCASE & SHELF PRICE TAGS
# =============================================================================

func _build_shelf_price_tags() -> void:
	var count: int = mini(_stock.size(), BAY_LOCAL_POS.size())
	for i: int in range(count):
		var item: ItemResource = _stock[i]
		var price: int = get_price(item)
		var code: String = BAY_SHORT_CODES[i] if i < BAY_SHORT_CODES.size() else "ITEM"
		if field_stock and i >= 4:
			code = "SEAL" if i == 4 else "8X"
		var tag := Label3D.new()
		tag.text = "%s  %dE" % [code, price]
		tag.pixel_size = 0.00125
		tag.font_size = 26
		tag.font = UiTheme.font_mono()
		tag.modulate = Color(0.96, 0.89, 0.72, 0.98)
		tag.outline_size = 7
		tag.outline_modulate = Color(0.02, 0.02, 0.02, 0.98)
		tag.shaded = false
		tag.double_sided = false
		tag.visibility_range_end = 14.0
		var bp: Vector3 = BAY_LOCAL_POS[i]
		tag.position = Vector3(bp.x, bp.y - 0.138, SIZE.z * 0.5 - 0.001)
		add_child(tag)


func _make_bay_highlight() -> Node3D:
	if _highlight_mat == null:
		_highlight_mat = StandardMaterial3D.new()
		_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_mat.albedo_color = Color(0.96, 0.82, 0.48, 0.95)
		_highlight_mat.emission_enabled = true
		_highlight_mat.emission = Color(0.96, 0.80, 0.44)
		_highlight_mat.emission_energy_multiplier = 2.0

	var root := Node3D.new()
	root.name = "BayHighlight"
	# Glowing brass shelf rail directly under the focused product + subtle side corner ticks
	var parts: Array = [
		[Vector3(0.40, 0.016, 0.022), Vector3(0.0, -0.112, 0.088)],
		[Vector3(0.014, 0.24, 0.018), Vector3(-0.198, 0.01, 0.088)],
		[Vector3(0.014, 0.24, 0.018), Vector3(0.198, 0.01, 0.088)],
		[Vector3(0.40, 0.012, 0.018), Vector3(0.0, 0.132, 0.088)],
	]
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		mi.material_override = _highlight_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = p[1]
		root.add_child(mi)
	return root


static func _build(to: MassBuilder, field: bool = false) -> void:
	var half_z: float = SIZE.z * 0.5
	# 1. Outer heavy industrial chassis
	to.block(Vector3(SIZE.x, SIZE.y, SIZE.z - 0.16), Vector3(0.0, SIZE.y * 0.5, -0.08), CHASSIS)
	# Plinth feet & brushed brass lower bumper
	to.box(Vector3(SIZE.x + 0.02, 0.12, SIZE.z), Vector3(0.0, 0.06, 0.0), STEEL)
	to.box(Vector3(SIZE.x + 0.03, 0.03, 0.03), Vector3(0.0, 0.12, half_z + 0.005), BRASS.darkened(0.2))
	# Top illuminated marquee fascia
	to.box(Vector3(SIZE.x + 0.02, 0.24, 0.18), Vector3(0.0, SIZE.y - 0.12, half_z - 0.08), TEAL_ENAMEL)
	to.lamp(Vector3(0.92, 0.024, 0.02), Vector3(-0.18, SIZE.y - 0.24, half_z), WARM_LAMP, 2.0)

	# 2. Wide illuminated 6-bay glass showcase (x = -0.64 .. +0.28, y = 0.72 .. 1.88)
	# Warm light-reflective cavity interior backing so all 6 items read crisply
	to.box(Vector3(0.92, 1.18, 0.04), Vector3(-0.18, 1.30, half_z - 0.22), STEEL.darkened(0.22))
	# Central bay divider rib separating Left (x = -0.41) and Right (x = +0.05) columns
	to.box(Vector3(0.025, 1.14, 0.16), Vector3(-0.18, 1.30, half_z - 0.12), CHASSIS.darkened(0.15))

	# Three illuminated shelves + recessed warm LED strips (tucked deep so glass never glares)
	var shelf_ys: Array[float] = [1.50, 1.14, 0.78]
	var strip_ys: Array[float] = [1.85, 1.48, 1.12]
	for sy: float in shelf_ys:
		to.box(Vector3(0.90, 0.026, 0.20), Vector3(-0.18, sy, half_z - 0.11), STEEL)
		to.box(Vector3(0.90, 0.026, 0.022), Vector3(-0.18, sy - 0.014, half_z - 0.018), CHASSIS.darkened(0.3))
	for ly: float in strip_ys:
		to.lamp(Vector3(0.84, 0.018, 0.03), Vector3(-0.18, ly, half_z - 0.155), WARM_LAMP, 2.1)

	# --- ROW 0 (y = 1.51): Bay 0 = Thermo-Udon N-09 | Bay 1 = Kelp Crumb-Block ---
	# Thermo-Udon: 2 generous cream noodle boxes with red-lacquer collar + chopsticks
	for i: int in range(2):
		var bx: float = -0.50 + float(i) * 0.18
		to.box(Vector3(0.125, 0.16, 0.115), Vector3(bx, 1.595, half_z - 0.10), UDON_BOX)
		to.box(Vector3(0.130, 0.042, 0.120), Vector3(bx, 1.635, half_z - 0.10), SYRUP_CAN)
		to.box(Vector3(0.014, 0.21, 0.014), Vector3(bx + 0.048, 1.665, half_z - 0.07), BRASS)
		to.box(Vector3(0.014, 0.20, 0.014), Vector3(bx + 0.028, 1.660, half_z - 0.07), BRASS.darkened(0.15))

	# Kelp Crumb-Block: 3 dense vacuum-sealed olive ration bricks with brass bands
	for i: int in range(3):
		var bx: float = -0.07 + float(i) * 0.12
		to.box(Vector3(0.092, 0.155, 0.068), Vector3(bx, 1.592, half_z - 0.10), KELP_BAR)
		to.box(Vector3(0.096, 0.028, 0.072), Vector3(bx, 1.595, half_z - 0.10), BRASS.darkened(0.12))
		to.box(Vector3(0.094, 0.022, 0.070), Vector3(bx, 1.660, half_z - 0.10), UDON_BOX)

	# --- ROW 1 (y = 1.15): Bay 2 = Vermilion Syrup | Bay 3 = Volt-Sludge 440 ---
	# Vermilion Syrup: 3 tall red-lacquer canisters with brass tops & paper belly band
	for i: int in range(3):
		var cx: float = -0.53 + float(i) * 0.12
		to.box(Vector3(0.082, 0.195, 0.082), Vector3(cx, 1.252, half_z - 0.10), SYRUP_CAN)
		to.box(Vector3(0.086, 0.036, 0.086), Vector3(cx, 1.265, half_z - 0.10), UDON_BOX)
		to.box(Vector3(0.074, 0.028, 0.074), Vector3(cx, 1.358, half_z - 0.10), BRASS)

	# Volt-Sludge 440: 3 squat gold-and-soot hazard shift cans with brass pull-tabs
	for i: int in range(3):
		var cx: float = -0.07 + float(i) * 0.12
		to.box(Vector3(0.088, 0.165, 0.088), Vector3(cx, 1.238, half_z - 0.10), VOLT_CAN)
		to.box(Vector3(0.092, 0.040, 0.092), Vector3(cx, 1.210, half_z - 0.10), CHASSIS.darkened(0.25))
		to.box(Vector3(0.078, 0.022, 0.078), Vector3(cx, 1.328, half_z - 0.10), STEEL.lightened(0.25))

	if field:
		for i in 3:
			var x := float(i) * 0.105
			var bottle := Vector3(-0.52 + x, 0.874, half_z - 0.09)
			to.box(Vector3(0.08, 0.15, 0.07), bottle, UDON_BOX)
			to.box(Vector3(0.084, 0.032, 0.073), bottle, SYRUP_CAN)
			to.box(Vector3(0.05, 0.033, 0.05), bottle + Vector3.UP * 0.09, STEEL)
			var pack := Vector3(-0.07 + x, 0.86, half_z - 0.09)
			to.box(Vector3(0.095, 0.125, 0.07), pack, STEEL)
			to.box(Vector3(0.098, 0.026, 0.073), pack, BRASS)
	else:
		# --- ROW 2 (y = 0.79): Bay 4 = Abyssal Tuna Pack | Bay 5 = Spark-Chew Gum ---
		# Abyssal Tuna Pack: 2 wide sub-ice teal vacuum pouches with cream origin seals
		for i: int in range(2):
			var px: float = -0.50 + float(i) * 0.18
			to.box(Vector3(0.135, 0.175, 0.055), Vector3(px, 0.882, half_z - 0.09), TUNA_PACK)
			to.box(Vector3(0.105, 0.048, 0.060), Vector3(px, 0.900, half_z - 0.09), UDON_BOX)
			to.box(Vector3(0.138, 0.022, 0.058), Vector3(px, 0.962, half_z - 0.09), STEEL.lightened(0.2))

		# Spark-Chew Gum: 4 crisp brass/ivory neuro-caffeine blister packs
		for i: int in range(4):
			var gx: float = -0.085 + float(i) * 0.09
			to.box(Vector3(0.066, 0.125, 0.036), Vector3(gx, 0.858, half_z - 0.085), GUM_BLISTER)
			to.box(Vector3(0.052, 0.042, 0.040), Vector3(gx, 0.875, half_z - 0.085), UDON_BOX)

	# Clear glass pane over showcase + steel outer mullions
	to.pane(Vector3(0.92, 1.18, 0.02), Vector3(-0.18, 1.30, half_z - 0.01))
	to.box(Vector3(0.05, 1.22, 0.06), Vector3(-0.66, 1.30, half_z - 0.02), STEEL)
	to.box(Vector3(0.06, 1.22, 0.06), Vector3(0.31, 1.30, half_z - 0.02), STEEL)

	# 3. Lower recessed dispensing chute (left bay below showcase)
	to.box(Vector3(0.92, 0.56, 0.16), Vector3(-0.18, 0.42, half_z - 0.08), TEAL_ENAMEL)
	to.box(Vector3(0.76, 0.26, 0.06), Vector3(-0.18, 0.48, half_z - 0.02), CHASSIS.darkened(0.4))
	to.box(Vector3(0.78, 0.03, 0.08), Vector3(-0.18, 0.34, half_z + 0.01), BRASS.darkened(0.25))

	# 4. Right-hand cashless IrisAccess terminal column (x = +0.34 .. +0.68)
	to.box(Vector3(0.36, 1.78, 0.16), Vector3(0.51, 1.02, half_z - 0.08), STEEL.darkened(0.15))
	# Digital readout bezel (EYE ONLY / -3  27 LEFT / NO TOKENS)
	to.box(Vector3(0.28, 0.22, 0.03), Vector3(0.49, 1.54, half_z), CHASSIS.darkened(0.3))
	# Glowing IrisAccess optical eye scanner
	to.box(Vector3(0.22, 0.22, 0.04), Vector3(0.49, 1.26, half_z), CHASSIS)
	to.lamp(Vector3(0.085, 0.085, 0.02), Vector3(0.49, 1.26, half_z + 0.02), IrisAccess.EYE, 3.4)
	# 6 illuminated selection pips matching the 2×3 physical bay grid
	for row: int in range(3):
		for col: int in range(2):
			var px: float = 0.43 + float(col) * 0.12
			var py: float = 1.04 - float(row) * 0.075
			to.lamp(Vector3(0.062, 0.024, 0.02), Vector3(px, py, half_z + 0.01), WARM_LAMP, 2.0)

# =============================================================================
# exchange_machine.gd — ExchangeMachine: takes a coupon, puts credit on the eye.
#
# The one way from what one finds in pockets to what the upper city accepts. It has to
# read the eye for it. The front is at +Z.
# =============================================================================
extends Node3D
class_name ExchangeMachine

const SIZE: Vector3 = Vector3(0.9, 1.9, 0.42)
const PANEL: Color = Color("386064")
const DARK: Color = Color("202d35")

var _sign := IrisAccess.new()

static var _built: MassBuilder = null


func _ready() -> void:
	name = "ExchangeMachine"
	if _built == null:
		_built = MassBuilder.new()
		_build(_built)
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WALL
	add_child(body)
	_built.furnish(self, body).visibility_range_end = 200.0
	_sign.idle_text = "COUPON > EYE +%d" % IrisRecords.FARES.coupon_worth
	_sign.idle_color = IrisAccess.BRASS
	_sign.scanner_offset = Vector3(0.22, 1.1, SIZE.z * 0.5 + 0.03)
	_sign.label = IrisAccess.make_sign("", 0.0013, 40.0)
	_sign.label.position = Vector3(0.0, 1.5, SIZE.z * 0.5 + 0.012)
	_sign.add_child(_sign.label)
	add_child(_sign)
	var slot := HoldSpot.new()
	slot.position = Vector3(-0.2, 1.05, SIZE.z * 0.5 + 0.08)
	slot.reach = 1.45
	slot.prompt_label = "COUPON > EYE"
	slot.align_stand_offset = Vector3(0.18, 0.0, 0.72)
	slot.play_gesture_on_use = true
	slot.is_wanted = func() -> bool:
		var player := get_tree().get_first_node_in_group(&"player")
		return (player.get_node(^"InventoryComponent") as InventoryComponent).get_count(FareGates.COUPON) > 0
	slot.used.connect(_on_used)
	add_child(slot)


func _on_used(player: CharacterBody3D) -> void:
	var records := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	if records.refuses(player.get_actor_id()):
		_sign.say("EYE SHUT", IrisAccess.BAD)
		_sign.trigger_scan(player, IrisAccess.BAD)
		return
	if (player.get_node(^"InventoryComponent") as InventoryComponent).take(FareGates.COUPON) == null:
		return
	records.note_reading(player.get_actor_id(), global_position)
	records.pay_in(player.get_actor_id(), IrisRecords.FARES.coupon_worth)
	_sign.say("+%d   %d" % [IrisRecords.FARES.coupon_worth, records.get_credit(player.get_actor_id())], IrisAccess.GOOD)
	_sign.trigger_scan(player, IrisAccess.GOOD)


static func _build(to: MassBuilder) -> void:
	to.block(SIZE, Vector3(0.0, SIZE.y * 0.5, 0.0), PANEL)
	to.box(Vector3(SIZE.x - 0.1, 0.34, 0.02), Vector3(0.0, 1.5, SIZE.z * 0.5), DARK)
	to.box(Vector3(0.3, 0.42, 0.05), Vector3(-0.2, 1.05, SIZE.z * 0.5), IrisAccess.BRASS.darkened(0.45))
	to.box(Vector3(0.02, 0.12, 0.02), Vector3(-0.2, 1.12, SIZE.z * 0.5 + 0.03), DARK)
	to.lamp(Vector3(0.14, 0.02, 0.02), Vector3(-0.2, 1.22, SIZE.z * 0.5 + 0.025), IrisAccess.BRASS, 3.0)
	to.box(Vector3(0.2, 0.2, 0.05), Vector3(0.22, 1.1, SIZE.z * 0.5), DARK)
	to.lamp(Vector3(0.09, 0.09, 0.02), Vector3(0.22, 1.1, SIZE.z * 0.5 + 0.025), IrisAccess.EYE, 3.0)
	to.lamp(Vector3(SIZE.x, 0.05, 0.04), Vector3(0.0, SIZE.y - 0.06, SIZE.z * 0.5), IrisAccess.BRASS, 2.0)

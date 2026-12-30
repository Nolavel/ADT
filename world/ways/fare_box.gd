# =============================================================================
# fare_box.gd — FareBox: what a bus wants from whoever gets in.
#
# The front door has an eye: whoever comes in there is read and charged. At the rear
# door people get off, and there hangs a box for tokens that sees nobody and stops
# nobody either. Whether somebody has paid at all, only they know (has_paid).
#
# Whoever drives gets a share of every fare.
# =============================================================================
extends Node3D
class_name FareBox

var _bus: HoverBus
var _eye := IrisAccess.new()
var _brass := IrisAccess.new()
var _has_paid: bool = false
## Taken from the eye of whoever then sat down at the wheel: they get it back.
var _taken: int = 0


func _init(bus: HoverBus) -> void:
	_bus = bus
	name = "FareBox"


func _ready() -> void:
	_eye.price = IrisRecords.FARES.bus
	_eye.idle_text = "EYE  %d" % _eye.price
	_eye.scanner_offset = Vector3(HoverBus.HALF_WIDTH + 0.02, 2.24, HoverBus.DOORS[0])
	_brass.idle_text = "TOKEN"
	_brass.idle_color = IrisAccess.BRASS
	for door in 2:
		var over: IrisAccess = [_eye, _brass][door]
		over.label = IrisAccess.make_sign("", 0.0017, 45.0)
		over.label.transform = Transform3D(Basis(Vector3.UP, PI * 0.5),
				Vector3(HoverBus.HALF_WIDTH + 0.012, 2.36, HoverBus.DOORS[door]))
		over.add_child(over.label)
		add_child(over)
	var slot := HoldSpot.new()
	slot.name = "Slot"
	slot.position = HoverBus.TOKEN_BOX - Vector3(0.15, 0.3, 0.0)
	slot.reach = 1.15
	slot.prompt_label = "FARE"
	slot.align_face_only = true
	slot.align_radius = 0.62
	slot.play_gesture_on_use = true
	slot.is_wanted = _can_drop_a_token
	slot.used.connect(_on_token_dropped)
	add_child(slot)
	_bus.boarded.connect(_on_boarded)
	_bus.left.connect(func(body: CharacterBody3D) -> void:
		if body.is_in_group(&"player"):
			_has_paid = false
			_taken = 0)
	_bus.driver_seat.taken.connect(_on_wheel_taken)


func has_paid() -> bool:
	return _has_paid


## Somebody of the crowd gets in by that door.
func let_in(door: int) -> void:
	if door == 0:
		_eye.wave_through()
	else:
		_brass.say("TOKEN", IrisAccess.GOOD, 0.7)
	var driver := _bus.driver_seat.get_sitter(0)
	if driver != null and driver.is_in_group(&"player"):
		_get_records().pay_in(driver.get_actor_id(), IrisRecords.FARES.bus_driver)


func _on_boarded(body: CharacterBody3D) -> void:
	if not body.is_in_group(&"player") or _bus.driver_seat.get_sitter(0) == body:
		return
	var at := _bus.global_transform.affine_inverse() * body.global_position
	if absf(at.z - HoverBus.DOORS[0]) > absf(at.z - HoverBus.DOORS[1]):
		return
	var before := _get_records().get_credit(body.get_actor_id())
	_has_paid = _eye.read(body) == IrisRecords.Answer.PASS
	_taken = before - _get_records().get_credit(body.get_actor_id())


func _on_wheel_taken(_place: int, body: CharacterBody3D) -> void:
	if body.is_in_group(&"player"):
		_has_paid = true
		if _taken > 0:
			_get_records().pay_in(body.get_actor_id(), _taken)
			_taken = 0


func _can_drop_a_token() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	return not _has_paid and Carriage.carrying(player) == _bus \
			and (player.get_node(^"InventoryComponent") as InventoryComponent).get_count(FareGates.TOKEN) > 0


func _on_token_dropped(player: CharacterBody3D) -> void:
	if (player.get_node(^"InventoryComponent") as InventoryComponent).take(FareGates.TOKEN) != null:
		_has_paid = true


func _get_records() -> IrisRecords:
	return get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords

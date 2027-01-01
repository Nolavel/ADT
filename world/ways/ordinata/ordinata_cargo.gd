class_name OrdinataCargo
extends InventoryComponent

# One physical well per berth. The inventory sheet owns selection, this node
# owns the right-door claim and validates each transfer against the live car.
signal requested(well: OrdinataCargo)

const ITEMS := preload("res://ui/inventory/diegetic_item_meshes.gd")
const HOLD := 0.32

var accessible := false
var _prompt: HoldPrompt
var _anchor := Marker3D.new()
var _bag: MeshInstance3D
var _loose := Node3D.new()
var _claimed := false
var _pressed := false
var _busy := false


func _exit_tree() -> void:
	_release()


func bind(bag: MeshInstance3D) -> void:
	name = "Luggage"
	_bag = bag
	_bag.visibility_range_end = 24.0
	_bag.position.y += 0.005
	_anchor.position = Vector3(0.81, 0.66, 0.51)
	_bag.get_parent().add_child(_anchor)
	_bag.get_parent().add_child(_loose)
	item_added.connect(_refresh)
	item_removed.connect(_refresh)


func focus(player: CharacterBody3D, ready_to_load: bool) -> void:
	accessible = false
	if ready_to_load and is_instance_valid(player):
		var at := _anchor.to_local(player.global_position)
		accessible = at.x > 0.24 and at.x < 1.77 and absf(at.y + 0.96) < 0.43 \
				and at.z > -1.18 and at.z < 0.55
	if not accessible or InputSystems.has_ui_overlay() or not player.is_movement_enabled():
		_release()
		return
	var interact := player.get_node_or_null(^"InteractComponent") as InteractComponent
	if interact != null and interact.is_target_in_prompt_range():
		_release()
		return
	if _claimed or InputSystems.is_interact_claimed():
		return
	_prompt = get_tree().get_first_node_in_group(HoldPrompt.GROUP_HOLD_PROMPT) as HoldPrompt
	if _prompt != null:
		InputSystems.claim_interact(self)
		_claimed = true
		_prompt.show_prompt(_anchor, "LUGGAGE", "ORDINATA")


func on_interact_claimed() -> void:
	_pressed = _claimed
	if _pressed:
		_prompt.set_holding(true)


func on_interact_held(duration: float) -> void:
	if not _pressed or not accessible or InputSystems.has_ui_overlay():
		return
	_prompt.set_progress(clampf(duration / HOLD, 0.0, 1.0))
	if duration >= HOLD:
		_release()
		requested.emit(self)


func on_interact_released(_duration: float) -> void:
	_pressed = false
	if is_instance_valid(_prompt):
		_prompt.set_holding(false)
		_prompt.set_progress(0.0)


func load_save_data(data: Dictionary) -> void:
	super.load_save_data(data)
	_refresh()


## Reject before removing anything. Inventory callbacks run synchronously.
func transfer(pack: InventoryComponent, item: ItemResource, take_out: bool) -> bool:
	if not accessible or _busy or pack == null or pack == self or item == null:
		return false
	var source := self if take_out else pack
	var target := pack if take_out else self
	if source.get_count(item.id) < 1 or not target.can_add(item):
		return false
	_busy = true
	var moved := source.take(item.id)
	var ok := target.try_add(moved)
	if not ok:
		source.try_add(moved)
	_busy = false
	return ok


func _release() -> void:
	if not _claimed:
		return
	_claimed = false
	InputSystems.release_interact(self)
	on_interact_released(0.0)
	if is_instance_valid(_prompt):
		_prompt.hide_prompt()


# One packed bag and up to three visible samples, independent of stack counts.
func _refresh(_item: ItemResource = null, _count_total: int = 0) -> void:
	for child in _loose.get_children():
		child.hide()
		child.queue_free()
	var stacks := get_stacks()
	_bag.visible = not stacks.is_empty()
	for i in mini(3, stacks.size()):
		var sample := ITEMS.build_mesh_node(stacks[i].item)
		var bounds := AABB()
		for piece: MeshInstance3D in sample.find_children("*", "MeshInstance3D", true, false):
			piece.visibility_range_end = 12.0
			bounds = bounds.merge(piece.transform * piece.get_aabb())
		var ratio := minf(1.0, 0.147 / maxf(bounds.size.x, 0.001))
		sample.scale *= ratio
		sample.position = Vector3(-0.49 + i * 0.17, 0.269 - bounds.position.y * ratio, 0.68)
		_loose.add_child(sample)

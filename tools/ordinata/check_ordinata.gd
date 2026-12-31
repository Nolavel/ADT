extends SceneTree

# Run against the imported scene, including the walkable deck, under the same settings
# as F6. The default headless run checks travel and support. Set OUT on a rendered run
# to take the same diagnostic photographs on both sides of a change.
const PREVIEW := "res://tools/ordinata/ordinata_preview.tscn"
const VIEWS := {
	"Front": [Vector3(-3.85, 1.31, -6.48), 0.61, 24.0],
	"Rear": [Vector3(-3.65, 1.84, 6.10), 0.62, 25.0],
	"Side": [Vector3(-7.44, 2.74, -0.1), 0.62, 23.0],
	"Roof": [Vector3(0.03, 8.64, 1.8), 0.64, 37.0],
	"Nose": [Vector3(0.08, 1.275, -6.3), 0.61, 24.0],
	"Quarter": [Vector3(-3.28, 1.48, -2.48), 0.916, 28.0],
	"Right": [Vector3(4.28, 1.21, -5.7), 0.64, 25.0],
	"FenderL": [Vector3(-2.92, 1.545, -4.4), 0.735, 15.0, Vector3(-0.72, 0.735, -1.42)],
	"FenderR": [Vector3(2.92, 1.545, -4.4), 0.735, 15.0, Vector3(0.72, 0.735, -1.42)],
	"Gear": [Vector3(-2.79, 0.075, -2.25), 0.26, 39.0, Vector3(-0.84, 0.26, -1.38)],
	"Open": [Vector3(-5.18, 2.34, -2.48), 0.93, 31.0],
	"Entry": [Vector3(-2.65, 0.81, 0.58), 0.73, 49.0],
}

var _car: Node3D
var _player: CharacterBody3D
var _lens: Camera3D
var _out := ""
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_out = OS.get_environment("OUT")
	if not _out.is_empty():
		if DisplayServer.get_name() == "headless" or not _out.is_absolute_path() \
				or DirAccess.make_dir_recursive_absolute(_out) != OK:
			push_error("Capture needs a display driver and an absolute OUT directory.")
			quit(1)
			return
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
	if change_scene_to_file(PREVIEW) != OK:
		quit(1)
		return
	await scene_changed
	# The world builds its systems on the first idle frame, after _ready.
	for frame in 8:
		if get_first_node_in_group(&"player") != null:
			break
		await process_frame
	_player = get_first_node_in_group(&"player") as CharacterBody3D
	_car = current_scene.get_node_or_null("Ordinata") as Node3D
	if _player == null or _car == null:
		push_error("The city or the preview vehicle did not load.")
		quit(1)
		return
	await _wait(44)
	var spawn := _car.to_local(_player.global_position)
	_check(absf(spawn.y + 0.30) < 0.03 and spawn.length() < 4.0, "Player missed the pad")
	_check(_car.get_node("Model").find_children("Leaf*", "", false, false).size() == 2,
			"Expected exactly two leaves")
	for panel in ["Coach", "LeafL", "LeafR"]:
		var part := _car.get_node("Model/" + panel) as MeshInstance3D
		_check(part.mesh.get_surface_count() == 2, panel + " lost its glass")
		if part.mesh.get_surface_count() == 2:
			var inner := part.get_surface_override_material(1)
			_check(inner != null and inner.next_pass != null and
					inner.render_priority < inner.next_pass.render_priority,
					panel + " must draw inside glass before outside glass")
	for end in ["FL", "FR", "RL", "RR"]:
		var rotor := _car.get_node("Model/Impeller" + end) as Node3D
		var duct := _car.get_node("Model/Duct" + end) as Node3D
		_check(rotor.position.is_equal_approx(duct.position), "Rotor pivot drift " + end)
		var axis := Vector3.UP.rotated(Vector3.BACK, signf(duct.position.x) * deg_to_rad(31.0))
		_check((duct.basis * axis).is_equal_approx(Vector3.UP), "Duct not level " + end)
	var shoes := _car.get_node("Model/Shoes") as MeshInstance3D
	var feet := shoes.transform * shoes.get_aabb()
	_check(absf(feet.position.y + 0.30) < 0.001 and _car.supported(), "Feet above or below deck")
	# Resolve scripts after the autoloads exist in --script mode.
	var save := get_first_node_in_group(&"save_system")
	var probe: Script = load("res://tools/ordinata/ordinata_preview.gd")
	_check(save != null and save.get_script() == probe.WalkaroundSave, "Live save system in preview")
	await _check_door(-1)
	await _check_door(1)
	if not _out.is_empty() and not _failed:
		await _shoot()
	elif not _failed:
		await _check_landing_and_exit()
	if not _failed:
		print("[Ordinata] PASS four supports, two leaves, level steps, glass, pivots and save isolation")
	unload_current_scene()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


func _check_door(side: int) -> void:
	var letter := "L" if side < 0 else "R"
	var leaf := _car.get_node("Model/Leaf" + letter) as Node3D
	var other := _car.get_node("Model/Leaf" + ("R" if side < 0 else "L")) as Node3D
	var step := _car.get_node("Model/Step" + letter) as Node3D
	var rest := step.transform
	var arms := _car.get_node("Model").find_children("Link" + letter + "*", "MeshInstance3D", false, false)
	_check(arms.size() == 4, "Missing tread arms " + letter)
	var start := _player.global_position
	_player.teleport_to(_car.to_global(Vector3(side * 2.25, -0.2, 0.0)))
	var half := roundi(0.58 * Engine.physics_ticks_per_second)
	await _wait(half)
	_check(absf(leaf.rotation_degrees.z * side - 51.0) < 9.0, "Door mid-travel " + letter)
	_check(step.position.x * side < 0.88, "Tread swung out before the door " + letter)
	await _wait(half + 10)
	_check(absf(_car.to_local(_player.global_position).y + 0.3) < 0.03, "No floor at " + letter)
	_check(absf(leaf.rotation_degrees.z * side - 102.0) < 0.1, "Door lift " + letter)
	_check(is_zero_approx(other.rotation.z), "Both doors opened")
	_check(step.position.x * side > 1.15 and absf(step.position.y + 0.0196) < 0.001 \
			and step.basis.is_equal_approx(rest.basis), "Tread deployment " + letter)
	for arm: Node3D in arms:
		_check(absf(arm.rotation_degrees.z * side - 161.55) < 0.1, "Tread arm " + arm.name)
	_player.teleport_to(start)
	await _wait(2 * half + 10)
	for arm: Node3D in arms:
		_check(is_zero_approx(arm.rotation.z), "Arm did not stow " + arm.name)
	_check(is_zero_approx(leaf.rotation.z) and step.transform.is_equal_approx(rest),
			"Failed to stow " + letter)


func _fixture(at: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.collision_layer = layer
	body.add_child(shape)
	current_scene.add_child(body)
	body.global_transform = _car.global_transform.translated_local(at)
	return body


func _check_landing_and_exit() -> void:
	var pad := _car.global_transform
	_car.global_position.y += 10.0
	var ledge := _fixture(Vector3(0, -0.35, -0.8), Vector3(2, 0.1, 2.2), CollisionLayers.FLOOR)
	await _wait(4)
	_check(not _car.supported(), "A deck under the front pair alone allowed parking")
	ledge.queue_free()
	_car.global_transform = pad
	var seat := _car.get_node("DriverSeat")
	var component := _player.get_node("SeatComponent")
	var sitting := _player.get_node("Sitting")
	var hz := Engine.physics_ticks_per_second
	_player.teleport_to(_car.to_global(Vector3(-2.08, -0.20, 0.06)))
	await _wait(ceili(1.45 * hz))
	component.on_interact_claimed()
	component.on_interact_held(0.38)
	component.on_interact_released(0.38)
	await _wait(ceili(2.55 * hz))
	_check(sitting.is_sitting() and root.get_node("PlayerState").current_hover == _car,
			"Driver did not take control")
	var leaf := _car.get_node("Model/LeafL") as Node3D
	var yoke := _car.get_node("Model/Yoke") as Node3D
	_check(is_zero_approx(leaf.rotation.z) and absf(yoke.position.z + 0.268) < 0.001,
			"Door not shut or yoke out of reach")
	# Step the normal drive demand on a fixed frame so this also works headless.
	_car.set_physics_process(false)
	for tick in 75:
		_car._advance(Vector3.UP, 1.0 / 60.0)
	_car.set_physics_process(true)
	await _wait(4)
	var shoes := _car.get_node("Model/Shoes") as Node3D
	var sleeves := _car.get_node("Model/Sleeves") as Node3D
	_check(seat.is_locked and _car.global_position.y > pad.origin.y + 2.0 and
			absf(shoes.position.y - 0.386) < 0.001 and absf(sleeves.position.y - 0.193) < 0.001,
			"Flight allowed dismount or gear failed to retract")
	_car.set_physics_process(false)
	for tick in 120:
		_car._advance(Vector3.DOWN, 1.0 / 60.0)
	_car.set_physics_process(true)
	await _wait(hz)
	_check(_car.global_position.distance_to(pad.origin) < 0.001 and _car.supported()
			and is_zero_approx(shoes.position.y) and is_zero_approx(sleeves.position.y),
			"Landing missed the original contact plane")
	var wall := _fixture(Vector3(-1.45, 0.52, 0.06), Vector3(0.1, 1.6, 0.4), CollisionLayers.WALL)
	await _wait(4)
	sitting.stand()
	_check(seat.is_locked and not sitting.is_getting_up(), "Blocked step allowed dismount")
	wall.queue_free()
	await _wait(5)
	_check(not seat.is_locked, "Clear path stayed locked")
	sitting.stand()
	await _wait(ceili(hz * 0.5))
	_check(not sitting.is_getting_up() and leaf.rotation.z < -0.15, "Dismount before door lift")
	await _wait(ceili(hz * 2.2))
	var at := _car.to_local(_player.global_position)
	_check(not sitting.is_sitting() and _player.is_on_floor() and
			at.distance_to(Vector3(-2.08, -0.30, 0.06)) < 0.04, "Exit missed the deck")
	if not _failed:
		print("[Ordinata] PASS deck edge, pilot, lift, landing, blocked step and timed exit")


func _shoot() -> void:
	await _save_frame("Player")
	# The reticle is parented to the 3D player. Hide that Control separately.
	for cursor in get_nodes_in_group(&"mouse_cursor_ui"):
		cursor.hide()
	root.get_node("InputSystems").key_hints_enabled = false
	_player.visible = false
	_player.set_physics_process(false)
	_player.get_node("SeatComponent").set_physics_process(false)
	_lens = Camera3D.new()
	# Cuts after waiting on a physics tick must not inherit the previous angle.
	_lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(_lens)
	_lens.far = 2400.0
	_lens.near = 0.08
	_lens.make_current()
	for layer in root.get_children():
		if layer is CanvasLayer:
			for piece in layer.get_children():
				if piece is CanvasItem and piece.name != &"GrainEffect":
					piece.hide()
	# The key hints dissolve over time, even when their parent HUD is hidden.
	await _wait(Engine.physics_ticks_per_second)
	var initial := _player.global_position
	for title: String in VIEWS:
		if title == "Open":
			_player.global_position = _car.to_global(Vector3(-2.25, -0.3, 0))
			await _wait(2 * Engine.physics_ticks_per_second)
		await _look(title, title)
	_player.global_position = initial
	await _wait(2 * Engine.physics_ticks_per_second)
	for system in current_scene.get_children():
		if system.has_method(&"set_preview_override"):
			system.set_preview_override(12.0)
			await _look("Front", "Noon")
			system.set_preview_override(20.3)
			await _look("Front", "Dusk")
			system.set_preview_override(23.2)
			await _look("Rear", "Tail")


func _look(key: String, title: String) -> void:
	var shot: Array = VIEWS[key]
	_lens.fov = shot[2]
	var aim: Vector3 = shot[3] if shot.size() > 3 else Vector3.UP * shot[1]
	_lens.look_at_from_position(_car.to_global(shot[0]), _car.to_global(aim))
	_lens.reset_physics_interpolation()
	await _save_frame(title)


func _save_frame(title: String) -> void:
	await process_frame
	for frame in 2:
		RenderingServer.force_draw(false, 1.0 / 30.0)
	var image := root.get_texture().get_image()
	var path := _out.path_join(title + ".png")
	_check(image != null and image.save_png(path) == OK, "Cannot save " + path)
	print("[Ordinata] ", path)


func _wait(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error("[Ordinata] " + message)
		_failed = true

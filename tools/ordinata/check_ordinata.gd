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
	# Resolve scripts after the autoloads exist in --script mode.
	var save := get_first_node_in_group(&"save_system")
	var probe: Script = load("res://tools/ordinata/ordinata_preview.gd")
	_check(save != null and save.get_script() == probe.WalkaroundSave, "Live save system in preview")
	await _check_door(-1)
	await _check_door(1)
	if not _out.is_empty() and not _failed:
		await _shoot()
	if not _failed:
		print("[Ordinata] PASS planted feet, two leaves, level steps, glass, pivots and save isolation")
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


func _shoot() -> void:
	await _save_frame("Player")
	# The reticle is parented to the 3D player. Hide that Control separately.
	for cursor in get_nodes_in_group(&"mouse_cursor_ui"):
		cursor.hide()
	root.get_node("InputSystems").key_hints_enabled = false
	_player.visible = false
	_player.set_physics_process(false)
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
			system.set_preview_override(20.3)
			await _look("Front", "Dusk")
			system.set_preview_override(23.2)
			await _look("Rear", "Tail")


func _look(key: String, title: String) -> void:
	var shot: Array = VIEWS[key]
	_lens.fov = shot[2]
	_lens.look_at_from_position(_car.to_global(shot[0]), _car.to_global(Vector3.UP * shot[1]))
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

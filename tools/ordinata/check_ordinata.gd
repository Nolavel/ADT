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
	"Gear": [Vector3(-3.28, -0.026, -1.35), -0.04, 29.0],
	"Profile": [Vector3(-3.11, 0.345, -0.08), 0.41, 61.0],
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
	var city := OS.get_cmdline_user_args().has("--city")
	var orphan_baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if change_scene_to_file("res://world/world.tscn" if city else PREVIEW) != OK:
		quit(1)
		return
	await scene_changed
	# The world builds its systems on the first idle frame, after _ready.
	for frame in 8:
		if get_first_node_in_group(&"player") != null:
			break
		await process_frame
	_player = get_first_node_in_group(&"player") as CharacterBody3D
	_car = current_scene.get_node_or_null("AirTraffic/OrdinataBelt14") as Node3D
	if _player == null or _car == null:
		push_error("The city or the preview vehicle did not load.")
		quit(1)
		return
	await _wait(44)
	if city:
		await _check_city()
		unload_current_scene()
		await process_frame
		await process_frame
		var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - orphan_baseline
		_check(orphans <= 0, "City left %d orphan nodes after unloading the five berths" % orphans)
		quit(1 if _failed else 0)
		return
	var spawn := _car.to_local(_player.global_position)
	_check(absf(spawn.y + 0.16) < 0.03 and spawn.length() < 4.0, "Player missed the pad")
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
		var duct := _car.get_node("Model/Duct" + end) as MeshInstance3D
		_check(rotor.position.is_equal_approx(duct.position), "Rotor pivot drift " + end)
		var axis := Vector3.UP.rotated(Vector3.BACK, signf(duct.position.x) * deg_to_rad(31.0))
		_check((duct.basis * axis).is_equal_approx(Vector3.UP), "Duct not level " + end)
		var motor := duct.get_surface_override_material(0) as ShaderMaterial
		_check(motor != null and motor.shader == preload("res://vfx/shaders/ordinata_duct.gdshader"),
				"Duct lost its finish " + end)
		if DisplayServer.get_name() != "headless":
			var painted: Variant = duct.get_instance_shader_parameter(&"axle_xy")
			_check(painted is Vector2 and painted.is_equal_approx(Vector2(axis.x, axis.y)),
					"Turned rings not aligned with thrust " + end)
	var pan := _car.get_node("Model/Keel") as MeshInstance3D
	var feet := pan.transform * pan.get_aabb()
	_check(absf(feet.position.y + 0.16) < 0.001 and _car.supported(), "Feet above or below deck")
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
		print("[Ordinata] PASS one belly pan, two leaves, level steps, glass, pivots and save isolation")
	unload_current_scene()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


## F5. Visit each real berth with the same pilot. Leave every other car parked.
func _check_city() -> void:
	var cars := current_scene.get_node("AirTraffic").find_children("Ordinata*", "", false, false)
	var hz := Engine.physics_ticks_per_second
	var sitting := _player.get_node("Sitting")
	var component := _player.get_node("SeatComponent")
	var state := root.get_node("PlayerState")
	var start := _player.global_position
	_check(cars.size() == 5, "Missing or duplicate city coupe")
	_check(current_scene.get_node("StreamContainer/HoverTest").get_script() == load(
			"res://world/ways/hover_car.gd"), "Lost starter taxi")
	for car: Node3D in cars:
		var pad := car.global_transform.translated_local(Vector3.UP * 0.14)
		var label := str(car.name) + " "
		if car.name == &"OrdinataCaldera":
			_check(start.distance_to(pad.origin) < 40.0, "Starter too far from lane")
		await _check_well(car, label)
		if _failed:
			return
		_player.teleport_to(car.to_global(Vector3(-2.08, -0.06, 0.06)))
		await _wait(ceili(1.55 * hz))
		_check(car.supported() and car.driver_seat.accessible, label + "no footing or door")
		_check(car._wash == null and car.driver_seat.caption == "ORDINATA",
				label + "idle emitter or missing identification")
		component.on_interact_claimed()
		component.on_interact_held(0.38)
		component.on_interact_released(0.38)
		await _wait(ceili(2.55 * hz))
		_check(sitting.is_sitting() and state.current_hover == car, label + "no control")
		if _failed:
			return
		_check(not car.driver_seat.is_locked, label + "blocked exit")
		if car.name == &"OrdinataCaldera":
			var eye := root.get_camera_3d().global_position
			_check(car.to_local(eye).z > 5.4, "Station pushed the chase camera into the roof")
		car.set_physics_process(false)
		var rise := false
		var descent := false
		for tick in 67:
			car._advance(Vector3.UP, 1.0 / 60.0)
			car._wash.advance(car, car._rig, car._drive, 0.0, 1.0 / 60.0)
			rise = rise or car._wash.visible
		_check(car.global_position.y > pad.origin.y + 2.0, label + "blocked launch")
		# Wait out the launch cloud. A second cloud must come from new surface hits.
		for tick in 100:
			car._wash.advance(car, car._rig, car._drive, 0.0, 1.0 / 60.0)
		_check(rise and not car._wash.visible, label + "launch wash absent or followed hull")
		for tick in 120:
			car._advance(Vector3.DOWN, 1.0 / 60.0)
			car._wash.advance(car, car._rig, car._drive, 0.0, 1.0 / 60.0)
			descent = descent or car._wash.visible
		car.set_physics_process(true)
		await _wait(ceili(hz * 1.5))
		_check(descent and not car._wash.visible, label + "landing wash absent or stuck")
		_check(car.global_position.distance_to(pad.origin) < 0.01 and car.supported(),
				label + "missed return")
		sitting.stand()
		await _wait(ceili(2.75 * hz))
		_check(not sitting.is_sitting() and _player.is_on_floor() and state.current_hover == null
				and car.to_local(_player.global_position).distance_to(car.EXIT) < 0.05,
				label + "failed dismount")
		if _failed:
			return
		print("[Ordinata] PASS ", label, pad.origin, " board, lift, park and leave")


## Reach the actual right ledge at every berth. Run against the shipped UI,
## then round-trip the same primitive records as SaveSystem without touching a slot.
func _check_well(car: Node3D, label: String) -> void:
	var hz := Engine.physics_ticks_per_second
	var well := car.get_node("Luggage")
	var pack := _player.get_node("InventoryComponent")
	var sheet := root.find_child("InventorySheet", true, false)
	var traffic := current_scene.get_node("AirTraffic")
	var bag := car.get_node("Model/Holdall") as MeshInstance3D
	var item := load("res://data/items/kelp_crumb.tres")
	var old_count: int = pack.get_count(item.id)
	var ground := car.global_position.y - 0.16
	_player.teleport_to(car.to_global(Vector3(1.96, -0.05, 0.15)))
	await _wait(ceili(1.5 * hz))
	print("[Ordinata] ", label, "right ", car.to_local(_player.global_position),
			" ready ", well.accessible, " claimed ", well._claimed)
	_check(well.accessible and well._claimed and not bag.visible and _player.is_on_floor(),
			label + "missed right door")
	_check(absf(car.global_position.y - ground - 0.30) < 0.003, label + "boarding lift")
	_check(car.get_node("Model/FoldR").rotation_degrees.x < -40.0, label + "seat back")
	if _failed:
		return
	pack.try_add(item)
	well.on_interact_claimed()
	well.on_interact_held(0.4)
	_check(sheet.is_open() and sheet._cargo == well, label + "no luggage sheet")
	if _failed:
		return
	for i in sheet._entries.size():
		if sheet._entries[i].item_id == item.id:
			sheet._trigger_primary(i)
			break
	_check(bag.visible and well.get_count(item.id) == 1 and pack.get_count(item.id) == old_count,
			label + "stow failed")
	var data: Dictionary = JSON.parse_string(JSON.stringify(traffic.get_save_data()))
	traffic.load_missing_save_data()
	_check(not bag.visible and well.get_count(item.id) == 0, label + "old save retained luggage")
	traffic.load_save_data(data)
	for other in traffic.luggage():
		_check(other.get_count(item.id) == (1 if other == well else 0), label + "crossed holds")
	sheet._switch_side()
	var limit: float = pack.max_carry_weight
	pack.max_carry_weight = 0.0
	sheet._trigger_primary(0)
	_check(well.get_count(item.id) == 1, label + "lost item on overweight")
	pack.max_carry_weight = limit
	sheet._trigger_primary(0)
	_check(not bag.visible and well.get_count(item.id) == 0
			and pack.get_count(item.id) == old_count + 1, label + "retrieve failed")
	sheet.close_overlay()
	pack.take(item.id)
	_player.teleport_to(car.to_global(Vector3(-1.35, -0.18, -3.34)))
	await _wait(ceili(hz * 1.5))
	_check(not well.accessible and not well.transfer(pack, item, false)
			and absf(car.global_position.y - ground - 0.16) < 0.003, label + "did not settle")


func _check_door(side: int) -> void:
	var letter := "L" if side < 0 else "R"
	var leaf := _car.get_node("Model/Leaf" + letter) as Node3D
	var other := _car.get_node("Model/Leaf" + ("R" if side < 0 else "L")) as Node3D
	var step := _car.get_node("Model/Step" + letter) as MeshInstance3D
	var rest := step.transform
	var arms := _car.get_node("Model").find_children("Link" + letter + "*", "MeshInstance3D", false, false)
	_check(arms.size() == 4, "Missing tread arms " + letter)
	var start := _player.global_position
	_player.teleport_to(_car.to_global(Vector3(side * 2.25, -0.2, 0.0)))
	var deck := _car.global_position.y - 0.16
	var half := roundi(0.58 * Engine.physics_ticks_per_second)
	await _wait(half)
	_check(absf(leaf.rotation_degrees.z * side - 51.0) < 9.0, "Door mid-travel " + letter)
	_check(step.position.x * side < 0.88, "Tread swung out before the door " + letter)
	for tick in half + 10:
		await physics_frame
		_check_tread(step, deck)
	_check(absf(_car.to_local(_player.global_position).y + 0.3) < 0.03, "No floor at " + letter)
	_check(absf(leaf.rotation_degrees.z * side - 102.0) < 0.1, "Door lift " + letter)
	_check(is_zero_approx(other.rotation.z), "Both doors opened")
	_check(step.position.x * side > 1.15 and absf(step.position.y + 0.0196) < 0.001 \
			and step.basis.is_equal_approx(rest.basis), "Tread deployment " + letter)
	for arm: Node3D in arms:
		_check(absf(arm.rotation_degrees.z * side - 161.55) < 0.1, "Tread arm " + arm.name)
	_player.teleport_to(start)
	for tick in 2 * half + 10:
		await physics_frame
		_check_tread(step, deck)
	for arm: Node3D in arms:
		_check(is_zero_approx(arm.rotation.z), "Arm did not stow " + arm.name)
	_check(is_zero_approx(leaf.rotation.z) and step.transform.is_equal_approx(rest),
			"Failed to stow " + letter)


func _check_tread(step: MeshInstance3D, deck: float) -> void:
	var bottom := (step.global_transform * step.get_aabb()).position.y
	_check(bottom - deck > 0.052, "Tread lost ground clearance")
	var pan := _car.get_node("Model/Keel") as MeshInstance3D
	var rubber := (pan.global_transform * pan.get_aabb()).position.y
	_check(absf(rubber - deck) < 0.001, "Pads moved with the body")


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
	var ledge := _fixture(Vector3(0, -0.21, -0.8), Vector3(2, 0.1, 2.2), CollisionLayers.FLOOR)
	await _wait(4)
	_check(not _car.supported(), "A deck under the front of the pan alone allowed parking")
	ledge.queue_free()
	_car.global_transform = pad
	var stop := _fixture(Vector3(0, -0.10, 0), Vector3(0.10, 0.12, 0.12), CollisionLayers.WALL)
	await _wait(3)
	_check(not _car.supported(), "A block between the pads did not inhibit the pan")
	stop.queue_free()
	await _wait(3)
	_check(_car.supported(), "Empty bay stayed blocked")
	pad = pad.translated_local(Vector3.UP * 0.14)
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
	await _check_switches()
	# Step the normal drive demand on a fixed frame so this also works headless.
	_car.set_physics_process(false)
	for tick in 16:
		_car._advance(Vector3.UP, 1.0 / 60.0)
	_check_cassette()
	_check(_car.global_transform.is_equal_approx(pad), "Moved during retraction")
	for tick in 22:
		_car._advance(Vector3.ZERO, 1.0 / 60.0)
	_check(is_zero_approx(_car._stowed), "Cancelled lift did not park")
	for tick in 75:
		_car._advance(Vector3.UP, 1.0 / 60.0)
	_car.set_physics_process(true)
	await _wait(4)
	var pan := _car.get_node("Model/Keel") as Node3D
	var shield := _car.get_node("Model/Shield1") as Node3D
	_check(seat.is_locked and _car.global_position.y > pad.origin.y + 2.0 and
			absf(pan.position.y - 0.304) < 0.001 and absf(shield.position.y - 0.2432) < 0.001,
			"Flight allowed dismount or gear failed to retract")
	_check(not _car.get_node("DeckContact").visible, "Deck contact followed the car into flight")
	await _check_governor()
	_car.set_physics_process(false)
	for tick in 120:
		_car._advance(Vector3.DOWN, 1.0 / 60.0)
	_car.set_physics_process(true)
	await _wait(hz)
	_check(_car.global_position.distance_to(pad.origin) < 0.001 and _car.supported()
			and is_zero_approx(pan.position.y) and is_zero_approx(shield.position.y)
			and _car.get_node("DeckContact").visible,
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
		print("[Ordinata] PASS edge, blocked pan, cancelled lift, pilot, landing, blocked step and exit")
	_check_vectoring()


## Exercise the same one-tick edges as the pilot. Keep physical input in InputSystems.
func _tap(action: StringName) -> void:
	root.get_node("InputSystems")._latch_edge(action)
	await _wait(4)


func _check_switches() -> void:
	var kit: RefCounted = _car.equipment
	var hz := Engine.physics_ticks_per_second
	_check(kit.sky != null and _car.get_pilot_hints().entries.size() == 5, "Missing clock or hints")
	await _tap(&"sprint")
	_check(_car.cruise_speed == 0.0, "Cruise engaged on the pad")
	var roof := _fixture(Vector3.UP * 4.0, Vector3(4, 0.2, 6), CollisionLayers.FLOOR)
	await _wait(ceili(0.42 * hz))
	var pair: Array = kit.optics.lights
	_check(pair.size() == 2 and kit.lamps == 0, "Missing automatic light pair")
	for i in pair.size():
		var lens := Vector3(-0.726 if i == 0 else 0.726, 0.691, -2.087)
		_check(pair[i].position.distance_to(lens) < 0.02 and pair[i].visible
				and pair[i].has_node("Scatter"), "Light missed lens under cover")
	roof.queue_free()
	await _tap(&"hover_lamps")
	var dipped: float = pair[0].spot_range
	var aim: float = pair[0].rotation.x
	for lamp: SpotLight3D in pair:
		_check(kit.lamps == 1 and lamp.visible and lamp.light_projector != null
				and lamp.shadow_enabled, "No projected low beam")
	await _tap(&"hover_lamps")
	for lamp: SpotLight3D in pair:
		_check(kit.lamps == 2 and lamp.spot_range > dipped and lamp.rotation.x > aim, "No long throw")
	await _tap(&"hover_lamps")
	_check(kit.lamps == 3 and not pair[0].visible and not pair[1].visible, "Blackout ignored")
	await _tap(&"hover_hazards")
	_check(kit.flashing, "Dark hazard switch")
	await _wait(ceili(0.39 * hz))
	_check(not kit.flashing and kit.hazards, "Flasher stuck")
	await _tap(&"hover_hazards")
	await _tap(&"hover_lamps")
	await _tap(&"hover_horn")
	_check(kit.horn, "A short horn tap vanished")
	await _wait(ceili(0.25 * hz))
	_check(not kit.horn, "Horn stuck")
	await _tap(&"hover_wiper")
	await _tap(&"hover_wiper")
	await _tap(&"hover_wiper")
	_check(kit.wiper.mode == 3 and kit.wiper.position > 0.0, "Blade stopped mid-stroke")
	await _wait(ceili(1.32 * hz))
	_check(kit.wiper.position == 0.0, "Blade did not park")
	await _tap(&"hover_wiper")
	kit.wiper.advance(0.55, 1.0, true)
	_check(kit.wiper.wet > 0.21 and kit.wiper.position > 0.8, "Condensation ignored")
	if not _failed:
		print("[Ordinata] PASS cover, lamps, hazards, horn, wiper modes and moisture")


func _check_governor() -> void:
	var origin := _car.global_transform
	var forward: Vector3 = _car._drive.get_forward()
	_check(_car._trail.engines.size() == 4, "Missing nozzle roots")
	for end in ["FL", "FR", "RL", "RR"]:
		var jet := _car.get_node("Model/Duct" + end + "/Jet") as MeshInstance3D
		_check(jet.visible, "Hover without exhaust " + end)
	_car._drive.speed = 15.0
	_car.velocity = forward * 15.0
	await _tap(&"sprint")
	var captured: float = _car.cruise_speed
	await _wait(8)
	_check(captured > 10.0 and absf(_car.indicated_speed() - captured) < 0.01, "Speed drift")
	await _tap(&"move_backward")
	_check(_car.cruise_speed == 0.0 and _car.equipment.brake > 0.0, "Brake did not release hold")
	await _tap(&"sprint")
	_check(_car.cruise_speed > 0.0, "Could not engage again")
	var wall := _fixture(Vector3(0, 0, -3.6), Vector3(7, 7, 0.4), CollisionLayers.WALL)
	await _wait(ceili(0.42 * Engine.physics_ticks_per_second))
	_check(_car.cruise_speed == 0.0, "Held throttle against a wall")
	wall.queue_free()
	# Put the vehicle above the original pads for the separate landing and exit run.
	_car._drive.speed = 0.0
	_car.velocity = Vector3.ZERO
	_car.global_transform = origin
	_car.reset_physics_interpolation()
	if not _failed:
		print("[Ordinata] PASS four jets, cruise, brake and collision release")


func _check_cassette() -> void:
	var pan := _car.get_node("Model/Keel") as Node3D
	_check(pan.position.y > 0.12 and pan.position.y < 0.18, "Pan missed mid-stroke")
	for i in range(1, 5):
		var guard := _car.get_node("Model/Shield" + str(i)) as Node3D
		_check(absf(guard.position.y - pan.position.y * (5 - i) / 5.0) < 0.0001,
				"Guard out of sequence")
	for end in ["Front", "Rear"]:
		var z := -1.0 if end == "Front" else 1.0
		for blade in ["Inner", "Outer"]:
			var link := _car.get_node("Model/" + end + blade) as Node3D
			var sign_y := 1.0 if blade == "Outer" else -1.0
			var pin := Vector3(0.0, 0.1595 * sign_y, z * sqrt(0.4 * 0.4 - 0.1595 * 0.1595))
			var slider := link.transform * pin
			var fixed_pin := link.transform * -pin
			var upper := 0.078
			var lower := -0.241 + pan.position.y
			_check(absf(fixed_pin.z - z * 0.395) < 0.0001 and
					absf(fixed_pin.y - (lower if sign_y > 0.0 else upper)) < 0.0001 and
					absf(slider.y - (upper if sign_y > 0.0 else lower)) < 0.0001,
					"Bearing left its slot " + link.name)


func _jets(end: String) -> Vector3:
	var jets := Vector3.ZERO
	for side in ["L", "R"]:
		var duct := _car.get_node("Model/Duct" + end + side) as Node3D
		jets += duct.basis * Vector3.DOWN.rotated(Vector3.BACK,
				signf(duct.position.x) * deg_to_rad(31.0))
	return jets * 0.5


func _check_vectoring() -> void:
	# Inspect the imported axes after undoing the model's built-in toe angle.
	for direction: float in [-1.0, 1.0]:
		for tick in 32:
			_car._rig.vector_thrust(1.0, Vector3(0, 9.81, direction * 17.0), 0.0, true, 1.0/60.0)
		for end in ["F", "R"]:
			_check(_jets(end).z * direction < -0.44, "Jet failed to reverse " + end)
		for tick in 32:
			_car._rig.vector_thrust(1.0, Vector3.UP * 9.81, direction * 2.0, true, 1.0/60.0)
		_check(_jets("F").x * direction < -0.07 and _jets("R").x * direction > 0.07,
				"Fore and aft pairs lost yaw authority")
	_car._rig.vector_thrust(0.0, Vector3.UP, 0.0, false, 0.0)
	_check(_jets("F").is_equal_approx(Vector3.DOWN) and _jets("R").is_equal_approx(Vector3.DOWN),
			"Parked jets did not level")
	if not _failed:
		print("[Ordinata] PASS acceleration, braking, both yaw directions and rest")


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

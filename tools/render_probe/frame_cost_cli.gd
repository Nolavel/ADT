# =============================================================================
# frame_cost_cli.gd — what one frame costs the GPU, and which system is to blame.
#
#   godot --path . -s res://tools/render_probe/frame_cost_cli.gd
#   godot --path . -s res://tools/render_probe/frame_cost_cli.gd -- spawn high
#
# The words after -- pick places out of PLACES.
# Puts the player and a camera in a few places of the city, waits until everybody is
# there, and measures. Then it hides one system after the other and looks how much less
# there is to do. It opens a window: what it says is about the machine it runs on.
# =============================================================================
extends SceneTree

## Title: camera, what it looks at, hour of the day.
const PLACES: Dictionary[String, Array] = {
	"spawn, noon": [Vector3(220.0, 131.8, -140.0), Vector3(0.0, 140.0, 60.0), 13.0],
	"the Bimini Line, night": [Vector3(318.6, 111.7, -176.5), Vector3(352.0, 113.0, -177.1), 20.0],
	"over the ice, noon": [Vector3(1636.0, 84.4, 150.0), Vector3(1560.0, 150.0, 300.0), 13.0],
	"the Manifold, night": [Vector3(120.0, 1549.4, 240.0), Vector3(60.0, 1551.0, 268.0), 22.0],
	"high up, noon": [Vector3(900.0, 900.0, 1500.0), Vector3(0.0, 150.0, 0.0), 13.0],
}
const SETTLE_TICKS: int = 150
## Whichever is reached first.
const FRAMES: int = 40
const SECONDS: float = 1.5
const WORST: int = 7

var _viewport: RID
var _camera: Camera3D


func _initialize() -> void:
	change_scene_to_file("res://world/world.tscn")
	_run()


func _run() -> void:
	while get_first_node_in_group(&"incident_registry") == null:
		await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	_camera = Camera3D.new()
	_camera.far = 11000.0
	root.add_child(_camera)
	print("[FrameCost] %s, %s" % [RenderingServer.get_video_adapter_name(), root.size])
	var wanted := OS.get_cmdline_user_args()
	for title in PLACES:
		if wanted.is_empty() or Array(wanted).any(func(word: String) -> bool: return title.containsn(word)):
			await _look_from(title)
	quit()


func _look_from(title: String) -> void:
	var player := get_first_node_in_group(&"player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = PLACES[title][0]
	_camera.look_at_from_position(PLACES[title][0], PLACES[title][1])
	_camera.make_current()
	for system in current_scene.get_children():
		if system.has_method(&"get_hour_of_day"):
			system.set(&"total_game_hours", 24.0 + float(PLACES[title][2]))
		elif system.has_method(&"_on_minute_passed"):
			system.call(&"_on_minute_passed", PLACES[title][2])
	paused = false
	for _tick in SETTLE_TICKS:
		await physics_frame
	var was := current_scene.process_mode
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	var all := await _measure()
	print("[FrameCost] %s: %.1f frames a second, GPU %.2f ms, CPU %.2f ms to draw, %d draw calls" % [
		title, 1000.0 / all.x, all.y, all.z,
		RenderingServer.viewport_get_render_info(_viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	var costs: Array[Array] = []
	for system in current_scene.get_children():
		if not system is Node3D or not (system as Node3D).visible or system == player:
			continue
		(system as Node3D).visible = false
		var without := await _measure()
		(system as Node3D).visible = true
		costs.append([all.y - without.y, system.name])
	## Only in the streets (EnvironmentLightingSystem).
	var environment := root.find_world_3d().environment
	if environment != null and environment.ssr_enabled:
		environment.ssr_enabled = false
		var dull := await _measure()
		environment.ssr_enabled = true
		costs.append([all.y - dull.y, "the reflections of wet stone"])
	costs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for cost in costs.slice(0, WORST):
		print("[FrameCost]   %6.2f ms  %s" % cost)
	current_scene.process_mode = was


## Of one frame, milliseconds: from one to the next, on the GPU, on the CPU.
func _measure() -> Vector3:
	for _frame in 3:
		await process_frame
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	var from := Time.get_ticks_usec()
	while gpu.size() < FRAMES and (Time.get_ticks_usec() - from < SECONDS * 1e6 or gpu.size() < 3):
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(_viewport))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(_viewport) + RenderingServer.get_frame_setup_time_cpu())
	var each := (Time.get_ticks_usec() - from) / 1000.0 / gpu.size()
	gpu.sort()
	cpu.sort()
	return Vector3(each, gpu[gpu.size() / 2], cpu[cpu.size() / 2])

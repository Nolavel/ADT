# =============================================================================
# plan_tubes_cli.gd — runs TubePlanner in the finished world and writes its plans:
#   godot --headless --script res://tools/way_planner/plan_tubes_cli.gd
# Takes minutes. With `-- 2` behind it only the network of that stratum
# (WorldSystems.DECK_LEVELS) is planned, and three of them may run side by side.
# =============================================================================
extends SceneTree


func _initialize() -> void:
	change_scene_to_file("res://world/world.tscn")
	_plan()


## Loaded only now: a main script is compiled before the autoloads it needs exist.
func _plan() -> void:
	while get_first_node_in_group(&"incident_registry") == null:
		await process_frame
	for _tick in 60:
		await physics_frame
	var paths: Array = load("res://world/transit/tubes/tube_system.gd").PATHS
	var wanted := OS.get_cmdline_user_args()
	for level in paths.size():
		if not wanted.is_empty() and not wanted.has(str(level)):
			continue
		var planner: RefCounted = load("res://tools/way_planner/tube_planner.gd").new(
				current_scene, load("res://tools/city_generator/city_layout.gd").new(), level)
		var plan: Resource = planner.plan()
		if plan == null:
			quit(1)
			return
		var error := ResourceSaver.save(plan, paths[level])
		print("[TubePlanner] %d pieces written to %s: %s" % [plan.pieces.size(), paths[level], error_string(error)])
		if error != OK:
			quit(1)
			return
	quit()

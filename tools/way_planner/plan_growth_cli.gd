# =============================================================================
# plan_growth_cli.gd — runs GrowthPlanner over the finished world:
#   godot --headless --script res://tools/way_planner/plan_growth_cli.gd
# After every other planner: what grows keeps off what they have laid.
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
	var growth: Resource = load("res://tools/way_planner/growth_planner.gd").new(current_scene).plan()
	var error := ResourceSaver.save(growth, load("res://core/world/tower_growth.gd").PATH)
	print("[GrowthPlanner] written: %s" % error_string(error))
	quit(int(error != OK))

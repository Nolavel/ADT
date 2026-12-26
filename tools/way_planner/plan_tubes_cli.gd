# =============================================================================
# plan_tubes_cli.gd — runs TubePlanner in the finished world and writes its plan:
#   godot --headless --script res://tools/way_planner/plan_tubes_cli.gd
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
	var towers: Array[Dictionary] = load("res://tools/city_generator/city_layout.gd").new().compute_layout()
	var planner: RefCounted = load("res://tools/way_planner/tube_planner.gd").new(current_scene, towers)
	var plan: Resource = planner.plan(planner.get_stops())
	if plan == null:
		quit(1)
		return
	var error := ResourceSaver.save(plan, planner.PATH)
	print("[TubePlanner] %d pieces written: %s" % [plan.pieces.size(), error_string(error)])
	quit(0 if error == OK else 1)

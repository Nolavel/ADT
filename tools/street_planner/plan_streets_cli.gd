# =============================================================================
# plan_streets_cli.gd — runs StreetPlanner without the editor:
#   godot --headless --script res://tools/street_planner/plan_streets_cli.gd
# =============================================================================
extends SceneTree


func _initialize() -> void:
	_plan()


## Loaded only now: a main script is compiled before the autoloads it needs exist.
func _plan() -> void:
	var island: Node = load("res://world/aogashima/aogashima_island.tscn").instantiate()
	root.add_child(island)
	await process_frame
	var towers: Array[Dictionary] = load("res://tools/city_generator/city_layout.gd").new().compute_layout()
	if towers.is_empty():
		push_error("[StreetPlanner] no city to plan streets for")
		quit(1)
		return
	var ground: RefCounted = load("res://core/world/ground/ground_height.gd").new(self)
	load("res://tools/street_planner/street_planner.gd").new(ground, towers).plan()
	quit()

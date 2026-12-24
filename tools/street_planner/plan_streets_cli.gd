# =============================================================================
# plan_streets_cli.gd — runs StreetPlanner without the editor:
#   godot --headless --script res://tools/street_planner/plan_streets_cli.gd
# =============================================================================
extends SceneTree


func _initialize() -> void:
	var island: Node = load("res://world/aogashima/aogashima_island.tscn").instantiate()
	root.add_child(island)
	await process_frame
	var towers := CityLayout.new().compute_layout()
	if towers.is_empty():
		push_error("[StreetPlanner] no city to plan streets for")
		quit(1)
		return
	StreetPlanner.new(GroundHeight.new(self), towers).plan()
	quit()

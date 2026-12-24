# =============================================================================
# check_streets_cli.gd — runs StreetChecker over the finished world:
#   godot --headless --script res://tools/street_planner/check_streets_cli.gd
# Ends with 1 when something stands in a street.
# =============================================================================
extends SceneTree


func _initialize() -> void:
	change_scene_to_file("res://world/world.tscn")
	_check()


## Loaded only now: a main script is compiled before the autoloads it needs exist.
func _check() -> void:
	while get_first_node_in_group(&"incident_registry") == null:
		await process_frame
	for _tick in 60:
		await physics_frame
	var found: Dictionary = load("res://tools/street_planner/street_checker.gd").new(current_scene).look()
	for path: String in found:
		print("[StreetChecker] in the street at %s: %s" % [(found[path] as Vector3).snappedf(0.1), path])
	print("[StreetChecker] %s" % ("nothing stands in a street" if found.is_empty() else "%d things in the streets" % found.size()))
	quit(0 if found.is_empty() else 1)

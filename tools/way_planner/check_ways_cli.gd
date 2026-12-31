# =============================================================================
# check_ways_cli.gd — runs WayChecker over the finished world:
#   godot --script res://tools/way_planner/check_ways_cli.gd        (without a screen: xvfb-run -a godot ...)
# NOT --headless: there a MultiMesh forgets where its copies are, and every arch, sign and column
# that is one would pass unseen. Nothing is drawn, so it takes no longer.
# Ends with 1 when something stands where people walk or hovers fly.
# =============================================================================
extends SceneTree


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("[WayChecker] Run it without --headless: it would not see the copies in a MultiMesh.")
		quit(2)
		return
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://world/world.tscn")
	_check()


## Loaded only now: a main script is compiled before the autoloads it needs exist.
func _check() -> void:
	while get_first_node_in_group(&"incident_registry") == null:
		await process_frame
	for _tick in 60:
		await physics_frame
	var checker: RefCounted = load("res://tools/way_planner/way_checker.gd").new(current_scene)
	checker.fill_tubes()
	var found: Dictionary = checker.look()
	for what: String in found:
		print("[WayChecker] at %s: %s" % [(found[what] as Vector3).snappedf(0.1), what])
	print("[WayChecker] %d places looked at, %s" % [
		checker.get_count(), "nothing stands in the way" if found.is_empty() else "%d things wrong" % found.size()])
	quit(0 if found.is_empty() else 1)

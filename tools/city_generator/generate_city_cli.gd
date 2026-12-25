# =============================================================================
# generate_city_cli.gd — the towers without the editor:
#   godot --headless --script res://tools/city_generator/generate_city_cli.gd
#   godot --headless --script res://tools/city_generator/generate_city_cli.gd -- --all
#
# RUN IT AFTER WayPlanner: arteries go through towers, and a tower with an opening is a
# scene of its own. Works out the layout, builds the scenes that are missing (with --all
# every one: after a change of the masses or the mesh), points data/world_data.tres and
# core/map_source/map_source.tscn at them and removes those nobody uses any more.
#
# It does not move, add or remove a tower: that takes the markers of the map scene, see
# generate_city.gd (File -> Run in the editor).
#
# _initialize() and not _init(): quit() from the constructor of a SceneTree does not stop
# its loop, and the process hangs without a word.
# =============================================================================
extends SceneTree


func _initialize() -> void:
	var layout := CityLayout.new()
	var placements := layout.compute_layout()
	if placements.is_empty():
		push_error("[CityGenerator] the layout is empty")
		quit(1)
		return
	var library := layout.build_library(placements, not OS.get_cmdline_user_args().has("--all"))
	print("[CityGenerator] %d towers point at other scenes, %d scenes nobody uses removed" % [
		layout.repoint(placements, library), layout.remove_stale(library)])
	quit()

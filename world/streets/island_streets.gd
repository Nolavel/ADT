# =============================================================================
# island_streets.gd — IslandStreets
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for the streets of the island as one sees
# them: every StreetPiece of every quarter (WayMap.quarters) with its lights, and the air that
# stands between its houses. What is solid of them WaySystem has laid (QuarterBuilder), who
# walks there is up to CrowdSystem.
#
# The design: docs/island_streets_plan.md. How a street is made: tools/street_kit/README.md.
# =============================================================================
class_name IslandStreets
extends Node3D

var _views: Array[StreetView] = []
var _lights := StreetLights.new()


func _ready() -> void:
	name = "IslandStreets"
	add_child(_lights)
	for quarter in WayMap.quarters:
		for i in quarter.pieces.size():
			var view := StreetView.new(StreetPiece.load_piece(quarter.pieces[i]))
			view.name = quarter.pieces[i].to_pascal_case()
			view.transform = quarter.piece_places[i]
			add_child(view)
			_views.append(view)
			_lights.add(view)
	print("[IslandStreets] Ready: %d stretches of street" % _views.size())


func on_world_ready(context: WorldContext) -> void:
	var lighting := context.get_system(EnvironmentLightingSystem) as EnvironmentLightingSystem
	lighting.city_lights_changed.connect(_set_brightness)
	_set_brightness(lighting.city_lights)
	for view in _views:
		for i in view.piece.airs.size():
			lighting.add_air(StreetAir.new(view.global_transform * view.piece.airs[i], view.piece.air_sizes[i]))


func _set_brightness(city_lights: float) -> void:
	_lights.set_brightness(city_lights)
	for view in _views:
		view.set_brightness(city_lights)

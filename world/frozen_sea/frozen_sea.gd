# =============================================================================
# frozen_sea.gd — FrozenSea
#
# Manages the 10 x 10 km frozen ice shelf surrounding Aogashima at SEA_LEVEL.
# Kept as a separate scene outside the 41 MB aogashima_island.tscn so the
# baked island heightmap and collision scene stay untouched.
#
# On _ready(), cleanly hides the legacy OceanSurface mesh and disables the
# legacy WaterImpassableZone Area3D inside the island scene so players, NPCs,
# and hovers can traverse the frozen ice shelf and pass beneath ice-piling
# towers without hitting an invisible impassable zone.
# =============================================================================
class_name FrozenSea
extends Node3D

## Optional path to the legacy OceanSurface Node3D inside AogashimaIsland.
@export var legacy_ocean_path: NodePath

## Optional path to the legacy WaterImpassableZone Area3D inside AogashimaIsland.
@export var legacy_water_zone_path: NodePath


func _ready() -> void:
	set_meta(Underfoot.META, Underfoot.ICE)
	_disable_legacy_water()


func _disable_legacy_water() -> void:
	if legacy_ocean_path != NodePath():
		var ocean_node := get_node_or_null(legacy_ocean_path) as Node3D
		if ocean_node != null:
			ocean_node.visible = false
		else:
			push_warning("[FrozenSea] Legacy ocean node not found: %s" % legacy_ocean_path)

	if legacy_water_zone_path != NodePath():
		var water_zone := get_node_or_null(legacy_water_zone_path) as Area3D
		if water_zone != null:
			water_zone.monitoring = false
			water_zone.monitorable = false
		else:
			push_warning("[FrozenSea] Legacy water zone not found: %s" % legacy_water_zone_path)

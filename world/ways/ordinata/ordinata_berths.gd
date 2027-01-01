extends RefCounted

# Bind to actual empty landing plates, not their order in the generated plan.
# Never stack another car on a berth if the street layout or parking seed changes.
const PADS := {
	"LowerRow": Vector3(388.5061, 124.72, -300.6756),
	"Belt14": Vector3(67.80026, 99.78151, 1098.822),
	"RingEast": Vector3(1626.412, 82.48, -23.96581),
	"SkyAxis": Vector3(791.304, 1547.48, -1342.695),
}


static func park(parent: Node3D, context: WorldContext, vacant: Array[Transform3D]) \
		-> Dictionary[String, OrdinataCargo]:
	var wells: Dictionary[String, OrdinataCargo] = {}
	var places: Dictionary[String, Transform3D] = {}
	var lane := context.stream_container.get_node_or_null("FeederLane")
	if lane != null:
		places["Caldera"] = lane.coupe_berth()
	for key: String in PADS:
		for place in vacant:
			if place.origin.distance_squared_to(PADS[key]) < 0.01:
				places[key] = place
				break
		if not places.has(key):
			push_warning("Missing or occupied Ordinata pad at " + key)
	var scene := load("res://world/ways/ordinata/ordinata.tscn") as PackedScene
	for key in places:
		var coupe := scene.instantiate() as HoverBase
		coupe.name = "Ordinata" + key
		parent.add_child(coupe)
		coupe.park_at(places[key], context)
		wells[key] = coupe.cargo
	return wells

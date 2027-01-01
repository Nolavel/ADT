# =============================================================================
# plan_precinct_cli.gd — hangs a floor for the cell of the BRPD (Precinct) on the outside of the ring of the
# Manifold, opens the railing before it, and writes both into the plan of that stratum:
#   godot --headless --script res://tools/way_planner/plan_precinct_cli.gd
# Run it after plan_ways_cli.gd, which knows nothing of it. Once it is there it stays where it is. Then
# check_ways_cli.gd.
# =============================================================================
extends SceneTree

const PLAN: String = "res://data/ways/plates_manifold.tres"
## Along the ring, and out from it.
const SIZE: Vector2 = Vector2(7.2, 4.3)
## The floors of plates lie a little lower than those of ways, and reach under them.
const LOWER: float = 0.02
const UNDER: float = 0.12
const STEP: float = 3.0
## Free of whatever has to stay empty, metres, the ring itself left out, and of what stands there.
const ROOM: float = 1.0
const ABOVE: float = 5.0
const BELOW: float = 4.0


func _initialize() -> void:
	change_scene_to_file("res://world/world.tscn")
	_plan()


## Loaded only now: a main script is compiled before the autoloads it needs exist.
func _plan() -> void:
	while get_first_node_in_group(&"incident_registry") == null:
		await process_frame
	for _tick in 60:
		await physics_frame
	var plates: Resource = load(PLAN)
	if plates.precinct != Transform3D.IDENTITY:
		print("[PrecinctPlanner] It is there already, at %s" % plates.precinct.origin)
		quit()
		return
	var checker: RefCounted = load("res://tools/way_planner/way_checker.gd").new(current_scene)
	checker.fill_tubes()
	var ring: Resource = load("res://data/ways/manifold_ring.tres")
	var along := 0.0
	while along < ring.get_length():
		for side: float in [1.0, -1.0]:
			## Out of the ring is -Z, as with a stall: one looks at it from there.
			var place: Transform3D = ring.place(along, side * (ring.half_width + SIZE.y * 0.5 - UNDER))
			place.basis = place.basis.rotated(Vector3.UP, -side * PI * 0.5)
			place.origin.y -= LOWER
			if _is_out(place, ring) and _is_free(place, checker):
				_add(plates, place)
				var error := ResourceSaver.save(plates, PLAN)
				print("[PrecinctPlanner] %s, %.0f m along the ring: %s" % [place.origin, along, error_string(error)])
				quit(error)
				return
		along += STEP
	push_error("[PrecinctPlanner] No room for it anywhere along the ring")
	quit(1)


## Away from the middle of the ring: there one sees it against the city.
func _is_out(place: Transform3D, ring: Resource) -> bool:
	var middle := Vector3.ZERO
	for point: Vector3 in ring.points:
		middle += point / ring.points.size()
	return place.basis.z.dot(middle - place.origin) > 0.0


func _is_free(place: Transform3D, checker: RefCounted) -> bool:
	for x in range(-4, 5):
		for z: float in [-SIZE.y * 0.5, -SIZE.y * 0.25, SIZE.y * 0.5 - 1.5]:
			for y: float in [-3.0, 0.0, 1.5, 4.0]:
				if checker.is_wanted_empty(place * Vector3(x, y, z), ROOM):
					return false
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE.x + 2.0, ABOVE + BELOW, SIZE.y - 0.5)
	query.shape = box
	query.transform = place.translated_local(Vector3(0.0, (ABOVE - BELOW) * 0.5, -0.6))
	query.collision_mask = CollisionLayers.WALL | CollisionLayers.FLOOR
	return root.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _add(plates: Resource, place: Transform3D) -> void:
	plates.add(DeckPlates.Kind.SQUARE, place, SIZE)
	var half := SIZE * 0.5
	var rails := PackedVector3Array()
	for i in range(0, plates.rails.size(), 2):
		_cut(plates.rails[i], plates.rails[i + 1], place, half, rails)
	## Along its other three sides, as far in from the edge as all of them.
	var corners: Array[Vector3] = []
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		corners.append(place * Vector3(corner.x * (half.x - 0.06), LOWER, corner.y * (half.y - 0.06)))
	for i in 3:
		rails.append(corners[i])
		rails.append(corners[i + 1])
	plates.rails = rails
	for x: float in [-1.0, 1.0]:
		plates.piles.append(place * Vector3(x * (half.x - 1.2), LOWER - 1.0, -half.y + 1.2))
	plates.precinct = place.translated_local(Vector3.UP * LOWER)


## What of a railing is not before the new floor.
func _cut(from: Vector3, to: Vector3, place: Transform3D, half: Vector2, rails: PackedVector3Array) -> void:
	var into := place.affine_inverse()
	var a := into * from
	var b := into * to
	var is_there := absf(a.y) < 1.0 and maxf(a.z, b.z) > half.y - 1.2 and minf(a.z, b.z) < half.y + 0.8 \
			and maxf(a.x, b.x) > -half.x and minf(a.x, b.x) < half.x and absf(a.x - b.x) > 0.1
	if not is_there:
		rails.append_array([from, to])
		return
	for edge: float in [-half.x, half.x]:
		var part := clampf((edge - a.x) / (b.x - a.x), 0.0, 1.0)
		var keeps_start := (a.x < edge) if edge < 0.0 else (a.x > edge)
		var start := from if keeps_start else from.lerp(to, part)
		var end := from.lerp(to, part) if keeps_start else to
		var is_outside := (minf(a.x, b.x) < edge) if edge < 0.0 else (maxf(a.x, b.x) > edge)
		if is_outside and start.distance_to(end) > 0.3:
			rails.append_array([start, end])

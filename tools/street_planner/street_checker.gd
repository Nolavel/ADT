# =============================================================================
# street_checker.gd — StreetChecker: does anything stand in a street?
#
# Looks at every triangle drawn over the roads and walkways of the finished world and
# asks the physics as well, whichever system put it there. Solid things alone do not
# do: an arch or a sign may be nothing but a mesh, and people walk through it.
#
# RUN IT AFTER MOVING A STREET, A STATION, A COLUMN OR A TOWER:
#   godot --headless --script res://tools/street_planner/check_streets_cli.gd
# =============================================================================
extends RefCounted
class_name StreetChecker

## What counts: from over a kerb to the roof of a bus, metres above the street.
const LOWEST: float = 0.35
const HIGHEST: float = 3.4
## Nothing smaller than this is looked for.
const GRAIN: float = 0.25
const PROBE_STEP: float = 4.0
const STEEPEST: float = 0.1
## Who belongs on a street.
const AT_HOME: Array[String] = ["StreetSystem", "StreetTraffic", "CrowdSystem"]

var _world: Node3D


func _init(world: Node3D) -> void:
	_world = world


## What stands in a street, by its path, and where.
func look() -> Dictionary[String, Vector3]:
	var found: Dictionary[String, Vector3] = {}
	for node in _world.find_children("*", "GeometryInstance3D", true, false):
		if _is_at_home(node):
			continue
		var at := _look_at(node as GeometryInstance3D)
		if at.is_finite():
			found[String(_world.get_path_to(node))] = at
	_ask_physics(found)
	return found


func _is_at_home(node: Node) -> bool:
	while node != _world:
		if node is CharacterBody3D or String(node.name) in AT_HOME:
			return true
		node = node.get_parent()
	return false


func _look_at(drawn: GeometryInstance3D) -> Vector3:
	var mesh: Mesh = null
	var places: Array[Transform3D] = [drawn.global_transform]
	if drawn is MeshInstance3D:
		mesh = (drawn as MeshInstance3D).mesh
	elif drawn is MultiMeshInstance3D and (drawn as MultiMeshInstance3D).multimesh != null:
		var many := (drawn as MultiMeshInstance3D).multimesh
		mesh = many.mesh
		places.clear()
		for i in many.instance_count:
			places.append(drawn.global_transform * many.get_instance_transform(i))
	if mesh == null:
		return Vector3.INF
	var faces := PackedVector3Array()
	for place in places:
		var box := place * mesh.get_aabb()
		var wide := Vector2(box.size.x, box.size.z).length() * 0.5
		if not _may_reach(box.get_center(), wide, box.position.y, box.end.y):
			continue
		if faces.is_empty():
			faces = mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var at := _search(place * faces[i], place * faces[i + 1], place * faces[i + 2])
			if at.is_finite():
				return at
	return Vector3.INF


## A point of the triangle that is in a street. Quarters it until it is out of reach of
## all of them or small enough.
func _search(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var middle := (a + b + c) / 3.0
	var bottom := minf(a.y, minf(b.y, c.y))
	var top := maxf(a.y, maxf(b.y, c.y))
	var wide := maxf(_flat(middle, a), maxf(_flat(middle, b), _flat(middle, c)))
	if not _may_reach(middle, wide, bottom, top):
		return Vector3.INF
	if maxf(wide, top - bottom) < GRAIN:
		return middle if _may_reach(middle, -0.02, middle.y, middle.y) else Vector3.INF
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	for part: Array in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
		var at := _search(part[0], part[1], part[2])
		if at.is_finite():
			return at
	return Vector3.INF


func _flat(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()


## Whether something reaching `wide` metres round `middle` may be in a street.
func _may_reach(middle: Vector3, wide: float, bottom: float, top: float) -> bool:
	for street in StreetMap.STREETS:
		## What the street may rise or fall over that distance.
		var slope := 0.0 if street.is_on_ice() else maxf(wide, 0.0) * STEEPEST
		if street.is_on_ice() and (top < street.points[0].y + LOWEST or bottom > street.points[0].y + HIGHEST):
			continue
		var along := street.find(middle)
		## Past the end of a street begins whatever it leads to.
		if wide < 0.0 and not street.is_ring and (along < 0.1 or along > street.get_length() - 0.1):
			continue
		var here := street.get_point(along)
		if _flat(here, middle) < street.get_half_width() + wide \
				and top > here.y + LOWEST - slope and bottom < here.y + HIGHEST + slope:
			return true
	return false


func _ask_physics(found: Dictionary[String, Vector3]) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.collision_mask = ~CollisionLayers.CHARACTERS
	for street in StreetMap.STREETS:
		box.size = Vector3(street.get_half_width() * 2.0 - 0.1, HIGHEST - LOWEST, PROBE_STEP)
		for step in int(street.get_length() / PROBE_STEP):
			query.transform = street.place((step + 0.5) * PROBE_STEP, 0.0, (LOWEST + HIGHEST) * 0.5)
			for hit in _world.get_world_3d().direct_space_state.intersect_shape(query, 16):
				var body := hit["collider"] as Node
				if not _is_at_home(body):
					found[String(_world.get_path_to(body))] = query.transform.origin

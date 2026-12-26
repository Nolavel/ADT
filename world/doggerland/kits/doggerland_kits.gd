# =============================================================================
# doggerland_kits.gd — DoggerlandKits: the houses of Lower Doggerland and what stands
# about between them, as made in Blender (tools/doggerland_kits/).
#
# What each of them has, in its own terms: the origin on the floor under the middle of it,
# the street before +X. QuarterPlanner reads from here where a door is, a counter, a roof
# one can get up to; LowerDoggerland puts up the model and what is solid of it.
#
# A model holds the same thing three times (LOD0, LOD1, LOD2), and one is seen at a time.
# =============================================================================
class_name DoggerlandKits
extends RefCounted

const FINISH: Material = preload("res://assets/tres/doggerland_kit.tres")

## Seen up to here, metres, nearest first.
const HOUSE_RANGES: Array[float] = [90.0, 240.0, 1200.0]
## A bay of the great gallery: one looks along a row of them.
const BAY_RANGES: Array[float] = [52.0, 150.0, 900.0]
## Small things, from the middle of all of them.
const PROP_RANGE: float = 260.0
## The slab under a roof one can stand on. The walls end below it.
const ROOF_SLAB: float = 0.5


## What a house is.
class Kit:
	var model: PackedScene
	## Boxes one bumps into: middle and size.
	var walls: Array[AABB] = []
	## Solid as well, but over one's head: nobody has to walk round it.
	var overhead: Array[AABB] = []
	## In a row of houses (QuarterPlanner.line_up): how far its back and its front are from the
	## middle, and half of what it takes of the street.
	var back: float = 4.4
	var forward: float = 4.4
	var half_long: float = 6.4
	## Middles of the doorsteps. Empty when nobody comes out of it.
	var doors := PackedVector3Array()
	## A roof one gets up to, seen from above (x and z), and how high. No area for none.
	var roof := Rect2()
	var roof_height: float = 0.0
	## Middle of the landing pad on it.
	var pad := Vector3.INF
	## Middle of the floor under a counter that looks at the street.
	var counter := Vector3.INF
	## With walls on both sides of it: whoever eats there stands before them.
	var is_in_a_wall: bool = false
	## Middle of the floor of a lift to the roof, its doors to the street, and the landing
	## before the upper one.
	var hoist := Vector3.INF
	var landing := Rect2()
	## A floor inside, open to the street.
	var bay := Rect2()
	## A hover stands there, its nose to the street.
	var hover := Vector3.INF
	## Where somebody works, looking along +Z.
	var jobs: Array[Transform3D] = []
	## Lamps, and what they light lies under them.
	var lamps := PackedVector3Array()
	## Middle of a sign over the street, and how high its letters are.
	var sign_at := Vector3.INF
	var sign_size: float = 0.42
	## Which way its doors and its counter look, turned from +Z.
	var front: float = PI * 0.5
	## Up to where its three versions are seen, metres.
	var ranges: Array[float] = HOUSE_RANGES
	## Part of something that has a floor of its own under it.
	var has_plinth: bool = true

	func _init(of_model: PackedScene, of_walls: Array[AABB]) -> void:
		model = of_model
		walls = of_walls


static var _kits: Dictionary[StringName, Kit] = {}


static func get_kit(kind: StringName) -> Kit:
	if _kits.is_empty():
		_fill()
		_fill_slum()
		_fill_gallery()
	return _kits[kind]


## Puts up the model of a house. What is solid of it goes into `body`.
static func put_up(kind: StringName, parent: Node3D, body: CollisionObject3D) -> void:
	var kit := get_kit(kind)
	_show(kit.model, parent, kit.ranges)
	for wall in kit.walls:
		add_box(body, Transform3D(Basis.IDENTITY, wall.position + wall.size * 0.5), wall.size)
	if kit.overhead.is_empty():
		return
	var above := StaticBody3D.new()
	above.name = "Overhead"
	above.collision_layer = CollisionLayers.WALL
	above.collision_mask = 0
	parent.add_child(above)
	for box in kit.overhead:
		add_box(above, Transform3D(Basis.IDENTITY, box.position + box.size * 0.5), box.size)


## The same small thing in many places, for one draw call.
static func lay_out(kind: StringName, places: Array[Transform3D], parent: Node3D) -> void:
	var model := (load("res://assets/buildings/doggerland/%s.glb" % kind) as PackedScene).instantiate()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = (model.get_node(^"LOD0") as MeshInstance3D).mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	model.free()
	var instance := MultiMeshInstance3D.new()
	instance.name = String(kind).to_pascal_case() + "s"
	instance.multimesh = many
	instance.material_override = FINISH
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = PROP_RANGE
	parent.add_child(instance)


static func add_box(body: CollisionObject3D, at: Transform3D, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.transform = at
	body.add_child(collider)


static func _show(model: PackedScene, parent: Node3D, ranges: Array[float]) -> void:
	var node := model.instantiate()
	parent.add_child(node)
	for i in 3:
		var mesh := node.get_node("LOD%d" % i) as MeshInstance3D
		mesh.material_override = FINISH
		mesh.visibility_range_begin = ranges[i - 1] if i > 0 else 0.0
		mesh.visibility_range_end = ranges[i]
		if i > 0:
			mesh.visibility_range_begin_margin = 5.0
			## What is small on it throws no shadow anybody would miss.
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 1 \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visibility_range_end_margin = 5.0


static func _fill() -> void:
	var tenement := _add(&"tenement_hive", [_box(-4.4, 4.4, 0.0, 9.6, -6.3, 6.3)])
	tenement.doors.append(Vector3(4.4, 0.0, -3.78))
	tenement.lamps.append(Vector3(5.2, 2.7, -3.78))

	var walls: Array[AABB] = [
		_box(-4.4, 2.4, 0.0, 3.2, -6.5, 6.5), _box(-4.4, 4.4, 3.2, 6.4, -6.5, 6.5),
	]
	for i in 4:
		var z := -5.72 + i * 3.81
		walls.append(_box(3.92, 4.4, 0.0, 3.2, z - 0.24, z + 0.24))
	var arcade := _add(&"market_arcade", walls)
	arcade.counter = Vector3(3.28, 0.0, 0.0)
	arcade.bay = Rect2(2.4, -6.5, 2.2, 13.0)
	arcade.lamps = PackedVector3Array([Vector3(3.7, 2.95, -3.77), Vector3(3.7, 2.95, 3.77)])
	arcade.sign_at = Vector3(4.44, 3.68, 0.0)

	var dock := _add(&"hover_repair_dock", [
		_box(-4.8, 4.8, 0.0, 5.3, -6.5, -3.0), _box(-4.8, 4.8, 0.0, 5.3, 2.2, 6.5),
		_box(-4.8, -2.4, 0.0, 5.3, -3.0, 2.2), _box(-2.4, 4.8, 4.0, 5.3, -3.0, 2.2),
	])
	dock.doors.append(Vector3(4.8, 0.0, 4.8))
	dock.roof = Rect2(-4.8, -6.5, 9.6, 13.0)
	dock.roof_height = 5.8
	dock.pad = Vector3(0.4, 5.92, 1.2)
	dock.bay = Rect2(-2.4, -3.0, 7.2, 5.2)
	dock.hover = Vector3(1.6, 0.0, -0.4)
	dock.jobs = [_look(Vector3(-1.25, 0.0, 0.2), -90.0), _look(Vector3(3.3, 0.0, -2.45), 0.0)]
	dock.lamps = PackedVector3Array([Vector3(1.0, 3.85, -0.4), Vector3(5.9, 4.3, -0.4), Vector3(5.6, 2.7, 4.8)])
	dock.sign_at = Vector3(4.83, 5.12, -0.4)
	dock.sign_size = 0.5

	var pumps: Array[AABB] = [
		_box(-4.6, 4.6, 0.0, 6.2, -6.3, 6.3), _box(4.6, 5.5, 0.0, 1.56, 1.47, 2.93), _box(4.6, 5.2, 0.0, 6.2, -1.85, -0.5),
	]
	for i in 3:
		pumps.append(_box(4.6, 5.6, 0.0, 4.4, (i - 1) * 4.284 - 0.45, (i - 1) * 4.284 + 0.45))
	var works := _add(&"utility_pump_house", pumps)
	works.doors.append(Vector3(4.6, 0.0, -2.95))
	works.jobs = [_look(Vector3(5.95, 0.0, -1.6), -90.0)]
	works.lamps = PackedVector3Array([Vector3(5.6, 2.6, -2.95)])
	works.sign_at = Vector3(4.63, 4.7, -3.0)
	works.sign_size = 0.25

	var transfer := _add(&"freight_taxi_transfer", [
		_box(-4.7, 4.7, 0.0, 5.1, -3.3, 6.3), _box(4.7, 6.68, 0.0, 0.72, -0.62, 4.62),
	])
	transfer.roof = Rect2(-4.7, -3.3, 9.4, 9.6)
	transfer.roof_height = 5.6
	transfer.pad = Vector3(-0.2, 5.72, 1.6)
	transfer.hoist = Vector3(0.8, 0.0, -4.9)
	transfer.landing = Rect2(2.4, -6.4, 2.3, 3.1)
	transfer.jobs = [_look(Vector3(7.15, 0.0, 3.5), -90.0)]
	transfer.lamps = PackedVector3Array([Vector3(6.2, 3.3, 2.0), Vector3(-0.2, 10.0, 1.6)])
	transfer.sign_at = Vector3(4.73, 5.2, 1.5)
	transfer.sign_size = 0.36

	var stack := _add(&"hydroponic_stack", [
		_box(-4.8, 4.8, 0.0, 15.2, -6.9, 6.9), _box(-5.2, 5.2, 0.0, 3.4, -7.2, 7.2), _box(1.3, 2.7, 0.0, 15.0, 6.9, 8.3),
	])
	stack.doors.append(Vector3(5.5, 0.0, -2.1))
	stack.jobs = [_look(Vector3(6.45, 0.0, -5.0), -90.0)]
	stack.lamps = PackedVector3Array([Vector3(6.5, 3.1, -2.1), Vector3(6.5, 2.4, 3.05)])
	stack.sign_at = Vector3(5.06, 3.32, -2.1)
	stack.sign_size = 0.34


## For where there is hardly any room: between a street and the foot of a tower.
static func _fill_slum() -> void:
	for kind: StringName in [&"row_house", &"row_house_shut"]:
		var is_shut := kind == &"row_house_shut"
		var ground: Array[AABB] = [_box(-4.2, 1.8, 0.0, 3.1, -2.55, 2.55), _box(1.8, 3.5, 0.0, 3.1, 0.95, 2.55)]
		## Behind the counter it is open, behind the shutter it is not.
		ground.append(_box(1.8, 3.5, 0.0, 3.1, -2.55, 0.95 if is_shut else -2.45))
		var house := _add(kind, ground)
		house.overhead = [_box(-4.2, 4.7, 3.1, 11.8, -2.55, 2.55)]
		house.doors.append(Vector3(3.5, 0.0, 1.72))
		house.lamps.append(Vector3(4.3, 2.95, 0.75))
		house.sign_at = Vector3(4.73, 3.42, -0.75)
		house.sign_size = 0.25
		house.back = 4.2
		house.forward = 4.7
		house.half_long = 2.6
		if not is_shut:
			house.counter = Vector3(2.75, 0.0, -0.8)
			house.is_in_a_wall = true

	var cells := _add(&"cell_stack", [
		_box(-3.0, 2.25, 0.0, 2.7, -3.1, -0.3), _box(-3.0, 2.1, 0.0, 2.7, 2.85, 3.15), _box(-3.0, -2.7, 0.0, 2.7, -3.1, 3.1),
		_box(0.4, 2.1, 0.0, 1.3, 0.75, 1.65), _box(1.7, 2.3, 0.0, 0.9, 2.0, 2.6),
	])
	cells.overhead = [_box(-3.2, 3.4, 2.7, 13.9, -3.2, 3.2)]
	cells.doors.append(Vector3(2.25, 0.0, -1.6))
	cells.lamps.append(Vector3(2.9, 2.5, -0.5))
	cells.back = 3.1
	cells.forward = 3.45
	cells.half_long = 3.3

	## Its Z runs along the street it stands over.
	var over := _add(&"over_street", [
		_box(-3.62, -3.32, 0.0, 4.4, -3.12, -2.68), _box(-3.62, -3.32, 0.0, 4.4, 2.68, 3.12),
		_box(3.32, 3.62, 0.0, 4.4, -3.12, -2.68), _box(3.32, 3.62, 0.0, 4.4, 2.68, 3.12),
	])
	over.overhead = [_box(-3.62, 3.62, 4.4, 10.2, -3.4, 3.4)]
	over.lamps = PackedVector3Array([Vector3(0.6, 4.05, -1.1), Vector3(0.6, 4.05, 1.1)])
	over.has_plinth = false

	var cling := _add(&"tower_cling", [])
	cling.overhead = [_box(-2.0, 2.2, 5.5, 11.2, -5.0, 5.0), _box(-2.0, 2.2, 11.2, 17.0, -2.2, 4.6)]
	cling.lamps = PackedVector3Array([Vector3(0.4, 5.3, -3.0), Vector3(0.4, 5.3, 3.0)])
	cling.has_plinth = false
	cling.back = 2.0
	cling.forward = 2.2
	cling.half_long = 5.1


## Bays of the great gallery and the gate at its ends (Gallery). One walks along -Z of them, the
## wall is on the right, and doors and counters are in that.
static func _fill_gallery() -> void:
	for kind: StringName in [&"gallery_bay", &"gallery_bay_door", &"gallery_bay_stall", &"gallery_bay_sea"]:
		var bay := _add(kind, [])
		bay.front = -PI * 0.5
		bay.ranges = BAY_RANGES
		bay.has_plinth = false
		bay.lamps.append(Vector3(5.5, 3.3, -3.0))
	var door := get_kit(&"gallery_bay_door")
	door.walls = [_box(6.4, 8.8, 0.0, 3.4, 0.05, 2.95)]
	door.doors.append(Vector3(6.35, 0.0, 1.5))
	var niche := get_kit(&"gallery_bay_stall")
	niche.walls = [_box(5.7, 8.3, 0.0, 3.2, -0.52, -0.18), _box(5.7, 8.3, 0.0, 3.2, 3.58, 3.92)]
	niche.counter = Vector3(6.15, 0.0, 1.7)
	niche.is_in_a_wall = true

	## The way through has three corners: what is solid of the gate goes up in steps.
	const STEPS: int = 5
	const HIGH: float = 17.2
	for kind: StringName in [&"gallery_gate", &"gallery_mouth"]:
		var masonry: Array[AABB] = []
		for i in STEPS:
			var from := HIGH * i / STEPS
			var to := HIGH * (i + 1) / STEPS
			masonry.append(_box(-15.6, lerpf(-9.3, -0.1, float(i) / STEPS), from, to, -2.0, 2.0))
			masonry.append(_box(lerpf(7.7, -0.1, float(i) / STEPS), 15.6, from, to, -2.0, 2.0))
		masonry.append(_box(-15.6, 15.6, HIGH, 20.8, -2.0, 2.0))
		var gate := _add(kind, masonry)
		gate.has_plinth = false
		if kind == &"gallery_mouth":
			gate.lamps = PackedVector3Array([Vector3(-13.0, 5.2, 3.9), Vector3(12.0, 5.2, 3.9), Vector3(-5.0, 5.4, 3.2), Vector3(4.0, 5.4, 3.2)])


static func _add(kind: StringName, walls: Array[AABB]) -> Kit:
	_kits[kind] = Kit.new(load("res://assets/buildings/doggerland/%s.glb" % kind), walls)
	return _kits[kind]


static func _look(from: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), from)


static func _box(from_x: float, to_x: float, from_y: float, to_y: float, from_z: float, to_z: float) -> AABB:
	return AABB(Vector3(from_x, from_y, from_z), Vector3(to_x - from_x, to_y - from_y, to_z - from_z))

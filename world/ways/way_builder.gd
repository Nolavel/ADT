# =============================================================================
# way_builder.gd — WayBuilder: the body of a WayLine.
#
# A strip of it is one mesh and one shape: the floor and what holds it up. What the
# floor looks like is up to vfx/shaders/way.gdshader, which is told the metres. A way
# cut into the ground gets walls against the hill and railings over a drop as well.
# =============================================================================
extends RefCounted
class_name WayBuilder

const SIDE_DEPTH: float = 1.2
## Earth standing higher than this beside a walk is held back by a wall.
const LEAST_BANK: float = 0.3
const HIGHEST_WALL: float = 4.5
## Ground falling away by more than this gets a railing.
const LEAST_DROP: float = 0.8
const RAILING: float = 1.05
const WALL_WIDTH: float = 0.35
const CONCRETE: Color = Color("5a6067")
const STEEL: Color = Color("384856")
const MARK: Color = Color("edac45")
const STRIP: float = 72.0
const SECTION: float = 3.0
## A deck bends less and there is far more of it.
const DECK_STRIP: float = 216.0
const DECK_SECTION: float = 8.0

enum Zone { FLOOR, SIDE }

var _way: WayLine
var _ground: GroundHeight
var _section: float
## Bands across the way: { from: Vector2, to: Vector2, zone }, x aside and y up, each
## seen from its open side from left to right.
var _bands: Array[Dictionary] = []


func _init(way: WayLine, ground: GroundHeight) -> void:
	_way = way
	_ground = ground
	_section = DECK_SECTION if way.kind == WayLine.Kind.DECK else SECTION
	var out := way.half_width
	_add_band(Vector2(-out, -SIDE_DEPTH), Vector2(-out, 0.0), Zone.SIDE)
	_add_band(Vector2(-out, 0.0), Vector2(out, 0.0), Zone.FLOOR)
	_add_band(Vector2(out, 0.0), Vector2(out, -SIDE_DEPTH), Zone.SIDE)
	if way.kind == WayLine.Kind.DECK:
		_add_band(Vector2(out, -SIDE_DEPTH), Vector2(-out, -SIDE_DEPTH), Zone.SIDE)


## Puts the whole way into `parent`, strip by strip. The railings of a deck are with
## its plates (DeckBuilder).
func build(parent: Node3D, material: Material) -> void:
	if Horseshoe.has_hull(_way):
		HullBuilder.new(_way).build(parent, material)
		return
	var is_deck := _way.kind == WayLine.Kind.DECK
	var length := _way.get_length()
	var strips := maxi(roundi(length / (DECK_STRIP if is_deck else STRIP)), 1)
	for i in strips:
		var mesh := _build_strip(length * i / strips, length * (i + 1) / strips)
		var instance := MeshInstance3D.new()
		instance.name = "Strip%d" % i
		instance.mesh = mesh
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		var body := StaticBody3D.new()
		body.name = "Ground%d" % i
		body.collision_layer = CollisionLayers.FLOOR
		body.collision_mask = 0
		var collider := CollisionShape3D.new()
		collider.shape = mesh.create_trimesh_shape()
		body.add_child(collider)
		parent.add_child(body)
		if not is_deck:
			_build_edges(parent, length * i / strips, length * (i + 1) / strips)


## What stands along the outer edges of a strip: a wall against the hill, a railing
## over a drop, nothing where the ground is level with the way.
func _build_edges(parent: Node3D, from: float, to: float) -> void:
	var masses := MassBuilder.new()
	var sections := maxi(roundi((to - from) / SECTION), 1)
	var long := (to - from) / sections
	var is_empty := true
	for i in sections:
		var along := from + (i + 0.5) * long
		for side: float in [-1.0, 1.0]:
			var edge := _way.place(along, side * _way.half_width)
			if _is_another_way(edge.origin + edge.basis.x * side * 1.5):
				continue
			var highest := -INF
			for beyond: float in [0.6, 2.5, 5.0]:
				var point := edge.origin + edge.basis.x * side * beyond
				highest = maxf(highest, _ground.at(Vector2(point.x, point.z)))
			var over := highest - edge.origin.y
			masses.frame = edge
			if over > LEAST_BANK:
				var height := minf(over + 0.5, HIGHEST_WALL)
				var x := side * WALL_WIDTH * 0.5
				masses.block(Vector3(WALL_WIDTH, height + 1.0, long + 0.06), Vector3(x, height * 0.5 - 0.5, 0.0), CONCRETE)
				masses.box(Vector3(WALL_WIDTH + 0.14, 0.12, long + 0.06), Vector3(x, height, 0.0), CONCRETE.lightened(0.12))
				masses.box(Vector3(WALL_WIDTH + 0.1, height, 0.3), Vector3(x, height * 0.5, long * 0.5), CONCRETE.darkened(0.12))
				is_empty = false
			elif over < -LEAST_DROP:
				masses.box(Vector3(0.07, 0.07, long + 0.04), Vector3(-side * 0.1, RAILING, 0.0), MARK)
				masses.box(Vector3(0.05, 0.05, long + 0.04), Vector3(-side * 0.1, RAILING * 0.55, 0.0), STEEL)
				masses.box(Vector3(0.08, RAILING, 0.08), Vector3(-side * 0.1, RAILING * 0.5, long * 0.5), STEEL)
				masses.solid(Vector3(0.12, RAILING, long + 0.04), Vector3(-side * 0.1, RAILING * 0.5, 0.0))
				is_empty = false
	if is_empty:
		return
	masses.frame = Transform3D.IDENTITY
	var body := StaticBody3D.new()
	body.name = "Edge"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	parent.add_child(body)
	masses.furnish(body, body)


func _is_another_way(point: Vector3) -> bool:
	return WayMap.WAYS.any(func(way: WayLine) -> bool:
			return way != _way and way.kind != WayLine.Kind.PATH and WayMap.get_room_beside(way, point) < 0.6)


func _build_strip(from: float, to: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := maxi(roundi((to - from) / _section), 1)
	var places: Array[Transform3D] = []
	for i in sections + 1:
		places.append(_way.place(lerpf(from, to, float(i) / sections)))
	var corner := 0
	for band in _bands:
		var left: Vector2 = band["from"]
		var right: Vector2 = band["to"]
		var normal := Vector2(left.y - right.y, right.x - left.x).normalized()
		surface.set_uv2(Vector2(float(band["zone"]), 0.0))
		for i in sections + 1:
			var along := lerpf(from, to, float(i) / sections)
			for side: Vector2 in [left, right]:
				surface.set_normal(places[i].basis * Vector3(normal.x, normal.y, 0.0))
				surface.set_uv(Vector2(side.x if absf(left.x - right.x) > 0.01 else side.x + side.y, along))
				surface.add_vertex(places[i] * Vector3(side.x, side.y, 0.0))
		for i in sections:
			for index: int in [0, 2, 3, 0, 3, 1]:
				surface.add_index(corner + i * 2 + index)
		corner += (sections + 1) * 2
	return surface.commit()


func _add_band(from: Vector2, to: Vector2, zone: Zone) -> void:
	_bands.append({"from": from, "to": to, "zone": zone})

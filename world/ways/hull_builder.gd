# =============================================================================
# hull_builder.gd — HullBuilder: what a deck of the Glare is seen from outside (Horseshoe).
#
# Two hulls side by side, white, with a row of windows along each, and between them a slot
# with a floor of glass: one sees the city through it, and from below a line of light. Beyond
# the railing at either end it runs out into a point. Along the railings there are seats.
#
# WayBuilder makes the floor of it solid like that of any other way.
# =============================================================================
extends RefCounted
class_name HullBuilder

const SECTION: float = 6.0
const STRIP: float = 108.0
const GLASS_SHADER: Shader = preload("res://vfx/shaders/glass_floor.gdshader")
## Floor and what is below it, as way.gdshader tells them apart, and rooms with a light on.
const FLOOR: float = 0.0
const SIDE: float = 1.0
const ROOMS: float = 2.0
const SEAT_STEP: float = 24.0

var _way: WayLine
## The outline of the right hull, from the slot over the floor and round below: aside and up,
## and what the band that begins there is.
var _outline: Array[Vector3] = []


func _init(way: WayLine) -> void:
	_way = way
	var out := way.half_width
	_outline = [
		Vector3(Horseshoe.GLASS_HALF, 0.0, FLOOR), Vector3(out, 0.0, SIDE), Vector3(out, -1.7, SIDE), Vector3(out - 0.9, -2.7, ROOMS),
		Vector3(out - 0.9, -5.3, SIDE), Vector3(out - 2.4, -6.9, SIDE), Vector3(Horseshoe.GLASS_HALF + 2.4, -9.6, SIDE),
		Vector3(Horseshoe.GLASS_HALF, -8.4, SIDE),
	]


func build(parent: Node3D, material: Material) -> void:
	var length := _way.get_length()
	var strips := maxi(roundi(length / STRIP), 1)
	var glass := ShaderMaterial.new()
	glass.shader = GLASS_SHADER
	for i in strips:
		var from := length * i / strips
		var to := length * (i + 1) / strips
		var sections := maxi(roundi((to - from) / SECTION), 1)
		var places: Array[Transform3D] = []
		var sizes := PackedFloat32Array()
		var alongs := PackedFloat32Array()
		for k in sections + 1:
			alongs.append(lerpf(from, to, float(k) / sections))
			places.append(_way.place(alongs[-1]))
			sizes.append(1.0)
		var hull := _show(parent, "Hull%d" % i, _loft(places, sizes, alongs), material)
		_add_floor(hull, from, to, sections)
		_show(parent, "Glass%d" % i, _make_glass(places, alongs), glass)
	for end: float in ([] if _way.is_ring else [0.0, length]):
		_show(parent, "Prow%d" % roundi(end), _make_prow(end), material)
	_put_up_seats(parent)


func _show(parent: Node3D, title: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## Both hulls along these places. `sizes`: how much is left of the width and of the depth there.
func _loft(places: Array[Transform3D], sizes: PackedFloat32Array, alongs: PackedFloat32Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corner := 0
	for side: float in [1.0, -1.0]:
		for band in _outline.size():
			var a := _outline[band]
			var b := _outline[(band + 1) % _outline.size()]
			var normal := Vector2(a.y - b.y, b.x - a.x).normalized()
			surface.set_uv2(Vector2(a.z, 0.0))
			for i in places.size():
				for point: Vector3 in [a, b]:
					surface.set_normal(places[i].basis * Vector3(normal.x * side, normal.y, 0.0))
					surface.set_uv(Vector2(point.x * side if a.z == FLOOR else point.x + point.y, alongs[i]))
					surface.add_vertex(places[i] * Vector3(point.x * side * sizes[i], point.y * sizes[i], 0.0))
			for i in places.size() - 1:
				for index: int in ([0, 2, 3, 0, 3, 1] if side > 0.0 else [0, 3, 2, 0, 1, 3]):
					surface.add_index(corner + i * 2 + index)
			corner += places.size() * 2
	return surface.commit()


## The slot, and what it lies on: UV metres across and along.
func _make_glass(places: Array[Transform3D], alongs: PackedFloat32Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in places.size():
		for side: float in [-1.0, 1.0]:
			surface.set_uv(Vector2(side * Horseshoe.GLASS_HALF, alongs[i]))
			surface.add_vertex(places[i] * Vector3(side * Horseshoe.GLASS_HALF, -0.02, 0.0))
	for i in places.size() - 1:
		for index: int in [0, 2, 3, 0, 3, 1]:
			surface.add_index(i * 2 + index)
	return surface.commit()


func _make_prow(end: float) -> ArrayMesh:
	const STEPS: int = 7
	var place := _way.place(end)
	var out := -1.0 if end > 0.0 else 1.0
	var shoe := Horseshoe.find_by_title(_way.title)
	var places: Array[Transform3D] = []
	var sizes := PackedFloat32Array()
	var alongs := PackedFloat32Array()
	for i in STEPS + 1:
		var part := float(i) / STEPS
		var away := part * float(shoe["prow"])
		places.append(place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, out * away)))
		sizes.append(maxf(pow(1.0 - part, shoe["blunt"]), 0.02))
		alongs.append(end - out * away)
	## Always the way it goes, or the faces look in: at the near end from the point on.
	if end <= 0.0:
		places.reverse()
		sizes.reverse()
		alongs.reverse()
	return _loft(places, sizes, alongs)


func _add_floor(parent: Node3D, from: float, to: float, sections: int) -> void:
	var out := _way.half_width
	var faces := PackedVector3Array()
	for i in sections:
		var near := _way.place(lerpf(from, to, float(i) / sections))
		var far := _way.place(lerpf(from, to, float(i + 1) / sections))
		for height: float in [0.0, -1.2]:
			var a := near * Vector3(-out, height, 0.0)
			var b := near * Vector3(out, height, 0.0)
			var c := far * Vector3(out, height, 0.0)
			var d := far * Vector3(-out, height, 0.0)
			faces.append_array([a, d, c, a, c, b])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)


## Backs to the railing, between the lamps, where nothing joins the deck.
func _put_up_seats(parent: Node3D) -> void:
	var seat := MassBuilder.new()
	seat.box(Vector3(3.4, 0.12, 0.5), Vector3(0.0, 0.44, 0.0), Color("eef1f3"))
	seat.box(Vector3(2.6, 0.38, 0.3), Vector3(0.0, 0.19, 0.0), Color("aab4bc"))
	seat.lamp(Vector3(2.6, 0.05, 0.34), Vector3(0.0, 0.03, 0.0), Color("dcebff"), 1.6)
	var places: Array[Transform3D] = []
	var plates := WayMap.get_plates(_way.points[0].y)
	var count := roundi(_way.get_length() / SEAT_STEP)
	for i in count:
		for side: float in [-1.0, 1.0]:
			var along := _way.get_length() * float(i) / count + (0.0 if side > 0.0 else SEAT_STEP * 0.5)
			var place := _way.place(along, side * (_way.half_width - 0.62)) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
			var is_free := _way.is_ring or along > 6.0 and along < _way.get_length() - 6.0
			for plate in plates.get_near(place.origin):
				is_free = is_free and plates.get_room_beside(plate, place.origin) > 3.0
			for stall in plates.stalls:
				is_free = is_free and stall.origin.distance_to(place.origin) > 6.0
			if is_free:
				places.append(place)
	Copies.add(parent, "Seats", seat.get_mesh(), places, WaySystem.NIGHT_PAINT, true)
	var body := StaticBody3D.new()
	body.name = "SeatShapes"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.4, 0.5, 0.5)
	for place in places:
		var owner_id := body.create_shape_owner(body)
		body.shape_owner_set_transform(owner_id, place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)))
		body.shape_owner_add_shape(owner_id, shape)
	parent.add_child(body)

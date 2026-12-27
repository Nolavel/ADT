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
	StreamingSystems.initialized.connect(_bind_contacts, CONNECT_ONE_SHOT)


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


# A world-space atlas of pile centres. Each texel covers eight metres.
# Store absolute coordinates modulo 48 m so adjacent cells decode identically.
const GRID := 1280
const STEP := 8.0
const PERIOD := 48.0


var _pieces: Array[Transform3D] = []
var _random := RandomNumberGenerator.new()


func _bind_contacts(_cell_count: int) -> void:
	_random.seed = 3017
	var surface := $IceSurface as MeshInstance3D
	var material := surface.material_override.duplicate() as ShaderMaterial
	surface.material_override = material
	var atlas := Image.create_empty(GRID, GRID, false, Image.FORMAT_RGBA8)
	var container := get_node("../StreamContainer")
	for tower in container.get_children():
		if tower.get_meta(&"gbx_kind", "") != "silhouette":
			continue
		var body := tower.get_node_or_null("StaticBody3D")
		if body == null:
			continue
		for part in body.get_children():
			var pile := part as CollisionShape3D
			if pile != null and pile.name.begins_with("Col_Piling") and pile.shape is BoxShape3D:
				_stamp_pile(atlas, pile.global_position, (pile.shape as BoxShape3D).size.x * 0.5, true)
	for deck in WayMap.levels:
		for point in deck.piles:
			_stamp_pile(atlas, point, DeckBuilder.PILE_RADIUS * 1.15, false)
	material.set_shader_parameter("supports", ImageTexture.create_from_image(atlas))
	var terrain := GroundHeight.find_terrain(get_tree())
	if terrain != null:
		_bind_coast(material, terrain)
	_build_chips()


func _stamp_pile(atlas: Image, at: Vector3, radius: float, square: bool) -> void:
	_scatter(at, radius, square, 21 if square else 6)
	var centre := Vector2(at.x, at.z)
	var origin := Vector2.ONE * GRID * 0.5
	var cell := Vector2i(centre / STEP + origin)
	var encoded := centre.posmod(PERIOD) / PERIOD
	var code := Color(encoded.x, encoded.y,
			radius / STEP, 1.0 if square else 0.5)
	for y in range(maxi(cell.y - 2, 0), mini(cell.y + 3, GRID)):
		for x in range(maxi(cell.x - 2, 0), mini(cell.x + 3, GRID)):
			var delta := (Vector2(x + 0.5, y + 0.5) - origin) * STEP - centre
			var distance := (maxf(absf(delta.x), absf(delta.y)) if square else delta.length()) - radius
			if distance > 11.0:
				continue
			var old := atlas.get_pixel(x, y)
			if old.a > 0.0:
				var other := centre + delta - Vector2(old.r, old.g) * PERIOD
				other = (other + Vector2.ONE * 24.0).posmod(PERIOD) - Vector2.ONE * 24.0
				var previous := maxf(absf(other.x), absf(other.y)) if old.a > 0.75 else other.length()
				if previous - old.b * STEP <= distance:
					continue
			atlas.set_pixel(x, y, code)


# Trace interpolated land/sea crossings once. Paint distance only near the
# contour, including sheltered inlets. No terrain raycasts or per-frame updates.
func _bind_coast(material: ShaderMaterial, terrain: CollisionShape3D) -> void:
	var shape := terrain.shape as HeightMapShape3D
	var w := shape.map_width
	var h := shape.map_depth
	var data := GroundOpenings.get_heights(shape)
	var level := terrain.to_local(Vector3.UP * WorldSystems.SEA_LEVEL).y
	var coast := Image.create_empty(w, h, false, Image.FORMAT_R8)
	for y in h - 1:
		for x in w - 1:
			var i := y * w + x
			var a := data[i] - level
			var b := data[i + 1] - level
			var c := data[i + w] - level
			if (a > 0.0) != (b > 0.0):
				_mark_coast(coast, Vector2(x + a / (a - b), y), terrain, level)
			if (a > 0.0) != (c > 0.0):
				_mark_coast(coast, Vector2(x, y + a / (a - c)), terrain, level)
	material.set_shader_parameter("coast", ImageTexture.create_from_image(coast))
	material.set_shader_parameter("to_grid", terrain.global_transform.affine_inverse())


func _mark_coast(coast: Image, point: Vector2, terrain: CollisionShape3D, level: float) -> void:
	if _random.randf() < 0.32:
		var local := point - (Vector2(coast.get_size()) - Vector2.ONE) * 0.5
		_scatter(terrain.to_global(Vector3(local.x, level, local.y)), 1.12, false, 12)
	for y in range(maxi(0, int(point.y) - 5), mini(coast.get_height(), int(point.y) + 7)):
		for x in range(maxi(0, int(point.x) - 5), mini(coast.get_width(), int(point.x) + 7)):
			var weight := 1.0 - point.distance_to(Vector2(x, y)) / 6.0
			if weight > coast.get_pixel(x, y).r:
				coast.set_pixel(x, y, Color(weight, 0, 0))


# Small inclined slabs embedded in the surface. Keep visible tips below the
# 30 cm step envelope. These fragments never introduce a physics obstacle.
func _scatter(at: Vector3, radius: float, square: bool, count: int) -> void:
	for i in count:
		var angle := _random.randf_range(-PI, PI)
		var axis := Vector2.from_angle(angle)
		var offset := radius / maxf(absf(axis.x), absf(axis.y)) if square else radius
		var point := Vector2(at.x, at.z) + axis * (offset + _random.randf_range(0.15, 1.45))
		var basis := Basis(Vector3.UP, -angle + _random.randf_range(-0.65, 0.65))
		var scale := Vector3(_random.randf_range(0.42, 1.16), _random.randf_range(0.16, 0.42),
				_random.randf_range(0.65, 1.87))
		_pieces.append(Transform3D(basis * Basis.from_scale(scale), Vector3(point.x, 0.0, point.y)))


func _build_chips() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rim: Array[Vector3] = [
		Vector3(-0.5, 0.06, -0.25), Vector3(-0.26, 0.4, -0.5), Vector3(0.33, 0.54, -0.28),
		Vector3(0.48, 0.23, 0.34), Vector3(-0.14, 0.04, 0.5)]
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var low_a := Vector3(a.x * 1.12, -0.25, a.z * 1.12)
		var low_b := Vector3(b.x * 1.12, -0.25, b.z * 1.12)
		for v: Vector3 in [Vector3(0, 0.32, 0), a, b, b, a, low_a, b, low_a, low_b]:
			tool.add_vertex(v)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("a4c4cf")
	material.roughness = 0.54
	var chips := Copies.add(self, "PressureIce", tool.commit(), _pieces, material, false, 180.0)
	for cell: MultiMeshInstance3D in chips.get_children():
		cell.visibility_range_end = 245.0
	_pieces.clear()

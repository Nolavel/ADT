# =============================================================================
# lower_doggerland_pilot.gd — LowerDoggerlandPilot
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) building one modular pilot
# block of the lower Doggerland terraced slum district on the real Aogashima
# caldera slope (see docs/doggerland_lower_district_plan.md).
#
# Architecture & engine contracts:
#   - Placed on a verified tower- and way-free slope site near (412, -310),
#     local +Z climbing outward up the volcanic wall from ~115 m to ~135 m.
#   - Entire 3-terrace kit (retaining plinths, diagonal steel stilts, brutalist
#     concrete bases, rusty corrugated parasitic add-ons, cantilevered overhangs,
#     awnings, pipes, sagging cables, stall alcove, three 5 x 7 m rooftop hover
#     pads with corner strobes, exterior ramps) is batched through MassBuilder
#     (painted_mass.gdshader + cabin_glass.tres) for minimal draw calls.
#   - Pedestrian alley stays 3.2 m clear on CollisionLayers.FLOOR (group "floor")
#     so WorldNavigationSystem (1.0 m wall margin) stays unobstructed; ramps
#     stay <= 22 deg for StepClimber; overhead awnings/catwalks stay outside
#     group "wall".
#   - Stands after WaySystem in world.gd so GroundHeight sees final terrain and
#     colliders exist before Ring 0 navmesh bake.
# =============================================================================
class_name LowerDoggerlandPilot
extends Node3D

## Verified clear volcanic-slope anchor (profiled: 108.6 m front -> 119.4 m rear).
const SITE_XZ: Vector2 = Vector2(368.0, -274.0)
## Uphill direction climbing outward up the caldera wall toward (442, -335).
const UPHILL_XZ: Vector2 = Vector2(0.771, -0.637)

const ALLEY_HALF_W: float = 1.6 # 3.2 m clear ground width (navmesh margin = 1.0 m)
const PAD_SIZE: Vector2 = Vector2(5.0, 7.0) # HoverCar 2.6x5.1 m, ~3.8 m doors open
const STILT_DEPTH: float = 24.0 # Deep embed into basalt so zero floating edges

# Palette anchored to docs/3D_ART_BIBLE.md & docs/concepts/doggerland_lower/
const CONCRETE: Color = Color("5a6369")
const CONCRETE_DARK: Color = Color("3c444a")
const CONCRETE_WORN: Color = Color("4f565b")
const RUST: Color = Color("824731")
const RUST_DARK: Color = Color("552e21")
const STEEL: Color = Color("35434d")
const TARP: Color = Color("7b7052")
const TEAL_DOOR: Color = Color("346669")
const PAD_MARK: Color = Color("d1ae4e")
const SODIUM: Color = Color("ffab4a")
const AMBER_BEACON: Color = Color("ff922b")
const WIN_WARM: Color = Color("f0b264")
const WIN_DARK: Color = Color("131a20")
const GLASS: Color = Color("10171d")

var _ground: GroundHeight = null
var _mb: MassBuilder = null
var _origin_y: float = 110.6
var _pad_world_transforms: Array[Transform3D] = []
var _floor_bodies: Array[StaticBody3D] = []
var _wall_bodies: Array[StaticBody3D] = []


func _ready() -> void:
	name = "LowerDoggerlandPilot"
	_ground = GroundHeight.new(get_tree())
	_origin_y = _ground.at(SITE_XZ)

	# Local frame: +Z climbs uphill, +Y = world UP, +X = right along contour.
	var fwd := Vector3(UPHILL_XZ.x, 0.0, UPHILL_XZ.y).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	global_transform = Transform3D(Basis(right, Vector3.UP, fwd), Vector3(SITE_XZ.x, _origin_y, SITE_XZ.y))

	_mb = MassBuilder.new()
	_build_pilot_block()

	var mesh_inst := _mb.furnish(self)
	mesh_inst.name = "PilotBlockMeshes"
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_add_local_lights()
	_spawn_rooftop_hover_cars()
	print("[LowerDoggerlandPilot] Built at %s (base_y=%.1f m, %d pads, %d floors, %d walls)"
			% [str(SITE_XZ), _origin_y, _pad_world_transforms.size(), _floor_bodies.size(), _wall_bodies.size()])


func get_rooftop_pads() -> Array[Transform3D]:
	return _pad_world_transforms.duplicate()


func _build_pilot_block() -> void:
	# Exact stepped terrace heights matched to the profiled slope (108.6 -> 119.4 m).
	var y0: float = 0.8
	var y1: float = 4.6
	var y2: float = 8.4

	# ── Tier 1 (Z = -18 .. -4 m, entry terrace + food stall alcove + Pad #1) ──
	_add_walk_slab("T1_Sidewalk", Vector3(0.0, y0, -11.0), Vector3(6.4, 0.5, 14.0), CONCRETE_WORN, true)
	# Entry rock plinths + diagonal steel stilts under front apron
	_add_retaining_base(Vector3(-6.2, y0 - 0.1, -11.2), Vector3(9.0, 0.6, 13.0))
	_add_retaining_base(Vector3(6.4, y0 - 0.1, -11.0), Vector3(9.2, 0.6, 13.2))

	# T1 Left: 2-storey brutalist concrete base + cantilevered rusty shack over alley
	_add_solid_building(Vector3(-6.2, y0, -11.2), Vector3(8.6, 6.2, 12.6), CONCRETE)
	_add_door_and_trim(Vector3(-1.86, y0 + 1.15, -14.2), 1.0, TEAL_DOOR)
	_add_window_row(Vector3(-1.86, y0 + 4.0, -11.0), 1.0, 3, 2.8, 0)
	_add_cantilever_shack(Vector3(-3.0, y0 + 3.25, -9.2), Vector3(4.2, 2.9, 5.2), 1.0, RUST)
	_add_diagonal_stilts(Vector3(-1.95, y0, -10.8), 1.0, 3, 2.4, 3.3)
	_add_drain_pipe(Vector3(-1.82, y0, -16.8), 6.8)
	_add_street_lamp(Vector3(-2.35, y0, -15.6), 1.0, 4.1)

	# T1 Right: Recessed food stall alcove + Pad #1 (5x7 m) on flat concrete roof!
	_add_solid_building(Vector3(7.4, y0, -11.0), Vector3(7.2, 6.0, 12.8), CONCRETE_DARK)
	_add_solid_building(Vector3(3.1, y0, -15.4), Vector3(2.4, 6.0, 4.0), CONCRETE)
	_add_solid_building(Vector3(3.1, y0, -6.6), Vector3(2.4, 6.0, 4.0), CONCRETE)
	# Roof cap spanning full T1 Right block so Pad #1 sits cleanly on flat concrete
	_add_walk_slab("T1_RoofDeck", Vector3(6.4, y0 + 6.0, -11.0), Vector3(9.2, 0.55, 13.0), CONCRETE, false)
	_add_street_stall_alcove(Vector3(2.55, y0, -11.0))
	_add_rooftop_hover_pad(Vector3(6.4, y0 + 6.0, -11.0), 0.0, true, false) # Pad #1 (taxi!)
	# Exterior walkable steel ramp/stair on back-right edge down to T2
	_add_walk_ramp("T1_RoofStair", Vector3(9.6, y0 + 5.95, -6.0), Vector3(9.6, y1 + 0.05, 4.0), 1.5, RUST_DARK)

	# ── Ramp T1 -> T2 (central alley, 3.8 m rise over 10.0 m = 20.8 deg <= 24 deg!) ──
	_add_walk_ramp("Alley_Ramp_T1_T2", Vector3(0.0, y0, -4.2), Vector3(0.0, y1, 5.8), 3.4, CONCRETE_WORN)

	# ── Tier 2 (Z = +5.8 .. +17.8 m, tighter canyon + Pad #2 staggered right!) ──
	_add_walk_slab("T2_Sidewalk", Vector3(0.0, y1, 11.8), Vector3(6.2, 0.5, 12.2), CONCRETE_WORN, true)
	_add_retaining_base(Vector3(-6.4, y1 - 0.1, 8.6), Vector3(9.4, 0.6, 17.6))
	_add_retaining_base(Vector3(6.5, y1 - 0.1, 11.8), Vector3(9.2, 0.6, 13.0))

	# T2 Left: 3-storey brutalist + rusty container parasitic tenement looming over alley
	_add_solid_building(Vector3(-6.4, y1, 9.6), Vector3(9.0, 9.2, 16.0), CONCRETE_DARK)
	_add_cantilever_shack(Vector3(-3.3, y1 + 3.2, 10.8), Vector3(4.6, 3.0, 6.2), 1.0, RUST_DARK)
	_add_cantilever_shack(Vector3(-5.2, y1 + 9.2, 12.6), Vector3(5.6, 2.9, 6.8), 1.0, RUST)
	_add_door_and_trim(Vector3(-1.86, y1 + 1.15, 14.0), 1.0, TEAL_DOOR)
	_add_window_row(Vector3(-1.86, y1 + 6.4, 9.2), 1.0, 4, 3.0, 1)
	_add_street_lamp(Vector3(-2.3, y1, 8.2), 1.0, 4.0)
	_add_drain_pipe(Vector3(-1.82, y1, 16.6), 9.6)

	# T2 Right: 2-storey concrete block crowned with Pad #2 (staggered North of Pad #1!)
	_add_solid_building(Vector3(6.5, y1, 11.8), Vector3(8.8, 5.8, 12.4), CONCRETE)
	_add_walk_slab("T2_RoofDeck", Vector3(6.5, y1 + 5.8, 11.8), Vector3(9.2, 0.55, 12.8), CONCRETE, false)
	_add_window_row(Vector3(2.06, y1 + 3.4, 11.8), -1.0, 3, 2.8, 2)
	_add_awning(Vector3(2.05, y1 + 2.85, 11.8), -1.0, 1.35, 9.6, TARP)
	_add_rooftop_hover_pad(Vector3(6.5, y1 + 5.8, 11.8), 0.0, true, true) # Pad #2
	_add_walk_ramp("T2_RoofStair", Vector3(9.7, y1 + 5.75, 16.6), Vector3(9.7, y2 + 0.05, 25.0), 1.5, RUST_DARK)

	# ── Ramp T2 -> T3 (3.8 m rise over 10.0 m = 20.8 deg <= 24 deg!) ──
	_add_walk_ramp("Alley_Ramp_T2_T3", Vector3(0.0, y1, 17.8), Vector3(0.0, y2, 27.8), 3.4, CONCRETE_WORN)

	# ── Tier 3 (Z = +27.8 .. +40.0 m, upper rock wall + Pad #3 staggered left!) ──
	_add_walk_slab("T3_Sidewalk", Vector3(0.0, y2, 33.8), Vector3(6.4, 0.5, 12.4), CONCRETE_WORN, true)
	# Heavy poured retaining wall anchoring the entire block into the steep volcanic ridge
	_add_solid_building(Vector3(0.0, y2, 41.2), Vector3(24.0, 10.8, 3.6), CONCRETE_DARK)
	_add_retaining_base(Vector3(-6.6, y2 - 0.1, 33.8), Vector3(9.6, 0.6, 12.6))
	_add_retaining_base(Vector3(6.6, y2 - 0.1, 33.8), Vector3(9.4, 0.6, 12.6))

	# T3 Left: Utility bunker crowned with Pad #3 (5x7 m, staggered West across alley!)
	_add_solid_building(Vector3(-6.6, y2, 33.8), Vector3(9.2, 5.4, 12.2), CONCRETE)
	_add_walk_slab("T3_RoofDeck", Vector3(-6.6, y2 + 5.4, 33.8), Vector3(9.6, 0.55, 12.6), CONCRETE, false)
	_add_rooftop_hover_pad(Vector3(-6.6, y2 + 5.4, 32.8), 0.0, false, true) # Pad #3 (civilian!)
	# Rusty water tank & antenna mast tucked strictly behind Pad #3 (clear of approach cone!)
	_mb.box(Vector3(2.2, 2.4, 2.2), Vector3(-9.8, y2 + 6.9, 38.6), RUST_DARK)
	_mb.box(Vector3(0.14, 5.8, 0.14), Vector3(-10.4, y2 + 8.6, 39.2), STEEL)
	_mb.lamp(Vector3(0.24, 0.24, 0.24), Vector3(-10.4, y2 + 11.6, 39.2), AMBER_BEACON, 3.2)

	# T3 Right: Tall 3-storey corner anchor block framing the uphill canyon exit
	_add_solid_building(Vector3(6.6, y2, 33.8), Vector3(9.0, 9.8, 12.2), CONCRETE_DARK)
	_add_cantilever_shack(Vector3(4.8, y2 + 9.8, 33.6), Vector3(5.2, 3.0, 6.4), -1.0, RUST)
	_add_window_row(Vector3(2.05, y2 + 4.2, 33.8), -1.0, 3, 2.9, 3)
	_add_street_lamp(Vector3(2.25, y2, 30.2), -1.0, 4.1)

	# ── Visual-only overhead catwalk & sagging cables (STRICTLY outside hover pad cones!) ──
	# Catwalk spans between T2 Left and T2 Right well north of Pad #1 and south of Pad #2
	_add_visual_catwalk(Vector3(0.0, y1 + 5.5, 4.0), 4.8)
	_add_sagging_cable(Vector3(-1.85, y0 + 5.4, -14.8), Vector3(1.9, y0 + 5.1, -15.6), 0.72)
	_add_sagging_cable(Vector3(-1.85, y1 + 5.8, 15.8), Vector3(2.05, y1 + 5.3, 14.2), 0.68)
	_add_sagging_cable(Vector3(-1.85, y1 + 6.9, 3.6), Vector3(2.05, y1 + 6.3, 3.0), 0.55)
	_add_sagging_cable(Vector3(-2.0, y2 + 5.2, 29.0), Vector3(2.05, y2 + 6.0, 29.8), 0.52)


func _add_retaining_base(center: Vector3, size: Vector3) -> void:
	# Deep poured-concrete foundation plunging into basalt rock so no terrace ever floats
	var h: float = STILT_DEPTH
	_mb.box(Vector3(size.x, h, size.z), Vector3(center.x, center.y - h * 0.5, center.z), CONCRETE_DARK)
	# Heavy vertical concrete buttress ribs on the front downhill face
	for i in 3:
		var rx: float = center.x + (float(i) - 1.0) * (size.x * 0.34)
		_mb.box(Vector3(0.85, h * 0.82, 0.9), Vector3(rx, center.y - h * 0.41, center.z - size.z * 0.5 - 0.32), CONCRETE)


func _add_solid_building(base_center: Vector3, size: Vector3, color: Color) -> void:
	var c := Vector3(base_center.x, base_center.y + size.y * 0.5, base_center.z)
	_mb.box(size, c, color)
	# Subtle roof parapet lip for crisp silhouette planes
	_mb.box(Vector3(size.x + 0.16, 0.24, size.z + 0.16), Vector3(c.x, base_center.y + size.y + 0.1, c.z), CONCRETE_DARK)
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	body.position = c
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	body.add_child(col)
	add_child(body)
	_wall_bodies.append(body)


func _add_walk_slab(node_name: String, top_center: Vector3, size: Vector3, color: Color, add_curb: bool) -> void:
	var c := Vector3(top_center.x, top_center.y - size.y * 0.5, top_center.z)
	_mb.box(size, c, color)
	if add_curb:
		for sgn: float in [-1.0, 1.0]:
			_mb.box(Vector3(0.28, 0.18, size.z), Vector3(top_center.x + sgn * (ALLEY_HALF_W + 0.14), top_center.y + 0.08, top_center.z), CONCRETE_DARK)
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group(&"floor")
	body.position = c
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	body.add_child(col)
	add_child(body)
	_floor_bodies.append(body)


func _add_walk_ramp(node_name: String, from_top: Vector3, to_top: Vector3, width: float, color: Color) -> void:
	var delta := to_top - from_top
	var run := delta.length()
	var thick := 0.42
	var mid := (from_top + to_top) * 0.5
	var dir := delta.normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var up := right.cross(dir).normalized()
	var basis := Basis(right, up, -dir)
	var box_pos := mid - up * (thick * 0.5)
	_mb.frame = Transform3D(basis, box_pos)
	_mb.box(Vector3(width, thick, run), Vector3.ZERO, color)
	# Low rusted side guardrails along stair-ramps (visual only, clears navigation)
	for sgn: float in [-1.0, 1.0]:
		_mb.box(Vector3(0.08, 0.92, run), Vector3(sgn * (width * 0.5 - 0.06), thick * 0.5 + 0.46, 0.0), RUST_DARK)
	_mb.frame = Transform3D.IDENTITY

	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group(&"floor")
	body.transform = Transform3D(basis, box_pos)
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(width, thick, run)
	col.shape = bx
	body.add_child(col)
	add_child(body)
	_floor_bodies.append(body)


func _add_cantilever_shack(base_pos: Vector3, size: Vector3, face_dir: float, color: Color) -> void:
	# Visual-only parasitic corrugated add-on perched high (Y >= 2.8 m) so alley stays open!
	var c := Vector3(base_pos.x, base_pos.y + size.y * 0.5, base_pos.z)
	_mb.box(size, c, color)
	# Corrugated sloping sheet-metal roof overhang
	_mb.frame = Transform3D(Basis(Vector3.BACK, -face_dir * 0.14), Vector3(c.x + face_dir * 0.25, base_pos.y + size.y + 0.18, c.z))
	_mb.box(Vector3(size.x + 0.95, 0.12, size.z + 0.45), Vector3.ZERO, RUST_DARK)
	_mb.frame = Transform3D.IDENTITY
	# Vertical corrugated steel ribs + single small warm-lit window
	for i in 5:
		var rz: float = c.z - size.z * 0.4 + float(i) * (size.z * 0.2)
		_mb.box(Vector3(0.08, size.y * 0.92, 0.10), Vector3(c.x + face_dir * (size.x * 0.5 + 0.03), c.y, rz), RUST_DARK)
	_mb.box(Vector3(0.08, 0.85, 1.1), Vector3(c.x + face_dir * (size.x * 0.5 + 0.04), c.y + 0.2, c.z + 0.4), GLASS)
	_mb.lamp(Vector3(0.04, 0.65, 0.88), Vector3(c.x + face_dir * (size.x * 0.5 + 0.06), c.y + 0.2, c.z + 0.4), WIN_WARM, 1.35)


func _add_diagonal_stilts(wall_base: Vector3, face_dir: float, count: int, spacing: float, reach_y: float) -> void:
	for i in count:
		var z: float = wall_base.z + (float(i) - float(count - 1) * 0.5) * spacing
		var a := Vector3(wall_base.x - face_dir * 0.1, wall_base.y + 0.1, z)
		var b := Vector3(wall_base.x + face_dir * 0.88, wall_base.y + reach_y, z)
		var mid := (a + b) * 0.5
		_mb.box(Vector3(0.24, 0.24, a.distance_to(b)), mid, RUST_DARK, Basis.looking_at(b - a, Vector3.RIGHT))


func _add_street_stall_alcove(center: Vector3) -> void:
	# Cramped street noodle/food kiosk tucked inside T1 Right alcove
	_mb.box(Vector3(1.1, 1.05, 4.2), center + Vector3(0.7, 0.52, 0.0), CONCRETE)
	_mb.box(Vector3(1.25, 0.10, 4.4), center + Vector3(0.62, 1.08, 0.0), RUST)
	for i in 3:
		_mb.box(Vector3(0.42, 0.58, 0.42), center + Vector3(-0.35, 0.29, -1.25 + float(i) * 1.25), RUST_DARK)
	# Warm sodium market lamp casting strong lower-Doggerland pool
	_mb.box(Vector3(0.18, 0.18, 3.6), center + Vector3(0.15, 2.55, 0.0), STEEL)
	_mb.lamp(Vector3(0.16, 0.12, 3.3), center + Vector3(0.15, 2.46, 0.0), SODIUM, 3.8)
	_add_awning(center + Vector3(1.0, 2.82, 0.0), -1.0, 1.85, 5.2, TARP)


func _add_awning(edge_pos: Vector3, face_dir: float, depth: float, width: float, color: Color) -> void:
	_mb.frame = Transform3D(Basis(Vector3.BACK, -face_dir * 0.24), edge_pos + Vector3(face_dir * depth * 0.5, -0.18, 0.0))
	_mb.box(Vector3(depth, 0.09, width), Vector3.ZERO, color)
	_mb.frame = Transform3D.IDENTITY


func _add_rooftop_hover_pad(center: Vector3, yaw: float, open_front: bool, open_back: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	_mb.frame = Transform3D(b, center)
	# Concrete pad apron + worn yellow/cream landing square outline + H mark
	_mb.box(Vector3(PAD_SIZE.x + 0.7, 0.08, PAD_SIZE.y + 0.7), Vector3(0.0, 0.22, 0.0), CONCRETE_DARK)
	var hw := PAD_SIZE.x * 0.5
	var hl := PAD_SIZE.y * 0.5
	for sx: float in [-1.0, 1.0]:
		_mb.box(Vector3(0.28, 0.04, PAD_SIZE.y), Vector3(sx * (hw - 0.14), 0.28, 0.0), PAD_MARK)
	for sz: float in [-1.0, 1.0]:
		_mb.box(Vector3(PAD_SIZE.x, 0.04, 0.28), Vector3(0.0, 0.28, sz * (hl - 0.14)), PAD_MARK)
	# Crisp H center mark clearly readable from descending hover-cars
	_mb.box(Vector3(0.28, 0.04, 2.8), Vector3(-0.95, 0.28, 0.0), PAD_MARK)
	_mb.box(Vector3(0.28, 0.04, 2.8), Vector3(0.95, 0.28, 0.0), PAD_MARK)
	_mb.box(Vector3(2.1, 0.04, 0.28), Vector3(0.0, 0.28, 0.0), PAD_MARK)
	# Rusted corner guardrail posts + amber landing beacons (always clear above!)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px: float = sx * (hw + 0.35)
			var pz: float = sz * (hl + 0.35)
			_mb.box(Vector3(0.14, 1.05, 0.14), Vector3(px, 0.52, pz), RUST_DARK)
			_mb.lamp(Vector3(0.22, 0.20, 0.22), Vector3(px, 1.12, pz), AMBER_BEACON, 3.2)
	if not open_front:
		_mb.box(Vector3(PAD_SIZE.x + 0.7, 0.10, 0.10), Vector3(0.0, 0.92, -hl - 0.35), RUST)
	if not open_back:
		_mb.box(Vector3(PAD_SIZE.x + 0.7, 0.10, 0.10), Vector3(0.0, 0.92, hl + 0.35), RUST)
	_mb.frame = Transform3D.IDENTITY
	_pad_world_transforms.append(global_transform * Transform3D(b, center + Vector3.UP * 0.68))


func _add_door_and_trim(pos: Vector3, face_dir: float, color: Color) -> void:
	_mb.box(Vector3(0.12, 2.3, 1.35), pos, color)
	_mb.box(Vector3(0.22, 0.16, 1.6), pos + Vector3(face_dir * 0.05, 1.24, 0.0), STEEL)
	_mb.lamp(Vector3(0.12, 0.10, 0.9), pos + Vector3(face_dir * 0.14, 1.34, 0.0), SODIUM, 2.8)


func _add_window_row(center: Vector3, face_dir: float, count: int, spacing: float, lit_index: int) -> void:
	for i in count:
		var wz: float = center.z + (float(i) - float(count - 1) * 0.5) * spacing
		_mb.box(Vector3(0.10, 1.1, 1.2), Vector3(center.x, center.y, wz), STEEL)
		if i == lit_index:
			_mb.lamp(Vector3(0.05, 0.85, 0.96), Vector3(center.x + face_dir * 0.04, center.y, wz), WIN_WARM, 1.45)
		else:
			_mb.box(Vector3(0.05, 0.85, 0.96), Vector3(center.x + face_dir * 0.04, center.y, wz), WIN_DARK)


func _add_street_lamp(base_pos: Vector3, arm_dir: float, height: float) -> void:
	_mb.box(Vector3(0.12, height, 0.12), base_pos + Vector3(0.0, height * 0.5, 0.0), STEEL)
	_mb.box(Vector3(0.95, 0.10, 0.12), base_pos + Vector3(arm_dir * 0.45, height, 0.0), STEEL)
	_mb.lamp(Vector3(0.36, 0.09, 0.20), base_pos + Vector3(arm_dir * 0.82, height - 0.07, 0.0), SODIUM, 3.6)


func _add_drain_pipe(base_pos: Vector3, height: float) -> void:
	_mb.box(Vector3(0.22, height, 0.22), base_pos + Vector3(0.0, height * 0.5, 0.0), STEEL)
	_mb.box(Vector3(0.30, 0.24, 0.30), base_pos + Vector3(0.0, 0.35, 0.0), RUST)


func _add_visual_catwalk(center: Vector3, span: float) -> void:
	# High overhead pedestrian sky-bridge strictly outside group "wall"
	_mb.box(Vector3(span, 0.22, 1.5), center, STEEL)
	for sz: float in [-0.72, 0.72]:
		_mb.box(Vector3(span, 0.95, 0.08), center + Vector3(0.0, 0.55, sz), RUST_DARK)


func _add_sagging_cable(a: Vector3, b: Vector3, sag: float) -> void:
	var segs: int = 6
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0) - Vector3.UP * (sin(t0 * PI) * sag)
		var p1: Vector3 = a.lerp(b, t1) - Vector3.UP * (sin(t1 * PI) * sag)
		var mid := (p0 + p1) * 0.5
		_mb.box(Vector3(0.065, 0.065, p0.distance_to(p1) + 0.02), mid, STEEL, Basis.looking_at(p1 - p0, Vector3.UP))


func _add_local_lights() -> void:
	# Restrained shadowless fixture lights (same idiom as FeederLane in docs/feeder_lane.md).
	var specs: Array[Array] = [
		[Vector3(1.6, 3.1, -11.0), Color("ffaa4e"), 3.2, 12.0],   # Stall sodium pool
		[Vector3(-0.8, 8.2, 8.6), Color("ffa44c"), 2.8, 12.5],    # Tier 2 canyon lamp
		[Vector3(5.6, 9.2, -10.4), Color("ffc270"), 2.4, 11.5],   # Pad #1 taxi rim light
		[Vector3(-5.8, 16.0, 32.2), Color("ffc270"), 2.4, 11.5],  # Pad #3 civilian rim light
	]
	for s: Array in specs:
		var omni := OmniLight3D.new()
		omni.position = s[0]
		omni.light_color = s[1]
		omni.light_energy = s[2]
		omni.omni_range = s[3]
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		add_child(omni)


func _spawn_rooftop_hover_cars() -> void:
	# Park real HoverCar instances on Pad #1 (taxi) and Pad #3 (civilian).
	# The Blender coachwork HoverCar opens its own doors automatically by proximity.
	if _pad_world_transforms.size() >= 1:
		var taxi := HoverCar.new()
		taxi.name = "DoggerlandPad1_Taxi"
		taxi.is_taxi = true
		taxi.livery = Color("b98a1e")
		add_child(taxi)
		taxi.global_transform = _pad_world_transforms[0]
	if _pad_world_transforms.size() >= 3:
		var civ := HoverCar.new()
		civ.name = "DoggerlandPad3_Hover"
		civ.is_taxi = false
		civ.livery = Color("35525a")
		add_child(civ)
		civ.global_transform = _pad_world_transforms[2]

# =============================================================================
# lower_doggerland_pilot.gd — LowerDoggerlandPilot
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) showcasing all FIVE distinct
# functional Lower Doggerland architectural kits (DoggerlandKits) interlocked
# organically on the real Aogashima volcanic slope at (368, -274):
#   - Tier 1 Left : Kit 04 Utility Pump House  (twin cisterns, flanged manifold)
#   - Tier 1 Right: Kit 02 Market Arcade       (colonnade, shutters, food stall)
#   - Tier 2 Left : Kit 01 Tenement Hive       (sleeping pods, balconies, AC)
#   - Tier 2 Right: Kit 03 Hover Repair Dock   (bay door, crane + Pad #1 5x7 m)
#   - Tier 3 Left : Kit 05 Freight & Taxi      (truss lift tower + Pad #2 5x7 m)
#   - Tier 3 Right: Kit 01 Tenement variant    (2-storey corner anchor)
#
# All kits batch into ONE MassBuilder mesh (painted_mass.gdshader + cabin_glass)
# with 3.2 m navmesh-safe alleys (CollisionLayers.FLOOR), <=22 deg ramps, and
# high overhangs/catwalks strictly outside group "wall".
# =============================================================================
class_name LowerDoggerlandPilot
extends Node3D

const P := preload("res://world/doggerland/kits/doggerland_kit_parts.gd")

## Profiled clear volcanic-slope anchor (108.6 m front -> 119.4 m rear).
const SITE_XZ: Vector2 = Vector2(368.0, -274.0)
const UPHILL_XZ: Vector2 = Vector2(0.771, -0.637)
const ALLEY_HALF_W: float = 1.6 # 3.2 m clear ground width (navmesh margin = 1.0 m)
const STILT_DEPTH: float = 24.0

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

	var fwd := Vector3(UPHILL_XZ.x, 0.0, UPHILL_XZ.y).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	global_transform = Transform3D(Basis(right, Vector3.UP, fwd), Vector3(SITE_XZ.x, _origin_y, SITE_XZ.y))

	_mb = MassBuilder.new()
	_build_five_kit_block()
	var wing_stats: Dictionary = DoggerlandWings.build_all(self, _mb, _wall_bodies, _floor_bodies, _pad_world_transforms)
	var west_stats: Dictionary = DoggerlandWestShore.build(self, _mb, _wall_bodies, _floor_bodies, _pad_world_transforms)
	var north_stats: Dictionary = DoggerlandNorthHub.build(self, _mb, _wall_bodies, _floor_bodies, _pad_world_transforms)

	var mesh_inst := _mb.furnish(self)
	mesh_inst.name = "PilotBlockMeshes"
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_add_local_lights()
	_spawn_rooftop_hover_cars()
	print("[LowerDoggerlandPilot] Full district at %s (base_y=%.1f m, east+%d west+%d north+%d bldgs, %d props, %d pads, %d floors, %d walls)"
			% [str(SITE_XZ), _origin_y, int(wing_stats["buildings"]), int(west_stats["buildings"]), int(north_stats["buildings"]),
			int(wing_stats["props"]) + int(west_stats["props"]) + int(north_stats["props"]),
			_pad_world_transforms.size(), _floor_bodies.size(), _wall_bodies.size()])


func get_rooftop_pads() -> Array[Transform3D]:
	return _pad_world_transforms.duplicate()


func _build_five_kit_block() -> void:
	var y0: float = 0.8
	var y1: float = 4.6
	var y2: float = 8.4
	var face_right := Basis.IDENTITY               # kit +X faces right (left-side buildings)
	var face_left := Basis(Vector3.UP, PI)         # kit +X faces left (right-side buildings)

	# ── Tier 1 (Z = -18 .. -4 m): Kit 04 Pump House (L) vs Kit 02 Market Arcade (R) ──
	_add_walk_slab("T1_Sidewalk", Vector3(0.0, y0, -11.0), Vector3(7.0, 0.5, 14.0), P.CONCRETE_WORN, true)
	_add_retaining_base(Vector3(-7.5, y0 - 0.1, -11.0), Vector3(10.2, 0.6, 13.0))
	_add_retaining_base(Vector3(7.2, y0 - 0.1, -11.0), Vector3(9.4, 0.6, 13.4))

	var t1l_xf := Transform3D(face_right, Vector3(-7.75, y0, -11.0))
	_register_kit(DoggerlandKits.spawn_kit(self, "utility_pump_house", t1l_xf, "T1L_PumpHouse"), t1l_xf)

	var t1r_xf := Transform3D(face_left, Vector3(7.2, y0, -11.0))
	_register_kit(DoggerlandKits.spawn_kit(self, "market_arcade", t1r_xf, "T1R_MarketArcade"), t1r_xf)

	# ── Walkable ramp T1 -> T2 (20.8 deg <= 24 deg for StepClimber) ──
	_add_walk_ramp("Alley_Ramp_T1_T2", Vector3(0.0, y0, -4.2), Vector3(0.0, y1, 5.8), 3.4, P.CONCRETE_WORN)

	# ── Tier 2 (Z = +5.8 .. +18.2 m): Kit 01 Tenement Hive (L) vs Kit 03 Repair Dock (R) ──
	_add_walk_slab("T2_Sidewalk", Vector3(0.0, y1, 12.0), Vector3(7.0, 0.5, 12.4), P.CONCRETE_WORN, true)
	_add_retaining_base(Vector3(-7.2, y1 - 0.1, 11.4), Vector3(9.4, 0.6, 13.2))
	_add_retaining_base(Vector3(7.4, y1 - 0.1, 11.8), Vector3(10.0, 0.6, 13.4))

	var t2l_xf := Transform3D(face_right, Vector3(-7.2, y1, 11.4))
	_register_kit(DoggerlandKits.spawn_kit(self, "tenement_hive", t2l_xf, "T2L_TenementHive"), t2l_xf)

	var t2r_xf := Transform3D(face_left, Vector3(7.4, y1, 11.8))
	_register_kit(DoggerlandKits.spawn_kit(self, "hover_repair_dock", t2r_xf, "T2R_RepairDock"), t2r_xf)
	_add_walk_slab("T2_Pad1Roof", Vector3(7.4, y1 + 5.8, 11.8), Vector3(9.6, 0.45, 13.0), P.CONCRETE, false)
	# Exterior steel stair connecting Pad #1 roof to Tier 3 sidewalk via a concrete landing
	_add_walk_ramp("T2_DockStair", Vector3(10.4, y1 + 5.75, 17.6), Vector3(10.4, y2 + 0.05, 26.2), 1.5, P.RUST_DARK)
	_add_walk_slab("T3_StairLanding", Vector3(7.4, y2, 27.1), Vector3(8.4, 0.45, 2.2), P.CONCRETE_WORN, false)
	_add_retaining_base(Vector3(7.4, y2 - 0.1, 27.1), Vector3(8.4, 0.6, 2.2))

	# ── Walkable ramp T2 -> T3 (20.8 deg) ──
	_add_walk_ramp("Alley_Ramp_T2_T3", Vector3(0.0, y1, 18.2), Vector3(0.0, y2, 28.2), 3.4, P.CONCRETE_WORN)

	# ── Tier 3 (Z = +28.2 .. +41.0 m): Kit 05 Freight & Taxi (L) vs Kit 01 2-storey Variant (R) ──
	_add_walk_slab("T3_Sidewalk", Vector3(0.0, y2, 34.4), Vector3(7.0, 0.5, 12.6), P.CONCRETE_WORN, true)
	_add_retaining_base(Vector3(-7.3, y2 - 0.1, 34.4), Vector3(9.8, 0.6, 13.2))
	_add_retaining_base(Vector3(7.2, y2 - 0.1, 34.4), Vector3(9.4, 0.6, 12.8))
	# Heavy poured rear retaining wall anchoring the upper edge into the basalt slope
	_add_wall_box(Vector3(0.0, y2 + 5.0, 42.4), Vector3(24.0, 10.6, 3.2), P.CONCRETE_DARK)

	var t3l_xf := Transform3D(face_right, Vector3(-7.3, y2, 34.4))
	_register_kit(DoggerlandKits.spawn_kit(self, "freight_taxi_transfer", t3l_xf, "T3L_FreightTaxi"), t3l_xf)
	_add_walk_slab("T3_Pad2Roof", Vector3(-7.3, y2 + 5.6, 35.9), Vector3(9.4, 0.45, 9.6), P.CONCRETE, false)

	# Seat the corner tenement 2.8 m lower into the retaining plinth so windows keep 1:1 scale as a 2-storey block
	var t3r_xf := Transform3D(face_left, Vector3(7.2, y2 - 2.8, 34.4))
	_register_kit(DoggerlandKits.spawn_kit(self, "tenement_hive", t3r_xf, "T3R_TenementLow"), t3r_xf)

	# ── High overhead catwalk & sagging utility cables (clear of hover-pad descent cones!) ──
	_add_visual_catwalk(Vector3(0.0, y1 + 5.4, 5.0), 5.6)
	P.sagging_cable(_mb, Vector3(-3.15, y0 + 6.0, -15.4), Vector3(2.8, y0 + 5.9, -14.8), 0.58)
	P.sagging_cable(_mb, Vector3(-2.6, y1 + 6.0, 17.6), Vector3(2.6, y1 + 5.5, 16.4), 0.68)
	P.sagging_cable(_mb, Vector3(-2.6, y2 + 5.8, 29.2), Vector3(2.8, y2 + 5.2, 29.8), 0.55)


func _register_kit(info: Dictionary, kit_local_xf: Transform3D) -> void:
	var w_sz: Vector3 = info["wall_size"]
	var w_off: Vector3 = info["wall_offset"]
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	body.transform = kit_local_xf * Transform3D(Basis.IDENTITY, w_off)
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = w_sz
	col.shape = bx
	body.add_child(col)
	add_child(body)
	_wall_bodies.append(body)
	for local_pad: Transform3D in info["pads"]:
		_pad_world_transforms.append(global_transform * local_pad)


func _add_wall_box(center: Vector3, size: Vector3, color: Color) -> void:
	_mb.box(size, center, color)
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	body.position = center
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	body.add_child(col)
	add_child(body)
	_wall_bodies.append(body)


func _add_retaining_base(center: Vector3, size: Vector3) -> void:
	var h: float = STILT_DEPTH
	_mb.box(Vector3(size.x, h, size.z), Vector3(center.x, center.y - h * 0.5, center.z), P.CONCRETE_DARK)
	for i in 3:
		var rx: float = center.x + (float(i) - 1.0) * (size.x * 0.34)
		_mb.box(Vector3(0.85, h * 0.82, 0.9), Vector3(rx, center.y - h * 0.41, center.z - size.z * 0.5 - 0.32), P.CONCRETE)


func _add_walk_slab(node_name: String, top_center: Vector3, size: Vector3, color: Color, add_curb: bool) -> void:
	var c := Vector3(top_center.x, top_center.y - size.y * 0.5, top_center.z)
	_mb.box(size, c, color)
	if add_curb:
		for sgn: float in [-1.0, 1.0]:
			_mb.box(Vector3(0.28, 0.18, size.z), Vector3(top_center.x + sgn * (ALLEY_HALF_W + 0.14), top_center.y + 0.08, top_center.z), P.CONCRETE_DARK)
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
	for sgn: float in [-1.0, 1.0]:
		var rx: float = sgn * (width * 0.5 - 0.06)
		P.baluster_rail(_mb, Vector3(rx, thick * 0.5, -run * 0.48), Vector3(rx, thick * 0.5, run * 0.48), 0.94, 1.8, P.RUST_DARK)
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


func _add_visual_catwalk(center: Vector3, span: float) -> void:
	_mb.box(Vector3(span, 0.22, 1.5), center, P.STEEL)
	for sz: float in [-0.72, 0.72]:
		P.baluster_rail(_mb, center + Vector3(-span * 0.5, 0.11, sz), center + Vector3(span * 0.5, 0.11, sz), 0.95, 1.2, P.RUST_DARK)


func _add_local_lights() -> void:
	var specs: Array[Array] = [
		[Vector3(2.2, 3.0, -11.0), Color("ffaa4e"), 3.6, 13.0],   # Kit 02 Market Arcade stall pool
		[Vector3(-1.4, 4.2, -11.0), Color("ffa454"), 2.4, 11.0],  # Kit 04 Pump House manifold wash
		[Vector3(1.6, 8.8, 11.4), Color("ffb45e"), 3.0, 12.5],    # Kit 03 Repair Dock bay wash
		[Vector3(6.6, 13.4, 12.8), Color("ffc476"), 2.8, 12.0],   # Pad #1 taxi rim light
		[Vector3(-7.0, 16.8, 35.8), Color("ffc476"), 2.8, 12.0],  # Pad #2 transfer taxi rim light
	]
	for s: Array in specs:
		var omni := OmniLight3D.new()
		omni.position = s[0]
		omni.light_color = s[1]
		omni.light_energy = s[2]
		omni.omni_range = s[3]
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		add_child(omni)


func _spawn_rooftop_hover_cars() -> void:
	var slots: Array[Array] = [
		[0, "DoggerlandPad1_Taxi", true, "b98a1e"],
		[1, "DoggerlandPad2_Hover", false, "35525a"],
		[3, "DoggerlandW1_TransferTaxi", true, "b98a1e"],
		[5, "DoggerlandW3_OverlookHover", false, "5a4a3c"],
		[6, "DoggerlandWest_TransferHover", false, "3b585f"],
	]
	for s: Array in slots:
		var idx: int = s[0]
		if idx < _pad_world_transforms.size():
			var car := HoverCar.new()
			car.name = s[1]
			car.is_taxi = s[2]
			car.livery = Color(s[3])
			add_child(car)
			car.global_transform = _pad_world_transforms[idx]

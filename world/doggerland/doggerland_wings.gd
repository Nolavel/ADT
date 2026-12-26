# =============================================================================
# doggerland_wings.gd — DoggerlandWings
#
# Phase 2 expansion builder for Lower Doggerland (docs/doggerland_expansion_study.md).
# Adds 3 terrain-informed, non-overlapping wings around the existing 6-building
# pilot spine (368, -274), reusing the 5 Blender GLB building kits and 4 Blender
# LOD0/1/2 landscape/utility props (zero new textures, zero wheeled roads):
#
#   Wing 1 — Downhill Market Basin (295..365, -228..-196, 2-12 deg, 6 buildings)
#            Wide flush pedestrian plaza, drain channels, benches, bollards,
#            low west rim preserving spawn vista toward Maruyama.
#   Wing 2 — Drainage Swale & Utility Toe (376..412, -252..-210, 8-18 deg, 3 buildings)
#            Pump House anchored at the 106 m low swale with visible pipe bridges
#            carrying brine/water uphill + open sluice channel.
#   Wing 3 — North Upper Bench Overlook (330..370, -338..-306, 6-13 deg, 4 buildings)
#            Elevated taxi/freight transfer overlooking the caldera + 2 tenements
#            + market corner kiosk, linked back to Pilot Tier 3.
#
# All coordinates are world-space verified clear of cty_030 (306.4, -263.3, 52x52),
# cty_031 (385.5, -134.1), cty_042 (339.1, -391.5), and cty_043 (489.0, -217.5).
# =============================================================================
class_name DoggerlandWings
extends RefCounted

const P := preload("res://world/doggerland/kits/doggerland_kit_parts.gd")
const STILT_DEPTH: float = 20.0


## Populate all 3 expansion wings as world-aligned children under `host` (using
## `host`'s inverse transform so all slabs/walls/lights sit neatly in local space).
static func build_all(host: Node3D, mb: MassBuilder, wall_out: Array[StaticBody3D],
		floor_out: Array[StaticBody3D], pad_worlds_out: Array[Transform3D]) -> Dictionary:
	var inv := host.global_transform.affine_inverse()
	var stats := {"buildings": 0, "props": 0, "lights": 0, "pads": 0}

	# ── Helper lambdas (capture inv/host/mb) ─────────────────────────────────
	var to_local := func(wx: float, wy: float, wz: float, yaw_deg: float = 0.0) -> Transform3D:
		var world_xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(wx, wy, wz))
		return inv * world_xf

	var add_building := func(kit_id: String, node_name: String, wx: float, wy: float, wz: float,
			yaw_deg: float, plinth_w: float, plinth_d: float, sink_y: float = 0.0) -> void:
		var base_xf: Transform3D = to_local.call(wx, wy - sink_y, wz, yaw_deg)
		var info: Dictionary = DoggerlandKits.spawn_kit(host, kit_id, base_xf, node_name)
		var w_sz: Vector3 = info["wall_size"]
		var w_off: Vector3 = info["wall_offset"]
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.collision_layer = CollisionLayers.WALL
		body.collision_mask = 0
		body.add_to_group(&"wall")
		body.transform = base_xf * Transform3D(Basis.IDENTITY, w_off)
		var col := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = w_sz
		col.shape = bx
		body.add_child(col)
		host.add_child(body)
		wall_out.append(body)

		# Deep poured retaining plinth anchoring building squarely into volcanic basalt
		var prev := mb.frame
		mb.frame = to_local.call(wx, wy, wz, yaw_deg)
		mb.box(Vector3(plinth_w, STILT_DEPTH, plinth_d), Vector3(0.0, -STILT_DEPTH * 0.5, 0.0), P.CONCRETE_DARK)
		for i in 2:
			var rx: float = (float(i) - 0.5) * (plinth_w * 0.62)
			mb.box(Vector3(0.85, STILT_DEPTH * 0.78, 0.90),
					Vector3(rx, -STILT_DEPTH * 0.39, plinth_d * 0.5 + 0.30), P.CONCRETE)
		mb.frame = prev

		for local_pad: Transform3D in info["pads"]:
			pad_worlds_out.append(host.global_transform * local_pad)
			stats["pads"] += 1
		stats["buildings"] += 1

	var add_prop := func(prop_id: String, node_name: String, wx: float, wy: float, wz: float,
			yaw_deg: float) -> void:
		DoggerlandKits.spawn_prop(host, prop_id, to_local.call(wx, wy, wz, yaw_deg), node_name)
		stats["props"] += 1

	var add_floor := func(node_name: String, wx: float, wy: float, wz: float,
			sx: float, sy: float, sz: float, yaw_deg: float = 0.0, col_paint: Color = P.CONCRETE_WORN,
			add_skirt: bool = false) -> void:
		var xf: Transform3D = to_local.call(wx, wy - sy * 0.5, wz, yaw_deg)
		var prev := mb.frame
		mb.frame = xf
		mb.box(Vector3(sx, sy, sz), Vector3.ZERO, col_paint)
		if add_skirt:
			mb.box(Vector3(sx - 0.2, 8.0, sz - 0.2), Vector3(0.0, -4.0 - sy * 0.5, 0.0), P.CONCRETE_DARK)
		mb.frame = prev
		var body := StaticBody3D.new()
		body.name = node_name
		body.collision_layer = CollisionLayers.FLOOR
		body.collision_mask = 0
		body.add_to_group(&"floor")
		body.transform = xf
		var col := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(sx, sy, sz)
		col.shape = bx
		body.add_child(col)
		host.add_child(body)
		floor_out.append(body)

	var add_ramp := func(node_name: String, a_w: Vector3, b_w: Vector3, width: float,
			color: Color = P.CONCRETE_WORN) -> void:
		var a: Vector3 = inv * a_w
		var b: Vector3 = inv * b_w
		var delta := b - a
		var run := delta.length()
		var thick := 0.44
		var mid := (a + b) * 0.5
		var dir := delta.normalized()
		var right := dir.cross(Vector3.UP).normalized()
		var up := right.cross(dir).normalized()
		var basis := Basis(right, up, -dir)
		var box_pos := mid - up * (thick * 0.5)
		var prev := mb.frame
		mb.frame = Transform3D(basis, box_pos)
		mb.box(Vector3(width, thick, run), Vector3.ZERO, color)
		for sgn: float in [-1.0, 1.0]:
			var rx: float = sgn * (width * 0.5 - 0.06)
			P.baluster_rail(mb, Vector3(rx, thick * 0.5, -run * 0.48), Vector3(rx, thick * 0.5, run * 0.48), 0.94, 1.8, P.RUST_DARK)
		mb.frame = prev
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
		host.add_child(body)
		floor_out.append(body)

	var add_light := func(wx: float, wy: float, wz: float, hex: String, energy: float, rng: float) -> void:
		var omni := OmniLight3D.new()
		omni.transform = to_local.call(wx, wy, wz, 0.0)
		omni.light_color = Color(hex)
		omni.light_energy = energy
		omni.omni_range = rng
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		host.add_child(omni)
		stats["lights"] += 1

	# ═════════════════════════════════════════════════════════════════════════
	# WING 1: DOWNHILL MARKET BASIN (X=304..358, Z=-224..-198, y=113.6 m)
	# Cleans east terrain rise (112.4-113.5 m) so plaza, drains, benches, and
	# bollards sit crisp and dry; low west edge keeps spawn vista wide open!
	# ═════════════════════════════════════════════════════════════════════════
	var py1: float = 113.6
	add_floor.call("W1_PlazaDeck", 332.0, py1, -214.0, 50.0, 0.55, 28.0, 0.0, P.CONCRETE_WORN, true)

	# 6 buildings framing the arrival plaza (all clear of cty_030 south wall Z=-237.3!)
	add_building.call("market_arcade", "W1_Market_W", 304.0, py1, -203.0, 0.0, 9.6, 13.6)
	add_building.call("hover_repair_dock", "W1_Repair_SW", 304.0, py1, -221.0, 0.0, 10.2, 13.6)
	add_building.call("market_arcade", "W1_Market_S", 328.0, py1, -198.0, 90.0, 9.6, 13.6)
	add_building.call("freight_taxi_transfer", "W1_Transfer_NW", 342.0, py1, -226.0, 180.0, 10.0, 13.2)
	add_building.call("tenement_hive", "W1_Tenement_NE", 358.0, py1, -206.0, 180.0, 9.4, 13.2)
	add_building.call("tenement_hive", "W1_Tenement_SE", 358.0, py1, -222.0, 180.0, 9.4, 13.2, 2.8)

	# Flush central stormwater sluice running east across plaza toward drainage swale!
	for i in 9:
		add_prop.call("drain_channel", "W1_Drain_%d" % i, 314.0 + float(i) * 4.0, py1, -213.5, 90.0)
	# Plaza social benches & warm sodium bollards (no street poles!)
	add_prop.call("plaza_bench", "W1_Bench_1", 322.0, py1, -209.5, 0.0)
	add_prop.call("plaza_bench", "W1_Bench_2", 336.0, py1, -209.5, 0.0)
	add_prop.call("plaza_bench", "W1_Bench_3", 329.0, py1, -218.2, 0.0)
	for bx_z: Vector2 in [
		Vector2(314.0, -207.0), Vector2(314.0, -220.0),
		Vector2(328.0, -207.0), Vector2(328.0, -220.0),
		Vector2(344.0, -207.0), Vector2(348.0, -216.0),
	]:
		add_prop.call("lantern_bollard", "W1_Bollard_%d_%d" % [int(bx_z.x), int(-bx_z.y)],
				bx_z.x, py1, bx_z.y, 0.0)

	# Walkable ramps linking Market Basin -> Pilot Tier 1 (359.5, 111.4, -267.0)
	add_floor.call("W1_EastApron", 358.0, py1 - 0.1, -238.0, 8.0, 0.5, 14.0, 0.0, P.CONCRETE_WORN, true)
	add_ramp.call("W1_to_Pilot_Ramp", Vector3(358.0, py1 - 0.1, -245.0), Vector3(359.5, 111.4, -263.0), 3.6)

	# Key public sodium lights (shadowless, capped budget!)
	add_light.call(320.0, py1 + 3.4, -209.0, "ffaa4e", 3.6, 14.0)
	add_light.call(338.0, py1 + 3.4, -214.0, "ffaa4e", 3.6, 14.0)
	add_light.call(310.0, py1 + 3.0, -220.0, "ffb45e", 2.8, 12.0)

	# ═════════════════════════════════════════════════════════════════════════
	# WING 2: DRAINAGE SWALE & UTILITY TOE (X=384..404, Z=-246..-216, y=108.0 m)
	# Lowest elevation (-5.6 m below Market Basin) — stormwater hits Pump House!
	# ═════════════════════════════════════════════════════════════════════════
	var py2: float = 108.0
	add_floor.call("W2_SwaleDeck", 392.0, py2, -227.0, 26.0, 0.55, 22.0, 0.0, P.CONCRETE_WORN, true)
	add_building.call("utility_pump_house", "W2_PumpHouse_Toe", 404.0, py2, -228.0, 180.0, 9.8, 13.2)
	add_building.call("hover_repair_dock", "W2_Repair_Swale", 384.0, py2 + 0.8, -215.0, 90.0, 10.2, 13.6)
	add_building.call("tenement_hive", "W2_Tenement_E", 404.0, 112.4, -247.0, 180.0, 9.6, 13.2)

	# Visible hydrology: sluice channels feeding Pump House + anchored brine pipe bridges!
	for i in 5:
		add_prop.call("drain_channel", "W2_Drain_%d" % i, 378.0 + float(i) * 4.0, py2, -228.0, 90.0)
	add_prop.call("pipe_bridge", "W2_PipeBridge_1", 401.2, py2 + 4.8, -237.5, 90.0)
	add_prop.call("pipe_bridge", "W2_PipeBridge_2", 404.0, py2 + 5.2, -237.5, 90.0)
	add_prop.call("lantern_bollard", "W2_Bollard_1", 384.0, py2, -225.0, 0.0)
	add_prop.call("lantern_bollard", "W2_Bollard_2", 394.0, py2, -225.0, 0.0)

	# Walkable connector Wing 1 (356, 113.6, -214) -> Wing 2 (379, 108.0, -226) (~12 deg!)
	add_ramp.call("W1_to_W2_Ramp", Vector3(356.0, py1, -214.0), Vector3(379.0, py2, -226.0), 3.6)
	add_light.call(396.0, py2 + 3.2, -228.0, "ffa454", 3.2, 13.0)
	add_light.call(384.0, py2 + 4.6, -220.0, "ffb45e", 2.6, 12.0)

	# ═════════════════════════════════════════════════════════════════════════
	# WING 3: NORTH UPPER BENCH OVERLOOK (X=338..362, Z=-330..-312, y=123.4 m)
	# Clears rear volcanic slope (122.6 m) so zero terrain pokes through!
	# ═════════════════════════════════════════════════════════════════════════
	var py3: float = 123.4
	add_floor.call("W3_BenchDeck", 350.0, py3, -321.0, 30.0, 0.55, 28.0, 0.0, P.CONCRETE_WORN, true)
	add_building.call("freight_taxi_transfer", "W3_Transfer_Overlook", 338.0, py3, -312.0, 0.0, 10.0, 13.2)
	add_building.call("market_arcade", "W3_Market_Kiosk", 358.0, py3, -312.0, 180.0, 9.4, 13.6)
	add_building.call("tenement_hive", "W3_Tenement_N1", 340.0, py3, -330.0, 0.0, 9.6, 13.2)
	add_building.call("tenement_hive", "W3_Tenement_N2", 361.0, py3, -330.0, 180.0, 9.6, 13.2, 2.8)

	add_prop.call("plaza_bench", "W3_Bench_1", 346.8, py3, -315.5, 90.0)
	add_prop.call("plaza_bench", "W3_Bench_2", 352.2, py3, -324.5, 90.0)
	for i in 5:
		add_prop.call("drain_channel", "W3_Drain_%d" % i, 349.5, py3, -311.5 - float(i) * 4.0, 0.0)
	add_prop.call("lantern_bollard", "W3_Bollard_1", 346.0, py3, -310.0, 0.0)
	add_prop.call("lantern_bollard", "W3_Bollard_2", 353.0, py3, -310.0, 0.0)
	add_prop.call("lantern_bollard", "W3_Bollard_3", 349.5, py3, -334.0, 0.0)

	# Elevated scenic contour walkway linking Pilot Tier 3 (388, 119.0, -296) -> Wing 3 (362, 123.4, -310)
	add_ramp.call("Pilot_to_W3_Bridge", Vector3(388.0, 119.0, -296.0), Vector3(362.0, py3, -310.0), 3.4, P.STEEL)
	add_light.call(349.5, py3 + 3.4, -314.0, "ffaa4e", 3.4, 13.0)
	add_light.call(349.5, py3 + 3.4, -326.0, "ffaa4e", 2.8, 12.0)

	return stats

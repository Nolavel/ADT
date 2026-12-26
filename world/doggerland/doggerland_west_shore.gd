# =============================================================================
# doggerland_west_shore.gd — DoggerlandWestShore
#
# Purposeful 5-building West Shore Agro-Cluster centered around Kit 06
# (Hydroponic & Condensate Stack, 15.2 m / 19.5 m) on the dry caldera pocket
# between cty_010 (-300.3, -61.9), cty_024 (-422.1, -36.6), and cty_025
# (-403.7, -136.7). Grounded in real Aogashima elevations (106.0 -> 114.4 m):
#
#   Center (111.4 m): Kit 06 Hydroponic Stack (-360, -80, +X) facing
#                     Kit 02 Market Arcade    (-339, -82, -X) across an 11.8 m court
#   North  (108.4 m): Kit 04 Pump House       (-360, -100, +X) anchored at drainage toe
#                     + 2 pipe bridges tied into Kit 06 + Kit 05 Transfer (-340, -105, -X)
#   South  (113.8 m): Kit 01 Tenement (2-st.) (-358, -59, +X) stepping up 2.4 m
#
# Zero wheeled roads/kerbs; shared Blender GLB kits & LOD0/1/2 props only.
# =============================================================================
class_name DoggerlandWestShore
extends RefCounted

const P := preload("res://world/doggerland/kits/doggerland_kit_parts.gd")
const SITE_XZ: Vector2 = Vector2(-360.0, -80.0)
const BASE_Y: float = 111.4
const NORTH_Y: float = 109.8
const SOUTH_Y: float = 113.8
const PLINTH_DEPTH: float = 18.0


static func build(host: Node3D, mb: MassBuilder, wall_out: Array[StaticBody3D],
		floor_out: Array[StaticBody3D], pad_worlds_out: Array[Transform3D]) -> Dictionary:
	var inv := host.global_transform.affine_inverse()
	var stats := {"buildings": 0, "props": 0, "pads": 0}

	var to_local := func(wx: float, wy: float, wz: float, yaw_deg: float = 0.0) -> Transform3D:
		return inv * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(wx, wy, wz))

	var add_building := func(kit_id: String, node_name: String, wx: float, wy: float, wz: float,
			yaw_deg: float, plinth_w: float, plinth_d: float, sink_y: float = 0.0) -> void:
		var kit_xf: Transform3D = to_local.call(wx, wy - sink_y, wz, yaw_deg)
		var info: Dictionary = DoggerlandKits.spawn_kit(host, kit_id, kit_xf, node_name)
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.collision_layer = CollisionLayers.WALL
		body.collision_mask = 0
		body.add_to_group(&"wall")
		body.transform = kit_xf * Transform3D(Basis.IDENTITY, info["wall_offset"])
		var col := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = info["wall_size"]
		col.shape = bx
		body.add_child(col)
		host.add_child(body)
		wall_out.append(body)

		var prev := mb.frame
		mb.frame = to_local.call(wx, wy, wz, yaw_deg)
		mb.box(Vector3(plinth_w, PLINTH_DEPTH, plinth_d), Vector3(0.0, -PLINTH_DEPTH * 0.5, 0.0), P.CONCRETE_DARK)
		mb.frame = prev

		for local_pad: Transform3D in info["pads"]:
			pad_worlds_out.append(host.global_transform * local_pad)
			stats["pads"] += 1
		stats["buildings"] += 1

	var add_deck := func(node_name: String, wx: float, wy: float, wz: float,
			sx: float, sy: float, sz: float) -> void:
		var xf: Transform3D = to_local.call(wx, wy - sy * 0.5, wz, 0.0)
		var prev := mb.frame
		mb.frame = xf
		mb.box(Vector3(sx, sy, sz), Vector3.ZERO, P.CONCRETE_WORN)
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

	var add_ramp := func(node_name: String, a_w: Vector3, b_w: Vector3, width: float) -> void:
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
		mb.box(Vector3(width, thick, run), Vector3.ZERO, P.CONCRETE_WORN)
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

	var add_prop := func(prop_id: String, node_name: String, wx: float, wy: float, wz: float,
			yaw_deg: float) -> void:
		DoggerlandKits.spawn_prop(host, prop_id, to_local.call(wx, wy, wz, yaw_deg), node_name)
		stats["props"] += 1

	# ── 1. Buildings (5 distinct functional kits across 3 terrain steps) ─────
	add_building.call("hydroponic_stack", "W_HydroponicStack_01", SITE_XZ.x, BASE_Y, SITE_XZ.y, 0.0, 10.8, 15.0)
	add_building.call("market_arcade", "W_Agro_Market", -339.0, BASE_Y, -82.0, 180.0, 9.6, 13.6)
	add_building.call("utility_pump_house", "W_Agro_PumpHouse", -360.0, NORTH_Y, -100.0, 0.0, 9.8, 13.2)
	add_building.call("freight_taxi_transfer", "W_Agro_Transfer", -340.0, NORTH_Y, -105.0, 180.0, 10.0, 13.2)
	add_building.call("tenement_hive", "W_Agro_Tenement", -358.0, SOUTH_Y, -59.0, 0.0, 9.6, 13.2, 2.8)

	# ── 2. Flush Pedestrian Courts & <=17 deg Ramps (zero wheeled kerbs) ─────
	add_deck.call("W_Hydro_ApronDeck", -349.3, BASE_Y, -81.5, 12.6, 0.50, 18.0)
	add_deck.call("W_Agro_NorthDeck", -349.8, NORTH_Y, -104.0, 13.0, 0.50, 16.0)
	add_deck.call("W_Agro_SouthDeck", -349.0, SOUTH_Y, -59.5, 10.6, 0.50, 14.0)

	# North ramp: BASE_Y (111.4, Z=-90.5) -> NORTH_Y (108.4, Z=-99.5) (~18.4 deg)
	add_ramp.call("W_Agro_NorthRamp", Vector3(-349.5, BASE_Y, -90.5), Vector3(-349.5, NORTH_Y, -99.5), 3.6)
	# South ramp: BASE_Y (111.4, Z=-72.5) -> SOUTH_Y (113.8, Z=-65.5) (~18.9 deg)
	add_ramp.call("W_Agro_SouthRamp", Vector3(-349.5, BASE_Y, -72.5), Vector3(-349.5, SOUTH_Y, -65.5), 3.4)

	# ── 3. Blender LOD0/1/2 Props & Hydrology Tie-Ins ────────────────────────
	# Twin overhead brine pipe bridges locked straight into Kit 06 & Pump House walls!
	add_prop.call("pipe_bridge", "W_Agro_PipeBridge_1", -358.2, NORTH_Y + 4.8, -90.0, 90.0)
	add_prop.call("pipe_bridge", "W_Agro_PipeBridge_2", -361.4, NORTH_Y + 4.8, -90.0, 90.0)

	# Central produce court flush drain sluice + social benches + warm bollards
	for i in 4:
		add_prop.call("drain_channel", "W_Hydro_Drain_%d" % i, -352.6, BASE_Y, -87.0 + float(i) * 4.0, 0.0)
	add_prop.call("plaza_bench", "W_Hydro_Bench_1", -346.6, BASE_Y, -84.0, 90.0)
	add_prop.call("plaza_bench", "W_Hydro_Bench_2", -346.6, BASE_Y, -77.5, 90.0)
	for bz: float in [-87.5, -80.5, -74.0]:
		add_prop.call("lantern_bollard", "W_Hydro_Bollard_%d" % int(-bz), -344.6, BASE_Y, bz, 0.0)

	# North utility court drain sluices running straight toward Pump House + bollards
	for i in 3:
		add_prop.call("drain_channel", "W_Agro_NDrain_%d" % i, -352.8, NORTH_Y, -108.0 + float(i) * 4.0, 0.0)
	add_prop.call("lantern_bollard", "W_Agro_NBollard_1", -346.2, NORTH_Y, -102.0, 0.0)
	add_prop.call("lantern_bollard", "W_Agro_NBollard_2", -346.2, NORTH_Y, -109.0, 0.0)

	# South tenement court bench + bollard
	add_prop.call("plaza_bench", "W_Agro_SBench", -347.2, SOUTH_Y, -59.5, 90.0)
	add_prop.call("lantern_bollard", "W_Agro_SBollard", -346.8, SOUTH_Y, -55.0, 0.0)

	# ── 4. Capped Shadowless Local Sodium Lights (4 public nodes) ────────────
	for lspec: Array in [
		[Vector3(-353.0, BASE_Y + 3.2, -77.5), "ffaa4e", 3.4, 13.0],   # Kit 06 ration window
		[Vector3(-344.2, BASE_Y + 3.2, -82.0), "ffab4a", 3.2, 13.0],   # Market arcade stalls
		[Vector3(-353.0, NORTH_Y + 3.2, -100.0), "ffa454", 3.0, 12.5], # Pump House manifold
		[Vector3(-345.0, NORTH_Y + 3.4, -105.0), "ffb45e", 2.8, 12.5], # Transfer dock bay
	]:
		var omni := OmniLight3D.new()
		omni.transform = to_local.call(lspec[0].x, lspec[0].y, lspec[0].z, 0.0)
		omni.light_color = Color(lspec[1])
		omni.light_energy = lspec[2]
		omni.omni_range = lspec[3]
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		host.add_child(omni)

	return stats

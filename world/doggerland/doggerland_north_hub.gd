# =============================================================================
# doggerland_north_hub.gd — DoggerlandNorthHub
#
# Architectural courtyard ensemble uniting Kits 07, 08, and 09 on the flat
# north caldera shelf (X=-18..+52, Z=-336..-290), clear of cty_012, cty_013,
# cty_028, and cty_029:
#
#   Quiet Civic & Sleep Sanctuary (y = 111.6 m):
#     - Kit 09 Capsule Hotel  (-8, -322, +X) — tallest 16.4 m / 19.2 m anchor
#       blocking north wind; staggered Metabolist pods face into the court.
#     - Kit 08 Med Clinic     (+19, -322, -X) — pale concrete + crimson cross +
#       sheltered porte-cochere facing Capsule Hotel across 17.3 m sanctuary court.
#       Rooftop Med-Evac 5x7 m H-pad kept open & clear overhead.
#
#   Acoustic-Separated Heavy Works Apron (y = 110.0 m, stepped -1.6 m lower):
#     - Kit 07 Heavy Repair   (+44, -310, yaw=+90 facing -Z NORTH) — giant bay
#       and yellow portal gantry turn AWAY from the quiet clinic courtyard!
#
# Zero wheeled roads/kerbs; shared Blender GLB kits & LOD0/1/2 props only.
# =============================================================================
class_name DoggerlandNorthHub
extends RefCounted

const P := preload("res://world/doggerland/kits/doggerland_kit_parts.gd")
const CARE_Y: float = 111.6
const WORKS_Y: float = 110.0
const PLINTH_DEPTH: float = 18.0


static func build(host: Node3D, mb: MassBuilder, wall_out: Array[StaticBody3D],
		floor_out: Array[StaticBody3D], pad_worlds_out: Array[Transform3D]) -> Dictionary:
	var inv := host.global_transform.affine_inverse()
	var stats := {"buildings": 0, "props": 0, "pads": 0}

	var to_local := func(wx: float, wy: float, wz: float, yaw_deg: float = 0.0) -> Transform3D:
		return inv * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(wx, wy, wz))

	var add_building := func(kit_id: String, node_name: String, wx: float, wy: float, wz: float,
			yaw_deg: float, plinth_w: float, plinth_d: float) -> void:
		var kit_xf: Transform3D = to_local.call(wx, wy, wz, yaw_deg)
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
		mb.frame = kit_xf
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
		mb.box(Vector3(sx - 0.2, 10.0, sz - 0.2), Vector3(0.0, -5.0 - sy * 0.5, 0.0), P.CONCRETE_DARK)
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

	# ── 1. Buildings (height hierarchy: 16.4 m Hotel -> 9.2 m Clinic -> 8.4 m Works) ─
	add_building.call("capsule_hotel", "N_CapsuleHotel", -8.0, CARE_Y, -322.0, 0.0, 10.2, 14.4)
	add_building.call("med_clinic", "N_MedClinic", 19.0, CARE_Y, -322.0, 180.0, 11.2, 14.6)
	# Turned +90 deg so the giant bay & portal crane open NORTH (-Z), away from the quiet clinic!
	add_building.call("heavy_repair_bay", "N_HeavyRepairBay", 44.0, WORKS_Y, -310.0, 90.0, 13.6, 17.2)

	# ── 2. Stepped Pedestrian Decks & Acoustic Buffer Ramp ───────────────────
	add_deck.call("N_Care_Court", 5.5, CARE_Y, -321.5, 19.0, 0.55, 22.0)
	add_deck.call("N_Works_Apron", 43.0, WORKS_Y, -323.5, 22.0, 0.55, 15.0)
	# Runs clear behind the Clinic north wall (-328.9) down east to the Works Apron!
	add_ramp.call("N_Care_to_Works_Ramp", Vector3(15.0, CARE_Y, -331.2), Vector3(32.5, WORKS_Y, -327.0), 3.6)

	# ── 3. Blender LOD0/1/2 Street Props (no wheeled kerbs!) ─────────────────
	# Central civic sanctuary drainage sluice running downhill toward north slope
	for i in 5:
		add_prop.call("drain_channel", "N_Care_Drain_%d" % i, 5.2, CARE_Y, -314.0 - float(i) * 4.0, 0.0)
	# Flanking calm seating benches facing each other across the open drainage sluice
	add_prop.call("plaza_bench", "N_Care_Bench_W", 0.6, CARE_Y, -320.0, 90.0)
	add_prop.call("plaza_bench", "N_Care_Bench_E", 9.6, CARE_Y, -320.0, 90.0)
	# Soft sodium bollards defining pedestrian sanctuary
	for bxz: Vector2 in [
		Vector2(-1.6, -312.5), Vector2(11.6, -312.5),
		Vector2(0.8, -329.5), Vector2(9.2, -329.5),
	]:
		add_prop.call("lantern_bollard", "N_Care_Bollard_%d_%d" % [int(bxz.x + 20.0), int(-bxz.y)],
				bxz.x, CARE_Y, bxz.y, 0.0)

	# Industrial apron drain sluice + perimeter bollards in front of Heavy Repair Bay
	for i in 4:
		add_prop.call("drain_channel", "N_Works_Drain_%d" % i, 37.5 + float(i) * 4.0, WORKS_Y, -323.0, 90.0)
	add_prop.call("lantern_bollard", "N_Works_Bollard_1", 34.5, WORKS_Y, -319.0, 0.0)
	add_prop.call("lantern_bollard", "N_Works_Bollard_2", 52.0, WORKS_Y, -319.0, 0.0)

	# ── 4. Capped Shadowless Lighting (warm Hotel vs cool-teal Clinic vs amber Works) ─
	for lspec: Array in [
		[Vector3(-1.5, CARE_Y + 3.2, -321.5), "ffaa4e", 3.4, 13.5],   # Capsule Hotel lobby
		[Vector3(10.8, CARE_Y + 3.4, -322.0), "94bcc0", 3.2, 13.5],   # Med Clinic cool-teal triage canopy
		[Vector3(44.0, WORKS_Y + 5.6, -320.5), "ffb45e", 4.0, 15.0],  # Heavy Repair Bay work light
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

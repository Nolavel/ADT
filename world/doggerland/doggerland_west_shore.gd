# =============================================================================
# doggerland_west_shore.gd — DoggerlandWestShore
#
# Places Kit 06 (Hydroponic & Condensate Stack, 15.2 m / 19.5 m stack) on the
# dry opposite caldera shelf at (-360, -80) (y=110.5 m, flat 3.6 deg slope,
# >45 m clear of cty_025 at (-403.7, -136.7)).
# Uses shared Blender LOD0/1/2 props (drain_channel, lantern_bollard, plaza_bench)
# and zero wheeled-road furniture.
# =============================================================================
class_name DoggerlandWestShore
extends RefCounted

const P := preload("res://world/doggerland/kits/doggerland_kit_parts.gd")
const SITE_XZ: Vector2 = Vector2(-360.0, -80.0)
const BASE_Y: float = 111.4 # slightly proud of 110.5 m flat shelf so drains stay clear
const PLINTH_DEPTH: float = 16.0


static func build(host: Node3D, mb: MassBuilder, wall_out: Array[StaticBody3D],
		floor_out: Array[StaticBody3D]) -> void:
	var inv := host.global_transform.affine_inverse()
	var to_local := func(wx: float, wy: float, wz: float, yaw_deg: float = 0.0) -> Transform3D:
		return inv * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(wx, wy, wz))

	# Kit 06 street facade (+X) faces east across the caldera bowl toward the NE district!
	var kit_xf: Transform3D = to_local.call(SITE_XZ.x, BASE_Y, SITE_XZ.y, 0.0)
	var info: Dictionary = DoggerlandKits.spawn_kit(host, "hydroponic_stack", kit_xf, "W_HydroponicStack_01")

	var w_sz: Vector3 = info["wall_size"]
	var w_off: Vector3 = info["wall_offset"]
	var wall := StaticBody3D.new()
	wall.name = "W_HydroponicStack_01_Col"
	wall.collision_layer = CollisionLayers.WALL
	wall.collision_mask = 0
	wall.add_to_group(&"wall")
	wall.transform = kit_xf * Transform3D(Basis.IDENTITY, w_off)
	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = w_sz
	wcol.shape = wbox
	wall.add_child(wcol)
	host.add_child(wall)
	wall_out.append(wall)

	# Deep poured basalt-gripping retaining plinth under the thermal bunker
	var prev := mb.frame
	mb.frame = kit_xf
	mb.box(Vector3(10.8, PLINTH_DEPTH, 15.0), Vector3(0.0, -PLINTH_DEPTH * 0.5, 0.0), P.CONCRETE_DARK)
	mb.frame = prev

	# Pedestrian arrival apron deck along +X facade (zero kerbs / zero wheeled roads!)
	var deck_xf: Transform3D = to_local.call(SITE_XZ.x + 8.4, BASE_Y - 0.25, SITE_XZ.y, 0.0)
	prev = mb.frame
	mb.frame = deck_xf
	mb.box(Vector3(8.2, 0.50, 17.6), Vector3.ZERO, P.CONCRETE_WORN)
	mb.box(Vector3(8.0, 8.0, 17.4), Vector3(0.0, -4.25, 0.0), P.CONCRETE_DARK)
	mb.frame = prev

	var deck := StaticBody3D.new()
	deck.name = "W_Hydro_ApronDeck"
	deck.collision_layer = CollisionLayers.FLOOR
	deck.collision_mask = 0
	deck.add_to_group(&"floor")
	deck.transform = deck_xf
	var dcol := CollisionShape3D.new()
	var dbox := BoxShape3D.new()
	dbox.size = Vector3(8.2, 0.50, 17.6)
	dcol.shape = dbox
	deck.add_child(dcol)
	host.add_child(deck)
	floor_out.append(deck)

	# Shared Blender LOD0/1/2 props: flush drainage sluice, bench, sodium bollards
	for i in 3:
		DoggerlandKits.spawn_prop(host, "drain_channel",
				to_local.call(SITE_XZ.x + 6.9, BASE_Y, SITE_XZ.y - 4.0 + float(i) * 4.0, 0.0),
				"W_Hydro_Drain_%d" % i)
	DoggerlandKits.spawn_prop(host, "plaza_bench",
			to_local.call(SITE_XZ.x + 10.6, BASE_Y, SITE_XZ.y + 3.2, 90.0), "W_Hydro_Bench")
	for bz: float in [-6.8, -1.2, 5.8]:
		DoggerlandKits.spawn_prop(host, "lantern_bollard",
				to_local.call(SITE_XZ.x + 11.4, BASE_Y, SITE_XZ.y + bz, 0.0),
				"W_Hydro_Bollard_%d" % int(bz + 10.0))

	# Two restrained shadowless warm sodium lights for airlock & ration pickup window
	for lspec: Array in [
		[Vector3(SITE_XZ.x + 6.8, BASE_Y + 3.4, SITE_XZ.y - 2.1), "ffab4a", 3.4, 13.0],
		[Vector3(SITE_XZ.x + 6.8, BASE_Y + 3.0, SITE_XZ.y + 3.05), "ffaa4e", 3.2, 12.0],
	]:
		var omni := OmniLight3D.new()
		omni.transform = to_local.call(lspec[0].x, lspec[0].y, lspec[0].z, 0.0)
		omni.light_color = Color(lspec[1])
		omni.light_energy = lspec[2]
		omni.omni_range = lspec[3]
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		host.add_child(omni)

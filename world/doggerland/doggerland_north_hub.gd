# =============================================================================
# doggerland_north_hub.gd — DoggerlandNorthHub
#
# Architectural courtyard ensemble uniting Kits 07, 08, and 09 on the flat
# north caldera shelf just SOUTH of CALDERA PATH (Z=-320..-317), clear of
# cty_012, cty_013, cty_028, and cty_029:
#
#   Quiet Civic & Sleep Sanctuary (y = 112.6 m):
#     - Kit 09 Capsule Hotel  (-13, -296, +X) — tallest 16.4 m / 19.2 m anchor
#       blocking north wind; staggered Metabolist pods face into the court.
#     - Kit 08 Med Clinic     (+12, -296, -X) — pale concrete + crimson cross +
#       sheltered porte-cochere facing Capsule Hotel across 15.3 m sanctuary court.
#       Rooftop Med-Evac 5x7 m H-pad kept open & clear overhead.
#
#   Acoustic-Separated Heavy Works Apron (y = 110.8 m, stepped -1.8 m lower):
#     - Kit 07 Heavy Repair   (+38, -293, yaw=+90 facing -Z NORTH) — giant bay
#       and yellow portal gantry open onto their own apron beside CALDERA PATH,
#       turned away from the quiet clinic courtyard and cty_013!
#
# Uses DoggerlandKits.put_up() + MultiMesh DoggerlandKits.lay_out() to match
# LowerDoggerland's architecture cleanly (zero wheeled roads/kerbs).
# =============================================================================
class_name DoggerlandNorthHub
extends RefCounted

const CARE_Y: float = 112.6
const WORKS_Y: float = 110.8
const PLINTH_DEPTH: float = 18.0
const CONCRETE_DARK: Color = Color("3b4247")
const CONCRETE_WORN: Color = Color("4f565b")
const RUST_DARK: Color = Color("522d20")
const RISER: float = 0.18


static func build(host: Node3D) -> void:
	var mb := MassBuilder.new()
	var props: Dictionary[StringName, Array] = {}

	# ── 1. Buildings (height hierarchy: 16.4 m Hotel -> 9.2 m Clinic -> 8.4 m Works) ─
	_add_building(host, mb, &"capsule_hotel", "N_CapsuleHotel", -13.0, CARE_Y, -296.0, 0.0, 10.2, 14.4)
	_add_building(host, mb, &"med_clinic", "N_MedClinic", 12.0, CARE_Y, -296.0, 180.0, 11.2, 14.6)
	# Turned +90 deg so the giant bay & portal crane open NORTH (-Z) onto their apron beside CALDERA PATH.
	_add_building(host, mb, &"heavy_repair_bay", "N_HeavyRepairBay", 38.0, WORKS_Y, -293.0, 90.0, 13.6, 17.2)

	_open_the_clinic(host)

	# ── 2. Stepped Pedestrian Decks & Gentle 9 deg Bypass Ramp ───────────────
	_add_deck(host, mb, "N_Care_Court", -0.5, CARE_Y, -298.0, 17.4, 0.55, 24.0)
	_add_deck(host, mb, "N_Care_East_Walk", 12.5, CARE_Y, -306.0, 10.0, 0.55, 4.6)
	_add_deck(host, mb, "N_Works_Apron", 38.0, WORKS_Y, -303.5, 20.0, 0.55, 10.0)
	# Runs clear behind Clinic north wall (-302.9) down east to the Works Apron (9.0 deg slope).
	_add_ramp(host, mb, "N_Care_to_Works_Ramp", Vector3(17.2, CARE_Y, -306.0), Vector3(28.5, WORKS_Y, -306.0), 3.4)
	# The decks stand 1.6 to 3 m over the ground: steps from CALDERA PATH and from the south, a slope for the workshop.
	_add_steps(host, mb, "N_Steps_From_Path", Vector3(-0.5, CARE_Y, -310.0), Vector3(-0.5, 109.7, -316.2), 3.6)
	_add_steps(host, mb, "N_Steps_South", Vector3(-0.5, CARE_Y, -286.0), Vector3(-0.5, 111.0, -282.2), 3.6)
	_add_ramp(host, mb, "N_Path_to_Works_Ramp", Vector3(38.0, WORKS_Y, -308.4), Vector3(38.0, 108.6, -316.8), 6.0)

	var meshes := mb.furnish(host)
	meshes.name = "NorthHubDecks"
	meshes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# ── 3. MultiMesh Blender LOD Props (1 draw call per kind!) ───────────────
	for i in 5:
		_push_prop(props, &"drain_channel", -0.6, CARE_Y, -290.0 - float(i) * 4.0, 0.0)
	_push_prop(props, &"plaza_bench", -4.8, CARE_Y, -295.0, 90.0)
	_push_prop(props, &"plaza_bench", 3.6, CARE_Y, -295.0, 90.0)
	for bxz: Vector2 in [
		Vector2(-7.0, -288.5), Vector2(5.4, -288.5),
		Vector2(-4.8, -307.5), Vector2(4.0, -307.5),
		Vector2(29.8, -299.8), Vector2(46.2, -299.8),
	]:
		var by: float = WORKS_Y if bxz.x > 25.0 else CARE_Y
		_push_prop(props, &"lantern_bollard", bxz.x, by, bxz.y, 0.0)
	for i in 4:
		_push_prop(props, &"drain_channel", 32.0 + float(i) * 4.0, WORKS_Y, -303.8, 90.0)
	for kind: StringName in props:
		DoggerlandKits.lay_out(kind, props[kind], host)

	# ── 4. Capped Shadowless Lighting (warm Hotel vs cool-teal Clinic vs amber Works) ─
	for lspec: Array in [
		[Vector3(-6.5, CARE_Y + 3.2, -295.5), "ffaa4e", 3.4, 13.5],   # Capsule Hotel lobby
		[Vector3(4.2, CARE_Y + 3.4, -296.0), "94bcc0", 3.2, 13.5],    # Med Clinic cool-teal triage canopy
		[Vector3(38.0, WORKS_Y + 5.6, -302.5), "ffb45e", 4.0, 15.0],  # Heavy Repair Bay work light
	]:
		var omni := OmniLight3D.new()
		omni.position = lspec[0]
		omni.light_color = Color(lspec[1])
		omni.light_energy = lspec[2]
		omni.omni_range = lspec[3]
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		host.add_child(omni)

	print("[LowerDoggerland] North Caldera Hub: 3 buildings (Kits 07-09), 3 decks, %d props" % [
		props[&"drain_channel"].size() + props[&"plaza_bench"].size() + props[&"lantern_bollard"].size()])


## Beside its door under the canopy. It has nobody in it: it prints skin and sets bones like the Manifold does, for
## whoever lets it read their eye.
static func _open_the_clinic(host: Node3D) -> void:
	var counter := ShopCounter.new()
	host.add_child(counter)
	counter.open(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(12.0 - 5.12, CARE_Y, -296.0 - 3.0)), Service.Kind.MEND)


static func _push_prop(props: Dictionary[StringName, Array], kind: StringName,
		wx: float, wy: float, wz: float, yaw_deg: float) -> void:
	if not props.has(kind):
		props[kind] = [] as Array[Transform3D]
	props[kind].append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(wx, wy, wz)))


static func _add_building(host: Node3D, mb: MassBuilder, kit_id: StringName, node_name: String,
		wx: float, wy: float, wz: float, yaw_deg: float, plinth_w: float, plinth_d: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(wx, wy, wz))
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	body.transform = xf
	host.add_child(body)
	DoggerlandKits.put_up(kit_id, body, body)

	mb.frame = xf
	mb.box(Vector3(plinth_w, PLINTH_DEPTH, plinth_d), Vector3(0.0, -PLINTH_DEPTH * 0.5, 0.0), CONCRETE_DARK)
	mb.frame = Transform3D.IDENTITY


static func _add_deck(host: Node3D, mb: MassBuilder, node_name: String,
		wx: float, wy: float, wz: float, sx: float, sy: float, sz: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(wx, wy - sy * 0.5, wz))
	mb.frame = xf
	mb.box(Vector3(sx, sy, sz), Vector3.ZERO, CONCRETE_WORN)
	mb.box(Vector3(sx - 0.2, 10.0, sz - 0.2), Vector3(0.0, -5.0 - sy * 0.5, 0.0), CONCRETE_DARK)
	mb.frame = Transform3D.IDENTITY
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group(&"floor")
	body.transform = xf
	host.add_child(body)
	DoggerlandKits.add_box(body, Transform3D.IDENTITY, Vector3(sx, sy, sz))


static func _add_ramp(host: Node3D, mb: MassBuilder, node_name: String,
		a: Vector3, b: Vector3, width: float) -> void:
	var delta := b - a
	var run := delta.length()
	var thick := 0.44
	var mid := (a + b) * 0.5
	var dir := delta.normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var up := right.cross(dir).normalized()
	var basis := Basis(right, up, -dir)
	var box_pos := mid - up * (thick * 0.5)
	mb.frame = Transform3D(basis, box_pos)
	mb.box(Vector3(width, thick, run), Vector3.ZERO, CONCRETE_WORN)
	for sgn: float in [-1.0, 1.0]:
		var rx: float = sgn * (width * 0.5 - 0.06)
		_baluster_rail(mb, Vector3(rx, thick * 0.5, -run * 0.48), Vector3(rx, thick * 0.5, run * 0.48), 0.94, 1.8)
	mb.frame = Transform3D.IDENTITY
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group(&"floor")
	body.transform = Transform3D(basis, box_pos)
	host.add_child(body)
	DoggerlandKits.add_box(body, Transform3D.IDENTITY, Vector3(width, thick, run))


## A flight from its head down to its foot. One walks on the slope along the noses.
static func _add_steps(host: Node3D, mb: MassBuilder, node_name: String,
		head: Vector3, foot: Vector3, width: float) -> void:
	var count := ceili((head.y - foot.y) / RISER)
	var down := foot - head
	var tread := Vector2(down.x, down.z).length() / count
	var ahead := Vector3(down.x, 0.0, down.z).normalized()
	var turn := Basis(ahead.cross(Vector3.UP), Vector3.UP, -ahead)
	for i in count:
		mb.frame = Transform3D(turn, head + down * (float(i) / count))
		mb.box(Vector3(width, 1.6, tread), Vector3(0.0, -0.8 - RISER * 0.5, -tread * 0.5), CONCRETE_WORN)
	var slope := Basis.looking_at(down.normalized(), Vector3.UP)
	var middle := (head + foot) * 0.5
	mb.frame = Transform3D(slope, middle)
	for side: float in [-1.0, 1.0]:
		var x := side * (width * 0.5 + 0.12)
		mb.box(Vector3(0.24, 1.5, down.length()), Vector3(x, -0.6, 0.0), CONCRETE_DARK)
		_baluster_rail(mb, Vector3(x, 0.1, down.length() * 0.48), Vector3(x, 0.1, -down.length() * 0.48))
	mb.frame = Transform3D.IDENTITY
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group(&"floor")
	body.transform = Transform3D(slope, middle - slope.y * 0.2)
	host.add_child(body)
	DoggerlandKits.add_box(body, Transform3D.IDENTITY, Vector3(width, 0.4, down.length()))


static func _baluster_rail(mb: MassBuilder, from_p: Vector3, to_p: Vector3,
		height: float = 0.94, post_step: float = 1.8) -> void:
	var delta := to_p - from_p
	var length := delta.length()
	if length < 0.25:
		return
	var basis := Basis.looking_at(delta.normalized(), Vector3.UP)
	var mid := (from_p + to_p) * 0.5
	mb.box(Vector3(0.075, 0.075, length), mid + Vector3.UP * height, RUST_DARK, basis)
	mb.box(Vector3(0.055, 0.05, length), mid + Vector3.UP * (height * 0.52), RUST_DARK, basis)
	var posts: int = maxi(2, int(ceil(length / post_step)) + 1)
	for i in posts:
		var p: Vector3 = from_p.lerp(to_p, float(i) / float(posts - 1))
		mb.box(Vector3(0.075, height, 0.075), p + Vector3.UP * (height * 0.5), RUST_DARK)

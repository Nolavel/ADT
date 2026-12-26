# =============================================================================
# doggerland_kits.gd — DoggerlandKits
#
# Five genuinely distinct functional architectural kits for Lower Doggerland
# (docs/doggerland_lower_district_plan.md, DoggerlandKitParts):
#   01 Tenement Hive           — vertical housing + jutting sleeping pods + balconies
#   02 Market Arcade           — open colonnade + rolled shutters + warm stall bays
#   03 Hover Repair Dock       — tall bay door + sawtooth skylights + rooftop crane & pad
#   04 Utility Pump House      — buttressed bunker + twin cisterns + flanged manifold
#   05 Freight & Taxi Transfer — steel-truss lift tower + dispatch kiosk + rooftop pad
#
# Every kit is built around local origin (X=0, Z=0) at base Y=0 with its active
# street facade facing +X (rotate via mb.frame by PI to face -X).
# Returns any rooftop hover-pad local Transform3D inside `out_pads`.
# =============================================================================
class_name DoggerlandKits
extends RefCounted

const P := preload("res://world/doggerland/kits/doggerland_kit_parts.gd")


## Kit 01: Tall 3-storey brutalist tenement with asymmetric rusty sleeping pods,
## balconies, AC condenser cages, recessed shuttered windows, water tank & roof hatch.
static func build_tenement_hive(mb: MassBuilder, frame: Transform3D, height: float,
		size_xz: Vector2 = Vector2(8.8, 12.6), lit_seed: int = 0) -> Dictionary:
	var prev := mb.frame
	mb.frame = frame
	var w := size_xz.x
	var d := size_xz.y
	var hw := w * 0.5

	mb.box(Vector3(w, height, d), Vector3(0.0, height * 0.5, 0.0), P.CONCRETE_DARK)
	P.slab_band(mb, 3.3, size_xz)
	if height > 6.5:
		P.slab_band(mb, 6.6, size_xz)
	P.parapet_ring(mb, height, size_xz, 0.52, 0.28)

	# Ground-level recessed teal doorway + utility meters + downspout grate
	P.recessed_door(mb, Vector3(hw, 0.0, -d * 0.30), 1.32, 2.32, P.TEAL_TRIM)
	P.flanged_pipe(mb, Vector3(hw + 0.14, 0.0, d * 0.44), height + 0.3, 0.12, false, P.STEEL)
	P.drain_grate(mb, Vector3(hw + 0.50, 0.0, d * 0.44))

	# Recessed windows & AC condenser units across floors
	for row_i in 3:
		var wy: float = 1.65 + float(row_i) * 3.15
		if wy + 1.0 > height:
			break
		for c_i in 3:
			var wz: float = -d * 0.30 + float(c_i) * (d * 0.30)
			if row_i == 0 and c_i == 0:
				continue
			var is_lit: bool = ((row_i * 7 + c_i * 3 + lit_seed) % 5) == 0
			P.recessed_window(mb, Vector3(hw, wy, wz), 1.18, 1.32, is_lit, c_i == 2, row_i == 1 and c_i == 0)
			if c_i == 1 and row_i >= 1:
				P.ac_unit(mb, Vector3(hw + 0.24, wy - 0.55, wz + 0.92))

	# Asymmetrically jutting rusty sleeping pods supported by diagonal I-beam brackets
	if height >= 6.4:
		var pod_sz := Vector3(1.55, 2.55, 3.6)
		var pod_y := 4.85
		var pod_z := d * 0.24
		mb.box(pod_sz, Vector3(hw + pod_sz.x * 0.45, pod_y, pod_z), P.RUST)
		mb.box(Vector3(pod_sz.x + 0.35, 0.14, pod_sz.z + 0.30), Vector3(hw + pod_sz.x * 0.52, pod_y + pod_sz.y * 0.5 + 0.06, pod_z), P.RUST_DARK)
		P.recessed_window(mb, Vector3(hw + pod_sz.x * 0.95, pod_y + 0.12, pod_z), 1.1, 0.92, (lit_seed % 2) == 0, false, false)
		for bz: float in [-1.25, 1.25]:
			P.cantilever_bracket(mb, Vector3(hw, pod_y - pod_sz.y * 0.5 - 0.04, pod_z + bz), 1.38, 1.15)
		P.balcony(mb, Vector3(hw, 3.38, -d * 0.26), 1.12, 3.2)

	if height >= 9.0:
		P.balcony(mb, Vector3(hw, 6.68, -d * 0.06), 1.05, 3.0)
		mb.box(Vector3(1.35, 2.35, 2.8), Vector3(hw + 0.56, 8.0, -d * 0.32), P.RUST_DARK)
		P.cantilever_bracket(mb, Vector3(hw, 6.80, -d * 0.32), 1.18, 0.95)

	# Roof hatch doghouse + small water tank + antenna mast
	P.roof_hatch(mb, Vector3(-1.4, height, -2.6), Vector3(2.4, 2.2, 2.8))
	P.cistern_on_legs(mb, Vector3(-0.8, height, 3.2), 1.05, 2.2, 1.2)
	mb.box(Vector3(0.10, 4.4, 0.10), Vector3(-2.4, height + 2.2, -3.2), P.STEEL)

	mb.frame = prev
	return {"wall_size": Vector3(w, height, d), "wall_offset": Vector3(0.0, height * 0.5, 0.0), "pads": []}


## Kit 02: Wide low open ground-floor market arcade with rolled corrugated shutters,
## deep ochre/tin awnings, warm glowing food stall bay, hanging sign & mezzanine loft.
static func build_market_arcade(mb: MassBuilder, frame: Transform3D,
		size_xz: Vector2 = Vector2(8.8, 13.0)) -> Dictionary:
	var prev := mb.frame
	mb.frame = frame
	var w := size_xz.x
	var d := size_xz.y
	var hw := w * 0.5
	var h := 6.4

	# Recessed ground market body behind concrete colonnade piers + mezzanine floor
	mb.box(Vector3(w - 2.0, 3.2, d), Vector3(-1.0, 1.6, 0.0), P.CONCRETE_WORN)
	mb.box(Vector3(w, 3.2, d), Vector3(0.0, 4.8, 0.0), P.CONCRETE)
	P.slab_band(mb, 3.22, size_xz)
	P.parapet_ring(mb, h, size_xz, 0.45, 0.26)

	# Colonnade pillars along +X front face creating a 2.0 m sheltered arcade
	for p_i in 4:
		var pz: float = -d * 0.44 + float(p_i) * (d * 0.293)
		mb.box(Vector3(0.46, 3.2, 0.46), Vector3(hw - 0.23, 1.6, pz), P.CONCRETE_DARK)

	# Three market bays: left closed shutter, center warm glowing stall, right half-open shutter
	P.rolled_shutter(mb, Vector3(hw - 1.98, 0.0, -d * 0.29), 3.1, 2.75, 0.05, P.STEEL_LIGHT)
	P.rolled_shutter(mb, Vector3(hw - 1.98, 0.0, 0.0), 3.3, 2.75, 0.92, P.TARP_TIN)
	P.rolled_shutter(mb, Vector3(hw - 1.98, 0.0, d * 0.29), 3.1, 2.75, 0.35, P.TEAL_TRIM)

	# Center food stall counter, stools & sodium strip under awning
	mb.box(Vector3(0.95, 1.02, 3.2), Vector3(hw - 1.15, 0.51, 0.0), P.CONCRETE_DARK)
	mb.box(Vector3(1.12, 0.10, 3.4), Vector3(hw - 1.12, 1.06, 0.0), P.RUST)
	for s_i in 3:
		mb.box(Vector3(0.38, 0.56, 0.38), Vector3(hw - 0.40, 0.28, -1.0 + float(s_i) * 1.0), P.RUST_DARK)
	mb.lamp(Vector3(0.18, 0.12, 2.9), Vector3(hw - 0.88, 2.68, 0.0), P.SODIUM, 4.0)

	# Deep tilted corrugated ochre/tin awnings spanning all three bays
	for b_i in 3:
		var bz: float = -d * 0.29 + float(b_i) * (d * 0.29)
		var aw_col := P.TARP_OCHRE if b_i == 1 else P.TARP_TIN
		var save := mb.frame
		mb.frame = save * Transform3D(Basis(Vector3.BACK, -0.26), Vector3(hw + 0.62, 2.84, bz))
		mb.box(Vector3(1.65, 0.09, 3.55), Vector3.ZERO, aw_col)
		mb.frame = save

	# Mezzanine storage windows, hanging vertical sign & sidewalk crates
	for m_i in 3:
		var mz: float = -d * 0.29 + float(m_i) * (d * 0.29)
		P.recessed_window(mb, Vector3(hw, 4.8, mz), 2.4, 1.25, m_i == 1, false, false)
	P.hanging_sign(mb, Vector3(hw, 4.2, -d * 0.44), P.RUST)
	P.crate_stack(mb, Vector3(hw - 0.85, 0.0, d * 0.35), 3)
	P.crate_stack(mb, Vector3(-1.4, h, 2.6), 2)
	P.roof_hatch(mb, Vector3(-1.2, h, -3.5), Vector3(2.2, 2.0, 2.5))

	mb.frame = prev
	return {"wall_size": Vector3(w - 0.5, h, d), "wall_offset": Vector3(-0.25, h * 0.5, 0.0), "pads": []}


## Kit 03: Wide double-height hover repair dock with rolled-up ribbed bay door,
## sawtooth skylights, rooftop gantry crane overhanging a 5x7 m hover-car pad!
static func build_hover_repair_dock(mb: MassBuilder, frame: Transform3D,
		size_xz: Vector2 = Vector2(9.6, 13.0)) -> Dictionary:
	var prev := mb.frame
	mb.frame = frame
	var w := size_xz.x
	var d := size_xz.y
	var hw := w * 0.5
	var h := 5.8

	mb.box(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), P.CONCRETE)
	P.slab_band(mb, 3.0, size_xz)
	# Heavy structural frame around flat roof deck (keeps pad interior clean!)
	P.parapet_ring(mb, h, size_xz, 0.38, 0.24)

	# Large rolled-up garage bay door + recessed interior shadow + sodium work lamp
	mb.box(Vector3(0.18, 4.1, 5.4), Vector3(hw - 0.02, 2.05, -0.4), P.WIN_DARK)
	P.rolled_shutter(mb, Vector3(hw + 0.06, 0.0, -0.4), 5.2, 4.0, 0.68, P.STEEL_LIGHT)
	mb.lamp(Vector3(0.18, 0.14, 4.6), Vector3(hw + 0.28, 4.48, -0.4), P.SODIUM, 3.8)
	mb.box(Vector3(0.20, 0.16, 5.8), Vector3(hw + 0.10, 4.62, -0.4), P.HAZARD_YEL) # hazard lintel

	# Fuel drums & side service door
	P.fuel_drum(mb, Vector3(hw + 0.52, 0.0, 3.2), P.RUST)
	P.fuel_drum(mb, Vector3(hw + 0.52, 0.0, 4.0), P.TEAL_TRIM)
	P.fuel_drum(mb, Vector3(hw + 0.52, 0.0, -3.8), P.RUST_DARK)
	P.recessed_door(mb, Vector3(hw, 0.0, 4.8), 1.15, 2.2, P.RUST_DARK)
	P.ac_unit(mb, Vector3(hw + 0.24, 3.8, 4.8))

	# Twin compact sawtooth skylights on rear-edge strip (clear of 5x7 m pad!)
	for s_i in 2:
		var sz_pos: float = -4.2 - float(s_i) * 0.0
		var save := mb.frame
		mb.frame = save * Transform3D(Basis(Vector3.RIGHT, 0.36), Vector3(-2.6 + float(s_i) * 2.4, h + 0.55, -5.2))
		mb.box(Vector3(2.1, 0.14, 1.9), Vector3.ZERO, P.RUST_DARK)
		mb.frame = save
		mb.lamp(Vector3(1.85, 0.55, 0.08), Vector3(-2.6 + float(s_i) * 2.4, h + 0.36, -4.35), P.WIN_WARM, 0.9)
		var _unused := sz_pos

	# Primary 5x7 m hover-car pad centered cleanly forward on the flat roof
	var pad_local := P.hover_pad(mb, Vector3(0.4, h + 0.02, 1.2), 0.0, true, false)
	# Bolted rooftop gantry crane overhanging the pad apron!
	P.gantry_crane(mb, Vector3(-3.3, h, 3.6), 1.0, 4.8, 4.4)
	P.fuel_drum(mb, Vector3(-3.2, h, -1.6), P.RUST)
	P.fuel_drum(mb, Vector3(-3.2, h, -2.35), P.HAZARD_YEL.darkened(0.2))

	var pad_world := frame * pad_local
	mb.frame = prev
	return {"wall_size": Vector3(w, h, d), "wall_offset": Vector3(0.0, h * 0.5, 0.0), "pads": [pad_world]}


## Kit 04: Windowless poured-concrete utility bunker with sloped buttresses,
## twin cylindrical rusted cisterns on braced steel legs, flanged manifold & catwalk.
static func build_utility_pump_house(mb: MassBuilder, frame: Transform3D,
		size_xz: Vector2 = Vector2(9.2, 12.6)) -> Dictionary:
	var prev := mb.frame
	mb.frame = frame
	var w := size_xz.x
	var d := size_xz.y
	var hw := w * 0.5
	var h := 6.2

	mb.box(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), P.CONCRETE_DARK)
	P.slab_band(mb, 3.6, size_xz)
	P.parapet_ring(mb, h, size_xz, 0.48, 0.32, P.CONCRETE)

	# Heavy sloped concrete buttresses gripping the street edge (+X outward)
	for b_i in 3:
		var bz: float = -d * 0.34 + float(b_i) * (d * 0.34)
		var save := mb.frame
		mb.frame = save * Transform3D(Basis.IDENTITY, Vector3(hw, 0.0, bz))
		mb.prism(PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(0.0, 4.4), Vector2(0.45, 4.4), Vector2(1.35, 0.0),
		]), -0.45, 0.45, P.CONCRETE)
		mb.frame = save

	# Thick flanged vertical manifold pipes + valve wheel + transformer cabinet + floor grate
	P.flanged_pipe(mb, Vector3(hw + 0.36, -0.4, -1.6), h + 0.6, 0.22, true, P.RUST)
	P.flanged_pipe(mb, Vector3(hw + 0.36, -0.4, -0.7), h + 0.6, 0.17, false, P.RUST_DARK)
	P.drain_grate(mb, Vector3(hw + 0.65, 0.0, -0.7))
	mb.box(Vector3(0.85, 1.55, 1.45), Vector3(hw + 0.45, 0.78, 2.2), P.STEEL)
	mb.lamp(Vector3(0.06, 0.10, 0.36), Vector3(hw + 0.89, 1.24, 2.2), P.AMBER_BEACON, 2.2)

	# Side service door (clear bay between front buttress and manifold pipes) + high cantilevered catwalk
	P.recessed_door(mb, Vector3(hw, 0.0, -2.95), 1.08, 2.15, P.STEEL_LIGHT)
	P.balcony(mb, Vector3(hw, 3.85, 2.0), 1.15, 3.4)

	# Twin iconic rusted cylindrical water/brine cisterns on braced steel legs
	P.cistern_on_legs(mb, Vector3(-1.4, h, -2.5), 1.38, 3.3, 2.0)
	P.cistern_on_legs(mb, Vector3(-1.4, h, 2.2), 1.22, 2.8, 1.8)
	# Louvered transformer exhaust stacks on roof
	mb.box(Vector3(2.1, 1.4, 3.2), Vector3(2.2, h + 0.7, 2.4), P.STEEL)
	for st in 2:
		mb.box(Vector3(0.55, 2.4, 0.55), Vector3(2.2, h + 2.4, 1.6 + float(st) * 1.4), P.STEEL_LIGHT)
	mb.lamp(Vector3(0.24, 0.24, 0.24), Vector3(2.2, h + 3.72, 1.6), P.AMBER_BEACON, 3.2)

	mb.frame = prev
	return {"wall_size": Vector3(w, h, d), "wall_offset": Vector3(0.0, h * 0.5, 0.0), "pads": []}


## Kit 05: External steel-truss cargo lift tower attached to a 2-storey dispatch
## kiosk, covered loading ledge, and rooftop 5x7 m hover-taxi transfer pad!
static func build_freight_taxi_transfer(mb: MassBuilder, frame: Transform3D,
		size_xz: Vector2 = Vector2(9.4, 12.6)) -> Dictionary:
	var prev := mb.frame
	mb.frame = frame
	var w := size_xz.x
	var d := size_xz.y
	var hw := w * 0.5
	var h := 5.6

	# Main 2-storey dispatch kiosk body + centered concrete slab band & parapet ring
	mb.box(Vector3(w, h, d - 3.0), Vector3(0.0, h * 0.5, 1.5), P.CONCRETE)
	var ksave := mb.frame
	mb.frame = ksave * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 1.5))
	P.slab_band(mb, 2.9, Vector2(w, d - 3.0))
	P.parapet_ring(mb, h, Vector2(w, d - 3.0), 0.36, 0.24)
	mb.frame = ksave
	# External tall steel-truss cargo lift tower on -Z flank
	P.truss_lift_tower(mb, Vector3(0.8, 0.0, -4.6), Vector2(3.1, 3.1), 11.4, 0.45)

	# Ground-level loading dock ledge + rolled freight shutter + crates
	mb.box(Vector3(2.1, 0.72, 5.2), Vector3(hw + 0.9, 0.36, 2.0), P.CONCRETE_DARK)
	P.rolled_shutter(mb, Vector3(hw + 0.04, 0.72, 2.0), 3.6, 2.4, 0.75, P.RUST)
	P.crate_stack(mb, Vector3(hw + 1.1, 0.72, 3.6), 2)
	var save := mb.frame
	mb.frame = save * Transform3D(Basis(Vector3.BACK, -0.22), Vector3(hw + 1.1, 3.55, 2.0))
	mb.box(Vector3(2.2, 0.10, 5.4), Vector3.ZERO, P.TARP_TIN)
	mb.frame = save
	P.recessed_window(mb, Vector3(hw, 4.35, 1.8), 3.2, 1.15, true, false, false)

	# Rooftop 5x7 m hover-taxi transfer pad + mast beacon
	var pad_local := P.hover_pad(mb, Vector3(-0.2, h + 0.02, 1.6), 0.0, true, false)
	mb.box(Vector3(0.16, 4.6, 0.16), Vector3(-3.8, h + 2.3, 5.4), P.STEEL)
	mb.lamp(Vector3(0.28, 0.28, 0.28), Vector3(-3.8, h + 4.72, 5.4), P.AMBER_BEACON, 3.8)

	var pad_world := frame * pad_local
	mb.frame = prev
	return {"wall_size": Vector3(w, h, d - 3.0), "wall_offset": Vector3(0.0, h * 0.5, 1.5), "pads": [pad_world]}

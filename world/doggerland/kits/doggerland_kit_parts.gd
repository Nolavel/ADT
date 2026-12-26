# =============================================================================
# doggerland_kit_parts.gd — DoggerlandKitParts
#
# Shared architectural detail helpers for the five distinct Lower Doggerland
# functional building kits (docs/doggerland_lower_district_plan.md).
# Everything batches straight into one MassBuilder mesh (painted_mass.gdshader
# + cabin_glass.tres) to match docs/3D_ART_BIBLE.md and keep draw calls minimal.
# =============================================================================
class_name DoggerlandKitParts
extends RefCounted

# Shared muted dirty-industrial palette (docs/3D_ART_BIBLE.md §7 & concept sheets)
const CONCRETE: Color = Color("5e666b")
const CONCRETE_DARK: Color = Color("3b4247")
const CONCRETE_WORN: Color = Color("4f565b")
const CONCRETE_PATCH: Color = Color("6b706d")
const RUST: Color = Color("864a32")
const RUST_DARK: Color = Color("522d20")
const STEEL: Color = Color("34424c")
const STEEL_LIGHT: Color = Color("566670")
const TARP_OCHRE: Color = Color("8c7442")
const TARP_TIN: Color = Color("63483b")
const TEAL_TRIM: Color = Color("336364")
const HAZARD_YEL: Color = Color("cca342")
const SODIUM: Color = Color("ffab4a")
const AMBER_BEACON: Color = Color("ff922b")
const WIN_WARM: Color = Color("f0b468")
const WIN_DARK: Color = Color("12191f")
const GLASS: Color = Color("0f161c")

const PAD_SIZE: Vector2 = Vector2(5.0, 7.0) # HoverCar ~2.6x5.1 m, ~3.8 m doors open


## Perimeter parapet coping walls around a flat roof WITHOUT covering the roof center.
static func parapet_ring(mb: MassBuilder, center_y: float, size_xz: Vector2, height: float = 0.48,
		thick: float = 0.28, color: Color = CONCRETE_DARK) -> void:
	var hx: float = size_xz.x * 0.5
	var hz: float = size_xz.y * 0.5
	for sx: float in [-1.0, 1.0]:
		mb.box(Vector3(thick, height, size_xz.y), Vector3(sx * (hx - thick * 0.5), center_y + height * 0.5, 0.0), color)
		mb.box(Vector3(thick + 0.08, 0.09, size_xz.y + 0.08), Vector3(sx * (hx - thick * 0.5), center_y + height + 0.04, 0.0), STEEL_LIGHT)
	for sz: float in [-1.0, 1.0]:
		mb.box(Vector3(size_xz.x, height, thick), Vector3(0.0, center_y + height * 0.5, sz * (hz - thick * 0.5)), color)
		mb.box(Vector3(size_xz.x + 0.08, 0.09, thick + 0.08), Vector3(0.0, center_y + height + 0.04, sz * (hz - thick * 0.5)), STEEL_LIGHT)


## Horizontal floor-slab expansion joint band wrapping a rectangular block.
static func slab_band(mb: MassBuilder, y: float, size_xz: Vector2, color: Color = CONCRETE_DARK) -> void:
	mb.box(Vector3(size_xz.x + 0.14, 0.18, size_xz.y + 0.14), Vector3(0.0, y, 0.0), color)


## Industrial guardrail with top rail, mid rail, and vertical baluster posts along local X.
static func baluster_rail(mb: MassBuilder, from_p: Vector3, to_p: Vector3, height: float = 1.05,
		post_step: float = 1.15, color: Color = RUST_DARK) -> void:
	var delta := to_p - from_p
	var length := delta.length()
	if length < 0.25:
		return
	var dir := delta.normalized()
	var mid := (from_p + to_p) * 0.5
	var basis := Basis.looking_at(dir, Vector3.UP)
	mb.box(Vector3(0.075, 0.075, length), mid + Vector3.UP * height, color, basis)
	mb.box(Vector3(0.055, 0.05, length), mid + Vector3.UP * (height * 0.52), color, basis)
	var posts: int = maxi(2, int(ceil(length / post_step)) + 1)
	for i in posts:
		var t: float = float(i) / float(posts - 1)
		var p: Vector3 = from_p.lerp(to_p, t)
		mb.box(Vector3(0.075, height, 0.075), p + Vector3.UP * (height * 0.5), color)


## Recessed window on a wall whose outward normal faces +X (local frame handles rotation).
static func recessed_window(mb: MassBuilder, pos: Vector3, w: float, h: float, lit: bool,
		has_shutter: bool = false, has_awning: bool = false) -> void:
	# Outer concrete surround creating real reveal depth (0.20 m proud)
	mb.box(Vector3(0.20, 0.12, w + 0.24), pos + Vector3(0.06, h * 0.5 + 0.06, 0.0), CONCRETE_DARK) # drip lintel
	mb.box(Vector3(0.24, 0.10, w + 0.22), pos + Vector3(0.08, -h * 0.5 - 0.05, 0.0), STEEL_LIGHT) # sill
	for sz: float in [-1.0, 1.0]:
		mb.box(Vector3(0.16, h, 0.10), pos + Vector3(0.04, 0.0, sz * (w * 0.5 + 0.05)), CONCRETE_DARK)
	# Recessed backing plane + steel mullion cross
	if lit:
		mb.lamp(Vector3(0.04, h - 0.08, w - 0.08), pos + Vector3(0.01, 0.0, 0.0), WIN_WARM, 1.45)
	else:
		mb.box(Vector3(0.04, h - 0.08, w - 0.08), pos + Vector3(0.01, 0.0, 0.0), WIN_DARK)
	mb.box(Vector3(0.07, h - 0.04, 0.055), pos + Vector3(0.04, 0.0, 0.0), STEEL)
	mb.box(Vector3(0.07, 0.055, w - 0.04), pos + Vector3(0.04, 0.06, 0.0), STEEL)
	if has_shutter:
		mb.box(Vector3(0.14, 0.24, w + 0.12), pos + Vector3(0.10, h * 0.5 - 0.04, 0.0), STEEL)
		for slat in 3:
			mb.box(Vector3(0.05, 0.07, w - 0.06), pos + Vector3(0.08, h * 0.30 - slat * 0.10, 0.0), STEEL_LIGHT)
	if has_awning:
		var prev := mb.frame
		mb.frame = prev * Transform3D(Basis(Vector3.BACK, -0.35), pos + Vector3(0.42, h * 0.5 - 0.02, 0.0))
		mb.box(Vector3(0.82, 0.06, w + 0.42), Vector3.ZERO, TARP_TIN)
		mb.frame = prev


## Recessed doorway facing +X with projecting drip canopy and warm sodium sconce.
static func recessed_door(mb: MassBuilder, base_pos: Vector3, w: float = 1.32, h: float = 2.30,
		door_col: Color = TEAL_TRIM) -> void:
	var c := base_pos + Vector3(0.0, h * 0.5, 0.0)
	mb.box(Vector3(0.24, h, 0.14), c + Vector3(0.06, 0.0, -(w * 0.5 + 0.07)), CONCRETE_DARK)
	mb.box(Vector3(0.24, h, 0.14), c + Vector3(0.06, 0.0, w * 0.5 + 0.07), CONCRETE_DARK)
	mb.box(Vector3(0.48, 0.16, w + 0.48), c + Vector3(0.18, h * 0.5 + 0.08, 0.0), STEEL)
	mb.box(Vector3(0.08, h - 0.04, w), c + Vector3(-0.02, 0.0, 0.0), door_col)
	mb.box(Vector3(0.10, 0.08, w * 0.85), base_pos + Vector3(0.06, 0.04, 0.0), STEEL_LIGHT) # worn threshold
	mb.box(Vector3(0.05, 0.24, 0.05), c + Vector3(0.04, -0.10, w * 0.34), STEEL_LIGHT) # handle
	mb.lamp(Vector3(0.14, 0.09, 0.68), c + Vector3(0.26, h * 0.5 + 0.20, 0.0), SODIUM, 2.8)


## Corrugated roll-up steel garage/market shutter facing +X (partially open if open_frac > 0).
static func rolled_shutter(mb: MassBuilder, base_pos: Vector3, w: float, h: float,
		open_frac: float = 0.0, col: Color = STEEL_LIGHT) -> void:
	# Overhead coil drum box + side track rails
	mb.box(Vector3(0.36, 0.36, w + 0.24), base_pos + Vector3(0.14, h + 0.16, 0.0), STEEL)
	for sz: float in [-1.0, 1.0]:
		mb.box(Vector3(0.18, h, 0.12), base_pos + Vector3(0.06, h * 0.5, sz * (w * 0.5 + 0.06)), STEEL)
	var drop_h: float = h * clampf(1.0 - open_frac, 0.12, 1.0)
	var top_y: float = base_pos.y + h
	var slats: int = maxi(2, int(drop_h / 0.24))
	for i in slats:
		var sy: float = top_y - (float(i) + 0.5) * (drop_h / float(slats))
		var shade := col.darkened(0.12) if i % 2 == 0 else col
		mb.box(Vector3(0.08, (drop_h / float(slats)) * 0.88, w - 0.04), Vector3(base_pos.x, sy, base_pos.z), shade)


## Diagonal I-beam cantilever bracket with wall gusset supporting an overhanging pod (+X).
static func cantilever_bracket(mb: MassBuilder, wall_pos: Vector3, reach: float, drop: float) -> void:
	mb.box(Vector3(0.12, drop + 0.35, 0.26), wall_pos + Vector3(0.05, -drop * 0.5, 0.0), STEEL)
	mb.box(Vector3(reach, 0.16, 0.18), wall_pos + Vector3(reach * 0.5, 0.0, 0.0), RUST_DARK)
	var a := wall_pos + Vector3(0.08, -drop, 0.0)
	var b := wall_pos + Vector3(reach * 0.90, -0.06, 0.0)
	mb.box(Vector3(0.16, 0.18, a.distance_to(b)), (a + b) * 0.5, RUST_DARK, Basis.looking_at(b - a, Vector3.UP))


## Vertical thick flanged utility pipe with bolted collars and optional valve wheel.
static func flanged_pipe(mb: MassBuilder, base_pos: Vector3, height: float, radius: float = 0.16,
		has_valve: bool = false, col: Color = RUST) -> void:
	var seg_h := height
	mb.box(Vector3(radius * 2.0, seg_h, radius * 2.0), base_pos + Vector3(0.0, seg_h * 0.5, 0.0), col)
	var collars: int = maxi(2, int(seg_h / 1.8) + 1)
	for i in collars:
		var cy: float = base_pos.y + float(i) * (seg_h / float(collars - 1))
		mb.box(Vector3(radius * 2.7, 0.12, radius * 2.7), Vector3(base_pos.x, cy, base_pos.z), STEEL)
	if has_valve:
		var vy: float = base_pos.y + minf(1.45, height * 0.45)
		mb.box(Vector3(0.28, 0.10, 0.10), Vector3(base_pos.x + radius + 0.10, vy, base_pos.z), STEEL)
		# Crisp octagonal valve wheel outline
		mb.box(Vector3(0.06, 0.48, 0.06), Vector3(base_pos.x + radius + 0.24, vy, base_pos.z), RUST_DARK)
		mb.box(Vector3(0.06, 0.06, 0.48), Vector3(base_pos.x + radius + 0.24, vy, base_pos.z), RUST_DARK)
		mb.box(Vector3(0.07, 0.34, 0.34), Vector3(base_pos.x + radius + 0.24, vy, base_pos.z), RUST)


## Sidewalk drainage grate beneath a downspout.
static func drain_grate(mb: MassBuilder, pos: Vector3) -> void:
	mb.box(Vector3(0.75, 0.05, 0.75), pos + Vector3(0.0, 0.025, 0.0), STEEL)
	for i in 4:
		mb.box(Vector3(0.62, 0.06, 0.06), pos + Vector3(0.0, 0.032, -0.24 + float(i) * 0.16), WIN_DARK)


## Exterior AC condenser box perched on steel L-brackets (facing +X).
static func ac_unit(mb: MassBuilder, pos: Vector3) -> void:
	mb.box(Vector3(0.46, 0.56, 0.86), pos, STEEL_LIGHT)
	mb.box(Vector3(0.06, 0.40, 0.40), pos + Vector3(0.22, 0.0, -0.14), WIN_DARK) # fan grill
	for g in 3:
		mb.box(Vector3(0.08, 0.03, 0.38), pos + Vector3(0.23, -0.12 + g * 0.12, -0.14), STEEL)
	mb.box(Vector3(0.06, 0.34, 0.20), pos + Vector3(0.22, 0.0, 0.24), STEEL) # louver panel
	for sz: float in [-0.30, 0.30]:
		mb.box(Vector3(0.50, 0.07, 0.07), pos + Vector3(-0.02, -0.32, sz), RUST_DARK)


## Cylindrical rusted water/brine cistern mounted on four braced steel truss legs.
static func cistern_on_legs(mb: MassBuilder, base_pos: Vector3, radius: float = 1.25,
		tank_h: float = 3.2, leg_h: float = 2.0) -> void:
	var prev := mb.frame
	var tank_base := base_pos + Vector3(0.0, leg_h, 0.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lx: float = sx * radius * 0.76
			var lz: float = sz * radius * 0.76
			mb.box(Vector3(0.18, leg_h, 0.18), base_pos + Vector3(lx, leg_h * 0.5, lz), STEEL)
	# Cross-braces tying the legs together
	for sz: float in [-1.0, 1.0]:
		var a := base_pos + Vector3(-radius * 0.76, 0.2, sz * radius * 0.76)
		var b := base_pos + Vector3(radius * 0.76, leg_h - 0.15, sz * radius * 0.76)
		mb.box(Vector3(0.09, 0.09, a.distance_to(b)), (a + b) * 0.5, RUST_DARK, Basis.looking_at(b - a, Vector3.UP))
	# Octagonal cylinder drum + cap rings
	mb.frame = prev * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tank_base + Vector3(0.0, tank_h * 0.5, 0.0))
	mb.prism(MassBuilder.get_ring(radius), -tank_h * 0.5, tank_h * 0.5, RUST)
	mb.prism(MassBuilder.get_ring(radius * 1.05), -tank_h * 0.42, -tank_h * 0.34, STEEL)
	mb.prism(MassBuilder.get_ring(radius * 1.05), tank_h * 0.24, tank_h * 0.32, STEEL)
	mb.prism(MassBuilder.get_ring(radius * 0.88), -tank_h * 0.5 - 0.28, -tank_h * 0.5, RUST_DARK) # domed lid (-Z = +Y!)
	mb.frame = prev


## Rooftop stair-access hatch doghouse with heavy steel door and vent pipe.
static func roof_hatch(mb: MassBuilder, base_pos: Vector3, size: Vector3 = Vector3(2.4, 2.2, 2.8)) -> void:
	var c := base_pos + Vector3(0.0, size.y * 0.5, 0.0)
	mb.box(size, c, CONCRETE)
	mb.box(Vector3(size.x + 0.24, 0.18, size.z + 0.24), base_pos + Vector3(0.0, size.y + 0.08, 0.0), CONCRETE_DARK)
	mb.box(Vector3(0.10, 1.9, 1.0), base_pos + Vector3(size.x * 0.5 + 0.02, 0.95, 0.0), TEAL_TRIM)
	mb.box(Vector3(0.22, 0.9, 0.22), base_pos + Vector3(-0.5, size.y + 0.5, -0.6), STEEL)


## Cantilevered steel balcony with gusset brackets and baluster railing (facing +X).
static func balcony(mb: MassBuilder, wall_pos: Vector3, depth: float = 1.15, width: float = 3.2) -> void:
	mb.box(Vector3(depth, 0.14, width), wall_pos + Vector3(depth * 0.5, 0.0, 0.0), STEEL)
	for sz: float in [-1.0, 1.0]:
		cantilever_bracket(mb, wall_pos + Vector3(0.0, -0.06, sz * (width * 0.42)), depth * 0.92, 0.72)
	var p0 := wall_pos + Vector3(depth - 0.06, 0.06, -width * 0.5 + 0.06)
	var p1 := wall_pos + Vector3(depth - 0.06, 0.06, width * 0.5 - 0.06)
	baluster_rail(mb, p0, p1, 0.96, 0.95, RUST_DARK)
	baluster_rail(mb, wall_pos + Vector3(0.06, 0.06, -width * 0.5 + 0.06), p0, 0.96, 0.95, RUST_DARK)
	baluster_rail(mb, wall_pos + Vector3(0.06, 0.06, width * 0.5 - 0.06), p1, 0.96, 0.95, RUST_DARK)


## Projecting vertical steel shop sign bracket (facing +X).
static func hanging_sign(mb: MassBuilder, wall_pos: Vector3, sign_col: Color = RUST) -> void:
	mb.box(Vector3(0.92, 0.08, 0.08), wall_pos + Vector3(0.46, 0.92, 0.0), STEEL)
	mb.box(Vector3(0.92, 0.08, 0.08), wall_pos + Vector3(0.46, -0.92, 0.0), STEEL)
	mb.box(Vector3(0.62, 1.65, 0.12), wall_pos + Vector3(0.56, 0.0, 0.0), sign_col)
	mb.lamp(Vector3(0.48, 0.14, 0.15), wall_pos + Vector3(0.56, 0.54, 0.0), SODIUM, 2.2)
	mb.lamp(Vector3(0.42, 0.10, 0.15), wall_pos + Vector3(0.56, -0.45, 0.0), AMBER_BEACON, 1.8)


## Bolted rooftop gantry crane overhanging a 5x7 m hover-repair pad.
static func gantry_crane(mb: MassBuilder, base_pos: Vector3, jib_dir: float = 1.0,
		mast_h: float = 5.2, jib_len: float = 4.6) -> void:
	# Lattice mast
	for sx: float in [-0.32, 0.32]:
		for sz: float in [-0.32, 0.32]:
			mb.box(Vector3(0.11, mast_h, 0.11), base_pos + Vector3(sx, mast_h * 0.5, sz), RUST)
	for y_i in 4:
		var ry: float = 1.0 + float(y_i) * 1.15
		mb.box(Vector3(0.72, 0.09, 0.72), base_pos + Vector3(0.0, ry, 0.0), RUST_DARK)
	# Slewing cab + horizontal jib arm + winch cable & hook
	var top := base_pos + Vector3(0.0, mast_h, 0.0)
	mb.box(Vector3(1.1, 0.42, 0.9), top + Vector3(0.0, 0.12, 0.0), STEEL)
	mb.box(Vector3(jib_len, 0.36, 0.48), top + Vector3(jib_dir * (jib_len * 0.38), 0.32, 0.0), HAZARD_YEL.darkened(0.28))
	mb.box(Vector3(1.4, 0.55, 0.85), top + Vector3(-jib_dir * 0.95, 0.36, 0.0), CONCRETE_DARK) # counterweight
	var hook_x: float = jib_dir * (jib_len * 0.72)
	mb.box(Vector3(0.45, 0.24, 0.52), top + Vector3(hook_x, 0.08, 0.0), STEEL) # trolley
	mb.box(Vector3(0.06, 2.0, 0.06), top + Vector3(hook_x, -1.0, 0.0), STEEL) # cable
	mb.box(Vector3(0.24, 0.28, 0.20), top + Vector3(hook_x, -2.05, 0.0), HAZARD_YEL) # hook block


## External open 4-post steel lattice freight-lift tower shaft with visible cab inside.
static func truss_lift_tower(mb: MassBuilder, base_pos: Vector3, size_xz: Vector2,
		height: float, cab_y_frac: float = 0.42) -> void:
	var hx: float = size_xz.x * 0.5
	var hz: float = size_xz.y * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			mb.box(Vector3(0.22, height, 0.22), base_pos + Vector3(sx * hx, height * 0.5, sz * hz), RUST_DARK)
	var bays: int = maxi(3, int(height / 3.0))
	var step_h: float = height / float(bays)
	for b in bays + 1:
		var y: float = base_pos.y + float(b) * step_h
		for sz: float in [-1.0, 1.0]:
			mb.box(Vector3(size_xz.x, 0.14, 0.14), Vector3(base_pos.x, y, base_pos.z + sz * hz), STEEL)
		for sx: float in [-1.0, 1.0]:
			mb.box(Vector3(0.14, 0.14, size_xz.y), Vector3(base_pos.x + sx * hx, y, base_pos.z), STEEL)
		if b < bays:
			for sz: float in [-1.0, 1.0]:
				var a := Vector3(base_pos.x - hx, y, base_pos.z + sz * hz)
				var c := Vector3(base_pos.x + hx, y + step_h, base_pos.z + sz * hz)
				mb.box(Vector3(0.09, 0.09, a.distance_to(c)), (a + c) * 0.5, RUST, Basis.looking_at(c - a, Vector3.UP))
	# Inner cargo lift cab + roof motor house + beacon
	mb.box(Vector3(size_xz.x - 0.55, 2.5, size_xz.y - 0.55), base_pos + Vector3(0.0, height * cab_y_frac, 0.0), STEEL_LIGHT)
	mb.lamp(Vector3(size_xz.x - 0.8, 0.20, size_xz.y - 0.8), base_pos + Vector3(0.0, height * cab_y_frac + 1.15, 0.0), SODIUM, 2.0)
	mb.box(Vector3(size_xz.x + 0.35, 1.2, size_xz.y + 0.35), base_pos + Vector3(0.0, height + 0.6, 0.0), CONCRETE_DARK)
	mb.lamp(Vector3(0.28, 0.28, 0.28), base_pos + Vector3(0.0, height + 1.38, 0.0), AMBER_BEACON, 3.8)


## 5x7 m rooftop hover-car parking pad with worn yellow H markings, baluster rails & amber beacons.
## Placed with base_y right on the concrete roof surface (zero parapet slab overlap!).
static func hover_pad(mb: MassBuilder, center: Vector3, yaw: float = 0.0,
		open_front: bool = true, open_back: bool = false) -> Transform3D:
	var prev := mb.frame
	var b := Basis(Vector3.UP, yaw)
	mb.frame = prev * Transform3D(b, center)
	mb.box(Vector3(PAD_SIZE.x + 0.7, 0.10, PAD_SIZE.y + 0.7), Vector3(0.0, 0.05, 0.0), CONCRETE_DARK)
	var hw := PAD_SIZE.x * 0.5
	var hl := PAD_SIZE.y * 0.5
	for sx: float in [-1.0, 1.0]:
		mb.box(Vector3(0.28, 0.04, PAD_SIZE.y), Vector3(sx * (hw - 0.14), 0.12, 0.0), HAZARD_YEL)
	for sz: float in [-1.0, 1.0]:
		mb.box(Vector3(PAD_SIZE.x, 0.04, 0.28), Vector3(0.0, 0.12, sz * (hl - 0.14)), HAZARD_YEL)
	# Crisp H-mark centered cleanly under landing hover-car
	mb.box(Vector3(0.28, 0.04, 2.8), Vector3(-0.95, 0.12, 0.0), HAZARD_YEL)
	mb.box(Vector3(0.28, 0.04, 2.8), Vector3(0.95, 0.12, 0.0), HAZARD_YEL)
	mb.box(Vector3(2.1, 0.04, 0.28), Vector3(0.0, 0.12, 0.0), HAZARD_YEL)
	# Corner beacon bollards + rusted baluster guardrails on closed sides
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px: float = sx * (hw + 0.35)
			var pz: float = sz * (hl + 0.35)
			mb.box(Vector3(0.14, 1.08, 0.14), Vector3(px, 0.54, pz), RUST_DARK)
			mb.lamp(Vector3(0.22, 0.20, 0.22), Vector3(px, 1.18, pz), AMBER_BEACON, 3.2)
	if not open_front:
		baluster_rail(mb, Vector3(-hw - 0.35, 0.06, -hl - 0.35), Vector3(hw + 0.35, 0.06, -hl - 0.35), 0.98, 1.15, RUST_DARK)
	if not open_back:
		baluster_rail(mb, Vector3(-hw - 0.35, 0.06, hl + 0.35), Vector3(hw + 0.35, 0.06, hl + 0.35), 0.98, 1.15, RUST_DARK)
	mb.frame = prev
	return Transform3D(b, center + Vector3.UP * 0.56)


static func fuel_drum(mb: MassBuilder, base_pos: Vector3, col: Color = RUST) -> void:
	var prev := mb.frame
	mb.frame = prev * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), base_pos + Vector3(0.0, 0.45, 0.0))
	mb.prism(MassBuilder.get_ring(0.30), -0.45, 0.45, col)
	mb.prism(MassBuilder.get_ring(0.32), -0.18, -0.12, STEEL)
	mb.prism(MassBuilder.get_ring(0.32), 0.12, 0.18, STEEL)
	mb.frame = prev


static func crate_stack(mb: MassBuilder, base_pos: Vector3, count: int = 2) -> void:
	mb.box(Vector3(0.95, 0.72, 0.85), base_pos + Vector3(0.0, 0.36, 0.0), TARP_TIN)
	mb.box(Vector3(0.99, 0.08, 0.89), base_pos + Vector3(0.0, 0.68, 0.0), RUST_DARK)
	if count >= 2:
		mb.box(Vector3(0.72, 0.58, 0.72), base_pos + Vector3(0.08, 1.01, -0.04), CONCRETE_PATCH)
	if count >= 3:
		mb.box(Vector3(0.65, 0.52, 0.62), base_pos + Vector3(-0.78, 0.26, 0.18), RUST_DARK)


static func sagging_cable(mb: MassBuilder, a: Vector3, b: Vector3, sag: float = 0.65) -> void:
	var segs: int = 6
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0) - Vector3.UP * (sin(t0 * PI) * sag)
		var p1: Vector3 = a.lerp(b, t1) - Vector3.UP * (sin(t1 * PI) * sag)
		mb.box(Vector3(0.065, 0.065, p0.distance_to(p1) + 0.02), (p0 + p1) * 0.5, STEEL,
				Basis.looking_at(p1 - p0, Vector3.UP))

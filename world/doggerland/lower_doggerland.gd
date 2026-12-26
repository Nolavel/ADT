# =============================================================================
# lower_doggerland.gd — LowerDoggerland
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for the poorest quarters of the city: the
# one on the slope between the first station of the metro and the ridge, and the street round
# the greenhouse across the caldera from it. The houses and what is written on them, the lifts to their
# roofs, hovers in the workshops, benches, lamps and the washing over the alley. The floors,
# flights and railings between them are laid by WaySystem (QuarterBuilder), where everything
# is says the plan (WayMap.quarters), and who spends their time there is up to YardCrowd.
#
# The design: docs/doggerland_lower_district_plan.md.
# =============================================================================
class_name LowerDoggerland
extends Node3D

## What is written on the houses, by kind and in the order they stand in the plans.
const NAMES: Dictionary[String, Array] = {
	"market_arcade": ["SALT & SMOKE", "NINE BOWLS", "THE LOW KITCHEN", "RIDGE MARKET", "PRODUCE HALL", "THE NARROW TABLE", "UNDER THE TOWER", "HALL OF STEAM", "LAST SOUP BEFORE THE ICE", "COLD PLATES"],
	"hover_repair_dock": ["HOVER REPAIR", "PADS & JETS", "SWALE HOVERS"],
	"freight_taxi_transfer": ["TAXI  -  LIFT TO THE PAD"],
	"utility_pump_house": ["BRINE WORKS 4", "BRINE WORKS 7", "BRINE WORKS 9"],
	"hydroponic_stack": ["GREENHOUSE 6"],
	"row_house": ["IRIS FIXED", "BEDS BY THE HOUR", "WARM WATER", "SPARE HANDS", "TOOTH & NAIL", "LAST SOCKS", "TEA, OR SO", "NO QUESTIONS", "EELS"],
	"row_house_shut": ["PAWN", "KEYS CUT", "HAIR  2 TOKENS", "WAKE-UP CALLS", "LETTERS WRITTEN", "SAINT OF PIPES", "BLANKETS", "CLOSED"],
}
const LIVERIES: Array[Color] = [Color("7d3527"), Color("41585c"), Color("8c7442")]
const CLOTHS: Array[Color] = [Color("8c7442"), Color("9aa39c"), Color("7d3f2e"), Color("3f6466"), Color("b7ab90"), Color("55606a")]
const STEEL: Color = Color("384856")
const RUST: Color = Color("864a32")
const RUST_DARK: Color = Color("522d20")
const CABLE: Color = Color("151b20")
const WARM: Color = Color("ffc27a")
const SIGN_RANGE: float = 130.0
const GATE_HEIGHT: float = 4.3
## One grate in so many steams.
const STEAMING: int = 4
## The ledge along the wall of the great gallery, where one can sit: there is no model of it.
const LEDGE: String = "ledge"
## Over the mouth of a tunnel, from the middle of its floor.
const PORTAL_SIGN: Vector3 = Vector3(-0.1, 18.98, 0.56)
const PORTAL_LETTERS: float = 1.15
## Of the bench: the slats, and how far from the middle one sits.
const SEAT: float = 0.54
const SEATS: Array[float] = [-1.15, -0.5, 0.5, 1.15]

## By quarter, as in WayMap.quarters.
var benches: Array[Array] = []

var _numbers: Dictionary[String, int] = {}
var _wells := WellLights.new()


func _ready() -> void:
	name = "LowerDoggerland"
	add_child(_wells)
	for plan in WayMap.quarters:
		_build(plan)


func on_world_ready(context: WorldContext) -> void:
	var lighting := context.get_system(EnvironmentLightingSystem) as EnvironmentLightingSystem
	lighting.city_lights_changed.connect(_wells.set_brightness)
	_wells.set_brightness(lighting.city_lights)


func _build(plan: QuarterPlan) -> void:
	benches.append([] as Array[Seats])
	for i in plan.houses.size():
		_put_up_house(plan.kits[i], plan.houses[i])
	var things: Dictionary[String, Array] = {}
	for i in plan.props.size():
		var kind := plan.prop_kinds[i]
		if not things.has(kind):
			things[kind] = [] as Array[Transform3D]
		things[kind].append(plan.props[i])
		_put_down(kind, plan.props[i])
	for kind in things:
		if kind != LEDGE:
			DoggerlandKits.lay_out(kind, things[kind], self)
	for i in plan.galleries.size():
		var gallery := Gallery.new(plan.gallery_bays[i], plan.gallery_is_open[i] > 0)
		gallery.name = "Gallery%d" % _number("gallery")
		gallery.transform = plan.galleries[i]
		add_child(gallery)
		if not gallery.is_open:
			for bay in gallery.bays:
				_wells.add(plan.galleries[i] * gallery.get_bay(bay))
	for i in plan.portals.size():
		_write(self, plan.portal_titles[i], PORTAL_LETTERS, plan.portals[i] * Transform3D(Basis.IDENTITY, PORTAL_SIGN))
	for i in plan.hoists.size():
		var lift := Lift.new(plan.rises[i])
		lift.name = "RoofLift%d" % _number("lift")
		lift.transform = plan.hoists[i].translated_local(Vector3.UP * 0.02)
		add_child(lift)
	for i in plan.hovers.size():
		var hover := HoverCar.new()
		hover.name = "InForRepair%d" % _number("hover")
		hover.livery = LIVERIES[i % LIVERIES.size()]
		hover.transform = plan.hovers[i].translated_local(Vector3.UP * HoverCar.RIDE_HEIGHT)
		add_child(hover)
	var masses := MassBuilder.new()
	for i in plan.gates.size():
		_put_up_gate(masses, plan, i)
	for i in plan.signs.size():
		_put_up_sign(masses, plan.signs[i], plan.sign_texts[i].split("\n"))
	for i in plan.washing.size():
		_hang(masses, plan.lines[i * 2], plan.lines[i * 2 + 1], plan.washing[i] > 0, i)
	if not (plan.gates.is_empty() and plan.washing.is_empty() and plan.signs.is_empty()):
		masses.frame = Transform3D.IDENTITY
		masses.furnish(self).name = "Lines%d" % _number("lines")
	print("[LowerDoggerland] %s: %d houses, %d lifts to the roofs, %d benches, %d things that stand about" % [
		plan.title, plan.houses.size(), plan.hoists.size(), benches[-1].size(), plan.props.size()])


## How many of a kind there were before, in all the quarters.
func _number(kind: String) -> int:
	var nth: int = _numbers.get(kind, 0)
	_numbers[kind] = nth + 1
	return nth


func _put_up_house(kind: String, place: Transform3D) -> void:
	var kit := DoggerlandKits.get_kit(kind)
	var nth := _number(kind)
	var body := _make_solid("%s%d" % [kind.to_pascal_case(), nth], place)
	DoggerlandKits.put_up(kind, body, body)
	if kind == "utility_pump_house":
		body.add_child(Hum.new(&"pump", Vector3(5.0, 1.4, -1.6), 0.86 + 0.09 * nth))
		body.add_child(Hum.new(&"vent", Vector3(2.2, 8.0, 2.3), 0.92))
		for z: float in [1.6, 3.0]:
			_steam_at(body, Vector3(2.2, 9.7, z), Vector2(3.4, 6.0), Vector2(110.0, 190.0))
	elif kind == "hover_repair_dock":
		body.add_child(Hum.new(&"vent", Vector3(0.0, 3.6, -0.4), 1.12))
	elif kind == "hydroponic_stack":
		body.add_child(Hum.new(&"pump", Vector3(5.6, 1.2, -4.6), 0.8))
		body.add_child(Hum.new(&"vent", Vector3(2.0, 3.0, 8.4), 0.88))
		_steam_at(body, Vector3(1.65, 19.4, 4.85), Vector2(4.2, 8.0), Vector2(160.0, 280.0))
	if kit.sign_at == Vector3.INF:
		return
	_write(body, NAMES[kind][nth % NAMES[kind].size()], kit.sign_size,
			Transform3D(Basis(Vector3.UP, PI * 0.5), kit.sign_at))


## What is solid of a thing that stands about, and what else there is to it.
func _put_down(kind: StringName, place: Transform3D) -> void:
	if kind == LEDGE:
		_add_seats(self, place, 0.0)
		return
	var prop := _make_solid("%s%d" % [String(kind).to_pascal_case(), get_child_count()], place)
	match kind:
		&"plaza_bench":
			## Higher than one steps: nobody walks over it.
			DoggerlandKits.add_box(prop, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0)), Vector3(3.2, StepClimber.MAX_STEP + 0.12, 0.66))
			_add_seats(prop, Transform3D.IDENTITY, 0.08)
		&"lantern_bollard":
			DoggerlandKits.add_box(prop, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.56, 0.0)), Vector3(0.34, 1.12, 0.34))
		&"drain_channel":
			if get_child_count() % STEAMING == 0:
				_steam_at(prop, Vector3(0.0, 0.05, 0.6), Vector2(1.9, 2.4), Vector2(40.0, 70.0))


## Four places in a row that look along +Z.
func _add_seats(on: Node3D, place: Transform3D, ahead: float) -> void:
	var places: Array[Transform3D] = []
	for x in SEATS:
		places.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, SEAT, ahead)))
	var bench := Seats.new(places)
	bench.height = SEAT
	bench.transform = place
	on.add_child(bench)
	benches[-1].append(bench)


## Nothing lights it out there: it is no brighter than the dusk.
func _steam_at(on: Node3D, at: Vector3, size: Vector2, seen: Vector2) -> void:
	var steam := Steam.new(size, 0.6, 0.55, seen, Color(0.52, 0.56, 0.58))
	steam.position = at
	on.add_child(steam)


func _make_solid(title: String, place: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	body.transform = place
	add_child(body)
	return body


## Letters that high, metres, read from +Z of the place.
func _write(on: Node3D, text: String, height: float, place: Transform3D) -> void:
	var writing := IrisAccess.make_sign(text, height / IrisAccess.LETTER_PIXELS * 1.35, SIGN_RANGE)
	writing.modulate = WARM
	writing.transform = place
	on.add_child(writing)


## Two posts, a beam and a board with the name, read from outside and from inside.
func _put_up_gate(to: MassBuilder, plan: QuarterPlan, gate: int) -> void:
	var place := plan.gates[gate]
	var half := plan.gate_widths[gate] * 0.5
	var body := _make_solid("Gate%d" % _number("gate"), place)
	to.frame = place
	for side: float in [-1.0, 1.0]:
		to.box(Vector3(0.3, GATE_HEIGHT + 0.4, 0.3), Vector3(side * half, GATE_HEIGHT * 0.5 + 0.2, 0.0), RUST_DARK)
		to.box(Vector3(0.62, 0.5, 0.62), Vector3(side * half, 0.25, 0.0), STEEL)
		to.box(Vector3(0.16, 1.5, 0.14), Vector3(side * (half - 0.5), GATE_HEIGHT - 0.55, 0.0), RUST, Basis(Vector3.BACK, side * 0.78))
		DoggerlandKits.add_box(body, Transform3D(Basis.IDENTITY, Vector3(side * half, GATE_HEIGHT * 0.5, 0.0)), Vector3(0.5, GATE_HEIGHT, 0.5))
	to.box(Vector3(half * 2.0 + 0.7, 0.28, 0.34), Vector3(0.0, GATE_HEIGHT, 0.0), RUST_DARK)
	to.box(Vector3(half * 2.0 - 0.3, 0.86, 0.16), Vector3(0.0, GATE_HEIGHT + 0.62, 0.0), STEEL.darkened(0.3))
	to.box(Vector3(half * 2.0 + 0.1, 0.1, 0.3), Vector3(0.0, GATE_HEIGHT + 1.1, 0.0), RUST)
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(half * 2.0 - 0.6, 0.06, 0.07), Vector3(0.0, GATE_HEIGHT + 0.2, side * 0.14), WARM, 5.0)
		_write(body, plan.gate_titles[gate], 0.44, Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0.0, GATE_HEIGHT + 0.62, side * 0.09)))


## A board on two posts, a line of light over it.
func _put_up_sign(to: MassBuilder, place: Transform3D, lines: PackedStringArray) -> void:
	const LETTERS: float = 0.2
	const ROW: float = 0.36
	const FOOT: float = 1.75
	var high := lines.size() * ROW + 0.16
	var wide := 0.0
	for text in lines:
		wide = maxf(wide, text.length() * LETTERS * 0.86 + 0.5)
	var body := _make_solid("Sign%d" % _number("sign"), place)
	to.frame = place
	for side: float in [-1.0, 1.0]:
		var x := side * (wide * 0.5 - 0.12)
		to.box(Vector3(0.12, FOOT + high + 0.1, 0.12), Vector3(x, (FOOT + high + 0.1) * 0.5, 0.0), RUST_DARK)
		DoggerlandKits.add_box(body, Transform3D(Basis.IDENTITY, Vector3(x, 1.0, 0.0)), Vector3(0.2, 2.0, 0.2))
	to.box(Vector3(wide, high, 0.08), Vector3(0.0, FOOT + high * 0.5, 0.0), STEEL.darkened(0.45))
	to.lamp(Vector3(wide - 0.2, 0.05, 0.14), Vector3(0.0, FOOT + high + 0.08, 0.0), WARM, 5.0)
	for i in lines.size():
		for side: float in [1.0, -1.0]:
			_write(body, lines[i], LETTERS if i > 0 else LETTERS * 1.12, Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI),
					Vector3(0.0, FOOT + high - 0.08 - (i + 0.5) * ROW, side * 0.045)))


## Slack from wall to wall. Washing hangs on the middle of it.
func _hang(to: MassBuilder, from: Vector3, end: Vector3, has_washing: bool, nth: int) -> void:
	const PARTS: int = 8
	var long := from.distance_to(end)
	var slack := long * (0.045 if has_washing else 0.08)
	var before := from
	for i in range(1, PARTS + 1):
		var part := float(i) / PARTS
		var at := from.lerp(end, part) + Vector3.DOWN * slack * 4.0 * part * (1.0 - part)
		to.frame = Transform3D(Basis.looking_at(at - before, Vector3.UP), (at + before) * 0.5)
		to.box(Vector3(0.035, 0.035, before.distance_to(at) + 0.02), Vector3.ZERO, CABLE)
		if has_washing and i > 1 and i < PARTS:
			var wide := 0.5 + 0.16 * ((i * 5 + nth * 3) % 4)
			var deep := 0.62 + 0.2 * ((i * 3 + nth * 7) % 4)
			to.frame.basis = Basis.looking_at(Vector3(end.x - from.x, 0.0, end.z - from.z), Vector3.UP)
			to.box(Vector3(0.03, deep, minf(wide, long / PARTS * 0.86)), Vector3(0.0, -deep * 0.5, 0.0),
					CLOTHS[(i * 7 + nth * 11) % CLOTHS.size()], Basis(Vector3.BACK, 0.05 * ((i + nth) % 3 - 1)))
		before = at

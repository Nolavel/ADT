# =============================================================================
# metro_station.gd — MetroStation: a platform between two tracks.
#
# Built car by car along the axis, so on the ring it bends with it. Glass keeps
# people off the edge; its doors stand where a stopped train has its own and open
# together with them. Lamps under the roof, benches round the columns, a board
# that says who comes and when.
#
# The origin is the middle of the platform's floor. -Z is along the axis.
# =============================================================================
extends Node3D
class_name MetroStation

const HALF_WIDTH: float = 3.5
## Between the edge and the side of a car.
const GAP: float = 0.14
const GAUGE: float = HALF_WIDTH + GAP + MetroCar.HALF_WIDTH
const HALF_LENGTH: float = MetroTrain.LENGTH * 0.5 + 2.6
const SCREEN: float = HALF_WIDTH - 0.12
const DOOR_WIDTH: float = MetroCar.DOOR_WIDTH + MetroTrain.PRECISION * 2.0
const DOOR_HEIGHT: float = 2.2
const ROOF: float = 4.4
const CLEARING: float = 4.5
## Higher than people step (StepClimber): a bench is not a stair.
const BENCH_SOLID: float = StepClimber.MAX_STEP + 0.12
## Where the gates stand, from the middle towards the way out, and how much before them
## stays clear on the platform.
const GATES_AT: float = 38.1
const GATES_CLEAR: float = 1.8
const DETAIL_RANGE: float = 700.0
const WATCHED: Array[String] = ["EAST ICE", "SOUTH-WEST", "AXIS GATE"]
const SIGN_RANGE: float = 90.0
## The board is worked out again this often, seconds.
const BOARD_TIME: float = 1.0

const CONCRETE: Color = Color("6b7076")
const DECK: Color = Color("56626b")
const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")
const PANEL: Color = Color("386064")
const RUST: Color = Color("a44531")
const MARK: Color = Color("edac45")
const WARM: Color = Color("ffe2b8")

var title: String
var line_title: String
var color: Color
var axis: MetroAxis
var along: float
## Half of the way out at +Z, where the lift or the stairs are.
var way_out: float = Lift.HALF + 0.3
## Where a lift from another platform comes down through the roof, metres along
## the axis from the middle. NAN for none.
var shaft_at: float = NAN
## What it costs to get to the trains from outside, in credit. 0 where one has paid
## already, and then there are no gates.
var fare: int = 0
var takes_coupons: bool = false

var benches: Seats
var speaker: Speaker
## Between the platform and the way out, or null where one comes from another platform.
var gates: FareGates = null
## Per side, -1 left and 1 right of the axis.
var _leaves: Dictionary[int, Array] = {-1: [], 1: []}
var _shutters: Dictionary[int, Array] = {-1: [], 1: []}
var _open: Dictionary[int, float] = {-1: 0.0, 1: 0.0}
var _boards: Dictionary[int, Label3D] = {}
var _board_age: float = 0.0

static var _built: Dictionary[String, MassBuilder] = {}


func _ready() -> void:
	transform = axis.place(along)
	var walls := StaticBody3D.new()
	walls.name = "Walls"
	walls.collision_layer = CollisionLayers.WALL
	add_child(walls)
	var deck := StaticBody3D.new()
	deck.name = "Deck"
	deck.collision_layer = CollisionLayers.FLOOR
	add_child(deck)

	_get_part("walls", _build_walls).furnish(self, walls).visibility_range_end = DETAIL_RANGE
	_get_part("deck", _build_deck).furnish(self, deck)
	for side: int in [-1, 1]:
		for way: int in [-1, 1]:
			var leaf := _get_part("leaf %d %d" % [side, way], _build_leaves.bind(side, way)).furnish(self)
			leaf.visibility_range_end = 250.0
			_leaves[side].append(leaf)
		_shutters[side].assign(_get_part("shutter %d" % side, _build_shutters.bind(side)).add_solids(walls))
	benches = Seats.new(_get_seats())
	add_child(benches)
	speaker = Speaker.new(&"pa_station", Vector3(0.0, ROOF - 0.7, 0.0))
	add_child(speaker)
	_add_signs()
	_add_lights()
	if fare > 0:
		_add_gates()


## Opens the glass on one side to a part of its width, 0 to 1.
func set_doors(side: int, open: float) -> void:
	var part := smoothstep(0.0, 1.0, open)
	if is_equal_approx(part, _open[side]):
		return
	_open[side] = part
	for i in 2:
		_leaves[side][i].position = _slice(0.0).basis.z * (part * DOOR_WIDTH * 0.5 * (-1.0 if i == 0 else 1.0))
	for shutter: CollisionShape3D in _shutters[side]:
		shutter.disabled = part > 0.7


## A place on the platform: metres right of its middle and ahead of it along the
## axis, which it follows round the bend.
func get_place(aside: float, ahead: float) -> Transform3D:
	return _slice(ahead) * Transform3D(Basis.IDENTITY, Vector3(aside, 0.0, 0.0))


## Where people wait on one side, looking at the track: beside every door, out of the
## way of whoever gets off. Not at a lift.
func get_waiting_places(side: int) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for car in MetroTrain.CARS:
		var middle := (0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING
		for door in MetroCar.DOORS:
			for beside: float in [-1.0, 1.0]:
				var ahead := middle - door + beside * (DOOR_WIDTH * 0.5 + 0.5)
				if absf(ahead - shaft_at) < CLEARING or gates != null and -ahead > GATES_AT - GATES_CLEAR:
					continue
				var at := get_place(side * 2.62, ahead)
				places.append(Transform3D(at.basis * Basis(Vector3.UP, -PI * 0.5 * side), at.origin))
	return places


## A line of gates before the way out, and beside it a machine for whoever has coupons
## if they are good for anything here.
func _add_gates() -> void:
	gates = FareGates.new(fare, takes_coupons)
	gates.transform = _slice(-GATES_AT)
	add_child(gates)
	## Where lifts go up, an old one is left over from the time when somebody still cared who comes.
	if takes_coupons and title in WATCHED:
		Watchers.offer(gates, Watcher.Kind.LID, Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(2.3, ROOF - 0.02, 1.3)))
	if takes_coupons:
		var machine := ExchangeMachine.new()
		machine.transform = get_place(SCREEN - 0.34, -GATES_AT - 2.7) * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)
		add_child(machine)
	var vending := VendingMachine.new()
	vending.field_stock = true
	vending.transform = get_place(-(SCREEN - 0.44), -GATES_AT - 2.7) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	add_child(vending)


## The foot of the stairs in the platform's own terms, INF without any.
var stairs_foot: Vector3 = Vector3.INF


## Stairs from the end of the platform down to the ground.
func add_stairs(ground: GroundHeight) -> void:
	const RISE: float = 0.17
	const RUN: float = 0.30
	var steps := 0
	var foot := Vector3.ZERO
	while steps < 200:
		steps += 1
		foot = Vector3(0.0, -RISE * steps, HALF_LENGTH + RUN * steps)
		var on_map := transform * foot
		if on_map.y <= ground.at(Vector2(on_map.x, on_map.z)):
			break
	stairs_foot = foot
	var to := MassBuilder.new()
	var wide := way_out * 2.0
	for i in steps:
		to.box(Vector3(wide, 0.5, RUN + 0.02), Vector3(0.0, -RISE * (i + 1) - 0.25, HALF_LENGTH + RUN * (i + 0.5)), CONCRETE)
		to.box(Vector3(wide, 0.02, 0.05), Vector3(0.0, -RISE * (i + 1) + 0.002, HALF_LENGTH + RUN * (i + 1) - 0.03), MARK)
	var slope := Basis(Vector3.RIGHT, atan2(RISE, RUN))
	var long := Vector2(RISE, RUN).length() * steps
	var middle := (Vector3(0.0, 0.0, HALF_LENGTH) + foot) * 0.5
	for side: float in [-1.0, 1.0]:
		var x := side * (way_out + 0.07)
		to.box(Vector3(0.14, 0.4, long), middle + Vector3(x, 0.05, 0.0), STEEL, slope)
		to.box(Vector3(0.1, 0.1, long), middle + Vector3(x, 1.0, 0.0), MARK, slope)
		to.solid(Vector3(0.14, 1.6, long), middle + Vector3(x, 0.5, 0.0), slope)
		for i in range(0, steps + 1, 5):
			var at := Vector3(0.0, -RISE * i, HALF_LENGTH + RUN * i)
			to.box(Vector3(0.08, 1.0, 0.08), at + Vector3(x, 0.5, 0.0), STEEL)
	var walls := StaticBody3D.new()
	walls.name = "Stairs"
	walls.collision_layer = CollisionLayers.WALL
	add_child(walls)
	to.furnish(self, walls)
	var ramp := MassBuilder.new()
	ramp.solid(Vector3(wide, 0.3, long + 0.6), middle + slope * Vector3(0.0, -0.15, 0.0), slope)
	var deck := StaticBody3D.new()
	deck.name = "Ramp"
	deck.collision_layer = CollisionLayers.FLOOR
	add_child(deck)
	ramp.add_solids(deck)


func set_board(side: int, text: String) -> void:
	if _boards.has(side) and _boards[side].text != text:
		_boards[side].text = text


func _get_part(what: String, build: Callable) -> MassBuilder:
	var bend := axis.get_heading(along + 1.0) - axis.get_heading(along)
	var key := "%s %s %s %s %s %.6f" % [what, color.to_html(), way_out, shaft_at, fare > 0, bend]
	if not _built.has(key):
		var builder := MassBuilder.new()
		build.call(builder)
		_built[key] = builder
	return _built[key]


## The frame of the platform `ahead` metres along the axis, from the origin.
func _slice(ahead: float) -> Transform3D:
	return axis.place(along).affine_inverse() * axis.place(along + ahead)


## Every car's stretch of the platform in turn: `build` puts it down round its
## own middle.
func _each_car(to: MassBuilder, build: Callable) -> void:
	for car in MetroTrain.CARS:
		to.frame = _slice((0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING)
		build.call(car)
	to.frame = Transform3D.IDENTITY


func _build_deck(to: MassBuilder) -> void:
	var long := MetroTrain.SPACING + 0.02
	_each_car(to, func(_car: int) -> void:
		to.box(Vector3(HALF_WIDTH * 2.0, 0.5, long), Vector3(0.0, -0.25, 0.0), CONCRETE)
		to.box(Vector3(HALF_WIDTH * 2.0 - 1.0, 0.012, long), Vector3(0.0, 0.0, 0.0), DECK)
		to.box(Vector3(2.4, 0.9, long), Vector3(0.0, -0.95, 0.0), STEEL)
		for side: float in [-1.0, 1.0]:
			to.box(Vector3(0.34, 0.016, long), Vector3(side * (HALF_WIDTH - 0.62), 0.0, 0.0), MARK)
			to.lamp(Vector3(0.05, 0.1, long), Vector3(side * (HALF_WIDTH + 0.0), -0.2, 0.0), color, 1.2)
		to.solid(Vector3(HALF_WIDTH * 2.0, 0.5, long), Vector3(0.0, -0.25, 0.0)))
	var tail := HALF_LENGTH - MetroTrain.LENGTH * 0.5
	for way: float in [-1.0, 1.0]:
		to.frame = _slice(-way * (MetroTrain.LENGTH * 0.5 + tail * 0.5))
		to.box(Vector3(HALF_WIDTH * 2.0, 0.5, tail), Vector3(0.0, -0.25, 0.0), CONCRETE)
		to.box(Vector3(HALF_WIDTH * 2.0 - 1.0, 0.012, tail), Vector3(0.0, 0.0, 0.0), DECK)
		to.solid(Vector3(HALF_WIDTH * 2.0, 0.5, tail), Vector3(0.0, -0.25, 0.0))
	to.frame = Transform3D.IDENTITY


func _build_walls(to: MassBuilder) -> void:
	_each_car(to, func(car: int) -> void:
		for side: float in [-1.0, 1.0]:
			_build_screen(to, side)
		# -Z is ahead: the first car stands at the far end.
		var shaft := (0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING - shaft_at
		_build_roof(to, MetroTrain.SPACING + 0.02, shaft)
		_build_furniture(to, shaft, fare > 0 and car == MetroTrain.CARS - 1))
	for side: float in [-1.0, 1.0]:
		to.frame = _slice(-HALF_LENGTH - 0.05)
		to.lamp(Vector3(0.14, 5.0, 0.14), Vector3(side * (HALF_WIDTH - 0.09), 2.4, 0.0), color, 3.0)
	var tail := HALF_LENGTH - MetroTrain.LENGTH * 0.5
	for i in 2:
		var way := -1.0 if i == 0 else 1.0
		to.frame = _slice(-way * (MetroTrain.LENGTH * 0.5 + tail * 0.5))
		_build_roof(to, tail, NAN)
		for side: float in [-1.0, 1.0]:
			to.pane(Vector3(0.03, 2.1, tail), Vector3(side * SCREEN, 1.15, 0.0))
			to.box(Vector3(0.12, 0.25, tail), Vector3(side * SCREEN, 0.12, 0.0), STEEL)
			to.box(Vector3(0.16, 0.34, tail), Vector3(side * SCREEN, 2.38, 0.0), STEEL)
			to.solid(Vector3(0.2, 2.6, tail), Vector3(side * SCREEN, 1.3, 0.0))
		_build_end(to, way_out if way > 0.0 else 0.0, way * tail * 0.5)
	to.frame = Transform3D.IDENTITY


## Glass with gaps where the doors of a car are.
func _build_screen(to: MassBuilder, side: float) -> void:
	var from := -MetroTrain.SPACING * 0.5
	var spans: Array[Vector2] = []
	for door in MetroCar.DOORS:
		spans.append(Vector2(from, door - DOOR_WIDTH * 0.5))
		from = door + DOOR_WIDTH * 0.5
		to.box(Vector3(0.2, 0.36, DOOR_WIDTH), Vector3(side * SCREEN, DOOR_HEIGHT + 0.18, door), STEEL)
		to.lamp(Vector3(0.05, 0.09, DOOR_WIDTH - 0.2), Vector3(side * (SCREEN - 0.11), DOOR_HEIGHT + 0.14, door), color, 2.6)
		to.solid(Vector3(0.2, 0.36, DOOR_WIDTH), Vector3(side * SCREEN, DOOR_HEIGHT + 0.18, door))
		to.box(Vector3(0.5, 0.02, DOOR_WIDTH), Vector3(side * (HALF_WIDTH - 0.25), 0.002, door), MARK)
	spans.append(Vector2(from, MetroTrain.SPACING * 0.5))
	for span in spans:
		var long := span.y - span.x
		var z := (span.x + span.y) * 0.5
		to.box(Vector3(0.12, 0.25, long), Vector3(side * SCREEN, 0.12, z), STEEL)
		to.box(Vector3(0.16, 0.34, long), Vector3(side * SCREEN, 2.38, z), STEEL)
		to.pane(Vector3(0.03, 2.0, long), Vector3(side * SCREEN, 1.22, z))
		for end: float in [span.x + 0.05, span.y - 0.05]:
			to.box(Vector3(0.14, 2.3, 0.1), Vector3(side * SCREEN, 1.2, end), STEEL)
		to.solid(Vector3(0.2, 2.6, long), Vector3(side * SCREEN, 1.3, z))


## `shaft` is where in this stretch a lift passes through, if it does.
func _build_roof(to: MassBuilder, long: float, shaft: float) -> void:
	var half := GAUGE + 2.0
	var hole := Lift.HALF + 0.5
	var profile := PackedVector2Array([
		Vector2(-half, ROOF + 0.25), Vector2(-half + 1.8, ROOF + 0.8),
		Vector2(half - 1.8, ROOF + 0.8), Vector2(half, ROOF + 0.25), Vector2(half, ROOF), Vector2(-half, ROOF),
	])
	var paint := STEEL.darkened(0.1)
	if absf(shaft) < long * 0.5 + hole:
		var from := maxf(shaft - hole, -long * 0.5)
		var to_z := minf(shaft + hole, long * 0.5)
		if from > -long * 0.5:
			to.prism(profile, -long * 0.5, from, paint)
		if to_z < long * 0.5:
			to.prism(profile, to_z, long * 0.5, paint)
		for side: float in [-1.0, 1.0]:
			to.box(Vector3(half - hole, 0.6, to_z - from), Vector3(side * (half + hole) * 0.5, ROOF + 0.3, (from + to_z) * 0.5), paint)
	else:
		to.prism(profile, -long * 0.5, long * 0.5, paint)
	for side: float in [-1.0, 1.0]:
		to.lamp(Vector3(0.22, 0.05, long), Vector3(side * 1.9, ROOF - 0.02, 0.0), WARM, 3.4)
		to.lamp(Vector3(0.06, 0.2, long), Vector3(side * (half + 0.03), ROOF + 0.12, 0.0), color, 3.2)
		to.lamp(Vector3(1.5, 0.03, long), Vector3(side * (GAUGE + 0.9), ROOF - 0.03, 0.0), WARM.darkened(0.3), 0.7)
		to.box(Vector3(0.3, 0.3, long), Vector3(side * 3.1, ROOF - 0.14, 0.0), DARK)


## Where benches stand in the stretch of a car, back to back between the columns.
## Not within CLEARING of a lift.
func _get_benches(shaft: float) -> Array[float]:
	var places: Array[float] = []
	for z: float in [-3.9, 3.9]:
		if not absf(shaft - z) < CLEARING:
			places.append(z)
	return places


func _get_seats() -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for car in MetroTrain.CARS:
		var ahead := (0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING
		for bench in _get_benches(ahead - shaft_at):
			for i in 4:
				for side: float in [-1.0, 1.0]:
					places.append(_slice(ahead) * Transform3D(
							Basis(Vector3.UP, -PI * 0.5 * side),
							Vector3(side * 0.34, 0.46, bench + (i - 1.5) * 0.58)))
	return places


## Columns with benches between them. Nothing stands within CLEARING of a lift, nor right
## behind the gates.
func _build_furniture(to: MassBuilder, shaft: float, is_at_gates: bool) -> void:
	for z: float in [-6.0, 6.0]:
		if not absf(shaft - z) < CLEARING * 0.6 and not (is_at_gates and z > 0.0):
			to.block(Vector3(0.5, ROOF, 0.7), Vector3(0.0, ROOF * 0.5, z), STEEL)
			to.box(Vector3(0.54, 0.5, 0.74), Vector3(0.0, 1.6, z), color.darkened(0.2))
	for bench in _get_benches(shaft):
		to.box(Vector3(0.12, 0.62, 2.5), Vector3(0.0, 0.72, bench), RUST)
		to.box(Vector3(1.1, 0.08, 2.5), Vector3(0.0, 0.42, bench), RUST)
		to.box(Vector3(0.5, 0.38, 2.3), Vector3(0.0, 0.19, bench), DARK)
		to.solid(Vector3(1.0, BENCH_SOLID, 2.5), Vector3(0.0, BENCH_SOLID * 0.5, bench))
		to.solid(Vector3(0.14, 1.0, 2.5), Vector3(0.0, 0.5, bench))
	if not absf(shaft) < CLEARING:
		# A kiosk that sells nothing at this hour.
		to.block(Vector3(0.9, 2.0, 1.4), Vector3(0.0, 1.0, 0.0), PANEL)
		for side: float in [-1.0, 1.0]:
			to.lamp(Vector3(0.04, 0.9, 1.1), Vector3(side * 0.46, 1.3, 0.0), WARM, 1.1)
			to.box(Vector3(0.05, 0.16, 1.2), Vector3(side * 0.46, 0.62, 0.0), MARK)


## A railing across the end of the platform, but for the way out.
func _build_end(to: MassBuilder, open: float, z: float) -> void:
	var wide := HALF_WIDTH - open
	for side: float in [-1.0, 1.0]:
		var x := side * (open + wide * 0.5)
		to.block(Vector3(wide, 0.35, 0.14), Vector3(x, 0.17, z), STEEL)
		to.box(Vector3(wide, 0.1, 0.16), Vector3(x, 1.12, z), MARK)
		to.pane(Vector3(wide, 0.8, 0.03), Vector3(x, 0.7, z))
		to.solid(Vector3(wide, 1.3, 0.14), Vector3(x, 0.65, z))


## One wing of every door in the glass of a side.
func _build_leaves(to: MassBuilder, side: int, way: int) -> void:
	_each_car(to, func(_car: int) -> void:
		for door in MetroCar.DOORS:
			var wide := DOOR_WIDTH * 0.5 - 0.02
			var at := Vector3(side * (SCREEN - 0.04), 0.0, door + way * DOOR_WIDTH * 0.25)
			to.pane(Vector3(0.025, DOOR_HEIGHT - 0.3, wide), at + Vector3.UP * (DOOR_HEIGHT * 0.5 + 0.1))
			to.box(Vector3(0.05, 0.22, wide), at + Vector3.UP * 0.12, STEEL)
			to.box(Vector3(0.05, 0.1, wide), at + Vector3.UP * (DOOR_HEIGHT - 0.06), STEEL)
			to.box(Vector3(0.055, DOOR_HEIGHT, 0.06), at + Vector3(0.0, DOOR_HEIGHT * 0.5, -way * (wide * 0.5 - 0.03)), MARK))


func _build_shutters(to: MassBuilder, side: int) -> void:
	_each_car(to, func(_car: int) -> void:
		for door in MetroCar.DOORS:
			to.solid(Vector3(0.2, DOOR_HEIGHT, DOOR_WIDTH), Vector3(side * SCREEN, DOOR_HEIGHT * 0.5, door)))


func _add_lights() -> void:
	for car in MetroTrain.CARS:
		var light := OmniLight3D.new()
		light.transform = _slice((0.5 * (MetroTrain.CARS - 1) - car) * MetroTrain.SPACING)
		light.position.y = ROOF - 0.6
		light.light_color = WARM
		light.light_energy = 2.8
		light.omni_range = 14.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 70.0
		light.distance_fade_length = 20.0
		add_child(light)


func _add_signs() -> void:
	for side: int in [-1, 1]:
		for ahead: float in [-22.0, 22.0]:
			for face: float in [-1.0, 1.0]:
				var name_label := _add_label(title, 0.0052, WARM)
				name_label.transform = _slice(ahead) * Transform3D(
						Basis(Vector3.UP, 0.0 if face > 0.0 else PI), Vector3(side * 1.9, 3.65, face * 0.02))
		var board := _add_label("", 0.0042, MARK)
		board.transform = _slice(0.0) * Transform3D(
				Basis(Vector3.UP, -PI * 0.5 * side), Vector3(side * (SCREEN - 0.3), 3.0, 0.0))
		_boards[side] = board


	## Over the way out, for whoever looks for the station from below.
	var front := _add_label("%s\n%s" % [line_title, title], 0.016, WARM)
	front.visibility_range_end = SIGN_RANGE * 4.0
	front.transform = _slice(-HALF_LENGTH - 0.12) * Transform3D(Basis.IDENTITY, Vector3(0.0, ROOF + 2.0, 0.0))


func _add_label(text: String, pixel: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = tint
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = SIGN_RANGE
	add_child(label)
	return label

# =============================================================================
# tube_station.gd — TubeStation: where one gets into a tube.
#
# A platform with a gate on it: a drum of glass a pod comes into (TubeService), with a door
# of its own and a board that says where the line goes. The tube goes up from the crown of
# the drum, or down through the floor where the line runs under the deck.
#
# The gate comes from Blender (tools/coachwork/tube.py) and follows the numbers here. The
# origin is the middle of the platform's top, the way in is at +Z.
# =============================================================================
class_name TubeStation
extends Node3D

## Half of the platform's side, metres. The planners of the decks ask as well.
const PLATFORM_HALF: float = 2.8
const SLAB: float = 0.35
const PARAPET: Vector3 = Vector3(PLATFORM_HALF * 2.0, 1.1, 0.2)
## The pod's floor stands that far over the platform: the hole in it has a lid.
const FLOOR_AT: float = 0.015
## The tube begins that high over the platform, on the crown.
const CROWN: float = 3.45
## Where it goes on below, there is a well through the platform and the deck: half of the
## square hole in them, how deep it is, and how far the four slides go that close it.
const WELL: float = 2.03
const WELL_DEPTH: float = 1.5
const CORNER: float = 2.0
const SLIDE_GOES: float = 0.55
## Of the drum: how far out its glass is and how high, and half of its way in, degrees.
const DRUM: float = 2.05
const DRUM_HEIGHT: float = 2.5
const LEAF_TURNS: float = 21.5
const DOOR_WIDTH: float = 1.55
## Nobody reads a sign from farther away, and each costs a draw call.
const SIGN_RANGE: float = 250.0
const SIGN_WIDTH: float = 3.3
## Of the outline and of what is painted, metres.
const LINES: float = 120.0
const STEP_RISE: float = 0.17
const STEP_RUN: float = 0.3
const LETTERS: Color = Color("f5f0e0")
const DARK: Color = Color("202d35")
const STEEL: Color = Color("384856")

var route_id: String = ""
var station_index: int = 0
## Where it is, what the sign calls it, which key takes one where. `board` is that for the pod.
var place: String = ""
var station_name: String = ""
var destination_hint: String = ""
var board: String = ""
var price: int = 0
var accent_color: Color = Color("e5a842")
## Along the line, metres: where it passes the stop, and where the leg meets it.
var curve_offset: float = 0.0
var join_at: float = 0.0
## From the middle of a pod that stands here to the line.
var leg: TubePath = null
## How far the platform reaches down: the slab, and on a slope the ground
## falling away under it.
var foundation_depth: float = SLAB
## Down from its front to the ground.
var steps: int = 0
## Elevated platforms only open towards a connected bridge, along local +Z.
var has_parapet: bool = false
var bridge_width: float = 0.0
## No tube goes up from it: the line is below, or ends here. And does one go down?
var has_cap: bool = false
var has_well: bool = false
## Of a pod that stands here.
var dock: Transform3D

var _leaves: Array[MeshInstance3D] = []
var _slides: Array[MeshInstance3D] = []
var _shutter: CollisionShape3D

static var _far_finish: ShaderMaterial = null


func _ready() -> void:
	dock = global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * FLOOR_AT)
	_build_platform()
	_build_gate()
	_build_walls()
	_add_sign()
	set_doors(0.0)


## 0 shut, 1 open. While the doors are shut the floor is open for a pod.
func set_doors(open: float) -> void:
	var part := smoothstep(0.0, 1.0, open)
	_leaves[0].rotation.y = -deg_to_rad(part * LEAF_TURNS)
	_leaves[1].rotation.y = deg_to_rad(part * LEAF_TURNS)
	for slide in _slides:
		slide.position = slide.basis.z * (1.0 - part) * SLIDE_GOES
	_shutter.disabled = open > TubePod.PASSABLE


func _build_platform() -> void:
	var to := MassBuilder.new()
	var side := PLATFORM_HALF * 2.0
	var middle := Vector3.DOWN * foundation_depth * 0.5
	to.solid(Vector3(side, foundation_depth, side), middle)
	if not has_well:
		to.box(Vector3(side, foundation_depth, side), middle, STEEL)
	for quarter in 4:
		var turn := Basis(Vector3.UP, TAU * quarter / 4.0)
		if has_well:
			## Round the hole, each from corner to corner of the next, and one over each corner.
			var wide := PLATFORM_HALF - WELL
			to.box(Vector3(side - wide, foundation_depth, wide),
					middle + turn * Vector3(-wide * 0.5, 0.0, PLATFORM_HALF - wide * 0.5), STEEL, turn)
			var across := turn * Basis(Vector3.UP, TAU / 8.0)
			var gap := WELL * sqrt(2.0) - CORNER
			to.box(Vector3(gap * 2.0, foundation_depth, gap),
					middle + across * Vector3(0.0, 0.0, CORNER + gap * 0.5), STEEL, across)
		to.lamp(Vector3(side - 0.3, 0.05, 0.04), turn * Vector3(0.0, -0.13, PLATFORM_HALF), accent_color, 2.4, turn)
		if has_parapet:
			_build_parapet(to, turn, quarter == 0)
	if has_parapet:
		## Nobody squeezes in between the drum and the rail.
		for x: float in [-1.0, 1.0]:
			var wing := PLATFORM_HALF - PARAPET.z - 1.06
			to.block(Vector3(wing, 0.9, 0.08), Vector3(x * (1.06 + wing * 0.5), 0.45, 2.0), DARK)
			to.lamp(Vector3(wing, 0.05, 0.1), Vector3(x * (1.06 + wing * 0.5), 0.93, 2.0), accent_color, 1.6)
	var body := StaticBody3D.new()
	body.name = "PlatformBody"
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	## NPCs walk round it (WorldNavigationSystem): its edge is a step that none
	## of them can climb.
	body.add_to_group(&"wall")
	_build_steps(to)
	to.furnish(self, body)
	add_child(body)


## A slope to walk on, steps to see.
func _build_steps(to: MassBuilder) -> void:
	if steps == 0:
		return
	var wide := bridge_width if bridge_width > 0.0 else 3.4
	for i in steps:
		var edge := Vector3(0.0, -STEP_RISE * (i + 1), PLATFORM_HALF + STEP_RUN * (i + 1))
		to.box(Vector3(wide, 0.6, STEP_RUN + 0.02), edge + Vector3(0.0, -0.3, -STEP_RUN * 0.5), STEEL)
		to.lamp(Vector3(wide - 0.2, 0.02, 0.03), edge + Vector3(0.0, 0.005, -0.03), accent_color, 1.2)
	var slope := Basis(Vector3.RIGHT, atan2(STEP_RISE, STEP_RUN))
	var long := Vector2(STEP_RISE, STEP_RUN).length() * steps
	var middle := Vector3(0.0, -STEP_RISE * steps * 0.5, PLATFORM_HALF + STEP_RUN * steps * 0.5)
	to.solid(Vector3(wide, 0.3, long + 0.3), middle + slope * Vector3(0.0, -0.15, 0.0), slope)


func _build_parapet(to: MassBuilder, turn: Basis, is_front: bool) -> void:
	var at := (PARAPET.x - PARAPET.z) * 0.5
	if not is_front or bridge_width <= 0.0:
		to.block(PARAPET, turn * Vector3(0.0, PARAPET.y * 0.5, at), DARK, turn)
		return
	var wing := (PARAPET.x - bridge_width) * 0.5
	for x: float in [-1.0, 1.0]:
		to.block(Vector3(wing, PARAPET.y, PARAPET.z), Vector3(x * (PLATFORM_HALF - wing * 0.5), PARAPET.y * 0.5, at), DARK)


func _build_gate() -> void:
	var model := TubePod.MODEL.instantiate()
	_add_part(model, "Gate")
	_leaves = [_add_part(model, "GateLeft"), _add_part(model, "GateRight")]
	if has_cap:
		_add_part(model, "Cap").visibility_range_end = 0.0
	var below: Array[MeshInstance3D] = [_add_part(model, "Well" if has_well else "Floor")]
	for quarter in (4 if has_well else 0):
		var slide := _add_part(model, "Slide")
		slide.rotation.y = TAU * quarter / 4.0
		_slides.append(slide)
	below.append_array(_slides)
	for part in below:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _far_finish == null:
		_far_finish = HoverFleet.make_outline_finish(Vector2.ZERO)
	var far := MeshInstance3D.new()
	far.name = "GateFar"
	far.mesh = (model.get_node(^"GateFar") as MeshInstance3D).mesh
	far.material_override = _far_finish
	far.set_instance_shader_parameter(&"livery", accent_color)
	far.visibility_range_begin = LINES
	add_child(far)
	model.free()

	var lamp := OmniLight3D.new()
	lamp.light_color = TubePod.WARM
	lamp.light_energy = 1.1
	lamp.omni_range = 5.0
	lamp.light_specular = 0.15
	lamp.position = Vector3(0.0, 2.35, 1.5)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 34.0
	lamp.distance_fade_length = 14.0
	add_child(lamp)


func _add_part(model: Node, title: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = (model.get_node(title) as MeshInstance3D).mesh
	HoverFleet.dress(part, accent_color, LINES, AABB())
	part.visibility_range_end = LINES
	part.layers = TubePod.OWN_LAMPS
	add_child(part)
	return part


func _build_walls() -> void:
	const SIDES: int = 16
	const THICK: float = 0.12
	var body := StaticBody3D.new()
	body.name = "GateBody"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	for i in range(1, SIDES - 1):
		var turn := Basis(Vector3.UP, TAU * (i + 0.5) / SIDES)
		_add_wall(body, Vector3(2.0 * DRUM * tan(PI / SIDES) + 0.05, DRUM_HEIGHT, THICK),
				Transform3D(turn, turn * Vector3(0.0, DRUM_HEIGHT * 0.5, DRUM)))
	for x: float in [-1.0, 1.0]:
		var jamb := Vector3(x * 0.92, DRUM_HEIGHT * 0.5, 2.03)
		_add_wall(body, Vector3(0.29, DRUM_HEIGHT, 0.62), Transform3D(Basis.IDENTITY, jamb))
	_add_wall(body, Vector3(2.12, 0.6, 0.6), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.66, 2.05)))
	_add_wall(body, Vector3(1.45, 3.0, 0.8), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, -2.34)))
	_shutter = _add_wall(body, Vector3(DOOR_WIDTH, 2.36, 0.08), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.18, 1.94)))
	add_child(body)


func _add_wall(body: StaticBody3D, size: Vector3, at: Transform3D) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = at
	body.add_child(collider)
	return collider


func _add_sign() -> void:
	var text := "%s\n%s" % [station_name, destination_hint]
	var writing := IrisAccess.make_sign(text, get_letter_size(text, SIGN_WIDTH, 0.0042), SIGN_RANGE)
	writing.name = "StationSign"
	writing.modulate = LETTERS
	writing.line_spacing = -6.0
	writing.position = Vector3(0.0, 3.0, 2.503)
	add_child(writing)
	var fare := IrisAccess.make_sign("EYE   %d" % price, 0.0016, 40.0)
	fare.modulate = IrisAccess.EYE
	fare.position = Vector3(0.0, 2.445, 2.337)
	add_child(fare)


## As big as fits on a sign (IrisAccess.make_sign), metres a pixel.
static func get_letter_size(text: String, width: float, most: float) -> float:
	var size := ThemeDB.fallback_font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, IrisAccess.LETTER_PIXELS)
	return minf(most, width / maxf(size.x, 1.0))

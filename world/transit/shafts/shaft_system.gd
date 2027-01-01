# =============================================================================
# shaft_system.gd — ShaftSystem: the lifts between the strata.
#
# Scene-scoped (WORLD_SYSTEM_SCRIPTS). Four shafts of glass go straight up from a deck in
# Doggerland to one in the Manifold and one in the Glare. In them a cabin goes from gate to
# gate: ShaftService sends one to the player, ShaftTraffic keeps the others going. What goes
# along a stratum and not up are the tubes (TubeSystem), the metro and the hovers.
#
# At Maruyama the lowest gate stands on a deck of its own (HubDeck), with the way in and out
# of the tube. At the fingers it stands on the square of their first stop, beyond the ring
# boulevard. Up in the Manifold a bridge leads from it to the square and to the lift of M3.
# =============================================================================
extends Node3D
class_name ShaftSystem

const SHADER: Shader = preload("res://vfx/shaders/pneumatic_tube.gdshader")

## Matches tools/city_generator/city_layout.gd exactly.
const SUMMIT_XZ: Vector2 = Vector2(-2.426, 37.574)
const SPOKE_COUNT: int = 6
const FINGER_REACH: Array[float] = [2700.0, 2000.0, 3400.0, 0.0, 2300.0, 4450.0]
## Of the stops along a finger, metres from Maruyama.
const STATION_FIRST_M: float = 1650.0
const STATION_STEP_M: float = 560.0

const HUB_SHAFT_XZ: Vector2 = SUMMIT_XZ + Vector2(56.0, 18.0)
## Where a finger's shaft stands against its first stop: beyond the ring boulevard, which
## the metro runs along, and beside the finger's own way.
const SHAFT_AHEAD_M: float = 14.0
const SHAFT_ASIDE_M: float = 12.0
const TRANSFER_FINGERS: Array[int] = [0, 2, 5]
## Round Maruyama, where the bridges of the Manifold end.
const MANIFOLD_RING_RADIUS: float = STATION_FIRST_M + SHAFT_AHEAD_M
## A line through the middle of a cabin runs that high over the deck it stops at.
const LINE_OVER_DECK: float = 2.5
const MANIFOLD_RING_Y: float = WorldSystems.MANIFOLD_LEVEL + LINE_OVER_DECK
const GLARE_SHAFT_TOP_Y: float = WorldSystems.GLARE_LEVEL + LINE_OVER_DECK
const BRIDGE_WIDTH: float = 4.2
## The way through its rail to the lift of the metro.
const METRO_GAP: float = 3.0
const RADIUS: float = 2.2
## So high over the deck the platform of a gate is.
const STEP: float = 0.16
const SIDES: int = 12
const RING_STEP: float = 60.0
const COLLAR_STEP: float = 28.0
const ACCENT: Color = Color(0.95, 0.44, 0.24)
const NAMES: Dictionary[int, String] = {-1: "MARUYAMA", 0: "EAST ICE", 2: "SOUTH-WEST", 5: "AXIS"}
const PLACES: Array[String] = ["GROUND", "MANIFOLD", "GLARE"]

## Of every shaft its three gates, from below.
var shafts: Array[Array] = []

var _service: ShaftService


func _ready() -> void:
	set_meta(Underfoot.META, Underfoot.METAL)
	name = "ShaftSystem"
	add_child(HubDeck.new())
	for finger: int in NAMES:
		_build_gates(finger)
	for finger in TRANSFER_FINGERS:
		_build_bridge(finger)
	_build_glass()
	_build_collars()
	_service = ShaftService.new(self)
	add_child(_service)
	add_child(ShaftTraffic.new(self, _service))
	print("[ShaftSystem] Ready: %d shafts, %d gates" % [shafts.size(), shafts.size() * PLACES.size()])


func on_world_ready(context: WorldContext) -> void:
	_service.serve(context.player as CharacterBody3D)
	add_to_group(Heard.GROUP)


## The air that stands in a shaft.
func tell(heard: Heard) -> void:
	for gates in shafts:
		for gate: ShaftGate in gates:
			heard.hum(gate.get_instance_id(), &"station", gate.global_position + Vector3.UP * 2.0)


## Of the stops along a finger over the ice, metres from Maruyama. The planner of the
## decks asks as well.
static func get_finger_stops(finger: int) -> PackedFloat32Array:
	var stops := PackedFloat32Array()
	var dist := STATION_FIRST_M
	while dist <= FINGER_REACH[finger] - 40.0:
		stops.append(dist)
		dist += STATION_STEP_M
	return stops


## Of the shaft beside a finger, or of the one at Maruyama.
static func get_place(finger: int) -> Vector2:
	if finger < 0:
		return HUB_SHAFT_XZ
	var along := Vector2.from_angle(TAU * finger / SPOKE_COUNT)
	return SUMMIT_XZ + along * (STATION_FIRST_M + SHAFT_AHEAD_M) + along.orthogonal() * SHAFT_ASIDE_M


# -- What is built ------------------------------------------------------------

func _build_gates(finger: int) -> void:
	var at := get_place(finger)
	var floors := [
		HubDeck.LEVEL if finger < 0 else WorldSystems.DECK_LEVEL + STEP,
		WorldSystems.MANIFOLD_LEVEL, WorldSystems.GLARE_LEVEL]
	var gates: Array[ShaftGate] = []
	for level in PLACES.size():
		var gate := ShaftGate.new()
		gate.name = "Gate_%s_%s" % [NAMES[finger].replace(" ", ""), PLACES[level]]
		gate.shaft = shafts.size()
		gate.level = level
		gate.price = IrisRecords.FARES.shaft
		gate.accent_color = ACCENT
		gate.place = PLACES[level]
		gate.station_name = "%s LIFT   %s" % [NAMES[finger], PLACES[level]]
		gate.board = ["F   UP TO THE GLARE", "F   UP TO THE GLARE\nSHIFT + F   DOWN", "F   DOWN TO THE GROUND"][level]
		gate.destination_hint = [
			"F  ↑ MANIFOLD, GLARE", "F  ↑ GLARE     SHIFT+F  ↓ GROUND", "F  ↓ MANIFOLD, GROUND"][level]
		gate.position = Vector3(at.x, floors[level], at.y)
		gate.has_well = level > 0
		gate.has_cap = level == PLACES.size() - 1
		gate.has_parapet = level > 0
		gate.bridge_width = BRIDGE_WIDTH if level > 0 else 0.0
		gate.rotation.y = _get_yaw(finger, level)
		add_child(gate)
		gates.append(gate)
		if level > 0:
			for side: float in [-1.0, 1.0]:
				Watchers.offer(gate, Watcher.Kind.POST if level == 1 else Watcher.Kind.REED, Transform3D(Basis.IDENTITY, Vector3(side * 1.75, 0.0, 2.95)))
	shafts.append(gates)


## To where one comes from: the deck, the bridge, the terrace.
func _get_yaw(finger: int, level: int) -> float:
	var at := get_place(finger)
	if finger < 0:
		return PI if level == 0 else atan2(SUMMIT_XZ.x - at.x, 0.0)
	var along := Vector2.from_angle(TAU * finger / SPOKE_COUNT)
	var to := -along.orthogonal()
	if level == 1:
		to = _get_landing(finger) - at
	elif level == 2:
		to = SUMMIT_XZ - at
	return atan2(to.x, to.y)


## Where the bridge from a shaft ends in the Manifold: a landing for a tube to come.
func _get_landing(finger: int) -> Vector2:
	return SUMMIT_XZ + Vector2.from_angle(TAU * finger / SPOKE_COUNT) * MANIFOLD_RING_RADIUS


## From one deck to the next, and not where the gates stand.
func _build_glass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in _get_pieces():
		var from := piece[0]
		var high := piece[1].y - from.y
		var steps := ceili(high / RING_STEP)
		for i in steps:
			for s in SIDES:
				for corner: Vector2i in [
						Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
					var a := TAU * (s + corner.x + 0.5) / SIDES
					var up := high * (i + corner.y) / steps
					st.set_uv(Vector2(float(s + corner.x) / SIDES, up))
					st.add_vertex(from + Vector3(cos(a) * RADIUS, up, sin(a) * RADIUS))
	st.generate_normals()
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = st.commit()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	glass.material_override = material
	add_child(glass)


func _get_pieces() -> Array[PackedVector3Array]:
	var pieces: Array[PackedVector3Array] = []
	for gates in shafts:
		for level in PLACES.size() - 1:
			pieces.append(PackedVector3Array([
				gates[level].position + Vector3.UP * ShaftGate.CROWN,
				gates[level + 1].position + Vector3.DOWN * ShaftGate.WELL_DEPTH]))
	return pieces


func _build_collars() -> void:
	var places: Array[Transform3D] = []
	var wide := Basis.from_scale(Vector3(RADIUS / 2.0, 1.0, RADIUS / 2.0))
	for piece in _get_pieces():
		for i in range(1, floori((piece[1].y - piece[0].y) / COLLAR_STEP)):
			places.append(Transform3D(wide, piece[0] + Vector3.UP * COLLAR_STEP * i))
	var model := ShaftCabin.MODEL.instantiate()
	var mesh := Copies.make_mesh((model.get_node(^"Collar") as MeshInstance3D).mesh.surface_get_arrays(0))
	model.free()
	var finish := ShaderMaterial.new()
	finish.shader = HoverFleet.FINISH
	Copies.add(self, "Collars", mesh, places, finish)


func _build_bridge(finger: int) -> void:
	var from := get_place(finger)
	var landing := ShaftGate.new()
	landing.name = "Landing_%d" % finger
	landing.is_bare = true
	landing.accent_color = ACCENT
	landing.has_parapet = true
	landing.bridge_width = BRIDGE_WIDTH
	var to := _get_landing(finger)
	landing.position = Vector3(to.x, WorldSystems.MANIFOLD_LEVEL, to.y)
	landing.rotation.y = atan2(from.x - to.x, from.y - to.y)
	add_child(landing)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.21, 0.24, 0.27)
	steel.metallic = 0.42
	steel.roughness = 0.62
	var span := from.distance_to(to) - 2.0 * ShaftGate.PLATFORM_HALF
	var middle := (from + to) * 0.5
	var body := StaticBody3D.new()
	body.name = "ManifoldBridge_F%d" % finger
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group(&"floor")
	body.transform = Transform3D(Basis(Vector3.UP, atan2(from.x - to.x, from.y - to.y)),
			Vector3(middle.x, WorldSystems.MANIFOLD_LEVEL - ShaftGate.SLAB * 0.5, middle.y))
	var box := BoxShape3D.new()
	box.size = Vector3(BRIDGE_WIDTH, ShaftGate.SLAB, span)
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	var deck := MeshInstance3D.new()
	deck.mesh = BoxMesh.new()
	(deck.mesh as BoxMesh).size = box.size
	deck.material_override = steel
	body.add_child(deck)
	var rails := SurfaceTool.new()
	## Local +X looks at the axis of the metro: there the rail leaves a way through to the
	## lift of its sky ring (HoverMetroSystem).
	var half := span * 0.5
	var gap := METRO_GAP * 0.5
	_add_rail(body, rails, -1.0, Vector2(-half, half))
	_add_rail(body, rails, 1.0, Vector2(-half, -gap))
	_add_rail(body, rails, 1.0, Vector2(gap, half))
	var guards := MeshInstance3D.new()
	guards.mesh = rails.commit()
	guards.material_override = steel
	body.add_child(guards)
	add_child(body)


func _add_rail(body: StaticBody3D, rails: SurfaceTool, side: float, from_to: Vector2) -> void:
	var long := from_to.y - from_to.x
	var middle := Vector3(side * (BRIDGE_WIDTH - 0.12) * 0.5, 0.0, (from_to.x + from_to.y) * 0.5)
	var size := Vector3(0.12, ShaftGate.PARAPET.y, long)
	var up := middle + Vector3.UP * (size.y + ShaftGate.SLAB) * 0.5
	var guard := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	guard.shape = shape
	guard.position = up
	body.add_child(guard)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.12, 0.12, long)
	for height: float in [0.08, 0.55, 1.04]:
		rails.append_from(bar, 0, Transform3D(Basis.IDENTITY, middle + Vector3.UP * (ShaftGate.SLAB * 0.5 + height)))
	var post := BoxMesh.new()
	post.size = Vector3(0.12, size.y, 0.12)
	var posts := maxi(roundi(long / 1.6), 1)
	for i in posts + 1:
		var along := lerpf(-0.49, 0.49, float(i) / posts) * long
		rails.append_from(post, 0, Transform3D(Basis.IDENTITY, up + Vector3.BACK * along))

# =============================================================================
# precinct.gd — Precinct, a WORLD_SYSTEM_SCRIPTS entry (world.gd): the cell of the BRPD on the ring of the Manifold.
#
# Who lay down where nobody may lie comes to in here (Night): a bench, three walls, and a front of light
# that is off by then. They have read him while he slept. The fine is on his eye. Whoever they were looking
# for anyway they do not keep: he is thrown down to Doggerland (BroughtIn).
#
# It stands on the deck like a stall does, where nothing else is. Two of them are always there, one that sees
# a face and one that reads an eye (PrecinctCrowd).
# =============================================================================
extends Node3D
class_name Precinct

const GROUP: StringName = &"precinct"
## Width, height and depth. The origin is on the floor in the middle, +Z out to the deck.
const SIZE: Vector3 = Vector3(4.4, 2.9, 2.5)
## The cell is that part of the width, on the left as one looks at it. The rest is theirs.
const CELL: float = 2.7
## Nothing else that stands on the deck is nearer than this.
const FREE: float = 15.0
const SEEN_FROM: float = 220.0
const WAKES_AT: Vector3 = Vector3(-0.85, 0.1, 0.1)
## Where the two stand, out on the deck.
const POSTS: Array[Vector3] = [Vector3(1.5, 0.0, 2.1), Vector3(2.7, 0.0, 2.4)]

const STEEL: Color = Color("2b333b")
const INSIDE: Color = Color("59636a")
const BRICK: Color = Color("7d1a1a")
const BAR: Color = Color("c9d3d6")

static var _built: MassBuilder = null

var _reader := IrisAccess.new()


func _ready() -> void:
	add_to_group(GROUP)


func on_world_ready(context: WorldContext) -> void:
	var ways := context.get_system(WaySystem) as WaySystem
	var place := _find_place(ways)
	global_transform = place
	_build()
	var crowd := context.get_system(CrowdSystem) as CrowdSystem
	crowd.get_promenade(global_position).go_round(global_transform * Vector3(0.0, 0.0, SIZE.z * 0.5))
	crowd.add_venue(PrecinctCrowd.new(crowd, self))
	print("[Precinct] On the ring of the Manifold at %s" % global_position.round())


## They have carried him there, with his eyes shut.
static func take_in(player: CharacterBody3D) -> void:
	var tree := player.get_tree()
	var records := tree.get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var who: StringName = player.get_actor_id()
	if (tree.get_first_node_in_group(OnAir.GROUP) as OnAir).get_price_on_player(WitnessReport.ObservationLevel.IRIS) > 0:
		BroughtIn.throw_down(player)
		return
	var precinct := tree.get_first_node_in_group(GROUP) as Precinct
	player.wake_at(precinct.global_transform * WAKES_AT, precinct.global_rotation.y + PI)
	records.charge_or_owe(who, IrisRecords.FARES.fine)
	precinct.say_what_it_cost()


func say_what_it_cost() -> void:
	_reader.say("SLEPT IN THE GLARE   -%d" % IrisRecords.FARES.fine, IrisAccess.BAD, 14.0)


## Along the ring, on its outer side: the first place where nothing is near.
func _find_place(ways: WaySystem) -> Transform3D:
	var ring := _get_ring()
	var others: Array[Vector3] = []
	for stall in ways.get_stalls():
		others.append(stall.global_position)
	for airway in WayMap.AIRWAYS:
		for dock in ways.get_docks(airway):
			others.append(dock.global_position)
	for side: float in [1.0, -1.0]:
		var along := 20.0
		while along < ring.get_length():
			var at := ring.place(along, side * (ring.half_width - SIZE.z * 0.5 - 0.35))
			at.basis = at.basis.rotated(Vector3.UP, -side * PI * 0.5)
			if _is_free(at, ring, others):
				return at
			along += 4.0
	push_warning("[Precinct] No free place on the ring")
	return ring.place(20.0)


func _is_free(at: Transform3D, ring: WayLine, others: Array[Vector3]) -> bool:
	for other in others:
		if other.distance_to(at.origin) < FREE:
			return false
	for way in WayMap.WAYS:
		if way != ring and absf(way.points[0].y - at.origin.y) < 30.0 and WayMap.get_room_beside(way, at.origin) < FREE:
			return false
	var plates := WayMap.get_plates(at.origin.y)
	for plate in plates.get_near(at.origin):
		if plates.get_room_beside(plate, at.origin) < 6.0:
			return false
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE.x, SIZE.y - 0.6, SIZE.z)
	query.shape = box
	query.transform = at.translated_local(Vector3.UP * (SIZE.y * 0.5 + 0.2))
	query.collision_mask = CollisionLayers.WALL
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func _get_ring() -> WayLine:
	for way in WayMap.WAYS:
		if way.is_ring and way.points[0].y > WorldSystems.STRATUM_DOGGERLAND_TOP and way.points[0].y < WorldSystems.STRATUM_MANIFOLD_TOP:
			return way
	return null


func _build() -> void:
	if _built == null:
		_built = MassBuilder.new()
		_draw(_built)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group(&"wall")
	add_child(body)
	_built.furnish(self, body).visibility_range_end = SEEN_FROM
	var title := IrisAccess.make_sign("BRPD", 0.0062, 130.0)
	title.position = Vector3(0.0, SIZE.y + 0.34, SIZE.z * 0.5 + 0.02)
	title.modulate = IrisAccess.BAD
	add_child(title)
	_reader.label = IrisAccess.make_sign("", 0.0022, 30.0)
	_reader.label.position = Vector3(-SIZE.x * 0.5 + CELL * 0.5, 1.86, -SIZE.z * 0.5 + 0.18)
	_reader.idle_text = "KEEP SEATED"
	_reader.add_child(_reader.label)
	add_child(_reader)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.85, SIZE.y - 0.35, 0.0)
	lamp.light_color = Color("dfeef0")
	lamp.light_energy = 1.1
	lamp.omni_range = 5.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 15.0
	add_child(lamp)


func _draw(made: MassBuilder) -> void:
	var half := SIZE * 0.5
	var wall_at := -half.x + CELL
	made.block(Vector3(SIZE.x, SIZE.y, 0.14), Vector3(0.0, half.y, -half.z + 0.07), STEEL)
	for x: float in [-half.x + 0.07, half.x - 0.07]:
		made.block(Vector3(0.14, SIZE.y, SIZE.z), Vector3(x, half.y, 0.0), STEEL)
	made.block(Vector3(0.12, SIZE.y, SIZE.z), Vector3(wall_at, half.y, 0.0), STEEL)
	made.box(Vector3(SIZE.x + 0.3, 0.16, SIZE.z + 0.4), Vector3(0.0, SIZE.y + 0.08, 0.05), STEEL)
	made.box(Vector3(SIZE.x + 0.32, 0.5, 0.06), Vector3(0.0, SIZE.y + 0.34, half.z - 0.02), BRICK)
	## Inside it is lighter than out on the deck, and there is nothing to look at.
	made.box(Vector3(CELL - 0.2, SIZE.y - 0.1, 0.02), Vector3(-half.x + CELL * 0.5, half.y, -half.z + 0.15), INSIDE)
	made.box(Vector3(CELL - 0.2, 0.02, SIZE.z - 0.1), Vector3(-half.x + CELL * 0.5, 0.012, 0.0), INSIDE)
	made.block(Vector3(CELL - 0.3, 0.1, 0.55), Vector3(-half.x + CELL * 0.5, 0.44, -half.z + 0.44), BAR)
	made.box(Vector3(CELL - 0.3, 0.34, 0.08), Vector3(-half.x + CELL * 0.5, 0.22, -half.z + 0.24), STEEL)
	## The front of light: its two posts, what it comes out of, and a sill.
	for x: float in [-half.x + 0.2, wall_at - 0.13]:
		made.box(Vector3(0.1, SIZE.y - 0.3, 0.14), Vector3(x, half.y - 0.15, half.z - 0.07), BAR)
		made.lamp(Vector3(0.03, SIZE.y - 0.6, 0.03), Vector3(x + (0.065 if x < 0.0 else -0.065), half.y - 0.1, half.z - 0.07), IrisAccess.BAD, 1.6)
	made.box(Vector3(CELL - 0.2, 0.04, 0.16), Vector3(-half.x + CELL * 0.5, 0.02, half.z - 0.07), BAR)
	## Their side of it: a counter, and a screen nobody else can read.
	var theirs := (wall_at + half.x) * 0.5
	made.block(Vector3(half.x - wall_at - 0.2, 1.05, 0.4), Vector3(theirs, 0.525, half.z - 0.3), BRICK)
	made.box(Vector3(half.x - wall_at - 0.1, 0.05, 0.5), Vector3(theirs, 1.07, half.z - 0.3), BAR)
	made.lamp(Vector3(0.7, 0.4, 0.03), Vector3(theirs, 1.75, -half.z + 0.16), IrisAccess.EYE, 1.2)
	made.lamp(Vector3(CELL - 0.6, 0.03, 0.06), Vector3(-half.x + CELL * 0.5, SIZE.y - 0.08, 0.0), Color("eef6f6"), 1.8)

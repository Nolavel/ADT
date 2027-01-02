# =============================================================================
# glare_hall.gd — GlareHall: what a glass hall on a horseshoe sells (HorseshoeBuilder draws it).
#
# Above the clouds nobody queues and nobody asks. One sits down, and something has read who
# it was: to the hungry a dinner is brought, in an armchair the hour goes by in silence. At
# the long counter one can stand and have a cup. Whoever cannot pay is let up again.
#
# The origin is the floor of the hall, +Z towards the deck.
# =============================================================================
extends Node3D
class_name GlareHall

## Of its two looks: tables, or a counter and armchairs.
enum Look { TABLES, COUNTER }

const TABLE_TOP: float = 0.8
const CHAIR_FROM_TABLE: float = 1.15
const SEAT: float = 0.46
## Where the two doorways are, see HorseshoeBuilder.HALL_WAYS_IN.
const WAYS_IN: Array[float] = [-6.0, 6.0]
## The front edge of the counter.
const COUNTER_AT: float = -1.5
const CUPS_AT: Array[float] = [-6.0, 1.0]
const SOFAS: Array[Vector3] = [Vector3(8.6, 0.0, -2.7), Vector3(11.2, 0.0, -2.7)]
## After somebody has sat down, seconds: until it is read, and until they are asked to go.
const READS_AFTER: float = 1.3
const LETS_UP_AFTER: float = 2.4
## Seconds nobody gets in or out once somebody has been struck there: so long it takes them to come.
const SHUT_FOR: int = 14
## Half its length, how deep it goes back, and how high it is.
const INSIDE: Vector3 = Vector3(13.6, 6.0, 4.8)

var look: Look
var seats := Seats.new()

var _reader := IrisAccess.new()
var _dish: Node3D
var _veils: Array[Veil] = []
var _is_shut: bool = false

static var _dish_built: MassBuilder = null


func _init(of_look: Look) -> void:
	look = of_look
	name = "Hall"
	seats.height = SEAT
	if look == Look.TABLES:
		for table in get_tables():
			for side: float in [-1.0, 1.0]:
				seats.places.append(Transform3D(Basis(Vector3.UP, side * PI * 0.5), table + Vector3(side * CHAIR_FROM_TABLE, SEAT, 0.0)))
		seats.beside = Vector3(0.95, 0.0, 0.0)
		seats.other_side = Vector3(-0.95, 0.0, 0.0)
		seats.caption = Service.get_caption(Service.Kind.DINNER)
	else:
		for sofa in SOFAS:
			for side: float in [-1.0, 1.0]:
				seats.places.append(Transform3D(Basis(Vector3.UP, PI), sofa + Vector3(side * 0.6, SEAT, 0.1)))
		seats.beside = Vector3(0.0, 0.0, -0.85)
		seats.caption = Service.get_caption(Service.Kind.QUIET_HOUR)


## The middles of the tables on the floor.
static func get_tables() -> Array[Vector3]:
	var tables: Array[Vector3] = []
	for i in 6:
		tables.append(Vector3((i - 2.5) * 4.2, 0.0, -1.5 + 0.9 * (i % 2)))
	return tables


func _ready() -> void:
	add_child(seats)
	for x in WAYS_IN:
		var veil := Veil.new()
		veil.position = Vector3(x, 0.0, HorseshoeBuilder.HALL_FRONT)
		add_child(veil)
		_veils.append(veil)
	AirScreens.offer(self, Vector3(0.0, 3.7, -4.1), 1.7)
	for x: float in [-6.4, 6.4]:
		Watchers.offer(self, Watcher.Kind.BLOOM, Transform3D(Basis.from_scale(Vector3.ONE * 1.9), Vector3(x, 5.86, -0.4)))
	seats.taken.connect(_on_taken)
	_reader.label = IrisAccess.make_sign("", 0.0014, 14.0)
	_reader.label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_reader.add_child(_reader.label)
	add_child(_reader)
	if look == Look.TABLES:
		if _dish_built == null:
			_dish_built = MassBuilder.new()
			_dish_built.box(Vector3(0.34, 0.02, 0.34), Vector3(0.0, 0.01, 0.0), Color("f4f6f7"))
			_dish_built.box(Vector3(0.16, 0.05, 0.12), Vector3(0.0, 0.045, 0.0), Color("b5533c"))
			_dish_built.box(Vector3(0.07, 0.03, 0.14), Vector3(0.09, 0.035, 0.04), Color("5d7f4a"))
			_dish_built.box(Vector3(0.06, 0.16, 0.06), Vector3(0.24, 0.08, -0.06), Color("cfe4ea"))
		_dish = Node3D.new()
		seats.left.connect(func(_place: int, _body: CharacterBody3D) -> void: _dish.hide())
		_dish_built.furnish(_dish)
		_dish.hide()
		add_child(_dish)
		return
	for x in CUPS_AT:
		var spot := HoldSpot.new()
		spot.position = Vector3(x, 1.05, COUNTER_AT)
		spot.reach = 1.4
		spot.hold_time = 0.6
		spot.prompt_label = Service.get_caption(Service.Kind.WHITE_TEA)
		spot.align_stand_offset = Vector3(0.0, 0.0, 0.62)
		spot.play_gesture_on_use = true
		spot.is_wanted = func() -> bool: return Service.is_wanted(Service.Kind.WHITE_TEA, get_tree().get_first_node_in_group(&"player"))
		spot.used.connect(func(player: CharacterBody3D) -> void: _sell(Service.Kind.WHITE_TEA, player, spot.position + Vector3(0.0, 0.5, -0.2)))
		add_child(spot)


## Uproar. The veils are walls until they are there. Whoever began it and is still inside goes along.
func shut_in(is_his: bool) -> void:
	if _is_shut:
		return
	_is_shut = true
	for veil in _veils:
		veil.bar(true)
	for left in range(SHUT_FOR, 0, -1):
		for veil in _veils:
			veil.say("BRPD  %d" % left)
		await get_tree().create_timer(1.0, false).timeout
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if player != null and is_his and _has_inside(player) and not player.is_dead():
		Blackout.begin(player, BroughtIn.STAYS_SHUT, Precinct.take_in.bind(player, "STRUCK SOMEBODY IN THE GLARE"))
		await get_tree().create_timer(Blackout.CLOSES + 0.5, false).timeout
	for veil in _veils:
		veil.bar(false)
	_is_shut = false


func _has_inside(player: CharacterBody3D) -> bool:
	var at := global_transform.affine_inverse() * player.global_position
	return absf(at.x) < INSIDE.x and at.y > -1.0 and at.y < INSIDE.y and at.z < HorseshoeBuilder.HALL_FRONT and at.z > -INSIDE.z


func _on_taken(place: int, body: CharacterBody3D) -> void:
	if not body.is_in_group(&"player"):
		return
	await get_tree().create_timer(READS_AFTER).timeout
	if seats.get_sitter(place) != body:
		return
	var at := seats.places[place]
	var kind := Service.Kind.DINNER if look == Look.TABLES else Service.Kind.QUIET_HOUR
	## Full, or wide awake: then one may just sit there and look out.
	if not Service.is_wanted(kind, body) or kind == Service.Kind.QUIET_HOUR and (not Night.is_possible() or Night.is_kept_awake(body)):
		return
	if _sell(kind, body, at * Vector3(0.0, 0.75, -0.9)):
		if look == Look.TABLES:
			_dish.position = at * Vector3(0.0, TABLE_TOP + 0.04 - SEAT, -CHAIR_FROM_TABLE + 0.45)
			_dish.show()
		return
	await get_tree().create_timer(LETS_UP_AFTER).timeout
	if seats.get_sitter(place) == body:
		Sitting.of(body).stand()


func _sell(kind: Service.Kind, player: CharacterBody3D, says_at: Vector3) -> bool:
	_reader.price = Service.get_price(kind)
	_reader.label.position = says_at
	if (player.get_node(^"WoundsComponent") as WoundsComponent).is_bloody():
		_reader.say("NOT LIKE THAT", IrisAccess.BAD)
		return false
	if _reader.read(player) != IrisRecords.Answer.PASS:
		return false
	Service.give(kind, player)
	return true

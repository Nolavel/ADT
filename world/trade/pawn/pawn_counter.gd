# =============================================================================
# pawn_counter.gd — PawnCounter: what stands before a front of the Manifold that says PAWN.
#
# Five hooks on the wall and nobody behind them. Each says what one may leave there and what one gets for
# it, or what it costs to have it back. They ask nothing: not about blood and not whose face that is.
# ShopCounters puts it where the player is. The origin is the foot of the front, +Z out of the wall.
# =============================================================================
extends Node3D
class_name PawnCounter

const APART: float = 0.62
const HIGH: float = 1.42
const OUT: float = 0.17
const PLATE: Vector3 = Vector3(0.48, 0.30, 0.05)
const DARK: Color = Color("2a1420")
const PARTS: int = 5
const LOOK_TICKS: int = 3

var _pledges: PledgesComponent = null
var _reader := IrisAccess.new()
var _titles: Array[Label3D] = []
var _sums: Array[Label3D] = []
var _spot := HoldSpot.new()
var _at: PledgesComponent.Part = PledgesComponent.Part.RUN
var _says: String = ""

static var _built: MassBuilder = null


func _ready() -> void:
	if _built == null:
		_built = MassBuilder.new()
		for i in PARTS:
			_built.box(PLATE, _get_hook(i), DARK)
			_built.lamp(Vector3(PLATE.x, 0.018, 0.02), _get_hook(i) + Vector3(0.0, -PLATE.y * 0.5, 0.03), PledgeBuyer.PINK, 3.0)
	_built.furnish(self)
	for i in PARTS:
		_titles.append(_write(i, 0.065, 0.00105))
		_sums.append(_write(i, -0.055, 0.0014))
	_reader.scanner_offset = Vector3(0.0, HIGH + 0.42, OUT + 0.02)
	_reader.idle_color = PledgeBuyer.PINK
	_reader.label = IrisAccess.make_sign("", 0.0018, 30.0)
	_reader.label.position = Vector3(0.0, HIGH + 0.34, OUT + 0.02)
	_reader.add_child(_reader.label)
	add_child(_reader)
	_spot.reach = 1.15
	_spot.hold_time = 1.2
	_spot.align_stand_offset = Vector3(0.0, 0.0, 0.66)
	_spot.play_gesture_on_use = true
	_spot.is_wanted = _is_asked
	_spot.used.connect(_on_used)
	add_child(_spot)
	close()


func open(foot: Transform3D, player: Node3D) -> void:
	global_transform = foot
	_pledges = player.get_node(^"PledgesComponent") as PledgesComponent
	if not _pledges.changed.is_connected(_price):
		_pledges.changed.connect(_price)
	_price()
	_reader.rest()
	process_mode = Node.PROCESS_MODE_INHERIT
	show()


func close() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED


static func _get_hook(i: int) -> Vector3:
	return Vector3((i - (PARTS - 1) * 0.5) * APART, HIGH, OUT)


func _write(i: int, y: float, pixel: float) -> Label3D:
	var line := IrisAccess.make_sign("", pixel, 24.0)
	line.position = _get_hook(i) + Vector3(0.0, y, PLATE.z * 0.5 + 0.004)
	add_child(line)
	return line


func _price() -> void:
	for i in PARTS:
		var part := i as PledgesComponent.Part
		_titles[i].text = PledgesComponent.TITLES[i]
		if _pledges.is_sold(part):
			_sums[i].text = "SOLD"
		elif _pledges.is_gone(part):
			_sums[i].text = "-%d" % PledgesComponent.get_ransom(part)
		else:
			_sums[i].text = "+%d" % PledgesComponent.get_price(part)
		_sums[i].modulate = PledgeBuyer.PINK if _pledges.is_gone(part) else IrisAccess.GOOD
		_titles[i].modulate = PledgeBuyer.PINK


## The hook he stands before. The spot goes along with him.
func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % LOOK_TICKS != 0 or Sweep.is_going_on():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var x := (global_transform.affine_inverse() * player.global_position).x
	_at = clampi(roundi(x / APART + (PARTS - 1) * 0.5), 0, PARTS - 1) as PledgesComponent.Part
	_spot.position = Vector3(_get_hook(_at).x, 1.05, OUT + 0.1)
	_says = "%s  %s" % ["TAKE BACK" if _pledges.is_gone(_at) else "LEAVE", PledgesComponent.TITLES[_at]]


## Another hook is another question: the prompt is taken away for a moment and asked anew.
func _is_asked() -> bool:
	if _pledges == null or _pledges.is_sold(_at) or Sweep.is_going_on():
		return false
	var is_same := _spot.prompt_label == _says
	_spot.prompt_label = _says
	return is_same


func _on_used(player: CharacterBody3D) -> void:
	var part := _at
	var records := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var who: StringName = player.get_actor_id()
	if not _pledges.is_gone(part):
		records.note_reading(who, global_position)
		if records.refuses(who):
			_reader.say("EYE SHUT", IrisAccess.BAD)
			_reader.trigger_scan(player, IrisAccess.BAD)
			return
		if Sweep.begin(player, PledgeBuyer.PINK, _pledges.pawn.bind(part)):
			records.pay_in(who, PledgesComponent.get_price(part))
			_reader.say("+%d" % PledgesComponent.get_price(part), IrisAccess.GOOD)
			_reader.trigger_scan(player)
		return
	_reader.price = PledgesComponent.get_ransom(part)
	if _reader.read(player) == IrisRecords.Answer.PASS:
		Sweep.begin(player, PledgeBuyer.PINK, _pledges.give_back.bind(part))

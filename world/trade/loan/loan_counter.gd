# =============================================================================
# loan_counter.gd — LoanCounter: what stands before a front of the Manifold that says LOANS or PAY LATER.
#
# A smile on the wall and nobody behind it. LOANS puts tokens on the eye. PAY LATER gives the body what it needs most
# and writes it down. Both want half as much again back, and until then half of all he gets
# (IrisRecords.lend()). Whoever owes can pay here what he has.
# ShopCounters puts it where the player is. The origin is the foot of the front, +Z out of the wall.
# =============================================================================
extends Node3D
class_name LoanCounter

const SHADER: Shader = preload("res://vfx/shaders/smile_sign.gdshader")
const SIGN: Vector2 = Vector2(1.5, 0.68)
const SIGN_AT: Vector3 = Vector3(0.0, 1.78, 0.19)
const PLATE: Vector3 = Vector3(1.62, 1.16, 0.06)
const DARK: Color = Color("1c0d15")
const LOOK_TICKS: int = 6
const ASK_PLATE: Vector3 = Vector3(0.84, 0.17, 0.05)
const ASK_PLATE_AT: Vector3 = Vector3(0.39, 0.84, 0.15)
## Beside the smile: whom it has trouble with.
const WHO_ELSE: Vector3 = Vector3(0.75, 1.05, 0.28)
## It opens its mouth for whoever comes as near as that.
const NEAR: float = 4.5
## What PAY LATER has, the worst need first.
const SELLS: Array[Service.Kind] = [Service.Kind.MEND, Service.Kind.BROTH, Service.Kind.HEAT, Service.Kind.TEA, Service.Kind.CLEAN]

var is_later: bool = false

var _player: CharacterBody3D = null
var _records: IrisRecords = null
var _reader := IrisAccess.new()
var _spot := HoldSpot.new()
var _asks := HoldSpot.new()
var _tips: Tips = null
var _mouth := MeshInstance3D.new()
var _terms: Label3D = null
var _says: String = ""
var _open: float = 0.1

static var _built: MassBuilder = null


func _ready() -> void:
	if _built == null:
		_built = MassBuilder.new()
		_built.box(PLATE, Vector3(0.0, 1.55, 0.15), DARK)
		_built.box(ASK_PLATE, ASK_PLATE_AT, PledgeBuyer.PINK.darkened(0.55))
		for side: float in [-1.0, 1.0]:
			_built.lamp(Vector3(0.022, PLATE.y, 0.03), Vector3(side * PLATE.x * 0.5, 1.55, 0.17), PledgeBuyer.PINK, 3.0)
	_built.furnish(self)
	var quad := QuadMesh.new()
	quad.size = SIGN
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"ratio", SIGN.x / SIGN.y)
	quad.material = material
	_mouth.mesh = quad
	_mouth.position = SIGN_AT
	_mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mouth)
	_terms = IrisAccess.make_sign("", 0.00095, 24.0)
	_terms.position = Vector3(0.0, 1.10, 0.186)
	_terms.modulate = Color(1.0, 0.62, 0.80)
	add_child(_terms)
	_reader.scanner_offset = SIGN_AT + Vector3(0.0, -0.06, 0.02)
	_reader.idle_color = PledgeBuyer.PINK
	_reader.label = IrisAccess.make_sign("", 0.0019, 30.0)
	_reader.label.position = Vector3(0.0, 1.27, 0.186)
	_reader.add_child(_reader.label)
	add_child(_reader)
	_spot.position = Vector3(-0.35, 1.05, 0.28)
	_spot.reach = 1.0
	_spot.hold_time = 1.2
	_spot.align_stand_offset = Vector3(0.35, 0.0, 0.66)
	_spot.play_gesture_on_use = true
	_spot.is_wanted = _is_asked
	_spot.used.connect(_on_used)
	add_child(_spot)
	var who := IrisAccess.make_sign("WHO ELSE IS LATE", 0.0011, 26.0)
	who.position = ASK_PLATE_AT + Vector3(0.0, 0.0, 0.035)
	add_child(who)
	_asks.position = WHO_ELSE
	_asks.reach = 0.8
	_asks.hold_time = 0.9
	_asks.prompt_label = "WHO ELSE IS LATE"
	_asks.play_gesture_on_use = true
	_asks.is_wanted = func() -> bool: return _tips.may_ask_lenders() and not Sweep.is_going_on()
	_asks.used.connect(_on_asked)
	add_child(_asks)
	close()


func open(foot: Transform3D, player: Node3D, of_later: bool) -> void:
	global_transform = foot
	_player = player as CharacterBody3D
	_records = get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	_tips = get_tree().get_first_node_in_group(Tips.GROUP) as Tips
	is_later = of_later
	_open = 0.1
	_price()
	process_mode = Node.PROCESS_MODE_INHERIT
	show()


func close() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED


static func get_back(price: int) -> int:
	return ceili(price * IrisRecords.FARES.loan_back)


## What his body needs and they may still write down, or -1.
func _get_need() -> int:
	for kind in SELLS:
		if Service.is_wanted(kind, _player) and _records.get_lent(_get_who()) + get_back(Service.get_price(kind)) <= IrisRecords.FARES.loan_most:
			return kind
	return -1


func _get_who() -> StringName:
	return _player.get_actor_id()


## Whoever is late, or owes LOANS already, is only asked for money.
func _wants_money() -> bool:
	var lent := _records.get_lent(_get_who())
	return lent > 0 and (not is_later or _records.is_late(_get_who()) or _get_need() < 0)


func _price() -> void:
	var lent := _records.get_lent(_get_who())
	var need := _get_need() if is_later else -1
	_reader.idle_text = ("YOU OWE %d" % lent) if lent > 0 else "+%d" % IrisRecords.FARES.loan if not is_later else "NOW"
	_terms.text = "HALF OF ALL YOU GET IS OURS" if lent > 0 else "GIVE BACK %d" % get_back(IrisRecords.FARES.loan) if not is_later else "WHATEVER YOU NEED"
	if _wants_money():
		_says = "PAY BACK  %d" % mini(lent, _records.get_credit(_get_who()))
	elif is_later:
		_says = "" if need < 0 else "%s NOW  %d LATER" % [Service.TITLES[need], get_back(Service.get_price(need))]
	else:
		_says = "TAKE %d  GIVE BACK %d" % [IrisRecords.FARES.loan, get_back(IrisRecords.FARES.loan)]
	_reader.rest()


func _physics_process(delta: float) -> void:
	var is_near := _player.global_position.distance_to(global_position) < NEAR
	_open = move_toward(_open, 0.62 if is_near else 0.1, delta * 0.9)
	_mouth.set_instance_shader_parameter(&"open", _open)
	if Engine.get_physics_frames() % LOOK_TICKS == 0 and is_near and not Sweep.is_going_on() and not _reader.is_processing():
		_price()


## Another offer is another question: the prompt is taken away for a moment and asked anew.
func _is_asked() -> bool:
	if _says.is_empty() or Sweep.is_going_on() or _wants_money() and _records.get_credit(_get_who()) == 0:
		return false
	var is_same := _spot.prompt_label == _says
	_spot.prompt_label = _says
	return is_same


func _on_used(player: CharacterBody3D) -> void:
	var who := _get_who()
	_records.note_reading(who, global_position)
	if _records.refuses(who):
		_say("EYE SHUT", player, IrisAccess.BAD)
		return
	if _wants_money():
		var left := _records.pay_back(who)
		_say("%d TO GO" % left if left > 0 else "FREE", player)
		return
	if not is_later:
		if Sweep.begin(player, PledgeBuyer.PINK, _records.lend.bind(who, IrisRecords.FARES.loan, get_back(IrisRecords.FARES.loan))):
			_say("+%d" % IrisRecords.FARES.loan, player)
			SoundSystems.play_at(&"lender_jingle", global_position + Vector3.UP * 1.7)
		return
	var need := _get_need()
	if need < 0:
		return
	_records.lend(who, 0, get_back(Service.get_price(need)))
	_say("LATER", player)
	SoundSystems.play_at(&"lender_jingle", global_position + Vector3.UP * 1.7)
	Service.give(need as Service.Kind, player)


## The name of somebody else, and where they live. They read his eye for it like any other.
func _on_asked(player: CharacterBody3D) -> void:
	_records.note_reading(_get_who(), global_position)
	if _records.refuses(_get_who()):
		_say("EYE SHUT", player, IrisAccess.BAD)
		return
	_tips.ask_lenders(global_position)
	_say("HE IS", player)
	SoundSystems.play_at(&"lender_jingle", global_position + Vector3.UP * 1.7)


func _say(what: String, player: CharacterBody3D, color: Color = IrisAccess.GOOD) -> void:
	_reader.say(what, color)
	_reader.trigger_scan(player, color)

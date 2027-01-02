# =============================================================================
# iris_access.gd — IrisAccess: something in the city that reads eyes and wants paying.
#
# A gate, the door of a bus, a tube, a car. Looking is all it takes: whoever passes is
# read, charged and written down without being asked. The answer stands on its own sign,
# and that is the only place where the player learns how they stand (IrisRecords).
#
# People of the crowd have no account. For them it only lights up.
# =============================================================================
extends Node3D
class_name IrisAccess

const EYE: Color = Color("8ce5df")
const BRASS: Color = Color("edac45")
const GOOD: Color = Color("7fe08a")
const BAD: Color = Color("ff5a3c")
## Seconds an answer stays up.
const SHOWN_FOR: float = 2.8
## The letters of a sign are drawn at that size and made as big as they should be.
const LETTER_PIXELS: int = 72

var price: int = 0
## It lets a shut eye pass, for nothing, and says where it is (EyeLog).
var tells: bool = false
## What the sign says while nobody is being read.
var idle_text: String = ""
var idle_color: Color = EYE
## Both optional: whatever it is mounted on may have a sign of its own.
var label: Label3D = null
var lamp: GeometryInstance3D = null
## Local position of the physical optical scanner lens on this IrisAccess node.
## If left ZERO and `label` exists, falls back to `label.position`.
var scanner_offset: Vector3 = Vector3.ZERO

var _shown: float = 0.0
var _scan_system: IrisScanEffectSystem = null

static var _lights: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	rest()


func _process(delta: float) -> void:
	_shown -= delta
	if _shown <= 0.0:
		rest()


## Reads whoever has an account and takes the price.
func read(body: Node3D) -> IrisRecords.Answer:
	var records := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	var identity: StringName = body.get_actor_id()
	records.note_reading(identity, global_position)
	if tells and records.is_shut(identity):
		records.tip_off(identity, global_position)
		say("PASS", GOOD)
		trigger_scan(body, GOOD)
		return IrisRecords.Answer.PASS
	var before := records.get_credit(identity)
	var answer := records.charge(identity, price)
	match answer:
		IrisRecords.Answer.PASS:
			var left := records.get_credit(identity)
			say("-%d   %d LEFT" % [before - left, left], GOOD)
			trigger_scan(body, GOOD)
		IrisRecords.Answer.NO_CREDIT:
			say("NO TOKENS", BAD)
			trigger_scan(body, BAD)
		IrisRecords.Answer.OWES:
			say("OWES %d" % records.get_owed(identity), BAD)
			trigger_scan(body, BAD)
		IrisRecords.Answer.SHUT:
			say("EYE SHUT", BAD)
			trigger_scan(body, BAD)
	return answer


## Down is for nothing, and for everybody. It has seen who it was all the same.
func see_off(body: Node3D) -> void:
	var records := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	records.note_reading(body.get_actor_id(), global_position)
	if records.is_shut(body.get_actor_id()):
		records.tip_off(body.get_actor_id(), global_position)
	say("GOOD RIDDANCE", GOOD)
	trigger_scan(body, GOOD)


## They went by without paying, and it has seen who it was.
func note_unpaid(body: Node3D) -> void:
	var records := get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords
	records.note_reading(body.get_actor_id(), global_position)
	records.note_unpaid(body.get_actor_id())
	say("UNPAID", BAD)
	trigger_scan(body, BAD)


## Somebody of the crowd. Optional `body` lets nearby passing NPCs get visibly scanned.
func wave_through(body: Node3D = null) -> void:
	say("-%d" % price, GOOD, 0.7)
	if body != null:
		trigger_scan(body, GOOD)


## Fires the 1.0 s visual optical ray from this scanner's lens to `body`'s EyeAnchor.
func trigger_scan(body: Node3D, verdict_color: Color = GOOD) -> void:
	if body == null or not is_inside_tree():
		return
	if not is_instance_valid(_scan_system):
		_scan_system = get_tree().get_first_node_in_group(IrisScanEffectSystem.GROUP_IRIS_SCAN_SYSTEM) as IrisScanEffectSystem
	if _scan_system == null:
		return
	var origin: Vector3 = scanner_offset
	if origin == Vector3.ZERO and label != null:
		origin = label.position
	_scan_system.fire(self, origin, body, verdict_color, EYE)


func say(text: String, color: Color, seconds: float = SHOWN_FOR) -> void:
	SoundSystems.play_at(&"paid" if color == GOOD else &"refused", global_position)
	_put(text, color)
	_shown = seconds
	set_process(true)


func rest() -> void:
	_put(idle_text, idle_color)
	set_process(false)


func _put(text: String, color: Color) -> void:
	if label != null:
		label.text = text
		label.modulate = color
	if lamp != null:
		lamp.material_override = get_light(color)


static func get_light(color: Color) -> StandardMaterial3D:
	if not _lights.has(color):
		var light := StandardMaterial3D.new()
		light.albedo_color = color
		light.emission_enabled = true
		light.emission = color
		light.emission_energy_multiplier = 2.4
		_lights[color] = light
	return _lights[color]


## A line of text on something, read from its +Z side.
static func make_sign(text: String, pixel: float, seen_from: float) -> Label3D:
	var writing := Label3D.new()
	writing.text = text
	writing.font_size = LETTER_PIXELS
	writing.outline_size = 0
	writing.pixel_size = pixel
	writing.double_sided = false
	writing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	writing.visibility_range_end = seen_from
	return writing

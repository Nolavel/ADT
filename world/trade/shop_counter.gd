# =============================================================================
# shop_counter.gd — ShopCounter: what makes a lit shop front of the Manifold a shop. A box that
# reads eyes beside the window, a hatch, F.
#
# The front itself is drawn with the walls (WallGrowth) and there are hundreds. ShopCounters
# has a few of these and puts them where the player is. Nobody stands behind it: this is a
# district that serves itself, so there is no cook to drive off and nothing to steal.
#
# The origin is the foot of the front, +Z out of the wall.
# =============================================================================
extends Node3D
class_name ShopCounter

const BOX_AT: Vector3 = Vector3(0.48, 1.3, 0.2)
const HATCH_AT: Vector3 = Vector3(-0.35, 1.0, 0.26)
const DARK: Color = Color("202d35")
const STEAMS: Array[Service.Kind] = [Service.Kind.BROTH, Service.Kind.TEA, Service.Kind.BATH]
## Seconds the bowl stays in the hatch.
const STANDS: float = 5.0

var kind: Service.Kind = Service.Kind.BROTH
## Under a green sign: it pays others and has nothing for the player.
var pays: bool = false

var _reader := IrisAccess.new()
var _spot := HoldSpot.new()
var _steam := Steam.new(Vector2(0.8, 0.95), 0.5, 0.42, Vector2(26.0, 44.0), Color(0.86, 0.76, 0.64))
var _bowl := Node3D.new()
var _stands: float = 0.0

static var _built: MassBuilder = null
static var _bowl_built: MassBuilder = null


func _ready() -> void:
	if _built == null:
		_built = MassBuilder.new()
		_built.box(Vector3(0.34, 0.5, 0.12), BOX_AT - Vector3(0.0, 0.0, 0.04), DARK)
		_built.lamp(Vector3(0.09, 0.09, 0.02), BOX_AT + Vector3(0.0, 0.13, 0.03), IrisAccess.EYE, 4.0)
		_built.box(Vector3(0.8, 0.05, 0.22), HATCH_AT + Vector3(0.0, -0.03, 0.0), DARK)
		_bowl_built = MassBuilder.new()
		_bowl_built.box(Vector3(0.2, 0.09, 0.2), Vector3(0.0, 0.045, 0.0), Color("c7baa1"))
		_bowl_built.lamp(Vector3(0.15, 0.01, 0.15), Vector3(0.0, 0.092, 0.0), Color("ff9a4a"), 1.2)
	_built.furnish(self)
	_bowl_built.furnish(_bowl)
	_bowl.position = HATCH_AT
	add_child(_bowl)
	_steam.position = HATCH_AT + Vector3(0.0, 0.05, 0.1)
	add_child(_steam)
	_reader.scanner_offset = BOX_AT + Vector3(0.0, 0.13, 0.05)
	_reader.idle_color = IrisAccess.EYE
	_reader.label = IrisAccess.make_sign("", 0.0011, 30.0)
	_reader.label.position = BOX_AT + Vector3(0.0, -0.06, 0.03)
	_reader.add_child(_reader.label)
	add_child(_reader)
	_spot.position = Vector3(BOX_AT.x, 1.05, 0.28)
	_spot.reach = 1.35
	_spot.hold_time = 0.7
	_spot.align_stand_offset = Vector3(0.0, 0.0, 0.62)
	_spot.play_gesture_on_use = true
	_spot.is_wanted = func() -> bool: return visible and not pays and Service.is_wanted(kind, get_tree().get_first_node_in_group(&"player"))
	_spot.used.connect(_on_used)
	add_child(_spot)
	close()


func open(foot: Transform3D, sells: Service.Kind) -> void:
	global_transform = foot
	pays = false
	kind = sells
	_steam.visible = STEAMS.has(kind)
	_reader.price = Service.get_price(kind)
	_reader.idle_text = str(_reader.price)
	_reader.idle_color = IrisAccess.EYE
	_reader.rest()
	_spot.prompt_label = Service.get_caption(kind)
	process_mode = Node.PROCESS_MODE_INHERIT
	show()


func open_pay_box(foot: Transform3D) -> void:
	global_transform = foot
	pays = true
	_steam.hide()
	_reader.idle_text = "PAY 6 14 22"
	_reader.idle_color = IrisAccess.BRASS
	_reader.rest()
	process_mode = Node.PROCESS_MODE_INHERIT
	show()


## To the eye of somebody of the shift, who has a body if they are near.
func pay_out(credit: int, to: Node3D) -> void:
	_reader.say("+%d" % credit, IrisAccess.GOOD)
	_reader.trigger_scan(to)


func close() -> void:
	hide()
	_bowl.hide()
	set_process(false)
	process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_stands -= delta
	if _stands <= 0.0:
		_bowl.hide()
		set_process(false)


func _on_used(player: CharacterBody3D) -> void:
	if kind == Service.Kind.BED and (not Night.is_possible() or Night.is_kept_awake(player)):
		_reader.say("CALM DOWN", IrisAccess.BAD)
		return
	var air := get_tree().get_first_node_in_group(OnAir.GROUP) as OnAir
	if air.get_price_on_player(WitnessReport.ObservationLevel.FACE) >= OnAir.SHOPS_REFUSE:
		_reader.say("NOT YOU", IrisAccess.BAD)
		return
	## It is open to whoever bleeds, and to nobody else who does.
	if kind != Service.Kind.MEND and kind != Service.Kind.CLEAN and (player.get_node(^"WoundsComponent") as WoundsComponent).is_bloody():
		_reader.say("NOT LIKE THAT", IrisAccess.BAD)
		return
	if _reader.read(player) != IrisRecords.Answer.PASS:
		return
	if kind == Service.Kind.BROTH or kind == Service.Kind.TEA:
		_bowl.show()
		_stands = STANDS
		set_process(true)
	Service.give(kind, player)

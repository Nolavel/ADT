# =============================================================================
# clothes_component.gd — ClothesComponent: whose clothes he has on (docs/architecture/clothes.md).
#
# Whoever lies there can be undressed, if he is a man and no machine and not of the BRPD. He wakes in what Syd had on.
# Clothes are no mask (docs/core_loop.md: no disguise): a face stays a face. They say where somebody belongs. Up there one
# looks at whoever does not, below one sees in a suit somebody who has something.
#
# Who does what about it: PriceOnHim. What it is to the cold: NeedsComponent.
# =============================================================================
extends Node
class_name ClothesComponent

signal changed()

const SLOT: StringName = &"clothes"
## His own, and his head without the hood.
const OWN: PersonLook = preload("res://data/people/man_hood.tres")
const SKIN: PersonLook = preload("res://data/people/man_denim.tres")
const HOLD: float = 1.7
## By the name of the role: the lowest and the highest stratum where nobody turns round for it. &"" are his own.
const BELONGS: Dictionary[StringName, Vector2i] = {
	&"WorkJacket": Vector2i(0, 1), &"": Vector2i(0, 1), &"Vagrant": Vector2i(0, 0), &"Thug": Vector2i(0, 0), &"Mechanic": Vector2i(0, 1), &"Commuter": Vector2i(0, 1),
	&"Cook": Vector2i(0, 1), &"Clerk": Vector2i(1, 2), &"Resident": Vector2i(1, 2),
}
## How fast one gets cold in them, against his own.
const COLD: Dictionary[StringName, float] = {
	&"WorkJacket": 0.75, &"Vagrant": 0.65, &"Mechanic": 0.8, &"Commuter": 0.9, &"Cook": 1.2, &"Clerk": 1.4, &"Resident": 1.4,
}
## So many have turned round for him, and the next one says that he is here. Then the BRPD comes for that alone (Ushers).
const STARES: int = 4
## And not before he has been there so long, hours of the city: a minute for the one who plays.
const IS_LET_BE: float = 0.2
## Hours of the city until they have got over it.
const FORGOTTEN_AFTER: float = 1.5
## Blood on the clothes of a dead man.
const FROM_THE_DEAD: float = 0.35

## Of whom they are, NPCArchetypeData.archetype_name. Empty: his own.
var role: StringName = &""

var _player: CharacterBody3D = null
var _rig: PersonRig = null
var _look: PersonLook = OWN
var _dye: PersonDye = null
var _own_dye: PersonDye = null
var _spot := HoldSpot.new()
var _body: NPCBase = null
var _starers: Dictionary[int, bool] = {}
var _stared_at: float = -INF
var _first_stared_at: float = INF
var _clock: GameClockSystem = null


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_rig = _player.get_node(^"Rig") as PersonRig
	_own_dye = _rig.dye
	_dye = _own_dye
	_spot.name = "Clothes"
	_spot.reach = SearchComponent.REACH
	_spot.hold_time = HOLD
	_spot.prompt_label = "HIS CLOTHES"
	_spot.align_face_only = true
	_spot.align_radius = 0.72
	_spot.is_wanted = func() -> bool: return _can_be_undressed(_body)
	_spot.begun.connect(func(player: CharacterBody3D) -> void:
		_body.hold_down(HOLD + 0.4)
		player.play_pickup_gesture(_spot.global_position))
	_spot.used.connect(func(_by: CharacterBody3D) -> void: take_from(_body))
	add_child(_spot)


## SearchComponent knows who lies there. The pocket comes first.
func set_body(body: NPCBase) -> void:
	_body = body
	if body != null:
		_spot.global_position = body.global_position


## Not typed: whoever lay there may be gone.
func _can_be_undressed(node: Variant) -> bool:
	if not is_instance_valid(node):
		return false
	var body := node as NPCBase
	return body.is_knocked_down() and not body.has_unsearched_pocket() and body.nature == ActorBase.Nature.HUMAN \
			and body.archetype != null and BELONGS.has(StringName(body.archetype.archetype_name)) and not body.is_undressed \
			and body.rig.look.frame == OWN.frame


func take_from(body: NPCBase) -> void:
	if not _can_be_undressed(body):
		return
	var his_look := body.archetype.get_look(body.get_who(), body.nature)
	var his_dye := body.archetype.get_dye(body.get_who())
	var wounds := _player.get_node(^"WoundsComponent") as WoundsComponent
	var was_bloody := wounds.blood
	body.is_undressed = true
	body.rig.wear(PersonOutfit.make(_look, his_look), _dye)
	body.rig.body.set_instance_shader_parameter(WoundsComponent.BLOOD, was_bloody)
	role = StringName(body.archetype.archetype_name)
	_look = his_look
	_dye = his_dye
	wounds.clean()
	if body.is_dead():
		wounds.soak(FROM_THE_DEAD)
	_put_on()
	_player.finish_search(body.global_position, 1)


## Only the two standard outfits have a pack representation. Never discard a borrowed look.
func exchange(item: ItemResource, pack: InventoryComponent) -> bool:
	if not can_exchange(item):
		return false
	var jacket := item.id == &"work_jacket"
	var previous := ItemCatalog.get_item(&"hoodie" if jacket else &"work_jacket")
	if not pack.try_add(previous):
		return false
	role = &"WorkJacket" if jacket else &""
	_look = preload("res://data/people/man_jacket.tres") if jacket else OWN
	_dye = _own_dye
	_put_on()
	return true


func can_exchange(item: ItemResource) -> bool:
	return (role == &"" and item.id == &"work_jacket") or (role == &"WorkJacket" and item.id == &"hoodie")


func _put_on() -> void:
	_starers.clear()
	_rig.wear(OWN if _look == OWN else PersonOutfit.make(_look, SKIN), _dye)
	changed.emit()


## For AppearanceSignature.worn: these and no others, or nothing for his own.
func get_id() -> StringName:
	return &"" if role == &"" else StringName("%s %s" % [_look.resource_path.get_file().get_basename(), _dye.upper.to_html(false)])


func get_cold() -> float:
	return COLD.get(role, 1.0)


# -- Where he belongs -----------------------------------------------------

## Above 0: so many strata higher than these clothes. Below 0: they are too good for the place.
func get_misfit() -> int:
	var fits := BELONGS[role]
	var stratum: int = WorldSystems.get_stratum_by_height(_player.global_position.y)
	return maxi(stratum - fits.y, 0) + mini(stratum - fits.x, 0)


## Below, and dressed like somebody who has something.
func looks_rich() -> bool:
	return get_misfit() < 0


## One more has turned round for him.
func note_stare(who: Node) -> void:
	_let_it_pass()
	if _starers.is_empty():
		_first_stared_at = _clock.total_game_hours
	_stared_at = _clock.total_game_hours
	_starers[who.get_instance_id()] = true


## Enough of them have. The next one calls, and the BRPD comes for that alone.
func is_unwelcome() -> bool:
	_let_it_pass()
	return get_misfit() > 0 and _starers.size() >= STARES and _clock.total_game_hours - _first_stared_at >= IS_LET_BE


func get_stares() -> int:
	_let_it_pass()
	return _starers.size()


func _let_it_pass() -> void:
	if _clock == null:
		_clock = get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem
	if get_misfit() <= 0 or _clock.total_game_hours - _stared_at > FORGOTTEN_AFTER:
		_starers.clear()


# -- Saving, see PlayerPersistenceSystem ----------------------------------

func get_save_key() -> StringName:
	return &"clothes"


func get_save_data() -> Dictionary:
	return {
		"role": String(role), "look": _look.resource_path.get_file().get_basename(),
		"dye": [_dye.upper.to_html(false), _dye.lower.to_html(false), _dye.accent.to_html(false)],
	}


func load_save_data(data: Dictionary) -> void:
	var path := "res://data/people/%s.tres" % String(data.get("look", ""))
	role = StringName(String(data.get("role", "")))
	_look = OWN
	_dye = _own_dye
	if role == &"" or not BELONGS.has(role) or not ResourceLoader.exists(path):
		role = &""
	else:
		_look = load(path) as PersonLook
		var colours: Array = data.get("dye", [])
		_dye = PersonDye.new()
		if colours.size() == 3:
			_dye.upper = Color(String(colours[0]))
			_dye.lower = Color(String(colours[1]))
			_dye.accent = Color(String(colours[2]))
	_put_on()


## A game from before there were any: what he has on is his.
func load_missing_save_data() -> void:
	load_save_data({})

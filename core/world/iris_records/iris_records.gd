# =============================================================================
# iris_records.gd — IrisRecords: what the city holds an eye to be good for.
#
# The eye is only the key. The credit, and what somebody owes, is written down here by
# eye: another pair (NewEyes) is another account and another name. Whatever reads eyes asks
# here (IrisAccess). Nobody can look up how they stand, one finds out at the gate.
#
# Coupons are not in here. They are things in a pocket, and that is the point of them.
# Neither is the crowd: people without an id get no account (ActorBase.actor_id), so
# this holds nobody but the player and cannot grow.
# =============================================================================
extends Node
class_name IrisRecords

enum Answer { PASS, NO_CREDIT, OWES, SHUT }

## `by` is how much more or less it is than before.
signal credit_changed(identity: StringName, credit: int, by: int)
signal eye_read(eye: StringName, place: Vector3)
## The first door that did not open.
signal refused(identity: StringName)
signal eyes_changed(identity: StringName)
## What he owes the lenders has changed by so much (docs/architecture/loans.md).
signal lent_changed(identity: StringName, left: int, by: int)

## For whoever stands in the world and never gets a WorldContext.
const GROUP: StringName = &"iris_records"
const FARES: Fares = preload("res://data/fares.tres")

## By eye: what is on it, what is owed, whose name is in it, and whether anything still opens for it.
var _accounts: Dictionary[StringName, Dictionary] = {}
## Which eye somebody has in, when it is not the one they came with.
var _worn: Dictionary[StringName, StringName] = {}
## Where a shut eye went through last, and whose.
var _tip: Vector3 = Vector3.INF
var _tip_is_from: StringName = &""
var _clock: GameClockSystem = null


func _ready() -> void:
	name = "IrisRecords"
	add_to_group(GROUP)


func get_eye(identity: StringName) -> StringName:
	return _worn.get(identity, identity)


## Something has read that eye, whatever came of it.
func note_reading(identity: StringName, place: Vector3) -> void:
	eye_read.emit(get_eye(identity), place)


## The city knows whose eye that is, and what he did. Takes the eye, not who has it in.
func shut(eye: StringName) -> void:
	_get_account_of(eye)["is_shut"] = true


func is_shut(identity: StringName) -> bool:
	return _get_account(identity)["is_shut"]


## Whether they have been refused by it already, and so know it.
func knows_it_is_shut(identity: StringName) -> bool:
	return _get_account(identity)["has_been_refused"]


## A gate that lets a shut eye pass, and says where it is. Whoever stands at the other end asks with take_tip().
func tip_off(identity: StringName, place: Vector3) -> void:
	_tip = place
	_tip_is_from = get_eye(identity)


## Where a shut eye was let through, or INF. It is good for one answer.
func take_tip(identity: StringName) -> Vector3:
	var tip := get_tip(identity)
	_tip = Vector3.INF
	return tip


func get_tip(identity: StringName) -> Vector3:
	return _tip if _tip_is_from == get_eye(identity) else Vector3.INF


## Another pair of eyes: another name, and nothing on it. What is held against the old pair stays with that.
func give_new_eyes(identity: StringName) -> void:
	var had := get_credit(identity)
	var eye := StringName("%s_%d" % [identity, _accounts.size() + 1])
	var names := FARES.other_holders
	_accounts[eye] = _make_account(names[(_accounts.size() - 1) % names.size()], 0)
	_worn[identity] = eye
	_tip = Vector3.INF
	credit_changed.emit(identity, 0, -had)
	eyes_changed.emit(identity)


## The name the city reads in that eye.
func get_holder(identity: StringName) -> String:
	return _get_account(identity)["holder"]


func get_credit(identity: StringName) -> int:
	return _get_account(identity)["credit"]


func get_owed(identity: StringName) -> int:
	return _get_account(identity)["owed"]


## Whether nothing opens for that eye any more. They know it from then on.
func refuses(identity: StringName) -> bool:
	var account := _get_account(identity)
	if not account["is_shut"]:
		return false
	if not account["has_been_refused"]:
		account["has_been_refused"] = true
		refused.emit(identity)
	return true


## Takes the price, and whatever is owed along with it, or nothing at all.
func charge(identity: StringName, price: int) -> Answer:
	if refuses(identity):
		return Answer.SHUT
	var account := _get_account(identity)
	var owed: int = account["owed"]
	if account["credit"] < price + owed:
		return Answer.OWES if owed > 0 else Answer.NO_CREDIT
	account["owed"] = 0
	_change(identity, -price - owed)
	return Answer.PASS


## Takes the price, or writes it down: some things are given on credit.
func charge_or_owe(identity: StringName, price: int) -> Answer:
	var answer := charge(identity, price)
	if answer != Answer.PASS:
		_get_account(identity)["owed"] += price
	return answer


## What of it reaches them: whoever has borrowed gets a part, and the lenders the rest.
func pay_in(identity: StringName, credit: int) -> int:
	var theirs := mini(maxi(floori(credit * FARES.loan_takes), 1), get_lent(identity)) if credit > 1 else 0
	_change(identity, credit - theirs)
	if theirs > 0:
		_change_lent(identity, -theirs)
	return credit - theirs


# -- The lenders ----------------------------------------------------------
# It hangs on the eye and not on the man: with another pair nobody can ask him for it.

func get_lent(identity: StringName) -> int:
	return _get_account(identity)["lent"]


## `credit` of it now, on the eye, if any. `back` of it later.
func lend(identity: StringName, credit: int, back: int) -> void:
	var account := _get_account(identity)
	if account["lent"] == 0:
		account["lent_until"] = _get_now() + FARES.loan_for
	if credit > 0:
		_change(identity, credit)
	_change_lent(identity, back)


## As much as there is on the eye. What is left then.
func pay_back(identity: StringName) -> int:
	var sum := mini(get_lent(identity), get_credit(identity))
	if sum > 0:
		_change(identity, -sum)
		_change_lent(identity, -sum)
	return get_lent(identity)


## They count something of it as paid (Tips).
func take_off(identity: StringName, sum: int) -> void:
	_change_lent(identity, -mini(sum, get_lent(identity)))


## Hours of the city until they want it all back. Below zero he is late.
func get_hours_to_pay(identity: StringName) -> float:
	return _get_account(identity)["lent_until"] - _get_now()


func is_late(identity: StringName) -> bool:
	return get_lent(identity) > 0 and get_hours_to_pay(identity) < 0.0


func _change_lent(identity: StringName, by: int) -> void:
	var account := _get_account(identity)
	account["lent"] += by
	lent_changed.emit(identity, account["lent"], by)


func _get_now() -> float:
	if _clock == null:
		_clock = get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem
	return _clock.total_game_hours


## They were read going through without paying.
func note_unpaid(identity: StringName) -> void:
	_get_account(identity)["owed"] += FARES.fine


func _change(identity: StringName, by: int) -> void:
	var account := _get_account(identity)
	account["credit"] += by
	credit_changed.emit(identity, account["credit"], by)


func _get_account(identity: StringName) -> Dictionary:
	return _get_account_of(get_eye(identity))


func _get_account_of(eye: StringName) -> Dictionary:
	if not _accounts.has(eye):
		_accounts[eye] = _make_account(FARES.first_holder, FARES.start_credit)
	return _accounts[eye]


static func _make_account(holder: String, credit: int) -> Dictionary:
	return {"credit": credit, "owed": 0, "holder": holder, "is_shut": false, "has_been_refused": false, "lent": 0, "lent_until": 0.0}


# -- Saving, see SaveSystem -----------------------------------------------

func get_save_key() -> StringName:
	return &"iris_records"


func get_save_data() -> Dictionary:
	var accounts := {}
	for identity in _accounts:
		accounts[String(identity)] = _accounts[identity].duplicate()
	var worn := {}
	for identity in _worn:
		worn[String(identity)] = String(_worn[identity])
	return {"accounts": accounts, "worn": worn}


func load_save_data(data: Dictionary) -> void:
	_accounts.clear()
	_worn.clear()
	_tip = Vector3.INF
	var worn: Dictionary = data.get("worn", {})
	for identity: String in worn:
		_worn[StringName(identity)] = StringName(worn[identity])
	var accounts: Dictionary = data.get("accounts", {})
	for identity: String in accounts:
		_accounts[StringName(identity)] = {
			"credit": int(accounts[identity].get("credit", 0)),
			"owed": int(accounts[identity].get("owed", 0)),
			"holder": String(accounts[identity].get("holder", FARES.first_holder)),
			"is_shut": bool(accounts[identity].get("is_shut", false)),
			"has_been_refused": bool(accounts[identity].get("has_been_refused", false)),
			"lent": int(accounts[identity].get("lent", 0)),
			"lent_until": float(accounts[identity].get("lent_until", 0.0)),
		}

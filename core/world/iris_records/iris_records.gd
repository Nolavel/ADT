# =============================================================================
# iris_records.gd — IrisRecords: what the city holds an eye to be good for.
#
# The eye is only the key. The credit, and what somebody owes, is written down here by
# identity: another pair of eyes would be another account. Whatever reads eyes asks
# here (IrisAccess). Nobody can look up how they stand, one finds out at the gate.
#
# Coupons are not in here. They are things in a pocket, and that is the point of them.
# Neither is the crowd: people without an id get no account (ActorBase.actor_id), so
# this holds nobody but the player and cannot grow.
# =============================================================================
extends Node
class_name IrisRecords

enum Answer { PASS, NO_CREDIT, OWES }

## `by` is how much more or less it is than before.
signal credit_changed(identity: StringName, credit: int, by: int)

## For whoever stands in the world and never gets a WorldContext.
const GROUP: StringName = &"iris_records"
const FARES: Fares = preload("res://data/fares.tres")

## { credit, owed } by identity.
var _accounts: Dictionary[StringName, Dictionary] = {}


func _ready() -> void:
	name = "IrisRecords"
	add_to_group(GROUP)


## The name the city reads in that eye.
func get_holder(identity: StringName) -> String:
	return _get_account(identity)["holder"]


func get_credit(identity: StringName) -> int:
	return _get_account(identity)["credit"]


func get_owed(identity: StringName) -> int:
	return _get_account(identity)["owed"]


## Takes the price, and whatever is owed along with it, or nothing at all.
func charge(identity: StringName, price: int) -> Answer:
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


func pay_in(identity: StringName, credit: int) -> void:
	_change(identity, credit)


## They were read going through without paying.
func note_unpaid(identity: StringName) -> void:
	_get_account(identity)["owed"] += FARES.fine


func _change(identity: StringName, by: int) -> void:
	var account := _get_account(identity)
	account["credit"] += by
	credit_changed.emit(identity, account["credit"], by)


func _get_account(identity: StringName) -> Dictionary:
	if not _accounts.has(identity):
		_accounts[identity] = {"credit": FARES.start_credit, "owed": 0, "holder": FARES.first_holder}
	return _accounts[identity]


# -- Saving, see SaveSystem -----------------------------------------------

func get_save_key() -> StringName:
	return &"iris_records"


func get_save_data() -> Dictionary:
	var accounts := {}
	for identity in _accounts:
		accounts[String(identity)] = _accounts[identity].duplicate()
	return {"accounts": accounts}


func load_save_data(data: Dictionary) -> void:
	_accounts.clear()
	var accounts: Dictionary = data.get("accounts", {})
	for identity: String in accounts:
		_accounts[StringName(identity)] = {
			"credit": int(accounts[identity].get("credit", 0)),
			"owed": int(accounts[identity].get("owed", 0)),
			"holder": String(accounts[identity].get("holder", FARES.first_holder)),
		}

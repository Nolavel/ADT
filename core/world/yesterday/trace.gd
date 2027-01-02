# =============================================================================
# trace.gd — Trace: what has been done in one place, and how much of it is left (Yesterday).
# =============================================================================
extends RefCounted
class_name Trace

## COOK: one behind a counter has been struck. BOWL: and somebody has helped himself to what was in it. DOOR: one that
## was locked has been forced.
enum Kind { BLOW, KILLING, BOWL, COOK, DOOR }

## Of a whole one half is left after so many hours of the city. Less than that is nothing.
const HALVES_IN: float = 24.0
const NOTHING: float = 0.08

var kind: Kind
var at: Vector3
## Of a door (RoomDoor.key), or empty.
var key: String = ""
## As it was at `made`, hours of the city. From `shows_from` on the street has made something of it.
var weight: float
var made: float
var shows_from: float


func get_weight(now: float) -> float:
	return weight * pow(0.5, (now - made) / HALVES_IN)


func is_over(now: float) -> bool:
	return get_weight(now) < NOTHING


func shows(now: float) -> bool:
	return now >= shows_from


func to_save_data() -> Dictionary:
	return {"kind": int(kind), "at": [at.x, at.y, at.z], "key": key, "weight": weight, "made": made, "shows_from": shows_from}


static func from_save_data(data: Dictionary) -> Trace:
	var trace := Trace.new()
	trace.kind = int(data["kind"]) as Kind
	var where: Array = data["at"]
	trace.at = Vector3(where[0], where[1], where[2])
	trace.key = str(data.get("key", ""))
	trace.weight = float(data["weight"])
	trace.made = float(data["made"])
	trace.shows_from = float(data["shows_from"])
	return trace

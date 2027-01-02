# =============================================================================
# tip.gd — Tip: what somebody has told him: a door, and what there is to be had behind it (Tips).
# =============================================================================
extends RefCounted
class_name Tip

## Somebody at home who owes. The same, and he is out until a certain hour. Something in a drawer. Somebody who
## sits where others want to be.
enum Kind { OWES, COMES_HOME, SITS_ON, IN_THE_WAY }
## What he was not told, because nobody knew: there is a second one, there is nothing to be had and the one in
## there names another, somebody has been there before him.
enum Twist { NONE, COMPANY, NOTHING, TOO_LATE }

var kind: Kind = Kind.OWES
var twist: Twist = Twist.NONE
## Told by the lenders of the Manifold, and not in a den.
var is_from_lenders: bool = false
var door: RoomDoor = null
## The den it was told in, or null.
var teller: RoomDoor = null
## Coupons, or tokens with the lenders.
var worth: int = 0
## Hours of the city: until then it holds, and then he is at home.
var until: float = 0.0
var home_at: float = 0.0
## Which drawer.
var drawer: int = 0
## How often he has been in there already: who was let off once does not wait alone.
var tries: int = 0


func get_line(from: Vector3, now: float, hour: float) -> String:
	var what := ""
	match kind:
		Kind.OWES: what = "LATE WITH %d" % worth if is_from_lenders else "OWES %d" % worth
		Kind.COMES_HOME:
			what = "HAS %d" % worth
			if now < home_at:
				## By quarters of an hour, and rather late than early.
				var at := ceili(fposmod(hour + home_at - now, 24.0) * 4.0)
				what += "  ·  HOME AT %02d:%02d" % [at / 4 % 24, at % 4 * 15]
		Kind.SITS_ON: what = "A SEALED CASE" if door.kind == RoomKit.Kind.OFFICE else "%d IN A DRAWER" % worth
		Kind.IN_THE_WAY: what = "ONE OF THEM HAS TO GO"
	return "%s  %s  ·  %s  ·  FOR %d H" % [door.get_title(), Tip.say_where(door, from), what, maxi(ceili(until - now), 1)]


static func say_where(to: RoomDoor, from: Vector3) -> String:
	var here := WorldSystems.get_stratum_by_height(from.y)
	if to.stratum != here:
		return "IN " + (["DOGGERLAND", "THE MANIFOLD", "THE GLARE"] as Array[String])[to.stratum]
	return "%d M" % roundi(Vector2(to.place.origin.x - from.x, to.place.origin.z - from.z).length())


func to_save_data() -> Dictionary:
	return {
		"kind": int(kind), "twist": int(twist), "lenders": is_from_lenders, "door": door.key, "teller": teller.key if teller != null else "",
		"worth": worth, "until": until, "home_at": home_at, "drawer": drawer, "tries": tries,
	}


## Null when there is no such door any more.
static func from_save_data(data: Dictionary, rooms: Rooms) -> Tip:
	var tip := Tip.new()
	tip.door = rooms.find_door(str(data.get("door", "")))
	if tip.door == null:
		return null
	tip.kind = int(data.get("kind", 0)) as Kind
	tip.twist = int(data.get("twist", 0)) as Twist
	tip.is_from_lenders = bool(data.get("lenders", false))
	tip.teller = rooms.find_door(str(data.get("teller", "")))
	tip.worth = int(data.get("worth", 0))
	tip.until = float(data.get("until", 0.0))
	tip.home_at = float(data.get("home_at", 0.0))
	tip.drawer = int(data.get("drawer", 0))
	tip.tries = int(data.get("tries", 0))
	return tip

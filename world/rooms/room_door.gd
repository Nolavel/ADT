# =============================================================================
# room_door.gd — RoomDoor: one door of the city, and what is behind it. Always the same: it goes by where it is.
# =============================================================================
extends RefCounted
class_name RoomDoor

## What there is behind a door, by stratum: how many of a hundred.
const MIX: Array[Dictionary] = [
	{ RoomKit.Kind.STORES: 34, RoomKit.Kind.FLAT: 34, RoomKit.Kind.DEN: 14, RoomKit.Kind.WORKSHOP: 18 },
	{ RoomKit.Kind.STORES: 26, RoomKit.Kind.FLAT: 30, RoomKit.Kind.OFFICE: 34, RoomKit.Kind.WORKSHOP: 10 },
	{ RoomKit.Kind.STORES: 20, RoomKit.Kind.RESIDENCE: 64, RoomKit.Kind.OFFICE: 16 },
]
## At work, hours of the day.
const OPEN_HOURS: Vector2 = Vector2(8.0, 20.0)

## On the floor before the wall, +Z out of it.
var place: Transform3D
var stratum: WorldSystems.Stratum
var kind: RoomKit.Kind
var look: int
## Outlives the order of the doors: where it is, to the decimetre.
var key: String


func _init(at: Transform3D) -> void:
	place = at
	stratum = WorldSystems.get_stratum_by_height(at.origin.y)
	key = "%d_%d_%d" % [roundi(at.origin.x * 10.0), roundi(at.origin.y * 10.0), roundi(at.origin.z * 10.0)]
	var roll := posmod(hash(key), 100)
	for some: RoomKit.Kind in MIX[stratum]:
		kind = some
		roll -= MIX[stratum][some]
		if roll < 0:
			break
	look = posmod(hash(key + "look"), RoomKit.LOOKS)


## Nobody locks away what is nobody's.
func is_locked(hour: float) -> bool:
	match kind:
		RoomKit.Kind.STORES, RoomKit.Kind.DEN:
			return false
		RoomKit.Kind.WORKSHOP, RoomKit.Kind.OFFICE:
			return hour < OPEN_HOURS.x or hour >= OPEN_HOURS.y
	return true


## Whether what one takes there is somebody's.
func belongs_to_somebody() -> bool:
	return kind != RoomKit.Kind.STORES and kind != RoomKit.Kind.DEN


func get_title() -> String:
	return RoomKit.TITLES[kind]

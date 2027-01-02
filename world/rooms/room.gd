# =============================================================================
# room.gd — Room: the one room there is, behind the door he has gone through (Rooms).
#
# It hangs in nothing, a good way under the house it belongs to: so nobody out in the street hears, sees or
# minds who is in it, and nothing has to be asked. Its origin is on the sill, -Z into it.
# =============================================================================
extends Node3D
class_name Room

const SPOT_UP: float = 0.9
const FLICKERS: float = 1.72

var kind: RoomKit.Kind
var plan: RoomKit.Plan
var crowd_of_it: RoomCrowd = null
## Forced or not his: whoever is in here minds.
var is_trespass: bool = false

var _rooms: Rooms
var _door: RoomDoor
var _lights: Array[OmniLight3D] = []
var _now: float = 0.0


func _init(rooms: Rooms, door: RoomDoor) -> void:
	_rooms = rooms
	_door = door
	kind = door.kind
	plan = RoomKit.get_plan(kind, door.look)
	name = "Room"


func _ready() -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CollisionLayers.WALL | CollisionLayers.FLOOR
	body.collision_mask = 0
	add_child(body)
	plan.made.furnish(self, body)
	for at in plan.lamps:
		var light := OmniLight3D.new()
		light.position = Vector3(at.x, at.y, at.z)
		light.omni_range = at.w
		light.light_color = plan.glow
		light.light_energy = 1.5
		add_child(light)
		_lights.append(light)
	if plan.fire != Vector3.INF:
		var fire := Marker3D.new()
		fire.position = plan.fire
		fire.set_meta(Warmth.REACH, 3.2)
		fire.add_to_group(Warmth.GROUP)
		add_child(fire)
		add_child(Hum.new(&"fire", plan.fire + Vector3.UP * 0.4))
	elif kind == RoomKit.Kind.STORES or kind == RoomKit.Kind.WORKSHOP:
		add_child(Hum.new(&"vent", Vector3(1.2, 1.5, -plan.size.z + 0.4), 0.72))
	_add_spot(Vector3(0.0, SPOT_UP, -0.15), 0.95, 0.3, "OUT", func() -> bool: return true, _rooms.go_out)
	for i in plan.drawers.size():
		var at := plan.drawers[i]
		_add_spot(at.origin + Vector3.UP * SPOT_UP, 0.75, 0.7, "LOOK INSIDE", _rooms.has_something.bind(_door, i),
				func(player: CharacterBody3D) -> void: _rooms.look_inside(player, _door, i, global_transform * at))
	if plan.bed != Transform3D.IDENTITY:
		_add_spot(plan.bed.origin + Vector3(0.45, 0.5, -0.1), 0.8, 0.8, "LIE DOWN", Night.is_possible, _rooms.lie_down)


func _process(delta: float) -> void:
	_now += delta
	## One of them is always about to go, down where nobody mends it.
	if kind == RoomKit.Kind.STORES:
		var beat := sin(_now * 1.7) + sin(_now * 4.1 + 1.0)
		_lights[0].light_energy = 0.3 if beat > FLICKERS and fmod(_now, 0.14) < 0.08 else 1.5
	elif kind == RoomKit.Kind.DEN:
		_lights[0].light_energy = 1.7 + 0.35 * sin(_now * 9.0) * sin(_now * 5.3)


func has_point(at: Vector3, more: float = 0.6) -> bool:
	var inside := global_transform.affine_inverse() * at
	return absf(inside.x) < plan.size.x * 0.5 + more and inside.z < more and inside.z > -plan.size.z - more \
			and inside.y > -1.5 and inside.y < plan.size.y + more


## Just inside, facing into the room.
func get_entrance() -> Vector3:
	return global_transform * Vector3(0.0, 0.05, -0.75)


func _add_spot(at: Vector3, reach: float, hold: float, label: String, is_wanted: Callable, on_used: Callable) -> void:
	var spot := HoldSpot.new()
	spot.position = at
	spot.reach = reach
	spot.hold_time = hold
	spot.prompt_label = label
	spot.is_wanted = is_wanted
	spot.used.connect(on_used)
	add_child(spot)

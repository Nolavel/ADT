# =============================================================================
# new_eyes.gd — NewEyes: a door behind a repair dock where somebody changes eyes.
#
# Half an engineer and half a surgeon, by day on hovers. It is forbidden everywhere and done only in
# Doggerland (Stan, 2027-01-01), so nothing is written there: a small eye glows beside the door. One pays
# in coupons, sleeps, and is somebody else (IrisRecords.give_new_eyes()): another name and nothing on it.
# What people have seen of his face they still know, no knife helps against that (OnAir).
#
# Whoever comes bleeding or with a broken bone is closed up first, with the foam and the staples one has for
# hulls: it holds, it is ugly, and the blood stays on him. Nobody reads anything.
# =============================================================================
extends Node3D
class_name NewEyes

const HOURS: float = 6.0
const STAYS_SHUT: float = 2.4
const STAPLES_TAKE: float = 2.0
## As good as that one is afterwards.
const HOLDS: float = HealthComponent.BAND_IMPAIRED_RATIO
## From the middle of the doorstep, its +X to the street.
const GLOWS_AT: Vector3 = Vector3(0.05, 1.62, 0.92)
const SPOT_AT: Vector3 = Vector3(0.35, 1.0, 0.0)
const WIDE: float = 0.34
const SEEN_FROM: float = 70.0

static var _eye: ArrayMesh = null

var _says := IrisAccess.new()


func _ready() -> void:
	add_to_group(Rooms.NOT_OURS)
	name = "NewEyes"
	var glows := MeshInstance3D.new()
	glows.mesh = _get_eye()
	glows.material_override = IrisAccess.get_light(IrisAccess.EYE)
	glows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glows.visibility_range_end = SEEN_FROM
	glows.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), GLOWS_AT)
	add_child(glows)
	_says.idle_color = IrisAccess.BRASS
	_says.label = IrisAccess.make_sign("", 0.0017, 20.0)
	_says.label.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), GLOWS_AT + Vector3(0.0, -0.24, 0.0))
	_says.add_child(_says.label)
	add_child(_says)
	var spot := HoldSpot.new()
	spot.position = SPOT_AT
	spot.reach = 1.5
	spot.hold_time = 1.1
	spot.prompt_label = "NEW EYES  %d" % IrisRecords.FARES.new_eyes
	spot.align_face_only = true
	spot.align_radius = 0.7
	spot.is_wanted = func() -> bool:
		if Blackout.is_going_on():
			return false
		var player := get_tree().get_first_node_in_group(&"player")
		spot.prompt_label = "STAPLES  %d" % IrisRecords.FARES.stapled if _is_hurt(player) else "NEW EYES  %d" % IrisRecords.FARES.new_eyes
		return true
	spot.used.connect(_on_used)
	add_child(spot)


func _on_used(player: CharacterBody3D) -> void:
	var pocket := player.get_node(^"InventoryComponent") as InventoryComponent
	var has := pocket.get_count(FareGates.COUPON)
	var is_hurt := _is_hurt(player)
	var costs := IrisRecords.FARES.stapled if is_hurt else IrisRecords.FARES.new_eyes
	if has < costs:
		_says.say("%d COUPONS. YOU HAVE %d" % [costs, has], IrisAccess.BAD)
		return
	if not Blackout.begin(player, STAYS_SHUT, (_staple if is_hurt else _cut).bind(player)):
		return
	for i in costs:
		pocket.take(FareGates.COUPON)
	SoundSystems.play_at(&"doors_close", global_position)


static func _is_hurt(player: Node) -> bool:
	return (player.get_node(^"WoundsComponent") as WoundsComponent).is_hurt()


func _staple(player: CharacterBody3D) -> void:
	(player.get_node(^"WoundsComponent") as WoundsComponent).mend(HOLDS)
	_let_out(player, STAPLES_TAKE)


func _cut(player: CharacterBody3D) -> void:
	(get_tree().get_first_node_in_group(IrisRecords.GROUP) as IrisRecords).give_new_eyes(player.get_actor_id())
	(player.get_node(^"PledgesComponent") as PledgesComponent).get_new_eyes()
	_let_out(player, HOURS)


func _let_out(player: CharacterBody3D, hours: float) -> void:
	(get_tree().get_first_node_in_group(GameClockSystem.GROUP_GAME_CLOCK) as GameClockSystem).total_game_hours += hours
	## Out of the door again, his back to it.
	player.wake_at(global_transform * Vector3(0.75, 0.1, 0.0), global_basis.get_euler().y + PI * 0.5)


## Two lids and what looks out between them, read from +Z.
static func _get_eye() -> ArrayMesh:
	if _eye != null:
		return _eye
	const PARTS: int = 14
	const LID: float = 0.018
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.BACK)
	for side: float in [1.0, -1.0]:
		for i in PARTS:
			var ends: Array[Vector3] = []
			for part: float in [float(i) / PARTS, float(i + 1) / PARTS]:
				ends.append(Vector3((part - 0.5) * WIDE, side * sin(part * PI) * WIDE * 0.27, 0.0))
			_add_quad(surface, ends[0], ends[1], Vector3.UP * LID * side)
	for i in PARTS:
		var from := TAU * i / PARTS
		var to := TAU * (i + 1) / PARTS
		for corner: Vector3 in [Vector3.ZERO, Vector3(cos(to), sin(to), 0.0), Vector3(cos(from), sin(from), 0.0)]:
			surface.add_vertex(corner * WIDE * 0.12)
	_eye = surface.commit()
	return _eye


## Seen from both sides, so it does not matter which way round it goes.
static func _add_quad(to: SurfaceTool, a: Vector3, b: Vector3, thick: Vector3) -> void:
	for corner: Vector3 in [a, b, b + thick, a, b + thick, a + thick, a, b + thick, b, a, a + thick, b + thick]:
		to.add_vertex(corner)

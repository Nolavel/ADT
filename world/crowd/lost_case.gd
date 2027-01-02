# =============================================================================
# lost_case.gd — LostCase: what somebody had with them before they ran (Uproar).
#
# In a city without wheels a case follows its owner by itself. This one has lost them: it hangs there,
# turns its lamp about and calls. After a while it locks itself and lies down, and is fetched once
# nobody looks.
#
# The origin is on the floor.
# =============================================================================
extends Node3D
class_name LostCase

const COUPON: ItemResource = preload("res://data/items/coupon.tres")
const INSIDE: Array[ItemResource] = [preload("res://data/items/kelp_crumb.tres"), preload("res://data/items/spark_chew.tres"),
	preload("res://data/items/volt_sludge.tres"), preload("res://data/items/thermo_udon.tres")]
const COUPONS: Vector2i = Vector2i(1, 4)
## Below there is not always something to eat in it.
const FOOD_BELOW: float = 0.45
const SIZE: Vector3 = Vector3(0.46, 0.34, 0.17)
const HANGS: float = 0.42
const CALLS_EVERY: float = 1.9
const SINKS: float = 0.8
const FETCHED_AFTER: float = 20.0
const SHELLS: Array[Color] = [Color("2f4a52"), Color("6b3b32"), Color("55503f"), Color("3c3f52")]
const CALLS: Color = Color("ffb347")

var _stratum: WorldSystems.Stratum
var _open_for: float
var _age: float = 0.0
var _case := Node3D.new()
var _lamp := OmniLight3D.new()
var _eye: MeshInstance3D
var _spot := HoldSpot.new()
var _is_taken: bool = false

static var _built: Dictionary[Color, MassBuilder] = {}


func _init(stratum: WorldSystems.Stratum, open_for: float) -> void:
	_stratum = stratum
	_open_for = open_for
	name = "LostCase"


func _ready() -> void:
	var shell: Color = SHELLS.pick_random()
	if not _built.has(shell):
		_built[shell] = MassBuilder.new()
		_draw(_built[shell], shell)
	_built[shell].furnish(_case)
	_case.position.y = HANGS
	add_child(_case)
	_eye = MeshInstance3D.new()
	var bead := BoxMesh.new()
	bead.size = Vector3(SIZE.x * 0.62, 0.035, 0.02)
	_eye.mesh = bead
	_eye.position = Vector3(0.0, SIZE.y * 0.28, SIZE.z * 0.5 + 0.006)
	_eye.material_override = IrisAccess.get_light(CALLS)
	_case.add_child(_eye)
	_lamp.light_color = CALLS
	_lamp.omni_range = 2.6
	_lamp.position.z = 0.35
	_case.add_child(_lamp)
	_spot.position.y = HANGS
	_spot.reach = 1.35
	_spot.hold_time = 0.55
	_spot.prompt_label = "CASE"
	_spot.align_face_only = true
	_spot.play_gesture_on_use = true
	_spot.is_wanted = func() -> bool: return not _is_taken and not _is_locked()
	_spot.used.connect(_on_used)
	add_child(_spot)


func _process(delta: float) -> void:
	var was := _age
	_age += delta
	if _is_taken or _is_locked():
		var down := clampf((_age - _open_for) / SINKS, 0.0, 1.0)
		_case.position.y = lerpf(HANGS, SIZE.y * 0.5 + 0.01, smoothstep(0.0, 1.0, down))
		_lamp.light_energy = 0.0 if _is_taken else 0.25
		if was < _open_for:
			_eye.material_override = IrisAccess.get_light(IrisAccess.BAD)
			if not _is_taken:
				SoundSystems.play_at(&"case_calls", global_position, 8.0)
		if _age > _open_for + FETCHED_AFTER and not _is_looked_at():
			queue_free()
		return
	## Now this way, now that: nobody there.
	_case.position.y = HANGS + sin(_age * 2.1) * 0.035
	_case.rotation.y = sin(_age * 0.9) * 1.1 + sin(_age * 2.3) * 0.35
	var beat := fposmod(_age, CALLS_EVERY)
	_lamp.light_energy = 1.5 if beat < 0.14 or beat > 0.26 and beat < 0.4 else 0.15
	_eye.visible = _lamp.light_energy > 1.0 or beat > 0.9
	if floorf(was / CALLS_EVERY) != floorf(_age / CALLS_EVERY):
		SoundSystems.play_at(&"case_calls", global_position)


func _is_locked() -> bool:
	return _age >= _open_for


func _is_looked_at() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(global_position) \
			and camera.global_position.distance_to(global_position) < 90.0


func _on_used(player: CharacterBody3D) -> void:
	_is_taken = true
	_open_for = _age
	_eye.hide()
	var got := 0
	var inventory := player.get_node(^"InventoryComponent") as InventoryComponent
	if _stratum == WorldSystems.Stratum.DOGGERLAND:
		for i in randi_range(COUPONS.x, COUPONS.y):
			got += int(inventory.try_add(COUPON))
	if _stratum != WorldSystems.Stratum.DOGGERLAND or randf() < FOOD_BELOW:
		got += int(player.store_item(INSIDE.pick_random()))
	player.finish_search(global_position, got)


static func _draw(made: MassBuilder, shell: Color) -> void:
	made.box(SIZE, Vector3.ZERO, shell)
	for x: float in [-1.0, 1.0]:
		made.box(Vector3(0.05, SIZE.y + 0.03, SIZE.z + 0.03), Vector3(x * SIZE.x * 0.36, 0.0, 0.0), shell.darkened(0.45))
	made.box(Vector3(SIZE.x * 0.4, 0.03, 0.04), Vector3(0.0, SIZE.y * 0.5 + 0.055, 0.0), Color("202d35"))
	for x: float in [-1.0, 1.0]:
		made.box(Vector3(0.03, 0.06, 0.04), Vector3(x * SIZE.x * 0.19, SIZE.y * 0.5 + 0.03, 0.0), Color("202d35"))
	## What it hangs on.
	made.lamp(Vector3(SIZE.x * 0.7, 0.02, SIZE.z * 0.5), Vector3(0.0, -SIZE.y * 0.5 - 0.01, 0.0), IrisAccess.EYE, 2.0)

# =============================================================================
# tube_station.gd — TubeStation
#
# Interactive pneumatic tube boarding kiosk. Uses the exact same
# InputSystems.claim_interact() hold-to-confirm contract as HoverEntryTrigger
# so one owner handles the F key without racing InteractComponent.
#
# Physics layers go strictly through CollisionLayers:
#   collision_layer = CollisionLayers.TRANSPORT_TRIGGERS
#   collision_mask  = CollisionLayers.CHARACTERS
#
# `requires_iris_check` reserves the future IrisAccess seam for Manifold/Glare
# inter-stratum stations (docs/blackrock_authorities.md §4) without wiring an
# unbuilt dependency today.
# =============================================================================
class_name TubeStation
extends Area3D

signal boarding_requested(station: TubeStation, rider: CharacterBody3D)

const TRIGGER_HALF_SIZE: Vector3 = Vector3(2.8, 2.2, 2.8)
const PLATFORM_SIZE: Vector3 = Vector3(5.6, 0.35, 5.6)

@export var route_id: String = ""
@export var station_index: int = 0
@export var station_name: String = ""
@export var curve_offset: float = 0.0
@export var exit_position: Vector3 = Vector3.ZERO
@export var requires_iris_check: bool = false
@export var interact_hold_time: float = 0.45
@export var accent_color: Color = Color(0.90, 0.66, 0.26, 1.0)

var _player: CharacterBody3D = null
var _hold_committed: bool = false
var _prompt: HoldPrompt = null
var _hud: HUDComponent = null
var _anchor: Marker3D = null


func _ready() -> void:
	collision_layer = CollisionLayers.TRANSPORT_TRIGGERS
	collision_mask = CollisionLayers.CHARACTERS
	monitoring = true
	monitorable = false

	_build_trigger_shape()
	_build_platform_collider()
	_build_kiosk_visuals()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


# ── Trigger Zone ──────────────────────────────────────────────────────────────

func _on_body_entered(body: Node3D) -> void:
	if not body is CharacterBody3D or not body.is_in_group("player"):
		return
	if PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return
	_player = body as CharacterBody3D
	_hold_committed = false
	InputSystems.claim_interact(self)
	_show_affordance()


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	_player = null
	_hold_committed = false
	InputSystems.release_interact(self)
	_end_hold()
	_hide_affordance()


# ── Routed Interact Contract (InputSystems) ───────────────────────────────────

func on_interact_claimed() -> void:
	if _player == null or PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return
	_hold_committed = false
	_show_affordance()
	var prompt: HoldPrompt = _resolve_prompt()
	if prompt != null:
		prompt.set_holding(true)
		prompt.set_progress(0.0)


func on_interact_held(duration: float) -> void:
	if _hold_committed or _player == null or PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return
	var t: float = clampf(duration / maxf(interact_hold_time, 0.01), 0.0, 1.0)
	var prompt: HoldPrompt = _resolve_prompt()
	if prompt != null:
		prompt.set_progress(t)
	if t < 1.0:
		return

	_hold_committed = true
	var rider: CharacterBody3D = _player
	_end_hold()
	_hide_affordance()
	InputSystems.release_interact(self)
	boarding_requested.emit(self, rider)


func on_interact_released(_duration: float) -> void:
	if _hold_committed:
		_hold_committed = false
		return
	_end_hold()


# ── Construction Helpers ──────────────────────────────────────────────────────

func _build_trigger_shape() -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = "TriggerShape"
	var box := BoxShape3D.new()
	box.size = TRIGGER_HALF_SIZE * 2.0
	shape_node.shape = box
	shape_node.position = Vector3(0.0, TRIGGER_HALF_SIZE.y, 0.0)
	add_child(shape_node)

	_anchor = Marker3D.new()
	_anchor.name = "BoardAnchor"
	_anchor.position = Vector3(0.0, 1.1, 0.0)
	add_child(_anchor)


func _build_platform_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "PlatformBody"
	body.collision_layer = CollisionLayers.CHARACTERS | CollisionLayers.FLOOR
	body.collision_mask = 0
	body.add_to_group("floor")

	var shape_node := CollisionShape3D.new()
	shape_node.name = "PlatformShape"
	var box := BoxShape3D.new()
	box.size = PLATFORM_SIZE
	shape_node.shape = box
	shape_node.position = Vector3(0.0, -PLATFORM_SIZE.y * 0.5, 0.0)
	body.add_child(shape_node)
	add_child(body)


## Minimal 3-mass industrial kiosk (docs/3D_ART_BIBLE.md) — zero extra lights.
func _build_kiosk_visuals() -> void:
	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.20, 0.22, 0.24, 1.0)
	mat_steel.metallic = 0.35
	mat_steel.roughness = 0.62

	var mat_beacon := StandardMaterial3D.new()
	mat_beacon.albedo_color = accent_color
	mat_beacon.emission_enabled = true
	mat_beacon.emission = accent_color
	mat_beacon.emission_energy_multiplier = 1.6
	mat_beacon.roughness = 0.30

	var platform := MeshInstance3D.new()
	platform.name = "Platform"
	var plat_mesh := BoxMesh.new()
	plat_mesh.size = PLATFORM_SIZE
	platform.mesh = plat_mesh
	platform.material_override = mat_steel
	platform.position = Vector3(0.0, -PLATFORM_SIZE.y * 0.5, 0.0)
	platform.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(platform)

	var arch := MeshInstance3D.new()
	arch.name = "PortalFrame"
	var arch_mesh := BoxMesh.new()
	arch_mesh.size = Vector3(0.6, 3.8, 3.6)
	arch.mesh = arch_mesh
	arch.material_override = mat_steel
	arch.position = Vector3(0.0, 1.9, -2.5)
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arch)

	var beacon := MeshInstance3D.new()
	beacon.name = "StatusBeacon"
	var beacon_mesh := BoxMesh.new()
	beacon_mesh.size = Vector3(1.2, 0.35, 3.7)
	beacon.mesh = beacon_mesh
	beacon.material_override = mat_beacon
	beacon.position = Vector3(0.0, 3.85, -2.5)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beacon)


# ── Affordance Helpers ────────────────────────────────────────────────────────

func _show_affordance() -> void:
	if _anchor == null:
		return
	var prompt: HoldPrompt = _resolve_prompt()
	if prompt != null:
		prompt.show_prompt(_anchor)
	var hud: HUDComponent = _resolve_hud()
	if hud != null:
		hud.show_candidate_at(_anchor, true)


func _hide_affordance() -> void:
	var prompt: HoldPrompt = _resolve_prompt()
	if prompt != null:
		prompt.hide_prompt()
	var hud: HUDComponent = _resolve_hud()
	if hud != null:
		hud.hide_candidate()


func _end_hold() -> void:
	var prompt: HoldPrompt = _resolve_prompt()
	if prompt == null:
		return
	prompt.set_holding(false)
	prompt.set_progress(0.0)


func _resolve_hud() -> HUDComponent:
	if is_instance_valid(_hud):
		return _hud
	_hud = get_tree().get_first_node_in_group(
		HUDComponent.GROUP_HUD_COMPONENT
	) as HUDComponent
	return _hud


func _resolve_prompt() -> HoldPrompt:
	if is_instance_valid(_prompt):
		return _prompt
	_prompt = get_tree().get_first_node_in_group(
		HoldPrompt.GROUP_HOLD_PROMPT
	) as HoldPrompt
	return _prompt

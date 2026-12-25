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
# It reads the eye of whoever boards and wants its price (IrisAccess). Tokens are no
# good here: the tube is how one gets above the clouds, and nobody does so unread.
# =============================================================================
class_name TubeStation
extends Area3D

signal boarding_requested(station: TubeStation, rider: CharacterBody3D)

## Half of the platform's side, metres. The station's origin is the middle of its
## top.
const PLATFORM_HALF: float = 2.8
const TRIGGER_HALF_SIZE: Vector3 = Vector3(PLATFORM_HALF, 2.2, PLATFORM_HALF)
const SLAB: float = 0.35
## Nobody reads a sign from further away, and each costs four draw calls.
const SIGN_RANGE: float = 250.0
const PARAPET: Vector3 = Vector3(PLATFORM_HALF * 2.0, 1.1, 0.2)
## Where a passenger gets off, from the station's origin.
const EXIT_OFFSET: Vector3 = Vector3(0.0, 0.3, 1.9)

@export var route_id: String = ""
@export var station_index: int = 0
@export var station_name: String = ""
@export var destination_hint: String = ""
@export var curve_offset: float = 0.0
@export var exit_position: Vector3 = Vector3.ZERO
@export var price: int = 0
@export var interact_hold_time: float = 0.45
@export var accent_color: Color = Color(0.90, 0.66, 0.26, 1.0)
## How far the platform reaches down: the slab, and on a slope the ground
## falling away under it.
@export var foundation_depth: float = SLAB
## Elevated platforms only open towards a connected bridge, along local +Z.
@export var has_parapet: bool = false
var bridge_width: float = 0.0

var _player: CharacterBody3D = null
var _hold_committed: bool = false
var _prompt: HoldPrompt = null
var _hud: HUDComponent = null
var _anchor: Marker3D = null
var _reader := IrisAccess.new()


func _ready() -> void:
	collision_layer = CollisionLayers.TRANSPORT_TRIGGERS
	collision_mask = CollisionLayers.CHARACTERS
	monitoring = true
	monitorable = false

	_build_trigger_shape()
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
	if _reader.read(_player) != IrisRecords.Answer.PASS:
		_end_hold()
		return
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


## Minimal 3-mass industrial kiosk (docs/3D_ART_BIBLE.md) — zero extra lights.
## Everything steel is one mesh; what can be stood on or leant against is solid.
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

	var steel := SurfaceTool.new()
	var body := StaticBody3D.new()
	body.name = "PlatformBody"
	body.collision_layer = CollisionLayers.FLOOR
	body.collision_mask = 0
	## NPCs walk round it (WorldNavigationSystem): its edge is a step that none
	## of them can climb.
	body.add_to_group(&"wall")
	add_child(body)

	var side: float = PLATFORM_HALF * 2.0
	_add_box(steel, body, Vector3(side, foundation_depth, side),
			Transform3D(Basis.IDENTITY, Vector3.DOWN * foundation_depth * 0.5))
	_add_box(steel, null, Vector3(0.6, 3.8, 3.6),
			Transform3D(Basis.IDENTITY, Vector3(0.0, 1.9, -2.5)))
	if has_parapet:
		var edge := Vector3(0.0, PARAPET.y, side - PARAPET.z) * 0.5
		for quarter: int in 4:
			var turned := Transform3D(Basis(Vector3.UP, TAU * float(quarter) / 4.0), Vector3.ZERO)
			if quarter == 0 and bridge_width > 0.0:
				var wing := (side - bridge_width) * 0.5
				for direction: float in [-1.0, 1.0]:
					var x := direction * (PLATFORM_HALF - wing * 0.5)
					_add_box(steel, body, Vector3(wing, PARAPET.y, PARAPET.z),
							Transform3D(Basis.IDENTITY, edge + Vector3.RIGHT * x))
			else:
				_add_box(steel, body, PARAPET, turned * Transform3D(Basis.IDENTITY, edge))

	# Keep the wayfinding panel in front of the tube from the walking approach.
	if bridge_width > 0.0:
		for direction: float in [-1.0, 1.0]:
			var post := Vector3(direction * (bridge_width * 0.5 + 0.1), 1.7, PLATFORM_HALF - 0.1)
			_add_box(steel, null, Vector3(0.18, 3.4, 0.18), Transform3D(Basis.IDENTITY, post))
		_add_box(steel, null, Vector3(side, 1.08, 0.19),
				Transform3D(Basis.IDENTITY, Vector3(0, 3.32, PLATFORM_HALF - 0.1)))

	var structure := MeshInstance3D.new()
	structure.name = "Structure"
	structure.mesh = steel.commit()
	structure.material_override = mat_steel
	structure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(structure)

	var beacon := MeshInstance3D.new()
	beacon.name = "StatusBeacon"
	var beacon_mesh := BoxMesh.new()
	beacon_mesh.size = Vector3(1.2, 0.35, 3.7)
	beacon.mesh = beacon_mesh
	beacon.material_override = mat_beacon
	beacon.position = Vector3(0.0, 3.85, -2.5)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bridge_width > 0.0:
		beacon_mesh.size = Vector3(side, 0.095, 0.21)
		beacon.position = Vector3(0, 3.91, PLATFORM_HALF - 0.1)
	add_child(beacon)

	var sign_label := Label3D.new()
	sign_label.name = "StationSign"
	sign_label.text = station_name if destination_hint.is_empty() else "%s\n%s" % [station_name, destination_hint]
	sign_label.font_size = 34
	sign_label.outline_size = 8
	sign_label.pixel_size = 0.011
	sign_label.modulate = Color(0.96, 0.94, 0.88, 1.0)
	sign_label.outline_modulate = Color(0.06, 0.08, 0.11, 1.0)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	## Before the lamp on the arch and above it, or that covers the second line.
	sign_label.position = Vector3(0.0, 4.65, -0.55)
	if bridge_width > 0.0:
		sign_label.position = Vector3(0, 3.32, PLATFORM_HALF + 0.01)
		sign_label.pixel_size = 0.009
		sign_label.outline_size = 3
	sign_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign_label.visibility_range_end = SIGN_RANGE
	sign_label.double_sided = false
	add_child(sign_label)

	_reader.price = price
	_reader.idle_text = "EYE   %d" % price
	## On the arch at the height of a face: higher up the end of the tube is before it.
	_reader.label = IrisAccess.make_sign("", 0.0022, 60.0)
	_reader.label.position = Vector3(0.0, 1.75, -0.68)
	if bridge_width > 0.0:
		_reader.label.position = Vector3(0.0, 2.6, PLATFORM_HALF - 0.05)
	_reader.add_child(_reader.label)
	add_child(_reader)


## A box in the mesh, and in the body as well when there is one.
func _add_box(mesh: SurfaceTool, body: StaticBody3D, size: Vector3, at: Transform3D) -> void:
	var box := BoxMesh.new()
	box.size = size
	mesh.append_from(box, 0, at)
	if body == null:
		return
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = at
	body.add_child(collider)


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

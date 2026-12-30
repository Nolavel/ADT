# =============================================================================
# interact_anchor.gd — InteractAnchor: reusable 3D authoring marker defining
# where a character should stand and look before interacting with any prop.
#
# Drop onto any door, keypad, machine, terminal, locker, bar counter, or lever
# (in a .tscn scene or from GDScript) and call `align_player(player, on_arrived)`
# to get GTA-style walk-up + facing alignment in one line.
#
# Convention: anchor origin sits on the interactive point (button/slot/handle),
# +Z points outward toward where the character stands.
# =============================================================================
extends Marker3D
class_name InteractAnchor

## Foot standing offset relative to this anchor (+Z = in front of the prop).
@export var stand_offset: Vector3 = Vector3(0.0, 0.0, 0.72)
## Point the character faces & looks at, relative to this anchor (ZERO = anchor itself).
@export var face_offset: Vector3 = Vector3.ZERO
## If true, faces opposite this anchor's +Z axis instead of computing yaw from stand->face.
@export var lock_axis_yaw: bool = false


func get_stand_world_pos() -> Vector3:
	return to_global(stand_offset)


func get_face_world_pos() -> Vector3:
	return to_global(face_offset)


func get_face_yaw() -> float:
	if lock_axis_yaw:
		var fwd: Vector3 = -global_transform.basis.z
		return atan2(fwd.x, fwd.z)
	var stand: Vector3 = get_stand_world_pos()
	var face: Vector3 = get_face_world_pos()
	var d := Vector3(face.x - stand.x, 0.0, face.z - stand.z)
	if d.length_squared() <= 0.0004:
		var fwd2: Vector3 = -global_transform.basis.z
		return atan2(fwd2.x, fwd2.z)
	return atan2(d.x, d.z)


func align_player(
		player: CharacterBody3D,
		on_arrived: Callable,
		on_cancelled: Callable = Callable()
	) -> void:
	var align: InteractAlign = InteractAlign.of(player)
	if align == null:
		if on_arrived.is_valid():
			on_arrived.call()
		return
	var yaw: float = get_face_yaw() if lock_axis_yaw else NAN
	align.approach_and_do(get_stand_world_pos(), get_face_world_pos(), on_arrived, on_cancelled, yaw)

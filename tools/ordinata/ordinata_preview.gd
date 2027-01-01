extends "res://world/world.gd"

# F6 only. Use the actual deck, clock, player, camera, lighting and streaming. Do not put a
# preview vehicle or its materials on the normal startup path, or save this test spawn.
const PAD := Vector3(67.80026, 99.78151, 1098.822)
const APPROACH := Vector3(-1.25, 0.12, -3.68)


# Other systems can still resolve their save dependency. No access to any live slot.
class WalkaroundSave extends SaveSystem:
	func _ready() -> void:
		add_to_group(GROUP_SAVE_SYSTEM)

	func save_to_slot(_slot: int = 0) -> bool:
		return false

	func load_from_slot(_slot: int = 0) -> bool:
		return false


func _init_world() -> void:
	WORLD_SYSTEM_SCRIPTS[WORLD_SYSTEM_SCRIPTS.find(SaveSystem)] = WalkaroundSave
	super._init_world()
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	var camera := get_viewport().get_camera_3d()
	var pad := _find_pad()
	$Ordinata.global_transform = pad.translated_local(Vector3.UP * 0.30)
	$Ordinata.visitor = player
	for system in _systems:
		if system is EnvironmentLightingSystem:
			$Ordinata.equipment.sky = system
			break
	player.teleport_to(pad * APPROACH)
	var towards := pad.origin - player.global_position
	player.rotation.y = atan2(towards.x, towards.z)
	var foot = camera.get_on_foot_component()
	# Leave the nose just to the right of the player's shoulder.
	foot.face_street(player.rotation.y + PI + deg_to_rad(12.0))
	# Aim at the shoulder line of the coupe instead of the skyline for the first frame.
	foot._tps_pitch_deg = -6.5
	foot.camera_current_pitch = -6.5


func _find_pad() -> Transform3D:
	for plates in WayMap.get_all_plates():
		for i in plates.places.size():
			var place: Transform3D = plates.places[i]
			if plates.kinds[i] == DeckPlates.Kind.PAD and place.origin.distance_to(PAD) < 0.1:
				return place
	push_error("Ordinata preview pad moved. Check the walkaround in WayMap.")
	return Transform3D(Basis.IDENTITY, PAD)

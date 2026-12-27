# =============================================================================
# dump.gd: what the sketches of streets (README.md) take from the game: the heights of the
# island, where its towers stand, and people of the crowd in the middle of a movement.
#
#   godot --headless --path . -s tools/street_kit/dump.gd
#
# Writes into tools/street_kit/build/, which is not kept in the repository.
# =============================================================================
extends SceneTree

const OUT: String = "res://tools/street_kit/build/"
## Metres between two heights, and how many of them along a side.
const CELL: float = 5.0
const COUNT: int = 701
const WALKS: Array[String] = ["walk_neutral", "walk_easy", "walk_stroll", "walk_sure"]
const WALKERS: Array[String] = [
	"man_hood", "man_worker", "woman_wrap", "man_jacket", "woman_zip_hood", "man_beret", "man_denim", "woman_boots",
	"man_zip_hood", "man_overalls", "woman_cap", "man_beanie", "man_mask", "woman_cardigan",
]
const OTHERS: Array[Array] = [
	["stand", "man_vest", "idle_2"], ["stand", "woman_cardigan", "idle_waiting_1"], ["stand", "man_worker_2", "talk_1"],
	["stand", "man_tracksuit", "listen_1"], ["stand", "man_beanie", "idle_waiting_2"], ["stand", "woman_cap", "talk_2"],
	["stand", "man_hood", "idle_nervous_1"], ["sit", "man_overalls", "sit_1"], ["sit", "man_denim", "sit_2"],
	["sit", "woman_wrap", "sit_easy"], ["sit", "man_worker", "sit_1"], ["sit", "man_zip_hood", "sit_2"],
	["work", "man_cook", "work_table"], ["work", "woman_cook", "work_table"], ["work", "man_hood", "squat"],
]


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT + "people")
	## The editor need not look at any of it.
	FileAccess.open(OUT + ".gdignore", FileAccess.WRITE)
	root.add_child((load("res://world/aogashima/aogashima_island.tscn") as PackedScene).instantiate())
	await process_frame
	_dump_island()
	var rig: Node3D = (load("res://core/people/person_rig.tscn") as PackedScene).instantiate()
	root.add_child(rig)
	await process_frame
	for i in WALKERS.size():
		_dump_person(rig, i, "walk", WALKERS[i], WALKS[i % WALKS.size()], fmod(0.13 + i * 0.237, 1.0))
	for i in OTHERS.size():
		_dump_person(rig, WALKERS.size() + i, OTHERS[i][0], OTHERS[i][1], OTHERS[i][2], 0.45)
	quit()


func _dump_island() -> void:
	# No class of the game by its name: this script is read before they are known.
	var ground: RefCounted = load("res://core/world/ground/ground_height.gd").new(self)
	var heights := PackedFloat32Array()
	for z in COUNT:
		for x in COUNT:
			heights.append(ground.at(Vector2(x, z) * CELL - Vector2.ONE * CELL * (COUNT - 1) * 0.5))
	var file := FileAccess.open(OUT + "heights.f32", FileAccess.WRITE)
	file.store_buffer(heights.to_byte_array())
	var towers: Array = []
	for tower: Dictionary in load("res://tools/city_generator/city_layout.gd").new().compute_layout():
		var at: Vector3 = tower["position"]
		towers.append([at.x, at.z, tower["footprint"].x, tower["footprint"].y, at.y, tower["height"]])
	file = FileAccess.open(OUT + "towers.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(towers))
	print("heights %d, towers %d" % [heights.size(), towers.size()])


## The mesh as the bones hold it at that moment: positions, UVs, indices, one after the other.
func _dump_person(rig: Node3D, number: int, kind: String, look_name: String, clip: String, part: float) -> void:
	var look: Resource = load("res://data/people/%s.tres" % look_name)
	rig.wear(look, null)
	var player: AnimationPlayer = rig.animations
	player.play("own/" + clip)
	player.seek(player.get_animation("own/" + clip).length * part, true)
	var skeleton: Skeleton3D = rig.skeleton
	skeleton.force_update_all_bone_transforms()
	var skin: Skin = look.frame.skin
	var pose: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if skin.get_bind_name(bind) != &"":
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		pose.append(skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
	var arrays: Array = look.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var posed := PackedVector3Array()
	for i in points.size():
		var at := Vector3.ZERO
		for j in range(i * each, (i + 1) * each):
			if weights[j] > 0.0:
				at += (pose[bones[j]] * points[i]) * weights[j]
		posed.append(at)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var file := FileAccess.open(OUT + "people/%02d_%s_%s_%s.bin" % [number, kind, look_name, clip], FileAccess.WRITE)
	file.store_32(posed.size())
	file.store_32(indices.size())
	for bytes: PackedByteArray in [posed.to_byte_array(), uvs.to_byte_array(), indices.to_byte_array()]:
		file.store_buffer(bytes)

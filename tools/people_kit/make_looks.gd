# =============================================================================
# make_looks.gd — the people of people.json, on the bones of this game.
#
#   godot --headless --script res://tools/people_kit/make_looks.gd -- <sources>
#
# Writes assets/people/man.res and woman.res (PersonFrame) with their skins, a mesh a person into
# assets/people/looks/ and the PersonLook that names it into data/people/. Into
# <sources>/cut/ goes what paint_looks.py has to know: which triangle of the picture is
# on which part of the body. So this one goes first and that one second.
#
# The model is not bent into the pose of the profile: its skin is hung on the bones as
# they lie in it, and the arms come up with them. Bones of the face go into the head.
# =============================================================================
extends SceneTree

const LIST: String = "res://tools/people_kit/people.json"
const FRAME: String = "res://assets/people/%s.res"
## By itself, so that person_rig.tscn can name it: that is the body one sees in the editor.
const SKIN: String = "res://assets/people/%s_skin.res"
const MESH: String = "res://assets/people/looks/%s.res"
const AFAR: String = "res://assets/people/looks/%s_afar.res"
const FARTHER: String = "res://assets/people/looks/%s_farther.res"
const LOOK: String = "res://data/people/%s.tres"
## Where each picture of the source goes in the one picture of a person. What is not
## here is left out: nobody carries a gun because their model came with one.
const SLOTS: Dictionary[String, Rect2] = {
	"body": Rect2(0.0, 0.0, 2.0 / 3.0, 1.0),
	"head": Rect2(2.0 / 3.0, 0.0, 1.0 / 3.0, 0.5),
	"helmet": Rect2(2.0 / 3.0, 0.5, 1.0 / 6.0, 0.25),
	"equipment": Rect2(5.0 / 6.0, 0.5, 1.0 / 6.0, 0.25),
	"opacity": Rect2(2.0 / 3.0, 0.75, 1.0 / 6.0, 0.25),
	"protection": Rect2(5.0 / 6.0, 0.75, 1.0 / 6.0, 0.25),
}
const HAIR: String = "opacity"
## Triangles of a picture in the crowd, near the player and far from them.
const TRIANGLES_AFAR: int = 1300
const TRIANGLES_FARTHER: int = 330
## Bones a vertex of such a picture hangs on.
const HOLDS: int = 3
const JOINED: Array[int] = [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]
const TEXT: String = """[gd_resource type="Resource" script_class="PersonLook" format=3]

[ext_resource type="Script" path="res://core/people/person_look.gd" id="1_look"]
[ext_resource type="Resource" path="%s" id="2_frame"]
[ext_resource type="ArrayMesh" path="%s" id="3_mesh"]
[ext_resource type="Texture2D" path="res://assets/people/looks/%s.webp" id="4_painted"]
[ext_resource type="Texture2D" path="res://assets/people/looks/%s_worn.png" id="5_worn"]
[ext_resource type="ArrayMesh" path="%s" id="6_afar"]
[ext_resource type="ArrayMesh" path="%s" id="7_farther"]

[resource]
script = ExtResource("1_look")
frame = ExtResource("2_frame")
mesh = ExtResource("3_mesh")
painted = ExtResource("4_painted")
worn = ExtResource("5_worn")
from_afar = ExtResource("6_afar")
from_farther = ExtResource("7_farther")
"""

var _bones := Humanoid.new()
var _sources: String


func _initialize() -> void:
	_sources = OS.get_cmdline_user_args()[0]
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	for folder: String in ["res://assets/people/looks", "res://data/people", _sources.path_join("cut")]:
		DirAccess.make_dir_recursive_absolute(folder)
	var frames: Dictionary[String, float] = {}
	for frame: String in list.frames:
		frames[frame] = _make_frame(frame, list.frames[frame])
	for look: String in list.looks:
		_make_look(look, list.looks[look].from, frames)


func _process(_delta: float) -> bool:
	return true


func _open(from: String) -> Node:
	return Humanoid.open(_sources.path_join("avatars/%s.fbx" % from.get_file()))


func _make_frame(called: String, from: String) -> float:
	var scene := _open(from)
	var rest := _bones.measure(Humanoid.get_skeleton(scene), Humanoid.get_biped())
	scene.free()
	var frame := PersonFrame.new()
	frame.hips = rest.hips
	var skin := Skin.new()
	for bone in _bones.names.size():
		frame.joints.append(_bones.get_joint(rest, bone))
		skin.add_named_bind(_bones.names[bone], _bones.get_built(rest, bone).affine_inverse())
	ResourceSaver.save(skin, SKIN % called, ResourceSaver.FLAG_COMPRESS)
	frame.skin = load(SKIN % called)
	frame.moves = load("res://assets/people/moves/%s.res" % called)
	ResourceSaver.save(frame, FRAME % called, ResourceSaver.FLAG_COMPRESS)
	print("[make_looks] %s: hips at %.3f m" % [called, rest.hips])
	return rest.hips


func _make_look(called: String, from: String, frames: Dictionary[String, float]) -> void:
	var scene := _open(from)
	var skeleton := Humanoid.get_skeleton(scene)
	var rest := _bones.measure(skeleton, Humanoid.get_biped())
	var ours := _get_ours(skeleton, rest)
	var instance: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var binds := PackedInt32Array()
	for bind in instance.skin.get_bind_count():
		var bone := skeleton.find_bone(instance.skin.get_bind_name(bind))
		binds.append(bone if bone >= 0 else instance.skin.get_bind_bone(bind))
	var into := skeleton.get_bone_global_rest(binds[0]) * instance.skin.get_bind_pose(0)
	var cut := FileAccess.open(_sources.path_join("cut/%s.txt" % called), FileAccess.WRITE)
	cut.store_line("from %s" % from.get_file())
	var solid: Array = []
	var hair: Array = []
	for surface in instance.mesh.get_surface_count():
		var material := instance.mesh.surface_get_material(surface)
		var kind := material.resource_name.get_slice("_", material.resource_name.get_slice_count("_") - 1)
		if not SLOTS.has(kind):
			continue
		var arrays := instance.mesh.surface_get_arrays(surface)
		_hang(arrays, into, binds, ours)
		_note(cut, kind, arrays)
		var slot := SLOTS[kind]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			uv[i] = slot.position + uv[i].clamp(Vector2.ZERO, Vector2.ONE) * slot.size
		arrays[Mesh.ARRAY_TEX_UV] = uv
		_join(hair if kind == HAIR else solid, arrays)
	scene.free()
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, solid)
	if not hair.is_empty():
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, hair)
	importer.generate_lods(60.0, 25.0, [])
	var mesh := importer.get_mesh()
	ResourceSaver.save(mesh, MESH % called, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(_make_picture(solid, importer, TRIANGLES_AFAR), AFAR % called, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(_make_picture(solid, importer, TRIANGLES_FARTHER), FARTHER % called, ResourceSaver.FLAG_COMPRESS)
	var frame := "man" if absf(rest.hips - frames["man"]) < absf(rest.hips - frames["woman"]) else "woman"
	var file := FileAccess.open(LOOK % called, FileAccess.WRITE)
	file.store_string(TEXT % [FRAME % frame, MESH % called, called, called, AFAR % called, FARTHER % called])
	print("[make_looks] %-16s %s, %d triangles%s" % [called, frame, (solid[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0,
			"" if hair.is_empty() else ", %d of hair" % ((hair[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0)])


## A coarse version by itself, with nothing in it but the vertices it needs. The bones
## go where a shader without a skeleton finds them.
func _make_picture(arrays: Array, importer: ImporterMesh, triangles: int) -> ArrayMesh:
	var wanted: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for lod in importer.get_surface_lod_count(0):
		if wanted.size() > triangles * 3:
			wanted = importer.get_surface_lod_indices(0, lod)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var new_points := PackedVector3Array()
	var new_normals := PackedVector3Array()
	var new_uv := PackedVector2Array()
	var hangs_on := PackedByteArray()
	var holds := PackedByteArray()
	var indices := PackedInt32Array()
	var places: Dictionary[int, int] = {}
	for vertex in wanted:
		if not places.has(vertex):
			places[vertex] = new_points.size()
			new_points.append(points[vertex])
			new_normals.append(normals[vertex])
			new_uv.append(uv[vertex])
			var shares: Dictionary[int, float] = {}
			for k in 4:
				var bone := _get_far_bone(bones[vertex * 4 + k])
				shares[bone] = shares.get(bone, 0.0) + weights[vertex * 4 + k]
			var by_share := shares.keys()
			by_share.sort_custom(func(a: int, b: int) -> bool: return shares[a] > shares[b])
			by_share.resize(mini(by_share.size(), HOLDS))
			var all := 0.0
			for bone: int in by_share:
				all += shares[bone]
			for k in 4:
				hangs_on.append(by_share[k] if k < by_share.size() else 0)
				holds.append(roundi(shares[by_share[k]] / all * 255.0) if k < by_share.size() else 0)
		indices.append(places[vertex])
	var picture: Array = []
	picture.resize(Mesh.ARRAY_MAX)
	picture[Mesh.ARRAY_VERTEX] = new_points
	picture[Mesh.ARRAY_NORMAL] = new_normals
	picture[Mesh.ARRAY_TEX_UV] = new_uv
	picture[Mesh.ARRAY_CUSTOM0] = hangs_on
	picture[Mesh.ARRAY_CUSTOM1] = holds
	picture[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, picture, [], {},
			Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			| Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return mesh


## Its place in CrowdMoves.BONES, or that of the nearest one up the body.
func _get_far_bone(bone: int) -> int:
	while CrowdMoves.BONES.find(_bones.names[bone]) < 0 and _bones.parents[bone] > 0:
		bone = _bones.parents[bone]
	return maxi(CrowdMoves.BONES.find(_bones.names[bone]), 0)


## Which of our bones does the work of each of theirs.
func _get_ours(skeleton: Skeleton3D, rest: Humanoid.Rest) -> Dictionary[int, int]:
	var ours: Dictionary[int, int] = {}
	for i in _bones.names.size():
		if rest.bones[i] != "":
			ours[skeleton.find_bone(rest.bones[i])] = i
	for bone in skeleton.get_bone_count():
		var up := bone
		while up >= 0 and not ours.has(up):
			up = skeleton.get_bone_parent(up)
		ours.get_or_add(bone, ours[up] if up >= 0 else _bones.find("Hips"))
	return ours


func _hang(arrays: Array, into: Transform3D, binds: PackedInt32Array, ours: Dictionary[int, int]) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := into.basis.orthonormalized()
	for i in points.size():
		points[i] = into * points[i]
		normals[i] = turn * normals[i]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for i in range(0, bones.size(), 4):
		var shares: Dictionary[int, float] = {}
		var all := 0.0
		for k in 4:
			if weights[i + k] > 0.0:
				var bone := ours[binds[bones[i + k]]]
				shares[bone] = shares.get(bone, 0.0) + weights[i + k]
				all += weights[i + k]
		var by_share := shares.keys()
		by_share.sort_custom(func(a: int, b: int) -> bool: return shares[a] > shares[b])
		for k in 4:
			bones[i + k] = by_share[k] if k < by_share.size() else 0
			weights[i + k] = shares[by_share[k]] / all if k < by_share.size() else 0.0
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


func _join(all: Array, more: Array) -> void:
	if all.is_empty():
		all.resize(Mesh.ARRAY_MAX)
		for array: int in JOINED:
			all[array] = more[array]
		all[Mesh.ARRAY_INDEX] = more[Mesh.ARRAY_INDEX]
		return
	var from: int = (all[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for array: int in JOINED:
		all[array].append_array(more[array])
	var indices: PackedInt32Array = more[Mesh.ARRAY_INDEX]
	for i in indices.size():
		indices[i] += from
	all[Mesh.ARRAY_INDEX].append_array(indices)


## A triangle a line: the part of the body and where its corners are in the picture.
func _note(cut: FileAccess, kind: String, arrays: Array) -> void:
	cut.store_line("picture %s" % kind)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var votes: Dictionary[String, float] = {}
		var most := ""
		for corner in 3:
			for k in 4:
				var part := _get_part(_bones.names[bones[indices[i + corner] * 4 + k]])
				votes[part] = votes.get(part, 0.0) + weights[indices[i + corner] * 4 + k]
		for part in votes:
			if most == "" or votes[part] > votes[most]:
				most = part
		var a := uv[indices[i]]
		var b := uv[indices[i + 1]]
		var c := uv[indices[i + 2]]
		cut.store_line("%s %.5f %.5f %.5f %.5f %.5f %.5f" % [most, a.x, a.y, b.x, b.y, c.x, c.y])


static func _get_part(bone: String) -> String:
	if bone.contains("Hand") or Humanoid.is_finger(bone):
		return "hand"
	if bone.contains("Arm") or bone.contains("Shoulder"):
		return "arm"
	if bone.contains("Foot") or bone.contains("Toes"):
		return "foot"
	if bone.contains("Leg"):
		return "leg"
	if bone in ["Head", "Neck", "Jaw", "LeftEye", "RightEye"]:
		return "head"
	return "hips" if bone == "Hips" else "trunk"

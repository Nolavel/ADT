# =============================================================================
# figure_baker.gd — bakes data/crowd/passerby.res (FigureSheet) from npc.tscn.
#
#   godot --headless --script res://tools/figure_baker/bake_figures_cli.gd
#
# Takes the meshes one sees on a passer-by, a coarse level of detail of each, and
# writes down where their vertices are in every frame of the clips the crowd uses.
# Skinning is done here, by hand, from the final pose: retarget and SitPose
# included.
# =============================================================================
extends Node
class_name FigureBaker

const OUT: String = "res://data/crowd/passerby.res"
const NPC: PackedScene = preload("res://npc/npc.tscn")
const SKELETON: NodePath = SitPose.SKELETON

## What the shader paints a vertex with, in UV.y.
const SUIT: float = 0.0
const SKIN: float = 0.34
const GEAR: float = 0.67
const VOTIVE: float = 1.0
## Triangles kept of each mesh, and of the body only what the suit leaves bare.
const PARTS: Dictionary[String, Array] = {
	"Low Poly Jumpsuit": [SUIT, 760],
	"Boots Low Poly": [GEAR, 130],
	"Low Poly Headset": [GEAR, 190],
	"Genesis8Male_Shape": [SKIN, 260],
}
const BARE: Array[String] = ["Neck", "Head", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]

## Clip, name in the library, frames, whether it is sat through.
const CLIPS: Array[Array] = [
	[FigureSheet.Clip.WALK, "new4/sneak-walk", 24, false],
	[FigureSheet.Clip.RUN, "new4/run_067", 16, false],
	[FigureSheet.Clip.STAND, "new4/idle", 8, false],
	[FigureSheet.Clip.HANDS_FOLDED, "new4/idle-guard", 10, false],
	[FigureSheet.Clip.ON_THE_LINE, "new4/radio-standing", 8, false],
	[FigureSheet.Clip.SIT, "new4/idle-guard", 8, true],
]

var _npc: NPCBase
var _skeleton: Skeleton3D
var _poses: Array[Transform3D] = []
## Per part: { points, normals, bones, weights, binds, tint }
var _parts: Array[Dictionary] = []


func bake() -> void:
	_npc = NPC.instantiate()
	_npc.actor_id = &"figure"
	add_child(_npc)
	_npc.process_mode = Node.PROCESS_MODE_ALWAYS
	_npc.set_physics_process(false)
	for child in _npc.get_children():
		child.set_physics_process(false)
	(_npc.get_node(^"AnimationComponent") as NPCAnimationComponent).set_active(false)
	_skeleton = _npc.get_node(SKELETON)
	_skeleton.skeleton_updated.connect(_remember_pose)

	var indices := PackedInt32Array()
	var parts := PackedFloat32Array()
	var count := 0
	for mesh_name: String in PARTS:
		count = _add_part(mesh_name, indices, parts, count)
	count = _add_votive(indices, parts, count)

	var frames := 0
	for clip in CLIPS:
		frames += int(clip[2]) + 1
	var positions := Image.create_empty(count, frames, false, Image.FORMAT_RGBAH)
	var normals := Image.create_empty(count, frames, false, Image.FORMAT_RGBA8)
	var sheet := FigureSheet.new()
	sheet.clips.resize(CLIPS.size())
	var player := _npc.get_node(^"player_base_mesh/AnimationPlayer") as AnimationPlayer
	var pose := SitPose.on(_npc)
	var row := 0
	for clip in CLIPS:
		var length := player.get_animation(clip[1]).length
		player.play(clip[1])
		pose.active = clip[3]
		pose.influence = 1.0
		pose.seat_height = 0.46
		var stride := 0.0
		var toes := PackedVector3Array()
		for frame in int(clip[2]) + 1:
			player.seek(fposmod(length * frame / float(clip[2]), length), true)
			for _settle in 2:
				await get_tree().process_frame
			_write_row(positions, normals, row + frame)
			toes.append(_get_bone(&"LeftToes"))
		if clip[0] == FigureSheet.Clip.WALK or clip[0] == FigureSheet.Clip.RUN:
			stride = _get_stride(toes, length)
		sheet.clips[clip[0]] = Vector4(row, clip[2], length, stride)
		print("[bake_figures] %-20s row %3d, %2d frames, %.2f s, %.2f m a cycle" % [clip[1], row, clip[2], length, stride])
		row += int(clip[2]) + 1

	sheet.mesh = _make_mesh(indices, parts, count, positions)
	sheet.positions = ImageTexture.create_from_image(positions)
	sheet.normals = ImageTexture.create_from_image(normals)
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var error := ResourceSaver.save(sheet, OUT, ResourceSaver.FLAG_COMPRESS)
	print("[bake_figures] %s: %d vertices, %d triangles, %d frames, error %d" % [
		OUT, count, indices.size() / 3.0, frames, error])


func _remember_pose() -> void:
	_poses.resize(_skeleton.get_bone_count())
	for bone in _skeleton.get_bone_count():
		_poses[bone] = _skeleton.get_bone_global_pose(bone)


## From the feet of the character, metres.
func _get_bone(bone_name: StringName) -> Vector3:
	return _npc.global_transform.affine_inverse() * _skeleton.global_transform \
			* _poses[_skeleton.find_bone(bone_name)].origin


## Ground a cycle covers: how fast a foot goes back while it stands on it.
func _get_stride(toes: PackedVector3Array, length: float) -> float:
	var lowest := INF
	for toe in toes:
		lowest = minf(lowest, toe.y)
	var speeds := PackedFloat32Array()
	for i in toes.size() - 1:
		if toes[i].y < lowest + 0.03 and toes[i + 1].y < lowest + 0.03:
			speeds.append((toes[i].z - toes[i + 1].z) / length * (toes.size() - 1))
	speeds.sort()
	@warning_ignore("integer_division")
	return speeds[speeds.size() / 2] * length if not speeds.is_empty() else 0.0


# -- Geometry -------------------------------------------------------------

func _add_part(mesh_name: String, indices: PackedInt32Array, parts: PackedFloat32Array, from: int) -> int:
	var instance := _skeleton.get_node(NodePath(mesh_name)) as MeshInstance3D
	var arrays := instance.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var wanted: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var binds: Array[Transform3D] = []
	var bones := PackedInt32Array()
	for i in instance.skin.get_bind_count():
		binds.append(instance.skin.get_bind_pose(i))
		var bone := _skeleton.find_bone(instance.skin.get_bind_name(i))
		bones.append(bone if bone >= 0 else instance.skin.get_bind_bone(i))
	var per_vertex := (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() / points.size()
	if is_equal_approx(PARTS[mesh_name][0], SKIN):
		wanted = _keep_bare(wanted, arrays, bones, per_vertex)
	wanted = _simplify(arrays, wanted, PARTS[mesh_name][1])

	var part := {
		"points": PackedVector3Array(), "normals": PackedVector3Array(), "binds": binds, "bones": bones,
		"held": PackedInt32Array(), "weights": PackedFloat32Array(), "per_vertex": per_vertex, "from": from,
	}
	var renamed: Dictionary[int, int] = {}
	for index in wanted:
		if not renamed.has(index):
			renamed[index] = from + renamed.size()
			part["points"].append(points[index])
			part["normals"].append(arrays[Mesh.ARRAY_NORMAL][index])
			parts.append(PARTS[mesh_name][0])
			for k in per_vertex:
				part["held"].append(arrays[Mesh.ARRAY_BONES][index * per_vertex + k])
				part["weights"].append(arrays[Mesh.ARRAY_WEIGHTS][index * per_vertex + k])
		indices.append(renamed[index])
	_parts.append(part)
	print("[bake_figures] %-20s %5d triangles of %5d, %4d vertices" % [
		mesh_name, wanted.size() / 3.0, (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0, renamed.size()])
	return from + renamed.size()


## The light in front of the face.
func _add_votive(indices: PackedInt32Array, parts: PackedFloat32Array, from: int) -> int:
	var found := _npc.get_node(^"%VotiveProjector").find_children("*", "MeshInstance3D", true, false)
	var light := found[0] as MeshInstance3D
	var arrays := light.mesh.surface_get_arrays(0)
	_parts.append({"instance": light, "points": arrays[Mesh.ARRAY_VERTEX], "normals": arrays[Mesh.ARRAY_NORMAL], "from": from})
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		indices.append(from + index)
	for _point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		parts.append(VOTIVE)
	return from + (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


func _keep_bare(wanted: PackedInt32Array, arrays: Array, bones: PackedInt32Array, per_vertex: int) -> PackedInt32Array:
	var is_bare: Array[bool] = []
	for bone in bones:
		var bone_name := _skeleton.get_bone_name(bone) if bone >= 0 else ""
		is_bare.append(BARE.any(func(part: String) -> bool: return part in bone_name))
	var kept := PackedInt32Array()
	for i in range(0, wanted.size(), 3):
		var is_all := true
		for k in 3:
			var share := 0.0
			for w in per_vertex:
				var at := wanted[i + k] * per_vertex + w
				if is_bare[arrays[Mesh.ARRAY_BONES][at]]:
					share += arrays[Mesh.ARRAY_WEIGHTS][at]
			is_all = is_all and share > 0.5
		if is_all:
			kept.append_array(wanted.slice(i, i + 3))
	return kept


## The coarsest level of detail that still has that many triangles.
func _simplify(arrays: Array, wanted: PackedInt32Array, triangles: int) -> PackedInt32Array:
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	plain[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
	plain[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	plain[Mesh.ARRAY_INDEX] = wanted
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain)
	importer.generate_lods(60.0, 25.0, [])
	var best := wanted
	for lod in importer.get_surface_lod_count(0):
		var indices := importer.get_surface_lod_indices(0, lod)
		if indices.size() / 3.0 >= triangles * 0.75:
			best = indices
	return best


# -- Frames ---------------------------------------------------------------

func _write_row(positions: Image, normals: Image, row: int) -> void:
	var to_feet := _npc.global_transform.affine_inverse()
	for part in _parts:
		var points: PackedVector3Array = part["points"]
		if part.has("instance"):
			var place := to_feet * (part["instance"] as MeshInstance3D).global_transform
			for i in points.size():
				_write(positions, normals, part["from"] + i, row, place * points[i], place.basis * part["normals"][i])
			continue
		var moves: Array[Transform3D] = []
		for bind in part["binds"].size():
			var bone: int = part["bones"][bind]
			moves.append(to_feet * _skeleton.global_transform * _poses[bone] * part["binds"][bind] if bone >= 0 else Transform3D())
		var per_vertex: int = part["per_vertex"]
		for i in points.size():
			var at := Vector3.ZERO
			var normal := Vector3.ZERO
			for w in per_vertex:
				var weight: float = part["weights"][i * per_vertex + w]
				if weight > 0.0:
					var move := moves[part["held"][i * per_vertex + w]]
					at += move * points[i] * weight
					normal += move.basis * part["normals"][i] * weight
			_write(positions, normals, part["from"] + i, row, at, normal)


func _write(positions: Image, normals: Image, column: int, row: int, at: Vector3, normal: Vector3) -> void:
	positions.set_pixel(column, row, Color(at.x, at.y, at.z))
	var packed := normal.normalized() * 0.5 + Vector3.ONE * 0.5
	normals.set_pixel(column, row, Color(packed.x, packed.y, packed.z))


## The first frame as an ordinary mesh: what counts is the order of the vertices.
## UV.x is the column in both textures, UV.y the part.
func _make_mesh(indices: PackedInt32Array, parts: PackedFloat32Array, count: int, positions: Image) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var columns := PackedVector2Array()
	for i in count:
		var pixel := positions.get_pixel(i, 0)
		points.append(Vector3(pixel.r, pixel.g, pixel.b))
		columns.append(Vector2((i + 0.5) / count, parts[i]))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = columns
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-0.8, 0.0, -0.9), Vector3(1.6, 2.0, 1.8))
	return mesh

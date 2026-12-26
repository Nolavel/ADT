# =============================================================================
# pack_cli.gd — from what tools/street_kit/bake.py left in build/ to what the game loads.
#
#   godot --headless --path . --script res://tools/street_kit/pack_cli.gd -- bimini_line
#
# One StreetPiece: of every group three meshes, nearest first, and the paints all of them share.
# =============================================================================
extends SceneTree

const BUILD: String = "res://tools/street_kit/build/%s/"
const TO: String = "res://assets/streets/%s.res"


func _initialize() -> void:
	for title in OS.get_cmdline_user_args():
		_pack(title)
	quit()


func _pack(title: String) -> void:
	var from := BUILD % title
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "piece.json"))
	var piece := StreetPiece.new()
	for paint: Dictionary in about.paints:
		var colour: Array = paint.colour
		piece.paints.append(Vector4(colour[0], colour[1], colour[2], paint.rust))
		piece.finish.append(Vector4(paint.kind, paint.rough, paint.metal, paint.power))
	piece.warm_top = about.warm_top
	piece.cold_top = about.cold_top
	var triangles := PackedInt32Array([0, 0, 0])
	for group: String in about.groups:
		piece.groups.append(group)
		for detail in 3:
			var mesh := _read(from + "%s_%d.bin" % [group, detail])
			triangles[detail] += mesh.surface_get_array_index_len(0) / 3
			piece.meshes.append(mesh)
	DirAccess.make_dir_recursive_absolute("res://assets/streets")
	var error := ResourceSaver.save(piece, TO % title, ResourceSaver.FLAG_COMPRESS)
	print("[pack] %s: %d groups, triangles %s, %s, %d KB" % [title, piece.groups.size(), triangles, error_string(error),
			FileAccess.open(TO % title, FileAccess.READ).get_length() / 1024])


func _read(path: String) -> ArrayMesh:
	var file := FileAccess.open(path, FileAccess.READ)
	var corners := file.get_32()
	var indices := file.get_32()
	var points := file.get_buffer(corners * 12).to_vector3_array()
	var normals := file.get_buffer(corners * 12).to_vector3_array()
	var light := file.get_buffer(corners * 4)
	var paint := file.get_buffer(corners * 2)
	var colours := PackedColorArray()
	var which := PackedVector2Array()
	colours.resize(corners)
	which.resize(corners)
	for i in corners:
		colours[i] = Color8(light[i * 4], light[i * 4 + 1], light[i * 4 + 2], light[i * 4 + 3])
		which[i] = Vector2(paint[i * 2], paint[i * 2 + 1] / 255.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = which
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(indices * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh

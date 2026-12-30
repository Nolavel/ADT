# =============================================================================
# pack_cli.gd — from what tools/street_kit/bake.py left in build/ to what the game loads.
#
#   godot --headless --script res://tools/street_kit/pack_cli.gd -- bimini_line
#
# One StreetPiece: of every group three meshes, nearest first, and the paints all of them share.
# =============================================================================
extends SceneTree

const BUILD: String = "res://tools/street_kit/build/%s/"
const KINDS: Dictionary[String, DeckPlates.Kind] = {
	"stone": DeckPlates.Kind.SQUARE, "arcade": DeckPlates.Kind.SQUARE, "steel": DeckPlates.Kind.BRIDGE,
	"pad": DeckPlates.Kind.PAD, "water": DeckPlates.Kind.WATER,
}


func _initialize() -> void:
	for title in OS.get_cmdline_user_args():
		_pack(title)
	quit()


func _pack(title: String) -> void:
	var from := BUILD % title
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "piece.json"))
	## bake.py -- about=1 takes less than a minute, where only a wall or a lamp has moved.
	if FileAccess.get_modified_time(from + "about.json") > FileAccess.get_modified_time(from + "piece.json"):
		about.merge(JSON.parse_string(FileAccess.get_file_as_string(from + "about.json")), true)
	var piece := StreetPiece.new()
	for paint: Dictionary in about.paints:
		var colour: Array = paint.colour
		piece.paints.append(Vector4(colour[0], colour[1], colour[2], paint.rust))
		piece.finish.append(Vector4(paint.kind, paint.rough, paint.metal, paint.power))
	piece.warm_top = about.warm_top
	piece.is_sunny = about.get("sunny", false)
	piece.cold_top = about.cold_top
	var triangles := PackedInt32Array([0, 0, 0])
	for group: String in about.groups:
		piece.groups.append(group)
		for detail in 3:
			var mesh := _read(from + "%s_%d.bin" % [group, detail])
			if mesh.get_surface_count() > 0:
				triangles[detail] += mesh.surface_get_array_index_len(0) / 3
			piece.meshes.append(mesh)
	for group: String in about.lit:
		piece.lit.append(piece.groups.find(group))
	_take_down(piece, about)
	var to := StreetPiece.FILES % title
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var error := ResourceSaver.save(piece, to, ResourceSaver.FLAG_COMPRESS)
	print("[pack] %s: %d groups, triangles %s, %d walls, %d floors, %d counters, %d doors, %s, %d KB" % [
		title, piece.groups.size(), triangles, piece.walls.size(), piece.floors.size(), piece.counters.size(), piece.doors.size(),
		error_string(error), FileAccess.open(to, FileAccess.READ).get_length() / 1024])


## All there is to it besides the picture.
func _take_down(piece: StreetPiece, about: Dictionary) -> void:
	for wall: Array in about.walls:
		piece.walls.append(_place(wall))
		piece.wall_sizes.append(Vector3(wall[12], wall[13], wall[14]))
	for entry: Array in about.floors:
		piece.floor_kinds.append(KINDS[entry[0]])
		piece.floors.append(_place(entry[1]))
		piece.floor_sizes.append(Vector2(entry[2][0], entry[2][1]))
	for entry: Array in about.flights:
		var ends: Array[Vector3] = [_point(entry[1]), _point(entry[2])]
		ends.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
		piece.flights.append_array(ends)
		piece.flight_widths.append(entry[3])
	for rail: Array in about.rails:
		piece.rails.append_array([_point(rail), _point(rail.slice(3))])
	for outline: Array in about.open:
		var points := PackedVector2Array()
		for point: Array in outline:
			points.append(Vector2(point[0], point[1]))
		piece.openings.append(points)
	for entry: Array in about.spots:
		var place := _place(entry[1])
		match entry[0]:
			"counter":
				piece.counters.append(place)
				piece.trades.append(entry[2].get_slice("|", 0))
				## Its frame looks the other way than the kit's.
				piece.ways_in.append(-float(entry[2].get_slice("|", 1)))
			"door": piece.doors.append(place)
			"haunt": piece.haunts.append(place)
			"post": piece.posts.append(place)
			## A seat looks down its -Z.
			"seat": piece.stools.append(place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	for entry: Array in about.lamps:
		var place := _place(entry[1])
		if entry[0] == "street":
			piece.lamps.append(place)
		else:
			piece.glows.append(place.origin)
	for name: String in ["shafts", "airs"]:
		var places: Array[Transform3D] = piece.get(name)
		var sizes: PackedVector3Array = piece.get(name.trim_suffix("s") + "_sizes")
		for entry: Array in about[name]:
			places.append(_place(entry))
			sizes.append(Vector3(entry[12], entry[13], entry[14]))
		piece.set(name.trim_suffix("s") + "_sizes", sizes)
	for shine: Array in about.shines:
		## Halves of it over the square of their length: the shader asks how far out something is, one is the edge.
		var along := _point(shine.slice(3))
		var up := _point(shine.slice(6))
		var middle := _point(shine)
		piece.shines.append(Vector4(middle.x, middle.y, middle.z, shine[12]))
		piece.shines.append(_with(along / along.length_squared(), shine[13]))
		piece.shines.append(_with(up / up.length_squared(), 0.0))
		piece.shines.append(Vector4(shine[9], shine[10], shine[11], 0.0))
	for hum: Array in about.hums:
		piece.hums.append(hum[0])
		piece.hum_places.append(_point(hum.slice(1)))
		piece.hum_pitches.append(hum[4])
	for steam: Array in about.steams:
		piece.steams.append(_point(steam))
		piece.steam_sizes.append(Vector3(steam[3], steam[4], steam[5]))


func _place(numbers: Array) -> Transform3D:
	return Transform3D(Basis(_point(numbers), _point(numbers.slice(3)), _point(numbers.slice(6))), _point(numbers.slice(9)))


func _with(vector: Vector3, last: float) -> Vector4:
	return Vector4(vector.x, vector.y, vector.z, last)


func _point(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


func _read(path: String) -> ArrayMesh:
	var file := FileAccess.open(path, FileAccess.READ)
	var corners := file.get_32()
	var indices := file.get_32()
	## Nothing of it is thick enough to be seen from there.
	if corners == 0:
		return ArrayMesh.new()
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

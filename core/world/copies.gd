# =============================================================================
# copies.gd — Copies: one thing in many places of a ten-kilometre map.
#
# As ONE MultiMesh they are one draw call, and as soon as a single copy is in sight the
# engine draws every one of them, each in full detail. Here they lie in cells of the
# map: a cell nobody looks at is left out, and a far one is drawn with a coarser version
# of the thing. Those versions the engine makes itself (ImporterMesh), and it takes one
# when the difference would be less than a pixel.
#
# Because ImporterMesh.generate_lods() runs over a thousand times on startup, results
# are cached by SHA-256 of the mesh geometry in a single ZSTD-compressed binary bank:
# an optional pre-baked read-only bank at res://data/lod_cache.bin, overlaid with an
# automatic local cache at user://lod_cache_v1.bin.
# =============================================================================
extends RefCounted
class_name Copies

## Metres along a cell. Smaller ones leave out more and cost more draw calls.
const CELL: float = 900.0
## LOD simplification angles passed to ImporterMesh.generate_lods().
const MERGED_UP_TO: float = 60.0
const SPLIT_FROM: float = 25.0
## Optional pre-baked read-only LOD bank (generated via tools/render_probe/bake_lods_cli.gd).
const BAKED_CACHE_PATH: String = "res://data/lod_cache.bin"
## Automatic per-machine LOD cache populated on first boot.
const USER_CACHE_PATH: String = "user://lod_cache_v1.bin"
## 8-byte ASCII magic + format version ("ADTLOD01"). Bump when record layout changes.
const CACHE_MAGIC: PackedByteArray = [65, 68, 84, 76, 79, 68, 48, 49]
const KEY_BYTES: int = 16
const RECORD_HEADER_BYTES: int = KEY_BYTES + 8
const MAX_RECORD_RAW_BYTES: int = 64 * 1024 * 1024

static var _lock: Mutex = Mutex.new()
## Maps 32-char hex key -> { lod_size (float): PackedInt32Array } without `keep`.
static var _cache: Dictionary = {}
## Keys loaded from BAKED_CACHE_PATH so user cache rewrites do not duplicate baked entries.
static var _baked_keys: Dictionary = {}
static var _cache_loaded: bool = false
static var _user_file_needs_rewrite: bool = false
static var _write_disabled: bool = false
static var _append_file: FileAccess = null
static var _cache_hits: int = 0
static var _cache_misses: int = 0
static var _loaded_baked: int = 0
static var _loaded_user: int = 0


static func add(parent: Node3D, title: String, what: Mesh, places: Array[Transform3D],
		material: Material = null, casts_shadow: bool = false, cell: float = CELL) -> Node3D:
	var cells: Dictionary[Vector3i, Array] = {}
	for place in places:
		var key := Vector3i((place.origin / cell).floor())
		if not cells.has(key):
			cells[key] = []
		cells[key].append(place)
	var root := Node3D.new()
	root.name = title
	for key in cells:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = what
		multimesh.instance_count = cells[key].size()
		for i in multimesh.instance_count:
			multimesh.set_instance_transform(i, cells[key][i])
		var instance := MultiMeshInstance3D.new()
		instance.name = "Cell_%d_%d_%d" % [key.x, key.y, key.z]
		instance.multimesh = multimesh
		instance.material_override = material
		if not casts_shadow:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.add_child(instance)
	parent.add_child(root)
	return root


## A mesh of one surface, with coarser versions of itself in it.
static func make_mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], get_coarser(arrays))
	return mesh


## Those versions: by how far they are off, metres, what is left of the triangles. The
## ones in `keep` are left in all of them. Threads may ask as well.
static func get_coarser(arrays: Array, keep: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	if arrays.size() <= Mesh.ARRAY_INDEX or arrays[Mesh.ARRAY_INDEX] == null:
		return {}
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		return {}

	var key_bytes: PackedByteArray = _hash_arrays(arrays)
	var key_hex: String = key_bytes.hex_encode()

	_lock.lock()
	_ensure_cache_loaded_locked()
	if _cache.has(key_hex):
		var cached: Dictionary = _cache[key_hex]
		_cache_hits += 1
		_lock.unlock()
		return _apply_keep(cached, keep)
	_lock.unlock()

	# Expensive simplification and compression run outside the lock so worker threads stay parallel.
	var base_versions: Dictionary = _generate_base_lods(arrays)
	var encoded: Array = _encode_record_payload(base_versions)
	var raw_len: int = encoded[0]
	var comp: PackedByteArray = encoded[1]

	_lock.lock()
	if not _cache.has(key_hex):
		_cache[key_hex] = base_versions
		_cache_misses += 1
		if raw_len == 0 or not comp.is_empty():
			_append_record_locked(key_bytes, raw_len, comp)
	else:
		base_versions = _cache[key_hex]
		_cache_hits += 1
	_lock.unlock()

	return _apply_keep(base_versions, keep)


## Diagnostic counters for the LOD cache: hits, misses, total entries, and loaded counts.
static func get_cache_stats() -> Dictionary:
	_lock.lock()
	var stats: Dictionary = {
		"hits": _cache_hits,
		"misses": _cache_misses,
		"entries": _cache.size(),
		"loaded_baked": _loaded_baked,
		"loaded_user": _loaded_user,
	}
	_lock.unlock()
	return stats


## Writes all currently cached LOD entries into a compacted, deterministically sorted bank file.
## Returns the number of entries written, or -1 if the file could not be opened.
static func export_cache_file(path: String = BAKED_CACHE_PATH) -> int:
	_lock.lock()
	_ensure_cache_loaded_locked()
	if _append_file != null:
		_append_file.flush()
		_append_file.close()
		_append_file = null
	var dir_path: String = path.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_lock.unlock()
		return -1
	file.store_buffer(CACHE_MAGIC)
	var keys: Array = _cache.keys()
	keys.sort()
	var written: int = 0
	for key_hex: String in keys:
		var key_bytes: PackedByteArray = key_hex.hex_decode()
		if key_bytes.size() != KEY_BYTES:
			continue
		var encoded: Array = _encode_record_payload(_cache[key_hex] as Dictionary)
		var raw_len: int = encoded[0]
		var comp: PackedByteArray = encoded[1]
		if raw_len > 0 and comp.is_empty():
			continue
		_write_record(file, key_bytes, raw_len, comp)
		written += 1
	file.flush()
	file.close()
	_lock.unlock()
	return written


## Closes the open append handle to USER_CACHE_PATH if any.
static func close_cache_writer() -> void:
	_lock.lock()
	if _append_file != null:
		_append_file.flush()
		_append_file.close()
		_append_file = null
	_lock.unlock()


static func _generate_base_lods(arrays: Array) -> Dictionary:
	var versions: Dictionary = {}
	var made := ImporterMesh.new()
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.generate_lods(MERGED_UP_TO, SPLIT_FROM, [])
	for i in made.get_surface_lod_count(0):
		versions[made.get_surface_lod_size(0, i)] = made.get_surface_lod_indices(0, i)
	return versions


static func _apply_keep(base_versions: Dictionary, keep: PackedInt32Array) -> Dictionary:
	var versions: Dictionary = {}
	if keep.is_empty():
		for lod_size: float in base_versions:
			versions[lod_size] = base_versions[lod_size]
		return versions
	for lod_size: float in base_versions:
		var left: PackedInt32Array = (base_versions[lod_size] as PackedInt32Array).duplicate()
		left.append_array(keep)
		versions[lod_size] = left
	return versions


static func _hash_arrays(arrays: Array) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(CACHE_MAGIC)
	ctx.update(PackedFloat64Array([MERGED_UP_TO, SPLIT_FROM]).to_byte_array())
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX] if arrays.size() > Mesh.ARRAY_VERTEX else null
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL] if arrays.size() > Mesh.ARRAY_NORMAL else null
	var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV] if arrays.size() > Mesh.ARRAY_TEX_UV else null
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var v_bytes: PackedByteArray = _variant_packed_bytes(vertices)
	var n_bytes: PackedByteArray = _variant_packed_bytes(normals)
	var uv_bytes: PackedByteArray = _variant_packed_bytes(uvs)
	var i_bytes: PackedByteArray = indices.to_byte_array()
	var lengths := PackedInt32Array([v_bytes.size(), n_bytes.size(), uv_bytes.size(), i_bytes.size()])
	ctx.update(lengths.to_byte_array())
	if not v_bytes.is_empty():
		ctx.update(v_bytes)
	if not n_bytes.is_empty():
		ctx.update(n_bytes)
	if not uv_bytes.is_empty():
		ctx.update(uv_bytes)
	if not i_bytes.is_empty():
		ctx.update(i_bytes)
	return ctx.finish().slice(0, KEY_BYTES)


static func _variant_packed_bytes(value: Variant) -> PackedByteArray:
	if value is PackedVector3Array:
		return (value as PackedVector3Array).to_byte_array()
	if value is PackedVector2Array:
		return (value as PackedVector2Array).to_byte_array()
	return PackedByteArray()


static func _encode_record_payload(base_versions: Dictionary) -> Array:
	if base_versions.is_empty():
		return [0, PackedByteArray()]
	var buf := StreamPeerBuffer.new()
	buf.put_u16(base_versions.size())
	for lod_size: float in base_versions:
		var idx: PackedInt32Array = base_versions[lod_size]
		buf.put_double(lod_size)
		buf.put_u32(idx.size())
		if not idx.is_empty():
			buf.put_data(idx.to_byte_array())
	var raw: PackedByteArray = buf.data_array
	var comp: PackedByteArray = raw.compress(FileAccess.COMPRESSION_ZSTD)
	return [raw.size(), comp]


static func _decode_record_payload(raw: PackedByteArray) -> Dictionary:
	var versions: Dictionary = {}
	if raw.size() < 2:
		return versions
	var buf := StreamPeerBuffer.new()
	buf.data_array = raw
	var lod_count: int = buf.get_u16()
	for _i in lod_count:
		if buf.get_available_bytes() < 12:
			return {}
		var lod_size: float = buf.get_double()
		var idx_count: int = buf.get_u32()
		var byte_len: int = idx_count * 4
		if byte_len < 0 or buf.get_available_bytes() < byte_len:
			return {}
		if idx_count == 0:
			versions[lod_size] = PackedInt32Array()
		else:
			var read_res: Array = buf.get_data(byte_len)
			if int(read_res[0]) != OK:
				return {}
			versions[lod_size] = (read_res[1] as PackedByteArray).to_int32_array()
	return versions


static func _ensure_cache_loaded_locked() -> void:
	if _cache_loaded:
		return
	_cache_loaded = true
	if FileAccess.file_exists(BAKED_CACHE_PATH):
		var baked_res: Vector2i = _load_cache_file_locked(BAKED_CACHE_PATH, true)
		_loaded_baked = baked_res.x
	if FileAccess.file_exists(USER_CACHE_PATH):
		var user_res: Vector2i = _load_cache_file_locked(USER_CACHE_PATH, false)
		_loaded_user = user_res.x
		if user_res.y == 0:
			_user_file_needs_rewrite = true


## Returns Vector2i(entries_loaded, 1 if clean_eof else 0).
static func _load_cache_file_locked(path: String, mark_as_baked: bool) -> Vector2i:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return Vector2i(0, 0)
	var file_len: int = file.get_length()
	if file_len < CACHE_MAGIC.size() or file.get_buffer(CACHE_MAGIC.size()) != CACHE_MAGIC:
		file.close()
		return Vector2i(0, 0)
	var loaded: int = 0
	var clean: int = 1
	while file.get_position() < file_len:
		if file.get_position() + RECORD_HEADER_BYTES > file_len:
			clean = 0
			break
		var key_bytes: PackedByteArray = file.get_buffer(KEY_BYTES)
		var raw_len: int = file.get_32()
		var comp_len: int = file.get_32()
		if raw_len > MAX_RECORD_RAW_BYTES or comp_len > MAX_RECORD_RAW_BYTES:
			clean = 0
			break
		if file.get_position() + comp_len > file_len:
			clean = 0
			break
		var key_hex: String = key_bytes.hex_encode()
		if raw_len == 0 and comp_len == 0:
			_cache[key_hex] = {}
		elif raw_len == 0 or comp_len == 0:
			clean = 0
			break
		else:
			var comp: PackedByteArray = file.get_buffer(comp_len)
			var raw: PackedByteArray = comp.decompress(raw_len, FileAccess.COMPRESSION_ZSTD)
			if raw.size() != raw_len:
				clean = 0
				break
			var decoded: Dictionary = _decode_record_payload(raw)
			if decoded.is_empty():
				clean = 0
				break
			_cache[key_hex] = decoded
		if mark_as_baked:
			_baked_keys[key_hex] = true
		loaded += 1
	file.close()
	return Vector2i(loaded, clean)


static func _append_record_locked(key_bytes: PackedByteArray, raw_len: int, comp: PackedByteArray) -> void:
	if _write_disabled:
		return
	if _user_file_needs_rewrite:
		_rewrite_user_cache_locked()
		return
	if _append_file == null:
		if FileAccess.file_exists(USER_CACHE_PATH):
			_append_file = FileAccess.open(USER_CACHE_PATH, FileAccess.READ_WRITE)
			if _append_file != null:
				_append_file.seek_end()
		else:
			_append_file = FileAccess.open(USER_CACHE_PATH, FileAccess.WRITE)
			if _append_file != null:
				_append_file.store_buffer(CACHE_MAGIC)
		if _append_file == null:
			_write_disabled = true
			return
	_write_record(_append_file, key_bytes, raw_len, comp)
	_append_file.flush()


static func _rewrite_user_cache_locked() -> void:
	if _append_file != null:
		_append_file.close()
		_append_file = null
	_append_file = FileAccess.open(USER_CACHE_PATH, FileAccess.WRITE)
	if _append_file == null:
		_write_disabled = true
		return
	_append_file.store_buffer(CACHE_MAGIC)
	for key_hex: String in _cache:
		if _baked_keys.has(key_hex):
			continue
		var key_bytes: PackedByteArray = key_hex.hex_decode()
		if key_bytes.size() != KEY_BYTES:
			continue
		var encoded: Array = _encode_record_payload(_cache[key_hex] as Dictionary)
		var raw_len: int = encoded[0]
		var comp: PackedByteArray = encoded[1]
		if raw_len > 0 and comp.is_empty():
			continue
		_write_record(_append_file, key_bytes, raw_len, comp)
	_append_file.flush()
	_user_file_needs_rewrite = false


static func _write_record(file: FileAccess, key_bytes: PackedByteArray, raw_len: int, comp: PackedByteArray) -> void:
	file.store_buffer(key_bytes)
	file.store_32(raw_len)
	file.store_32(comp.size())
	if not comp.is_empty():
		file.store_buffer(comp)

# =============================================================================
# cinematic_lut_bank.gd — CinematicLUTBank
#
# Loads standard 16x16x16 Adobe/Resolve `.cube` 3D LUT files from
# `res://assets/luts/` and blends them into a single reusable ImageTexture3D
# for Environment.adjustment_color_correction.
#
# Performance contract (~55 FPS iGPU budget):
#   - Reuses the exact same 16 Image slices in-place (zero allocations).
#   - Only recomputes the 4096 texels when any state weight shifts by > 0.02,
#     so flat walking costs 0 ms/frame.
# =============================================================================
class_name CinematicLUTBank
extends RefCounted

const LUT_SIZE: int = 16
const LUT_TEXEL_COUNT: int = LUT_SIZE * LUT_SIZE * LUT_SIZE
const WEIGHT_EPSILON: float = 0.02

const LUT_PATHS: Dictionary = {
	&"doggerland_day": "res://assets/luts/doggerland_day.cube",
	&"doggerland_night": "res://assets/luts/doggerland_night.cube",
	&"manifold_day": "res://assets/luts/manifold_day.cube",
	&"manifold_night": "res://assets/luts/manifold_night.cube",
	&"glare_day": "res://assets/luts/glare_day.cube",
	&"glare_night": "res://assets/luts/glare_night.cube",
	&"golden_hour": "res://assets/luts/golden_hour.cube",
	&"nocturne_moon": "res://assets/luts/nocturne_moon.cube",
	&"incident_tension": "res://assets/luts/incident_tension.cube",
	&"street": "res://assets/luts/street.cube",
}

var _tables: Dictionary = {}       # StringName -> PackedColorArray (size 4096)
var _last_weights: Dictionary = {} # StringName -> float
var _slices: Array[Image] = []
var _texture: ImageTexture3D = null
var _loaded_count: int = 0


func _init() -> void:
	var identity := _make_identity_table()
	for key: StringName in LUT_PATHS.keys():
		var path: String = LUT_PATHS[key]
		var table: PackedColorArray = _load_cube_lut(path)
		if table.size() == LUT_TEXEL_COUNT:
			_tables[key] = table
			_loaded_count += 1
		else:
			push_warning("[CinematicLUTBank] Using identity fallback for %s (%s)" % [key, path])
			_tables[key] = identity

	_slices.clear()
	for z: int in LUT_SIZE:
		_slices.append(Image.create(LUT_SIZE, LUT_SIZE, false, Image.FORMAT_RGB8))

	_write_table(identity)
	_texture = ImageTexture3D.new()
	var err: Error = _texture.create(Image.FORMAT_RGB8, LUT_SIZE, LUT_SIZE, LUT_SIZE, false, _slices)
	if err != OK:
		push_error("[CinematicLUTBank] Failed to create ImageTexture3D (err=%d)" % err)


func get_texture() -> ImageTexture3D:
	return _texture


func get_loaded_count() -> int:
	return _loaded_count


func get_active_weights() -> Dictionary:
	return _last_weights.duplicate()


## Reblends the active `.cube` tables when weights shift past WEIGHT_EPSILON.
func update_blended_lut(weights: Dictionary) -> ImageTexture3D:
	var total: float = 0.0
	var norm_weights: Dictionary = {}
	for key: StringName in LUT_PATHS.keys():
		var w: float = maxf(float(weights.get(key, 0.0)), 0.0)
		norm_weights[key] = w
		total += w

	if total <= 0.0001:
		norm_weights[&"doggerland_day"] = 1.0
		total = 1.0

	for key: StringName in norm_weights.keys():
		norm_weights[key] = float(norm_weights[key]) / total

	var changed: bool = _last_weights.is_empty()
	if not changed:
		for key: StringName in norm_weights.keys():
			var prev: float = float(_last_weights.get(key, 0.0))
			if absf(float(norm_weights[key]) - prev) > WEIGHT_EPSILON:
				changed = true
				break

	if not changed:
		return _texture

	_last_weights = norm_weights
	var active_keys: Array[StringName] = []
	var active_w: PackedFloat32Array = PackedFloat32Array()
	for key: StringName in norm_weights.keys():
		var w: float = float(norm_weights[key])
		if w > 0.001:
			active_keys.append(key)
			active_w.append(w)

	for z: int in LUT_SIZE:
		var slice: Image = _slices[z]
		var z_off: int = z * LUT_SIZE * LUT_SIZE
		for y: int in LUT_SIZE:
			var y_off: int = z_off + y * LUT_SIZE
			for x: int in LUT_SIZE:
				var idx: int = y_off + x
				var r: float = 0.0
				var g: float = 0.0
				var b: float = 0.0
				for k: int in active_keys.size():
					var tbl: PackedColorArray = _tables[active_keys[k]]
					var w: float = active_w[k]
					var c: Color = tbl[idx]
					r += c.r * w
					g += c.g * w
					b += c.b * w
				slice.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0))

	_texture.update(_slices)
	return _texture


func _write_table(table: PackedColorArray) -> void:
	for z: int in LUT_SIZE:
		var slice: Image = _slices[z]
		var z_off: int = z * LUT_SIZE * LUT_SIZE
		for y: int in LUT_SIZE:
			var y_off: int = z_off + y * LUT_SIZE
			for x: int in LUT_SIZE:
				slice.set_pixel(x, y, table[y_off + x])


func _make_identity_table() -> PackedColorArray:
	var tbl := PackedColorArray()
	tbl.resize(LUT_TEXEL_COUNT)
	var denom: float = float(LUT_SIZE - 1)
	for z: int in LUT_SIZE:
		for y: int in LUT_SIZE:
			for x: int in LUT_SIZE:
				var idx: int = (z * LUT_SIZE + y) * LUT_SIZE + x
				tbl[idx] = Color(float(x) / denom, float(y) / denom, float(z) / denom, 1.0)
	return tbl


func _load_cube_lut(path: String) -> PackedColorArray:
	var out := PackedColorArray()
	if not FileAccess.file_exists(path):
		return out
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return out

	var lut_size: int = 0
	var raw: Array[Color] = []
	while not file.eof_reached():
		var line: String = file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#") or line.begins_with("TITLE") \
				or line.begins_with("DOMAIN_MIN") or line.begins_with("DOMAIN_MAX"):
			continue
		if line.begins_with("LUT_3D_SIZE"):
			var parts: PackedStringArray = line.split(" ", false)
			if parts.size() >= 2:
				lut_size = int(parts[1])
			continue
		var vals: PackedStringArray = line.split(" ", false)
		if vals.size() >= 3:
			raw.append(Color(float(vals[0]), float(vals[1]), float(vals[2]), 1.0))

	if lut_size != LUT_SIZE or raw.size() != LUT_TEXEL_COUNT:
		return out

	# Standard .cube order iterates R fastest, then G, then B (matches x, y, z).
	out.resize(LUT_TEXEL_COUNT)
	for i: int in LUT_TEXEL_COUNT:
		out[i] = raw[i]
	return out

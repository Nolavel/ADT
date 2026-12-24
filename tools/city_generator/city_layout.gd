# =============================================================================
# city_layout.gd — CityLayout: вся логика генератора города.
#
# ЭТО НЕ ТОТ ФАЙЛ, КОТОРЫЙ ЗАПУСКАЮТ. Запускается generate_city.gd (File -> Run
# в редакторе) или generate_city_cli.gd (сухой прогон из CLI). Здесь только
# логика, общая для обоих.
#
# 10 x 10 x 4 km expansion (2026-12-24):
#   - 220 towers total across 4 belts around the centered Aogashima island.
#   - Belt 0: 1 landmark (3700 m) on Maruyama summit (peak ~3920 m < 4000 m).
#   - Belt 1: 55 inner core towers (rings 1-4, r=170..560 m, rock plinth).
#   - Belt 2: 74 rim & outer slope towers (rings 5-9, r=690..1450 m, rock plinth
#     on dry ground, ice pilings where the coastline drops into the frozen sea).
#   - Belt 3: 65 inner ice-piling towers (rings 10-14, r=1720..3240 m, Y=45.0).
#   - Belt 4: 25 outer ice outposts flanking the 6 radial spokes (rings 15-17,
#     r=3650..4450 m, Y=45.0).
#
# Stepped massing follows docs/3D_ART_BIBLE.md §3 (MainMass, TechBand, UpperMass,
# plus crown spire on towers >= 2000 m). Ice-piling towers stand on 4 corner
# caissons + central service caisson + transfer deck at Y=34..44 m, leaving an
# open 34 m undercroft above the ice with separate silhouette wall colliders.
#
# Library filenames carry a `_rock` or `_ice` suffix so legacy `twr_48x48_h*.tscn`
# scenes referenced by core/map_source/map_source.tscn stay intact.
# =============================================================================
extends RefCounted
class_name CityLayout


# ── Counts, Heights & Bucketing ──────────────────────────────────────────────

const TOTAL_TOWERS: int = 220
const BELT1_TARGET: int = 55
const BELT2_TARGET: int = 74
const BELT2_ICE_CAP: int = 10
const BELT3_TARGET: int = 65

const LANDMARK_HEIGHT: float = 3700.0
const LANDMARK_FOOTPRINT: Vector2 = Vector2(72.0, 72.0)

const CORE_FOOTPRINT: Vector2 = Vector2(52.0, 52.0)
const RIM_FOOTPRINT: Vector2 = Vector2(48.0, 48.0)
const ICE_FOOTPRINT: Vector2 = Vector2(56.0, 56.0)

const HEIGHT_STEP: float = 100.0
const CROWN_SPIRE_MIN_HEIGHT: float = 2000.0


# ── Radial Belts & Spokes ────────────────────────────────────────────────────

const SPOKE_COUNT: int = 6
const SPOKE_HALF_ARC: float = 34.0
const SPOKE_MAX_SECTOR_SHARE: float = 0.22
const SPOKE_HUB_ANGLE_DEG: float = 14.0
const OUTPOST_SECTOR_DEG: float = 18.0

const BELT1_RADII: Array[float] = [170.0, 300.0, 430.0, 560.0]
const BELT1_ARC_SPACING: float = 84.0

const BELT2_RADII: Array[float] = [690.0, 880.0, 1070.0, 1260.0, 1450.0]
const BELT2_ARC_SPACING: float = 95.0

const BELT3_RADII: Array[float] = [1720.0, 2100.0, 2480.0, 2860.0, 3240.0]
const BELT3_RING_CAPS: Array[int] = [10, 12, 13, 15, 15]

const BELT4_RADII: Array[float] = [3650.0, 4050.0, 4450.0]
const BELT4_ARC_SPACING: float = 340.0

const WORLD_PLACEMENT_LIMIT_M: float = 4600.0


# ── Foundation Geometry ──────────────────────────────────────────────────────

const ROCK_PLINTH_DEPTH: float = 30.0
const ICE_PILING_BELOW: float = 20.0
const ICE_UNDERCROFT_HEIGHT: float = 34.0
const ICE_DECK_THICKNESS: float = 10.0
const ICE_PILING_TOP: float = ICE_UNDERCROFT_HEIGHT + 6.0
const ICE_CORNER_PILING_WIDTH: float = 8.0
const ICE_CENTER_PILING_WIDTH: float = 12.0
const ICE_CORNER_INSET: float = 5.0
const ICE_DECK_TOP: float = ICE_UNDERCROFT_HEIGHT + ICE_DECK_THICKNESS


# ── Terrain & Exclusion Zone ─────────────────────────────────────────────────

const SEA_LEVEL: float = 45.0
const SHORE_MARGIN: float = 12.0
const ICE_SHORE_MAX_Y: float = 49.0

const MAX_SLOPE_CORE: float = 28.0
const SLOPE_BASELINE_CELLS: int = 5

const MARUYAMA_CENTRE: Vector2 = Vector2(40.0, 80.0)
const SUMMIT_SEARCH_RADIUS: float = 260.0

## Protects the hand-placed DoggerlandCrowdBlock, LodgingRoom, HoverTest,
## Carbine, and spawn_point from generated tower footprints.
const EXCLUSION_MIN_XZ: Vector2 = Vector2(90.0, -165.0)
const EXCLUSION_MAX_XZ: Vector2 = Vector2(260.0, -40.0)
const EXCLUSION_MARGIN: float = 15.0


# ── Paths ────────────────────────────────────────────────────────────────────

const HEIGHTMAP_PNG: String = "res://world/aogashima/aogashima_heightmap_16bit.png"
const HEIGHT_RANGE: float = 500.0
const MAP_SIZE_M: float = 3500.0
const TERRAIN_BASE_Y: float = 0.55

const CONTENT_DIR: String = "res://world/content/blocks/city"
const SILHOUETTE_DIR: String = "res://world/silhouettes/blocks/city"

const MAT_CONTENT: String = "res://assets/tres/greybox_mat_content.tres"
const MAT_SILHOUETTE: String = "res://assets/tres/greybox_mat_silhouette.tres"

const BLOCKBASE_SCRIPT_PATH: String = "res://core/map_source/blockbase.gd"

## Конвенция docs/CONTRIBUTING.md: маркеры с этим префиксом принадлежат
## генератору и удаляются при следующем прогоне. Снимешь префикс — маркер
## становится авторским и переживёт регенерацию.
const MARKER_PREFIX: String = "GBX_"

const SEED: int = 20260825


# ── Run State ────────────────────────────────────────────────────────────────

var _heights: PackedFloat32Array = PackedFloat32Array()
var _map_w: int = 0
var _map_d: int = 0
var _cell_size: float = 1.0


# ── Layout Computation (editor and headless) ─────────────────────────────────

## Computes all 220 tower placements without modifying disk or open scenes.
func compute_layout() -> Array[Dictionary]:
	if not _load_heightfield():
		return []

	var summit: Vector2 = _find_summit()
	print("[CityGenerator] Summit for landmark: (%.1f, %.1f), %.1f m"
			% [summit.x, summit.y, _height_at(summit.x, summit.y)])

	var placements: Array[Dictionary] = []
	placements.append(_make_placement("landmark", summit.x, summit.y,
			LANDMARK_HEIGHT, LANDMARK_FOOTPRINT, "rock", "A1", _height_at(summit.x, summit.y)))

	var seq_idx: int = 1
	var belt1: Array[Dictionary] = _place_belt1(summit, placements, seq_idx)
	placements.append_array(belt1)
	seq_idx += belt1.size()

	var belt2: Array[Dictionary] = _place_belt2(summit, placements, seq_idx)
	placements.append_array(belt2)
	seq_idx += belt2.size()

	var belt3: Array[Dictionary] = _place_belt3(summit, placements, seq_idx)
	placements.append_array(belt3)
	seq_idx += belt3.size()

	var belt4_needed: int = TOTAL_TOWERS - placements.size()
	if belt4_needed > 0:
		var belt4: Array[Dictionary] = _place_belt4(summit, placements, seq_idx, belt4_needed)
		placements.append_array(belt4)

	_report_summary(placements)
	return placements


func _place_belt1(centre: Vector2, existing: Array[Dictionary],
		start_idx: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	var min_gap: float = CORE_FOOTPRINT.x * 0.9
	var half_fp: float = CORE_FOOTPRINT.x * 0.5
	var seq: int = start_idx

	for ring_i: int in BELT1_RADII.size():
		if taken.size() >= BELT1_TARGET:
			break
		var radius: float = BELT1_RADII[ring_i]
		var slots: int = maxi(6, int(round(TAU * radius / BELT1_ARC_SPACING)))
		for slot: int in slots:
			if taken.size() >= BELT1_TARGET:
				break
			var angle: float = TAU * float(slot) / float(slots)
			if _on_spoke(angle, radius):
				continue
			var pos: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
			if _in_exclusion_zone(pos, half_fp):
				continue
			if not _is_dry_buildable(pos.x, pos.y, MAX_SLOPE_CORE):
				continue
			if _too_close(existing, pos, min_gap) or _too_close(taken, pos, min_gap):
				continue

			var h_val: float
			if ring_i == 0:
				h_val = _hash_range(seq, 11, 2600.0, 3200.0)
			else:
				h_val = _hash_range(seq, 11, 1400.0, 2600.0)
			var y_pos: float = _height_at(pos.x, pos.y)
			taken.append(_make_placement("cty_%03d" % seq, pos.x, pos.y, h_val,
					CORE_FOOTPRINT, "rock", "A1", y_pos))
			seq += 1

	print("[CityGenerator] Belt 1 (core, rock): %d towers" % taken.size())
	return taken


func _place_belt2(centre: Vector2, existing: Array[Dictionary],
		start_idx: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	var rock_count: int = 0
	var ice_count: int = 0
	var min_gap: float = RIM_FOOTPRINT.x * 0.95
	var half_fp: float = RIM_FOOTPRINT.x * 0.5
	var seq: int = start_idx

	for ring_i: int in BELT2_RADII.size():
		if taken.size() >= BELT2_TARGET:
			break
		var radius: float = BELT2_RADII[ring_i]
		var slots: int = maxi(6, int(round(TAU * radius / BELT2_ARC_SPACING)))
		for slot: int in slots:
			if taken.size() >= BELT2_TARGET:
				break
			var angle: float = TAU * float(slot) / float(slots)
			if _on_spoke(angle, radius):
				continue
			var pos: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
			if _in_exclusion_zone(pos, half_fp):
				continue
			if _too_close(existing, pos, min_gap) or _too_close(taken, pos, min_gap):
				continue

			var terrain_y: float = _height_at(pos.x, pos.y)
			var foundation: String = ""
			var district: String = ""
			var place_y: float = terrain_y
			if _is_dry_buildable(pos.x, pos.y, MAX_SLOPE_CORE):
				foundation = "rock"
				district = "A2"
			elif terrain_y < ICE_SHORE_MAX_Y and ice_count < BELT2_ICE_CAP and (slot % 4 == 0):
				foundation = "ice"
				district = "ICE_SHORE"
				place_y = SEA_LEVEL
			else:
				continue

			var is_beacon: bool = _hash01(seq, 23) < 0.2
			var h_val: float = _hash_range(seq, 29, 2300.0, 2800.0) if is_beacon \
					else _hash_range(seq, 29, 600.0, 2200.0)
			taken.append(_make_placement("cty_%03d" % seq, pos.x, pos.y, h_val,
					RIM_FOOTPRINT, foundation, district, place_y))
			if foundation == "rock":
				rock_count += 1
			else:
				ice_count += 1
			seq += 1

	print("[CityGenerator] Belt 2 (rim/slope): %d towers (%d rock, %d ice_shore)"
			% [taken.size(), rock_count, ice_count])
	return taken


func _place_belt3(centre: Vector2, existing: Array[Dictionary],
		start_idx: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	var min_gap: float = ICE_FOOTPRINT.x * 2.5
	var seq: int = start_idx

	for ring_i: int in BELT3_RADII.size():
		var radius: float = BELT3_RADII[ring_i]
		var cap: int = BELT3_RING_CAPS[ring_i]
		var probe_slots: int = cap * 2
		var on_ring: int = 0
		for slot: int in probe_slots:
			if taken.size() >= BELT3_TARGET or on_ring >= cap:
				break
			var angle: float = TAU * float(slot) / float(probe_slots)
			if _on_spoke(angle, radius):
				continue
			var pos: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
			if absf(pos.x) > WORLD_PLACEMENT_LIMIT_M or absf(pos.y) > WORLD_PLACEMENT_LIMIT_M:
				continue
			if _height_at(pos.x, pos.y) >= ICE_SHORE_MAX_Y:
				continue
			if _too_close(existing, pos, min_gap) or _too_close(taken, pos, min_gap):
				continue

			var h_val: float
			if _near_spoke(angle, SPOKE_HUB_ANGLE_DEG):
				h_val = _hash_range(seq, 37, 1700.0, 2200.0)
			else:
				h_val = _hash_range(seq, 37, 400.0, 1600.0)
			taken.append(_make_placement("ice_%03d" % seq, pos.x, pos.y, h_val,
					ICE_FOOTPRINT, "ice", "ICE_INNER", SEA_LEVEL))
			on_ring += 1
			seq += 1

	print("[CityGenerator] Belt 3 (inner ice): %d towers" % taken.size())
	return taken


func _place_belt4(centre: Vector2, existing: Array[Dictionary],
		start_idx: int, target_count: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	var min_gap: float = ICE_FOOTPRINT.x * 3.0
	var seq: int = start_idx

	for ring_i: int in BELT4_RADII.size():
		if taken.size() >= target_count:
			break
		var radius: float = BELT4_RADII[ring_i]
		var slots: int = maxi(6, int(round(TAU * radius / BELT4_ARC_SPACING)))
		for slot: int in slots:
			if taken.size() >= target_count:
				break
			var angle: float = TAU * float(slot) / float(slots)
			if _on_spoke(angle, radius):
				continue
			if not _near_spoke(angle, OUTPOST_SECTOR_DEG):
				continue
			var pos: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
			if absf(pos.x) > WORLD_PLACEMENT_LIMIT_M or absf(pos.y) > WORLD_PLACEMENT_LIMIT_M:
				continue
			if _too_close(existing, pos, min_gap) or _too_close(taken, pos, min_gap):
				continue

			var h_val: float = _hash_range(seq, 53, 300.0, 1100.0)
			taken.append(_make_placement("out_%03d" % seq, pos.x, pos.y, h_val,
					ICE_FOOTPRINT, "ice", "ICE_OUTER", SEA_LEVEL))
			seq += 1

	print("[CityGenerator] Belt 4 (outer ice outposts): %d towers" % taken.size())
	return taken


func _make_placement(id: String, x: float, z: float, height: float,
		footprint: Vector2, foundation: String, district: String, y_pos: float) -> Dictionary:
	var h_bucket: float = roundf(height / HEIGHT_STEP) * HEIGHT_STEP
	return {
		"id": id,
		"position": Vector3(x, y_pos, z),
		"height": h_bucket,
		"footprint": footprint,
		"foundation": foundation,
		"district": district,
	}


func _on_spoke(angle: float, radius: float) -> bool:
	if radius <= 0.001:
		return false
	var sector: float = TAU / float(SPOKE_COUNT)
	var half_angle: float = minf(SPOKE_HALF_ARC / radius,
			sector * SPOKE_MAX_SECTOR_SHARE)
	for i: int in SPOKE_COUNT:
		var spoke: float = TAU * float(i) / float(SPOKE_COUNT)
		var delta: float = absf(wrapf(angle - spoke, -PI, PI))
		if delta <= half_angle:
			return true
	return false


func _near_spoke(angle: float, max_deg: float) -> bool:
	var max_rad: float = deg_to_rad(max_deg)
	for i: int in SPOKE_COUNT:
		var spoke: float = TAU * float(i) / float(SPOKE_COUNT)
		var delta: float = absf(wrapf(angle - spoke, -PI, PI))
		if delta <= max_rad:
			return true
	return false


func _in_exclusion_zone(pos: Vector2, half_fp: float) -> bool:
	var pad: float = half_fp + EXCLUSION_MARGIN
	return (pos.x >= EXCLUSION_MIN_XZ.x - pad and pos.x <= EXCLUSION_MAX_XZ.x + pad
			and pos.y >= EXCLUSION_MIN_XZ.y - pad and pos.y <= EXCLUSION_MAX_XZ.y + pad)


func _too_close(taken: Array[Dictionary], p: Vector2, limit: float) -> bool:
	for t: Dictionary in taken:
		var tp: Vector3 = t["position"]
		if Vector2(tp.x, tp.z).distance_to(p) < limit:
			return true
	return false


## Deterministic stateless hash in [0.0, 1.0) so GDScript and offline baking
## agree identically on every tower height.
func _hash01(index: int, salt: int) -> float:
	var x: int = (index * 374761393 + salt * 668265263 + SEED * 1442695041) & 0x7FFFFFFF
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7FFFFFFF
	x = x ^ (x >> 16)
	return float(x & 0x00FFFFFF) / float(0x01000000)


func _hash_range(index: int, salt: int, lo: float, hi: float) -> float:
	return lerpf(lo, hi, _hash01(index, salt))


func _report_summary(placements: Array[Dictionary]) -> void:
	var rock_n: int = 0
	var ice_n: int = 0
	var lo: float = 99999.0
	var hi: float = 0.0
	for p: Dictionary in placements:
		var h_val: float = p["height"]
		lo = minf(lo, h_val)
		hi = maxf(hi, h_val)
		if p["foundation"] == "ice":
			ice_n += 1
		else:
			rock_n += 1
	print("[CityGenerator] Total: %d towers (%d rock, %d ice), heights %.0f..%.0f m"
			% [placements.size(), rock_n, ice_n, lo, hi])


# ── Heightfield Loading ──────────────────────────────────────────────────────

func _load_heightfield() -> bool:
	var img := Image.load_from_file(HEIGHTMAP_PNG)
	if img == null:
		push_error("[CityGenerator] failed to load heightmap %s" % HEIGHTMAP_PNG)
		return false

	_map_w = img.get_width()
	_map_d = img.get_height()
	_cell_size = MAP_SIZE_M / float(_map_w - 1)

	var fmt: Image.Format = img.get_format()
	if fmt != Image.FORMAT_RGB8 and fmt != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGB8)
		fmt = Image.FORMAT_RGB8
	var stride: int = 4 if fmt == Image.FORMAT_RGBA8 else 3

	var raw: PackedByteArray = img.get_data()
	var count: int = _map_w * _map_d
	_heights.resize(count)
	var scale: float = HEIGHT_RANGE / 255.0
	for i: int in count:
		_heights[i] = float(raw[i * stride]) * scale

	print("[CityGenerator] Heightmap: %dx%d, cell %.3f m" % [_map_w, _map_d, _cell_size])
	return true


func _height_at(x: float, z: float) -> float:
	if absf(x) > MAP_SIZE_M * 0.5 or absf(z) > MAP_SIZE_M * 0.5:
		return TERRAIN_BASE_Y
	var col: int = clampi(int(round(x / _cell_size + float(_map_w - 1) * 0.5)), 0, _map_w - 1)
	var row: int = clampi(int(round(z / _cell_size + float(_map_d - 1) * 0.5)), 0, _map_d - 1)
	return _heights[row * _map_w + col] + TERRAIN_BASE_Y


func _slope_at(x: float, z: float) -> float:
	var d: float = float(SLOPE_BASELINE_CELLS) * _cell_size
	var dx: float = (_height_at(x + d, z) - _height_at(x - d, z)) / (2.0 * d)
	var dz: float = (_height_at(x, z + d) - _height_at(x, z - d)) / (2.0 * d)
	return rad_to_deg(atan(Vector2(dx, dz).length()))


func _is_dry_buildable(x: float, z: float, max_slope: float) -> bool:
	if _height_at(x, z) < SEA_LEVEL + SHORE_MARGIN:
		return false
	return _slope_at(x, z) <= max_slope


func _find_summit() -> Vector2:
	var best: Vector2 = MARUYAMA_CENTRE
	var best_h: float = -1.0
	var r: float = 0.0
	while r <= SUMMIT_SEARCH_RADIUS:
		var steps: int = maxi(8, int(r / 12.0))
		for i: int in steps:
			var a: float = TAU * float(i) / float(steps)
			var p: Vector2 = MARUYAMA_CENTRE + Vector2(cos(a), sin(a)) * r
			var h_val: float = _height_at(p.x, p.y)
			if h_val > best_h:
				best_h = h_val
				best = p
		r += 15.0
	return best


# ── Scene Library Generation ─────────────────────────────────────────────────

func _library_key(p: Dictionary) -> String:
	var f: Vector2 = p["footprint"]
	var foundation: String = p["foundation"]
	return "twr_%dx%d_h%d_%s" % [int(f.x), int(f.y), int(p["height"]), foundation]


func build_library(placements: Array[Dictionary]) -> Dictionary:
	var mat_content := load(MAT_CONTENT) as Material
	var mat_silhouette := load(MAT_SILHOUETTE) as Material
	if mat_content == null or mat_silhouette == null:
		push_error("[CityGenerator] failed to load greybox materials")
		return {}

	DirAccess.make_dir_recursive_absolute(CONTENT_DIR)
	DirAccess.make_dir_recursive_absolute(SILHOUETTE_DIR)

	var library: Dictionary = {}
	for p: Dictionary in placements:
		var key: String = _library_key(p)
		if library.has(key):
			continue
		var f: Vector2 = p["footprint"]
		var size: Vector3 = Vector3(f.x, p["height"], f.y)
		var foundation: String = p["foundation"]
		var content_path: String = "%s/%s.tscn" % [CONTENT_DIR, key]
		var sil_path: String = "%s/%s_silhouette.tscn" % [SILHOUETTE_DIR, key]
		if not _save_content(content_path, key, size, foundation, mat_content):
			continue
		if not _save_silhouette(sil_path, key, size, foundation, mat_silhouette):
			continue
		library[key] = {"content": content_path, "silhouette": sil_path}

	print("[CityGenerator] Library: %d unique tower archetypes (%d scenes)"
			% [library.size(), library.size() * 2])
	return library


## Returns list of { "name": String, "size": Vector3, "center_y": float, "pos": Vector3 }.
func _build_mass_parts(size: Vector3, foundation: String) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var body_base_y: float = 0.0

	if foundation == "rock":
		parts.append({
			"name": "Plinth",
			"size": Vector3(size.x * 1.04, ROCK_PLINTH_DEPTH, size.z * 1.04),
			"pos": Vector3(0.0, -ROCK_PLINTH_DEPTH * 0.5, 0.0),
		})
	else:
		# Four corner caisson pilings, central service caisson, and transfer deck.
		var offset_x: float = size.x * 0.5 - ICE_CORNER_INSET
		var offset_z: float = size.z * 0.5 - ICE_CORNER_INSET
		var piling_h: float = ICE_PILING_BELOW + ICE_PILING_TOP
		var piling_center_y: float = (ICE_PILING_TOP - ICE_PILING_BELOW) * 0.5
		var corners: Array[Vector2] = [
			Vector2(-offset_x, -offset_z),
			Vector2(offset_x, -offset_z),
			Vector2(offset_x, offset_z),
			Vector2(-offset_x, offset_z),
		]
		for i: int in corners.size():
			var c: Vector2 = corners[i]
			parts.append({
				"name": "PilingCorner%d" % (i + 1),
				"size": Vector3(ICE_CORNER_PILING_WIDTH, piling_h, ICE_CORNER_PILING_WIDTH),
				"pos": Vector3(c.x, piling_center_y, c.y),
			})
		parts.append({
			"name": "PilingCenter",
			"size": Vector3(ICE_CENTER_PILING_WIDTH, piling_h, ICE_CENTER_PILING_WIDTH),
			"pos": Vector3(0.0, piling_center_y, 0.0),
		})
		parts.append({
			"name": "TransferDeck",
			"size": Vector3(size.x, ICE_DECK_THICKNESS, size.z),
			"pos": Vector3(0.0, ICE_UNDERCROFT_HEIGHT + ICE_DECK_THICKNESS * 0.5, 0.0),
		})
		body_base_y = ICE_DECK_TOP

	var body_h: float = maxf(60.0, size.y - body_base_y)
	var main_h: float = body_h * 0.55
	var tech_h: float = body_h * 0.08
	var upper_h: float = body_h - main_h - tech_h

	parts.append({
		"name": "MainMass",
		"size": Vector3(size.x, main_h, size.z),
		"pos": Vector3(0.0, body_base_y + main_h * 0.5, 0.0),
	})
	parts.append({
		"name": "TechBand",
		"size": Vector3(size.x * 0.88, tech_h, size.z * 0.88),
		"pos": Vector3(0.0, body_base_y + main_h + tech_h * 0.5, 0.0),
	})
	parts.append({
		"name": "UpperMass",
		"size": Vector3(size.x * 0.78, upper_h, size.z * 0.78),
		"pos": Vector3(0.0, body_base_y + main_h + tech_h + upper_h * 0.5, 0.0),
	})

	if size.y >= CROWN_SPIRE_MIN_HEIGHT:
		var spire_h: float = minf(120.0, size.y * 0.05)
		parts.append({
			"name": "CrownSpire",
			"size": Vector3(size.x * 0.22, spire_h, size.z * 0.22),
			"pos": Vector3(0.0, body_base_y + body_h + spire_h * 0.5, 0.0),
		})

	return parts


func _save_content(path: String, key: String, size: Vector3,
		foundation: String, mat: Material) -> bool:
	var root := Node3D.new()
	root.name = key.to_pascal_case()
	root.set_meta("gbx_size", size)
	root.set_meta("gbx_kind", "content")
	root.set_meta("gbx_foundation", foundation)

	var shared := Node3D.new()
	shared.name = "Shared"
	root.add_child(shared)
	shared.owner = root

	for part: Dictionary in _build_mass_parts(size, foundation):
		var mesh := BoxMesh.new()
		mesh.size = part["size"]
		var mi := MeshInstance3D.new()
		mi.name = part["name"]
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = part["pos"]
		shared.add_child(mi)
		mi.owner = root

	return _pack_and_save(root, path)


func _save_silhouette(path: String, key: String, size: Vector3,
		foundation: String, mat: Material) -> bool:
	var root := Node3D.new()
	root.name = "%sSilhouette" % key.to_pascal_case()
	root.set_meta("gbx_size", size)
	root.set_meta("gbx_kind", "silhouette")
	root.set_meta("gbx_foundation", foundation)

	var body := StaticBody3D.new()
	body.name = "StaticBody3D"
	body.collision_layer = CollisionLayers.WALL
	body.collision_mask = 0
	body.add_to_group("wall", true)
	root.add_child(body)
	body.owner = root

	for part: Dictionary in _build_mass_parts(size, foundation):
		var mesh := BoxMesh.new()
		mesh.size = part["size"]
		var mi := MeshInstance3D.new()
		mi.name = "Mesh_%s" % part["name"]
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = part["pos"]
		root.add_child(mi)
		mi.owner = root

		var box := BoxShape3D.new()
		box.size = part["size"]
		var cs := CollisionShape3D.new()
		cs.name = "Col_%s" % part["name"]
		cs.shape = box
		cs.position = part["pos"]
		body.add_child(cs)
		cs.owner = root

	return _pack_and_save(root, path)


func _pack_and_save(root: Node, path: String) -> bool:
	var packed := PackedScene.new()
	var err: Error = packed.pack(root)
	if err != OK:
		push_error("[CityGenerator] pack() failed for %s (%d)" % [path, err])
		root.free()
		return false
	err = ResourceSaver.save(packed, path)
	root.free()
	if err != OK:
		push_error("[CityGenerator] failed to save scene %s (%d)" % [path, err])
		return false
	return true


# ── Open-Scene Markers (editor only) ─────────────────────────────────────────

## Removes only generator-owned markers. Hand-owned markers without prefix survive.
func clear_generated_markers(container: Node3D) -> int:
	var removed: int = 0
	for child: Node in container.get_children():
		if String(child.name).begins_with(MARKER_PREFIX):
			container.remove_child(child)
			child.free()
			removed += 1
	return removed


func write_markers(container: Node3D, scene_root: Node,
		placements: Array[Dictionary], library: Dictionary) -> int:
	var written: int = 0
	for p: Dictionary in placements:
		var key: String = _library_key(p)
		if not library.has(key):
			continue
		var paths: Dictionary = library[key]

		var marker := Node3D.new()
		marker.set_script(load(BLOCKBASE_SCRIPT_PATH))
		marker.name = "%s%s" % [MARKER_PREFIX, p["id"]]
		marker.set("id", p["id"])
		marker.set("block_name", key)
		marker.set("district", p["district"])
		marker.set("scene_path", paths["content"])
		marker.set("silhouette_scene_path", paths["silhouette"])

		container.add_child(marker)
		marker.owner = scene_root
		marker.global_position = p["position"]

		var sil: Node = (load(paths["silhouette"]) as PackedScene).instantiate()
		sil.name = "SilhouettePreview"
		marker.add_child(sil)
		sil.owner = scene_root

		written += 1
	return written

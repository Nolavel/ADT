# =============================================================================
# city_layout.gd — CityLayout: вся логика генератора города.
#
# ЭТО НЕ ТОТ ФАЙЛ, КОТОРЫЙ ЗАПУСКАЮТ. Запускается generate_city.gd (File -> Run
# в редакторе) или generate_city_cli.gd (сухой прогон из CLI). Здесь только
# логика, общая для обоих.
#
# 10 x 10 x 4 km expansion (2026-12-24):
#   - 320 towers: a landmark, a core on the island, the rest thrown at an
#     uneven density field that thins out to sea (see SCATTER_* below).
#   - Belt 0: 1 landmark (3700 m) on Maruyama summit (peak ~3920 m < 4000 m).
#   - Belt 1: 55 inner core towers (rings 1-4, r=170..560 m, rock plinth),
#     each standing off its ring slot by up to CORE_JITTER.
#   - The rest, r=600..4550 m: rock plinth on dry ground, ice pilings on the
#     frozen sea (Y=45.0). Six spoke avenues stay open for transit.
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

const TOTAL_TOWERS: int = 320
const BELT1_TARGET: int = 55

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

const BELT1_RADII: Array[float] = [170.0, 300.0, 430.0, 560.0]
const BELT1_ARC_SPACING: float = 84.0

## How far a core tower may stand off its ring slot, metres.
const CORE_JITTER: float = 16.0

# ── Everything Outside the Core ──────────────────────────────────────────────
# NOT RINGS. The first pass set belts 2-4 on concentric circles with an even
# step, and from the air the city read as a dartboard. Now towers are thrown at
# a density field and kept where it says so: crowded at the island and thinning
# out to sea, heavier on some sides than on others, with satellite quarters
# standing on the ice and open bays between them.

const SCATTER_MIN_RADIUS: float = 600.0
const SCATTER_MAX_RADIUS: float = 4550.0
## Distance over which the crowd around the island thins out e times.
const SCATTER_FALLOFF_M: float = 620.0
const SCATTER_MAX_TRIES: int = 120000
## Street between two footprints: where it is crowded, and where it is empty.
const STREET_DENSE: float = 20.0
const STREET_SPARSE: float = 260.0
const QUARTER_COUNT: int = 11
const OUTER_DISTRICT_RADIUS: float = 3400.0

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

## Computes every tower placement without modifying disk or open scenes.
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

	placements.append_array(_scatter(
			summit, placements, seq_idx, TOTAL_TOWERS - placements.size()))

	_report_summary(placements)
	return placements


func _place_belt1(centre: Vector2, existing: Array[Dictionary],
		start_idx: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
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
			var slot_id: int = ring_i * 1000 + slot
			var pos: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius \
					+ Vector2(_hash_range(slot_id, 61, -CORE_JITTER, CORE_JITTER),
							_hash_range(slot_id, 67, -CORE_JITTER, CORE_JITTER))
			if _in_exclusion_zone(pos, half_fp):
				continue
			if not _is_dry_buildable(pos.x, pos.y, MAX_SLOPE_CORE):
				continue
			if not _is_clear(existing, pos, CORE_FOOTPRINT, 12.0) \
					or not _is_clear(taken, pos, CORE_FOOTPRINT, 12.0):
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


## Throws towers at the density field until `count` of them stand. Deterministic:
## every throw is a hash of its own number.
func _scatter(centre: Vector2, existing: Array[Dictionary],
		start_idx: int, count: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	var quarters: Array[Dictionary] = _make_quarters()
	for throw: int in SCATTER_MAX_TRIES:
		if taken.size() >= count:
			break
		var angle: float = TAU * _hash01(throw, 101)
		var radius: float = lerpf(SCATTER_MIN_RADIUS, SCATTER_MAX_RADIUS, _hash01(throw, 103))
		var offset: Vector2 = Vector2(cos(angle), sin(angle)) * radius
		var quarter: float = _quarter_strength(offset, quarters)
		var density: float = clampf(_island_density(radius, angle) + quarter, 0.0, 1.0)
		## Squared, or enough throws would fill the empty water in as well.
		if _hash01(throw, 107) > density * density or _on_spoke(angle, radius):
			continue

		var pos: Vector2 = centre + offset
		if maxf(absf(pos.x), absf(pos.y)) > WORLD_PLACEMENT_LIMIT_M:
			continue
		var terrain_y: float = _height_at(pos.x, pos.y)
		var is_rock: bool = _is_dry_buildable(pos.x, pos.y, MAX_SLOPE_CORE)
		if not is_rock and terrain_y >= ICE_SHORE_MAX_Y:
			continue
		var footprint: Vector2 = RIM_FOOTPRINT if is_rock else ICE_FOOTPRINT
		var street: float = lerpf(STREET_SPARSE, STREET_DENSE, sqrt(density))
		if _in_exclusion_zone(pos, footprint.x * 0.5) \
				or not _is_clear(existing, pos, footprint, street) \
				or not _is_clear(taken, pos, footprint, street):
			continue

		var seq: int = start_idx + taken.size()
		## Tall by the island and in the middle of a quarter, and never even.
		var reach: float = 1.0 - (radius - SCATTER_MIN_RADIUS) \
				/ (SCATTER_MAX_RADIUS - SCATTER_MIN_RADIUS)
		var peak: float = lerpf(600.0, 2500.0, reach) + 900.0 * quarter
		var height: float = clampf(
				peak * _hash_range(throw, 109, 0.35, 1.1), 300.0, 2800.0 if is_rock else 2300.0)
		if is_rock:
			taken.append(_make_placement("cty_%03d" % seq, pos.x, pos.y, height,
					footprint, "rock", "A2", terrain_y))
		else:
			var is_outer: bool = radius > OUTER_DISTRICT_RADIUS
			taken.append(_make_placement(
					("out_%03d" if is_outer else "ice_%03d") % seq, pos.x, pos.y, height,
					footprint, "ice", "ICE_OUTER" if is_outer else "ICE_INNER", SEA_LEVEL))

	if taken.size() < count:
		push_error("[CityGenerator] only %d of %d scattered towers found a place"
				% [taken.size(), count])
	return taken


## 0..1 for the city around the island itself: thinner with distance, and thinner
## or thicker by side. The two waves do not share a period, so no side repeats.
func _island_density(radius: float, angle: float) -> float:
	var side: float = 0.5 + 0.3 * cos(angle * 2.0 + TAU * _hash01(1, 113)) \
			+ 0.2 * cos(angle * 5.0 + TAU * _hash01(2, 113))
	return exp(-(radius - SCATTER_MIN_RADIUS) / SCATTER_FALLOFF_M) * lerpf(0.05, 1.5, side)


## Satellite quarters out on the ice: where, how wide, how crowded.
func _make_quarters() -> Array[Dictionary]:
	var quarters: Array[Dictionary] = []
	for i: int in QUARTER_COUNT:
		var angle: float = TAU * _hash01(i, 127)
		var radius: float = _hash_range(i, 131, 1750.0, 4100.0)
		quarters.append({
			"offset": Vector2(cos(angle), sin(angle)) * radius,
			"spread": _hash_range(i, 137, 110.0, 360.0),
			"strength": _hash_range(i, 139, 0.55, 1.0),
		})
	return quarters


func _quarter_strength(offset: Vector2, quarters: Array[Dictionary]) -> float:
	var strongest: float = 0.0
	for quarter: Dictionary in quarters:
		var away: float = offset.distance_to(quarter["offset"]) / float(quarter["spread"])
		strongest = maxf(strongest, float(quarter["strength"]) * exp(-0.5 * away * away))
	return strongest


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


func _in_exclusion_zone(pos: Vector2, half_fp: float) -> bool:
	var pad: float = half_fp + EXCLUSION_MARGIN
	return (pos.x >= EXCLUSION_MIN_XZ.x - pad and pos.x <= EXCLUSION_MAX_XZ.x + pad
			and pos.y >= EXCLUSION_MIN_XZ.y - pad and pos.y <= EXCLUSION_MAX_XZ.y + pad)


## No footprint of `towers` comes closer than `street` metres to this one.
func _is_clear(towers: Array[Dictionary], pos: Vector2, footprint: Vector2,
		street: float) -> bool:
	for tower: Dictionary in towers:
		var at: Vector3 = tower["position"]
		var apart: Vector2 = (Vector2(at.x, at.z) - pos).abs()
		var reach: Vector2 = (tower["footprint"] as Vector2 + footprint) * 0.5 \
				+ Vector2.ONE * street
		if apart.x < reach.x and apart.y < reach.y:
			return false
	return true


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

	## The spire is part of the height, not an extra on top of it: the landmark
	## is 3700 m to its tip, which is what keeps it under GAMEPLAY_HEIGHT.
	var spire_h: float = minf(120.0, size.y * 0.05) if size.y >= CROWN_SPIRE_MIN_HEIGHT else 0.0
	var body_h: float = maxf(60.0, size.y - body_base_y - spire_h)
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

	if spire_h > 0.0:
		parts.append({
			"name": "CrownSpire",
			"size": Vector3(size.x * 0.22, spire_h, size.z * 0.22),
			"pos": Vector3(0.0, body_base_y + body_h + spire_h * 0.5, 0.0),
		})

	return parts


## All parts as ONE mesh, because a mesh is a draw call: with a MeshInstance3D
## per part the skyline cost 1500 of them, against 500 for the old city.
func _build_mass_mesh(parts: Array[Dictionary]) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for part: Dictionary in parts:
		var box := BoxMesh.new()
		box.size = part["size"]
		var arrays: Array = box.get_mesh_arrays()
		var first: int = vertices.size()
		var offset: Vector3 = part["pos"]
		for vertex: Vector3 in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			vertices.append(vertex + offset)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			indices.append(first + index)

	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return mesh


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

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _build_mass_mesh(_build_mass_parts(size, foundation))
	mi.material_override = mat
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

	var parts: Array[Dictionary] = _build_mass_parts(size, foundation)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _build_mass_mesh(parts)
	mi.material_override = mat
	root.add_child(mi)
	mi.owner = root

	for part: Dictionary in parts:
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

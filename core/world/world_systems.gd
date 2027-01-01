# =============================================================================
# WorldSystems.gd — Autoload (singleton)
#
# Single source of truth for world geometry and session-wide state that must
# survive scene changes: spawn point, current district, world data path, and
# the lightweight vertical stratum classification (Doggerland / Manifold / Glare).
#
# World bounds: 10000 x 10000 m XZ, 4000 m ceiling above world Y 0.
#   - Centered Aogashima island (3500 x 3500 m static HeightMapShape3D).
#   - Surrounding frozen sea shelf (10000 x 10000 m floor collider at SEA_LEVEL).
#
# Vertical strata are pure math only (no InstancePlaceholder layer streaming
# in StreamingSystems yet). Boundaries sit at 1000 m and 2500 m with hysteresis
# so altitude-driven fog and lighting never flicker while hovering near a deck.
#
# No physics nodes (Area3D, etc.) — pure position math only.
# =============================================================================

extends Node

# ── Signals ───────────────────────────────────────────────────────────────────

signal district_changed(new_district: String)
signal spawn_point_updated(point: Vector3)
signal stratum_changed(old_stratum: Stratum, new_stratum: Stratum)


# ── Types ─────────────────────────────────────────────────────────────────────

enum Stratum { DOGGERLAND, MANIFOLD, GLARE }


# ── World Constants ───────────────────────────────────────────────────────────

## Outer XZ gameplay bounds enforced by WorldBorderGuardSystem and drawn by
## WorldBorderDebugSystem. Matches the 10 x 10 km frozen sea collider.
const WORLD_ZONE_SIZE: Vector2 = Vector2(10000.0, 10000.0)

## Vertical ceiling above world Y 0. The Maruyama landmark (3700 m on ~220 m
## summit) peaks around 3920 m, leaving clearance below the ceiling.
const GAMEPLAY_HEIGHT: float = 4000.0

## World Y elevation of the ocean / frozen sea shelf.
const SEA_LEVEL: float = 45.0
## Where people walk over the ice: at the feet of the towers, whose piles leave 34 m open
## under them. The tubes run just below it, the ring line of the metro 9.5 m above.
const DECK_LEVEL: float = 82.5
## And where they walk in the two upper strata: beside the ring of the tube and M3, and
## clear of the second clouds.
const MANIFOLD_LEVEL: float = 1547.5
const GLARE_LEVEL: float = 2697.5
const DECK_LEVELS: Array[float] = [DECK_LEVEL, MANIFOLD_LEVEL, GLARE_LEVEL]
## Horseshoes of the Glare hang at heights of their own (Horseshoe). Whoever stands on one is on the
## level of the Glare as well.
const HANGING_DECKS: Array[float] = [2669.5, 2727.5, 2741.5, 2793.5]

## Side length of the centered Aogashima island terrain mesh.
const ISLAND_EXTENT_M: float = 3500.0

## Vertical stratum ceilings and transition bands (world Y, metres).
const STRATUM_DOGGERLAND_TOP: float = 1000.0
const STRATUM_MANIFOLD_TOP: float = 2500.0
const STRATUM_HYSTERESIS: float = 45.0
const STRATUM_FOG_BAND_HALF_HEIGHT: float = 150.0

const DISTRICT_A1: Vector2 = Vector2(0.0,    1600.0)
const DISTRICT_A2: Vector2 = Vector2(2000.0, 6000.0)
const DISTRICT_A3: Vector2 = Vector2(6000.0, 8600.0)


# ── Session State ─────────────────────────────────────────────────────────────

## Точка появления игрока — ТОЧКА НА ПОЛУ, подъём капсулы делает
## `world.gd`'s SPAWN_CLEARANCE. Рядом с тестовым кластером (ночлежка, толпа,
## ховер, дроны), чтобы прогон начинался у того, что проверяется. 130.062 —
## рельеф в этой точке по запечённой карте высот, с учётом сдвига
## TerrainStaticBody 0.55.
##
## Это значение — только запасное. `world.gd` перезаписывает его
## `world_data.spawn_point`, если тот не нулевой, поэтому настоящий спавн
## живёт в `data/world_data.tres` и обязан совпадать с этим числом.
##
## ВРЕМЕННО. Кластер стоит на западном склоне Маруямы, который ТЗ оставляет
## незастроенным; переставлять его — работа в редакторе, по месту, вместе с
## расстановкой на шаге 5. Это отладочный спавн, а не проектное решение.
var spawn_point: Vector3 = Vector3(220.0, 130.062, -140.0)

var world_data_path: String = "res://data/world_data.tres"

var current_district: String = ""
var current_tower_id: String = ""
var current_stratum: Stratum = Stratum.DOGGERLAND


# ── Session API ───────────────────────────────────────────────────────────────

func set_spawn_point(point: Vector3) -> void:
	spawn_point = point
	spawn_point_updated.emit(point)
	print("[WorldSystems] Spawn point: ", point)


func set_current_district(district: String) -> void:
	if district == current_district:
		return
	current_district = district
	district_changed.emit(district)
	print("[WorldSystems] District: ", district)


## Which of DECK_LEVELS lies at that height, -1 for none.
func find_deck_level(height: float) -> int:
	for i in DECK_LEVELS.size():
		if absf(height - DECK_LEVELS[i]) < 2.0:
			return i
	return Stratum.GLARE if absf(height - get_deck_height(height)) < 2.0 else -1


## How high the deck lies that is nearest to that height.
func get_deck_height(height: float) -> float:
	var nearest := DECK_LEVELS[0]
	for deck: float in DECK_LEVELS + HANGING_DECKS:
		if absf(deck - height) < absf(nearest - height):
			nearest = deck
	return nearest


## Raw stratum lookup without hysteresis — use for static placement or teleports.
func get_stratum_by_height(height_y: float) -> Stratum:
	if height_y < STRATUM_DOGGERLAND_TOP:
		return Stratum.DOGGERLAND
	if height_y < STRATUM_MANIFOLD_TOP:
		return Stratum.MANIFOLD
	return Stratum.GLARE


## Human-readable district label for debug UI and logs.
func get_stratum_name(stratum: Stratum) -> String:
	match stratum:
		Stratum.DOGGERLAND:
			return "Doggerland"
		Stratum.MANIFOLD:
			return "Manifold"
		Stratum.GLARE:
			return "Glare"
	return "Unknown"


## Updates current_stratum from the active anchor's altitude using hysteresis
## around each boundary. Multi-band jumps (e.g. teleport) settle in one call.
func update_anchor_altitude(height_y: float) -> Stratum:
	var target: Stratum = current_stratum
	match current_stratum:
		Stratum.DOGGERLAND:
			if height_y >= STRATUM_MANIFOLD_TOP + STRATUM_HYSTERESIS:
				target = Stratum.GLARE
			elif height_y >= STRATUM_DOGGERLAND_TOP + STRATUM_HYSTERESIS:
				target = Stratum.MANIFOLD
		Stratum.MANIFOLD:
			if height_y >= STRATUM_MANIFOLD_TOP + STRATUM_HYSTERESIS:
				target = Stratum.GLARE
			elif height_y < STRATUM_DOGGERLAND_TOP - STRATUM_HYSTERESIS:
				target = Stratum.DOGGERLAND
		Stratum.GLARE:
			if height_y < STRATUM_DOGGERLAND_TOP - STRATUM_HYSTERESIS:
				target = Stratum.DOGGERLAND
			elif height_y < STRATUM_MANIFOLD_TOP - STRATUM_HYSTERESIS:
				target = Stratum.MANIFOLD

	if target != current_stratum:
		var old_stratum: Stratum = current_stratum
		current_stratum = target
		stratum_changed.emit(old_stratum, target)
		print("[WorldSystems] Stratum: %s -> %s (y=%.1f)" % [
			get_stratum_name(old_stratum),
			get_stratum_name(target),
			height_y,
		])
	return current_stratum


## Returns 0.0..1.0 proximity to either inter-stratum fog deck (1000 m / 2500 m)
## with smooth cubic falloff across STRATUM_FOG_BAND_HALF_HEIGHT.
func get_fog_band_factor(height_y: float) -> float:
	var dist_low: float = absf(height_y - STRATUM_DOGGERLAND_TOP)
	var dist_high: float = absf(height_y - STRATUM_MANIFOLD_TOP)
	var nearest: float = minf(dist_low, dist_high)
	if nearest >= STRATUM_FOG_BAND_HALF_HEIGHT:
		return 0.0
	var t: float = 1.0 - (nearest / STRATUM_FOG_BAND_HALF_HEIGHT)
	return t * t * (3.0 - 2.0 * t)


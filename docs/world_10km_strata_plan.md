# World 10 × 10 × 4 km & Strata Expansion Plan

Status: **Approved (2026-12-24)** — Phases 1 & 2 in progress on branch `world-10km-strata`.

## Goals & Approved Decisions

1. **World bounds:** Expand from `3500 × 3500 × 1250 m` to **`10000 × 10000 × 4000 m`** (`WORLD_ZONE_SIZE = Vector2(10000.0, 10000.0)`, `GAMEPLAY_HEIGHT = 4000.0`, `SEA_LEVEL = 45.0`).
2. **Island center (approved):** Keep Aogashima centered at `(0, 0)` at its existing `3500 × 3500 m` scale and heightmap coordinates so `spawn_point = Vector3(220.0, 130.062, -140.0)`, `DoggerlandCrowdBlock`, `LodgingRoom`, `HoverTest`, `Carbine`, and the four `PoliceDrone` instances remain grounded and intact.
3. **Frozen sea around the island:** Separate `10 × 10 km` walkable/landing ice shelf at `Y = 45.0` (visual plane `14 × 14 km` fading into dark open water near the outer breakup radius), built outside the 41 MB `world/aogashima/aogashima_island.tscn`. Legacy `OceanSurface` is hidden and `WaterImpassableZone` is disabled cleanly at runtime. Visual style strictly follows `docs/3D_ART_BIBLE.md` (stylized painterly industrial planes, fractured ice plates, dirty brine/oil shore band — no photorealistic snow/mirror).
4. **220 skyscrapers with ice pilings:** Radial-ring + 6-spoke avenue layout up to `~3700 m` landmark height on Maruyama (peak `~3920 m < 4000 m` ceiling). Four belts:
   - **Belt 0 — Landmark (1 tower):** Maruyama summit, `3700 m`, rock plinth foundation.
   - **Belt 1 — Inner core (rings 1–4, ~55 towers):** `1400–3200 m`, rock plinth foundation, `district = "A1"`.
   - **Belt 2 — Rim & outer slopes (rings 5–9, ~74 towers):** `600–2200 m` (occasional rim beacons up to `2800 m`). Dry buildable island cells use rock plinth (`district = "A2"`); submerged coastal cells use ice pilings (`district = "ICE_SHORE"`).
   - **Belt 3 — Inner ice-piling belt (rings 10–14, ~65 towers):** Directly on the frozen sea (`Y = 45.0`), `400–1600 m` (hubs flanking spokes up to `2200 m`), `district = "ICE_INNER"`, open 34 m undercroft between 4 corner caissons + central service caisson.
   - **Belt 4 — Outer ice outposts (rings 15–17, remaining towers to exact 220):** Flanking the 6 radial spokes up to `~4450 m`, `300–1100 m`, `district = "ICE_OUTER"`, ice-piling foundations.
   - **Test-cluster exclusion zone:** `X ∈ [90, 260], Z ∈ [-165, -40]` (plus half-footprint and 15 m safety margin) stays clear of tower footprints so the hand-placed crowd and `spawn_point` are never buried.
5. **Vertical strata (lightweight math, no `InstancePlaceholder` layers yet):**
   - `Doggerland`: `Y = 45 – 1000 m` (caldera, frozen sea, pilings; human-heavy danger, slow reports).
   - `Manifold`: `Y = 1000 – 2500 m` (mid-tower massing, hover-metro ring, mixed BRPD air patrols).
   - `Glare`: `Y = 2500 – 4000 m` (upper spires & landmark crown; dense infrastructure/air patrols).
   - `STRATUM_HYSTERESIS = 45.0` around boundaries; `STRATUM_FOG_BAND_HALF_HEIGHT = 150.0`.
6. **Inter-stratum fog (approved hybrid):** Shader-driven double cloud/inversion decks at `Y ≈ 1000 m` and `Y ≈ 2500 m` plus altitude-blended `EnvironmentLightingSettings` profiles (`doggerland`, `manifold`, `glare`) and local `env.fog_density` bump inside each band. Forward+ `FogVolume` stays optional pending FPS measurement on target integrated graphics (~55 FPS).
7. **Futurama-style pneumatic tubes (upcoming Phase 4):** `Path3D` spline network (4 vertical shafts piercing both fog decks, Manifold ring at `Y ≈ 1500 m`, 6 ice radial branches at `Y ≈ 65–100 m`), `TubeStation` triggers on `CollisionLayers.TRANSPORT_TRIGGERS`, `TubeTransitSystem` in `WORLD_SYSTEM_SCRIPTS` driving `PlayerState.Mode.TUBE_TRANSIT`, upgraded `TubeTransitCameraComponent`, ambient capsules, and future `IrisAccess` seam at inter-stratum stations.
8. **Public transit & stratified BRPD patrols (upcoming Phase 5):** Two closed `HoverMetro` rings (ice ring `Y ≈ 85 m`, Manifold ring `Y ≈ 1650 m`), `AIHoverController` feeding `HoverBase.set_move_intent()` for `HoverBus` shuttles and BRPD patrol hovers, `MultiMesh` distant air traffic, and altitude-graded patrol density preserving the minute-1 Doggerland rule.

## Coordination Boundary with Claude Code

Active GitHub PRs at branch creation:
- **PR #67 (`godot-4.8`)** — Godot 4.8 upgrade and Forward+ `render_probe.sh` (base of `world-10km-strata`).
- **PR #68 (`npc-recognition`)** — Touches `npc/`, `player/`, `core/equipment/`, `docs/architecture/npc_and_incidents.md`, `docs/NOW.md`, `CHANGELOG.md`.

**File boundary:**
- **Claude owns:** `npc/`, `player/`, `core/equipment/`, `docs/architecture/npc_and_incidents.md`.
- **This branch owns:** `core/world/` (excluding `streaming_systems.gd` radii/budgets), `world/frozen_sea/`, `world/world.tscn` (`FrozenSea` wiring only), `camera/camera_follow.tscn` (`far` clip), `core/controllers/transport/base/hover_base.gd` (`set_border_vertical_bias`), `vfx/shaders/`, `tools/city_generator/`, generated `world/{content,silhouettes}/blocks/city/*_{rock,ice}*.tscn`, and `data/world_data.tres`.
- **Untouched by design:** `world/aogashima/aogashima_island.tscn` (41 MB static asset), legacy `twr_48x48_h*.tscn` scenes referenced by `core/map_source/map_source.tscn`, and `core/world/streaming_systems.gd`.

### Open Question for Claude Code — `StreamingSystems`

Stan asked to check with Claude before changing streaming settings:
- With the world now `10 × 10 km` and **220** towers (including ~90 ice-piling towers up to `~4.45 km` radius), should we:
  - **(a)** Keep `BLOCK_STREAM_RADIUS = 400.0`, `BLOCK_UNLOAD_RADIUS = 500.0`, `MAX_CONCURRENT_LOADS = 2`, `INSTANTIATION_BUDGET_PER_FRAME = 1`, and keep the `InstancePlaceholder` per-stratum layer pipeline **off** until real tower interiors exist?
  - **(b)** Raise `BLOCK_STREAM_RADIUS` / `BLOCK_UNLOAD_RADIUS` (e.g. `600.0 / 750.0`) for `65 m/s` hover flight across the wider ice belt?

`core/world/streaming_systems.gd` is deliberately untouched on this branch until that decision is made.

## Implementation Phases

- [x] **Plan & branch** — `docs/world_10km_strata_plan.md` on `world-10km-strata`.
- [ ] **Phase 1 — Scale & strata math** — `WorldSystems` (`10000×10000×4000`, `SEA_LEVEL`, `Stratum` enum + hysteresis + `stratum_changed` + fog-band helper), `HoverBase.set_border_vertical_bias()`, `WorldBorderGuardSystem` (XZ margin `350 m` + Y ceiling push), `WorldBorderDebugSystem` (strata rings at `1000 m` & `2500 m`), `CameraFollow.far = 11000.0`.
- [ ] **Phase 2 — Frozen sea & 220 skyscrapers** — `frozen_sea.gdshader`, `FrozenSea` scene/script wired into `world.tscn`, coastal frost tint in `aogashima_terrain.gdshader`, `CityLayout` 4-belt 220-tower generator with rock plinths & open-undercroft ice pilings, baked scene library and `data/world_data.tres`.
- [ ] **Phase 3 — Inter-stratum fog & lighting** — 3 `EnvironmentLightingSettings` profiles (`doggerland`, `manifold`, `glare`) with height blending + 2 shader cloud/inversion decks at `Y ≈ 1000 m` and `Y ≈ 2500 m`.
- [ ] **Phase 4 — Pneumatic tube network** — `Path3D` shafts, Manifold ring, ice radial branches, `TubeStation`, `TubeTransitSystem`, upgraded `TubeTransitCameraComponent`, ambient capsules.
- [ ] **Phase 5 — Public transit & BRPD patrols** — 2 `HoverMetro` rings, `AIHoverController` on `HoverBase` (`HoverBus` shuttles & BRPD patrol hovers), `MultiMesh` distant air traffic.

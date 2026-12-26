# World 10 × 10 × 4 km & Strata Expansion Plan

Status: **Approved (2026-12-24)** — Phases 1-5 done on branch `world-10km-strata`; FPS on real hardware still to be measured.

## Goals & Approved Decisions

1. **World bounds:** Expand from `3500 × 3500 × 1250 m` to **`10000 × 10000 × 4000 m`** (`WORLD_ZONE_SIZE = Vector2(10000.0, 10000.0)`, `GAMEPLAY_HEIGHT = 4000.0`, `SEA_LEVEL = 45.0`).
2. **Island center (approved):** Keep Aogashima centered at `(0, 0)` at its existing `3500 × 3500 m` scale and heightmap coordinates so `spawn_point = Vector3(220.0, 130.062, -140.0)`, `DoggerlandCrowdBlock`, `LodgingRoom`, `HoverTest`, `Carbine`, and the four `PoliceDrone` instances remain grounded and intact.
3. **Frozen sea around the island:** Separate `10 × 10 km` walkable/landing ice shelf at `Y = 45.0` (visual plane `24 × 24 km`, so that no corner of it shows from the Glare, fading into dark open water near the outer breakup radius), built outside the 41 MB `world/aogashima/aogashima_island.tscn`. Legacy `OceanSurface` is hidden and `WaterImpassableZone` is disabled cleanly at runtime. The ice uses broad wind-scoured areas, irregular pressure seams, matt frost and a brine band. One seamless 512² FastNoiseLite texture supplies several scales of variation in world XZ. Fine veins soften with pixel footprint. Gloss falls off with view distance. Surface normals change shading only. Check at (1539, 84.1, 279) and (1608, 46.7, 222) in daylight.
4. **320 skyscrapers with ice pilings** (Stan, 2026-12-24: 100 more, uneven, and laid out the way architects do it). Every tower has a reason to stand where it does; the numbers live in `tools/city_generator/city_layout.gd`.
   - **Landmark (1):** Maruyama summit, `3700 m` to the tip of the spire, peak `3920 m`. The line of sight from the spawn point to it is kept clear.
   - **Core (44):** rings 170–560 m on the island, `1400–3200 m`, rock plinth, `district = "A1"`, each tower off its slot by up to 16 m.
   - **Fingers:** the city grows along five of the six spokes, which are also the tube and metro lines, to unequal lengths; the sixth side is left as an open bay. After [Copenhagen's Finger Plan, 1947](https://observatorio2030.com/sites/default/files/2019-11/BP_98_1947_DK_26_The%20Finger%20Plan.pdf): growth along rail, open land between.
   - **The Axis (north-east):** one finger carries the city 4.4 km out to sea, with quarters branching off at right angles and a second skyline at its end. After [Kenzo Tange's Plan for Tokyo, 1960](https://archeyes.com/plan-tokyo-1960-kenzo-tange/): a linear spine across the bay instead of rings round a centre, housing at right angles to it.
   - **Stations:** a quarter every ~560 m along a finger, tallest beside the stop and stepping down with distance ([tall buildings and transit in Hong Kong](https://www.mdpi.com/2075-5309/12/2/197)). **These are the places for Phase 4 tube stations and Phase 5 metro stops**; `_make_quarters()` holds them.
   - **Walled quarter (16):** a 4×4 block with 9 m lanes and one flat 600 m roofline off the south shore, `district = "ICE_WALLED"`. After [Kowloon Walled City](https://en.wikipedia.org/wiki/Kowloon_Walled_City), capped at 14 storeys by the airport's flight path. Everywhere else streets are at least 25 m, the usual minimum between tall buildings.
   - Dry ground gets a rock plinth (`A2`), the frozen sea ice pilings with an open 34 m undercroft (`ICE_INNER`, beyond 3400 m `ICE_OUTER`).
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

### Where transit runs, and what it may not touch

`tools/city_generator/city_layout.gd` leaves **six avenues and one ring boulevard
(radius 1650 m) open, 36 m between facades**, corners included. Anything that flies or
hangs below the clouds keeps to them; every other circle or straight line through the
city goes through towers. `core/world/ground/ground_height.gd` gives the height of the
ground before physics can answer, and `lay_over()` lifts a line over the hills.

- **Tubes** climb the caldera rim. A station stands on the ground under its line, or on the deck
  over it, and is joined to it by a leg of its own; in the sky it is a platform with a parapet. The Maruyama
  hub stands beside the landmark, the finger shafts beside their first station.
- **The metro** takes the boulevard (M1, `Y 92`) and the Axis avenue (M2, `Y 121`). M2 starts
  in the Caldera 100 m from the spawn and passes under the rim in a tunnel. Out on the ice it
  lies 7.5 m to the right of the avenue's middle: the tube has that. No track: hoops at intervals.
- **The sea is empty.** People walk on decks (`docs/architecture/transit.md`): at `Y 82.5` beside
  M1, along every finger, round the towers and over the bridges between them; at `Y 1547.5` in the
  Manifold, where bus B3 flies at `Y 1571`; at `Y 2697.5` in the Glare. The shafts end there.
- **Over the decks**: finger lanes at `Y 98`, bus B2 at `Y 106`, the ring lanes at `Y 114`. **Under
  them**: a ring lane at `Y 62`. In the caldera bus B1 at `Y 137` and cars at `Y 147`. **BRPD** has
  the boulevard from `Y 195` up.
- **Arteries** cross at different heights and never meet. In Doggerland over the ground: straight
  along X 140 m, along Z 172 m, the ring 204 m, the fingers 236 m, a second ring 268 m. In the
  Manifold `Y 1455 / 1490 / 1625 / 1660 / 1692`, in the Glare the ring at `Y 2760` and three ways out
  at `Y 2795`. The helix round Maruyama has radius 74 m up and 92 m down. **Whatever is built up
  there keeps off them**: `ArteryPlanner` has the numbers.
- **A BRPD call** takes the shortest way between the towers (`AirRoutes`, one flat map of
  the whole city, `core/world/navigation/`), over the rim and down onto the scene: 20 s on
  the near ice, 50 s to the spawn, then back the same way. Every stratum answers its own
  calls. **Whatever else has to fly somewhere asks `AirRoutes.between()`**; a hover
  steers straight and stops dead against a wall.
- **NPCs** go round station platforms. Ground they should walk on has to be a collider
  that stands there before Ring 0: `docs/architecture/npc_and_incidents.md`, Navigation.

**Changing to the Manifold Sky Ring.** The shaft and ring stops on fingers 0, 2 and 5
face each other along local +Z. The network builds one guarded span per pair.
Only the edge facing that span opens. Station signs show the current and next
finger in ring order. The Maruyama shaft has no direct connection to the ring.
Hold Shift while confirming a ride to descend at a middle landing.

### Ice at the waterline

At StreamingSystems.initialized, FrozenSea samples crossings of the terrain height
grid with sea level. A six-cell falloff follows the inlets. A separate 1280²
nearest-filtered atlas covers 10240 m. Each texel points to the closest stamped
support at its centre. Coordinates wrap every 48 m to preserve local precision.
Keep these scales in sync with frozen_sea.gdshader. Closely spaced piles can
share a texel. The atlas is for shading only, never for navigation.

The tide mark in tower_facade.gdshader assumes the 20 m buried segment in
CityLayout. Copies batches the scattered fragments into 180 m cells with a
245 m visibility range. Check the east coast from (1410,82,275) and the piling
from (1541,47.2,254). Keep ice footsteps and the landing plane intact.

### Tower shells and sight lines

`world/city_lights/tower_shell.gd` fits the baked wall, using the actual transfer deck,
technical floor and spire heights. The cache keys on scene path, structural family
and the local elevations of the Manifold and Glare walks that cross this tower.
Stop decorative uprights 1.5 m below each upper deck and resume 5 m above it.
One opaque surface carries three index sets. From afar keep the original openings and
the roof fins, then add the machinery and uprights, then narrow reveals at street level.
The fins and stepped plant rooms add shapes to the existing wall body. Trim is decorative.
Content borrows this mesh from Ring 0, retaining its own material override.

`TowerCores` is a single static occluder made from the split main and upper wall boxes,
inset 40 cm per side. Never occlude a passage, undercroft or bridge with the tower AABB.
Streaming restores the viewport's previous culling setting at reset. Check both a dense
flight corridor and the open deck when profiling. On a clear horizon little is hidden.
Door canopies follow `DeckPlates.doors` used by the crowd. They share its existing
door batch and add neither a light nor a player prompt.

The facade shader groups towers by 380 m neighbourhoods in world XZ. The balance
shifts from smoked glass to pale panels between radii 750 and 1550 m. Glazed wings
and mechanical galleries span several floors so they remain readable as individual
windows fade. Clerestories above the lower deck use the existing dusk signal.

### Relay Three

Follow the walk to (1535.72, 82.5, 285.38). Look along the wall for three amber
bars above the canopy, then approach the warm patch on the floor. The blade faces
both ways. Only the four door transforms pointing out from the tower centred at
(1507.721, 82.5, 285.378) carry this treatment. If the tower moves, update the
anchor in DeckBuilder. Fittings share one opaque MultiMesh per occupied cell,
visible to 240 m. Each door has one shadowless cone fading from 32 to 48 m.
Keep the door itself on the crowd route and free of player prompts.

The east walk has two runs of corrugated windbreak on its outer rail. The shorter
repair panel and mismatched paint face the walk. The 2.5 m opening is a sight
line over the existing rail, never a way off the deck. Keep the sheets on WALL.

Sight check in a disposable world instance: face a witness at (1541, 82.5, 315.2)
towards yaw -2.7 radians. Keep the player standing at X 1537.4 on the deck.
Call PerceptionComponent.observe_player() at Z 311.8, 306.5, 302.0 and back.
Expect visible, hidden, visible, hidden, visible. This tests immediate perception
from one angle. Existing reports and other observers are unaffected.

### The city at night

- **Windows are drawn, not lit**: `vfx/shaders/tower_facade.gdshader` gives them emission,
  no light sources, no extra draw calls. `city_layout.gd` bakes into every tower mesh
  where on which face a point is (UV and UV2 in metres, COLOR.r the kind of face). A new
  part needs a face tag in `SIDE_FACES` or the runtime shell (tags 7–11).
- **The lower, the darker** (`docs/core_loop.md` §10): on the ground about one window in
  six is lit, sodium and tungsten; at the top two in three, cold white, all night.
- **The clock**: `city_lights_curve` in `EnvironmentLightingSettings`. First windows at
  16:00, most at 20:00, few at 02:30, none after 08:15. `EnvironmentLightingSystem` puts it
  into the global uniform `city_lights` for every shader that wants it. It says how much of the
  city is awake. **Lamps, beacons and the edges of the decks go by dusk**, a quarter of it
  (`smoothstep(0.0, 0.25, city_lights)`): nobody puts them out at three in the morning.
- **`RoofBeacons`** (`world/city_lights/`): one MultiMesh, a red light on every roof and a
  white one on Maruyama. The shader pulses them as a wave running out from it at 900 m/s.
- **Day facades** share concrete and recessed window colours between a block and
  its silhouette. Press `]` to see the original streaming colours in daylight.
  Both views converge as the clock brings up the night lighting.

To tune: the curve, and the uniforms in `assets/tres/tower_facade_*.tres` (keep the two
materials the same, or blocks pop when they load).

### `StreamingSystems` radii — answered 2026-12-24 (Claude Code)

**Keep `400 / 500`, and no `InstancePlaceholder` layers until towers have interiors.** Measured by flying 2.5 km over the city at 65 m/s:

| Radii | Content goes live at | Queued to live, median / p95 | Live at once |
|---|---|---|---|
| 400 / 500 | 349–400 m, over 5 s ahead | 7 / 22 ms | 34 |
| 600 / 750 | 550–600 m | 12 / 35 ms | 67 |

The pipeline is nowhere near its budget, and content shares its silhouette mesh, so a larger radius only doubles what is live. Ask again when interiors land; the question then is load time times 65 m/s, not the size of the map.

## Implementation Phases

- [x] **Plan & branch** — `docs/world_10km_strata_plan.md` on `world-10km-strata`.
- [x] **Phase 1 — Scale & strata math** — `WorldSystems` (`10000×10000×4000`, `SEA_LEVEL`, `Stratum` enum + hysteresis + `stratum_changed` + fog-band helper), `HoverBase.set_border_vertical_bias()`, `WorldBorderGuardSystem` (XZ margin `350 m` + Y ceiling push), `WorldBorderDebugSystem` (strata rings at `1000 m` & `2500 m`), `CameraFollow.far = 11000.0`.
- [x] **Phase 2 — Frozen sea & 320 skyscrapers** — `frozen_sea.gdshader`, `FrozenSea` scene/script wired into `world.tscn`, coastal frost tint in `aogashima_terrain.gdshader`, `CityLayout` 320-tower generator with rock plinths & open-undercroft ice pilings, baked scene library and `data/world_data.tres`.
- [x] **Phase 3 — Inter-stratum fog & lighting** — 3 `EnvironmentLightingSettings` profiles (`data/environment/lighting_{doggerland,manifold,glare}.tres`) tuned to 10 km fog density (`0.00018–0.0009` base, peak `0.0038/0.0028` inside bands), altitude-blended `EnvironmentLightingSystem`, and paired painterly shader decks (`StrataFogDecks` at `Y=1000/1035` & `Y=2500/2535`).
- [x] **Phase 4 — Pneumatic tube network** — `TubeRouteData`, `TubeStation` (`CollisionLayers.TRANSPORT_TRIGGERS`, hold-to-board, `requires_iris_check` seam), `TubeNetworkSystem` (spawn feeder, 5 active finger lines matching city stations, 4 vertical express shafts, Manifold ring, merged `ArrayMesh` + clamp `MultiMesh` + 48 ambient capsules, `TUBE_TRANSIT` ride flow), and upgraded `TubeTransitCameraComponent` (`InputSystems.get_look_delta()`). Rebuilt on 2026-12-26 as pods one walks into: `docs/architecture/transit.md`.
- [x] **Phase 5 — Public transit & BRPD patrols** — `AIHoverController` driving `HoverBase.set_move_intent()`, `HoverMetroSystem` (3 lines, rebuilt on 2026-12-25 so that one can ride them: `docs/architecture/transit.md`), and `CityTrafficAndPatrolSystem` (13 stratified BRPD cruisers dispatching on `IncidentRegistry`; its sky lanes became `ArteryTraffic`).

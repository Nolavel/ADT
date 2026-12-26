# Lower Doggerland — Terraced Low-Rise District Plan

Status: **Concept approved, pilot block in progress (`world-10km-strata`)**

## Concept & Blueprint References

![Street view looking uphill along a tight terraced Doggerland canyon](concepts/doggerland_lower/doggerland_slum_street.jpg)
![Aerial view of cascading rooftops used as hover-car parking decks](concepts/doggerland_lower/doggerland_rooftop_aerial.jpg)
![Cross-section A-A' and top-down urban block plan B-B'](concepts/doggerland_lower/doggerland_plan_and_section.jpg)

> **Elevation note for the schematic:** the blueprint graphic above illustrates the structural
> principle (retaining walls, diagonal stilts, cantilevered overhangs, `3 m` sidewalks, staggered
> `5 × 7 m` hover pads, exterior stair cores). On the actual Aogashima terrain the coastal-to-caldera
> slope spans `Y ≈ 45 m` (frozen sea) to `Y ≈ 220 m` (rim), with `spawn_point` at `(220, 130, -140)`.
> In implementation, each 2–3 storey terrace steps **`8–12 m`** vertically rather than the illustrative
> `30 m` intervals drawn on the sheet.

## Visual & Social Character (`docs/3D_ART_BIBLE.md`)

Lower Doggerland is the poorest, most neglected tier beneath the cold-lit megatowers:

- **Style lock:** stylized middle-poly painterly realism / graphic sci-fi (late-70s/80s industrial
  Syd Mead massing + Disco Elysium painterly planes). Muted slate-grey concrete, rust ochre,
  oil-stained basalt, faded cream, warm sodium-amber pools, and sparse worn teal accents. No
  generic purple/cyan neon soup, no photorealism, no toy low-poly.
- **Two-layer parasitic growth:** brutalist poured-concrete base plinths and retaining walls grip
  the volcanic rock; asymmetrical rusty corrugated-steel / container-style shacks, patched awnings,
  dripping condensate pipes, and sagging cable bundles cling above and to the sides.
- **Vertical class contrast:** dim warm sodium bulbs (~1 in 6 lit windows per
  `docs/world_10km_strata_plan.md`) below, massive featureless cold-lit monoliths rising into
  inversion fog at `Y = 1000 m` overhead.
- **Cars as scarce privilege:** streets are strictly pedestrian (walkers, food stalls, drains);
  hover-car parking lives up on flat concrete roofs behind rusted guardrails.

## Engineering Dimensions (Grounded in Engine Contracts)

| Element | Dimension / Rule | Rationale |
|---|---|---|
| **Height & terrace step** | `2–4` storeys, `8–12 m` step | Hugs Aogashima slopes without giant blank foundation slabs; preserves contrast against `1400–3700 m` towers. |
| **Pedestrian alleys** | `2.8–3.5 m` clear (main spine `6 m`) | `WorldNavigationSystem` keeps **`1.0 m`** wall clearance (`docs/architecture/npc_and_incidents.md`). Anything narrower than `2.5 m` blocks NPC routing. |
| **Claustrophobia without bugs** | Cantilevers & awnings at `Y = 2.6–3.2 m` | Feels cramped and oppressive overhead while leaving ground walking width and TPS camera clear. |
| **Rooftop hover pads** | **`5.0 × 7.0 m`** per pad | Redesigned `HoverCar` is `~2.6 × 5.1 m` (`~3.8 m` span with gullwing doors open); leaves landing tolerance and exit room on both sides. |
| **Vertical approach cones** | Staggered across tiers; zero cables over pads | Hover-cars descend and climb vertically without clipping adjacent roofs or overhead utility trunks. |
| **Roof ↔ street access** | Exterior steel stairs / `<= 24°` `FLOOR` ramps | Keeps roofs walkable and navigable; all ground/ramp colliders stand before Ring 0 navmesh bake. |
| **Sidewalk alcoves** | `2.2 × 4.0 m` recessed pockets | Fits `Stall` food stands, dumpsters, and witness sight-break cover without choking pedestrian flow. |

## Why This Approach Beats Alternatives

| Alternative | Weakness | Why Terraced Cascade Wins |
|---|---|---|
| **Flat slabs / plinth blocks** | Erases volcanic island silhouette; spawns massive dead retaining cliffs | Steps down the slope via stilts & retaining walls — every corner gives a fresh elevation read. |
| **Ultra-narrow `1.5–2 m` alleys** | Breaks `1.0 m` navmesh clearance; NPC jamming & camera wall-clipping | `2.8–3.5 m` floor + overhanging 2nd floor achieves visual tightness with reliable navigation. |
| **Ground-level car lots** | Consumes scarce slope land and breaks "dense hive" mood | Flat concrete roofs already exist and become free `5 × 7 m` hover-parking decks. |
| **Hand-sculpted unique buildings** | High draw-call and asset cost against the `~55 FPS` iGPU target | Modular 6-piece kit batched via `MassBuilder` (`painted_mass.gdshader` + `cabin_glass.tres`) stays cheap. |
| **Glossy neon high-tech** | Violates `docs/3D_ART_BIBLE.md` and erases contrast with `Manifold`/`Glare` | Dirty concrete, rust, and warm sodium immediately telegraph the bottom stratum. |

## Modular Kit (Pilot Block Scope)

Built via `MassBuilder` so the entire pilot block batches into just a handful of draw calls:

1. **Retaining plinth & diagonal steel stilts** — plunged deep into `GroundHeight` volcanic rock (zero floating).
2. **Concrete base block** — brutalist 1st-floor shell (`CollisionLayers.WALL`, group `wall`) with recessed doorway/stall alcove.
3. **Parasitic upper shack** — slightly offset rusty corrugated-metal / steel-frame 2nd/3rd storey (`WALL`), cantilevered over the sidewalk (`Y >= 2.8 m`).
4. **Sidewalk slab, curb & awning** — `3.2 m` walkable concrete terrace (`CollisionLayers.FLOOR`, group `floor`) with damp trim, awning (`Y = 2.85 m`, outside group `wall`), and warm sodium `lamp()` strips.
5. **Rooftop hover-parking pad (`5.0 × 7.0 m`)** — flat concrete deck (`FLOOR`), faded yellow/cream markings, rusted guardrails with stair opening, glowing amber corner strobes.
6. **Exterior stair/ramp & utility bundle** — walkable `<= 22°` steel stair/ramp linking roof pad to sidewalk (`FLOOR`), plus dripping vertical drainage pipes and sagging overhead cables clear of landing cones.

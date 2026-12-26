# Lower Doggerland — Five Functional Terraced Kits Plan

Status: **built and lived in.** 19 houses, 6 pads one gets up to, 11 counters, 3 workshops with a hover
in each, about 200 people by day and 30 at night. On the west shore, by the bus stop West Foot, 5 more round the
greenhouse: 3 counters, a pad, about 90 people. The layouts are `tools/way_planner/lower_doggerland_table.gd` and
`west_shore_table.gd`: **a new house is a line in one of them**, and the rest of the city follows from that. The contracts are
in `docs/architecture/transit.md` and `crowd.md`; why it lies as it does: [doggerland_expansion_study.md](doggerland_expansion_study.md).

## Concept & Blueprint References

![Five distinct functional Lower Doggerland architectural kits side by side](concepts/doggerland_lower/doggerland_5_kits_lineup.jpg)
![Mixed-function hillside street combining all five kits with industrial detailing](concepts/doggerland_lower/doggerland_mixed_street_detail.jpg)
![Street view looking uphill along a tight terraced Doggerland canyon](concepts/doggerland_lower/doggerland_slum_street.jpg)
![Aerial view of cascading rooftops used as hover-car parking decks](concepts/doggerland_lower/doggerland_rooftop_aerial.jpg)
![Cross-section A-A' and top-down urban block plan B-B'](concepts/doggerland_lower/doggerland_plan_and_section.jpg)

> **Elevation note for the schematic:** the blueprint graphic illustrates the structural
> principle (retaining walls, diagonal stilts, cantilevered overhangs, `3 m` sidewalks, staggered
> `5 × 7 m` hover pads, exterior stair cores). On the actual Aogashima terrain the coastal-to-caldera
> slope spans `Y ≈ 45 m` (frozen sea) to `Y ≈ 220 m` (rim), with `spawn_point` at `(220, 130, -140)`.
> In implementation, each terrace steps **`3.8–8.0 m`** vertically to match the real slope profile.

## Why Five Distinct Kits (Not One Repeated Block)

Repeating a single building kit around the caldera immediately reads artificial. Lower Doggerland
must read as an organically grown, poorest-tier district where **every silhouette is explained by
its function**:

| # | Kit | Function & Silhouette | Street / Ground Level | Roof & `5 × 7 m` Hover Pad |
|---|---|---|---|---|
| **01** | **Tenement Hive** | Tall narrow 3-storey concrete frame with asymmetrically jutting rusty sleeping pods, AC cages, and switchback metal stairs | Recessed doorway, drip lintel, security bars, teal door trim | Water tank, stair-hatch doghouse, antennas; hover pad is rare |
| **02** | **Market Arcade** | Low wide open ground-floor colonnade with rolled corrugated shutters and mezzanine storage loft | Deep tilted ochre/tin awnings (`Y ≈ 2.8 m`), recessed warm sodium stall bay, crates, hanging vertical sign brackets | Stacked storage boxes, utility vents; **no pad** |
| **03** | **Hover Repair Dock** | Wide double-height garage bay with rolled-up ribbed steel door and sawtooth skylight roof | Open workshop bay, fuel drums, hazard bumper strip, exhaust vents | **Primary `5 × 7 m` hover pad:** bolted rooftop gantry crane overhanging the apron, baluster guardrails, amber beacons |
| **04** | **Utility Pump House** | Windowless massive poured-concrete bunker with sloped buttresses | Flanged vertical manifold pipes with collars and valve wheel descending into rock, transformer cabinet, floor drain grate | **Twin cylindrical rusted cisterns** on braced steel legs, louvered exhaust stacks, service catwalk; **no pad** |
| **05** | **Freight & Taxi Transfer** | Tall external steel-truss cargo lift tower attached to a 2-storey dispatch kiosk | Covered loading ledge, stacked crates, recessed dispatch booth window | **Rooftop `5 × 7 m` taxi pad** with pulsing amber mast beacon and direct shaft access |
| **06** | **Hydroponic & Condensate Stack** *(west shore, beside the path round Maruyama)* | Taller 4–5 storey (`15.2 m` / `19.5 m` stack) vertical-ribbed food & condensate tower anchoring a 5-building west-shore cluster on both sides of the path (`04` fed by two pipe bridges, `02`, `05`, `01`) between `cty_010`/`cty_024`/`cty_025` | Battered concrete thermal plinth, proud armored airlock door, ration pickup window with tin awning, flanged brine pipes + grate | Sawtooth skylights, twin horizontal nutrient tanks, louvered penthouse, exhaust stack + beacon; **no pad** |
| **07** | **Heavy Repair Block** *(north hub, `(+38, -293)`, stepped `-1.8 m`)* | Broad muscular `12.6 × 16.4 × 8.4 m` hover-truck hangar bay turned north onto its apron beside `CALDERA PATH`, away from the quiet clinic | External yellow portal gantry crane + hoist, ribbed `9 m` shutter, bumper bollards, oil drums, exhaust louvers | Sawtooth skylights + twin heavy exhaust stacks; **no pad** |
| **08** | **Aid Post / Med Clinic** *(north hub, `(+12, -296)`)* | Clean pale weathered concrete civic block (`10.2 × 13.8 × 9.2 m`) with teal band and muted crimson cross lightboxes | Cantilevered porte-cochère canopy with cool-teal light, sliding triage glass entrance, waiting benches | **Rooftop `5 × 7 m` Med-Evac H-pad** with crimson cross overlay + twin cryo/O2 tanks |
| **09** | **Capsule Hotel** *(north hub, `(-13, -296)`)* | Tallest Metabolist twin-core concrete spine (`9.2 × 13.6 × 16.4 m` / `19.2 m` mast) shielding north wind | Recessed warm lobby reception, awning, vertical glowing sign totem | 24 staggered cream/olive/rust sleeping pods with recessed portholes, cistern, stair bulkhead; **no pad** |

![Kit 06 architectural blueprint sheet](concepts/doggerland_lower/kit06_hydroponic_scheme.jpg)
![Kit 06 opposite-shore 3/4 view](concepts/doggerland_lower/kit06_opposite_shore_view.jpg)

## Architectural Detail Grammar (`docs/3D_ART_BIBLE.md`)

Large readable industrial planes first (no micro-noise, no generic purple/cyan neon overload):

- **Openings:** `0.20–0.35 m` recessed door/window reveals, projecting drip lintels, vertical mullions, rolled corrugated shutters.
- **Structure:** diagonal I-beam brackets under every cantilever, poured concrete buttresses gripping rock, floor-slab reveal bands (`expansion joints`), roof parapet coping caps.
- **Utilities & life:** flanged pipes with collars & valve wheels, downspouts ending over sidewalk grates, AC condenser cages, transformer cabinets, hanging sign brackets, baluster guardrails (top/mid rails + vertical posts — never flat solid boards).
- **Lighting hierarchy:** restrained warm sodium pools (`#ffab4a`) at stalls, bays, and doors below; massive cold-lit megatowers towering in inversion fog above.

## Anti-Repetition & Engine Rules

- **Functional clustering:** `02 Market` + `05 Transfer` near entrances/stops; `04 Pump House` anchoring steep grade breaks; dense `01 Tenement` infill punctuated by occasional `03 Repair Docks`.
- **Scarce rooftop pads:** `5.0 × 7.0 m` landing zones belong primarily to `03` and `05` (with staggered vertical descent funnels and zero cables overhead).
- **Navigation & physics:** `WorldNavigationSystem` keeps **`1.0 m`** wall clearance (`docs/architecture/npc_and_incidents.md`), so alleys stay **`>= 2.8–3.2 m` clear** on `CollisionLayers.FLOOR`; ramps stay `<= 24°` (`20.8°` in pilot); high overhangs/catwalks stay outside group `wall`; all colliders stand before Ring 0 bake.

## Models

`tools/doggerland_kits/`: nine functional houses (Kits 01–09) and four small things, `LOD0 / LOD1 / LOD2` each. What moves or
serves somebody is not in them: the counter (`Stall`), the lift to the roof (`Lift`) and the hovers are the
game's own. What a kit offers the quarter, its doors, roof, pad, bay and lamps, is in `DoggerlandKits`.

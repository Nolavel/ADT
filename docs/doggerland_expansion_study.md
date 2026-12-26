# Lower Doggerland — Landscape, Architectural & Engineering Expansion Study

Status: the reasoning behind the layout. **What stands where now** is one table,
`tools/way_planner/lower_doggerland_table.gd`, and how it becomes a part of the city is in
`docs/architecture/transit.md` (`QuarterPlan`). Same 19 houses and heights; the west side opens towards
the metro, steps and lifts lead to all six pads, and ways join all of it.

---

## 1. Real Aogashima Site Survey (Measured via `GroundHeight`)

| Zone | World XZ | Elevation (m) | Local Slope | Natural Reading |
| --- | --- | ---: | ---: | --- |
| **Lower Basin** | `(290, -210)` | `111.4` | **`5.3°`** | Flattest natural hollow — ideal **pedestrian plaza & arrival forecourt** |
| **Drainage Swale (Toe)** | `(405, -230)` | **`106.0`** | `13.1°` | **Lowest elevation** — natural runoff/meltwater catch basin |
| **Pilot Spine** | `(368, -274)` | `110.6` | `9.1°` | Transition hinge between flat basin and rising volcanic flank |
| **Mid-Bench North** | `(335, -312)` | `120.2` | **`9.2°`** | Elevated flat shoulder (`+10 m` above pilot) — ideal **upper hub / overlook** |
| **Rear Slope** | `(396, -297)` | `115.3` | `17.3°` | Moderate climb — stepped housing terraces with retaining walls |
| **Volcanic Scarp** | `(420, -320)` | `129.2` | **`30.8°`** | **Hard build limit** — heavy foundations stop before `24°` |
| **Spawn Point** | `(220, -140)` | `128.8` | `16.6°` | **Primary vista** — keep sightline to Maruyama (`3700 m`) clear |

---

## 2. Three-Discipline Design Rationale

### A. Landscape Design (Contour-Following Urbanism & Microclimate)
1. **Follow contours, never fight them with a rigid grid.**
   - Orient pedestrian alleys **parallel to elevation contours** (gently sloping `2–6°`) for long cross-walks, and break perpendicular climbs into **short switchback ramp/stair runs (`<= 20°`) with landing pockets every `8–12 m`** (matching `StepClimber` and human perception of relief).
   - **No wheeled-road geometry** (`CLAUDE.md` hard constraint: *"A world without wheels"*): replace kerbs and straight avenues with **flush pedestrian flagstones, recessed central stormwater runnels/grates, low bollard lighting, and sheltered colonnades**.
2. **Respect natural hydrology (runoff + brine drainage).**
   - Because Aogashima's caldera funnels rain, fog condensate, and roof runoff downhill toward `(405, -230)` (`106.0 m`), **do not place housing basements at the swale bottom**. Anchor the swale with **`04 Utility Pump House` + open concrete sluice channels** channeling meltwater away from walkways.
3. **Hard vs. soft edge gradient.**
   - Keep dense concrete infill inside the `5°–18°` habitable shelf; taper the edge into **open timber/steel catwalks, stacked salvage crates, retaining gabion/crib terraces, and exposed dark basalt** where slopes exceed `20°` so the district grows *out of* the volcano rather than dropping onto it like a stamped box.
4. **Vista & vertical framing.**
   - Keep heights low (`1–2 storeys`) along the foreground edge facing `(220, -140)` and **step taller (`3 storeys` + lift tower) uphill**, preserving a clear view of Maruyama and the cold megatowers rising out of the inversion deck above.
   - Maintain **micro-pockets of sky**: never cover >65% of an alley canyon with bridges/awnings so the overcast sky and distant towers always orient the player.

### B. Architecture & Urban Planning (Function Drives Form)
1. **Legible district hierarchy (no random kit scatter).**
   - **Arrival & Civic Node (`290–330, -210..-245`, `5°`):** Pair **`02 Market Arcade`** units facing a **shared stepped plaza** (social core, warm sodium lanterns, hanging signs, open sightline uphill) anchored by one **`05 Freight & Taxi Transfer`** serving the whole bowl.
   - **Housing Fabric (`335–410, -255..-315`, `9–18°`):** Cluster **`01 Tenement Hive`** blocks tightly with varied floor offsets (`2` vs `3` storeys via retaining-plinth sink — keeping `1:1` window scale!), flipped orientations, alternating rusty sleeping pods, and pocket **courtyard lightwells** every `2–3` lots.
   - **Working / Industrial Spine (`375–420, -225..-255`):** Place **`03 Hover Repair Dock`** blocks **only on clear perimeter shoulders** with unobstructed vertical hover descent cones (zero overhead cables or tall walls within `8 m` of the `5 × 7 m` H-pad).
   - **Infrastructure Anchors (`405, -230` swale + `368, -274` hinge):** Reserve **`04 Utility Pump House`** strictly for grade breaks and drainage lows — pipes visibly tie downhill cisterns to uphill tenements via exterior flanged headers.
2. **Prevent artificial repetition (4 rules).**
   - Never place two identical kits with identical rotation back-to-back.
   - Keep roof pad scarcity realistic: **~1 rooftop H-pad per 4–5 buildings** (belonging strictly to `03` and `05`).
   - Alternate **facade setback `±0.6–1.2 m`** along alleys to create recessed stall niches, doorway alcoves, and shadow pockets.
   - Vary **vertical datum** continuously along contours (`+0.8 m` to `+2.2 m` jitter) so rooflines ripple organically across the slope.
3. **Human-scale lighting & landmarks.**
   - Warm sodium (`#ffab4a`) marks **public routes & shelter** (markets, doors, lift landings); amber beacons mark **flight hazards** (H-pads, stacks, gantry cranes); housing upper floors stay mostly dark (`~1 in 5` lit) so active spaces read immediately at night.

### C. Civil & Structural Engineering (Buildable, Safe, Engine-Budgeted)
1. **Slope-banded foundation rule:**
   - `0°–12°`: shallow poured concrete slab + `1.5–4 m` plinth skirt.
   - `12°–20°`: deep **battered retaining walls with piers & weep-hole grates** anchored into basalt (no floating corners on downslope faces).
   - `20°–24°`: **open steel-truss stilts / braced frames** only (lightweight stairs, transfer decks, `05` lift shafts) — never heavy masonry.
   - **`> 24°` (`(420, -320)` scarp):** **no buildings**; crisp rock outcrop / slope break.
2. **Hover descent & air-clearance envelope (zero collisions):**
   - Every `5.0 × 7.0 m` rooftop H-pad keeps a **`7.0 × 9.0 m` vertical approach cylinder** clear of cables, catwalks, and taller adjacent walls for `14 m` overhead, and stays clear of **`ArteryPlanner`** corridors (doggerland ground arteries start at `Y = 140 m`, giving comfortable clearance above `Y ≈ 126 m` roofs).
3. **Pedestrian & NPC navigation contracts:**
   - Primary alleys: **`>= 3.2 m` clear floor width** (`CollisionLayers.FLOOR`), keeping `WorldNavigationSystem`'s `1.0 m` wall margin intact so two NPCs pass easily.
   - Secondary side shortcuts/stairs: `>= 2.4 m` clear (player + single-file NPC).
   - Maximum ramp slope: **`<= 21°`** (`20.8°` in pilot, safely under `StepClimber`'s `24°` ceiling).
   - Overhangs, awnings, catwalks, and cables remain strictly **outside group `wall`**.
4. **Performance & draw-call budget (~55 FPS iGPU target):**
   - Reuse the **5 existing `.glb` assets** (zero new mesh memory or textures!).
   - With native Godot LODs (`LOD0: 0–90 m`, `LOD1: 90–240 m`, `LOD2: 240–1200 m`), a **18–22 building district cluster** stays around **~18–26 extra draw calls** and **< 35k visible tris** near the player, dropping to **< 4.5k tris** beyond `240 m`.
   - Cap shadowless local sodium `OmniLight3D` fixtures to **key public nodes only (`8–12` lights total, `range <= 14 m`)** — never one light per window.
   - Use **one shared `WorldNavigation` collider set** standing before Ring 0 bake.

---

## 3. Recommended Phase 2 Expansion Layout (18–20 Buildings, 3 Connected Wings)

1. **Downhill Market Basin (`290–335, -210..-245`, `5°–10°`) — 6 buildings:**
   - 2× `02 Market Arcade` framing a wide stepped pedestrian plaza with central drain channel & sodium lanterns.
   - 1× `05 Freight & Taxi Transfer` on the north-west edge (clear air cone facing the bay).
   - 2× `01 Tenement Hive` (sunk `2-storey` + full `3-storey`) enclosing the uphill flank.
   - 1× `03 Hover Repair Dock` on the south-west shoulder (`Pad #3`).
2. **Existing Pilot Spine (`368, -274`, `9°–17°`) — 6 buildings *(already live)*:**
   - Connects directly uphill from the Market Basin via a contour switchback ramp.
3. **Drainage Swale & Utility Toe (`385–415, -225..-250`, `11°–13°`) — 3 buildings:**
   - 1× `04 Utility Pump House` anchored at the `106.0 m` low point with exposed flanged header pipes feeding uphill.
   - 1× `03 Hover Repair Dock` (`Pad #4`, open flight approach over the swale).
   - 1× `01 Tenement Hive` tucked into the east contour pocket.
4. **North Upper Bench Overlook (`325–350, -305..-325`, `9°–11°`) — 4 buildings:**
   - 1× `05 Freight & Taxi Transfer` (`Pad #5`, dramatic overlook `+10 m` above pilot).
   - 2× `01 Tenement Hive` (varied setbacks, sky lightwell between them).
   - 1× `02 Market Arcade` corner kiosk serving upper residents & lift riders.

Total district: **~19 buildings, 5 staggered `5 × 7 m` H-pads, 2 drainage anchors, 2 lift transfer nodes, 0 wheeled-road elements, 0 new textures, 100% reused Blender GLB kits.**

---

## 4. Open Questions Before Building Phase 2
1. Should we **keep the spawn-facing foreground low (`1–2 storeys`)** and build **all 3 new wings at once** (~19 buildings total), or roll out **Wing 1 (Downhill Market Basin)** first to inspect framing from `(220, -140)`?
2. Should the **open stormwater runnels & pedestrian lantern bollards** in the Market Basin be authored as small Blender props (matching the 5 kits' LOD/shader pipeline) or batched into `MassBuilder`?

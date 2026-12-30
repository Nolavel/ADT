# NOW
Last updated: 2026-12-30 (`main`: UI/Votive + `VendingMachine` + `IrisScanEffectSystem` + `InteractAlign` + `shelf-air` + `codex/ordinata-driver`)

## Current task
**UI, Votive, Vending, Iris Scan & GTA Alignment (`docs/visual_language.md` §10)**: 7-screen torn-ink UI + GTA `HoldPrompt` + GPU `VotiveProjector` + zero-menu `VendingMachine` + `1.0 s` `IrisScanEffectSystem` + universal `InteractAlign`/`InteractAnchor` walk-up & facing alignment (machines, pickups, static benches) landed & verified (`0` errors).
pipilazio ordinata PO-21 has two seats and a luggage well. The dressed player boards, steers and steps back onto a flat dock in Blender (`tools/coachwork/README.md`). Blackrock stays live. The coupe still needs a runtime dock, door interlock, passenger and blocked-exit tests.
**A city without wheels** (`docs/living_city_plan.md`; contracts in `docs/architecture/transit.md`, `crowd.md`, `money.md`, `needs.md`). From the spawn down the lane: metro M2, below it people on the ground, docks of bus B1 and, 50 m on under the arch, **Lower Doggerland**: 19 houses, counters, workshops, taxis on the roofs, 200 people by day. By the stop West Foot of B1 a second one, **West Shore**: a street round a
greenhouse. The layout of each is one table (`QuarterPlan` in `transit.md`). Above the market the **Bimini Line**: the first
130 m of the streets of the island, drawn in Blender (`docs/island_streets_plan.md`); from its end Darwin's Gate goes through the rim to a terrace over the ice, the Shelf 500 m along the slope and the belt round the whole island with ten places on it carriages that fly round it both ways, and three ways from it into the caldera: river, slit, stair (`docs/island_belt_plan.md`): rough drafts that wait for Stan's walk. Over the ice decks, bridges, B2, landing pads, stalls. Overhead the
arteries, through the towers and round Maruyama. Up its shaft the Manifold (F) and the Glare. After five
minutes one is hungry. Stan's by eye: the tubes on all three strata, taxi boarding and LOD transitions (in the lanes too), density, handling, prices, hunger. Relay, Gate and Meridian replace out_152, ice_197 and ice_276. Maruyama has weathered Glare cladding and lit service bays 01–04 with worn thresholds. See `tools/tower_study`.

**People** (`docs/architecture/people.md`): new bodies, clothes and 277 movements for everybody, all
free, taken by Stan. His by eye: the colours of each role, how it feels, the frame rate.

**Caldera** (Codex + night-city, see `docs/feeder_lane.md`). Check Clerk2's sight across the pump, the night
desk, Commuter3 passing under the gallery and the three Manifold transfers. The tubes: stand under the
gold bell behind CALDERA 01. Press ] for diagnostics and daytime streaming colours.

**NPC navigation (branch `npc-navigation`, on top of the 10 km world and
recognition).** NPCs path round towers and people, across the ice and under the
decks; `docs/architecture/npc_and_incidents.md`, Navigation. Measured headless on
the live world: nobody enters a building, every patrol arrives, nobody flees on the spot. Stan's by eye:
how a crowd running round a corner reads, whether people brushing past each other look right.

**World `10000 × 10000 × 4000 m`**: `docs/world_10km_strata_plan.md`. **Real-GPU FPS awaits Stan**:
`godot --path . -s res://tools/render_probe/frame_cost_cli.gd` says what costs how much.

**Tower shells and bespoke landmarks**: 320 towers share `TowerShell`; `ice_164` (`(222.04, 45, -1682.23)`)
uses the bespoke Weta tower (`weta_ice_164*.tscn`, `+37.5 m` `WaySystem` piling podium + `'P'` roof pad `Y = +284.2 m`, `tools/weta_tower/`).
Relay Three sits at `(1535.72, 82.5, 285.38)`. Counters and camera positions in `docs/postmortems/tower_shells.md`.

## Decided this week, not yet in CLAUDE.md

- The cursor keeps its game colours, radii and speed-reactive final arcs; the
  supplied HTML contributes the transition timing and juice, not a replacement
  visual language.
- Drones are firearm targets but not TPS lock-on or punch targets. Their crash
  is kinematic with no tumble or rigid-body handoff, and is not persisted yet.
- Key hints hold clear for 1.0 s on scene startup, then their randomised blobs
  grow from zero to 80% during the ink entrance; later reopens remain immediate.
- 6b (memory surviving an encounter) is therefore the month's main substantive
  work, not a second half of 6.
- **Sound is reinforcement, not duplication** (Stan, 2026-09-04). The comic word
  survives audio; `ComicEffectDef` still grows no sound field. The city is heard
  since 2026-12-25 (`docs/architecture/sound.md`); by ear it is all Stan's.

## Found, not fixed

- **On the low-end target (i3-7020U + HD 620) a launch takes ~1 min and the game runs at ~3 FPS.**
  Runtime LODs are only ~10 s of that; the rest is the `world.tscn` load and initial streaming.
  Read `docs/postmortems/low_end_startup_cost.md` before any performance work.
- **Nobody ever gets `flee_far_distance` (80 m) away**: 20 s of `flee_duration` at
  3 m/s is 60 m at most. A flight also runs at walking speed, `NPCBase` has no
  faster tier.
- **The hand-placed crowd never streams out** — `DoggerlandCrowdBlock` is
  authored in `world.tscn` though it sits inside `StreamContainer`, so nothing
  frees it. It sleeps when the player is far away.
- **`queue_free()` on a live NPC mid-reaction segfaults the engine** — three
  runs, no stack. Nothing in the game does it; streaming frees whole cells.
- `StreamingSystems` is an autoload with a default `process_mode`: its polling halts under menu
  pause. Correct today; wrong once an inventory has to run over a live world. A design question.
- `ShotEffectSystem.flash_light_energy` ships at 0.0 — unreviewed on Forward+.
- The tick is only visible in a 0.5 m band between `intent_radius` (2.5 m) and
  `prompt_distance` (2.0 m), and the knock waits 5 s.
- `target_indicator.gd`'s move-destination half is unused since click-to-move
  went, but **the file is live** — `hud_component.tscn` runs it.
- Task 4 misses both numeric targets (`CLAUDE.md` ~17 KB vs 8–10 KB; the two
  controllers 55% / 44% comment vs <30%).
- The key-hints panel header ("working tool") no longer matches its visuals.

## Open questions (Stan & Claude)

- **`core/map_source/map_data.gd` is an orphan** — whitelisted in the CI
  detector (`CLAUDE.md` do-not-refactor). Wire it or drop it?
- **Recognition with empty hands.** A witness at 6-11 m who saw a bare-handed
  punch remembers "no weapon", so by the approved table DRAWING the carbine makes
  you a stranger to them. Built literally. Keep, or treat bare hands as a face?
- Grain: the "Fade In Animation" starts at full grain and opens the clear hole
  over 2 s. Is that the intent?

# NOW
Last updated 2027-01-02. Physiological `GrainEffect` (sleep tunnel, heartbeat grain pulse, cold frost rim) wired to `NeedsComponent`/`HealthComponent`/`NervesComponent`; field kit & BRMA in `docs/planned_scope.md`. Check metro stock, pack exchange, pistol grip, BRMA saves, stall/lift mix, and grain states by eye.

## Current task
**UI, QuickWheel, Votive, Vending, Iris Scan & GTA Alignment (`docs/visual_language.md` §10)**: 7-screen torn-ink UI + elastic 2-tier Hold-`[Tab]` `QuickWheel` (`0.25×` slow-mo) + GTA `HoldPrompt` + GPU `VotiveProjector` + zero-menu `VendingMachine` + `1.0 s` `IrisScanEffectSystem` + universal `InteractAlign`/`InteractAnchor` walk-up & facing alignment landed & verified (`0` errors). **`[I]` is now a hybrid 3D diegetic inventory** (temple Votive ledger + physical 3D item array, `ui/inventory/`); layout polish pending Stan's eye.
Pipilazio Ordinata PO-31 is in F5 alongside Blackrock. Keep left of the pump on the climb and look right past the 01 CALDERA bridge. Other berths are Lower Row, Belt 14, Ring Promenade east and Sky Axis Gate. Hold F at the raised left door, Space to climb, Ctrl to descend, V to change view. Wait for the pan on a clear level deck before holding F to exit. Shift holds speed, J lights, N hazards, U wiper, Y horn. F6 at `tools/ordinata/ordinata_preview.tscn` uses the same Belt 14 car. Empty coupes settle 14 cm behind sliding side guards. Right door F for luggage, R swaps sides, Enter or LMB moves one loose item. Saved by berth in F5. Passenger boarding, iris scan and the custom PO-22 boarding take remain open. See `tools/coachwork/README.md` for tests.
**A city without wheels** (`docs/living_city_plan.md`; contracts in `docs/architecture/transit.md`, `crowd.md`, `money.md`, `needs.md`). From the spawn down the lane: metro M2, below it people on the ground, docks of bus B1 and, 50 m on under the arch, **Lower Doggerland**: 19 houses, counters, workshops, taxis on the roofs, 200 people by day. By the stop West Foot of B1 a second one, **West Shore**: a street round a
greenhouse. The layout of each is one table (`QuarterPlan` in `transit.md`). Above the market the **Bimini Line**: the first
130 m of the streets of the island, drawn in Blender (`docs/island_streets_plan.md`); from its end Darwin's Gate goes through the rim to a terrace over the ice, the Shelf 500 m along the slope and the belt round the whole island with ten places on it carriages that fly round it both ways, and three ways from it into the caldera: river, slit, stair (`docs/island_belt_plan.md`). West of the ring the Chutes, a yard between two towers (`docs/tower_feet_plan.md`): rough drafts that wait for Stan's walk. Over the ice decks, bridges, B2, landing pads, stalls. Overhead the
arteries, through the towers and round Maruyama. Up its shaft the Manifold (F) and the Glare. After five
minutes one is hungry. Stan's by eye: the tubes on all three strata, taxi boarding and LOD transitions (in the lanes too), density, handling, prices, hunger. Relay, Gate and Meridian replace out_152, ice_197 and ice_276. Maruyama has weathered Glare cladding and lit service bays 01–04 with worn thresholds. See `tools/tower_study`.

**People** (`docs/architecture/people.md`): new bodies, clothes and 277 movements for everybody, all
free, taken by Stan. His by eye: the colours of each role, how it feels, the frame rate.

**Cameras** (`docs/architecture/watchers.md`): six kinds, one of them at nearly every tower door of the Glare. Stan's by
ear and eye: whether one notices that amber means hurry, and whether the Glare is too full of them. **Loans**
(`docs/architecture/loans.md`): whether an advertisement in a fight is funny or only in the way. **Gusts** (`docs/architecture/gusts.md`): whether one finds out by oneself to turn one's back. **Rooms** (`docs/architecture/rooms.md`): which kinds are dull, what is missing in them. **Tips** (`docs/architecture/tips.md`): prices, how often it goes wrong, whether one finds the first den. **A day** (`docs/architecture/economy.md`): run the ledger after touching a price. **Being seen** (`docs/NPC_REACTIONS.md` §5): whether one notices a witness behind one's back by ear, and whether 1 to 1.8 s are enough to walk off. **Yesterday** (`docs/architecture/yesterday.md`): whether one notices it, and how long is too long. **The first evening** (`docs/architecture/first_evening.md`): start a new game, walk down the road and say nothing to whoever plays. **Up and back** (`docs/architecture/clothes.md`): how long a minute in the Glare is, and his head without the hood.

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

## Open questions (Stan & Claude)

- **`core/map_source/map_data.gd` is an orphan** — whitelisted in the CI
  detector (`CLAUDE.md` do-not-refactor). Wire it or drop it?
- **Recognition with empty hands.** A witness at 6-11 m who saw a bare-handed
  punch remembers "no weapon", so by the approved table DRAWING the carbine makes
  you a stranger to them. Built literally. Keep, or treat bare hands as a face?
- Grain: the "Fade In Animation" starts at full grain and opens the clear hole
  over 2 s. Is that the intent?

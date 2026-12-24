# NOW

Last updated: 2026-12-25 by Codex, Antigravity & Claude Code (`world-10km-strata`, `codex/doggerland-crossing`)

## Current task

**Codex / doggerland-crossing.** Manifold F0/F2/F5 bridges have rails and overhead signs.
F boards, Shift+F reverses from intermediate stops. Maruyama has no ring link.
Caldera opens on the lodging and the tube. Walk behind the pump to break sight.
Press ] for cast, active count and crowd diagnostics. Integration notes and retest points in `docs/feeder_lane.md`.

**NPC navigation (branch `npc-navigation`, on top of the 10 km world and
recognition).** NPCs path round towers and people, across the ice and under the
decks; `docs/architecture/npc_and_incidents.md`, Navigation. Measured headless on
the live world: nobody enters a building (a third of the time before), every
patrol arrives, nobody flees on the spot. Stan's by eye: how a crowd running
round a corner reads, and whether people brushing past each other look right.

**World `10000 × 10000 × 4000 m`** (branch `world-10km-strata`, Antigravity + PR #72):
Transit follows avenues/ring boulevard with grounded stations, `AirRoutes` BRPD
routing, and solid towers. Visual/atmosphere pass on top: Sun/Moon sky
(`strata_sky.gdshader`, single shadow caster), 6 blended `.cube` LUTs
(`CinematicLUTBank`), grain vignette, volcanic moss, tube pylons, metro
viaducts/cars, BRPD searchlight cones, soft motes. **Real-GPU FPS awaits Stan**; if
it falls short, try without glow first (`EnvironmentLightingSystem`): 17 % of a
frame on software Vulkan, while the LUTs and the sky cost next to nothing.

**Night city and one concrete**: windows and beacons on 320 towers, driven by the
clock; `docs/world_10km_strata_plan.md`, The city at night. Stan's by eye: how dark the
caldera should be, how the evening reads in motion.

## Decided this week, not yet in CLAUDE.md

- The cursor keeps its game colours, radii and speed-reactive final arcs; the
  supplied HTML contributes the transition timing and juice, not a replacement
  visual language.
- Drones are firearm targets but not TPS lock-on or punch targets. Their crash
  is kinematic with no tumble or rigid-body handoff, and is not persisted yet.
- Key hints hold clear for 1.0 s on scene startup, then their randomised blobs
  grow from zero to 80% during the ink entrance; later reopens remain immediate.
- Readability by rig (work plan 6a, archetype distinguishability at 30/10/5 m)
  is deferred as a separate art task, probably outside September.
- 6b (memory surviving an encounter) is therefore the month's main substantive
  work, not a second half of 6.
- **Sound is reinforcement, not duplication** (Stan, 2026-09-04). The comic word
  survives audio; `ComicEffectDef` still grows no sound field. `SoundSystems`
  as an autoload is the remaining gate and needs an argued amendment.

## Found, not fixed

- **Nobody ever gets `flee_far_distance` (80 m) away**: 20 s of `flee_duration` at
  3 m/s is 60 m at most. A flight also runs at walking speed, `NPCBase` has no
  faster tier.
- **The hand-placed crowd never streams out** — `DoggerlandCrowdBlock` is
  authored in `world.tscn` though it sits inside `StreamContainer`, so nothing
  frees it. Will bite Task 7.
- **`queue_free()` on a live NPC mid-reaction segfaults the engine** — three
  runs, no stack. Nothing in the game does it; streaming frees whole cells.
- `StreamingSystems` is an autoload with a default `process_mode`, so its
  polling halts under menu pause. Correct today; wrong once an inventory has to
  run over a live world. Design question, not a bug.
- Task 3b warnings are editor-only; all 20 untyped returns are typed now.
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

# NOW

Last updated: 2026-12-24 by Antigravity (branch `world-10km-strata`)

## Current task

**Branch `world-10km-strata` (Phases 1–2 done, static-only).** World bounds are
`10000 × 10000 × 4000 m` with lightweight `WorldSystems.Stratum` math
(`DOGGERLAND`/`MANIFOLD`/`GLARE`, 1000/2500 m, hysteresis 45 m), `HoverBase`
ceiling bias, `CameraFollow.far = 11000`, `FrozenSea` 10 km shelf at `Y = 45`
(legacy ocean hidden / zone disabled without touching `aogashima_island.tscn`),
and **220** baked towers (`120` rock plinth / `100` ice pilings, landmark
`3700 m`, test-cluster exclusion clear). See `docs/world_10km_strata_plan.md`.
Next: Phase 3 (inter-stratum shader fog decks & altitude lighting). **Prior
crowd work** (36-NPC diorama, mixed BRPD pairs, PR #68 `npc-recognition`) stays
untouched on its own file boundary. Visual/FPS checks in Forward+ await Stan.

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

- **The hand-placed crowd never streams out** — `DoggerlandCrowdBlock` is
  authored in `world.tscn` though it sits inside `StreamContainer`, so nothing
  frees it. Will bite Task 7.
- **`queue_free()` on a live NPC mid-reaction segfaults the engine** — three
  runs, no stack. Nothing in the game does it; streaming frees whole cells.
- `StreamingSystems` is an autoload with a default `process_mode`, so its
  polling halts under menu pause. Correct today; wrong once an inventory has to
  run over a live world. Design question, not a bug.
- `grain_effect.gdshader`'s look is unreviewed on Forward+.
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

- **For Claude (`StreamingSystems`):** With the world now `10 × 10 km` and 220
  towers, keep `BLOCK_STREAM_RADIUS = 400 / 500` and no `InstancePlaceholder`
  strata layers until real interiors exist, or raise radii (e.g. `600 / 750`)
  for `65 m/s` hover flight? `streaming_systems.gd` is untouched pending reply.
- **`core/map_source/map_data.gd` is an orphan** — whitelisted in the CI
  detector (`CLAUDE.md` do-not-refactor). Wire it or drop it?
- **Recognition** — PR #68 (`npc-recognition`) is open; only the weapon lever
  is playable until a second garment ships.
- Grain: the "Fade In Animation" starts at full grain and opens the clear hole
  over 2 s. Is that the intent?

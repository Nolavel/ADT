# NOW

Last updated: 2026-12-24 by Claude Code (branch `npc-navigation`)

## Current task

**Branch `world-10km-strata` (Phases 1–3 done, synced with PR #70).** Bounds
`10000 × 10000 × 4000 m`, `FrozenSea` (`collision_layer = 3`), **320** towers
(`112` rock / `208` ice, transit fingers + Kowloon quarter), `StreamingSystems`
stays `400 / 500`. Phase 3 adds `lighting_{doggerland,manifold,glare}.tres`
(base fog `0.00018–0.0009` for 4 km skyline readability), altitude-blended
`EnvironmentLightingSystem` + fog-band boost, and paired shader cloud decks
`StrataFogDecks` (`Y = 1000/1035`, `2500/2535`). Next: Phase 4 (pneumatic tubes).
**Prior crowd work** (PR #68 `npc-recognition`) stays untouched.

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

- **`core/map_source/map_data.gd` is an orphan** — whitelisted in the CI
  detector (`CLAUDE.md` do-not-refactor). Wire it or drop it?
- **Recognition with empty hands.** A witness at 6-11 m who saw a bare-handed
  punch remembers "no weapon", so by the approved table DRAWING the carbine makes
  you a stranger to them. Built literally. Keep, or treat bare hands as a face?
- Grain: the "Fade In Animation" starts at full grain and opens the clear hole
  over 2 s. Is that the intent?

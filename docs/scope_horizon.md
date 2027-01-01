# Scope horizon

What is being worked on now, what is next, and why in that order.

**Audience:** collaborators joining mid-project, and agent sessions (Claude Code)
that need to know what "next" means without being told. Read this after
`CLAUDE.md`.

**Where this sits among the other documents.** Three files, three tenses, no
overlap — if a fact belongs in two of them, it is in the wrong one:

| File | Answers |
|---|---|
| `planned_scope.md` | What does **not** exist, and what would have to be true before it did |
| `scope_horizon.md` (this file) | What is being built **now**, and in what order |
| `CHANGELOG.md` | What was **done**, dated |

Anything not on this page is not scheduled, however good an idea it is. Ideas go
to `planned_scope.md` with their prerequisite named; they do not go here until
that prerequisite is met.

The same no-overlap rule applies to design weak points: they are named once, in
`core_loop.md` §9, not restated here. If a weak point becomes relevant to
sequencing, link it from the item that depends on it.

**Time budget:** development time is limited and irregular. This is the governing
constraint on everything below. A horizon that assumes more is fiction.

**Sequencing is by dependency, not by date.** Items unlock each other. Calendar
dates appear only where an external commitment exists.

Last reviewed: 2027-01-01

---

## Closed

Horizons that met their Definition of Done. Their substance lives in
`CHANGELOG.md`, dated — not restated here; this section exists so a closed
horizon has somewhere to go instead of just disappearing from the page.

- **H1. Dependency rules + save contract.** `SaveSystem` walks
  `WORLD_SYSTEM_SCRIPTS` on the `get_save_key()`/`get_save_data()`/
  `load_save_data()` contract, implemented by `GameClockSystem`,
  `IncidentRegistry`, `ActorMemoryRegistry`, `IrisRecords`, `LodgingSystem`,
  and `PlayerPersistenceSystem` (position, health, needs, equipment, ammo,
  inventory); sleeping in `LodgingRoom` or a Manifold hourly bed is the
  in-fiction save point. See `CHANGELOG.md`, 2026-08-11 through 2026-08-13
  and 2026-12-31.

- **H2. Key hints HUD.** `KeyHintsPanel` reads `PlayerState`
  (`mode`/`view_mode`/`stance`/`is_aiming`) and shows the currently valid
  actions, data-driven from `data/key_hints.tres`, two stacked sections
  (Movement/Action). System and debug controls are deliberately absent. See
  `CHANGELOG.md`'s "H2" entries.

- **H5. EquipmentComponent.** What is held, what is stowed, draw/holster
  state. Distinct from `InventoryComponent`. Full vertical slice delivered
  2026-08-23 (S1–S7): slot data, component rules + persistence, Interact no
  longer decides storage, draw/holster coupled to stance, equipment
  authoritative over authored mesh visibility. See `CHANGELOG.md` entries
  dated 2026-08-23.

- **Island transition (Blackrock → Aogashima) & 10×10×4 km three-strata city.**
  All six steps of `docs/island_rescope_brief.md` closed 2026-08-25, followed
  in December 2026 by the 10 km frozen-sea / three-strata expansion (Doggerland,
  Manifold, five Glare horseshoes), flying metro M1–M3, buses B1–B2, tubes,
  shafts, artery traffic, pooled `Citizen` crowd on `PersonRig` (277 movements),
  needs (`FOOD`/`SLEEP`/`WARMTH`), `IrisRecords` + tokens economy, Manifold
  shops & Glare halls, `VendingMachine`s, `QuickWheel`, 3D diegetic `[I]`
  inventory, and `Brawl` street retaliation. See `CHANGELOG.md`, 2026-12-25
  through 2027-01-01.

- **H3. Crowd readability** and **H4. Witnesses** — closed **as concepts**,
  by decision, 2026-08-26 (and extended with `ActorMemoryRegistry`,
  `AppearanceSignature` recognition, `PersonRig` looks/dyes/manners, and
  `BrpdRadio`). The witness chain of `docs/attribution.md` §7 runs end to end
  with all four rungs reachable (`3 / 6 / 11 m`). **Refinement remains in Next.**

- **H6. Carbine chain** — closed mechanically on 2026-08-29 (pickup,
  `back_pack` stow, save/load with magazine + reserve, draw/holster, firing
  through `HealthComponent` / `take_hit()` into `IncidentRegistry`, 8-way rifle
  locomotion). Visual `HeldFit` palm seating and vertical aim pitch (`Aim,
  stage 2`) remain open polish items in `planned_scope.md`, no longer gating
  later horizons.

---

## Now — current horizons (parallel tracks)

Development currently runs across three non-overlapping tracks coordinated via
`docs/NOW.md` and `CHANGELOG.md`:

### 1. Minute 10: eye refusals, wounds & dependence (gameplay track)

With Minute 5 closed (`Brawl` retaliation, tokens below the clouds) and city
recognition (`OnAir`, `VotiveCamera`, `VotiveNews`, `BroughtIn` — witness
photographs, `FACE`/`CARBINE`/`SOMEBODY` labels, bounty prices, temple red
lens) now live in `main`, the active gameplay steps are:

1. ~~Eye reading log, cameras, and `IrisAccess` refusals in the upper strata.~~ Built (`EyeLog`, `Watchers`).
2. Field wounds & clothing (bandages, taking another garment off a body).
3. ~~Quick money paid for in dependence (`core_loop.md` §3).~~ Built: pawn, loans, pay later.
4. Tuning `OnAir` bounty prices and crowd response through play.

### 2. Platform, performance & tooling (technical track)

1. Low-end laptop performance (`i3-7020U / Intel HD 620` target): merge PR #167
   baseline, profile startup and per-frame CPU bottlenecks (`frame_cost_cli.gd`).
2. Diegetic `[I]` inventory polish (`WARMTH` gauge, overlay HUD hiding, 720p
   legibility).
3. Headless playtest bot in GitHub Actions CI.
4. Key remapping and gamepad support (`Settings` → `CONTROLS`, `InputSystems`,
   live glyph switching in `KeyHintsPanel` / `HoldPrompt`).

### 3. Ordinata coupe flight & coachwork (`tools/ordinata/`, `tools/coachwork/`)

F6 coupe (`PO-26`) systems, landing pan, flight envelope, boarding & iris
trials — kept isolated from F5 Blackrock startup until ready.

---

## Next — promoted when current horizons close

### H7. Persistent entity state

Doors, named NPCs, dropped items and downed drones that survive block unload
and save/load. Requires classifying every world object into Ephemeral /
Persistent / Simulated / Global. Cost of deferring rises with every object
added before the registry exists.

### H3 / H4 refinement

`observation_level` is already used for personal memory duration and
recognition (`ActorMemoryRegistry`), but city-wide dispatch still treats every
committed report identically until Attribution / city recognition lands above.

---

## Out of plan

### TPS-only camera migration — DONE 2026-09-02

Audited 2026-08-30 (`docs/postmortems/tps_camera_single_mode_audit.md`), decided and
carried out on 2026-09-02. The audit's finding held: there was no technical
blocker, and the risk was entirely in the periphery.

**What was removed.** `IsometricCameraState`, `isometric_camera_debug_overlay.gd`
and the `IsoCameraDebug` node, every ISO branch inside `OnFootCameraComponent`
(which went from 2023 lines to ~640) along with the orbit and follow-rotation
code the audit had already found unreachable, `ClickToMoveSystem`,
`ZoomRulerSystem` and `vfx/hud_component/zoom_ruler/`, the `zoom_in`,
`zoom_out` and `toggle_follow` actions, and the move-destination indicator.

**What was deliberately NOT removed.** `NavigationComponent` and
`player.move_to_position()` — `InteractComponent`'s auto-approach uses them,
exactly as the audit warned. Only the click handler died. The candidate decal
(`CandidateIndicator`) also stays: it is about interaction, not about clicks.

**The three open product decisions, answered by Stan:**

1. **Zoom is gone**, with `ZoomRulerSystem` and `zoom_ruler_hud` — no TPS
   consumer existed and none was invented.
2. **Q/E become a TPS lean**, using the animation clips if they existed. They
   did: `new4/aim-lean-l` / `new4/aim-lean-r`, measured to be static held
   poses, wired as two chained `AnimationNodeBlend2`. The camera leans always,
   the body only in `COMBAT` — the clips are aiming poses and read as miming
   a rifle with empty hands.
3. **CONFLICT-1 is not touched**, carried over unchanged as a separately
   tracked bug, per the audit's explicit instruction that the migration must
   neither silently fix nor silently lose it. See "Carried over" below.

**Inherited as the audit required:** the sphere-cast occlusion contract
(`cast_motion`) is now the single camera's, not the old TPS raycast. Its two
LENGTHS could not come with it — sized for a 10–17.5 m orbit, the 3.0 m
minimum would have disabled occlusion outright on a 2.2 m boom — so radius
and minimum distance were re-derived and are the part most in need of eyes.

**The second view mode survives as a FRAMING.** `PlayerState.ViewMode` is
`TPS` / `TPS_WIDE`: one camera, with a lens shift putting the character low
and to one side and a shorter boom (1.30 m against 2.2). The constraint began
as *"только смещение, дистанция та же"* and was built that way; it moved when
the reference frame was measured against a render — the character sits 6.8%
in from the left at ~29% of frame width there, against 20% and ~14% from a
lens shift alone, and a lens shift cannot make a subject bigger. `wide_distance`
set back to `TPS_DISTANCE` restores the original behaviour exactly.

### Carried over from the camera migration

- **CONFLICT-1 (resolved 2027-01-01)** — `TpsCombatCameraState` now latches
  entry yaw and exposes `apply_yaw` (`true` while `LOCKED` or `TRANSITION ->
  LOCKED`, `false` on `EXPLORE` and `TRANSITION -> EXPLORE`), honored by
  `OnFootCameraComponent` so lock-on blends cleanly without snapping or
  fighting free-look on unlock.
- **`TargetIndicator`'s move-destination API** (`show_at_position()`,
  `show_invalid_click()`, `set_player_reference()`, and the ring and arrow
  they drive) is now unreached — the decal_only candidate role is the only
  one instanced. Left intact rather than stripped: whether a destination
  marker comes back is a design question, not a cleanup.
- **The wide framing's three numbers** (`wide_h_offset` 0.40 / `wide_v_offset`
  0.20 / `wide_distance` 1.30) were chosen from rendered candidates against
  the reference frame, on Compatibility, not by playing. Deliberately held
  back from the reference's exact scale: at 1.1–1.2 m the figure fills a
  quarter of the frame permanently and the near plane starts clipping the
  shoulder on turns. They are exports; expect to move them.

### Comic panels (the word gets a frame)

The floating comic word became a drawn panel — plate, faint print grid, inked
border — with four shared visual registers instead of thirteen per-event
colours, and pop → hold → fade timing instead of a fade that started on the
first frame. `docs/visual_language.md` §7 is the art-direction record;
`CHANGELOG.md` 2026-08-28 is the dated one.

**This was never on this page, and it is not a horizon.** It came out of an
idea worth trying and was built the same week it was had. The trade is stated
plainly rather than dressed up: development here is one person with a limited
budget and no external plan to answer to, so experimenting with what the
interface feels like is part of the work rather than a distraction from it —
but it spends time H6 was holding. The intent is to keep such work in the
form of targeted follow-up edits, not reverted merges.

**What it did not touch, on purpose:** the vocabulary, the distance gate, and
`MAX_ACTIVE` — `docs/visual_language.md` §4 makes those art direction, and
this change had no art-direction argument for moving them.

**Open:** the `environment` register exists with no consumer, waiting for a
first world event rather than for an event invented to justify it. And the
look itself is unverified — headless proves the geometry, the phases and the
absence of leaks, not whether the panel reads as a comic panel rather than a
UI tooltip. That needs eyes.

---

### CI for the verification ladder

`.github/workflows/godot.yml` — the import-twice-then-boot ladder, run by the
repository on every PR and on a push to `main`, reusing
`.claude/hooks/ensure_godot.sh` so the engine version stays pinned in one
place. There was no `.github/` directory in this repo at all before this.

**Not a horizon and not on the H-series.** It came out of a question about
what such a folder would even be for, and was built the same hour. It costs
close to nothing to run (the repo is public, so Actions minutes are free) and
about an hour to build, which is an hour H6 was holding.

**What it deliberately does not do:** no test suite (see the note below —
that trade is unchanged), no `CHANGELOG`/contract gate (considered, dropped
as likely to be worked around rather than obeyed), no PR template. Those can
be added later without touching what is here.

**Open:** an orphan script — a `.gd` nothing references — is never compiled by
the import pass, so a syntax error in it still passes green. Measured, not
assumed. There is no cheap fix and the case is documented in `CLAUDE.md`
rather than papered over.

---

## A note on automated tests

Both external architecture reviews (August 2026) flagged the absence of automated
testing. The judgement here is that building test infrastructure competes directly
with combat and save under limited development time, and loses.

This is recorded as an accepted trade, not an oversight, so that it stops being
re-raised as a finding. Revisit when a second person is working in the repo —
at that point the cost of a regression is paid by someone who did not write the
change, which is when tests start earning their keep.

**CI, added 2026-08-28, does not reverse that trade — it is a different thing.**
`.github/workflows/godot.yml` runs the existing verification ladder from
`CLAUDE.md` (import twice, boot `world.tscn`) and asserts nothing about
behaviour: it catches a script that does not parse, a `res://` path that does
not resolve, and a world that does not come up. No test suite, no GUT, no
assertions about what the code *does*. The trade above still stands; what
changed is only that the ladder now runs by itself instead of depending on
whoever remembers it.

---

## Working rules for this file

- One horizon open at a time. Finishing beats starting.
- An item enters **Now** only when everything it depends on is done.
- New ideas go to `planned_scope.md` with their prerequisite named. They do not
  go to **Now**.
- Update this file in the same commit that closes a horizon — same rule as
  `CLAUDE.md` and `CHANGELOG.md`.
- If an item has been in **Now** for more than three weeks, it was too big. Split
  it rather than extending it.

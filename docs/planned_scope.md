# Planned scope — not started

Everything on this page is **not implemented**. It exists here so that it
does not exist in the file tree as an empty script or an empty directory.

An `extends Node` placeholder and an empty folder both read to a newcomer as
either committed scope or abandoned work. Neither is true. This list is the
honest version.

Nothing here is a commitment. Items are built only when an existing system
demonstrably cannot carry the weight, and only when the item serves at least
two systems that already exist.

Design specifications for things on this page, where they exist, live
beside it: the city's reaction to the player is specified in
`NPC_REACTIONS.md`.

Items promoted from this page to active work move to `scope_horizon.md`.

Last reviewed: 2027-01-01

---

## Removed from the tree on 2026-07-29

These files were `extends Node` and nothing else. Deleting them does not
delete the intent — it is recorded below.

### Transport

Tubes, lifts, the metro, a bus, vans and trucks exist (`docs/architecture/transit.md`);
the rows about their stubs are gone.

Duplicate empty stubs of `input_hover_controller.gd` and
`ai_hover_controller.gd` also existed at
`core/controllers/transport/`. The working implementation lives at
`core/controllers/transport/base/input_hover_controller.gd`. The duplicates
were removed; they were never referenced.

### Systems

| Was | Intent | Prerequisite |
|---|---|---|
| `core/world/world_environment_systems/world_environment_systems.gd` | Environment aggregation | Unclear that it is needed at all — `environment_lighting_system.gd` currently covers the ground it was created for |

### Player components

The following directories under `player/player_components/` were empty on
2026-07-29 and removed:

`attributes`, `crafting`, `health`, `hunger`, `progression`,
`save_player`, `sleep`, `wallet`.

Most of these have since been built in concrete form:
`HealthComponent` (`core/components/health_component/`),
`NeedsComponent` (hunger, sleep, warmth), `IrisRecords` (eye credit/debt) +
token items, `EquipmentComponent` / `EquipmentVisualsComponent`,
`WeaponComponent`, `SearchComponent`, `SeatComponent`, and
`PlayerPersistenceSystem` (player save route).

Implemented components under `player/player_components/` today:
`animation_component`, `equipment_component`, `equipment_visuals_component`,
`interact_component`, `inventory_component`, `needs_component`,
`search_component`, `seat_component`, `stamina_component`, `weapon_component`.

| Intent | Note |
|---|---|
| Progression | Tied to identity, which is a core theme rather than a numbers system. Design not settled. Money exists since 2026-12-25: `docs/architecture/money.md`. |
| Attributes / Crafting | No design requirement; stays unbuilt unless two live systems demand it. |

---

## Equipment — remaining open questions (H5 closed)

H5 is done (S1–S7, 2026-08-23), and `PlayerPersistenceSystem` now routes
equipment, inventory, weapon ammo, health, needs and position into `SaveSystem`.
What follows is only what is still undecided or unfinished.

### Still undecided

- **The rest of the item model** — physical volume, anything beyond
  size class and observer readability. It predates this page and lives outside
  the repository.
- **Whether a backpack's own slots are also single sockets** or something else.
- **Second garments & clothing swaps.** A body is one mesh with its clothes on
  (`PersonLook`, `docs/architecture/people.md`), so putting on a jacket taken
  from a body or shop requires a second `PersonLook` (or skinned garment) and
  swap UI. Slots, pockets and `AppearanceSignature` recognition already support
  it once a second garment exists.
- **Field medicine & ammo pickups.** `HealthComponent` has `BLEEDING` and
  `FRACTURE`, and `WeaponComponent` has a finite reserve (80 rounds), but
  bandages/medkits and loose ammunition pickups are not built yet.

### Hard rules that remain in force

- **No belt holster. Ever.** A pistol is concealed in the jacket, and only there.
- Drawing a weapon and `Stance.COMBAT` stay one state, symmetric both ways.
- Clothing is skinned (part of a `PersonLook`); rigid props hang in a grip of `PersonRig`.

---

## Save

Saving is live for both world systems (`GameClockSystem`, `IncidentRegistry`,
`ActorMemoryRegistry`, `IrisRecords`, `LodgingSystem`, `CrowdSystem` counter)
and player components (`PlayerPersistenceSystem`: position, health, needs,
equipment, inventory, weapon ammo).

### Conventions to hold to

- **Save data, not scenes.** No `PackedScene`, no `ResourceSaver` of live
  nodes. A dictionary of primitives.
- **Version the format from the first write.**
- **Nothing durable holds a `Node` reference.**
- **Game time, not engine uptime, for anything durable.**
- **The crowd is disposable; consequences are not.**

### Open questions

- Whether story flags live in their own durable store or as a section of the
  save payload.
- (Decided 2027-01-01: separate, `OnAir`.) Durable wanted/bounty state lives in `OnAir`, separate from `IncidentRegistry` (`max_incident_age` 24 game hours).
- Event orchestration (system) vs the flags it reads/writes (data) — keep
  them separate.
- World-object persistence (H7: dropped items, downed drones, door states).

---

## Input actions defined but not implemented

Present in `project.godot`, read by nothing (`crafting` has been removed):

- `crouch` — bound to `Ctrl`, unread
- `debug_info` — bound to `Enter`, unread

They are documented in `input_map.md` as reserved. If still unread at the
next review, they go.

---

## Known defects

- **CONFLICT-1** (`scope_horizon.md`) — `TpsCombatCameraState` blended yaw
  during `TRANSITION` is discarded.
- **Carbine `HeldFit`** — sits along the forearm; awaits visual palm seating in
  the Item Fitter dock (`docs/ITEM_FITTER.md`).

---

## Not started, not stubbed

Named here so the absence is deliberate rather than overlooked:

- **`IrisAccess` as an observation & refusal.** The reader charges credit and
  records unpaid debt (`docs/architecture/money.md`). Recording an `IRIS`
  sighting log or refusing a flagged identity at upper-stratum doors is not
  built yet.
- **Law-enforcement remainder.** BRPD drones, walking `HUMAN + ROBOT` Patrolman
  pairs, stratum cruisers, `BrpdRadio`, metro `Inspection`, and `OnAir` /
  `VotiveCamera` / `VotiveNews` / `BroughtIn` (witness photographs, city-wide
  bounties, recognition by `FACE`/`CARBINE`/`SOMEBODY`) exist. Cameras do too
  (`docs/architecture/watchers.md`). BRMA (marshals as detectives resolving separate identities,
  `docs/blackrock_authorities.md`, `docs/attribution.md` §5) is not built.
- **Quick money paid for in dependence** (`core_loop.md` §3): built: `PAWN` (`docs/architecture/pledges.md`), `LOANS` and `PAY LATER` (`docs/architecture/loans.md`).
- **Sound**, what is left of it: `docs/architecture/sound.md` and `BrpdRadio`
  are live. Not there: crowd shouts/chatter and music.
- **Aim, stage 2.** The gameplay shot is correct; the weapon barrel pitch stays
  horizontal (`docs/architecture/player_and_camera.md`).
- **`core/map_source/map_data.gd`.** Whitelisted orphan schema in the
  do-not-refactor level-design tool set. Wire it or drop it — Stan's call.
- **Combat remainder.** Health, death, carbine and `Brawl` (street counter-blows
  and mugging) are live. Not built: a second weapon (concealed pistol / melee),
  true TPS lock-on, layered upper-body punch while moving.
- **Missions / forced entry.** Not scheduled; `core_loop.md` forbids quest
  markers.
- **`RaycastService`.** Deliberately not built. Revisit when a third query
  domain appears beyond perception and camera.
- **Key remapping & gamepad support.** Scheduled on the technical track
  (`scope_horizon.md`).

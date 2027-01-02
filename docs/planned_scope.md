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
### Field kit in play

- Flats can yield Skin Seal. It stops bleeding and restores up to 15 HP with a 50% ceiling. Blood and fractures remain. Workshops hold carbine cartons and work jackets. Metro vending sells seal and cartons in the bottom row, while the feeder still sells six provisions. Unpack only with space for all eight rounds. Loading the magazine still takes a reload.
- Offices and residences can yield a six-shot pistol with twelve reserve rounds. Chest pockets only. Both firearms track ammunition by item id, so finding a second copy does not refill it. Separate six-round cartons turn up in those same rooms.
- In [I] wear the work jacket to pack the hoodie, or reverse the exchange. Both fit the same strata. The jacket slows cooling by 25%. Clothing taken from a downed man follows the separate exchange in [clothes](architecture/clothes.md) and cannot be packed. The face is unchanged.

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
- H7 still needs downed drones. LooseThings saves dropped items and Rooms saves door state.

---

## Input actions defined but not implemented

Present in `project.godot`, read by nothing (`crafting` has been removed):

- `crouch` — bound to `Ctrl`, unread
- `debug_info` — bound to `Enter`, unread

They are documented in `input_map.md` as reserved. If still unread at the
next review, they go.

---

## Known defects

- **Carbine `HeldFit`** — sits along the forearm; awaits visual palm seating in
  the Item Fitter dock (`docs/ITEM_FITTER.md`).

---

## Shipped foundations and remaining work

- EyeLog records readings and IrisAccess refuses a shut eye. The BRMA desk in EyeLog keeps the first corroborated credential per face (64 faces, oldest evicted). A FACE notice from a different deed with another nearby eye read can shut that new credential on the usual stratum delay. The same deed or clothing alone cannot link identities. There is no physical marshal or independent investigation of unreported crimes yet.
- Controls already include keyboard/mouse remapping and gamepad bindings. Full controller UI parity remains to be tested.
- PAWN, LOANS and PAY LATER are live. Forced entry exists. Quest markers stay out.
- SoundSystems plays stall chatter, a short panic reaction and a musical cue on lift ascent. These are short cues, not a dialogue system or a continuous score.
- **`core/map_source/map_data.gd`.** Whitelisted orphan schema in the
  do-not-refactor level-design tool set. Wire it or drop it — Stan's call.
- Combat still lacks dedicated pistol poses, melee weapons and true TPS lock-on.
- **`RaycastService`.** Deliberately not built. Revisit when a third query
  domain appears beyond perception and camera.

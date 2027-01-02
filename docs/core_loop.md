# Core loop

Why the player goes out, what they do minute to minute, and how much of it
is actually in the build.

Entry point for anyone joining the project. Read this first, then
`npc_archetypes.md` (what the crowd looks like), then `NPC_REACTIONS.md`
(what the crowd and the city do about it).

Verified against HEAD `054c849` — 2027-01-01

---

## In one sentence

> The player pursues a need through the physical city, reads incomplete
> information about people and surveillance, decides whether an intervention
> is worth its risk, acts with a deliberately narrow physical vocabulary,
> learns what the city made of it, and recalculates the next attempt.

---

## 1. The loop

```mermaid
flowchart TD
	NEED["NEED — the body wants a state"]
	MOVE["MOVE — traverse the city"]
	OBS["OBSERVE — read people and space"]
	DEC{"DECIDE — worth the risk?"}
	ACT["ACT — change the world"]
	KNOWN{"WHAT BECAME KNOWN"}
	ADAPT["ADAPT — recalculate"]

	NEED --> MOVE --> OBS --> DEC
	DEC -->|walk on| OBS
	DEC -->|intervene| ACT
	ACT --> KNOWN
	KNOWN -->|nothing| NEED
	KNOWN -->|something| ADAPT
	ADAPT --> NEED
```

**NEED** — the body or circumstance demands a state: eat, sleep, get money,
reach a place, get rid of a problem. Not a quest marker. A gauge crossed a
threshold and the thought is *I need money*.

**MOVE** — on foot or by hover. Stamina is the currency of the poor: lifts
and tubes cost money, stairs and running cost body.

**OBSERVE** — who is in front of you, whether they carry anything, whether
they are looking at you, who else is looking, and what gets recorded here.

**DECIDE** — whether an intervention is worth its price. Most of the time
the right answer is to walk on.

**ACT** — change the physical state of the world, understanding or
misjudging the cost of being seen. Hit, search, pick up, force with what is
at hand. No hacking, no disguise, no dialogue trees.

**WHAT BECAME KNOWN** — not "was I seen," but which part of what happened
became a fact to the city, and whether that fact is attached to me.

**ADAPT** — change route, time, place or method. Or accept that the next
attempt costs more.

### Why NEED is first

Without it, *move → look → choose → act* describes any immersive sim. The
need is what makes this one specific: the city does not hand out
objectives, the body does. Health, stamina, money, sleep. A gauge drops, so
money is needed, so who here can be taken. The body drives the cycle, not a
quest log.

The narrow verb set is a property of the character, not a poverty of design.
Syd Fortune (Stan, 2027-01-01) is street-level, bottom rung; violence and improvised force are his
entire language. Widening that list means rewriting the character.

**He is not in the city legally, and he has no honest income** (Stan, 2027-01-01). The one thing he is good
for here is hurting people. Never give him a job, a wage or a shift: every way to money that the game adds
goes through somebody it is taken from.

---

## 2. The core statement

> The player constantly decides on incomplete information about what the
> city sees and what it does not yet see.

Not stealth, not crime simulation, not surveillance drama — those are
components. The uncertainty is the game.

- **Consequences are evidence, not stars.** No wanted meter. What is
  punished is what was recorded.
- **After an intervention the question changes.** From "how do I do this" to
  "who knows that I did it."

---

## 3. Needs come in layers

Only the bottom layer belongs in the loop. The others exist and are felt,
but they are never tasks.

| Layer | What it is | In the loop? |
|---|---|---|
| Body | Hunger, fatigue, money, sleep | **Yes.** The only need that honestly closes, which is why it drives the cycle |
| Cost of closing it | There are faster, safer ways to get money than doing it yourself; they are paid for in dependence | Indirectly. The alternative always exists — robbing on your own is simply riskier |
| What he is in the city for | Never closes | **No.** Never surfaced as an objective |

Design rule, and it is load-bearing: **the body pushes, convenience
beckons, the top layer stays silent.** Nothing on the top layer is ever
issued as a task — no markers, no journal, no objectives.

The game serves the character's self-deception: the survival cycle is
itself a way of postponing what he came here for. A player who runs the
loop indefinitely is not stalling — they are doing exactly what he does.

**Risk to watch:** if NEED ends up being nothing but gauges, the game
becomes bar maintenance and the theme drowns in it. The guard is that
bodily pressure must be occasional and legible — a threshold, not a
constant tick. `HealthComponent` is already built that way.

---

## 4. Iris Access is where the layers meet

The eye is passport, wallet, key, identity and status in one — a single
object spanning the whole hierarchy. It pays for food, it opens doors, and
it is what identifies you.

It is a key to a cloud record, not a store. Access can be revoked remotely,
and the holder finds out at the door that did not open. Direct consequence
for OBSERVE: the player cannot check their own standing. They learn it from
a refusal. Whether the city looks for him is another matter: that is on the air for everybody, and so on his own Votive (`NPC_REACTIONS.md` §5),
together with the name in his eye: he always knows who he is at the moment.

---

## 5. An act produces two results

Not one branch — two independent ones. The player can win physically and
lose informationally, and the reverse.

```mermaid
flowchart TD
    ACT["ACT"]
    W["WORLD RESULT — got the thing or not; wounded, downed, killed; opened a route; left a body, an object, a trace"]
    K["KNOWLEDGE RESULT — who saw it; what a drone recorded; whether it was attached to me; what stayed unknown"]
    ADAPT["ADAPT"]
    ACT --> W --> ADAPT
    ACT --> K --> ADAPT
```

Stole the money — success. Got identified — the price. Both branches feed
the recalculation.

---

## 6. What exactly became known

Four outcomes of the same punch in an alley:

| Outcome | State |
|---|---|
| Nobody saw it | No fact exists. The city still knows nothing about you |
| A witness saw the blow but not where you went | The event is known, the direction is not. Knowledge exists but leads nowhere |
| A camera recorded the event but did not link a face | The incident is in the registry, the actor is not established. Dangerous, but still anonymous |
| A drone recorded the incident and your identity | Actor attached to event. A different future |

`IncidentRegistry` already stores attribution — an actor id plus an event,
not merely an alarm flag. The code supports this granularity; what is
missing is any source of knowledge other than the drone.

### Asymmetry of knowledge

The player never gets an omniscient view. Knowledge lives in layers and they
do not agree:

- **Player** — "I think that guy saw me."
- **NPC** — "I saw an assault."
- **Drone** — "an incident is registered in this sector."
- **Registry** — "actor X is linked to incident Y."

No separate system is needed for this. The asymmetry already emerges from
`PerceptionComponent`, the drone's radius, and attribution in the registry.
It is written down here so it does not get flattened by accident.

---

## 7. What is in the build

| Stage | Built | Missing |
|---|---|---|
| NEED | `HealthComponent` with three bands, bleeding and fracture; three needs (`FOOD`, `SLEEP`, `WARMTH`) that speak up at thresholds and cap stamina (`docs/architecture/needs.md`); 154 street stalls, 351 Manifold shops (bowl, tea, hourly bed, bath, heat), 24 Glare halls, cashless `VendingMachine`s with carried provisions, `Brazier` fires in Doggerland, `LodgingRoom` bed + save; money as credit on the eye (`IrisRecords`) and coupons out of pockets in Doggerland (`docs/architecture/money.md`); wounds bleed, bones are set, by light, by a wall or with staples (`docs/architecture/wounds.md`) ; a part of himself pawned for fast money (`docs/architecture/pledges.md`) ; loans, and advertisements for who is late (`docs/architecture/loans.md`) ; a door somebody told him of, for half of what is behind it (`docs/architecture/tips.md`) | — |
| MOVE | Walk, run, jump, lean, look behind, PEACE/COMBAT stance; hovercars with drift/weight; pneumatic tubes; flying metro M1–M3, shafts/lifts, buses B1–B2, artery traffic, five Glare horseshoes; 10×10×4 km three-strata world streaming; day and night; a price for every ride | — |
| OBSERVE | Living crowd by the clock on `PersonRig` (looks, dyes, 277 movements, `docs/architecture/people.md`, `crowd.md`); `PerceptionComponent` + `VotiveProjector` temple beacon; `InteractComponent` + 3D world-space `HoldPrompt` + `InteractAlign`; torn-ink HUD (`PlayerHud`, `EventFeed`, `QuickWheel`, `StrataMapAtlas`) and 3D diegetic `[I]` inventory (`InventorySheet`); six kinds of `Watcher` | — |
| DECIDE | Street literacy is live: people hit back (`NPC_REACTIONS.md` §4b), losing a fistfight costs your coupons, cooks carry more, night thugs lurk by Doggerland stalls, clerks photograph and call BRPD on a 3 s red Votive (`VotiveCamera` / `OnAir`), metro `Inspection` checks tickets, coupons stay below the clouds, two readings near two deeds shut his eye (`EyeLog`), blood on his clothes is minded above Doggerland | — |
| ACT | Punch in COMBAT and counter-brawl (`NPC_REACTIONS.md` §4b); two-handed carbine with finite magazine/reserve (`WeaponComponent`); `HealthComponent` shared by player, NPCs and drones; `SearchComponent` pockets (`Incident.Kind.THEFT`); `InventoryComponent` + `EquipmentComponent` + `[R]` physical drop; `QuickWheel` (`0.25×` slow-mo); `VendingMachine` / stall / shop / hall purchases; temple lamp `[B]` | Taking another garment off a body; vertical aim pitch (`Aim, stage 2`) |
| WHAT BECAME KNOWN | `IncidentRegistry` (stable actor ids, `DIRECT` vs `WITNESS_REPORT`, `ASSAULT`/`THEFT`/shots/killings); `ActorMemoryRegistry` (personal memory with exponential decay by `observation_level` and `AppearanceSignature`); human Clerk Votive transmission → city-wide dispatch + `BrpdRadio`; witness photograph (`VotiveCamera`), `FACE`/`CARBINE`/`SOMEBODY` caption and bounty on the air (`OnAir`, `VotiveNews`, `NPC_REACTIONS.md` §5), red temple lens while recognisable; `Watchers` see it with nobody there (`docs/architecture/watchers.md`) | BRMA cross-identity attribution |
| ADAPT | Sleep in `LodgingRoom` or Manifold hourly beds (`SaveSystem` + `PlayerPersistenceSystem`); switching to coupons / rear bus doors / off-grid routes when in debt; holstering carbine to clear `CARBINE` recognition and red temple lens; other eyes and another name from behind a door in Doggerland (`NewEyes`); getting clean and mended before going up; avoiding cooks who refuse service and crowds/hunters coming for a bounty (`OnAir` / `BroughtIn`) | Tuning bounty prices & crowd response by play; second garment for silhouette change |

Save works: `SaveSystem` walks the world systems on the three-method contract
(`get_save_key` / `get_save_data` / `load_save_data`) checked via
`has_method()`, with versioned primitive payloads and no node references.
Implemented by `GameClockSystem`, `IncidentRegistry`, `ActorMemoryRegistry`,
`IrisRecords`, `LodgingSystem`, `CrowdSystem` (id counter) and
`PlayerPersistenceSystem` (player position, health, needs, equipment,
inventory, weapon ammo).

**Short version: MOVE, NEED, OBSERVE, street-level DECIDE/ACT and city-wide
`OnAir` recognition are live in the build. Minute 1 and Minute 5 close; Minute
10 now has its first full loop (`OnAir` / `VotiveCamera` / `BroughtIn`) ready
to be played, with `EyeLog` refusals beside it.**

---

## 8. The one blocking gap

Every NPC is the same mesh on the player's rig. Nothing about a passer-by
says whether they carry anything, whether they are watching, or whether
they would report it.

So the loop currently collapses in the middle:

```mermaid
flowchart TD
    NEED["NEED — partial only"]
    MOVE["MOVE"]
    X["no information"]
    ACT["ACT — hit whoever is nearest"]
    D["a drone may react"]
    Z["nothing to recalculate"]
    NEED --> MOVE --> X --> ACT --> D --> Z --> NEED
```

**Until this is fixed there is nothing to test** — not the core statement,
not evidence-over-stars, not the 1/5/10 test below. No amount of behaviour
work compensates for an illegible crowd.

The fix is specified in `npc_archetypes.md`: five archetypes, four
readability channels, no profiler UI. Flat placeholder colours are
acceptable at prototype stage so the loop can be felt before meshes exist.

> **Closed 2026-08-26 (H3).** The archetypes and their channels are in, at
> placeholder-colour fidelity, and the loop above no longer collapses in the
> middle. The gap is closed as a *blocker*, not as finished work: silhouette
> and gait are still one mesh and one animation set, and the remaining
> fidelity is deferred past H6 — see `scope_horizon.md`. This section is kept
> because it states why the gap mattered, which is still the reason the
> archetypes exist.

This page said "six archetypes" until 2026-08-26; `npc_archetypes.md` and
`data/npc_archetypes/` have always had five (four on the two-axis grid, plus
Patrolman outside it). Corrected here rather than in the other direction.

---

## 9. Weak points

Named so they are not mistaken for oversights.

- **The price on his head has not been played.** What a deed costs and who goes
  for him at what price (`OnAir`, `NPC_REACTIONS.md` §5) are guesses until Stan
  has walked through it.
- **Nobody has played the refusal yet.** The eye remembers and refuses since 2027-01-01 (`EyeLog`, `docs/architecture/money.md`),
  and the city has eyes of its own (`docs/architecture/watchers.md`): how many of them are too many only playing will tell.
- **Second garment missing.** `AppearanceSignature` recognition is wired for
  both drawn item and worn garments, but only one starter jumpsuit exists, so
  only holstering a weapon is currently playable. A body is one mesh with its head
  on, see `docs/architecture/wounds.md`.
- **Aim pitch (`Aim, stage 2`) and moving punches.** Shots resolve correctly in
  3D, but the held carbine barrel stays horizontal, and empty-handed punches
  still require standing still.

---

## 10. Height changes what OBSERVE means

Surveillance is a gradient, not a difficulty curve.

| Where | Coverage | The danger is |
|---|---|---|
| Caldera floor | Sparse, dark, tight | **People.** You read faces, posture, who is following |
| The shelf between the rims | Mixed | — |
| Outer rim and slope | Dense CCTV, open sightlines, narrow approved routes | **Infrastructure.** You read cameras and routes; the crowd stops being what is worth watching |

Same verb, different grammar. The inversion is deliberate: the safest place
to work is the place with the least protection for its residents — the
bottom is not watched because it is not counted.

The gradient is unchanged by the move to the island; what changed is that it
is now **continuous**, carried by the terrain, instead of three technical
bands. Doggerland, Manifold and Glare survive as what people in the city call
these places — in dialogue and text, never in code (see
`docs/island_rescope_brief.md`).

---

## 11. The 1 / 5 / 10 minute test

A build passes when the answers come from play, not from documentation.

**Minute 1 — what does the player learn to do?**
Read the street and move through it. No lore dump, no prompts. The start is
the caldera floor — what people call Doggerland — which means the first
minute is about the *absence* of attention: dark, crowded, nobody watching.
Not the reverse — cameras and drones at the start break the inversion.

**Minute 5 — what decision do they make?**
How to close a need without leaving a trace they cannot afford. A small
concrete situation, not a quest marker.

**Minute 10 — what changes their behaviour?**
The city learned something, and the old way of closing that same need no
longer works.

Where we are: **Minute 1 and Minute 5 close in play**, and **Minute 10's first
half is now live** (`OnAir` / `VotiveCamera` / `BroughtIn` — cooks turn you
away, hunters come for the bounty, holstering clears `CARBINE` recognition),
awaiting Stan's playtest; refusals and static cameras (`Watchers`) are in
(`scope_horizon.md`).

---

## 12. What this loop is not

- Not a menu of approaches. No seven ways through a door — there is one
  language, and the only question is whether to use it.
- Not a wanted meter with better wording.
- Not stealth. Being seen is normal; the problem is being *linked to the
  act*.
- No planning phase. No menu for studying a target and picking an approach —
  planning happens on the move, out of incomplete information: saw, judged,
  decided, did.

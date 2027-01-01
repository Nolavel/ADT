# NPC archetypes — readability spec

The core loop is: need → move → **observe** → decide → act → what became
known → adapt. OBSERVE currently returns nothing: every NPC is the same mesh
on the player's rig. Until the crowd carries information, the loop reads as
"walk, then hit whoever is nearest."

This page defines the smallest set of archetypes that makes the crowd
readable, and the channels that carry it. Written to be built against
without further explanation — see §6 for what is delegable.

Companion pages: `core_loop.md` (why the player is out here at all),
`NPC_REACTIONS.md` (what the crowd *does*). This page is only about what the
crowd *looks like*.

Implemented for all six roles that have a look of their own: clothes and silhouette, gait, posture, colour (`docs/architecture/people.md`). Last reviewed: 2026-12-25

---

## 1. Two axes

Everything the player needs from a passer-by answers two questions:

- **Worth taking?** — does this person carry anything: coupons, `NPCArchetypeData.pocket`, and only in Doggerland.
- **Watching me?** — will they notice, and does it matter if they do.

The second axis is not an animation state; head-turning already exists via
`LookAtModifier3D`. It is a property of the archetype: some people are
habitually alert, some are absorbed in themselves.

|  | Absorbed | Alert |
|---|---|---|
| **Nothing to take** | Vagrant | Thug |
| **Something to take** | Commuter | Clerk |

Plus three that sit outside the grid, because they change the rules of the
space rather than offer a choice within it:

- **Patrolman** — presence alone suppresses action.
- **Cook** — a good pocket that never moves and is never alone.
- **Mechanic** — hands busy, eyes on the work; one of the few with tools in reach.
- **Witness** — indistinguishable from whichever archetype it wears; see §2.

Eight total. Deliberately small: the whole vocabulary has to be learnable in
the first ten minutes.

---

## 2. The archetypes

**Vagrant.** Bottom of Doggerland. Nothing on them, absorbed, will not
report. Robbing one costs time and returns nothing — the archetype exists so
that "worth taking" is a real judgement rather than a formality.

**Thug.** Materially identical to the player. Alert, fights back, will not
call the police — the bottom does not report the bottom. A risk with no
legal consequence, which makes it the cleanest demonstration of how evidence
works. At night, by a stall, he hunts as well (`NPC_REACTIONS.md` §4b), and what he took is on him.

**Commuter.** Moving with purpose, absorbed in getting somewhere. Something
to take, low resistance. The default target, and therefore the first
archetype whose density needs tuning.

**Clerk.** Better dressed, unhurried, alert to their surroundings, in the
strata where they belong. Worth more, likelier to notice an approach in
time.

**Patrolman.** Walking BRPD, the lower rung of law enforcement: it is dispatched
to a PLACE and never receives a suspect (`docs/blackrock_authorities.md`). The
placed Patrolmen form two authored pairs, each one human leader plus one robot
follower; police drones remain separate units. A pair is two different sensors
rather than one and is a moving no-go zone even before it sees anything.

**Cook.** Behind the counter of a stall (`docs/architecture/needs.md`), always in the same
place, always with people round them, and the till is in their pocket. More to take than
from anybody who walks, and never alone. The bottom does not report the bottom: they do
not call it in.

**Mechanic.** In the yards of Lower Doggerland (`YardCrowd`), at a bench beside a hover somebody
has brought in, at a valve, at crates. Absorbed while they work and there from morning to evening.
They pay in coupons and do not call anything in either.

**Nature is orthogonal to all of the above.** Human, synthetic or robot is a
separate axis from the role, because it changes what an actor can PERCEIVE
rather than how it behaves — reading a retina is exclusively mechanical. All
four placed Clerk actors are human; the Clerk archetype supplies their caller
role but does not own their nature. The two robot Patrolmen prove the same role
can span natures. Assignments and the rule:
`docs/blackrock_authorities.md` §0. Must be identifiable at
maximum distance: the player has to be able to route around one before
committing to anything.

**Witness.** Not a visual archetype. A flag on any of the above, held by a
minority, enabling the Call response. It carries **no** visual tell by
design (`NPC_REACTIONS.md` §4): if witnesses were identifiable, the player
would clear sightlines and the crowd would become a puzzle.

**What somebody is worth to them** when the city pays for him is in `takes_at` and `shies_at`, and in the table of `NPC_REACTIONS.md` §5.

---

## 3. Channels

> The comic onomatopoeia layer is a **different** channel from these and is
> documented separately in `docs/visual_language.md` — these four say *who
> someone is*, continuously; a comic word says *what just happened*, once.


`ActorInfoLabel` is the one deliberate stress-build exception: it permanently
states nature, archetype and health while the 36-NPC prototype is measured. It
is not a scan mode and is not the finished readability solution. Four world
channels still carry the player-facing vocabulary:

| Channel | Carries | Implementation |
|---|---|---|
| Silhouette & clothing | Wealth, role | `looks`, `looks_of_machines`, `dyes` |
| Gait | Vulnerability, hurry, state | `manner`: which movements, and as fast as they are |
| Attention | Alert vs absorbed | Head direction, turn frequency, stance |
| Density & mix | Which stratum's rules apply | Spawn composition |

Posture is part of it: `NPCArchetypeData.postures`. A commuter waits with a slate or folded
hands, a vagrant squats, a thug stands ready, a clerk stands straight. **A hand at the ear is
not a posture. It means this one is reporting you**, and nobody does it for another
reason.

**Rule: an archetype must be identifiable from behind, at distance, in
motion.** If two archetypes need a front-facing close-up to be told apart,
they are the same archetype. The player reads the crowd while moving through
it, never while standing and inspecting it.

**Rule: channels are consistent across the whole population.** They are a
vocabulary, not decoration on individual NPCs.

---

## 4. What each one looks like

One tells a role by what they wear and how they go, and the colour says it again. All of it is
data in `data/npc_archetypes/`; who of a role is which goes by their number and stays so.

| Archetype | Wears | Goes | Colour |
|---|---|---|---|
| Thug | hoods, a tracksuit | loose, from the shoulders; stands ready | Black |
| Patrolman | a beret or a cap and a badge; the robot of the pair a visor or a mask | straight, evenly | Red |
| Clerk | suits | upright, unhurried | Blue |
| Resident | the same suits | upright, unhurried | White and cream; the Glare only (`data/crowd/glare_mix.tres`) |
| Commuter | work jackets and hard hats, coats, cardigans | briskly | Grey |
| Vagrant | a woollen hat, overalls, a vest, high boots | shuffles, limps, sways; squats | Brown |
| Cook | whites and a cap | hardly ever | Off-white |
| Mechanic | overalls, work jackets, high boots | evenly, to work and home | Petrol |

Colours are a few sets a role (`PersonDye`), the hue of the role in all of them. The colours began
as a legend for the greybox and are kept because they read from afar; **they may not be the only
thing that tells two roles apart**. A new look has to pass the rule of §3 in grey.

The player wears a hood and black, like a thug. That is meant: at the bottom they are nobody.

Doggerland's readability cannot depend on
colour at all — the stratum is dark and tight, and its crowd must separate
by silhouette and motion under low light.

---

## 5. Composition per stratum

Same archetypes, different proportions. This is what makes the strata feel
different without new content.

| Stratum | Dominant | Rare | Absent |
|---|---|---|---|
| Doggerland | Vagrant, Thug | Clerk | — |
| Manifold | Commuter | Vagrant | — |
| Glare | Clerk | Commuter | Vagrant, Thug |

Consequence, and the reason this table matters more than it looks: the
player's read shifts as they climb. At the bottom the danger is people, and
the player reads faces and posture. At the top the danger is
infrastructure — cameras, approved routes, sightlines — and the crowd stops
being the thing worth watching. Same verb, a different grammar per stratum.

Open: witness flag density per stratum, and whether the flag is static per
NPC or rolled per incident.

---

## 6. Delegation

Open to a contributor against this page:

- More looks for a role, satisfying the identifiability rule in §3: `people.md`, Adding.
- More movements for a manner, against the two frames there are.

Needs a spec from the owner first: spawn composition tuning, witness flag
assignment, anything touching `PerceptionComponent` or `IncidentRegistry`.

---

## 7. The test this page has to pass

Walking one street with the prototype labels ignored, the player should be able to
think:

> That one has something worth taking.
> That one is watching me too closely.
> Those two saw what happened.
> Nobody here noticed.

If a build cannot produce those four thoughts, the archetypes are not
distinct enough, and no amount of behaviour work will compensate.

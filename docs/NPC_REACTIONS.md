# NPC reactions — design specification

This page is the design the crowd and the city's responders are built
against. It is not a task list and nothing here is scheduled.

The design was settled in discussion and lived outside the repository, which
meant a contributor could not find it. Sections 2, 3, 5, 6 and 7 are still
unbuilt; section 4 is partly built. See Status below for the split.

Read `CONTRIBUTING.md` before picking any of it up. This page also assumes
`core_loop.md` (why the player is out here, and the loop this design answers)
and `npc_archetypes.md` (what the crowd looks like before any of this
triggers) — read those first if you have not.

Last reviewed: 2026-09-05

---

## Status

Built:

- `IncidentRegistry` (`core/world/incident_registry/`) — a bounded, aging log
  of reported facts. Deliberately not player-specific: the player's direct hit
  and a committed human Clerk Votive report use the same `report()` path.
- `PatrolDroneController` — goes ALERT on an incident within
  `alert_incident_radius`, with OBSERVE a rung below, spotlights the player
  while alerted, and reverts after a memory timer.
- NPCs — the player's rig, idle/walk animation, head turn via
  `LookAtModifier3D`, wandering, paths round buildings and people,
  damage/knockdown, durable personal memory, permanent actor labels, and two
  walking HUMAN + ROBOT Patrolman pairs.
- The player's punch (`COMBAT` stance, `mouse_left_button`).

Not built: pursuit (a Patrolman walks to where it happened, not after the
player), a general witness flag beyond the current Clerk caller role,
and the finished player-facing systems in sections 2, 3, 5, 6, 7.

Design rule: `mouse_left_button` splits by `PlayerState.Stance`, not by
camera view. In `COMBAT` it throws the punch; in `PEACE` it is unclaimed.
Raising fists is the same statement regardless of how the camera is framed,
so the stance axis — not the view — is what gates the action. The rule
predates the isometric removal (2026-09-02), which retired the second
meaning this button used to carry (click-to-move's stop/cancel) and left the
rule itself untouched — the player can still walk with fists raised, they
just can't
throw a punch while doing it: the punch additionally requires standing
still, since this project has no animation layering to blend it over
locomotion.

---

## 1. Why the crowd is load-bearing

The core minute of play is: move with the crowd → read people and space →
either avoid a threat or strike and rob → keep moving — the same NEED →
MOVE → OBSERVE → DECIDE → ACT loop laid out in full in `core_loop.md` §1,
compressed to the part the crowd is on stage for. Every verb in that
loop takes the crowd as its object. A crowd that only walks past turns the
core loop into scenery.

This has a direct consequence for implementation order: **readability comes
before intelligence.** An NPC that is easy to classify at a glance is worth
more here than an NPC that plans well.

---

## 2. Readability — the crowd must remain legible beyond prototype UI

> How a reaction is *stated* on screen — the comic onomatopoeia layer, its
> word-on-event rule and its distance gate — is in
> `docs/visual_language.md`. This section is about the crowd being readable
> at all; that one is about the frame's own voice.


`npc_archetypes.md` §3 is the fuller, more recent version of this section —
six named archetypes built against these channels, plus placeholder colours
for prototyping before meshes exist. Kept here for the reasoning behind why
readability matters at all.

The permanent `ActorInfoLabel` is a deliberate stress-build exception: nature,
archetype and health are exposed while 36 live NPCs and the new pair behaviour
are judged. It is not a scan mode or the final answer. The player must still
learn to read the crowd itself through these four channels:

| Channel | Reads as | Carried by |
|---|---|---|
| Clothing | Wealth — is this worth robbing | Mesh / material variant |
| Gait | Vulnerability — is this an easy target | Locomotion speed, posture, animation set |
| Attention | Threat — is this one looking at me | Head/eye direction, stance |
| Stratum | Which rules apply here | Population mix per stratum |

Design rule: an archetype must be identifiable from behind and at distance.
If two archetypes need a front-facing close-up to be told apart, they are
the same archetype.

Player skill in this game is street literacy. It has to be learnable by
observation alone, which means the channels above must be consistent across
the whole population, not decorated per NPC.

---

## 3. The city telegraphs before it punishes

Any hostile crowd response escalates through visible stages:

```
glance  →  shove  →  shout  →  hit
```

The player must be able to read stage one and withdraw. A response that
skips to the last stage reads as an engine defect, not as a rule of the
world — the player concludes the city is unfair rather than that they were
careless.

Worked examples:

- Standing in an NPC's path: glance, then a shove, then a slap.
- Blocking a queue (a pneumatic tube boarding point, for instance): the
  crowd escalates collectively and beats the player out of the way.

This is also the tutorial. The city explains nothing verbally; it explains
itself by reacting in a legible order.

---

## 4. Incident response — the crowd reacts by chance

Violence in the city is a local incident, not a norm. The crowd is shocked
every time. Within earshot of an incident, an NPC picks a response:

| Response | Effect |
|---|---|
| Flee | Leaves the area, no report |
| Freeze and stare | Stays, no report, blocks flow |
| Call | Reports the incident |

**The current Call requires both a calling role and a human-owned Votive.**
`NPCArchetypeData.is_witness_caller` supplies the role (Clerk today), while
`ActorBase.has_votive()` excludes synthetics and robots. The broader witness
flag described below is still a future population rule; the current four
human Clerks are its deterministic vertical-slice stand-in.

The reason for the flag is design, not performance: if every bystander could
report, the player would optimise by clearing lines of sight, and the crowd
would become a puzzle. With a minority, the player cannot know which
bystander is dangerous, so the correct play is prudence rather than
calculation.

The flag is also cheap. Deep behaviour is needed on few agents; the rest is
a small reaction state machine. This matters at the population densities the
city implies.

Open: how witness density scales per stratum.

The second question this section used to leave open — whether the flag is
static per NPC or rolled per incident — is no longer quite the right
question. `attribution.md` reframes the Call response as a transmission the
player can see happening (§6, §7): once "who is reporting" is legible on the
witness's own Votive rather than a hidden coin flip, the flag stops being a
secret the player has to reverse-engineer and becomes something the player
reads and reacts to in the moment. See that page for the shape this now
takes.

#### Who learns about an incident, and how far it travels

Two separate channels, and keeping them apart is what gives a witness value.

| Channel | Reaches | Who |
|---|---|---|
| **Noticed it directly** | Own perception radius — drone 60 m, NPC 25 m | Whoever happened to be near |
| **Told, via a committed Votive report** | The whole city, no distance limit | Every drone; every responding archetype |

A drone hovers over the ground, so it goes to what is reported from its own
stratum. In the Manifold and the Glare the cruisers go.

An ordinary bystander only ever reacts to the first: they do not learn about
a mugging across town, and their Flee/Freeze roll stays bound to earshot. The
second channel is what a report *is* — a witness spending three visible
seconds on their Votive is spending them to reach units that could not
possibly have seen anything.

The consequence the player should be able to feel: **a punch nobody calls in
stays local.** One nearby drone might notice, or nothing happens at all. A
punch a Clerk calls in brings drones across the map and Patrolmen at a run.
The difference between those two outcomes is the entire point of §4's
witness, and until dispatch existed it was invisible in play.

Implementation note: the channel is carried on the incident itself
(`Incident.Source`), not inferred from who called `report()`. Catch-up
queries — a drone scanning as it patrols, or state restored from a save —
stay on the first channel only; being told something is a thing that happens
now, not something replayed out of a file.

---

### 4a. Intent, before anything has happened

A responder reacts to two different things, and they are not the same rung.

**A reported fact** — an incident in the registry — is grounds for ALERT.
Something happened; the drone addresses the player.

**Intent** — a drawn weapon while the player is in `COMBAT` stance — is
grounds for attention only. The drone moves to OBSERVE: it turns, it
follows, it makes clear it is watching, and it does not escalate. The
attention is released when the player returns to `PEACE` and holsters.
Nothing is recorded, because nothing was done.

This gives the player a way to be read as dangerous without being guilty,
and a way to defuse it that costs only a stance change. It is the same
telegraph principle as section 3, applied to responders rather than the
crowd: the city shows its attention before it acts on it.

Prerequisite: weapon-in-hand does not exist yet as a state. `PlayerState.
Stance` is deliberately boolean (PEACE/COMBAT); the weapon axis is meant to
sit on top of it as an orthogonal modifier. Until it lands, a drone cannot
distinguish a raised stance from a drawn weapon, which is why stance alone
was removed as an ALERT trigger — the city was reacting to a pose.

### 4b. Hitting back

Built 2027-01-01 (`npc/controllers/brawl.gd`, `NPCArchetypeData.fights_back`). Until then nobody in the city could hurt the player but a
ticket inspector, and walking on was never the right answer.

- **The first blow puts anybody down. Then they get up and it shows who they are.** A thug and a patrolman always come at whoever it was, a
  mechanic and a cook sometimes, a vagrant and a commuter hardly ever, a clerk never. Who does not fight runs, as before.
- **It shows before it does** (§3): fists up, a step, an arm drawn back for 0.4 s, and the blow lands on whoever is still there. One can step away, and
  one can walk off: after 15 m, or nine seconds without a blow, it is over.
- **A guard holds one fist.** Half of it goes through, and the answer comes at once, so hammering costs something. The next blow goes through the guard. A shot does not ask.
- **Two of the BRPD are two.** Who strikes one has both of them.
- **Fists do not kill the player.** Below 43 % it is decided, while his legs still carry him. A thug takes his coupons and runs, and can be caught with them. Patrolmen leave it at that.
- **At night thugs work too** (`StallCrowd`): in Doggerland one may lean among those who eat at a stall and go after somebody who walks off alone. What he took he carries. Who
  sees it is startled; nothing is filed, because the record could only name the player and the bottom does not report the bottom.
- **Only for money does anybody run.** Who was struck comes after the one who did it at a walk, and lets somebody go who walks off.

Not decided: whether others take a side, whether a thug remembers and comes back (§8), what the BRPD does with somebody it has beaten.

---

## 5. Consequences are evidence, not stars

There is no wanted meter. What is punished is the *recorded* deed. A job is
clean when all three hold:

1. No drone or camera fixation.
2. The victim is not linked to law enforcement.
3. No witness flag triggered.

If all three hold, the city never learns of it. Thug-on-thug violence is
additionally invisible by class: the bottom does not call the police.

If the deed *is* recorded, the response is not a chase. The city broadcasts
the face and prices the head, and collection is left to whoever is nearby —
which at the bottom means people materially identical to the player. The
loop inverts: the crowd starts reading the player the way the player reads
the crowd.

**Built 2027-01-01** (`OnAir`, `core/world/on_air/`), to Stan's choice of three questions:

- **Somebody takes his picture** (Stan: a photograph and no drawing, that is how it is in life). The witness's Votive flashes and clicks (`CLICK`), and one sees from across the street who it was. Then it is
  sent, for 3 s, as ever. Struck down before or during that, there is nothing.
- **What is in the picture is what the city has** (`VotiveCamera`): the place, the one on the ground, what is in his hand, and him, out of the eyes of that witness. From 6 m he has a face, from 11 one sees what he holds, from farther he
  is a few dots. From behind he has no face at all, and turning away before it clicks is enough. With a wall between them nobody takes anything.
- **One sees that one has been seen** (`Witnessing`, since 2027-01-02). Until the click they do one thing after another, each with a sound of its own: start and catch their breath, look up from the one on the ground to him, step back if they
  are afraid, raise a hand to the temple while a light grows there. Whoever is paid to see to such things (clerk) has it after 0.5 to 1 s, a passer-by after 1.5 to 3, somebody afraid a good second later; a camera at once.
  Nobody in sight by then, and the hand comes down again. While it is sent one hears it four times.
- **Whoever only hears it turns round** (agent's rule, 2027-01-02). In the open street 4 of 42 blows by a bot had been looked at by somebody who tells. Now a clerk or a resident within 16 m turns in 1 to 1.8 s, and if he then stands within 3.5 m of the one on
  the ground, he is the one who did it, and it goes on as above. Whoever walks off at once is not there any more.
- **Coming at somebody who tells** drives them off from 6 m on. From farther away they only step back and go on telling.
- **A report that got through puts the picture on the air**, and beside it three things: what was done (`BEATEN`, `ROBBED`, `SHOT`, `KILLED`), the price, and **what he is known by** (`AirNotice.Known`): `FACE`, `CARBINE`, or only
  `SOMEBODY`, by which nobody finds anybody. So he knows whether to run, to put the carbine away, or to shrug.
  There is no name in it. Two notices are never compared, the city does not guess that they mean the same man.
- **Blood on his clothes does the same without any price**, from 16 m and above Doggerland only. Below, whoever cannot run is robbed. Both: `docs/architecture/wounds.md`.
- **He always can find out how he stands** (Stan, 2027-01-01: one has to know who one is and whether one is looked for). On `X`, when he comes into the city and whenever it changes his Votive shows his card: his name,
  his tokens, and `NOBODY LOOKS FOR YOU`, `NOT KNOWN TO BE YOU` (somebody is looked for; what by, and for how many hours yet) or `THEY LOOK FOR YOU`.
- **He is told by his own Votive** (`VotiveNews`; Stan: no stars, but one has to know). When it has come to where he stands, or he comes to where it is, it unfolds red beside his head by itself for
  two and a half seconds, with a sound: the same picture and price everybody sees, so he knows what gives him away. The lens at his temple then burns red for as long as somebody there could know him as he looks
  now, and goes back to blue when not: with only his carbine on the air it does so as he puts it away. Nothing of it is in the HUD, and with something else open it waits.
- **Everybody else sees it** as holograms: over stalls and docks, at station gates, tube bells and the gates of a quarter, in the halls of the Glare, on a third of the boards of the Manifold, and now and then on anybody's Votive.
- **Everybody looks for themselves** (`PriceOnHim`), as well as one can from there: a face from 6 m and not from behind, a thing in the hand from 11, both clothes and thing from
  farther. With the carbine away only a face still gives him away. They stop, and after 0.35 s their Votive unfolds red before their eyes with the one the city looks for, and they hold him against it for 0.8 s. Out of their sight for half a second, or with his back to them, and it is nothing. Whoever will come for him then turns to him (`IT'S HIM`, and a low stroke) and half a second later comes, at a walk. They run when he runs, when he gets 2.5 m farther off, or after 6 s. Who has lost him looks round for 3 s. Then it goes by what he is worth to them:

| Role | From | What they do |
|---|---|---|
| Patrolman | 1 | comes for him |
| Clerk, resident | 5 | steps back; a clerk calls it in, and the BRPD goes to the place |
| Commuter | 15, 165 | steps back, comes for him |
| Thug | 25 | comes for him |
| Mechanic | 25, 100 | steps back, comes for him |
| Cook | 45 | `NOT YOU`, neither for the eye nor for a coupon |
| Shops of the Manifold | 125 | `NOT YOU` |

- **The price**: theft 10, a blow 20, a shot 50, a killing 100, twice that for one of the BRPD and twice in the Glare. That is for a face; for a thing in the hand half of it, for somebody a fifth. All that fits him counts together. It melts away with the notice: a silhouette
  is shown for 4 hours of the city, a thing for 8, a face for 24.
- **Whoever was struck tells as well** (since 2027-01-02, `OnAir.will_tell()`). A bot robbed nine people in the street by day and nobody had told: who does not look that way in that moment runs, and the one it was done to
  kept quiet. Now he gets up, runs, and 14 s later it is told, whether anybody is near him or not. His Votive has what he saw: a face if he was struck from in front, a thing in the hand if from behind, and
  with empty hands that is `SOMEBODY`. Struck down again, he tells all the same; killed he does not, and that the pattern remembers. Who has nothing worth taking tells nobody.
- **News goes up quickly and down slowly.** In the Glare it is there in seconds, in the Manifold after two or three minutes of play, in Doggerland after four, and of what is reported down there
  two in five are lost. So below he has time, and no safety: thugs watch the air as well.
- **At most three go for him at once**, and whoever runs gets away. Caught (`BroughtIn`): his coupons are gone, three hours have passed, he lies in the poorest quarter, and with that he has paid. Nothing is shown of him any more.
- **Only time and height bring the price down.** Somebody who sees to it for a favour would be the dependence of `core_loop.md` §3, and is not decided.

Open: how fixation is telegraphed. The player must be able to tell that a
drone or camera recorded them; the escalation rule of section 3 applies
here too, and no mechanism has been chosen.

---

## 6. Surveillance is a gradient, not a switch

| Stratum | Coverage | Reason |
|---|---|---|
| Doggerland | Sparse — few drones, dark, tight geometry | The city does not count this population, so it does not watch it |
| Manifold | Moderate | — |
| Glare | Dense — CCTV, open sightlines, narrow approved routes | Everything of value is here |

Height equals visibility. This is the same axis as wealth, light and
transport cost; it is not a separate difficulty curve and should not be
tuned as one.

The inversion is deliberate and should survive implementation: the safest
place to commit a crime is the place with the least protection for its
residents.

---

## 7. Advertising reads the player

Advertising stands are the diegetic HUD. They respond to the player's
current state — food when hungry, flophouses when sleep is due, security
services after an incident. This replaces status bars, and it is the primary
way the city demonstrates that it registers the player without addressing
them.

Some ad content is deliberately non-actionable: it carries no address, no
lead, and no interaction. That is a narrative rule, not an oversight. Do not
"fix" it by wiring it to a destination.

---

## 8. Not designed yet

Named so the absence is deliberate:

- Retribution inside the bottom. There is no police response to
  thug-on-thug violence; what replaces it — street revenge, standing among
  peers — is undecided.
- Spawn composition — which archetypes appear together, in what proportion,
  per stratum and time of day.
- ~~Whether a durable wanted record is the same object as `IncidentRegistry`
  or a separate one.~~ Separate, decided 2027-01-01: `OnAir` (§5), which outlives it. The registry already carries stable actor ids and
  game-hour timestamps (H1, see `CLAUDE.md`'s `IncidentRegistry` entry) — the
  node-reference/engine-uptime problem this bullet used to describe is fixed.
  What is still short-lived is retention: `max_incident_age` defaults to
  `24.0` game hours (one day), and a durable wanted record needs to outlive
  far more than that. Decide before a second consumer arrives.

---

## 9. Delegation boundaries

Open to a contributor, against this page:

- Archetype meshes and materials that satisfy section 2, to written spec.
- Locomotion and reaction animation sets, against the existing rig.
- Ambient crowd audio per stratum, and incident reaction audio (see
  `planned_scope.md` — no audio system exists, the seam is clean).

Needs a spec from the owner first:

- Witness flag assignment and the incident response state machine.
- Anything touching `PerceptionComponent`, `IncidentRegistry` or
  `PlayerState`.

Not open: the evidence and wanted rules of sections 5 and 6. They are tied
to systems and story beats that are not public.

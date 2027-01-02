# Pattern: how he goes about it, and what it costs him

Why: a face and a name can be changed, a way of acting cannot. `Pattern` (`core/world/pattern/`) is a `WORLD_SYSTEM_SCRIPTS` entry with one
number. It is never shown. There is no level, no star and no message: one hears it, because nobody talks.

## What makes it louder

| | Adds |
|---|---|
| He went first, for somebody who was not fighting | 0.05 |
| Left lying, alive | 0.01 |
| Another struck, he had waited for it and helped himself (`uproar.md`) | 0.06 |
| Killed with one blow or one round | 0.22 |
| Killed after having been struck down | 0.26 |

`QUIET` below 0.35, `HUSHED` from there, `GIVEN_UP` from 0.8: nobody minds one dead man, two are known, three are feared. It fades by 0.028 an
hour of the city, a day or two to silence. A tenth of everything stays for good, up to 0.5. New eyes, other clothes and being brought in
change nothing. Saved with its floor. The numbers are an agent's, to be tuned by playing.

## The street (`world/crowd/hush.gd`, Doggerland only, on foot)

- **HUSHED.** Whoever he comes within 13 m of stops talking, turns their back on him for a moment and leaves, a little brisker than they came
  (`CrowdVenue.turn_away()`, each venue in its own way). The murmur is gone in two seconds. Where he stands no place fills up again
  (`Hush.is_over()`, 19 m); once he has gone it does, by itself.
- **The cook goes too**, or stands with the face to the wall where there is no way out. Nobody serves him. The pots he can have: that is a theft
  as at any stall without a cook, so nobody starves in an empty street.
- **Those who live off others leave him alone** (`OnAir.may_rob()`), however badly he bleeds.
- **GIVEN_UP.** With his fists up, a weapon in his hand or at a run everybody within 11 m lies down or crouches (`IdleNPCController.give_up()`),
  whoever was calling or running included. They get up 4 to 8 s after he has calmed down.
- The police mind him neither more nor less. In the Manifold and the Glare nobody knows the pattern yet.

## Where he sleeps (`world/lodging/night.gd`)

One `Night` for every bed. Every sleep saves the game, last of all: what was taken is gone in the saved game as well.

| Where | Hours | What it costs |
|---|---|---|
| The room by the spawn | 1 to 8 | The bed. The door holds |
| A bed by the hour, an armchair in the Glare | 1 | The price. The bed has a bad lock: it is taken for 0.18 louder |
| A bench in Doggerland or the Manifold (hold F while sitting) | 4 | All coupons and all food he carries, always. The cold goes on |
| Any seat in the Glare that lets him sit | 2 | He comes to in the cell of the `Precinct`. The fine |

| | He sees | He gets |
|---|---|---|
| `QUIET` | Dark | All of it |
| `HUSHED` | Lines through the dark, as from a camera. The heart beats in his eyes for 7 s afterwards | All of it |
| `GIVEN_UP` | A lock turns, something red goes along under the door. Nobody is there | Half the rest, half the healing |

## The precinct (`world/precinct/`)

A cell on the ring of the Manifold, on a floor of its own outside the railing. `tools/way_planner/plan_precinct_cli.gd` has hung it there and
written it into `data/ways/plates_manifold.tres`; whoever plans the decks anew runs it again afterwards. Its front of light is off when he wakes. Two stand before it, a human and a robot. If his eye is shut or he is looked for they do not
keep him: he is thrown down to Doggerland (`BroughtIn.throw_down()`).

## Not built

Squads in the Glare for whoever is too quick. An archive of patterns behind every new pair of eyes. Waiting near somebody who is after him
costing more strength than fighting. Anybody robbing him while one can see it.

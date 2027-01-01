# Money

There are two kinds, and the difference is who remembers. What things cost is in
`data/fares.tres`. Why the player needs any: `docs/core_loop.md` §1, §3 and §4.

## The eye

- **The credit is not in the eye.** `IrisRecords` (`core/world/iris_records/`) keeps it for the
  city by identity, together with what somebody owes. Another pair of eyes would be another
  account. It is saved.
- **`IrisAccess`** (`core/components/iris_access/`) is whatever reads eyes: a gate, the door of a
  bus, a tube, a car. Looking is all it takes. Whoever passes is charged without being asked.
- **One learns how one stands at the gate.** Its sign says what was taken and what is left, or
  `NO CREDIT`, or `OWES 20`. The HUD (`PurseReadout`) shows credit and tokens for a few seconds
  when they change or on `X`, never what is owed.
- The crowd has no accounts. For them a reader only lights up (`wave_through()`), so the book
  holds nobody but the player and cannot grow.

## Tokens

- An item in the inventory like any other, `token`. Nobody writes them down.
- **They come out of pockets.** `SearchComponent`: hold F beside somebody who is down. They get
  up again after some three seconds unless they are dead. How much there is depends on who it is
  (`NPCArchetypeData.pocket`), a pocket is emptied once, and it goes with the person, not with
  the body lent to them. Taking something is `Incident.Kind.THEFT`: nobody hears it, but whoever
  sees it has seen it.
- **Above the clouds nobody takes them.** An `ExchangeMachine` before the gates makes credit of
  them, and reads the eye for it.

## One chooses by where one goes, not in a menu

| | By eye | With a token | Without either |
|---|---|---|---|
| Metro M1, M2 | 4, the glass lanes | 1, the barred lane | Leap over the glass: it has seen who that was, 20 owed. Slip in behind somebody at the bars: nobody knows |
| M3 | 8 | no | Leap |
| Bus | 2, the front door | 1, the box at the rear door | The rear door, nobody looks |
| Tube, lift between the strata | 6, 12 | no | no |
| Car | 4, then 1 for every 500 m | no | no |
| A bowl at a stall | 3, in the Manifold 6, in the Glare 12 | 1, below the clouds | With the cook on the floor one helps oneself: a theft, if anybody sees it |
| A bed | 10 | no | One sleeps and owes it |
| Out of a wall in the Manifold | tea 2, heat 2, an hour in a bed 3, a bath 4, a bowl 6 | no | no |
| In a hall of the Glare | a cup 8, a quiet hour 12, dinner 18 | no | One is let up from the seat again |

While something is owed nothing that reads eyes lets one pass, until there is enough for the
debt and the price. Then it takes both.

**Earned honestly**: at the wheel of a bus, 1 for every passenger. At the lever of a train, 2 for
every stop. **Under a green sign of the Manifold** (`Job`, `Shift`):

| Sign | Pays | Terms |
|---|---|---|
| `HANDS WANTED`, repairs, batteries, bolts, pipes | 3 an hour | always |
| `NIGHT SHIFT` | 5 an hour | from 22 to 6 |
| `WELDERS` | 5 an hour | it burns 2.5 health an hour |
| `DOUBLE SHIFT` | 36 | eight hours, nothing for whoever leaves before |

- One stays as long as one likes: the clock of the city runs thirty times as fast (`GameClockSystem.time_scale`), four seconds an hour, and F
  is the way out. An hour begun is not paid for. Whoever is hit is free at once.
- **It is paid for with the body.** Eight hours at the bench are eight hours without a meal and without sleep. Whoever gives way is sent home
  and not taken on again before they have eaten or slept.
- Eight hours of hands bring 24. A day in the Manifold costs some 34, one over the ice some 16: one works up there and lives down here.
- To whoever wants something and has not got the price of a bowl, the boards show the open hand of work.

## Contracts

- **`HoldSpot`** (`core/components/hold_spot/`) is a place where F is held: a slot, a machine, a
  body. One press does one thing, whoever else is in reach.
- **`FareGates`** stand `MetroStation.GATES_AT` from the middle of every platform one enters from
  outside. The crowd passes them through `lead_through()` only; `PlatformCrowd` sees to it. Who
  pays how: `NPCArchetypeData.pays_by_eye`.
- After an assault on a platform its gates stand open for 25 s and read nobody. People run.
- `FareGates.has_ticket` is whether the player has paid for being on the platforms. It lasts
  until they leave by the gates. On a bus nobody asks yet.

## Who asks for it: `Inspection` (`world/crowd/inspection.gd`)

- **A human and a robot of the BRPD**, one pair for the whole city, at most every four minutes.
  They stand behind the gates of a station and look at who comes in, more often above the clouds.
- When the player takes a train there they get into the car within 34 m that is nearest to his,
  go through it one to each end, and at every stop into the next one. Whoever leapt over the
  glass under their eyes is followed however far.
- Beside the player they ask (`TICKET`), and the robot reads the eye. With a ticket it is `PAID`.
  Without one 20 are owed, and at the next stop it is `OFF`: they stand between the player and
  the rest of the car and shove towards the door. The third and the fourth shove hurt.
- One can see them coming, let the train go, take a car far from the gates, or get off first.
  With one of them on the floor nobody reads anything, and that is an assault on the police.

## Not decided

Whether the city keeps where and when it read one.
Whether credit is cut off for somebody it is looking for. The quick money that is paid for in
dependence.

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
| Tube | 6, through the clouds 12 | no | no |
| Car | 4, then 1 for every 500 m | no | no |

While something is owed nothing that reads eyes lets one pass, until there is enough for the
debt and the price. Then it takes both.

**Earned honestly**: at the wheel of a bus, 1 for every passenger. At the lever of a train, 2 for
every stop.

## Contracts

- **`HoldSpot`** (`core/components/hold_spot/`) is a place where F is held: a slot, a machine, a
  body. One press does one thing, whoever else is in reach.
- **`FareGates`** stand `MetroStation.GATES_AT` from the middle of every platform one enters from
  outside. The crowd passes them through `lead_through()` only; `PlatformCrowd` sees to it. Who
  pays how: `NPCArchetypeData.pays_by_eye`.
- After an assault on a platform its gates stand open for 25 s and read nobody. People run.
- `FareBox.has_paid()` is all that knows whether the player has a ticket on a bus.

## Not decided

What else costs something: a bed, food. Whether the city keeps where and when it read one.
Whether credit is cut off for somebody it is looking for. The quick money that is paid for in
dependence.

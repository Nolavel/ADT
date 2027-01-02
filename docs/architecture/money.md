# Money

There are two kinds, and the difference is who remembers. **Tokens** are the money of the whole city and are on the eye (`credit` in the code). **Coupons** are what Doggerland has
instead of cash, as in a war (Stan, 2027-01-01): cut off a printed sheet, good for a bowl or a ride, and worth nothing higher up. What things cost is in
`data/fares.tres`. Why the player needs any: `docs/core_loop.md` §1, §3 and §4.

## The eye

- **The credit is not in the eye.** `IrisRecords` (`core/world/iris_records/`) keeps it for the
  city by identity, together with what somebody owes. Another pair of eyes would be another
  account. It is saved.
- **`IrisAccess`** (`core/components/iris_access/`) is whatever reads eyes: a gate, the door of a
  bus, a tube, a car. Looking is all it takes. Whoever passes is charged without being asked.
- **One learns how one stands at the gate.** Its sign says what was taken and what is left, or
  `NO TOKENS`, or `OWES 20`. The HUD (`PurseReadout`) shows tokens and coupons for a few seconds
  when they change or on `X`, never what is owed.
- **The eye has a name in it** (`IrisRecords.get_holder()`). It stands on his own card on the Votive (`StandingCard`), with what is on the eye and whether anybody looks for him.
- The crowd has no accounts. For them a reader only lights up (`wave_through()`), so the book
  holds nobody but the player and cannot grow.

## Coupons

- An item in the inventory like any other, `coupon`. Nobody writes them down.
- **Small change of the bottom** (Stan, 2027-01-01). The eye is the money of this city (`docs/core_loop.md` §4); coupons belong to those the city does not count. Above
  `STRATUM_DOGGERLAND_TOP` nobody takes them and nobody has any on them (`NPCBase.empty_pocket()`). To spend them up there one feeds an `ExchangeMachine`, and it reads the eye.
- **They come out of pockets.** `SearchComponent`: hold F beside somebody who is down. They get
  up again after some three seconds unless they are dead. How much there is depends on who it is
  (`NPCArchetypeData.pocket`), a pocket is emptied once, and it goes with the person, not with
  the body lent to them. Taking something is `Incident.Kind.THEFT`: nobody hears it, but whoever
  sees it has seen it.
- An `ExchangeMachine` stands before the gates of M1 and M2 and makes 3 credit of each.

## One chooses by where one goes, not in a menu

| | By eye | With a coupon | Without either |
|---|---|---|---|
| Metro M1, M2 | 4, the glass lanes | 1, the barred lane | Leap over the glass: it has seen who that was, 20 owed. Slip in behind somebody at the bars: nobody knows |
| M3 | 8 | no | Leap |
| Bus | 2, the front door | 1, the box at the rear door | The rear door, nobody looks |
| Tube, lift between the strata: up. Down is for nothing | 6, 12 | no | no |
| Car | 4, then 1 for every 500 m | no | no |
| A bowl at a stall | 3, in the Manifold 6, in the Glare 12 | 1, in Doggerland | With the cook on the floor one helps oneself: a theft, if anybody sees it |
| A bed | 10 | no | One sleeps and owes it |
| Out of a wall in the Manifold | tea 2, heat 2, an hour in a bed 3, a bath 4, a bowl 6 | no | no |
| Skin and bones, clothes cleaned by light | 9, 3, in the Glare both 14 | 10, behind the door with the eye | no |
| In a hall of the Glare | a cup 8, a quiet hour 12, dinner 18 | no | One is let up from the seat again |

While something is owed nothing that reads eyes lets one pass, until there is enough for the
debt and the price. Then it takes both.

**Nobody pays him.** He is not in the city legally and has no work in it. What he can do is hurt people
(`docs/core_loop.md` §1), and money comes to him out of somebody's pocket. No wages, no shifts, no fares for whoever drives.

**Others are paid, on the eye** (`ShiftCrowd`). Under the green signs of the Manifold people work. At 6, 14 and 22 o'clock the shift ends: they come out of the
doors, stand in line at a pay box, it reads the eye, says `+24` (`Fares.shift_pay`), and they walk home. Nothing of it is in a pocket.

**So Syd earns below.** Whoever has coupons is in Doggerland, and at a stall at night one sees who: they have just paid there. He is not the only one who looks.
Between 19 and 5 o'clock a thug may lean among those who eat and go after somebody who walks off alone (`StallCrowd`, `NPC_REACTIONS.md` §4b). What he took is on him.

## The eye is refused

People remember a face, and that is on the air. Machines know a name and say nothing (`EyeLog`, `core/world/eye_log/`).

- **Whatever reads an eye writes down where and when**, paid or not. When a witness has told of a deed (`OnAir.told`), the city looks whose eye was read within 120 m and three minutes after it.
  Once is chance, **twice at two deeds is a name** (Stan, 2027-01-01: two, for now). It takes an hour of the city in the Manifold, seconds in the Glare; what is told of in Doggerland nobody looks into.
  A coupon, a walk or a far door leaves nothing. A machine of the BRPD within 3 m of him while he does it knows at once, anywhere.
- **Then that eye is shut** (`IrisRecords.shut()`), and nobody tells him. The first door says `EYE SHUT`, and his card says it from then on. Lifts, tubes, M3, halls, counters, cabs and the
  `ExchangeMachine` are closed and what is on the eye is frozen. The bed is not: there one saves.
- **M1, M2 and the bus let him pass for nothing and tell** (`IrisAccess.tells`, `IrisRecords.tip_off()`). Where he gets off the pair of the BRPD stands and looks at the platform (`Inspection`), and once he is through
  the gates the place is reported (`Incident.Kind.SIGHTING`). The robot has to read his eye, from in front and within 3 m. With a coupon nobody knows he is there.
- It does not wear off. Being brought in settles the face and not the name.

## Another pair of eyes

Forbidden everywhere. Only in Doggerland there are some, half engineer and half surgeon, who do it (Stan, 2027-01-01): behind the side door of a hover repair dock, where a small eye glows and nothing is
written (`NewEyes`). 25 coupons, six hours, and he has another name and nothing on it. The old eye stays shut in the book. A face that is on the air stays there.
The names one may get (`Fares.other_holders`) were made up by an agent.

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

What there is to take from somebody above Doggerland: their money is on the eye, and that stays where it is, unless the lenders read it through his (`tips.md`, an agent's).
The quick money that is paid for in dependence: pledges, loans and tips are as far as it goes. Whose eyes they are that one buys.

# Living city — transit one can ride, and a city that uses it

Stan, 2026-12-25: Blackrock has to be a living, playable city. Buses, cars and the metro
are to be entered, sat in and driven "as in life". Systems, not single fixes; proven open
solutions before own ones. Work goes on without waiting for confirmation, every stage is
merged once CI is green.

## The idea

**One room for everything that moves.** A metro car, a bus and a lift are the same thing:
floor, walls, doors, seats. People walk in and out of it, stand, sit, look out of the window
and drive it, while it moves. How that works: `docs/architecture/transit.md`.

**As in life, and no key where life has none.** One walks in. The lift comes when somebody
stands at its door. Doors wait for whoever stands in them. Trains keep a timetable whether
anybody looks or not, and the board on the platform says when the next one comes.

**What one drives is what others ride.** There is one train and one bus, with or without
the player in the front seat.

## How the city moves (2026-12-25)

Stan stopped the streets: Blackrock is a world of hovers, and above the ice there are ways and
platforms between the towers, not a road on it. Then the second half of it: Doggerland is only the
bottom. The Manifold and the Glare lie at other heights and have to have a life of their own,
hovers need arteries, a metro that flies needs no track but supports at intervals, traffic goes
**through** the towers, and one has to see it stream, with a purpose. The rule about wheels
stands in `CLAUDE.md`, Hard constraints. The picture:

- **Three strata, one logic.** Each has a level where people walk, with decks, doors and docks:
  Doggerland at the feet of the towers (`Y 82.5`), the Manifold where the bridges of the shafts and M3
  are (`Y ~1550`), the Glare at the heads of the shafts (`Y ~2700`, over the second clouds).
- **Arteries** for hovers: a ring and the fingers in every stratum, and straight ones across the
  city that go through the towers in their way, by portals cut into them.
- **Between the strata** the stream winds up and down round Maruyama, through the clouds.
- **Everybody comes from somewhere and goes somewhere**: out of a bay in one tower, along the
  arteries, into a bay in another.

The order of work:

1. [x] **Decks over the ice**, 37 m up: a promenade along the metro ring, ways out along the
   fingers, bridges to 166 towers and round them. The lifts of the metro and the stops of the tubes
   stand on them. Nothing is left on the ice but piles.
2. [x] **Traffic in the air**, buses come down to docks, cars stand on landing pads and have
   engines. The caldera has no street: people walk the ground between the towers.
3. [x] **The metro flies**: hoops at intervals, no beam between them.
4. [x] **Portals and arteries**: streams across all three strata, through 79 towers and round
   Maruyama, every hover from one bay to another.
5. [x] **The Manifold and the Glare**: decks, bridges, doors, docks and people up there.
6. [ ] What the strata do to each other: who may go up, what is read at the shafts, what falls
   down. Stan's call.

## Stages

- [x] **1. Metro** (2026-12-25). M1 round the island with six stops and lifts to the ice, M2 from
  the Caldera, 100 m from the spawn, through the rim and out to the skyline on the sea. Seats,
  a cab one can drive from. M3 above the clouds, a lift away from the bridges of the shafts.
- [x] **2. Buses** (2026-12-25). B1 through the caldera, B2 round the ring over the ice, a seat at the
  controls. **3. Cars** that keep their distance (IDM, the Intelligent Driver Model that SUMO uses),
  and some to get into. Both were built on streets first and have been in the air since the evening.
- [x] **4. Life** (2026-12-25, contracts in `docs/architecture/crowd.md`). People walk the paths and
  decks, come out of the towers and go into them, wait at docks and on platforms, get in, sit, get
  off, take the stairs and the lift. Hit one and it is an ordinary witness and victim. Drive the
  bus and they are your passengers. Crowd and traffic follow the clock. All of it together with
  Jolt costs less than the 36 people of the lane did before.
- [x] **5. What a ride costs** (2026-12-25, `docs/architecture/money.md`). Credit on the eye and
  coupons out of pockets. Gates in the metro, an eye at the front door of a bus and a box at the
  rear one, a meter in the car. Drivers got wages until 2027-01-01: nobody pays Syd (`core_loop.md` §1).
- [x] **5a. Who gets thrown off** (2026-12-25). A pair of BRPD goes through the metro from car to
  car and reads eyes. Not on buses yet.
- [x] **5b. What it is all for** (2026-12-25, `docs/architecture/needs.md`). Hunger and sleep that
  speak up at a threshold, 143 stalls with a cook and people who eat, a bed that costs and heals. The
  first need comes after five minutes: `core_loop.md` §11.
- [ ] **6. Sound.** Stan's call, see `NOW.md`.

## How it is checked

A bot plays it with real input: walk to the stop, wait, walk in, sit, ride, get off. Numbers:
nobody leaves a cabin through a wall, nobody sinks or drifts more than 5 cm a second while
standing still at full speed, every stop can be left on foot. Then frames of the same ride.

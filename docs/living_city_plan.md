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

## Rebuilding it without wheels (2026-12-25)

Stan stopped the streets: Blackrock is a world of hovers, and above the ice there are ways and
platforms between the towers, not a road on it. What had been built was a present-day city. The
rule stands in `CLAUDE.md`, Hard constraints. The order of work:

1. [ ] **Decks over the ice**, 34 m up at the feet of the towers: a promenade along the metro
   ring, ways out along the fingers, bridges from them to the towers and from tower to tower.
   The lifts of the metro and the stops of the tube stand on them. The road on the ice goes.
2. [ ] **Traffic in the air**: lanes between the towers above and below the decks, nobody on the
   ground. Buses come down to docks. Cars stand on landing pads. Hovers look like hovers.
3. [ ] **The caldera without a street**: no carriageway, the ground as it is, people in the gaps
   between the towers, line B1 in the air with docks.
4. [ ] The crowd, money and the checks on all of that.

What stays: the metro, its lifts and cars, `Carriage`, seats, the crowd, money.

## Stages

- [x] **1. Metro** (2026-12-25). M1 round the island with six stops and lifts to the ice, M2 from
  the Caldera, 100 m from the spawn, through the rim and out to the skyline on the sea. Seats,
  a cab one can drive from. M3 above the clouds, a lift away from the bridges of the tube.
- [x] **2. A street and a bus** (2026-12-25, being rebuilt, see above). A ring street round Maruyama between the towers, 2.3 km,
  with a walk down to it from the feeder lane past the metro. Line B1: seven stops, a bus every
  two and a half minutes each way, a driver's seat.
- [x] **3. Cars** (2026-12-25). Thirty in traffic that keeps its distance (IDM, the Intelligent Driver
  Model that SUMO uses) and brakes for people. Fourteen parked ones and the taxi to get into: on
  the road a car, in the air a hover.
- [x] **3a. A boulevard on the ice** (2026-12-25, wrong and being taken away, see above), 10.3 km under M1 with bus B2, a stop at each of
  the six lifts. The avenues along the fingers would be six more `StreetLine`s.
- [x] **4. Life** (2026-12-25, contracts in `docs/architecture/crowd.md`). People walk the pavements,
  cross at the zebras, wait at stops and on platforms, get in, sit, get off, take the stairs and
  the lift. Hit one and it is an ordinary witness and victim, in a car at 140 km/h too. Drive the
  bus and they are your passengers. Crowd and traffic follow the clock. All of it together with
  Jolt costs less than the 36 people of the lane did before.
- [x] **5. What a ride costs** (2026-12-25, `docs/architecture/money.md`). Credit on the eye and
  tokens out of pockets. Gates in the metro, an eye at the front door of a bus and a box at the
  rear one, a meter in the car. Drivers get wages.
- [x] **5a. Who gets thrown off** (2026-12-25). A pair of BRPD goes through the metro from car to
  car and reads eyes. Not on buses yet.
- [ ] **6. Sound.** Stan's call, see `NOW.md`.

## How it is checked

A bot plays it with real input: walk to the stop, wait, walk in, sit, ride, get off. Numbers:
nobody leaves a cabin through a wall, nobody sinks or drifts more than 5 cm a second while
standing still at full speed, every stop can be left on foot. Then frames of the same ride.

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

## Stages

- [x] **1. Metro** (2026-12-25). M1 round the island with six stops and lifts to the ice, M2 from
  the Caldera, 100 m from the spawn, through the rim and out to the skyline on the sea. Seats,
  a cab one can drive from. M3 above the clouds runs, but there is no way up to it on foot yet.
- [x] **2. A street and a bus** (2026-12-25). A ring street round Maruyama between the towers, 2.3 km,
  with a walk down to it from the feeder lane past the metro. Line B1: seven stops, a bus every
  two and a half minutes each way, a driver's seat.
- [x] **3. Cars** (2026-12-25). Thirty in traffic that keeps its distance (IDM, the Intelligent Driver
  Model that SUMO uses) and brakes for people. Fourteen parked ones and the taxi to get into: on
  the road a car, in the air a hover.
- [ ] **3a. Streets on the ice.** The boulevard under M1 and the avenues, with lines and traffic of
  their own. The system takes any `StreetLine`.
- [ ] **4. Life.** People wait at stops, board, sit and get off; crowd and traffic follow the clock
  (`city_lights_curve` has the rhythm already). Parked vehicles enter the navmesh. 36 people
  cost 7.5 ms of the 10 ms of a tick on the build machine: more of them needs cheaper ones first.

## How it is checked

A bot plays it with real input: walk to the stop, wait, walk in, sit, ride, get off. Numbers:
nobody leaves a cabin through a wall, nobody sinks or drifts more than 5 cm a second while
standing still at full speed, every stop can be left on foot. Then frames of the same ride.

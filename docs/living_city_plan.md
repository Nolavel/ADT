# Living city — transit one can ride, and a city that uses it

Stan, 2026-12-25: Blackrock has to be a living, playable city. Buses, cars and the metro
are to be entered, sat in and driven "as in life". Systems, not single fixes; proven open
solutions before own ones. Work goes on without waiting for confirmation, every stage is
merged once CI is green.

What was there: one car whose driver turns invisible, and trains and buses that are scenery.

## One carriage for everything that moves

`Carriage` (`core/transport/carriage.gd`) is a cabin people walk about in while it moves:
floor, walls, sliding doors, seats. A metro car, a bus and a lift are three settings of it.

- **Its body is a StaticBody3D moved every physics tick**, and it carries whoever is inside
  by its own displacement before they take their step. Godot's moving platforms are off for
  passengers: at 60 m/s a platform is one metre further every tick, and a body that learns of
  it a tick later stands in the rear wall.
- **The camera is carried the same way**, in the interpolated transform of the carriage.
  A camera that eases after its target would trail five metres behind.
- **Walking in is boarding**, walking out is leaving; no key. `interact` (F) sits down on
  the seat one stands at and gets up again. Doors open only at a stop.
- **A seated body** has the pose of `SitPose` (a SkeletonModifier3D, there is no sitting
  animation in the project) and stays visible.
- **The driver's seat** hands the vehicle over: AI off, the player's input on, back again
  when they get up.

## Stages

1. **Metro.** Carriages on the three lines, platforms with lifts down to the ground at the
   stops of M1 and M2, dwell with open doors, a cab one can drive from.
2. **Bus.** The same cabin on `HoverBus`, stops at street level with a shelter, a line in the
   Caldera from the feeder street to the M2 terminal, driver's seat.
3. **Cars.** Parked cars of several makes, driver visible at the wheel, traffic that keeps its
   distance (IDM, the Intelligent Driver Model used by SUMO) and can be taken over.
4. **Life.** People wait at stops, board, sit and get off; crowd and traffic follow the clock
   (`city_lights_curve` has the rhythm already). Parked vehicles enter the navmesh.

## How it is checked

A bot plays it with real input: walk to the stop, wait, walk in, sit, ride, get off. Numbers:
nobody leaves a cabin through a wall, nobody sinks or drifts more than 5 cm a second while
standing still at full speed, every stop can be left on foot. Then frames of the same ride.

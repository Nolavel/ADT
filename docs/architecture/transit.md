# Riding, sitting, driving

What carries people, how they sit in it and drive it: the metro, the streets, the bus, cars.
The plan and what comes next: `docs/living_city_plan.md`. Tubes: `player_and_camera.md`,
Transport.

## A room that moves: `Carriage` (`core/transport/carriage.gd`)

A metro car, a lift and a bus are a `StaticBody3D` with walls, a floor and a `room`
(an `AABB` from the middle of the floor, -Z ahead).

- **Whoever moves it calls `move_to()` once every physics tick**, at
  `process_physics_priority = Carriage.BEFORE_PASSENGERS`, also while it stands still.
  Everyone inside is moved by where they stand in it, in the same tick, before their own
  `move_and_slide()`. `place_at()` is for putting it somewhere without a journey.
- **Walking in is boarding.** Nothing has to be pressed or told. A body takes part by
  being in the group `Carriage.PASSENGERS`: the player and `NPCBase` are.
- **`is_open`** says that people can get in and out. While it is false a passenger's
  `collision_mask` is `WALL` alone. The terrain is a surface that a train in a tunnel goes
  through, and the server knows other people only where they were a tick ago, which at
  40 m/s is two thirds of a metre off. So a carriage is on the `WALL` layer, floor included.
- **The camera**: `camera_follow.gd` carries the state of the active component with
  `carry()` / `get_turn()` and draws it with `to_drawn()`, because the renderer shows the
  carriage between its last two ticks. Anything else that is placed every frame over
  something moving reads `get_global_transform_interpolated()`, like `HoldPrompt`.

Measured on the live world: at 46 m/s the player standing still strays 0.3 mm in the car, the
camera 2 mm against the walls at any frame rate.

## Sitting: `Seats`, `Sitting`, `SitPose`

- `Seats` is one node with all places of a room: transforms with -Z along the look, who
  sits where, `has_controls` for a driver's seat. `taken` and `left` tell whoever cares.
- `Sitting.of(body).sit(seats, place)` / `.stand()` is the only way onto a seat and off
  it, for the player and for people. It keeps the body on the seat every tick. The body
  implements `set_seated(bool)` and keeps still.
- `SitPose` bends the skeleton; there is no sitting clip in the project. It lives on
  `OriginalSkeleton`, see `player_and_camera.md`.
- `SeatComponent` gives the player the interact key at a seat. `SeatedCameraComponent` is
  the view: from the eyes, or (V) from across with the window behind the player, or from
  outside for whoever has the controls.
- Somebody of the crowd without a body holds a seat too (`Seats.hold`), and a lift counts
  them (`Lift.guests`). Who rides: `crowd.md`.
- `is_locked` keeps the sitter down: too fast, or in the air. `leans` tilts the body with the
  seat. `other_side` is where one gets out when a wall stands at the door.

## Steps: `StepClimber` (`core/characters/step_climber.gd`)

The player and people move with `StepClimber.move_and_slide()`: blocked by something up
to `MAX_STEP` they go up it. `MAX_STEP` equals the navmesh's `AGENT_MAX_CLIMB`. **What
must not be walked upon is solid higher than that** (`MetroStation.BENCH_SOLID`). A slope
that ends in an edge needs it too: with the player's 3 cm margin an edge above a 24 degree
ramp counts as a wall.

## The metro (`world/transit/hover_metro_system.gd`, `world/transit/metro/`)

| Class | Is |
|---|---|
| `MetroAxis` | The middle line, exact straights and arcs at one height. Everything is placed by metres along it and aside of it |
| `MetroRun` | The way trains take along an axis: right-hand side, stops, speed profile. A ring has two that never meet, a line with ends two that lead into each other |
| `MetroTrain` | Where a train is, its doors, who drives. No nodes: all of them run all the time, 16 us a tick each |
| `MetroCar` | A `Carriage` with doors, benches, a cab at the ends. Lent to trains within 380 m of the player |
| `MetroStation` | A platform on the axis, its glass doors open with those of the train |
| `Lift` | A `Carriage` in a shaft. Comes to whoever stands at its door, goes when they are in |

- Trains keep `HEADWAY` and a terminal takes one at a time (`_get_room_ahead()`), whoever
  drives. A driver can overrun a stop, not a train, a bend or the end of the track.
- Doors wait for somebody in the doorway, `PATIENCE` seconds at most.
- **M2 goes through the caldera rim in a tunnel.** `HoverMetroSystem` finds where the
  ground rises over the rails, builds the bores and tells `aogashima_terrain.gdshader`
  what not to draw. The heightmap still collides there: on foot the portal is shut.
- Everything built in code out of plain masses goes through `MassBuilder`: one painted
  surface (`painted_mass.gdshader`), glass, and shapes shared between the copies.

**M3 runs over M1**, at y 1578, because the ring boulevard is the only circle no tower stands
on. The lift of each of its three stations comes down to the transfer bridge of the tube
(`TubeNetworkSystem`, `METRO_GAP` in its rail). So the way up is: tube from the ice, F for the
middle stop, across the bridge, lift.

**Every platform one enters from outside has a line of gates** (`FareGates`, `docs/architecture/money.md`)
between its trains and its lift or stairs.

## Streets (`core/world/street/`, `world/street/`, `data/streets/`)

- **`StreetLine`** is a street as data: points, widths, stops, and how much drives there. Bus,
  traffic, lamps and people come with it, whatever street it is. `StreetPlanner` finds the ring
  round Maruyama its way between the towers and lays the boulevard on the ice, ten kilometres
  beside the columns of M1, where the lifts of its stations come down. **Run it again after the
  city has been generated anew**:
  `godot --headless --script res://tools/street_planner/plan_streets_cli.gd`.
- **`StreetMap`** says where the streets are. Whoever puts a pylon, a pier or a building
  somewhere asks `get_room()` or `keep_off()`. A stop of the tube beside a street faces it.
- **Nothing stands in a street**: `tools/street_planner/check_streets_cli.gd` looks at every
  triangle drawn over the roads and walkways and at everything solid there. CI runs it. Asking
  the physics alone is not enough: an arch may be a mesh people walk through.
- **`GroundGrading`** cuts the terrain to the streets and shows the collider's own grid. It
  runs in `StreetSystem._ready()`, so that system stands before everyone who asks
  `GroundHeight` for anything. Until 2026-12-25 the picture was a second, 8-bit map: 0.7 m
  below the collider on average, up to 4 m off, and without normals.
- `StreetSystem` lays the street, puts up lamps (they burn with
  `EnvironmentLightingSystem.city_lights`), walls against the hill, railings, shelters.

## Traffic (`world/street/street_traffic.gd`)

- A vehicle is a `RoadUser` on a `TrafficLane`: metres along it and a speed, following the
  Intelligent Driver Model. Nobody overtakes. Farther than 700 m along the street from the
  player a vehicle takes one long step for eight short ones: 174 of them cost 0.16 to 0.25 ms a
  tick.
- `BusUser` serves the stops of its street, `StreetBus` is the `Carriage` lent to it near the
  player. Cars are one MultiMesh a kind (`CarShapes`) and get a solid box near the player.
- **Whoever stands in the road is a standing vehicle to them**: people from the group
  `Carriage.PASSENGERS`, anything else from `StreetTraffic.ROAD_OBSTACLES`.

## Driving

- **`RoadDrive`** drives a `CharacterBody3D` along the ground like a car: the nose turns, the
  body follows the ground under its four corners. The bus and `HoverCar` both use it.
- **`HoverCar`** is the car one gets into: the taxi at the spawn, those parked along the
  streets (`StreetLine.parked`). On the road it is a car, Space takes it into the air. While the player drives,
  `PlayerState.mode` is `HOVER` and `current_hover` is the car: streaming, navigation, light
  and the world's edge follow it.
- **A bus one drives has passengers.** Stand at a stop, open the doors, and people get off
  and in (`StreetTraffic.get_bus_at`). Its body does not feel people, they walk in and out
  of it; `RoadDrive.has_people_inside` looks for them before the bumper.
- **How many cars drive goes by the hour** (`CityRhythm.traffic`); the rest stand in a garage.
- **A bus one sits down in front of leaves its lane** (`_driven`). Left near a lane it goes on
  by itself, left anywhere else it stands there until nobody sees how it gets back.
- Running somebody over is `take_hit()` for them and `Player.run_over` for the record.

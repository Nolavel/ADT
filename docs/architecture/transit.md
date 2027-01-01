# Riding, sitting, driving

What carries people, how they sit in it and fly it: the metro, the lifts, the tubes, the decks and
docks, the bus, cars. There are no wheels in this world and no roads (`CLAUDE.md`, Hard constraints).
The plan and what comes next: `docs/living_city_plan.md`.

## A room that moves: `Carriage` (`core/transport/carriage.gd`)

A metro car, a lift and a bus are a `StaticBody3D` with walls, a floor and a
`room` (an `AABB` from the middle of the floor, -Z ahead).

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
  something moving reads `get_global_transform_interpolated()`, like `HoldPrompt`. A room smaller
  than its arm keeps the camera in, the door open or not (`keeps_camera`).

Measured on the live world: at 46 m/s the player standing still strays 0.3 mm in the car, the
camera 2 mm against the walls at any frame rate.

## Sitting: `Seats`, `Sitting`, `SitPose`

- `Seats` is one node with all places of a room: transforms with -Z along the look, who
  sits where, `has_controls` for a driver's seat. `taken` and `left` tell whoever cares.
- `Sitting.of(body).sit(seats, place)` / `.stand()` is the only way onto a seat and off
  it, for the player and for people. It keeps the body on the seat every tick. The body
  implements `set_seated(bool)` and keeps still. Once unlocked, `Seats.prepare_to_leave()`
  accepts a stand request immediately by default. The coupe raises the door and levels
  the step first, then calls `stand()` again if the path is still clear.
- The movements (sitting down, sitting, driving, getting up) are clips; `SitPose` fits them to
  the seat there is: hips to its height, feet to the floor, hands to `Seats.hands`. A wheel or a yoke
  gives them by `Seats.hold_wheel()` and takes the hands round with it.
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
| `MetroCar` | A `Carriage` with doors, benches, a cab at the ends. Lent to trains within 380 m of the player. Like the bus: numbers here, the model from Blender follows them (`tools/coachwork/metro.py`) |
| `MetroStation` | A platform on the axis, its glass doors open with those of the train |
| `Lift` | A `Carriage` in a shaft. Comes to whoever stands at its door, goes when they are in |

- Trains keep `HEADWAY` and a terminal takes one at a time (`_get_room_ahead()`), whoever
  drives. A driver can overrun a stop, not a train, a bend or the end of the track.
- Doors wait for somebody in the doorway, `PATIENCE` seconds at most.
- **A train looks the same however far off it is.** A `MetroCar` shows its lines up to 110 m
  (`DETAIL_RANGE`) and its outline beyond, a train nobody is near is that same outline in two
  MultiMeshes for all lines (`_build_shells()`). The band, the doors and the line of light have the
  colour of the line, and that light is never narrower than a pixel. White ahead, red behind.
- In the cab the right lever is the power and the brake, the left one the doors; both go where the
  train says (`set_levers()`) and the hands of the driver with them.
- What throws the shadow of a car is a shell of 200 triangles inside its walls, open where the
  windows are, so the sun still comes in.
- The lamps of a cabin, here and in the bus, reach nobody farther off than 40 m. From there on its
  room shines by itself (`room` in `coachwork.gdshader`, `HoverFleet.dress()`), or trains would go
  dark on their way in.
- **M2 goes through the caldera rim in a tunnel.** `HoverMetroSystem` finds where the
  ground rises over the rails, builds the bores and tells `aogashima_terrain.gdshader`
  what not to draw. The heightmap still collides there: on foot the portal is shut.
- Everything built in code out of plain masses goes through `MassBuilder`: one painted
  surface (`painted_mass.gdshader`), glass, and shapes shared between the copies.

- **Trains fly.** What keeps them in their track stands at intervals (`_build_supports()`): a
  hoop round either track on one column, every 115 m, nothing between two of them. Above the
  clouds the hoops of M3 fly themselves, and its platforms hang on engines.

**M3 runs over M1**, at y 1578, because the ring of radius 1650 is the only circle no tower stands
on. The lift of each of its three stations comes down to the transfer bridge of a shaft
(`ShaftSystem`, `METRO_GAP` in its rail). So the way up is: the shaft from the deck, F for the
Manifold, across the bridge, lift.

**Every platform one enters from outside has a line of gates** (`FareGates`, `docs/architecture/money.md`)
between its trains and its lift or stairs.

## The lifts between the strata (`world/transit/shafts/`)

| Class | Is |
|---|---|
| `ShaftSystem` | Four shafts, at Maruyama and beside three fingers, with a gate in every stratum, and what is built of them. Whoever looks for a way up asks it |
| `HubDeck` | The deck at the foot of Maruyama where the tube ends and the lift begins |
| `ShaftGate` | A platform with a gate on it, a drum of glass with doors |
| `ShaftCabin` | A `Carriage`, round, all of glass |
| `ShaftService` | Sends the player a cabin, and the second one while the first is on its way off |
| `ShaftTraffic` | The cabins other people ride in, sixteen |

- **A cabin comes to whoever walks up to a gate.** One walks in and holds F at the desk: the eye is
  read, the doors shut, it goes to the end of the shaft, with Shift down. F on the way: out at the
  next stratum. The player stays in `ON_FOOT` and may walk about in it.
- It speeds up and brakes the harder the faster it is (`PULL`, `GROWS`): 11 s to the Manifold, 17 s
  to the Glare.
- **The others go in a row** one way along a shaft, each keeps its distance to the next, and the
  player's cabin is one of them. At the end they begin again, never within 250 m of the player.
- **Where a shaft goes on below a gate there is a well** through the platform, with four slides that
  close it round a cabin while the doors are open.
- The lamp that hangs over the player does not light the render layer `ShaftCabin.OWN_LAMPS`: under
  a ceiling of two metres it burned a hole into it and stood in every pane. The glass of the tubes
  is on it too. Nor does it light the houses and the ground of a street (`StreetView`): their light is baked.
- The model from Blender follows the numbers here (`tools/coachwork/shaft.py`).

## The tubes (`world/transit/tubes/`)

They carry the person and no cabin, head first through glass, as in
[Futurama](https://www.theinfosphere.org/TTS): **along a stratum, hardly up or down** (Stan,
2026-12-26). Up and down is what lifts are for.

**One network in every stratum**: 8 lines, 26 stops, 20 km of way. Within one every stop is a
flight from every other, but for SOUTH, which has the ring and its finger to itself.

| Stratum | Lines |
|---|---|
| Doggerland | AXIS: Maruyama, CALDERA, Axis Gate, Tange. EAST and NORTH leave it on the ice: East Ice, East End; North Shore, North-West, North-West End. SOUTH: South-East, Walled City, South-West, Salt Row, Low Water, South End |
| Manifold | SKY: Sky Axis Gate, North Rows, Maruyama East, South Rows, Sky South-West. ROWS leaves it: East Rows, Sky East Ice |
| Glare | CROWN: Axis Head, Crown, South-West Head. EAST HEAD leaves it over the clouds |

| Class | Is |
|---|---|
| `TubePlan` | Where those of a stratum go, as data (`data/ways/tubes*.tres`): pieces of one way each, which ones go on where, the stops, the lines. `TubeSystem.plan` is all of them in one |
| `TubeWay` | A piece for whoever flies through it: every metre, what is up there, how fast one is and when |
| `TubeTrip` | The quickest way from one stop to another: which pieces, and when |
| `TubeSystem` | The pieces, their names, what forks where, the trips from every stop |
| `TubeBuilder` | The glass, rings, masts, arms, engines, bells, boards at the forks |
| `TubeMap` | The drawing beside every bell: the lines, the stops, the lifts, where one is |
| `TubeFlight` | The player in it: a `Carriage` for one, without walls. `TubeSigns` is what it says in the air before them |
| `TubeFliers` | Everybody else in there |
| `TubeCrowd` (`world/crowd/`) | The people at a stop: who waits, who lands and walks off |

- **To stand still under a bell is to get in**: the eye is read, the air takes one. No key. Before a
  fork one leans with A or D, whoever does not goes straight on (`next[0]`), F is out at the next
  stop, V looks at it from outside. The way out throws one onto the deck at 11 m/s: whoever jumps in
  the last 0.75 s or in the air lands running, whoever does not tumbles and is on their feet again
  after two seconds.
- **Everybody goes by one table** (`TubeWay.speeds`, `times`): a bend may press with 4 g, the air
  pushes, the brakes hold, and where pieces meet all are equally fast (`TubePlan.paces`, worked out
  by the planner). So where somebody is follows from the clock and the way they take.
- **Nobody ever runs into anybody.** Whoever wants to get in is given a way and a time at which they
  come to the beginning of no piece within 1.4 s of anybody else (`TubeFliers._find_gap`), however
  the lines flow together. Next to the player they make room. Only the network of the player's
  stratum has people in it; on their way up it is filled as if all had been flying for minutes.
- Within 120 m of the player nobody appears at a stop out of thin air: there somebody of the crowd
  steps under the bell, and whoever flies out lands on their feet and walks to the nearest way.
  Where none is within 60 m they come out of the towers and go into them, or along
  `TubePlan.homes`. The board over a bell names the four stops that are nearest by the clock.
- **The two tubes of a line wind round each other**, half a turn at every stop: beside it the lower
  one sends a branch down to the way out and the upper one takes in what comes from the way in, so no
  branch crosses another. Where a line leaves another one four branches lead from either way of the
  one to either way of the other.
- **A stop is a line in `TubeLines`** (`tools/way_planner/tube_lines.gd`): a name and about where.
  `DeckPlanner` puts a pier there (`DeckPlates.tubes`, 15 x 12 m), beside a way or the walk round a
  tower, turned to where the tube comes from. The four stops of the first line stand on decks there
  were before and are placed by hand (`TubePlanner`).
- **`TubePlanner` finds the way through the finished world**: the line from cell to cell round the
  towers, swinging from side to side where there are none, then wide sweeps, then for every branch the
  best of thousands. What it keeps clear of it asks the world, `WayChecker` and the arteries. **Run it
  again after the city, a deck or a stop has moved**, the decks first when a stop is new:

      godot --headless --script res://tools/way_planner/plan_ways_cli.gd -- decks
      godot --headless --script res://tools/way_planner/plan_tubes_cli.gd

  and then `check_ways_cli.gd`, which holds the inside of the glass empty.
- Under the rim they have a flat bore of their own over the two of the metro
  (`HoverMetroSystem.get_tubes_bore()`).
- **What holds them**: over the ice masts, over the clouds an engine every 60 m, or an arm from a
  wall that is near. All of it comes from Blender (`tools/coachwork/tube.py`), the glass does not: a
  thread makes it while the other systems are built, one mesh for every 340 m of the map.
- Within 0.8 km one sees rings and hoops, from farther away the glass alone. 35 to 90 draw calls and
  up to 100k triangles wherever one stands, 0.1 ms of script a frame, 0.3 s when the game starts.

## What the police fly (`world/transit/brpd_cruiser.gd`, `city_traffic_and_patrol_system.gd`)

- Thirteen `BrpdCruiser`s on rounds of their own, two over Doggerland, five in the Manifold, six in
  the Glare. The system sends the nearest of a stratum to an incident by `AirRoutes`, an
  `AIHoverController` flies it there, holds it 25 s and flies it back.
- **On a round** the red and blue lamps burn low and the searchlight strays ahead. **On a call** they
  flash, the searchlight finds the place and stays on it, and all of them light what is below, by
  night in colour. A cruiser stops up to 18 m aside, so the light is aimed, not hung straight down.
  What one sees of it in the air is a `SearchlightBeam` (`vfx/searchlight_beam/`), as on the drones.
- It lights the PLACE of the call and never follows anybody: BRPD knows where, not who
  (`docs/blackrock_authorities.md`).
- People see it from below. The letters are on its belly, red on its left and blue on its right under
  the engines as well as on the roof, and from afar the lamps never get smaller than two pixels.
- Its lights exist only on a call within 220 m of the camera, with shadows within 90 m, or they
  would flash in every room under a roof.

## Where people walk (`core/world/ways/`, `world/ways/`, `data/ways/`)

- **One level in every stratum** (`WorldSystems.DECK_LEVELS`), all built alike. Doggerland `Y 82.5`,
  at the feet of the towers that stand on the ice: the frozen sea itself is empty, the tubes wind
  over and under the decks, M1 runs 9.5 m above. The Manifold `Y 1547.5`, at the bridges of the
  shafts: a ring
  through the core, a square beside every station of M3, bus B3 from one to the other. The Glare
  `Y 2697.5`, clear of the second clouds: a horseshoe round Maruyama, a terrace at the head of every
  shaft, and no bus. Above the clouds engines carry the decks.
- **The forest** (`TowerGrowth`, `data/city/growth.tres`) says which towers go on over their old roof, how high and in what shape. `TowerShell` builds that
  (`GrowthShape`) into the one mesh and the one body of a tower; `CityLayout` and `gbx_size` know nothing of it, `beacon_offset` and the meta `grown` do.
  **Plan it last**, after decks, tubes and arteries: `godot --headless --script res://tools/way_planner/plan_growth_cli.gd` (half a minute). It keeps off
  everything they have laid, out of what a horseshoe embraces and off the head of Maruyama. The rounds of the BRPD are not in it: they
  keep farther out than 960 m in the Glare.
- **A horseshoe** (`Horseshoe`, `docs/glare_plan.md`) binds towers of the Glare that stand on an arc. There are five (`Horseshoe.SHOES`): the crown
  round Maruyama and four arcs. `DeckPlanner._add_horseshoe()` leads its way along their inner walls and leaves the widest gap open, there one flies in; round
  a bound tower the walk is 9 m wide. A deck of the Glare that is 16 m wide or more has a hull (`HullBuilder`): two keels with windows, a strip
  of glass between them, seats, a point beyond either end. **Another one is an entry in `SHOES`, a line
  in `WayMap.WAYS` and a stop in `TubeLines`; then plan decks, growth, the tubes of the Glare (`-- 2`) and growth again.** Each hangs at its own
  height: put a new one into `WorldSystems.HANGING_DECKS`, or nobody finds their way there. The navmesh is baked for one of these heights at a time. An entry with `is_ring` is
  closed. What stands on them is planned with the decks (`DeckPlanner._plan_dress()`) into `data/ways/horseshoes.tres` and put up by `HorseshoeBuilder`; `ShopCrowd`
  sends people to its halls and balconies.
- **Bound towers wear the dress of the Glare** (`world/city_lights/tower_shell.gd`): piers, terraces, small towers on the corners, steps and
  a mast over the old roof (`SHOES` says how high the walls go; whoever ended below the deck gets plain walls up to it, `TowerGrowth.Shape.BOUND`). It is part of the one mesh a tower has, and keeps off the mouths
  hovers come out of (`MOUTHS`: look at them again after the arteries have been planned anew).
- **How one gets up**: the shaft at Maruyama stops at all three, the shafts at the
  fingers come up beside M3 and at the terraces. Or by car.
- **`WayLine`** is a line people walk, as data. `Kind.PATH`: nothing is built, the ground is as it
  is (the ring through the caldera). `WALK`: slabs, and `GroundGrading` cuts the terrain to them
  (the way up from the caldera to the lodging and the metro). `DECK`: hangs between the towers
  (the promenade along M1, a way out along every finger).
- **`DeckPlates`** is everything else one walks on over the ice: squares under the stations,
  bridges, the walk round the foot of every tower, piers, landing pads. With it come the railings,
  piles, doors into the towers and the service lifts down to the ice.
- **`QuarterPlan`** is a piece of city on a slope of the island: `DeckPlates` of which each lies at
  a height of its own. A yard, a flight of steps (a tilted plate), a bridge, a roof one gets up to.
  With it come the houses, doors, counters, lifts, lamps, benches, and the places where somebody works
  or hangs about. `WayMap.get_floor()` says how high the floor is at a point.
- **Whoever needs floors takes them from there**, and nobody is told by hand: `GroundGrading` cuts
  the hill to them, the navmesh covers them, the crowd walks on them, `DoorsCrowd`, `StallCrowd` and
  `YardCrowd` find their doors, counters and yards, `AirTraffic` parks hovers on the pads.
- **`WayMap`** has all of it, before any system is there. Whoever puts a column somewhere asks
  `keep_off()`. **`WayMap.levels` and `WayMap.quarters` are static vars, not constants**: GDScript folds
  the properties of a constant resource while it compiles, before `DeckPlates` exists.
- **`WayPlanner` and `DeckPlanner` write it**, one `DeckPlanner` for each level. The net of bridges
  is a minimum spanning tree over the gaps between facing walls plus every shortcut under 40 m: 166
  of the 204 towers on the ice hang together, 60 of 84 in the Manifold, all five in the Glare. No
  bridge goes through the helix: its strands are turned so that north and south of Maruyama stay
  open (`ArteryPlanner.HELIX_AT`), and no ramp of an artery comes near a deck. **Run it again after the city has been generated anew or a station has moved**:
  `godot --headless --script res://tools/way_planner/plan_ways_cli.gd`.
- **`QuarterPlanner` writes a quarter from a table** (`lower_doggerland_table.gd`, `west_shore_table.gd`, `bimini_line_table.gd`): where floors lie
  and how high, which flights join them, where houses stand and which way they look. What follows from
  that it works out: a flight that ends in the air goes on down to the ground, a kit
  (`DoggerlandKits`) brings its door, roof, pad, counter and lift, a railing stands along every edge
  one could fall from and nowhere else. **After a change of the table or of a kit**:
  `plan_ways_cli.gd -- quarters`, a second, then `check_ways_cli.gd`.
- **Streets: a stretch of one is drawn once**, in Blender (`tools/street_kit/`), and everything else follows from the drawing.
  `StreetPiece` (`assets/streets/*.res`) holds its meshes and what is solid of it: floors, flights, walls, railings, and where
  somebody sells, sits, stands or comes out. A table names it (`QuarterPlanner.add_piece()`), and from then on it is a quarter like
  any other. Plates it draws itself are `dressed`: `QuarterBuilder` makes them solid and draws nothing. The planner says where a
  railing is missing in the drawing. **Never put a wall, a floor or a counter of a street anywhere else than into the drawing.**
- **Where a street stands in a slope the ground is open** (`QuarterPlan.openings`, `GroundOpenings`): a grid of 6.8 m cannot be cut to
  a lane two metres wide. The terrain loses whole corners there, and what of it lies beside the hole is put back as triangles, for
  the collider, the picture and the navmesh. `GroundHeight` still answers as if it were whole: under a street ask `WayMap.get_floor()`.
- **`IslandStreets` puts up what one sees of them** (`StreetView`), one draw call a group and level of detail. **Their light is baked**
  into the corners of the meshes, warm, cold and sky apart, and `street_kit.gdshader` mixes them by the hour. So they have render
  layers of their own (`StreetView.HOUSES`, `GROUND`), and `StreetLights` lends lights for whoever walks there: those on posts light
  the ground as well and throw the shadows of people, and of nothing else. The bake leaves the light of the posts out of the ground.
- **Where mirrors bring the sun** (`StreetPiece.is_sunny`, the garden of Darwin's Gate) the cold light of the bake is sun by day and
  floodlight by night, and so are the cones and the lights `StreetLights` lends there. It always falls the same way, so it can be baked.
- **A group whose name begins with `line_` is a line of light** and stays in sight for 9 km (`StreetView.LINE_RANGE`): from the sea one sees
  where the belt runs (`docs/island_belt_plan.md`). Its pieces are a quarter each (`BeltTable`), so nobody walks where the player is not. Every group of a street keeps
  what it mirrors in instance shader variables: 3630 of 8192 places (`global_shader_variables/buffer_size`, 16 to a place). A floor of kind `pad`
  in a piece is a place where a hover has landed. Levels of detail have no margins and one middle: with them whoever arrived by tube saw neither.
- **Wet stone knows what there is to mirror**: the drawing names every lit canopy, sign and shop (`Kit.shine`), and the shader works out
  where a ray from the ground meets the eight that count for most on its group. No screen effect and no reflection
  probes: the engine's took a fifth of the frame (measured on software Vulkan), and the target is an integrated card.
- **Their air** (`StreetAir`) is thick between the houses: near things clear, the next corner still there, the one after it gone.
  `EnvironmentLightingSystem` asks where the camera is. By night it grades the picture there with a table of its own (`street.cube`).
- **Nothing stands in the way**: `tools/way_planner/check_ways_cli.gd` fills every way, bridge,
  lane, way down to a dock, track of the metro and tube with boxes and looks at every triangle drawn
  there and at everything solid. It follows every flight on the arteries, and finds a deck nothing leads to and a railing across a
  passage. In a quarter one gets to every yard and every roof, and whoever is meant to stand somewhere
  has a floor there. CI runs it. Asking the physics alone is not enough: an arch may be a mesh people walk
  through. **Never with `--headless`**: the dummy driver forgets where the copies in a MultiMesh are, and the check
  passed over all of them until 2026-12-31. It stops with an error now.
- **The walls of the Manifold** (`NeonSigns`, `docs/manifold_plan.md`) are hung when the towers stand, from the seed of each tower: signs and
  boards in three MultiMeshes, their glow in a fourth, shop fronts and growth (`WallGrowth`) by cell. A colour is a trade (`NeonSigns.Trade`), the
  words are drawn by `tools/sign_kit/make_signs.py` in the same order. Boards near the player show their need (`NeedsComponent`) or the change
  of the shift. All of it is picture without a body, flat enough at eye level to walk along. Nothing hangs before a door or a mouth of the lanes.
- **`WaySystem`** builds it (`WayBuilder`, `DeckBuilder`, `QuarterBuilder`): a mesh and a shape for every 240 m, the
  railings as MultiMeshes that are drawn up close. By night the edges glow
  (`edge_light.gdshader`), and from afar that line is the city. `LampLights` lends 20 lights (`WaySystem.add_light()` for whoever else shines on a deck, in a colour of its own) to the
  nearest of 1860 lamps. Those of a quarter burn by day as well: the sun does not get there.
- `WaySystem` stands before everyone who asks `GroundHeight` for anything, because
  `GroundGrading` cuts the terrain in its `_ready()`, and `GroundPicture` shows that grid.

## What flies between the towers (`world/ways/air_traffic.gd`)

- **`Airway`** is a `WayLine` in the air, closed, with one lane or two, how many cars and buses,
  and the docks its buses come down to. `Dock` is the shelter there: over the ice with gates in
  the railing that open with the doors of the bus, in the caldera with a level floor of its own.
- **The two lines of the belt** (`air_belt.tres`, `air_belt_back.tres`, `docs/island_belt_plan.md`) stop at islands a street brings
  with it (`Airway.docks_on_street`), either on its own side of them. The way there leads over a bridge, not straight on from ahead
  (`Airway.dock_ways`, `Dock.way_in`), and their buses wear another body (`Airway.coach`, `HoverBus.MODELS`, `LIVERIES`). A bus one has flown goes back only to
  a lane of its own kind.
- A hover is a `Flyer` on an `AirLane`: metres along it and a speed, following the Intelligent
  Driver Model. Nobody overtakes; before a bend everybody slows (`get_limit()`) and leans into it.
  Farther than 700 m along the airway from the player it takes one long step for eight short ones:
  250 of them cost 0.2 ms a tick.
- **`BusFlyer`** serves the docks: over to the side, a glide down, doors, straight up again, back
  into the lane. `HoverBus` is the `Carriage` lent to it near the player: what one bumps into, sits
  on and holds is there in numbers, and the model from Blender follows them (`tools/coachwork/bus.py`).
  From 45 m on its glass closes (`coach_glass.gdshader`), until at 170 m it looks like the outline
  that takes over. Cars near the player get a solid box. **Nothing dark and round goes at the corner of a car**: four engines did, and
  everybody saw wheels.
- **What they look like** goes by how far off they are, here and on the arteries. The car, the van
  and the truck come from Blender (`tools/coachwork/README.md`). Near the player `HoverFleet` draws
  them as MultiMeshes, up to 75 m with their lines and then as outlines that throw the shadow of
  both. The car with a cabin is never drawn there; its pads shine under the other two, for from a
  deck one sees a lane from below. Farther off all are one mesh of 34 triangles
  (`HoverShapes.get_far_mesh()`). Every corner of it is in three places, on the car, the van and the
  truck, and the shader takes one of them (`hover_from_afar.gdshaderinc`). Nobody may change on the
  way in: kind, colour (`get_livery()`, pearl or black for whoever sets out in the Glare) and the
  size of a lamp are the same on both sides of the change.
- Somebody's car in a lane is a standing hover to them (`AirTraffic.AIR_OBSTACLES`).

## Arteries (`world/ways/artery_traffic.gd`, `data/ways/arteries.res`)

What streams through the city, in all three strata. `AirTraffic` is the local traffic round the
decks; this is everybody else, some five thousand hovers at the busiest hour.

- **Lines.** A ring and a way out over every finger in each stratum, at heights of their own. Six
  straight lines across the city below and three in the Manifold go **through the towers in their
  way**, Maruyama too. One pair winds up and down round Maruyama, from stratum to stratum. Four
  lanes to a line; ramps lead from one onto the other.
- **Flights.** Everybody comes out of a bay in one tower and goes into a bay in another
  (`ArteryNetwork`: where a flight is after every second). A flight leaves every 30 s for ever, and
  how many of them really fly goes by the hour. How fast one goes is up to the place on the lane,
  not to who goes there, so whoever follows keeps the distance; `ArteryPlanner` finds every flight a
  time to leave at which nobody else is where it joins a lane.
- **So nothing is simulated.** The clock says where everybody is: to the shader
  (`artery_flight.gdshaderinc`), which draws the city's stream in one call and the light behind them
  in a second one, and to `ArteryTraffic.get_place()` for those within 170 m of the player. They
  get their proper shapes, are solid from 55 m, and go over whoever stands in their lane. The two
  have to do the same sums, where somebody is and who (`_look_at()`): change one, change the other.
- **`ArteryPlanner`** finds the straight lines by dynamic programming (most towers met square, none
  askew), bends the ramps and tries each against every tower, and writes `portals.tres`.
  `CityLayout` cuts those openings into the masses of the towers, windows go on round them. **After
  planning anew build the towers anew**:
  `godot --headless --script res://tools/city_generator/generate_city_cli.gd`.

## Flying by hand

- **`HoverDrive`** flies a `CharacterBody3D`, the bus and `HoverCar` alike. Near a floor it hangs a
  hand over it and is steered like something that rolls. Climbing (Space, Ctrl to sink) takes it off,
  and it keeps the height it was left at. Over the edge of a deck it flies, it does not fall.
- **`HoverCar` has weight in the air, the bus has not** (`air_grip`, `air_turn_slow`, `air_turn_ease`,
  `brake_turn`, `bank_at` of `HoverDrive`; off by default). The nose goes round first and the body slides
  after it, some 18 degrees at 50 m/s. It turns quicker when slow and quicker still on the brakes, and
  leans by the bend it is in, to 45 degrees. 17 m/s² forward, 30 on the brakes: 0 to 50 m/s in 2.9 s, back
  in 1.6 s and 41 m, 90 degrees at 50 m/s in 1.3 s. Near a floor nothing of this holds, it rolls as before.
- **The view from outside takes part**: it falls back by a quarter at full pace, comes round after the
  car and leans by a quarter of its lean; from the seat by a little under half
  (`SeatedCameraComponent.leans_with`).
- **`HoverTrail`** is the light behind its two engines from 14 m/s on. It lies where they were, so it shows
  the slide. One for the car somebody flies, made the first time they do.
- **Ordinata** is a two-seat coupe with one playable driver. AirTraffic sends the unoccupied
  PAD transforms to `world/ways/ordinata/ordinata_berths.gd` after parking the seeded cars.
  It matches four landmarks and takes a fifth berth from FeederLane. Each instance resolves
  its contact plane in the first physics tick. They share the imported geometry and keep
  independent controls. No fare, taxi dispatcher or saved car position. The F6 test scene
  walks the pilot to the same Belt 14 instance and isolates the save slots.
  Hold F at the raised left door. On the right, F opens the luggage well after the back
  folds. An empty coupe with shut doors settles on the same four contact patches. The
  boarding stroke follows the more open door so a reversal cannot drop a moving tread.
  With a pilot, the body stays at the flight-ready height through pan retraction and landing.
  The yoke follows steering and climb. A stopped vehicle
  checks the space beneath the belly and probes the four corners of each rubber
  pad before lowering a single rigid pan. The drive waits until the pan has folded.
  Three floor and capsule checks protect the path from the step to the exit.
  The coupe reads velocity change and turn rate after HoverDrive moves. It tilts
  the ducts and updates four exhaust origins and the amber instrument locally.
  The optional HoverDrive setpoint controls horizontal pace after the turn has
  redistributed forward and lateral speed. Lift stays independent. Zero retains
  manual control on every other vehicle. A second W press temporarily overrides
  the setting. Steering, banking and camera changes leave it intact.
  Each projector starts at its own lens. Two additive shafts stop at the camera depth
  and shorten at obstacles on their axes. Each moving nozzle traces to the floor.
  Surface tags from Underfoot distinguish ice, water and gravel. The island heightmap
  supplies loose soil. The particle pool belongs to a flown coupe and drains after
  touchdown. These effects have no authority over lift or parking.
  The coupe reads city lighting from WorldContext. It samples overhead cover and the
  stratum fog bands on the vehicle itself. Its windshield collects condensation
  in the bands. Only that pane shares sweep coordinates with the external blade.
  See `tools/coachwork/README.md`.
- **Blackrock art** lives in `tools/coachwork/Blackrock.blend`. HoverCar selects the near,
  cruise and horizon meshes of `assets/vehicles/blackrock.glb` at 32 and 110 m with a 2 m band.
  See `tools/coachwork/README.md` for export, materials, budgets and tests.
- **`HoverCar`** is the car one gets into: the taxi at the spawn, those on the landing pads. At rest,
  the near row opens upward on approach. Both doors on that side lift at the centre pillar. The door
  of a seat stays up until one is through it, in or out. The yoke follows steering, and the hands
  follow the yoke. Cars also stand beside the path of the caldera. While the player flies,
  `PlayerState.mode` is `HOVER` and `current_hover` is the car: streaming, navigation, light and
  the world's edge follow it.
- **A bus one flies has passengers.** Its doors open by themselves where there is a floor to step
  out on, and at a dock people get off and in (`AirTraffic.get_bus_at`). Its body does not feel
  people, they walk in and out of it; `HoverDrive.has_people_inside` looks for them before the
  bumper.
- **How many cars fly goes by the hour** (`CityRhythm.traffic`); the rest are in a garage.
- **A bus one sits down in front of leaves its lane** (`_driven`). Four seconds after its driver
  has got up it closes the doors, rises to the nearest bus lane and goes on
  (`BusFlyer.set_out()`), if there is nothing in the way up. If there is, it stays until nobody
  sees how it gets back.
- Running somebody over is `take_hit()` for them and `Player.run_over` for the record.

# Coachwork

The hovers that come from Blender: the car people get into, the van and the truck of the
lanes, the bus, the cars of the metro, the lifts, what holds the tubes, and what the police fly. `kit.py`
holds the paints and shapes all of them are put together from.

## Blackrock four-seat hover

Edit Blackrock.blend in Blender 4.3.2. Units are metres. The nose points along Blender +Y
(Godot -Z). One top-level collection per rigid part. Keep origins on the first object
in each collection, and leave its transform unchanged. Save the source before exporting.
From the project root:

```sh
blender -b tools/coachwork/Blackrock.blend -t 4 --python-exit-code 1 -P tools/coachwork/export.py
godot --headless --editor --import
godot --headless --script tools/coachwork/check.gd --quit-after 5
```

Check for two PASS lines. The separate build.py regenerates the original design and
**overwrites the Blender source**. Use export.py for hand edits. COACH_PREVIEW may
point to a separate .glb path for a single private vehicle without alternate meshes.

The runtime GLB contains alternatives in the same space. Instantiate HoverCar, which
selects a single level and applies coachwork.gdshader. Surface 0 uses linear vertex
paint; its alpha says what a thing is made of, and coachwork.gdshader has the list. Surface 1 is glass.
No image textures or UV atlas are required. Keep the Glass and Enamel material names.

| Set | Meshes | Triangles | Outbound / inbound switch |
| --- | --- | ---: | --- |
| Near | Shell, Leaf0–3, Controls | 11950 | 34 / 30 m |
| Middle | Cruise | 2648 | 112 / 108 m |
| Far | Horizon | 290 | culled at 960 m |

CabSign adds 74 triangles to the first two taxi levels. Roof hinges are left and right
front then left and right rear. Distant meshes have closed doors and opaque glass.
Physics, seat transitions and steering always run on the original HoverCar.
This is render LOD. Mesh resources stay shared and resident.

## Van and truck

They only fly in the lanes: no cabin, closed doors, opaque glass. `freight.py` builds them,
saves Freight.blend and exports `assets/vehicles/freight.glb`. It **overwrites the Blender
source** as build.py does; after an edit by hand run export.py on Freight.blend instead.

```sh
blender -b -t 4 --python-exit-code 1 -P tools/coachwork/freight.py
```

| Kind | With its lines, up to 75 m | Outline, up to 170 m |
| --- | ---: | ---: |
| Car | Cruise 2648 | Horizon 290 |
| Van | Van 2970 | VanFar 264 |
| Truck | Truck 3900 | TruckFar 356 |

`HoverFleet` draws each of these as a MultiMesh, so keep them to a single surface. What
`HoverShapes` knows about them by number has to follow the model: `SIZES`, the height of the
light bars (`BARS_AT`), the pads it puts under the car (`PADS_AT`, `SLAT`), and the outline
of all three from afar (`get_far_mesh()`). `TAILS` in artery_trail.gdshader is where they end.

## Bus

`bus.py` builds it from outside and from within, saves Bus.blend and exports
`assets/vehicles/bus.glb`. It **overwrites the Blender source** too; after an edit by hand run
export.py on Bus.blend. With `-- belt` it makes the carriage of the belt round the island instead (Belt.blend,
`belt.glb`): the same numbers, glass over the front.

| Part | Triangles | |
| --- | ---: | --- |
| Body | 7804 | with the room; glass is its second surface |
| Fore, Aft | 480 each | the leaves of both doors that slide ahead, and back |
| Wheel | 336 | round its own middle, `HoverBus.WHEEL` puts it in its place |
| Far | 372 | a closed outline, drawn beyond 170 m |

**The model follows `world/ways/hover_bus.gd`**, not the other way round: floor, doors, seats,
poles, wheel and boards stand there in numbers, with everything one bumps into. The side has
one section all along the doors, for the leaves slide on it, and nothing sticks out farther
than the edge of a dock lets it (1.5 m from the middle).

## Metro

`metro.py` builds the cars of all three lines, saves Metro.blend and exports
`assets/vehicles/metro.glb`. It **overwrites the Blender source** too; after an edit by hand run
export.py on Metro.blend.

| Part | Triangles | |
| --- | ---: | --- |
| Cab | 8294 | the car at either end of a train, with its room and the driver's |
| Middle | 6860 | the two between them |
| Fore, Aft | 594 each | the leaves on the right that slide ahead, and back; half a turn makes the left ones |
| Lever | 60 | round its hinge, `MetroCar.LEVER` puts it in its place |
| CabFar, MiddleFar | 499, 374 | closed outlines, drawn beyond 110 m and for every train far away |
| CabShade, MiddleShade | 195, 144 | nobody sees them: they throw the shadow, with holes for the windows |

**The model follows `world/transit/metro/metro_car.gd`**: floor, doors, benches, poles, the wall of
the cab, seat, levers and boards. The side has one section all along the doors. A platform begins
2.44 m from the middle, the lining of the tunnel 3.1 m. The line of light along a train has its height
in coachwork.gdshader (`LINE_AT`), the bars at its ends theirs in `MetroCar.BARS_AT`.

One part may wear two shaders, paint and glass. **Their `instance uniform`s share the same slots**
unless each says which one it wants (`instance_index`): see coach_glass.gdshader.

## Cruiser

`cruiser.py` builds what the BRPD flies, saves Cruiser.blend and exports
`assets/vehicles/cruiser.glb`. It **overwrites the Blender source** too; after an edit by hand run
export.py on Cruiser.blend.

| Part | Triangles | |
| --- | ---: | --- |
| Body | 2466 | one surface, its glass is opaque |
| Eye | 120 | the drum of the searchlight round its own middle, looks down |
| Far | 688 | a closed outline beyond 130 m, and the shadow at any distance |

The origin is the middle of the box one collides with (`BrpdCruiser.HULL`), not the floor. What the
code knows by number: `EYE_AT`, the height of the bars of light (`BARS_AT`) and the middle of the blue
lamp on its flank (`BEACON_AT`), round which that lamp grows with the distance. The paints Red and
Blue are lamps the code turns up and down (`beacons`). Letters are quads (`word()`), no font.

## Drone

`drone.py` builds the police drone, saves Drone.blend and exports `assets/vehicles/drone.glb`. It
**overwrites the Blender source** too; after an edit by hand run export.py on Drone.blend.

| Part | Triangles | |
| --- | ---: | --- |
| Body | 1050 | with the socket of the eye and the brow over it |
| Eye | 410 | round its own middle, looks along -Z |
| Left, Right | 268 each | an engine round its hinge, red lamps on its left, blue on its right |
| Far | 388 | a closed outline beyond 60 m |

The origin is the middle of the ball one hits, half a metre round
(`world/police_drone/PoliceDrone.tscn`, which also puts the parts in their places: the same numbers
as `EYE` and `HINGE` here). The hull sticks out of that ball by the engines and the brow.
`DroneHull` turns the eye and the engines. `power` in coachwork.gdshader is for lamps that go out:
the lens while nothing shines out of it, and all of them once it is shot down.

## Shaft

`shaft.py` builds the cabin of a lift between the strata and the gate it comes into, saves
Shaft.blend and exports `assets/vehicles/shaft.glb`. It **overwrites the Blender source** too; after
an edit by hand run export.py on Shaft.blend.

| Part | Triangles | |
| --- | ---: | --- |
| Pod | 2016 | glass all round, a glass eye in the floor, the desk and the board |
| PodLeft, PodRight | 68 each | leaves, round the axis of the cabin |
| Cage | 1344 | two rings and their yokes |
| Gate | 1608 | the drum, the portal, the machine behind it |
| GateLeft, GateRight | 68 each | leaves, round the axis of the gate |
| Floor | 118 | under the lowest gate |
| Well, Slide | 784, 128 | where it goes on below: a sleeve, and four times what closes it round a cabin |
| Cap | 500 | on the highest gate |
| Collar | 240 | round a shaft, its corners over those of the glass |
| PodFar, CageFar, GateFar | 180, 264, 252 | closed outlines, from 90 m and 120 m |

The origin of a cabin is the middle of its floor, of a gate the middle of the platform, of the cage
and the collar the middle of the shaft, which goes along Y. The way in is at +Z. What a body or a
collider has to find in its place is in `world/transit/shafts/shaft_cabin.gd` and `shaft_gate.gd`:
the same numbers as here.

## Tube

`tube.py` builds what holds the tubes and where one gets in and out, saves Tube.blend and exports
`assets/vehicles/tube.glb`. It **overwrites the Blender source** too; after an edit by hand run
export.py on Tube.blend. The glass is made in the game, along the way of the tube.

| Part | Triangles | |
| --- | ---: | --- |
| Ring | 504 | round one tube, a line of light on either side of the glass |
| Pair | 1164 | two of them in one joint, the tube away from where the line begins at +X |
| Hoop | 592 | round both, where something holds them |
| Mast, Saddle | 28, 120 | a metre of it, to be drawn out in Y, and what holds the hoop |
| Arm, Bracket | 48, 644 | out of a wall instead: a metre of it along Z, and what holds that to the wall |
| Engine | 558 | over the clouds, under the hoop |
| WayIn | 2472 | the bell, the plate one stands on, the machine with the eye, the board, the frame of the map |
| WayOut | 1996 | the bell one flies out of, on two legs |
| Strip | 20 | on the floor before it: here people land |

What goes round a tube has its origin in the middle of it, and the tube goes along Y. A way in and a
way out stand on the floor, under the bell and under the mouth; the board of the one and the way out
of the other are at +Z. The numbers are those of `world/transit/tubes/tube_builder.gd` and of
`tools/way_planner/tube_planner.gd`.

## pipilazio ordinata PO-31 in Godot

**F5** starts the city. Climb the feeder lane from spawn, staying left of the pump.
Look right past the 01 CALDERA bridge by the shutters. Walk around the nose to
the door on the wall side. The nearest coupe is about 36 m from spawn.
Blackrock is still on the lane. All five coupes use `world/ways/ordinata/ordinata.tscn`.
They stay where you park them during play and reset with the world. The contents of
each luggage well follow its original berth across saves. At the open right door
hold F for luggage. R or RMB switches sides. A/D changes selection and crosses
pages. Click or press Enter to move one unit. Esc closes the sheet. Only loose
stacks move, subject to the receiving inventory's weight limit. The folded
passenger back clears the right side of the well. No passenger boarding.

| Berth | World X, Y, Z at the floor (m) |
|---|---|
| Caldera | 201.79, 138.74, -110.20 |
| Lower Row | 388.51, 124.60, -300.68 |
| Belt 14 | 67.80, 99.78, 1098.82 |
| Ring Promenade east | 1626.41, 82.48, -23.97 |
| Sky Axis Gate | 791.30, 1547.48, -1342.70 |

For a walkaround open `res://tools/ordinata/ordinata_preview.tscn` with F6.
You start on the connecting walk at Belt 14. Use the normal on-foot controls. Stand beside a door to raise it and unfold its tread. At the
open left door hold F. Let the yoke extend and the doors close. Hold Space to
lift clear of the deck before flying away. W adds thrust, S brakes then reverses,
A and D steer. Mouse looks around, V switches between chase and cockpit and
holding C looks behind in chase view. Release Space to hold altitude. The blue
instrument shows km/h, horizon and metres above the world datum. The amber
instrument shows nozzle direction and pan travel. Stop over a clear deck, descend with
Ctrl, wait for the pan and hold F to get out. Leave room on the left.
F8 stops the scene.

Once both leaves are shut, use the five pilot commands in `input_map.md`.
The lock and HOLD show captured horizontal km/h. The same number lights up
between the duct indicators. In forward flight at least 1 m/s, tap Shift even
with W held. Release W, press it again to pass, then release to coast back.
Shift, S, a collision, touchdown or loss of control drops the target.

J turns the selector below the horizon through AUTO, LOW, HI and OFF.
AUTO+ means the low beam is active. The car checks city lights, fog and
overhead cover four times a second. Two shadow-casting projectors sit at the
main lens slits. LOW throws a wide dipped fan, HI raises the hot centre. The
32 m and 76 m ranges are light limits. Only the nearer 14 m and 24 m carry
visible haze. Both volumes use scene depth, axial obstacle checks and fog density.
N flashes the front lower lamps and the ends of the rear ribbon together.
The centre still shows braking with hazards or blackout selected.
U cycles AUTO, INT, RUN and OFF. Dense stratum mist wets the windscreen.
The automatic wiper responds to that film. The linked blade finishes its
return stroke when turned off. There is no rain simulation in this test.
Y holds the two-diaphragm horn. The city mixes it at the nose of the vehicle.

The preview inherits the city and disables all slot reads and writes.
AirTraffic uses vacant pads after the regular parking pass. Deck markers can
include hover clearance. A floor ray establishes boarding height, 300 mm above
the deck. Unoccupied, with both doors closed, the origin sits at 160 mm.
The pan stays on the floor. Either door raises the hull over its first 56%
of travel, ahead of the tread's low point. A pilot holds the upper position.
One guarded pan retracts 304 mm in 0.54 s. Its linked blades
keep their length. One pin slides along each slot. The lid and four overlapping
shields nest up against the belly. The four 240 × 468 mm rubber patches on the pan
are the only contacts. The motors carry no load. All sixteen corners must be level
within a common 2 mm band, with the deployment volume clear of obstacles. The car
holds its position while the mechanism moves. Releasing lift mid-stroke over a
clear deck returns the pan to the ground. There is no independent suspension.
A local depth-tested shadow and lamp spill fade with retraction.

HoverDrive still moves the car. The rig uses the measured change in world velocity,
a speed-dependent drag term and a lift bias. It removes the body bank once and
damps the response. A longitudinal push aims exhaust aft. Braking reverses it.
The lateral load is common to both pairs. Turn rate and angular acceleration
bias the pairs in opposite directions. The exhaust roots follow all four rims.
A short volume under each outlet follows rotor load while hovering. Four
world-space strips join these outlets at speed, including during a slide.
The visual rig does not feed forces back into HoverDrive.

At low altitude each outlet traces up to 3.25 m along its current exhaust axis.
The hit normal defines the fan. Metal and concrete shed low grit, the island
and gravel kick up dust, ice lifts powder and shallow water throws spray.
Rotor load, closing speed and standoff control the emission. A missed ray
does not emit. The pool is created on boarding and capped at 288 quads per
flown car. Existing motes settle independently of the car.

The exit needs a floor and capsule room all the way across the left tread.

The hull and engine collision shapes are approximate. The moving leaves and
treads are visual. Only the pilot can board. The city supplies Sitting and
SitPose with hand targets on the moving yoke. The custom PO-22 pilot take,
pack test and iris sequence stay in Blender. The coupe takes no fare.

From the project root, after import, run the check with or without images.

```sh
godot --headless --fixed-fps 30 -s res://tools/ordinata/check_ordinata.gd -- --silent
godot --headless --fixed-fps 30 -s res://tools/ordinata/check_ordinata.gd -- --silent --city
OUT="$PWD/../PO27" godot --windowed --fixed-fps 30 --disable-render-loop -s res://tools/ordinata/check_ordinata.gd -- --silent
```

Require `[Ordinata] PASS` and check the log for errors. The script checks the floor
at spawn and on each side, one open leaf at a time, travel and stowage, three
glass surfaces, level ducts, pan contacts, impeller pivots and the save replacement.
The city run checks both sides of each car, loaded and empty wells, weight refusal,
a JSON round trip, old-save reset, and isolation across berths.
The first command also tests a short ledge, a blocked bay, pilot boarding, mid-stroke
pins and shields, cancelled lift, takeoff, landing, a blocked step, exit timing and
the nozzle axes in acceleration, braking and both turns. It also checks lighting
under a test roof, manual modes, hazard phase, horn tap, wiper parking, four jets,
speed capture, brake release and contact with a temporary wall. The city check visits all five cars
with the same pilot and exercises takeoff, wash, landing and exit. The final command needs a display.
Use a fresh output directory
for each revision. Player uses the game camera. Front, Rear, Side, Roof, Nose,
Quarter, Right, FenderL, FenderR, Gear, Profile, Open and Entry use fixed cameras relative
to the vehicle. Noon, Dusk and Tail revisit the front and rear with
the city's lighting override. Compare the roof above both hinges, the hood
reflections across the headlights, the window into the rear haunch, the intake lip,
deck slots and tail stripe. Traffic, lighting and film grain can change between runs.
Review these views by eye. The script does not judge image quality.

### Rebuild the GLB

Use the PO-22 build below through `flight.py` to create the input. Run Blender 4.3.2
in background mode. The exporter works on a disposable scene and never saves the study.

```sh
blender -b "$OUT/PO22.blend" --python-exit-code 1 -P tools/coachwork/ordinata.py
blender -b "$OUT/PO22.blend" --python-exit-code 1 -P tools/coachwork/check_ordinata_export.py
godot --headless --import
```

The export has 116,616 triangles in 39 pieces before engine LODs. The two live
instrument faces are separate runtime quads. The export groups fixed parts,
keeps moving pivots and transfers the original panel normals. Vertex RGB
carries the swatch. Alpha stores a finish code. On the ducts, codes 10–19 identify the band,
cowl, clamp, fastener, vent, intake, hot lip, marker, stator and hub. The four
motors share one duct material per coupe. Its local axle follows the baked
31° cant so the machined rings turn with the pod. Preserve both circles of
the band when reducing it. Keep proud screw heads on the outboard clamps
only and run the fork clearance sweep after changes to the hardware.
Inserts, bolsters, grips, worn metal, switches and rubber have separate responses.
Local coordinates keep grain and weave attached to each moving piece.
On the holdall, codes 85–88 distinguish waxed canvas, webbing, leather pockets and the zip flap.
The six side strips ride the same pivots as the corner guards. Their inner ends
clear the stowed treads and their outer ends stop before the innermost return.
The inner links and intermediate guards drop from view beyond 38 m.
The windscreen and backlight share one surface and each leaf has its own glass.
Sort the inward faces before the outward faces on all three. Sorting by object
centre alone can lay two dark bars over the windscreen where the camera sees
through the backlight. Check Nose, Front, Rear and the underside of the lifted leaf.
The sky and low deck reflection follow the view and city light level. The liner,
webs and pipes get a grazing return, the cabin gets cool window fill and warm
instrument spill. These are local material approximations. No extra lights or
per-car reflection capture are required.

The Blender check reads the exported buffers. It measures from source vertices
to the reduced painted or glazed surface in the closed pose and samples both
hinge beds at 2 mm intervals. The front wing check compares painted vertices
by both apertures to interpolated normals from the uncut skin, with a one-degree
limit. Keep the actual return walls distinct. This catches a lost curve or a bracket showing
through the roof before import. It does not cover all triangle interiors, engine LODs,
or fit against reference photos. Inspect the roof and front intakes again in F6.
The cassette check samples 33 positions against the shell, cabin and folded
treads, and checks the nested guards and links. It exempts the bearing pins
at their guides and the shared axle between crossing links. These are discrete
checks. They do not certify continuous clearance or structural strength.
The duct test samples 18 cant angles and nine pitch angles per assembly
against the fixed coach. In the fork's rotating frame it checks the carrier
arms, excluding the two journal zones. Thin hoops retain a circular centreline
during export. Check the intermediate angles as well as the end stops.

## pipilazio ordinata PO-22 two-seat coupe

Build the parked take with Blender 4.3.2 from the project root. Use an output
directory outside Godot's import tree. The first two commands create the same
`Press.blend` as PO-20 and can be skipped if you already have it.

```sh
export OUT="$PWD/../PO22"
VIEWS="" blender -b --python-exit-code 1 -P tools/coachwork/form.py
blender -b "$OUT/PO16.blend" --python-exit-code 1 -P tools/coachwork/apertures.py
DRIVER=1 blender -b "$OUT/Press.blend" --python-exit-code 1 -P tools/coachwork/flight.py
godot --headless --script "$PWD/tools/coachwork/dock_probe.gd"
blender -b "$OUT/PO22.blend" --python-exit-code 1 -P tools/coachwork/check_driver.py
```

`driver_skin.py` reads the current `man_hood` near mesh, UVs, skin weights,
inverse binds and the 56-bone hierarchy in `person_rig.tscn`. The narrow reader
expects the checked-in compressed resources. It needs either the Python
`zstandard` package in Blender or a system libzstd. Revisit the reader if the
resources are reimported. Texture masks use approximate Blender swatches.
The generated blend packs both textures, the action and the Rocketbox notice
from `docs/CREDITS.md`. No external resources are needed for playback.

`touring.py` replaces the rear seats with a transverse luggage well. Hide the
`Reference holdall` hierarchy to inspect the lining, tie-downs and scuff strips.
The four wheelhouses gain fixed ribs, guards and paired return lines. The lift
units stay at the parked angle. The heavier tread spars fold below the recessed
floor. For this parked trial the parked origin is 300 mm above the deck,
120 mm below the Blackrock ride height. The car is stationary during the take.
Hide a `Trunnion` hierarchy to inspect its fixed liner. The guards follow the
bore, 34 mm below the bearing axis. The bay check encloses the duct and fork
in a sphere about the trunnion, measures its distance to the fixed trim and
rejects trim that intersects the body shell.

The front trunnions sit 16 mm farther out on each side. The minimum distance
from the rotating envelope to the fixed bay trim is 20.00 mm in front and
39.42 mm at the rear. This bound covers rotation about the modelled axes.
It does not measure structural deflection or the clearances inside a bearing.

`driver_pose.py` solves the limbs at bind length. `boarding.py` bakes a 24 fps
take with the left leaf, step, catch, sliding handrail and retracting yoke.
Use the Transfer, Support, Grip detail and Inboard cameras to inspect the motion.

| Frame | Contact to inspect |
|---|---|
| 8, 42 | Eye read, then clear door |
| 47–61 | Right heel lifts, weight moves to the left boot and hand |
| 61–98 | Wrist stays on the deployed rail as the right knee clears the sill |
| 123 | Cushion takes the load |
| 142–284 | Both hands follow the grips through roll and pitch at 199 and 218 |
| 241, 276 | Inside release without a scan, then clear door |
| 331–368 | Left hand steadies the driver while the right boot returns to the pier |
| 425 | Driver outside the leaf sweep, catch closed |

`check_driver.py` tests the reopened skin on all 425 integer frames. A wrist
target alone cannot catch fingertips inside the handle. All palm and finger
triangles count against the rail and yoke, including during grasp and release.
The six contact transitions also get 342 intermediate poses at 96 Hz.
Only seat padding, sole supports and the two soft pouch interfaces have contact
exceptions. A rigid 320 × 140 × 400 mm pack behind the upper chest strikes the
backrest and pan. It is a negative control. The take shows the front pouch
throughout. There is no simulated stowing action, pressure or cloth dynamics.

### Replaying the pier tests

Use a warmed Godot 4.8 project and run `dock_probe.gd` before the Blender
check. Inspect the log for errors and the three stop names. The probe exports
nearby static FLOOR and WALL shapes in the local berth frame to
`$OUT/landings.json`. Without this file only the coupe tests run.

The car faces back along the route so the left door opens onto the pier. Use
the 4.40 m bus centreline, with the coupe origin 300 mm above the ray hit.
The stage depicts the edge of Dry Dock. The same take is tested against each
captured berth. The first slot at Maruyama South also brings a post into the
test. Open Bay's floor sits 10 mm below its nominal stop origin.

| Local fixture | Slot along dock (m) | Measured world floor (m) |
|---|---:|---:|
| B1 Dry Dock 7 | +0.95 | 113.165 |
| B2 Open Bay 3 | +0.95 | 82.490 |
| B3 Maruyama South 3 | −3.70 | 1547.500 |

`landing.py` checks the motion against each berth with the gate collider disabled
and casts down from every sole vertex within 12 mm of the deck. On the two
raised docks a replay with the closed barrier must detect interference on
entry and exit. Results apply to this alignment, outfit and left-side take.
These are bus berths. The probe grants no access to them in gameplay.

Before integration, test a passenger, moving obstacles, variable parking
transforms and a way to stow a pack in the luggage well. The runtime needs a
free landing outside the sweep and must hold the door while the player is in
the aperture. Keep Blackrock's seat ownership, payment and exit distances
separate. No changes to the live vehicle, player or transit logic.

## pipilazio ordinata PO-20 coupe study (archived 2+2 layout)

This is a Blender 4.3.2 look and motion study. Blackrock remains the playable car.
Use a fresh directory outside the import tree. Regeneration replaces the generated files.
From the project root:

```sh
export OUT="$PWD/../PO20"
VIEWS="" blender -b --python-exit-code 1 -P tools/coachwork/form.py
blender -b "$OUT/PO16.blend" --python-exit-code 1 -P tools/coachwork/apertures.py
blender -b "$OUT/Press.blend" --python-exit-code 1 -P tools/coachwork/flight.py
blender -b "$OUT/PO20.blend" --python-exit-code 1 -P tools/coachwork/check_flight.py
```

Set `PROOFS="Pilot Cabin Departure Boarding Tail Vector Crown Joint Cradle"` on the flight.py command for
Cycles stills. `PCT=50 SAMPLES=10 SAVE=0` on that command gives a quick preview without
replacing the study. The optional `Flank` and `Proof` cameras show the door travel.
The lighting rig and dock live in separate collections. Unhide the dock in the
viewport to inspect the lighting geometry. The generated file needs no external assets.

For matched inspection shots, run this on the saved blend. The same script
also reads PO-18 and PO-19 files. Keep the same lens, frame and lighting for comparisons.
It writes PNG files and leaves the saved model alone.

```sh
STUDIO="Glass Entry Hinge Scan Reader Latch Tread" PCT=69 SAMPLES=56 blender -b "$OUT/PO20.blend" --python-exit-code 1 -P tools/coachwork/coach_studio.py
```

- `apertures.py` cuts the fixed skin and two leaves from the PO-16 shell.
  The longitudinal stations of the window and its cross-car rake are independent.
  Edit `window` to move the outline and `battens` to fair the bonded glass.
  The pane has its own transverse crown and normals. It travels with its leaf.
  The inner pressing, edge return and elastomer sit on the door. The mating
  shelf and rail stay on the body. Check the fit again after any shell change.
- `flight.py` builds two upward-only leaves, the drive in the roof bow,
  paired curved slides and keepers, the moving catches, a 2+2 cabin and four lift
  units. +Y points forward, duct +Z indicates reaction. The trunnions pitch
  around X and the ducts roll about their local Y. FL/FR/RL/RR refer to lift units.
- `instruments.py` builds the pilot station. Its displays are illustrations.
  The service bank has a cantilever to the dash. `dock.py` puts the deck at
  Z = −0.42 m, matching HoverCar.RIDE_HEIGHT on a flat pad.
- The default take shows both sides to expose interference. To review a single
  arrival or refusal run just the flight build with `SCAN=L`, `SCAN=R` or
  `SCAN=DENY`, using a fresh output folder. Run the full regression on
  the standard `SCAN=LR` take. There are no callbacks needed at playback.
- At 24 fps the reader answers at 8. The pull emerges, the pawl swings clear
  of the keeper at 13 and the door lifts to 102° by 42. The four-bar tread
  stays level. Wait until both reach their stops before boarding. Both return
  after 72 and the catch closes by 107. Thrust at 120, yaw at 158, braking at
  198, hover at 240. These are review timings. There is no live obstruction
  sensor in the saved animation.

### Where to stand and what opens a door

The reader is on the **fixed rear quarter**, just behind each door handle.
`Iris optic L/R` look along local +Z at `Eye station L/R`. The nominal eye is
1.692 m above deck (1.8 × BodyMetrics.EYE_RATIO) at X = ±1.92 m and Y = −0.43 m.
Use the exterior handle as the landmark. Stay clear of the door until it rises.

`iris_trial.py` is a Blender design test. It takes a parked flag, line of sight,
an eye point, gaze and a simulated permission answer. Require the same side,
|X| ≥ 1.91 m, range 0.85–1.4 m, a 14° half-angle and gaze within 18° for
one third of a second without interruption. The trial emits at most one
release. It never queries an account. A refusal keeps the step and pawl home.

**Current Godot behaviour is different.** `world/ways/hover_car.gd` opens Blackrock
on proximity through `_get_doorway()` and `_update_doors()`. Its `IrisAccess`
places the lens at local (0, 1.82, 0.4). Its one-second visual effect targets
`PersonRig.EyeAnchor` on a read. Keep that effect separate from the coupe
trial’s one-third-second gaze check. The first paid read is in `_on_driver_changed()` on
DriverSeat.taken. Holding F initiates the seat transition. The meter reads
again after each fare interval. A future coupe integration should preflight
access without charging bystanders, keep the driver fare and debt in one
existing transaction and never require a scan to exit. Retain Sitting and
Seats. Do not reuse the 1.55 m Blackrock exit point inside this door sweep.
The old four-leaf mesh and seat offsets do not fit these hinges or seats.

### What the checks cover

`check_flight.py` verifies the saved assembly, fitted glazing, both moving
leaves, pawls, indicators of drive travel, bearings, engine wells and 240 frames
of sight lines to both scales past the yoke. `check_access.py` runs in the
same pass. It tests the reader, a blocked line, interrupted gaze, refusal,
waiting capsule, tread sweep and the keeper exit slot. A clearance buck
probes head, trunk and boots separately through each open front doorway.
The seated leg check uses two 420 mm segments per leg, at a fixed pose.
These are geometric samples. No PersonRig, clothing, connected whole-body
motion, rear-row access, strength, aerodynamics or in-game performance signoff.
PO-21 supersedes the rear seating and the need for a fold-forward front seat.

Lighting references: [Jordan Cronenweth on practicals and off-camera neon](https://theasc.com/article/blade-runner-cronenweths-photography/)
and the [1982 spinner switch panel](https://propstoreauction.com/lot-details/index/catalog/359/lot/119552).
All geometry and instrument graphics are generated locally.

## pipilazio ordinata PO-16 clay

Run from the repository root with Blender 4.3.2. Use a fresh output folder.

```sh
OUT="$PWD/../PO16" VIEWS="" blender -b --python-exit-code 1 -P tools/coachwork/form.py
```

Edit the positive X half in PO16.blend (nose +Y, metres). Disable the opening
modifiers to inspect the uninterrupted shell. The hidden cutters live under
Editable openings. Render names for VIEWS are Three Front Rear Top Profile
and Zebra. Paint renders Three, Front, Detail, Shoulder,
Haunch, Plan (orthographic), Flank, Deck, Tail, Quarter and Roof with the optical mockups
enabled. The saved clay has Optical study disabled for viewport and rendering.
Toggle both flags to inspect the projectors. Inlet vanes contains the dividers and the continuous front undertray lip.
Use VIEWS=Paint PAINT_VIEWS="Quarter Roof" to render only the two reference angles.
Roof is a perspective view. Plan is for inspecting dimensions.
Rear deck contains a single slotted panel, rear lamp and silver badge.
The panel follows the body paint and curvature, with a 3 mm side clearance.
The 46 rounded slots open onto the pocket. Their walls use the inner material.
The lower bumper is part of the shell. Hide Rear deck and disable Deck normals
and Deck pocket to inspect the uncut surface. The hidden Deck shading source
shares the shell cage and supplies normals from before the grille cut. The 23 mm recess is a blind
pocket. Cut cleanup joins coincident neighbours at 1 µm after the booleans.
Regenerate the panel, light and glazing after cage changes.
Edit quarter_sections for the eight upper rails at stations 11 to 20.
Each pair gives X and Z in mm and replaces the generic rail there.
Three and Front retain the PO-08 cameras. PaintShoulder adds a narrow
reflection across the front arch to inspect the transition into the flank.
Run a daylight comparison from the saved clay. Set SAVE_STUDIO=1 to keep
a second editable blend with the camera, paint and studio floor ready for F12.
Use a different output folder for each study. The same script accepts PO-15 clay.

```sh
OUT="$PWD/../PO16-studio" SAVE_STUDIO=1 STUDIO_VIEWS="Studio Crown Panel Roof Bands" \
  blender -b "$PWD/../PO16/PO16.blend" --python-exit-code 1 -P tools/coachwork/quarter_studio.py
```

Studio approximates the supplied rear angle with a 141 mm lens on a 36 mm sensor.
Crown and Bands use the same oblique view. Bands hides the guides and shows
the unpainted reflection flow. Panel and Roof inspect the slots and deck.
PCT and SAMPLES control image scale and Cycles samples. No HDRI file is required.
The optional studio copy contains the Studio camera before any diagnostic passes.

Run the shell regression after generation with:

```sh
blender -b "$PWD/../PO16/PO16.blend" --python-exit-code 1 -P tools/coachwork/check_form.py
```

The check samples both shoulders every 5 mm against a chord between the
arches, checks the centre of the hood, and tests edge continuity and
nonadjacent face overlap. Shoulder limits track PO-06. The last 60 mm sampled along +Y on the bonnet
centreline must descend without exceeding 2.1 mm per mm (PO-10 study).
Behind the glass it compares adjacent 50 mm chords every 10 mm across both sides.
The test also checks panel clearance, open slots and pocket depth.

Zebra overrides the material in memory after the file is saved.
Hide Surface guides to see the bare clay. The projected glazing and seams
are layout guides. Regenerate them after cage changes by editing the station
table and rerunning the script. Zebra hides the guides automatically.
This is a solid volume for proportions. No interior, running gear or export.
The previous study remains reproducible below.

## pipilazio ordinata hover coupe study

Reconstruct the four supplied H. David Willke 356 revival views with four
canted lift ducts. This is a static exterior with opaque smoked glazing.
The taxi contributes the chassis layout only. No seats, flight controller
or passenger interaction. The envelope including pods is 4.521 × 2.445 ×
1.383 m. Keep this out of the Blackrock passenger swap.

Run in Blender 4.3.2 from project root, with output outside the Godot import tree.

```sh
OUT="$PWD/../Ordinata" SAVE=1 TAG=Ordinata PCT=80 SAMPLES=40 VIEWS="Front Back Face Plan Detail" blender -b --python-exit-code 1 -P tools/coachwork/revival.py
```

The editable file is saved before conversion. The GLB has a single mesh
with nine material surfaces. It omits the camera, lighting and stage.

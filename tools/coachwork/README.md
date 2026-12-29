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
export.py on Bus.blend.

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

## pipilazio ordinata PO-19 coupe study

This is a Blender 4.3.2 look and motion study. Blackrock remains the playable car.
Use a fresh directory outside the import tree. Regeneration replaces the generated files.
From the project root:

```sh
export OUT="$PWD/../PO19"
VIEWS="" blender -b --python-exit-code 1 -P tools/coachwork/form.py
blender -b "$OUT/PO16.blend" --python-exit-code 1 -P tools/coachwork/apertures.py
blender -b "$OUT/Press.blend" --python-exit-code 1 -P tools/coachwork/flight.py
blender -b "$OUT/PO19.blend" --python-exit-code 1 -P tools/coachwork/check_flight.py
```

Set `PROOFS="Pilot Cabin Departure Boarding Tail Vector Crown Joint Cradle"` on the flight.py command for
Cycles stills. `PCT=50 SAMPLES=10 SAVE=0` on that command gives a quick preview without
replacing the study. The optional `Flank` and `Proof` cameras show the door travel.
The lighting rig and dock live in separate collections. Unhide the dock in the
viewport to inspect the lighting geometry. The generated file needs no external assets.

For matched inspection shots, run this on the saved blend. The same script
also reads a PO-18 file. Keep the same lens, frame and lighting for comparisons.
It writes PNG files and leaves the saved model alone.

```sh
STUDIO="Glass Frame Side Whole" PCT=69 SAMPLES=56 blender -b "$OUT/PO19.blend" --python-exit-code 1 -P tools/coachwork/coach_studio.py
```

- `apertures.py` cuts the fixed skin and two leaves from the PO-16 shell.
  The longitudinal stations of the window and its cross-car rake are independent.
  Edit `window` to move the outline and `battens` to fair the bonded glass.
  The pane has its own transverse crown and normals. It travels with its leaf.
  The inner pressing, edge return and elastomer sit on the door. The mating
  shelf and rail stay on the body. Check the fit again after any shell change.
- `flight.py` builds two independent roof pivots (`Leaf L` and `Leaf R`), the
  roof bows and headers, concentric slides, a pair of rams per door, four seats
  and four lift units. The latch and exterior release are modelled in a
  released position. Neither responds to player input. Local +Y
  points forward and duct +Z gives the reaction direction. `Trunnion` pitches
  about X and `Duct` rolls about local Y inside the fork. FL/FR/RL/RR identify
  the four engines only.
- `instruments.py` builds the controls, wiring and wear materials. The yoke follows
  the manoeuvre. The displays are static illustrations without authority over
  IrisAccess, boarding or flight. `dock.py` sets the cameras, lights and compositing.
  Check visibility from `Pilot`. The offset `Cabin` lens is a passenger view.
- Play 1–240 at 24 fps. Both doors open to 102° at 40–50, close by 83 and stay
  shut. At 120 the ducts pitch forward by 23°. At 158 the front
  and rear pairs bias right and left respectively for yaw. At 198 they pitch
  back by 21° for braking. Frame 240 returns to balanced hover.
- `check_flight.py` tests both trimmed doors and rams against the fixed skin
  and guides at each distinct sampled pose. It checks the seal against its ledge at closure,
  four glass sections per side, hinge clearance, sill travel, ram alignment, duct and cradle envelopes in the wells, bearing
  clearance and reaction directions at manoeuvre markers. Rays from `Pilot`
  check the yoke against the left gauge, four bar rows and both horizon tapes
  on all 240 frames. Sill height tracks one point on the exterior. Two other
  rays report the height under the open leaf, relative to the object origin.
  Lift, drag, loads, other eye positions, occupant clearance
  and in-game performance are outside this study.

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

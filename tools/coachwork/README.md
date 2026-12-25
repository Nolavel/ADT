# Coachwork

The hovers that come from Blender: the car people get into, the van and the truck of the
lanes, and the bus. `kit.py` holds the paints and shapes all of them are put together from.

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
paint, alpha .94 for body paint, 1 for trim, below .85 for lamps and .87 for the windows of an
outline, dark by day and lit by night. Surface 1 is glass.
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

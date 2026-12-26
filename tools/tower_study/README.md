# Three stations in the ice

Runtime replacements in CityLayout.HUBS retain the existing IDs, positions and heights.
Relay replaces out_152 (600 m), Gate ice_197 (600 m), Meridian ice_276 (500 m).
Architectural references do not assign political borders. These are exterior landmarks.
No new routes or station services. The table describes the original Blender scale.

From an imported project root run

```sh
blender -b tools/tower_study/ADT_Towers.blend --python-exit-code 1 -P tools/tower_study/export.py
godot --headless --script tools/tower_study/bake.gd
godot --headless --script tools/tower_study/check.gd --quit-after 30
```

Expect “Hub checks passed”. The bake shares one surface between streaming rings.
The two reduced index buffers preserve the main openings. Collision uses the original
shell plus four piling boxes. Ground navigation uses low structural parts below +50 m.
Keep widths within ArteryPlanner.HUB_HALF and update beacon offsets if moving masts.

The comparison is in metres, with a shared deck at +34 m. Heights include masts.

| Study | Reading at 2 km | Approach by hover | Walk from the station |
| --- | --- | --- | --- |
| Relay, Japan, 608 m | Two service cores, offset shelves, clustered units | Alternate the occupied side to reveal the next deck | Offset station terraces and an elevated link |
| Gate, USSR, 599 m | Four crossbars on two battered piers | Test the central gap between bars two and three | Enter between two inclined buttresses |
| Meridian, USA, 607 m | Receding shoulders, vertical fins, beacon | Orbit the setback to find the lobby | A low marquee opens to a vertical entrance hall |

The silhouettes are alternatives for hubs spanning multiple lots. A typical 48–56 m lot
cannot absorb these wings. Keep flight openings, walk alignments, streaming silhouettes,
physics and occluders consistent before adopting any shape. Build smaller relatives for
ordinary parcels. Keep one dominant skyline landmark per station catchment.

Run Blender 4.3 in background with study.py and ADT_STUDY set to a writable output folder.
The saved scene contains the clay comparison. The last render switches to black silhouettes
in memory. The individual parts are editable design geometry, without LOD or collision.

## Maruyama

Run `python3 tools/tower_study/summit.py` instead of the Blender export command
above to bake only the summit. Each exporter replaces the intermediate file.
Use the same Godot bake and check commands. Keep its local transitions near
780 and 2280 m (world Y 1000 and 2500). The authored tower occupies the old
3700 m scene paths, including a separate 30 m foundation below its origin.
Stay inside the 51 m radius up to local Y 2680 to clear the spiral.
From 2680 to 3100, the bearings fit within 176 × 160 m between the neighbouring
roofs. Above 3100 the citadel spans up to 496 × 384 m. Mirror these bounds in
ArteryPlanner._collect_boxes. The central court opens along Z at local Y 3362–3602.

Glare cladding uses red vertex codes 12–15 for precast panels, weathered
copper, louvres and hatches. Keep these in sync with tower_facade.gdshader.
UV and UV2 are in metres. Four service bays at local Y 3362 are exterior
details with no interaction. Rails are near-only. Canopies and side ledges
last through the middle LOD. The far mesh keeps the original silhouette.

Bay trim uses 16 for diffusers, 17 for warning paint and 18 for stencil strokes.
Each trim record ends with false to exclude small parts from shell collision.
One downward light per diffuser lives in the streamed content scene, with no
shadows and a 48–80 m fade. The entrance numbers read from outside the building.

Near-only finishes 19–22 cover the tread, scratched steel, replacement paint
and staining under the air returns. Only 01 has the paired green repairs.
The 36 mm tread is visual only. Doors and handles have no interaction.

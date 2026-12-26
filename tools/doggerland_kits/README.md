# Lower Doggerland Architectural Kits (Blender → Godot LOD0/1/2)

Game-ready modular source pipeline for the five distinct functional Lower Doggerland
building kits (`docs/doggerland_lower_district_plan.md`, `docs/3D_ART_BIBLE.md`).

## Layout

- `kit_common.py` — shared `bpy` geometry builder (`bmesh` bevels, gusseted I-beam brackets, smooth cylinders, metre-scale box UVs, linear `Paint` vertex color attribute encoding).
- `build_kits.py` — generates editable `.blend` sources with `LOD0`, `LOD1`, `LOD2` collections. **Overwrites `.blend` sources**, all of them or those named after `--`.
- `export_kits.py` — exports any `.blend` (preserving hand edits!) to `assets/buildings/doggerland/<snake_name>.glb` with a single carrier material (`DoggerlandKit`), `UVMap`, and `COLOR_0` (`Paint`).

## Commands (from repo root)

```sh
blender -b --python-exit-code 1 -P tools/doggerland_kits/build_kits.py
for b in tools/doggerland_kits/*.blend; do
    blender -b "$b" --python-exit-code 1 -P tools/doggerland_kits/export_kits.py
done
```

Blender 4.0 and 4.3 both do. What a kit has for the quarter, its doors, walls to bump into, roof, pad, bay
and lamps, stands in `world/doggerland/kits/doggerland_kits.gd`: **change it there too when a wall moves**.
Then `plan_ways_cli.gd -- quarters` and `check_ways_cli.gd`.

Every helper of `KitBuilder` builds onto a wall that looks along `+X`; `with kb.facing("-z"):` turns it to
another one, for one sees these houses from all sides.

**Not in the models**, for the game puts its own there: the counter of the arcade (`Stall`), the lift
beside the transfer (`Lift`), the hover in the workshop (`HoverCar`).

## Asset Budgets (verified export)

| Kit | GLB | LOD0 (0–90 m) | LOD1 (90–240 m) | LOD2 (240–1200 m) |
| --- | ---: | ---: | ---: | ---: |
| `01 Tenement Hive` | 544 KB | 5 448 tris | 764 tris | 160 tris |
| `02 Market Arcade` | 325 KB | 3 124 tris | 464 tris | 132 tris |
| `03 Hover Repair Dock` | 402 KB | 3 756 tris | 708 tris | 360 tris |
| `04 Utility Pump House` | 327 KB | 3 080 tris | 644 tris | 240 tris |
| `05 Freight & Taxi Transfer` | 193 KB | 1 500 tris | 440 tris | 308 tris |
| `06 Hydroponic & Condensate Stack` (`build_kit06.py`) | 632 KB | 5 672 tris | 1 284 tris | 540 tris |

### Landscape & Utility Props (`build_props.py`; the game draws LOD0 of all of a kind in one call, up to 260 m)

| Prop | GLB | LOD0 | LOD1 | LOD2 |
| --- | ---: | ---: | ---: | ---: |
| `DrainChannel` (`drain_channel.glb`) | 41 KB | 316 tris | 108 tris | 12 tris |
| `LanternBollard` (`lantern_bollard.glb`) | 26 KB | 188 tris | 80 tris | 24 tris |
| `PlazaBench` (`plaza_bench.glb`) | 35 KB | 288 tris | 48 tris | 12 tris |
| `PipeBridge` (`pipe_bridge.glb`) | 43 KB | 288 tris | 168 tris | 12 tris |

## Coordinate & Material Contract

- Authoring functions take Godot metres (`+X` street facade outward, `+Y` up, `+Z` along street) and convert to Blender Z-up via `(x, -z, y)` so glTF export (`+Y` up) aligns 1:1 with Godot.
- Runtime material: `res://assets/tres/doggerland_kit.tres` (`vfx/shaders/doggerland_kit.gdshader`) — single surface, zero textures, object-local painterly washes, vertical rain/soot drips, basal dampness, rooftop weathering, and emissive alpha channel (`COLOR.a < 1.0`).
- Every kit includes clean box-projected `UVMap` UVs in metres for future texture atlas baking if needed.

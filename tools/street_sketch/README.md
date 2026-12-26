# Sketches of streets (Blender)

The three pictures and the house sheet of `docs/island_streets_plan.md`. **Not part of the game**: they show what a street is to look
like before it is built, in its real measures, on the real heights, with the real towers and people of the game.

```sh
godot --headless --path . -s tools/street_sketch/dump.gd     # heights, towers, people -> build/
blender -b -P tools/street_sketch/slot.py -- cam=a w=1920 h=1080 s=80 paint=6           # A, at the foot of the tower
blender -b -P tools/street_sketch/slot.py -- cam=d near=26 w=1920 h=1080 s=80 paint=6   # C, against its wall
blender -b -P tools/street_sketch/shelf.py -- cam=a w=1920 h=1080 s=80 paint=6          # B, the outer slope
blender -b -P tools/street_sketch/house.py -- s=40 q=1.35                                # three layers, five kinds
```

Blender 4.3, Cycles on the processor: `w=960 h=540 s=16` takes half a minute, the full size eight. `paint` is the painterly pass.

- `kit.py`: the parts (`Kit`: window, cage, pod, cooler, canopy, column, shop, guts, roof, sign, gutter), materials, people, camera.
- `slot.py`: the first piece. X is 0 at x 322 of the game, Y is `-175.5 - z`, so the plan and the sketch can be laid over each other.
- `shelf.py`: 330 m of the shelf from (1111, -298) northwards, cut into the hill as `StreetBed` does it.
- `island_streets.json`: the lines of the whole network, for the planner when it gets that far.
- `dump.gd`: run it first; `build/` is not kept in the repository.

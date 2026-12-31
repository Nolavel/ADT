# The streets of the island (Blender)

A street is drawn once, in Blender 4.3, and the game takes all of it from there: what one sees, the light on it, and what one
stands on and bumps into. The scheme they follow is `docs/island_streets_plan.md`, how the game puts them up is in
`docs/architecture/transit.md` (*Streets*).

## A street for the game

```sh
godot --headless --path . -s tools/street_kit/dump.gd                       # heights, towers, people -> build/, once
blender -b -P tools/street_kit/bake.py -- piece=bimini_line samples=56      # three levels of detail, light in every corner
godot --headless --script res://tools/street_kit/pack_cli.gd -- bimini_line # -> assets/streets/bimini_line.res
godot --headless --script res://tools/way_planner/plan_ways_cli.gd -- quarters
godot --headless --script res://tools/way_planner/check_ways_cli.gd         # does anything stand in the way?
```

`samples=56` takes about 15 minutes on four cores. Less will do where less has changed:

- one house: `only=south_4` (or several, `only=south_4,hive`), half a minute each. The others keep the light they have.
- a wall, a floor, a lamp for people, a place where somebody stands: `about=1`, half a minute, no light at all.
- whether anything stands in the way: `samples=0` lights everything alike, a minute and a half.

- `kit.py`: the parts (`Kit`: house, shop, door, window, cage, pod, canopy, column, sign, bulb, steps, catwalk, wall that holds up a
  slope, hive, gutter), their materials, people. A part also says what is solid of it (`wall_at`, `floor_at`, `steps`, `fence`) and
  where somebody sells, sits, stands or comes out (`spot`). Behind a counter there has to be a room to stand in: a body in a wall is
  pushed out of it, and then nobody minds the shop.
- `bimini_line.py`: the first piece. `build()` is what the game gets, `stage()` what the picture only borrows from it: the tower,
  passers-by. X is 0 at x 322 of the game, Y is `-175.5 - z`.
- `bake.py`: every face is cut into cells of 0.45 to 0.85 m, and Cycles says how much light falls on each corner: the warm light of
  the street, the cold light of the floodlights, and how much of the sky. A face no light gets to is one nobody sees, and is left out.
- `darwins_gate.py`: five pieces, `piece=darwins_street|garden|quarry|row|sea`, one to six minutes each at `samples=20`. What stands far
  off in the rift (groups `far_*`) is cut five times as coarsely.
- `shelf.py`: `piece=shelf_south|north|gallery|rooms|square`, two to four minutes each at `samples=16`. Its line is `shelf_line.json`.
- `belt_fit.py`, `belt.py`: the belt round the island, `piece=belt_01` to `belt_19`, half a minute each at `samples=14`. The first writes
  `belt_line.json` from the heights; after it only the pieces whose nodes have moved have to be baked. A new piece has to be planned before
  `way_map.gd` names it.
- `belt_places.py`: what stands on the belt, one function for each place, on the parts of `kit.py`. `BUILT` says which stretch is whose,
  `ahead()` what else of the hill has to go. Pieces `belt_04`, `05` (wall house), `08` (theatre), `14` (pass), `17` (baths), one to three
  minutes each. A face whose corners are all covered is taken for one nobody sees: no buttress where two walls meet. A piece can name materials that stay
  all the same (`KEEP`).
- `belt_more.py`: the other six places, the same way: `MORE`, `ahead_of()`. Pieces `belt_01`, `02` (slope), `02` (rampart), `06` (heat works),
  `11` (quiet rock), `12` (terraces), `18` (slot).
- `belt_lane.py`, `belt_stops.py`: where the carriages fly round the island, both ways, and the islands they come down to. The first writes
  `belt_lane.json` in three seconds; its stops are drawn into the pieces they lie in.
- `link_fit.py`, `links.py`: the three ways from the belt into the caldera, `piece=link_n1` to `n5` (river), `w1` to `w4` (slit), `s1` to `s4`
  (stair), one to four minutes each. The first writes `link_line.json`. `Part.add` turns a thing by its volume: a skin seen from one side goes
  through `sheet()`, a block that sticks in its neighbours through `boulder()` (`belt_more.py`).
- `chutes.py`: `piece=chutes`, four minutes at `samples=12`. The first gap at the feet of the towers (`docs/tower_feet_plan.md`), all of it said in a frame of its
  own, X along the street. An arcade has to be 3 m deep: a customer has no room behind the columns of a shallower one.
- `make_grain.py`: the two pictures the shader reads instead of working out noise (`assets/textures/streets/`).

**What repeats has to be drawn once.** A part thinner than 0.07 m is not there from 28 m on, thinner than 0.26 m not from 90 m on
(`THIN`): nobody says so by hand, every primitive knows how thick it is.

## Pictures of what is not built yet

```sh
blender -b -P tools/street_kit/bimini_line.py -- cam=a w=1920 h=1080 s=80    # a, d: the approved sketches A and C
blender -b -P tools/street_kit/sketch_shelf.py -- cam=a w=1920 h=1080 s=80 paint=6
blender -b -P tools/street_kit/sketch_house.py -- s=40 q=1.35
```

- `sketch_gate.py` (`cam=garden|gate|steam|sea`, `night=1`), with its parts in `gate_kit.py`: Darwin's Gate, seven minutes a picture at `s=40`.
- `sketch_shelf.py`: 330 m of the shelf from (1111, -298) northwards. `sketch_house.py`: the house sheet of the plan.
- `island_streets.json`: the lines of the whole network, for the planner when it gets that far.
- `build/` is not kept in the repository.

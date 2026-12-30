# The belt: one street round the whole island

Status: **approved by Stan on 2026-12-29. Steps 1 to 3 stand: the ring is closed, and all ten places are there as rough volumes.** Carriages
fly round it both ways. Step 4 waits for Stan's walk. Stan wanted the island girdled, not one piece after the other out of the same houses, and sent for
references from landscape architects and futurists first.

![Map](concepts/island_streets/belt_map.jpg)
![Ten sections](concepts/island_streets/belt_cuts.jpg)
![Volumes](concepts/island_streets/belt_look.jpg)

## Why anybody lives along it

The belt is the warm pipe of the city. Water from the springs of the caldera runs round the island in a channel beside the street. Where it
runs no snow lies, there are baths, greenhouses and people who sleep near it. That is what Aogashima does with its steam already.

## What never changes

Street of 8 m at 92-102 m, the warm channel on the side of the hill, one line of light along the edge, and outside the parapet hover
carriages that stop in each of the ten places. The colour of the line says where one is.

## Ten places, each given by what is there

| | Place | From, m | What for | Why there |
|---|---|---|---|---|
| 1 | Lived-in slope | 0 | living, eating, mending | the way out of Darwin's Gate, a tower at 31 m |
| 2 | Avalanche rampart | 1000 | holds the snow, one walks on its crest | the steepest slope, up to 187 %; the north tunnel |
| 3 | Wall house | 1700 | shelters the street from the wind | north, no tower nearer than 170 m |
| 4 | Heat works | 2400 | warm the whole belt | towers at 63-90 m |
| 5 | Sunset theatre | 3100 | looking at the sunset and at each other | west, the gentlest slope; the west tunnel |
| 6 | Quiet rock | 3900 | the dead, and silence | up to 160 %, no room for houses |
| 7 | Warm terraces | 4700 | food | south, sun all day |
| 8 | The pass | 5500 | market, changing over | the road over the saddle comes down here |
| 9 | Baths | 6300 | getting warm | a level spur, morning sun |
| 10 | The slot | 7100 | tightness, night life | a tower at 29 m |

Metres run northwards from the terrace of Darwin's Gate. They are measured on `shelf` in `tools/street_kit/island_streets.json`.

## Order

1. **Done.** Close the ring: street, channel, line of light and parapet for all 7.7 km, plain, so that one can go round. 300 stretches of
   24 m in 19 pieces, never steeper than 4.5 %, `belt_fit.py`, `belt.py`, `belt_table.gd`. Frames with a name stand where a place begins.
2. **Done, rough.** The four strongest places, `belt_places.py`, each where the hill offers it (stretches of `belt_line.json`):
   - wall house, 51-79: one house of 700 m against the north wind, the street behind it under a broken glass roof, a gallery one can walk from
     end to end, five openings to the sea;
   - theatre, 112-117: 24 rows in a bay that looks west, a stage on legs over the drop, a frame round the sunset;
   - pass, 216-220: a market on a spur under a roof that spreads like a fan, three quays with hovers, a stair to where the road over the
     saddle will come down. It leaves the head of the stair to the side, or whoever runs down the hill goes down the stair in one leap;
   - baths, 262-269: four rows of pools down to the ice, people with their feet in them, a bathhouse and its chimney.
3. **Done, rough.** The other six, `belt_more.py`:
   - lived-in slope, 6-17: a terrace five metres over the street, a few houses on it, washing between them, two stalls of the street below for each
     stair up. The Shelf before it (`shelf.py`) is tight for its first 115 m under the tower and has air from there on;
   - rampart, 24-31: a dam with a path along its crest, 200 m between two stairs, snow behind it, nets in the slope above;
   - heat works, 84-90: a hall cut into the hill, four mains, a boiler to every stretch, half a roof, three chimneys that are seen from afar;
   - quiet rock, 161-168: the street goes through the rock for 190 m, open to the sea between pillars. The dead lie in its wall, a light burns for
     some. Nothing is sold there;
   - warm terraces, 184-191: three rows of glass, water falls from one to the next. One walks on the first, the upper two are to look at;
   - slot, 280-283: two rows of houses at the foot of a tower. Two of its corners come down into the lane, there it is the other wall.
4. Finish what Stan keeps after he has walked it.

## The links

Status: **rough drafts, all three can be walked.** Darwin's Gate leads into the caldera in the east; these are the other three, each a way of its own
kind. The scheme had two tunnels up at 126-190 m with hairpins on the outer slope and a road of 2.7 km over the saddle
(`island_streets_plan.md`). The belt lies as high as the bottom of the caldera, so the tunnels go straight in from it and need no hairpins.

| | Link | From | To Panama Circle | What it is |
|---|---|---|---|---|
| north | **The Warm River** | stretch 39, stop The Rampart | 1000 m | a lava tube 13 m wide with the water of the hot springs down its middle, ankle-deep, on its way to the channel of the belt. Two halls with kitchens, ledges to sleep on where the rock is warm. Then 160 m of cutting between two towers with rooms of tin on its wall, and the spring |
| west | **Last Light** | stretch 141, between the theatre and the quiet rock | 850 m | a slit 7 m wide and 14 m high, dead straight and level for 700 m. It lies on the spot where the sun goes down in the game: around 18:55 it stands in the end of it and lies along the whole floor and on plates of old brass. At its inner end a pit of twelve rows to sit on |
| south | **The Red Steps** | the stair of the market, stretch 218 | 810 m | a stair over the saddle at 239 m, under some 110 red gates, a line of red light along its rail that is seen from the ice. A tea house and a gong at the top, two smaller kitchens on the way |

- `tools/street_kit/link_fit.py` finds the lines and writes `link_line.json`, `links.py` draws them, `LinkTable` plans them. If the sun of the game ever
  sets elsewhere (`environment_lighting_system.gd`), `SUNDOWN` there turns the slit, and it has to be drawn anew.
- Where they begin the wall of the belt is open: `MOUTHS` in `belt.py`.
- Learned from: [Roden Crater](https://en.wikipedia.org/wiki/Roden_Crater), James Turrell: a tunnel of 260 m through a volcano, laid on a sunrise;
  [Fushimi Inari](https://en.wikipedia.org/wiki/Fushimi_Inari-taisha): gates up a hill of 233 m, tea houses where the path turns;
  [Raufarhólshellir](https://en.wikipedia.org/wiki/Raufarh%C3%B3lshellir): a lava tube at least 10 m high with a walk in it.

## The carriages

Two lanes outside of the parapet, nine metres apart, 7.8 km, eight carriages on each, the next one in 100 seconds, once round in 13.5 minutes.
All doors are on the right. **Clockwise** flies on the side of the sea with the hill on its right, **back** on the side of the street with the
sea on its right. So one island lies between them at every stop, and there is one rule for all eleven: over the bridge, then the far side goes
clockwise, the near side goes back. The boards over the island say so and name the next stop: pale is clockwise, blue is back, and so are the
edges of the island and the carriages themselves. Clockwise: Darwin's Gate, the slot, the baths, the pass, warm terraces, quiet rock, sunset
steps, heat works, the wall, the rampart, the shelf.

- `tools/street_kit/belt_lane.py` finds the lanes between the hill, the towers and what stands on the belt. Over a stop they are already where the
  two sides of its island are, so a carriage only goes down there: one that swung in from farther out crossed the lane of the other. With two
  numbers behind it, it says which stretches between them have room for a stop.
- `belt_stops.py` draws the islands. `BeltTable.make_airway()` makes an `Airway` of each lane, and everything else is the bus: `Dock`, fares,
  passengers, voice, a seat at the controls. After a change of the lanes: the pieces whose stops have moved, then `plan_ways_cli.gd -- quarters`.
- What they look like: `tools/coachwork/bus.py -- belt`, the body of the bus with a roof of glass over its front.

## Whom it learns from

- [BIG U](https://rebuildbydesign.org/work/funded-projects/the-big-u/), BIG and One Architecture: a belt round Manhattan in compartments, one protection, a life of its own in each.
- [Superkilen](https://www.archdaily.com/286223/superkilen-topotek-1-big-architects-superflex), Topotek 1, BIG, Superflex: one part, one colour, one use.
- [Levadas of Madeira](https://whc.unesco.org/en/tentativelists/6230/): the path goes round the mountain because the water does.
- [Trollstigen](https://www.studiomatrx.org/guides/trollstigen-visitor-route-and-platforms), Reiulf Ramstad: hide the view, open it, lead one out over the edge.
- [Siglufjörður](https://natnorth.is/cases/siglufjor%C3%B0ur-avalanche-protection), Landslag: an avalanche wall of 3 km that is a park.
- [Fermont](https://www.amusingplanet.com/2018/02/fermonts-inhabitable-wind-break.html), Desnoyers and Schoenauer after Ralph Erskine: a house of 1.3 km against the north wind.
- [Pedregulho](https://archleague.org/article/a-serpentine-science/), Affonso Reidy: a house that bends with the hill, entered by bridges on an open middle floor.
- [Planet City](https://liamyoung.org/projects/planet-city), Liam Young: heat, food and water go round; a procession that never stops.
- [Linear cities](https://www.atlasconcorde.com/en/magazine/the-line-and-the-dream-of-the-linear-city) from Chambless to Tange: they stayed on paper. So the tunnels, the pass and the stairs are short cuts.

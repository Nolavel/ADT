# The belt: one street round the whole island

Status: **approved by Stan on 2026-12-29. Steps 1 and 2 stand: the ring is closed, and four places are there as rough volumes**; the lived-in
slope has the draft of the Shelf (`island_streets_plan.md`). A carriage flies round it. The other places are not built. Stan wanted the island girdled, not one piece after the other out of the same houses, and sent for
references from landscape architects and futurists first.

![Map](concepts/island_streets/belt_map.jpg)
![Ten sections](concepts/island_streets/belt_cuts.jpg)
![Volumes](concepts/island_streets/belt_look.jpg)

## Why anybody lives along it

The belt is the warm pipe of the city. Water from the springs of the caldera runs round the island in a channel beside the street. Where it
runs no snow lies, there are baths, greenhouses and people who sleep near it. That is what Aogashima does with its steam already.

## What never changes

Street of 8 m at 92-102 m, the warm channel on the side of the hill, one line of light along the edge, and outside the parapet a hover
carriage that stops in each of the ten places. The colour of the line says where one is.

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
3. The other six. The draft on the Shelf becomes part of the lived-in slope and is thinned out.
4. Finish what Stan keeps after he has walked it.

## The carriage

One lane outside of the parapet, 7.7 km, eight carriages, the next one in 100 seconds, once round in 13.5 minutes. It goes one way, with the
hill on its right, for there its doors are: Darwin's Gate, the slot, the baths, the pass, warm terraces, quiet rock, sunset steps, heat works,
the wall, the rampart, the shelf. In the wall one gets to it through an opening of the house, over the baths and the market it flies past.

- `tools/street_kit/belt_lane.py` finds the lane between the hill, the towers and what stands on the belt, and where one can come down. With two
  numbers behind it, it says which stretches between them have room for a stop.
- `belt_stops.py` draws the platforms. `BeltTable.make_airway()` makes an `Airway` of it, and everything else is the bus: `Dock`, fares,
  passengers, voice, a seat at the controls. After a change of the lane: the pieces whose stops have moved, then `plan_ways_cli.gd -- quarters`.
- What it looks like: `tools/coachwork/bus.py -- belt`, the body of the bus with a roof of glass over its front.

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

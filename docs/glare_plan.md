# The Glare: a forest of towers, a few of them bound by horseshoes

Status: **the forest and the first horseshoe stand in `main`, the other four on the branch `four-horseshoes`, waiting for Stan.** With them the
scheme is built.

![Views](concepts/glare/glare_views.jpg)

## What Stan asked for (2026-12-31)

- **The forest.** Towers grow close together and touch nobody. Between them are the ways of the air. Each goes through all three strata. This
  is from his own sheets of the city: Doggerland is dirt and rust, the Manifold neon and trade, the Glare white and clean.
- **Bind a few towers in the Glare** after the manner of Marina Bay Sands. There it is a pool, here it is a way from tower to tower. From above
  the deck is a half circle or a horseshoe.
- **The clouds are the same smog**, only whitish in the Glare, and half transparent: one makes out the buildings below.

Thrown out on the way: houses copied from Singapore, trees at 2700 m, arches and legs of white between all towers, clouds nothing is seen through.

## The horseshoes

Found, not invented: these towers stand on an arc already, and none is moved.

| | File | Towers | Height over the Glare | Width | Stop of the tube |
|---|---|---|---|---|---|
| Crown, round Maruyama | `glare_crown` | `cty_001 002 003 004 005` | 0 | 21 m | CROWN |
| North Arc, ends in a needle | `glare_north` | `cty_176 110 041 029` | +30 | 25 m | NORTH ARC |
| West Arc, blunt ends | `glare_west` | `cty_036 160 133 022` | +96 | 30 m | WEST ARC |
| South Ring | `glare_south` | `cty_016 034 149 035` | +44 | 20 m | SOUTH RING |
| East Arc | `glare_east` | `cty_260 033 032 166` | -28 | 23 m | EAST ARC |

Stan's corrections to the first go, 2026-12-31: all at one height, form and size, empty and dull, the towers and how they are tied to it. **And: where
the ends nearly meet, why not a closed circle?** So the southern one is a ring. In the others the gap between the towers is wide, there one flies in.

- **Every one hangs at its own height** (`WorldSystems.HANGING_DECKS`). They stand 270 to 330 m apart, too far for a bridge: the tube of the Glare climbs
  from one to the next, 12 to 36 seconds.
- **On the deck** (`HorseshoePlan`, `HorseshoeBuilder`): halls of glass on floors along the outer side, balconies with benches over what it embraces, people at both.
- **At the towers** a roof on ribs reaches over the deck to the wall, a gate of light goes up over every door that looks at it, and closed bridges run
  from tower to tower 36 and 52 m over the heads.
- **What a horseshoe embraces stays empty**: five towers that had grown there or in a mouth went back under the clouds.

A deck widens where it goes round a tower and ends in two points over nothing. A strip of glass runs down its middle: the
city is under one's feet. A door at every tower, lamps, seats. No trees.

## The towers

Steps, piers all the way up, a terrace at every step, small towers on the corners, a mast. Dark and raw below, painted by the works in the middle,
white from 2500 m. In the sketch 135 of 321 reach the level of the decks, as against 5 bodies now: all the tall ones of the centre and about a third of the rest.

**In the game** (`GrowthPlanner`, `GrowthShape`): 139 towers have gone on **over their old roof**, 90 of them into the Glare, and 16 more that the horseshoes bind;
49 end high in the Manifold, 145 stay in the soot. Every age built on the shoulders of the one before, so nothing below an old roof has
changed: no deck, tube, opening or lane had to be planned anew. Five shapes. 48 have a way through, 17 m wide: 37
part in two, with bridges from half to half, 11 have a window 38 m high. 114 of 321 towers now stand in the Glare.

## The smog

White between 2330 and 2650 m, brown between 820 and 1080 m, torn, no solid sheet. Straight down one sees the neon of the Manifold and the fires of
Doggerland, towards the horizon it closes. In the game: two sheets at 2440 and 2585 m (`strata_fog_deck.gdshader`, `thinnest`), and a haze that
grows with the depth (`EnvironmentLightingSystem._lay_lids()`, `WHITE_LID`).

## Open

- What it costs to draw on a real card. Stan has to measure.
- Who may come up: Stan decides.

## Order

1. [x] The Crown: the horseshoe round Maruyama instead of the ring road, its five towers in the new dress, the thin smog under it. How it
   is made: `docs/architecture/transit.md`. The third tower ended below the clouds and goes 150 m on. The mouth looks north-east, along the Axis.
2. [x] The forest: towers of the whole city go on over their old roofs.
3. [x] The other four horseshoes, joined by the tube. No lane of the arteries had to move.

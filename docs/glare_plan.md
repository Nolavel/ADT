# The Glare: a forest of towers, a few of them bound by horseshoes

Status: **the first horseshoe stands in the game** (Stan's yes: 2026-12-31), **the forest on the branch `tower-forest`, waiting for Stan.** The other
horseshoes are a scheme.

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

| | Towers | Radius | Deck over `Y 2697.5` |
|---|---|---|---|
| Crown, round Maruyama | `cty_001 002 003 004 005` | 171 m | 0, takes the place of the ring road |
| South-east | `cty_035 149 034 016` | 96 m | +44 |
| East | `cty_166 032 033 260` | 117 m | -6 |
| West | `cty_022 133 160 036` | 145 m | +96 |
| North | `cty_029 041 110 176` | 146 m | +30 |

A deck is 25 to 30 m wide, widens where it goes round a tower, and ends in two points over nothing. A strip of glass runs down its middle: the
city is under one's feet. A porch and a door at every tower, lamps, seats. No trees, no counters.
`cty_073` stands under the northern one and has to stay as low as it is.

## The towers

Steps, piers all the way up, a terrace at every step, small towers on the corners, a mast. Dark and raw below, painted by the works in the middle,
white from 2500 m. In the sketch 135 of 321 reach the level of the decks, as against 5 bodies now: all the tall ones of the centre and about a third of the rest.

**In the game** (`GrowthPlanner`, `GrowthShape`): 157 towers have gone on **over their old roof**, 108 of them into the Glare, where 116 of 321 now
stand; 49 end high in the Manifold, 145 stay in the soot. Every age built on the shoulders of the one before, so nothing below an old roof has
changed: no deck, tube, opening or lane had to be planned anew. Five shapes. Half of those in the Glare have a way through, 17 m wide: 38
part in two, with bridges from half to half, 13 have a window 38 m high. The towers of the horseshoes to come are high enough and plain where the deck will go round them.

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
3. [ ] The other four horseshoes, the lanes through them.

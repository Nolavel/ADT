# Three strata: a city one can read by its height

Status: **the first step stands as a draft on the branch `three-strata` and waits for Stan.** The rest is a proposal.

Stan, 2026-12-31: society in Blackrock is segregated over three districts, one over the other. It has been meant so from the start and
does not show. Doggerland is the dump, made habitable, smog, cold, breath, people keeping warm. The Manifold is working people and
bustle, where the law works differently. The Glare is white and civil. Fog between them and the grading of the camera have to say where
one is. **Nobody in the game explains it:** it is the inner history of the city.

![The city before and now](concepts/strata/strata_city.jpg)
![Three districts](concepts/strata/strata_three.jpg)
![Section and history](concepts/strata/strata_section.jpg)

## Why it did not show

- What a tower looked like was decided by a random number and its place on the map, never by height: from the ice to 3700 m one wall.
- Each stratum had a look of its own **by day only**. In the evening and at night the whole city shared one.
- The fog between the strata was half transparent, and none of it hid anything.
- Decks and railings were the same everywhere.

## The history: the city fled upwards

One sentence carries all of it: **the smoke rose, and whoever could moved out of it.**

| Age | Height | Who built, and how | What it is now |
|---|---|---|---|
| The first | to 1000 m | raw concrete, heavy, for everybody | nobody counts who lives there. Soot, sheets of tin over what fell off |
| The second | 1000 to 2500 m | works, painted steel, every works in its colour | shifts, noise, trade; the law is that of the works |
| The third | over 2500 m | white panels, washed every night | clerks, quiet, everything recorded |

The heights that stand already tell it, nothing has to be moved: **141 towers end below the smog, 161 in the Manifold, 14 reach the
Glare** (by the level of their tops; five special ones, Maruyama among them, are not counted; since the forest of `docs/glare_plan.md` it is
145, 60 and 116 of all). A tower that ends in the soot is a family that never got out.

## What was learnt elsewhere

- [Stephen Graham, *Vertical*](https://www.versobooks.com/blogs/news/2995-elite-takeovers-of-the-vertical-city): cities are segregated by height, "class war from above"; before the lift the upper floors were for the
  poor. **The lift turned it over: where one changes the level, the city decides who may.** So the four shafts are its borders.
- [Ulaanbaatar](https://www.npr.org/2019/07/30/727688757/mongolias-capital-banned-coal-to-fix-its-pollution-problem-will-it-work): the coldest capital burns coal to keep warm, the cold lies under a warm lid, and the smoke cannot get out. From above it
  looks like a low cloud, from below there is no sky. **That is Doggerland: they make the smog themselves, by not freezing.**
- [*Arcane*](https://vfxvoice.com/riot-games-and-fortiche-get-revolutionary-with-arcane-season-2): the rich city was designed first, the poor one as its dark mirror out of the same things, and both got a history in
  their walls. Symmetry above, asymmetry and mended things below.
- [*Cities Without Ground*](https://www.metalocus.es/en/news/cities-without-ground-a-hong-kong-guidebook) (Hong Kong): where there is no ground, temperature, smell, noise and damp are the walls between places.
- [Liam Young, *Planet City*](https://www.archdaily.com/985405/planet-city-using-imaginary-worlds-as-sustainable-models-to-tackle-climate-change): the new city is mined from the old one. Up there it is new, down here it is the same thing for the third time.

## How one knows where one is

| | Doggerland | Manifold | Glare |
|---|---|---|---|
| Sky | none, brown soot | grey ceiling, light through it | deep blue, a sea of cloud below |
| Colour | soot, rust, sodium | steel, works colours, yellow marks | white, pale blue |
| Walls | raw, black towards the smog, mended | painted in bands | panels, thin joints |
| Light at night | few windows, orange | full, warm and green | cold white |
| Air (proposed) | breath, stoves, ash, drips | steam, sparks, fans | nothing, still |
| Sound (stands) | weight, wind | rails, crowd | high, quiet |
| People (stands) | vagrants, thugs | commuters | clerks |

## Order

1. [x] Draft: walls by height, a lid on every stratum, a look for each by day and night, decks and railings.
2. [x] Draft: **Doggerland, cold and warmth**: breath, barrels with a fire people stand round, smoke off the roofs, a body that gets cold
   (`docs/architecture/needs.md`, Warmth). The dump: the Chutes (`tower_feet_plan.md`). Open: fires on the decks over the ice, ash, clothes for the cold.
3. [ ] **The four shafts as borders**: going up through the smog is an event, and somebody looks at who comes.
4. [ ] **The Manifold**: works that show what they make, shifts that change by the clock.
5. [ ] **The Glare**: empty white squares, gardens under glass, no counters in the open. Scheme: `glare_plan.md`.
6. [ ] Towers by their fate: the ones that ended in the soot get a dead crown, the ones that went on a seam where the next age began.

## How it is made

- `vfx/shaders/tower_facade.gdshader`, `stratum()` and `dressed()`: what a wall wears, by its height in the world. No new mesh, no texture.
- `EnvironmentLightingSystem._lay_lids()`: the fog of the engine that knows heights. From Doggerland it swallows what goes up, from
  above what lies below. The numbers of the air are in `data/environment/lighting_*.tres`.
- `tools/lut_kit/make_strata_luts.py` writes the six looks to `assets/luts/`.
- `DeckBuilder.Paint` and `way.gdshader`: railings, doors and floors.
- `WorldSystems.STRATUM_*_TOP` are the borders. The shaders repeat the numbers.

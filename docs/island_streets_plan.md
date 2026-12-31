# The streets of the island

Status: **approved by Stan on 2026-12-26, the first piece stands** (`bimini_line`, see *The first piece*). The rest of the
network is a scheme. An earlier attempt on the branch `walking-arteries` was stopped: it looked cheap, it led to the houses on the
ice, and it had been built before anybody had looked at references.

Names by Stan: **Panama Circle** is the ring round Maruyama, the **Bimini Line** one of the main streets of the city, **Darwin's Gate**
the eastern tunnel.

What he asked for: walking arteries that join or go through a tunnel into the caldera; tightness right up to the towers;
the relief, not the houses on the ice; ditches; many references, Blade Runner 1982 among them, then a scheme.

## The three pictures it aims at

Sketches in Blender in the measures below, with the people of the game. **A** and **C** are the first piece, **B** the outer slope, on
the real heights of the island and with the real towers on the ice.

![A: the slot at the foot of a tower](concepts/island_streets/sketch_a_slot.jpg)
![B: the shelf on the outer slope](concepts/island_streets/sketch_b_shelf.jpg)
![C: low houses against the wall of the tower](concepts/island_streets/sketch_c_tower_foot.jpg)

Colour and form come from the concepts of Lower Doggerland (`doggerland_lower_district_plan.md`): black rock, grey-green concrete, rust,
sodium light. From Blade Runner come density, the lit foot of the street under a dark top, and columns under everything.

## The network: on land only

![Map](concepts/island_streets/scheme_1_network.jpg)

| Street | Length | Where |
|---|---|---|
| Panama Circle | 2.3 km | the ring round Maruyama, 103–130 m. The path is there |
| Bimini Line | 0.2 km | from the ring to Darwin's Gate, 110–118 m. Its first 130 m stand |
| Under the wall | 3.4 km | at the foot of the caldera wall, 109–136 m. Low houses against the towers there: `tower_feet_plan.md` |
| Shelf | 7.7 km | the outer slope, keeps to 88–104 m, 8 % at most. Its first 500 m stand as a draft |
| Tunnels | 3 | east, Darwin's Gate, 650 m; west and north stand as drafts and begin at the belt (`island_belt_plan.md`, *The links*) |
| Pass | 0.8 km | over the lowest saddle, 239 m, a stair instead of the road of 2.7 km (the same place) |
| Stairs | 152 | down the fall line, every 80–130 m |

The lines are data: `tools/street_kit/island_streets.json`.

## The slope across a street picks its profile

| Slope | Profile | Length | What it is |
|---|---|---|---|
| to 16 % | slot | 2.7 km | two rows of houses, arcades, the backs of one row against a tower |
| 16–62 % | shelf | 5.5 km | a wall up to 8 m with houses on it, a gutter at its foot, houses on legs over the drop |
| over 62 % | gallery | 6.8 km | cut into the rock behind columns, the houses are its roof |

![The slot in section](concepts/island_streets/scheme_2_slot.jpg)
![Shelf and gallery in section](concepts/island_streets/scheme_3_shelf_gallery.jpg)

- **Slot**, 33 m from the wall of the market to the tower: lane 1.8, house 8.5, arcade 3, street 9.7, arcade 3, house 7. Columns every
  5.5–7 m. A second walk over the canopies, on the level of the second floors (7 m), a bridge every 15–25 m. A drain one can go
  down into is still missing.
- **Water** has its own way everywhere: roof, downpipe, holes in the wall, gutter 0.9 m, culvert under the street, stepped channel.
- **Nobody sees further than 60 m** along the middle of a street: two bends, and houses that step out by 2.6 m.

## What the slope wears

![Steepness and dress](concepts/island_streets/scheme_4_slope.jpg)

Only 6 % of the land is flatter than 16 %, and 78 % is steeper than 35 %. The steepness decides: yard, step, shelf, gallery, bare rock.
Rock, ice and stains are the terrain's material, all over the island. Walls, lattices and houses stand only within 40 m of a street,
which is 22 % of the land.

## The house

![Three layers and five kinds](concepts/island_streets/scheme_5_house.jpg)

1. **Box**: an old house, arcade, windows 0.26 m deep, a band at every floor.
2. **Guts**: pipes of 0.7, 0.35 and 0.15 m, coolers, wires. They stand 0.6–1.2 m off the wall.
3. **Life**: cages, tin rooms on brackets, a lit canopy, one big sign to 12–15 m of front, cells on the roof, crates.

About 25 parts. The scheme wanted them laid out as `MultiMesh`. They are not: a house is one mesh with its light in it, made of
those parts in Blender (`tools/street_kit/README.md`). That costs one draw call instead of twenty-five, and no light the frame could
pay for looks like the baked one. In the game a house has about 25,000 triangles up to 28 m, 5,000 up to 90 m and 2,000 beyond.

## The first piece

![Plan](concepts/island_streets/scheme_6_first_piece.jpg)

From Panama Circle over a causeway of 29 m through a gate to a small square, and from there 90 m of slot: x 279–412, z −193 to −160,
street at y 110. Three straights, shifted by 9 m between the first and the last. The kitchen in the dead machine, the steps to the
market, the house that steps out, the arcade nailed to the tower, the house over the street. Behind the northern row a lane, a wall
that holds up the slope of the market, and rooms of tin stacked against it. Over the canopies the second walk, up from the square and
from the yard at the market steps, with two bridges. In the east it goes on to Darwin's Gate. Beside that steps
lead down to the hollow and on to the swale of Lower Doggerland, so that nobody has to turn round.

Drawing: `tools/street_kit/bimini_line.py`. Where it lies: `tools/way_planner/bimini_line_table.gd`. What the game makes of it:
`docs/architecture/transit.md`, *Streets*.

## Darwin's Gate: a draft

Status: **all of it can be walked in the game since 2026-12-29, as a rough draft.** Form, light, passage and people are there; the
reliefs, the houses of the row, the green and the outside of the mountain are coarse. Stan walks it, and only what he keeps is finished.
From the terrace the Shelf goes on. Drawing: `tools/street_kit/darwins_gate.py`, place: `tools/way_planner/darwins_gate_table.gd`. It takes the place of the gallery on
`walking-arteries`. The picture it goes back to is Stan's: a triangular gallery by the concept artist Chris Falkenberg, leaning pillars
on one side, a carved wall on the other, sun in stripes, violet flowers.

![The garden](concepts/island_streets/sketch_e_garden.jpg)
![The garden by night](concepts/island_streets/sketch_e_garden_night.jpg)
![The gate at the end of the Bimini Line](concepts/island_streets/sketch_d_gate.jpg)
![The quarry in the middle](concepts/island_streets/sketch_f_quarry.jpg)
![The way out over the ice](concepts/island_streets/sketch_g_sea.jpg)

![Along it](concepts/island_streets/scheme_8_gate_along.jpg)
![Across it](concepts/island_streets/scheme_9_gate_across.jpg)

655 m from (508, 118, -170) to (1159.5, 100, -132), on the real profile of the mountain, with up to 220 m of rock over it.

| Part | Length | What it is |
|---|---|---|
| Street | 96 m | the second piece of the Bimini Line, 8 % up to the gate, between two towers |
| Garden | 200 m | open to a rift in the north, sun in stripes, saffron, reliefs |
| Dark row | 100 m | light only from shops in the wall |
| Quarry | 52 m | a hall of 38 x 25 m, hot springs, a kitchen over the vents, rooms on a second walk, one beam down a shaft |
| Lived-in row | 279 m | houses between the fins, from the parts of the Bimini Line |
| Sea | 55 m | the last bays stand free over the drop, a terrace, the shelf goes on from there |

- **Section**: 10 m of floor, 21 m high, a fin of 3.1 m every 9 m, a rift of 19 m beside it.
- **The light is brought.** Mirrors on masts on the crest catch the sun, one on the lip of the rift drops it, one in every bay lays it on
  the floor at some 44 degrees. Straight from the crest it does not get there, the slope is in the way: checked on the heights of the game.
  It always falls at the same angle, so its shadows can be baked. A board says when it shines.
- **By night** grow lights over the beds, lamps under the bench, a cold beam from the floodlights of the city.
- **Stone**: volcanic tuff with the marks of the saw. In the reliefs walk the people of the game, over them Darwin's finches, whose beaks
  change from one to the next.
- **Water** of the rift runs along the beds and on into the gutters of the Bimini Line.
- **Order**: the street, the gate and the garden first, then the quarry, then the lived-in row and the sea.

What the sketches have and the game will not: haze worked out as a volume, thousands of leaves one by one. In the game the shafts of light
are cheap cards, the green is instanced, the reliefs are baked. What the draft costs on a real card is not measured.

From the world: the [mirrors of Rjukan](https://visitrjukan.com/en/p/the-giant-sun-mirrors-in-rjukan/) (3 of 17 m2 light 600 m2), the
[quarry of Oya](https://www.japan-guide.com/e/e3862.html), the [cut walls of Nokogiriyama](https://nokogiriyama.jp/viewpoint/wall-of-laputa/),
the [lava tube of Jameos del Agua](https://cactlanzarote.com/en/visit/jameos-del-agua), and Aogashima itself: its
[steam vents and kettles](https://www.tokyo-islands.com/island/321/) and its [nest fern](https://tokyogrown.jp/node/572164).
Drawing: `tools/street_kit/sketch_gate.py`, parts in `gate_kit.py`.

## The Shelf: a draft of its first 500 m

Status: **can be walked in the game since 2026-12-29, a rough draft after sketch B.** Twenty-one straight stretches from the terrace (1177, -148) to
(975, -599), street at 98–101 m, five or six steps where the height changes. On the left a wall with a gutter at its foot; on it, at 106 m,
a walk. On the right the parapet of the belt with its line of light, and the drop. Five stairs join street and walk.

**Tight under the tower, air after it** (thinned out on 2026-12-30; `TIGHT`, `HOUSES`, `ON_ROOF`, `DOWN` in the drawing). For the first five stretches houses
stand wall to wall on the wall, a hive of tin rooms where the tower is close behind, two houses on legs over the drop. From there on one house at a
time, and yards between them: washing, fish on racks, a bench that looks at the ice. One more house over the drop, at 390 m. From 240 to 360 m, where
the hill is steepest, the second profile: the street goes under a roof on columns, shops in the rock; a house stands on each end of the roof, between
them it is a terrace; halfway it is open to the sky. On the hill above there are five hamlets of six rooms where 170 rooms lay about. At 460 m a square of 20 x 12 m out over the drop. At the
north end a wall with a gate: there a spur of the hill is in the way.

Not there yet: ditches down the slope.
Drawing: `tools/street_kit/shelf.py`; where it runs and how high: `shelf_line.json`, which `tools/way_planner/shelf_table.gd` reads as well.

## The order, and when a piece is done

![Order](concepts/island_streets/scheme_7_order.jpg)

Parts, first piece, comparison with Stan, rock and 240 m of the shelf (sketch B), then on along the map, piece by piece. A piece is done when

- a frame of the game from the same spot and at the same hour stands beside its sketch, and Stan says so;
- on a street 20–24 % of the frame holds detail. Stray has 22, Cyberpunk 20, Blade Runner 31, the concepts of Lower Doggerland 22–25,
  sketches A and C 21–22; our street had 17 on 26.12. Not more than that: the art bible wants large masses. A view over the open slope
  is half sky, there the sketch itself is the yardstick (B: 16). The measure: share of pixels where brightness jumps by more than 16 %,
  at a width of 480, after a blur that takes film grain out;
- nobody sees further than 60 m along the street;
- a bot walks the street, the lane, the second walk and the stairs;
- the frame costs no more than the heaviest place of the game does now (`render_probe`).

**What the sketches had and the game has not.** They are drawn by Cycles. The light of everything that stands still the game has from
Cycles as well, baked into the corners of the meshes, dark corners included. Wet stone mirrors canopies, signs and shops, not people.
The tones of the night are matched to the sketches (`street.cube`). What a frame costs only Stan's graphics card can say:
`frame_cost_cli.gd -- bimini`.

## What stays, what is made anew, what is not touched

- **Stays**: `GroundOpenings` (how a street sits in the ground), the tunnel, the planner and `check_ways_cli.gd`, stalls, people, sound,
  prices. `StreetBed` and `StreetBuilder` wait on `walking-arteries` for the streets that need them.
- **Made anew**: the houses of the Narrows, the paving with its pale line, the smooth green slope.
- **Dropped**: the way from the tunnel down to the ice (`cold_stairs_table.gd`).
- **Not touched**: the ice, the decks, the houses on the ice, the north hub (Kits 07–09). A street only comes up to it.

## Measured, or chosen

Measured: 12.5 m between the arcades, 5.5–7 m between columns and no straight view beyond 70 m on the plan of the Blade Runner street;
15–20 % and seven turns in 450 m on the old road into the caldera of Aogashima; lanes of 1–2 m and 10–14 storeys in Kowloon; one weep
hole of 7.5 cm to 3 m² of wall by the Japanese rule. Everything else is chosen, for walking instead of driving.

## References

Films, games and other people's photographs are linked and never stored here. The plan of the Blade Runner street is by David Luque,
CC BY-SA 2.0. Texts: *American Cinematographer* July 1982 (Scott, Mead, Cronenweth), *Cinefantastique* July–August 1982, the
Geotechnical Engineering Office of Hong Kong on looking after slopes, yamaiga.com on the roads of Aogashima.

### Blade Runner

1. [Blade Runner Streets by Syd Mead, 1981 (3840x2160) : r/wallpapers](https://www.reddit.com/r/wallpapers/comments/jqg6rh/blade_runner_streets_by_syd_mead_1981_3840x2160/)
2. [Blade Runner (1982) concept art by Syd Mead : r/Cyberpunk](https://www.reddit.com/r/Cyberpunk/comments/vx7r82/blade_runner_1982_concept_art_by_syd_mead/)
3. [On this day in 1982, Blade Runner was released. To honour one of the most influential cine](https://www.reddit.com/r/bladerunner/comments/1dopcd7/on_this_day_in_1982_blade_runner_was_released_to/)
4. [Syd Mead. Blade Runner Concept Art / Doctor Ojiplático](https://www.doctorojiplatico.com/2013/07/syd-mead-blade-runner-concept-art.html)
5. [File:Blade Runner - Ridleyville Map - Version in English.png - Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Blade_Runner_-_Ridleyville_Map_-_Version_in_English.png)
6. [Blade Runner City Street in the Rain / Бегущий по лезвию, Shadowrun, Нуар](https://ru.pinterest.com/pin/blade-runner--488359153344475831/)
7. [Lego Blade Runner: Animoid Fish Stall : r/bladerunner](https://www.reddit.com/r/bladerunner/comments/1hcvvap/lego_blade_runner_animoid_fish_stall/)

### A city on a slope

1. [I knew Chongqing was hilly, but I wasnt prepared for how vertical it feels : r/travelchina](https://www.reddit.com/r/travelchina/comments/1wc6s1k/i_knew_chongqing_was_hilly_but_i_wasnt_prepared/)
2. [LADDER STREETS PART 1: COLLECTIVE MEMORY, Central & Sheung Wan (中上環), Hong Kong – Blue Lap](https://bluelapisroad.wordpress.com/2021/01/19/ladder-streets-part-1-collective-memory-central-sheung-wan-%E4%B8%AD%E4%B8%8A%E7%92%B0-hong-kong/)
3. [Po Hing Fong – Blue Lapis Road](https://bluelapisroad.wordpress.com/tag/po-hing-fong/)
4. [Lucadea.com - San Gerolamo Lane in Genoa](https://www.lucadea.com/en/2026/06/26/san-gerolamo-climb-in-genoa/)
5. [Steps in Light and Shade', Hong Kong, 1950/60s by Fan Ho / Ocula](https://ocula.com/art-galleries/blue-lotus-gallery/artworks/fan-ho/steps-in-light-and-shade-hong-kong/)
6. [Six mountain cities, six types of three-dimensional urban ...](https://us.trip.com/moments/detail/chongqing-158-153308338/)
7. [山さ行がねが】道路レポート 東京都道236号青ヶ島循環線 平成流し坂トンネル旧道](https://yamaiga.com/road/tpr236_nagashi/main2.html)
8. [山さ行がねが】道路レポート 東京都道236号青ヶ島循環線 平成流し坂トンネル旧道](https://yamaiga.com/road/tpr236_nagashi/main3.html)
9. [architecture – Annie Bananie en Europe](https://bananie.wordpress.com/tag/architecture/)

### Walls and ditches

1. [Geek's Alert - Civil Engineering Practices in Hong Kong](https://trevallog.com/geeks-alert-civil-engineering-practices-in-hong-kong/)
2. [令和4年度急傾斜公共 第 A06－58分0002号 辻原５地区急傾斜地崩壊対策工事 – 北村組](https://www.kitamuragumi.co.jp/site/performance/civil/3277/)
3. [長崎県の法面工事｜五島市の施工事例｜小田工業](https://odakogyo.jp/area-nagasaki.html)
4. [Safe Slopes Save Lives" in Hong Kong - Checkerboard Hill](https://www.checkerboardhill.com/2010/12/safe-slopes-save-lives-in-hong-kong/)
5. [山さ行がねが】道路レポート 東京都道236号青ヶ島循環線 平成流し坂トンネル旧道](https://yamaiga.com/road/tpr236_nagashi/main2.html)
6. [姫幸の港 急傾斜地崩壊対策工事（擁壁工）（その２） / 株式会社鼎建設](https://k-kanae.co.jp/article_detail/engineering_02)
7. [側溝付擁壁 / 法止側溝 切土タイプ / 藤林コンクリート工業株式会社](https://www.fujibayashi-c.co.jp/products/n-sokkou-k/)
8. [青ヶ島 三宝港と還住丸 - 青ヶ島 観光 / トラベル - (ありの木)](https://www.arinoki.com/travel/aogashima/page07.shtml)
9. [青ヶ島・八丈島旅行記 May.2019 三日目 ～ 池之沢地区散策・旧道流し坂・地熱釜・三宝港 ～ - Margatroid's blog](https://margatroid.hatenadiary.jp/entry/20190525/1558787520)

### The house and its layers

1. [GIRARD, Greg and Ian Lambot. City of Darkness: Life in Kowloon Walled City. - Cult Jones](https://www.cultjones.com/product/girard-greg-and-ian-lambot-city-of-darkness-life-in-kowloon-walled-city/)
2. [HKFP Lens: Hong Kong's notorious Kowloon Walled City revealed](https://hongkongfp.com/2024/10/11/hkfp-lens-hong-kongs-notorious-kowloon-walled-city-revealed-in-new-photo-exhibition/)
3. [Harrison Ford Archives – Silver Screen Modes by Christian Esquevin](https://silverscreenmodes.com/tag/harrison-ford/)
4. [Exterior of Centre Pompidou · Free Stock Photo](https://www.pexels.com/photo/exterior-of-centre-pompidou-15785071/)
5. [274 back alley hong kong Images & Stock Photos / Dreamstime](https://www.dreamstime.com/photos-images/back-alley-hong-kong.html)
6. [GHOST IN THE SHELL - Cut n° 334 - Fine Art Print](https://www.liberdistri.com/en/fine-art-prints/1275-ghost-in-the-shell-cut-n-334-fine-art-print.html)
7. [Centre Pompidou — Renzo Piano + Richard Rogers - Nils Koenning Photo / Work](https://nilskoenning.com/architecture/centre-pompidou-renzo-piano-richard-rogers/)
8. [On the Highways and Skyways of the Future with SYD MEAD - VFX VoiceVFX ...](https://vfxvoice.com/on-the-highways-and-skyways-of-the-future-with-syd-mead/)
9. [The Long Tomorrow by Moebius - Blade Runner's visual inspiration : r/bladerunner](https://www.reddit.com/r/bladerunner/comments/awuh63/the_long_tomorrow_by_moebius_blade_runners_visual/)
10. [Dense urban alleyway with pipes and air conditioners on buildings - Free Photo on Unsplash](https://unsplash.com/photos/dense-urban-alleyway-with-pipes-and-air-conditioners-on-buildings-ydfAccaAIjQ)

### Tight places

1. [Kowloon Walled City—Alley View #2 (1990, printed 2015) - Greg Girard / Objects / M+ Museum](https://www.mplus.org.hk/en/collection/objects/kowloon-walled-cityalley-view-2-20181/)
2. [Omoide Yokocho in Tokyo - Atlas Obscura](https://www.atlasobscura.com/places/omoide-yokocho)
3. [50+ Narrow Dark Alley In Kowloon Hong Kong Stock Photos and Royalty-Free Pictures - iStock](https://www.istockphoto.com/photos/narrow-dark-alley-in-kowloon-hong-kong)
4. [Timigi.com - The Walled City of Kowloon](https://timigi.com/Stuff/Archive/kowloon/kowloon.html)
5. [This East Village tenement is all that's left of a row of colorful shops made famous by a ](https://ephemeralnewyork.wordpress.com/2024/12/30/this-east-village-tenement-is-all-thats-left-of-a-row-of-colorful-shops-made-famous-by-a-1937-photo/)
6. [Saw a diagram of the Kowloon walled city here, decided to share a real-life photo. : r/int](https://www.reddit.com/r/interestingasfuck/comments/lasxpx/saw_a_diagram_of_the_kowloon_walled_city_here/)
7. [If these walls could talk: Kowloon Walled City captured by ...](https://www.tatlerasia.com/lifestyle/arts/kowloon-walled-city-photography-ian-lambot-greg-girards)
8. [All sizes](https://www.pinterest.com/pin/back-alley-hong-kong--91549804904132496/)
9. [Night View of the Yuraku Concourse Underpass Under the Railway Line of ...](https://www.dreamstime.com/tokyo-japan-august-night-view-yuraku-concourse-underpass-under-railway-line-station-yurakucho-japanese-noodle-image157134168)
10. [Omoide Yokocho vs Golden Gai: Which Shinjuku Alley to Visit?](https://omoideyokocho.com/omoide-yokocho-vs-golden-gai/)

### Games and animation

1. [What is the art style in stray called : r/stray](https://www.reddit.com/r/stray/comments/xk6u5g/what_is_the_art_style_in_stray_called/)
2. [Stray for PlayStation 5 stars an adorable cat lost in a world full of robots](https://www.polygon.com/21288352/stray-blue12-hk-project-playstation-ps5-sony-event/)
3. [ArtStation - Cyberpunk 2077 Lighting - Kabuki](https://www.artstation.com/artwork/L3BGDA)
4. [Morning in Kabuki Art - Cyberpunk 2077 Art Gallery](https://www.pinterest.com/pin/morning-in-kabuki-art-cyberpunk-2077-art-gallery--145170787977107319/)
5. [Kabuki district by Kacper Niepokólczycki (Lead Environment Artist at CDPR) : r/LowSodiumCy](https://www.reddit.com/r/LowSodiumCyberpunk/comments/p2gz3b/kabuki_district_by_kacper_niepok%C3%B3lczycki_lead/)
6. [Stray's Little Worlds Are The Best Part Of The Game - Kotaku](https://kotaku.com/stray-cat-slums-midtown-city-world-ps5-pc-architecture-1849330805)
7. [GHOST IN THE SHELL - Cut n° 341 - High quality poster](https://www.liberdistri.com/en/fine-art-prints/1170-ghost-in-the-shell-cut-n-341-high-quality-poster.html)
8. [Ghost in the Shell (1995) - Cinematic Stills, Visual Inspiration, Visual References & Mood](https://genery.io/title/ghost-in-the-shell-1995)
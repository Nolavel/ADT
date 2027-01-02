# Needs

What the body asks for, and where one gets it. Why there are any: `docs/core_loop.md` §1 and §3. The
design rule is there too: the body speaks up at a threshold, it does not tick, and it never hands out
a task.

## The body (`NeedsComponent`, a child of the player)

- **Three needs, food, sleep and warmth, in hours of the city.** Each has three bands: fine, wanting, failing.
  Hunger speaks up after 5 hours and gives way after 13, want of sleep after 16 and 30. How long an hour is: `docs/architecture/time.md`.
- A game begins 4 hours after the last meal, so **the first need is felt after five minutes**
  (`core_loop.md` §11, minute 5).
- **What it costs is stamina**: three quarters of the ceiling while something is wanting, less than
  half while it is failing. All of them are not worse than the worst of them, and `player.gd` takes the
  lower of this and what health leaves. Nobody dies of hunger.
- It says so once, as a word (`player_hungry`, `player_tired`, `player_cold`), and with three small gauges under the
  health (`NeedsReadout`) that go away again. They stay only while something is failing. `X` shows them.
- **The picture answers too** (`GrainEffect`): sleep exhaustion contracts the film-grain vignette inward and darkens the corners, cold in Doggerland raises a pale frost-ash rim, and hits, bleeding, or nerves pulse the grain in step with `DamageVignette`.
- Saved with the player (`PlayerPersistenceSystem`), and so is health now.

## Warmth (`Warmth`, `Brazier`)

- **Only Doggerland is cold.** An hour out there counts as one, in the Manifold as a third, in the Glare as none: up there the air is
  heated (`docs/three_strata_plan.md`). The body speaks up after 2 hours, some ten minutes, and gives way after 4.5.
- **Whoever stands by a fire gets it back** ten times as fast: a quarter of an hour for a whole evening. In a cabin or a carriage three times
  as fast. A meal is worth half an hour, a night all of it.
- What gives warmth is a `Node3D` in the group `Warmth.GROUP` that says how far (meta `Warmth.REACH`). Today that is the `Brazier`, a
  barrel with a fire: `QuarterPlanner.add_fire()` puts one down, with places round it for people. They stand there, or sit on their heels.
- **Where it is cold one sees breath** (`BreathSystem`): everybody within 16 m and the player, faster when running. One MultiMesh, a
  breath is written once and hangs where it was let out.
- **`RoofSmoke`**: every other tower that ends below the smog burns something on its roof. That is what the smog is made of.

## Food (`Stall`, `StallCrowd`)

- **A counter with its back to a railing, or beside the path in the caldera.** 154 of them.
  `DeckPlanner` and `WayPlanner` put them where people arrive first and then along the ways, with room
  to walk past, clear of docks, doors, lifts, stops and lamps (`DeckPlates.stalls`). `WayChecker` looks
  whether anything stands in the room to eat.
- At the left end something reads eyes, the bowl at the right one takes a coupon, below the clouds.
  One chooses by where one stands (`docs/architecture/money.md`).
- **The cook is somebody** (`data/npc_archetypes/cook.tres`), with the till in their pocket. While they
  are on the floor, or have run, the pots are nobody's: one helps oneself, and whoever sees it has seen
  a theft. They come back.
- Passers-by turn off, wait for their turn, eat on their feet or on their heels beside it and walk on.
  How many goes by `CityRhythm.meals`.

## Sleep (`LodgingRoom`)

- A night costs 10, however long. **Whoever has not got it sleeps all the same and owes it**: this is
  where a game is saved, nobody is turned away. The debt is felt at the next gate.
- An hour asleep takes back more than two awake, and half an hour's hunger goes on. It heals 6. With an
  open wound or a broken bone it only gets one to two thirds.
- `LodgingSystem.slept` says that somebody has; the room itself decides nothing of this.

## The same needs, higher up (`world/trade/`)

- **`Service`** says what there is, what it costs and what it does. Nobody is offered what the body has no use for.
- **The Manifold serves itself.** The word on a shop sign is what is sold there (`ShopCounters.BY_WORD`): amber feeds, violet has beds by the
  hour, baths and heat. 351 of the 1402 fronts sell something. Six `ShopCounter`s stand at whichever are nearest; the rest is only drawn.
- **An hour in a bed** (`Night`, `pattern.md`): the eyes close, the clock goes on an hour, and it is a night's sleep in small: it takes back 2.2 hours
  awake and saves the game. Not with one's fists up. Unlike the lodging by the spawn it is not given to whoever cannot pay.
- **The Glare serves whoever sits down** (`GlareHall`, 24 of them). To the hungry a dinner is brought; in an armchair an hour goes by. Whoever
  wants neither may just sit there. `HallCrowd` puts people at the other tables, and never changes them while one looks.

## To tune

`NeedsComponent` in `player.tscn` has the hours and what they cost, `data/fares.tres` the prices,
`data/city_rhythm.tres` who eats when.

## Not decided

Whether hunger ever hurts. Food one carries. How long one may go without sleep before one falls over.

# Needs

What the body asks for, and where one gets it. Why there are any: `docs/core_loop.md` §1 and §3. The
design rule is there too: the body speaks up at a threshold, it does not tick, and it never hands out
a task.

## The body (`NeedsComponent`, a child of the player)

- **Two needs, food and sleep, in hours of the city.** Each has three bands: fine, wanting, failing.
  Hunger speaks up after 10 hours and gives way after 26, want of sleep after 16 and 30.
- A game begins 7.5 hours after the last meal, so **the first need is felt after five minutes**
  (`core_loop.md` §11, minute 5).
- **What it costs is stamina**: three quarters of the ceiling while something is wanting, less than
  half while it is failing. Two needs are not worse than the worst of them, and `player.gd` takes the
  lower of this and what health leaves. Nobody dies of hunger.
- It says so once, as a word (`player_hungry`, `player_tired`), and with two small gauges under the
  health (`NeedsReadout`) that go away again. They stay only while something is failing. `X` shows them.
- Saved with the player (`PlayerPersistenceSystem`), and so is health now.

## Food (`Stall`, `StallCrowd`)

- **A counter with its back to a railing, or beside the path in the caldera.** 154 of them.
  `DeckPlanner` and `WayPlanner` put them where people arrive first and then along the ways, with room
  to walk past, clear of docks, doors, lifts, stops and lamps (`DeckPlates.stalls`). `WayChecker` looks
  whether anything stands in the room to eat.
- At the left end something reads eyes, the bowl at the right one takes a token, below the clouds.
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

## To tune

`NeedsComponent` in `player.tscn` has the hours and what they cost, `data/fares.tres` the prices,
`data/city_rhythm.tres` who eats when.

## Not decided

Whether hunger ever hurts. Food one carries. A place to sleep other than the one by the spawn.

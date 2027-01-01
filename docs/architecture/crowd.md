# The crowd

Who fills the paths, the decks, the docks, the platforms and everything that flies. The people
placed by hand in the lane are not part of it. What each archetype means:
`docs/npc_archetypes.md`. How anybody walks, sees and remembers: `npc_and_incidents.md`.

## One person, two ways to be seen

- **`Citizen`** (`core/crowd/citizen.gd`) is a list of steps: go there, wait, get in, sit,
  get off. It knows the step it is on and what it is measured in, the world or the carriage.
- Two of them are `Inspection`, the pair that asks for tickets (`money.md`). They get a body
  before anybody else.
- **Far from the player it is a picture.** `Figures` draws all who look alike in one call
  (`FigureRow`, one a `PersonLook`), each in their own colours. A step is written down once;
  `figure.gdshader` bends the mesh by the movements in `CrowdMoves` and walks it by itself until
  the next one.
- **Near the player it has a body.** `CrowdSystem` makes 24 once and lends them to whoever is
  nearest (20 m, back at 27 m). The body has the citizen for its `Errand` and is an ordinary
  `NPCBase`: it sees, runs, falls, reports. Whatever happens to it comes before the errand.
- **Never `instantiate()` or free a person while the game runs.** `NPCBase.become()` makes
  somebody else of a body.
- **It is the same person either way**: look, colours and movements go by `Citizen.who`, a number
  of their own. What a body and a picture are made of: `people.md`. **When a manner changes, bake
  the crowd again**: `godot --headless --script res://tools/people_kit/bake_crowd_moves.gd`.

## Where they are and what they do: venues

A `CrowdVenue` decides who is there and what they do next. It is asked when somebody has no
steps left (`direct`) and when somebody is back on their feet after a fright (`find_way_back`).

| Venue | People |
|---|---|
| `Promenade` | one `WayLine`, a path or a deck, 170 m either way of the player |
| `DoorsCrowd` | out of a door of a tower, over the bridges, into another or onto a way |
| `StopCrowd` | a dock; whoever flies the bus there, the timetable or the player |
| `StallCrowd` | a stall, or a counter in the wall of a house (`Stall.trade`): the cook, who waits, who eats (`needs.md`), and at night in Doggerland who watches them (`money.md`). Where nothing to eat is sold they only stand and talk |
| `PlatformCrowd` | a platform of the metro |
| `StairsCrowd`, `LiftCrowd` | the way to a platform and from it |
| `TubeCrowd` | a stop of the tubes: who waits for their turn, who lands and walks off. Where no way is near they come out of doors (`DoorsCrowd.send_out_to`) (`transit.md`) |
| `ShopCrowd` | the shop fronts of the Manifold, the halls and balconies of the horseshoes: who looks into a window for a while, gets talking and goes on to a door |
| `ShiftCrowd` | the green fronts of the Manifold: who stands at a bench, and when a shift ends who waits at a pay box (`money.md`) |
| `YardCrowd` | the yards of a quarter: who works at a bench or a valve from morning to evening, who sits or stands about for a while. At a railing over a street or in a lane too narrow for the navmesh somebody has a post and stays (`QuarterPlan.posts`) |
| `Ride` | everybody in one car, bus or lift |
| `Wayside` | whoever was driven off; gone once nobody looks |

- **They use what the player uses**: `Seats`, `Carriage`, `Lift`, the doors. Somebody without
  a body holds a seat (`Seats.hold`) and calls a lift (`Lift.guests`) all the same.
- **How many there are goes by the clock**: `CityRhythm` (`data/city_rhythm.tres`), the same
  day for walkers, passengers and cars. **Who they are**: `CrowdMix` (`data/crowd/`).
- **Where something branches off a way people turn off**: a venue beside it asks for the next one
  who comes past (`Promenade.expect_turn_off`) or takes one in so many (`add_branch`).
- **The higher, the fewer and the better dressed** (`Promenade.get_mix`, `ROOM_IN_THE_GLARE`).
- **Between places they walk where the navmesh leads** (`CrowdSystem.find_way`), so nobody has to
  say which bridge joins what. On which floor somebody is at a point, a deck, a yard of a quarter or
  the ground, says `put_on_floor()`. It exists around the player only, like the crowd.
- New kinds of places are new venues. Nothing else has to change.

## Manners

- **Two who wait near each other get talking** (`CrowdVenue.strike_up`): one steps over, they face
  each other and speak by turns, then each goes on with what they were at. A train, a fright or a
  blow ends it for both. On platforms, at docks, over a bowl at a stall.
- Points of an errand lead round furniture by themselves; on the ground the navmesh does.
- Bodies of the crowd do not collide with each other, two in one door would jam. They keep
  behind whoever is in front, pass on the right, go round whoever stands
  (`CrowdSystem._mind_each_other`).
- **They make way for the player**, are pushed along where there is no aside, and are
  squeezed past after a second.
- In a door of a tower they are pictures however near the player is
  (`Citizen.is_out_of_reach`): nobody has a body where the wall is.
- On a platform and in a car one can run no farther than its end (`Errand.get_refuge`).

## Who they are to the record

By the contract in `npc_and_incidents.md`: nobody has an id until a record is about to name
them (`ActorBase.ensure_actor_id`). Then it stays with the citizen, not with the body.
Whoever still remembers the player may be met again, three minutes later at the soonest.

## Numbers (4-core build machine, 2026-12-25)

200 people, 24 of them with a body, at the busiest stop: about 2 ms of a tick and frame,
0.1 ms of it `CrowdSystem`; what drawing them costs is in `people.md`. People placed by hand
sleep beyond 110 m unless they are on their way to something.

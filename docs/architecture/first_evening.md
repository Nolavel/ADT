# The first evening: what he sees in the first minutes

Why: the city had everything a first evening needs within 200 m of where he begins, and nothing happened there before his eyes. Stan accepted the revision by Codex (2027-01-02): one crossing of what is there already, no new houses, the rules of the
city seen and not told. There is no skill, no goal and no text in it.

## The place

| From the start | On foot | |
|---|---|---|
| Stall `BROTH`, at the foot of the road | 72 m, 13 s | Something to eat, people with coupons, a bowl |
| Station `CALDERA`, dock of bus B1 | 80 m | The ways out |
| Bimini Line | 125 m | Stalls, a pawnbroker, stores, a workshop |
| The alley behind it (mouth at 321, −184) | 130 m | A den, stores, a flat |

He begins at the lower end of the lane and looks **down the lit road** (`world.gd`), no longer up at the terminal: there are people, light and something to eat.

## What happens (`FirstEvening`, `Robbery`)

Once in a game, at the first of the three stalls nearest to the start that he comes within 17 m of. It begins when he has had the worker before his eyes for 0.7 s: in the picture, with no wall, no ground and nobody else between them
(`Robbery._has_him_before_his_eyes()`). The camera is never turned. It is used up once somebody lies there, and not before: what came to nothing may still happen at the next stall.

| Seconds | What one sees | What it says |
|---|---|---|
| | Two of the BRPD stand 46 m off along the road. A thug leans by the stall without a bowl | Who is who |
| 0 | A mechanic pays with a coupon: one sees and hears it | What money is here, and who has it |
| 3 | He goes, the thug after him | |
| 8 to 12 | Struck down. Everybody runs, the curtain comes down by jerks, the bowl stands there with 3 to 7 coupons | It can be taken, and there is a moment in which nobody minds anything (`uproar.md`) |
| after | The thug runs with 6 to 8 coupons down to the Bimini Line, into the alley and through the door of the den | Where such people go. One can go in there as well |
| 30 | The two come by, look at him for 5 s, and walk on | Nobody up there cares what those down here do to each other |

**Nothing is played for him.** They are a citizen, a thug, a `Brawl` and an `Uproar` like any others. He can rob the mechanic first, go between them, take the bowl, strike the thug down on his way and search him, follow him, or go by. When one of the two
is out of it before it has begun, it is called off and everybody goes where they would have gone.

**Whoever follows him finds him.** For five hours of the city a thug is in that den (`RoomCrowd.make_room_for()`) with what he has taken. It is a den like any other: somebody in there knows of a door (`tips.md`).

It is saved that it has been. A game from before there was one has it behind it.

## The ground

- **Railings with no drop behind them** are obstacles for the navmesh now (`WorldNavigationSystem._fence_off_level_railings()`, 1.2 km of them). It only knew of floors, and where the ground comes up to a street it led straight through the bars: everybody from
  the start to the Bimini Line stood at (287, 110, −173) and pushed.
- **The lower end of the lane** had a step in the navmesh, so whoever ran after somebody there went 180 m round the hill. A link joins it to the road.
- In the alley there is no navmesh, it is too narrow for one: `FirstEvening.INTO_THE_ALLEY` is the way in by hand.

The numbers are an agent's.

## Not built

A second evening. Anything that happens only because he has been seen doing something at the first stall, beyond `yesterday.md`.

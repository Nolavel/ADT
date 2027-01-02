# Respite: not everything at once

Why: beaten, robbed and tired he sits over a bowl, and in the same second a hover blows it away, an advertisement unfolds and a thug picks him. Each of them is good, all of them together are a farce. From
the revision by Codex that Stan accepted on 2027-01-02, after the pauses in Left 4 Dead. There is no director: nothing is made to happen, some of it only waits.

`Respite` (`core/world/respite/`) is a world system with two numbers, both saved: how long the rest still lasts, and how long ago something began.

- **After a defeat nothing new begins:** 300 s after a knockout, 240 s after he was brought in (`Respite.give()`). Nor in the first 300 s of a new game: a bot that ran until he was out of breath lay on the
  ground after 68.
- **Never two in the same moment:** 35 s between any two that ask with `take_turn()`.

| Waits | Does not wait |
|---|---|
| A thug who would pick him (`OnAir.may_rob()`) | Whoever is after him already |
| A gust while he eats (`Gusts`) | One that takes the food of others |
| A check in the train by chance (`Inspection`) | One that expects him: his eye was shut and a gate told |
| The advertisements of the lenders (`Lenders`) | What he owes and how late he is |
| Whoever comes for the half he kept (`Collectors`) | That he kept it |
| | Cameras, witnesses, notices, the price on him |

In the same while there is for sure something to eat in the drawers of a room (`Rooms.look_inside()`).

**How one gets up again** after a knockout with nothing on him, as tried by a bot: below he lies in an open storeroom with sacks to sleep on, something to eat and the way out. In the Manifold he sits in the cell
and owes the fine; 69 m away they take a part of him in pawn, 93 m away they lend. With everything pawned and the most owed that can be, the lenders still name somebody else who is late, and half of his part
of that stays on his eye. And whoever is caught at something is thrown down for nothing (`BroughtIn`).

The numbers are an agent's.

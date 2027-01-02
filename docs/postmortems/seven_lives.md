# Seven lives: what the first day came to

Measured 2027-01-02 with `tools/playtest/ledger_cli.gd` and `lives_cli.gd` (`docs/architecture/economy.md`), 7 to 10 minutes of play each, one life each. One life is a story and no average.

## What was wrong

| Found by | What | What was done |
|---|---|---|
| Ledger | Nobody's drawers within 300 m gave 8 coupons a day, a good day costs 7: nothing had to be done | `RoomLoot`: 1 coupon a day there, and food for a third of it |
| Ledger | Whoever comes along had 1 coupon on him, so crime did not pay, but for the cook: 5 to 11, without anybody minding | Commuter 2 to 4, mechanic 3 to 6, clerk and cook 3 to 7 |
| Pickpocket | 35 coupons in four and a half minutes, 9 robberies by day, and nobody had told: a witness has to look that way in that moment | The one who was struck tells (`OnAir.will_tell()`) |
| Homeless | Out of breath from running he was robbed and knocked out 68 s after the game began | 300 s of `Respite` at the start |
| Fugitive | Hidden behind a door he could not sleep: somebody in the street 30 m over him was calling | Inside only those count who are inside |
| Burglar | Three doors had a room and the surgeon of `NewEyes` behind them, and a tip could have sent him there | Those have none |
| All | The way from the start to the decks leads through a railing at (287, 110, -173), for people as well | The navmesh knows of railings now (`first_evening.md`). He himself could always walk straight down the road |

## What they came to afterwards

| Life | After | |
|---|---|---|
| Homeless | 7 min, 1.4 km | 19 drawers, 3 coupons, a bar of kelp. Nobody harmed him, nobody knows him |
| Pickpocket | 8 min | 8 robberies, 29 coupons, knocked out once and 12 of them gone, pattern 0.89, told of five times. He keeps 17, and the street is silent when he comes |
| Fugitive | 7 min | Told of once, 19 on his face, and waits it out behind a door. This was before the fix above: in the life after it nobody told of him, so that he can sleep there now is not shown yet |
| Debtor | 2 min | Told of a flat, had 14 from the mechanic in it, who got up and knocked him out. Nothing on him, and he owes the den its 7 |
| Burglar | 2 min | A workshop with two at work: no sleep there. An empty flat: he slept in the bed. Two doors he did not reach |
| Climber | 1 min | In the Glare after 50 s. **The 6 tokens and "he can neither eat nor leave" were wrong**, see below |
| Loser | 9 min | Knocked out at the start, then 23 drawers, 4 coupons, never weak from hunger |

## What the bot itself had wrong (found by Codex, 2027-01-02)

- **The climber paid the lift twice.** It goes from the ground to the Glare in one ride, for 12. The script put him before the gate of the Manifold and had him pay again, and wrote "stratum 1" without looking. He has 18 tokens left and not 6: a bowl or the way down, not both.
- **That he can come down was written there and not played.** Now he walks to the lift, 240 m along the slope and over the ridge onto the deck, goes into a room of the Glare, walks back and rides down.
- He was put over what he could not find the way round, his debt and his defeat were given to him, and the script ended well whatever had happened. Now each life says what it was after and whether it got there.

6 minutes each, 2027-01-02, two to four of each. Still stories and no averages:

| Life | Result | Helps | |
|---|---|---|---|
| Homeless | PASS, twice of two | 0 | 19 drawers, 1 to 3 coupons, 980 m, nobody laid a hand on him |
| Pickpocket | PASS three times of four, FAIL once | 0 | Ten coupons from 4 people in a minute and a half. Once he was too rough with the second one: pattern 0.56, everybody was afraid, and 7 more gave him 2 |
| Fugitive | PASS, twice of two | 0 | Told of, hid behind a door and slept until nobody looked for him |
| Debtor | PARTIAL twice of three, FAIL once | 2 | Comes back with 8 to 14 and gives half. Once the man ran, and the second time he was not alone |
| Burglar | PASS, twice of two | 0 | Slept in a stranger's flat, or came out with something |
| Climber | PASS, twice of two | 0 | 52 s to the Glare, a minute up there, down for nothing. On foot, both ways |
| Loser | PASS, twice of two | 0 | Struck a thug, let his hands hang, his eyes went dark, came to in a room with 0 coupons, got out, ate for 3 tokens |

`PARTIAL` for the debtor: an empty eye and a bed on credit are still given to him.

## To think about

- **The climb cost nothing but money, and he had enough of it at the start.** Answered by `docs/architecture/clothes.md`: in his own clothes he is shown out of the Glare after about a minute and a half, and down is for nothing.
- **The pickpocket lives best**, and pays with a street that goes silent for a day or two. Whether that is a price one feels only playing will tell. Since people who are afraid leave their coupons at home, one such life of 7 minutes came to 17 coupons from the first 4 robberies and 4 from the 9 after them, was knocked out and lost them all. Before, 6 minutes came to 43.

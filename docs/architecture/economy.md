# Economy: what a day costs, and seven ways to come by it

Why: with a room behind every door what lay in nobody's drawers within 300 m came to 8 coupons a day, and a good day costs 7. One could live in this city without ever meeting anybody in it. Found by Codex; the
revision was accepted by Stan on 2027-01-02. What money is: `money.md`. What the body wants: `needs.md`.

## Two tools, and both read the game

- **`tools/playtest/ledger_cli.gd`** counts: doors, drawers, pockets, prices and hours from where the game has them, and then asks whether the rules below hold. It takes ten seconds, its exit code is 1 if one does
  not. **Whoever changes a price, a pocket, a drawer, a tip or a need runs it.**
- **`tools/playtest/lives_cli.gd`** lives: `--life=homeless|pickpocket|fugitive|debtor|burglar|climber|loser`, `--minutes=`. On foot by the navmesh, with the keys a player has. It says what it found, where it got
  stuck and who beat it. Each life has something it is after, and the last line says what became of that: `RESULT=PASS`, reached with the keys alone, `PARTIAL`, reached with help from the script, `FAIL`, not reached. Every help is in the log as `FORCED` and counted, and so is every metre he was put over (`moved`, `metres`). Exit code 0, 2, 1. About 2.3 minutes of play in one.

## The rules (`ledger_cli.gd`)

| | |
|---|---|
| What is nobody's keeps him alive and hungry | Food for 6 to 15 of the 20 hungry hours of a day within 300 m, less than a bowl and a half in coupons |
| What is somebody's is worth it | A strange drawer more than three of nobody's |
| A robbery is a matter of whom | Whoever comes along is not worth it, a mechanic or a clerk is a day of bowls |
| A tip is a day, without the bed | His half, and no more than two days |
| He begins with one day | And not with two |
| Higher up there is more to take, and it costs more to live | In things a den below pays for, for nobody up there has coupons |
| Who is feared cannot live off the street, and a way up and back is a day or two for him | `clothes.md` |

## What is in a drawer (`RoomLoot`)

| | Below | Manifold | Glare |
|---|---|---|---|
| Stores | Kelp; one in eight a coupon or two | Kelp, chew | Syrup |
| Den | Hardly anything | | |
| Flat, residence | 2 to 5 coupons, a hot meal | A hot meal, rarely a case | Tuna, one in four a sealed case |
| Workshop | 2 to 4 coupons, something to stay awake on | The same, now and then a case | |
| Office | | One in six a case | More than one in four a case |

A sealed case is 16 coupons in any den (`Tips.CASE_IS_WORTH`) and 3 kg in the pack.

## Ways to live

| | What it gives | What it costs |
|---|---|---|
| Gathering | Nobody knows him | He is hungry and cold, and it takes the day |
| A tip | A day at a time | Half of it, and whoever is behind that door |
| Breaking in | Coupons, hot food, higher up cases | Somebody at home, a witness, the police at the door |
| Robbing | As much as the one he picks has | Blows, his face on the air, and the pattern |
| The lenders, the pawnshop | At once | Half of all that comes, or a part of himself |
| Living higher up | Warmth, services | 33 tokens a day in the Manifold, 72 in the Glare, and every door reads his eye |

The numbers are an agent's. What the seven lives came to when they were set is in `docs/postmortems/seven_lives.md`.

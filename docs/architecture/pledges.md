# Pledges: fast money, and what it takes

`docs/core_loop.md` §3: there are faster and safer ways to get money than doing it oneself, and they are paid for in dependence. Stan,
2027-01-01: a sign and nobody behind it; one pays with oneself; what is not bought back is sold to somebody in the Glare; one may pawn all of it.

## What he leaves there (`PledgesComponent`, a child of the player)

| | Paid | Back | Without it |
|---|---|---|---|
| `RUN` | 60 | 90 | He walks. Nobody is caught and nobody escaped |
| `BLOW` | 50 | 75 | Half a blow: the first one staggers, only a second one within 2.5 s fells (`NPCBase.FELLS`) |
| `COLOUR` | 40 | 60 | The world is grey (`GreyWorld`): signs, people, the red at his temple all look alike. Only the pink of the lenders is left |
| `SLEEP` | 30 | 45 | A night and a rest are worth half |
| `TASTE` | 20 | 30 | A meal is worth half |

- Prices, the factor 1.5 and the 72 hours of the city are in `Fares`. Saved with the player.
- His card on the Votive says what is gone and for how many hours it can be had back.
- **The colours are in the eye.** With other eyes (`NewEyes`) he sees them again, and nobody can ask him for what he owes on the old ones.

## Where (`PawnCounter`, `world/trade/pawn/`)

Under the signs `PAWN` of the Manifold: five hooks on the wall, each says what one gets for it or what it costs to have it back. `ShopCounters` puts one of two where the player is. They ask neither
about blood nor whose face that is, but they read the eye, and a shut one they refuse. It is paid on the eye.

## When it is sold (`PledgeBuyer`)

After the 72 hours nobody sells it back. Somebody in the Glare has it: while he is up there one of those round him wears a thin pink ring over the head. Whoever lies on the floor can be searched, and so he gets it
back. That is a robbery like any other, in the place where a robbery is known in seconds. Bodies are lent, so if that one is gone it is somebody else; one at a time, in the order they were pawned.

## Not built

`LOANS` (money without a pledge, half of what comes in goes to them) and `PAY LATER` still have nothing behind them. What the buyer does with what was his is not seen: somebody with his run does not run.

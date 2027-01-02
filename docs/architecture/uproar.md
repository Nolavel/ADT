# Uproar: the first minute after somebody has been struck

Why: the pattern (`pattern.md`) only takes from him. This gives: for as long as everybody runs nobody minds anything. There is no clock on the
screen. One sees it: a curtain of light comes down over every counter.

`Uproar` (`world/crowd/uproar.gd`) belongs to `CrowdSystem`, like `Hush`. It hears of a blow from `IncidentRegistry` (his) and from `Brawl`
(anybody else's). One `Outbreak` each; a second blow within 22 m does not begin it anew.

## What happens

| | Doggerland | Manifold | Glare |
|---|---|---|---|
| The curtains fall, seconds after the blow | 3 to 25, by jerks | 2 to 10 | at once |
| Nobody comes near (22 m) | 50, round a dead body 80 | the same | the same |

- **Everybody within 18 m runs**, the nearest first, whoever had frozen too (`IdleNPCController.panic()`). Whoever is calling goes on calling.
  Those who live off others stay, and so do the police. Whoever comes by later turns round.
- **The cook runs too.** From behind a counter in a wall or on a deck there is no way out: there the cook goes down behind it
  (`CrowdVenue.hides()`). The curtain goes up again when the cook is back and the place is clear.
  Where he has struck there is nothing to eat until then; in a street that only knows him (`Hush`) there is no curtain, and nobody starves.
- **The bowl** of a stall that had a cook holds 3 to 7 coupons and says so. Emptied it stays empty for 6 hours of the city, and the stall remembers it (`yesterday.md`). Saved.
- **Cases.** Up to four who run leave theirs (`LostCase`): it hangs there, turns its lamp about and calls. Below there are coupons in it and
  sometimes food, in the Manifold food. It locks itself when the curtains are down.
- **Cars.** The two nearest within 60 m stand with lamps on, front doors up and 900 m paid (`HoverCar.leave_open()`). Then the meter reads his eye.
  Not those in a workshop. On the market of Lower Doggerland a taxi waits beside its house (`QuarterPlan.taxis`).
- **Halls of the Glare.** Their veils are walls for 14 s and count them down (`GlareHall.shut_in()`). If it was his blow and he is still
  inside, he goes along: to the cell, or down if he is looked for.

All of it is a theft like any other: `Player.take_without_paying()`.

## Another's blow

At night those who live off others wait at the stalls for somebody who leaves alone. With him within 5 m of that one they leave it
(`StallCrowd._find_mark()`, older than this). So he can go over, go away, or wait.

| He takes something, and | To the city he is |
|---|---|
| had nothing to do with it | a thief. Whoever lies there and sees him within 9 m remembers his face |
| had stood within 17 m for 3 s with his eyes on it | no better than the other: an assault is filed beside the theft, the pattern is 0.06 louder |

Nothing happens to somebody who only watches. What others do empties a place once in 4 minutes.

The numbers are an agent's, to be tuned by playing.

## Not built

Those who live off others helping themselves as well. An owner who comes back for the case.

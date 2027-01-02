# Nerves: to wait is harder than to strike

Why: after `uproar.md` the best he could do was to stand there and wait until somebody else struck, for nothing. Now patience costs strength, and
the first blow lets him off. Nobody tells the player to strike first. It is only easier, and the pattern (`pattern.md`) counts it.

## What takes his strength (`NervesComponent`, a child of the player)

| | Strength a second, of 100 | Full strength lasts |
|---|---|---|
| Running (`StaminaComponent`, older than this) | 5 | 20 s |
| Waiting beside somebody dangerous | 3 | 33 s |
| A fight, for 6 s after every blow given or taken | 1 | 100 s |

Whoever is hungry, tired or cold has less of it to begin with (`needs.md`). Meanwhile none comes back.

**Dangerous is who has made up their mind**, within 17 m on the same floor, on foot:

- somebody who waits at a stall for a victim (`IdleNPCController.lies_in_wait`, set by `StallCrowd`), unless the street knows him already:
  then they leave him alone, and he knows it. Nor just after a knockout, when there is nothing to be had from him;
- anybody in a fight;
- whoever takes money for him and any drone, while he is looked for (`OnAir`).

Nobody else: not a passer-by, a cook or a patrol that wants nothing of him. 17 m is also how near one has to be to have stood by.

One sees and hears it: his breath goes faster (`BreathSystem`), his heart beats in his eyes (`DamageVignette.beat()`) and in his ears. No text.

**The first blow** after more than 4 s of waiting gives a quarter of all his strength back, once in 25 s, whoever it hits.

## Spent

From 5 % on, until he has 30 % again: no running, a blow is worth 0.55, and he is easy prey (`WoundsComponent.is_easy_prey()`), however that came
about. Whoever lay in wait for another comes for him instead. One in 90 s at most, as before (`OnAir.may_rob()`).

## Knockout (`Knockout`)

After Stan's pitch: it does not kill him, it throws him back. Whoever beats him without having a price to collect leaves him lying. Dark, an hour of the city gone, and he comes to
somewhere else: in Doggerland in the stores of some house 60 to 420 m away (`Rooms.put_him_away()`), higher up in the cell of the Manifold (`Precinct`), with its fine.
He has nothing but what he wears, is so tired that his body gives way (`NeedsComponent.exhaust()`), 40 % health, a quarter of his strength. A carbine nobody of those
who live by their fists takes along: it lies where he lay. Nothing is loaded. He is no prey for five minutes after that.
The coupons are in the pocket of whoever robbed him: who finds that one again can have them back.
**No fist kills him** (`Player.be_struck()` leaves him 1). Weapons and falls do, as before. Whoever was paid for him takes him along (`BroughtIn`).

The numbers are an agent's, save for two things that are Stan's: waiting is three times as hard as fighting, and a lost fight without
weapons is a knockout and no death.

## Not built

Sneaking. Fire or company that calms him.

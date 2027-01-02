# Tips: who tells him of a door

Why: behind every door of the city there is a room (`rooms.md`), and apart from a bed and some drawers there was no reason to go through any of them. Stan, 2027-01-02, to
Claude's proposal of work behind the doors: do it.

**It is no job, and nobody pays him** (`docs/core_loop.md` §1 to §3, and `money.md`). There is no quest, no journal, no marker on the screen. Somebody knows a door and is too
weak for it. He is not. All there is to be had comes out of somebody, and whoever told him wants his part. That is the dependence `core_loop.md` §3 speaks of.
Why he is in the city never turns up in it.

`Tips` (`world/tips/tips.gd`) is a world system after `Rooms`. `Tip` is what he was told, `TipScene` what happens behind that door, `Collectors` who comes when he keeps it all.

## Where he is told

| | Who | What | What it costs |
|---|---|---|---|
| A den of Doggerland | One of them. They call through the door, `PSST`, to whoever goes past within 7 m. F beside him: `WHO IS WORTH IT` | Doors in Doggerland 60 to 380 m away | Half of what he finds, within 12 hours |
| `LOANS`, `PAY LATER` in the Manifold (`LoanCounter`) | The smile. F beside it: `WHO ELSE IS LATE` | Flats and offices of the Manifold, one in three a residence of the Glare | They read the other's eye through his. Half of it is his, and of that half again goes off what he owes them (`IrisRecords.pay_in()`). His own eye is read there as well (`EyeLog`) |

In the Glare nobody asks. People up there are who it is done to.

One tip at a time, for 14 hours of the city; who is told something else forgets the first. A den has something new after 20 hours, at once for somebody who brought its half. The lenders after 4.

## How he finds the door

With who he is, on `X` (`IdentityDossier` in the HUD): what it is, how far, how long it holds, and a needle that points there for as long as he looks at it. Beside the door a bead winks
(`DoorMark`), green from a den, pink from the lenders, seen from 70 m. It hangs in the world and anybody can see it.

## What there is (`Tip.Kind`)

| | Behind the door | How it ends |
|---|---|---|
| `OWES` | Somebody at home who has it on him: 8 to 14 coupons below, 40 to 70 tokens in the Manifold, 90 to 140 in the Glare | On the floor his pocket can be searched |
| `COMES_HOME` | Nobody until a certain hour, in 1 to 2.5 hours. One can wait there, or lie down in his bed | He stands in the door with it |
| `SITS_ON` | Coupons in one of the drawers of stores or a workshop. For somebody they know, now and then a sealed case in an office of the Manifold: a den gives 16 for it | In the drawer |
| `IN_THE_WAY` | A thug in another den. Nobody wants half of that | He is on the floor, or out |

## But, therefore (`Tip.Twist`)

Never at the first tip. After that:

- **He is not alone** (1 in 4, with the others 1 in 3): a thug is with him and joins in. Whoever was let off once is not alone the second time either.
- **He has nothing** (1 in 5) and names somebody who has half as much again. That is the next tip.
- **Somebody was there before** (1 in 7). He lies there dead, the drawers are empty, the door is open. After 5.5 s, once he is not standing in it himself, one who has a key comes in and sees two things. From there it is a
  killing like any other for the city (`IncidentRegistry`, `VotiveCamera`): he can go at that one, turn his back, or be looked for over what he did not do. The pattern is not touched, his hands were not in it.
- **He keeps his half.** When the 12 hours are over no den tells him anything, and up to three times somebody comes out of a door near him in Doggerland, `HIS HALF`, and wants all he has.
  Who loses that fight has settled it, in the way of `nerves.md`. Who wins three times is left alone.
- **He loses it on the way.** They want their half all the same.

Whoever brings the half hears of better doors: 15 % more each time, four times.

After a knockout the tip still holds. He begins again from below, without anything.

## Contracts

- `Rooms.entered` and `left` are all `Tips` needs of a room; `RoomCrowd.put()` is how somebody gets into one. `Rooms` asks back twice: what is in a drawer (`take_out_of()`) and whether the door is one of a tip (`is_about()`).
- Coupons are in the pocket of that citizen like anybody's (`SearchComponent`), so robbed by another he has none left. Tokens are not: `Tips.go_through()`.
- A `Citizen` with no health lies there when a body is lent to them (`NPCBase.lie_dead()`).
- Saved: the tip, the halves, the dens that are silent, and whether they are after him.

What a den says, all numbers and the four kinds are an agent's, not Stan's.

## Not built

Somebody who was robbed this way and knows him again in the street, beyond what
`ActorMemoryRegistry` does by itself. Voices.

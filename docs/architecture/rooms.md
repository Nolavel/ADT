# Rooms: every door of the city opens

Why: there were 1166 doors into houses and towers and none of them let anybody in. Stan, 2027-01-02: so many buildings that are empty shells.
One system for all of them, and not a house here and there.

`Rooms` (`world/rooms/rooms.gd`) is a world system after `CrowdSystem`. It takes its doors from `DeckPlates.doors` of every stratum and quarter, so a door
that is planned later has a room behind it as well.

## There is one room

It is put up when he goes in and taken down when he goes out (`Room`). Behind the same door it is the same one: `RoomDoor` gets kind and look out of the
place of the door, and the key in the save is that place, not a number in a list.

**It hangs in nothing, 30 m or more under its door** (`Rooms.DOWN`, `OUT`: the first spot that is empty; under a tower of the Manifold that is beside the tower). One gets
there by a blink (`RoomLook`). So nobody outside hears, sees or minds him: `Hush`, `Uproar`, `Gusts`, `NervesComponent` and the police need not ask whether he is inside. The
stratum by height stays the same. Whoever asks where he is *for those outside* takes `Rooms.to_street()`; `IncidentRegistry` does for reports.

In there the camera has an `Environment` without fog and sky and sees 32 m far: the city is not drawn.

Anything that takes him away, a knockout or the police, needs not ask the door: the room goes when he is no longer in it.

## What is behind them (`RoomKit`, `RoomDoor.MIX`)

| | Doggerland | Manifold | Glare | Locked | Who is in |
|---|---|---|---|---|---|
| Stores | 34 % | 26 % | 20 % | never | nobody |
| Flat | 34 % | 30 % | | always | one, by night 7 in 10, by day 3 in 10 |
| Den | 14 % | | | never | 2 to 4 round a fire, sometimes a thug |
| Workshop | 18 % | 10 % | | 20 to 8 h | up to 2 at work |
| Office | | 34 % | 16 % | 20 to 8 h | up to 2 at work |
| Residence | | | 64 % | always | as in a flat |

## What one does there

- **Go in.** F. A locked one is forced with a shoulder: 1.8, 2.4, 3.4 s by stratum. It stays open until somebody has put a new lock on it, 9 hours later (`yesterday.md`).
- **Hide.** Who is out of sight is out of it. Whoever fought him within 9 m of the door comes in after him in 1.5 to 4 s and goes on.
- **Look inside** the drawers, shelves and lockers. What is in them goes by the kind of room and the stratum: `RoomLoot`, `economy.md`. After a knockout there is something to eat in them for sure (`respite.md`). Below there are coupons and food, higher up food, in the Glare the good kind. Each is empty for 72 hours after that. In stores
  and dens it is nobody's; anywhere else it is a theft.
- **Somebody is in, and he broke in.** They say so, and 4 in 10 (or as many as their kind fights back) go for him. The others look who it is: then it is a burglary with a witness.
  Who runs is out at the door within a second, and the police hear of it and come to the door.
- **Lie down** for 4 hours, free, on sacks or in somebody's bed, and the game is saved. Not with somebody in there who wants him out. One who lies on the floor is gone when he wakes, and has told. The lock is bad (`Night.Place.BY_THE_HOUR`). In a flat the one who lives there
  may be back when he wakes, 1 in 2.
- **By a fire** of a den he gets warm.

Loading a game that was saved in a room puts the room up before the player is put into it (`load_save_data()`), and into it whoever was there, with what they had on them, and whether he had
broken in. Who wanted him out wants it still. What a night changes in a room is done while it is dark and before the game is written: `begin_night()`, `end_night()`, see `persistence.md`.

## Knockout

Beaten in Doggerland he comes to in the stores of a house 60 to 420 m away (`put_him_away()`), higher up in the cell of the Manifold. See `nerves.md`.

The numbers are an agent's.

## Not built

What gives a reason to go through one: `tips.md`. The police coming in. Windows one sees out of. People going in at the door he is behind.
The rooms are rough: what one can do in there came first.

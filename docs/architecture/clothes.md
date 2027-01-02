# Up and back: clothes, where one belongs, and why one goes up at all

Why: the climb cost money and nothing else, and he had enough of it at the start: after 50 s he was in the Glare, and what he had left was a bowl or the way down, not both (`docs/postmortems/seven_lives.md`). And nothing below ever sent him up. From the
revision by Codex that Stan accepted on 2027-01-02: **the higher, the more comfortable, and the less he is free there.** Below he can be nobody. Above he has to look as if he belonged.

## The round

| | What drives him on | Where it is |
|---|---|---|
| Below, at first | The street feeds him: a mechanic has 3 to 6 coupons | `economy.md` |
| Below, once he is feared | **People leave it at home.** From a pattern of 0.2 on they carry less, from 0.7 hardly anything | `Pattern.get_carried()` |
| Up | Nobody knows his ways there, it is warm, and a drawer holds what a den pays for. There are no coupons in any pocket | `pattern.md`, `RoomLoot` |
| In the Glare | In his own clothes he has about a minute | below |
| Down | **For nothing, and for everybody**, whatever he owes: the gate says `GOOD RIDDANCE`. It reads his eye all the same | `ShaftService`, `IrisAccess.see_off()` |

## Clothes (`ClothesComponent`, `PersonOutfit`)

- **Off whoever lies there.** Beside somebody who is down and has nothing in the pocket any more, F is held a second time (`HIS CLOTHES`, 1.7 s). He stays down for that. He wakes in what Syd had on.
- Only men's: women hang on another frame. No robot's, and none of the BRPD's: the uniform does not come off.
- **Syd keeps his face and his hands.** `PersonOutfit` takes skin from one picture and cloth from the other. Out of the hood he has the head of `man_denim`, the nearest there is to the face in it. That is a stopgap.
- Blood stays on what he leaves behind. The clothes of a dead man have some of their own.
- Whoever sees it has seen a theft, and has seen what he wears now.
- **They are with the person and not with the body** (`PersonClothes`, `Citizen.left_with`): bodies are lent, and whoever comes by again has on what he was left with, from afar as well. Saved with those who live behind a door
  (`RoomCrowd`) and with those who remember him (`CrowdSystem`). Found by Codex, 2027-01-02: before, a new body had the old clothes on again.
- Once a time down. Struck down again he can be undressed again, of what he has on by then. So his own hood Syd gets back from the man who has it, and from nobody else.

## Where one belongs

| Clothes of | Nobody turns round for them | How cold |
|---|---|---|
| His own | Below, Manifold | 1 |
| Vagrant | Below | 0.65 |
| Thug | Below | 1 |
| Mechanic, commuter, cook | Below, Manifold | 0.8, 0.9, 1.2 |
| Clerk, resident | Manifold, Glare | 1.4 |

- **Too low for the place**: within 12 m people stop, look, say `NOT FROM HERE` and step back. In the Manifold that is all. In the Glare, when four of them have and a minute is over (`IS_LET_BE`), the next one calls, and two of the
  BRPD come (`Ushers`).
- **Too good for the place**: below a thug sees somebody who has something, as with somebody who cannot run (`OnAir.may_rob()`, once in 90 s, and nobody in the first five minutes).
- They get over it in an hour and a half of the city, or when he has gone.

## Clothes are no mask

`core_loop.md` says no disguise, and there is none: a face is a face, a camera does not mind what he has on, and a gate reads the eye. But **the city shows him as he was seen.** Whoever holds him against a picture in
other clothes hesitates two and a half times as long: 4.1 s until a patrolman comes for him, not 1.6. That is time to turn round and go. Whoever only saw an outline does not know him again at all (`ActorMemory.recognises()`).

## Who shows him out (`world/crowd/ushers.gd`)

A human and a robot of the BRPD, along the way, at a walk, 5 to 9 s after a report from the Glare. They come for a price and for blood as well: nobody did before, the cruisers only light him up. Whoever has left by then, sits in something or is
behind a door is not looked for. Beaten he is thrown down like anybody they take (`BroughtIn`).

The numbers are an agent's, and so are the rules that people carry less, that down is free and that one is shown out for one's clothes.

## Not built

Clothes to buy. Carrying what was taken off somebody (a work jacket and his own hood fit into the pack, `docs/planned_scope.md`). Women's. His own hood back. Anybody who is taken for him because he has his clothes on. A head of his own without the hood.

# Watchers: where the city has eyes of its own

Why: `docs/blackrock_authorities.md` §2, the cheapest unit of the BRPD, a thing that stands there and has seen. With people alone a deed in
an empty place has never happened (`docs/core_loop.md` §5). `Watchers` is a `WORLD_SYSTEM_SCRIPTS` entry, `Watcher` is one of them.

## Six, and none is a box

Modelled in Blender (`tools/watcher_kit/build.py` → `assets/watchers/*.glb`). Stan, 2027-01-01: different kinds, nothing cheap, of their age.

| | What people take it for | How it looks at him | Where | Sees |
|---|---|---|---|---|
| `BLOOM` | A lamp, a flower of porcelain | Opens, and an eye hangs out of it | Glare: under the canopies, in the halls | 26 m, all round |
| `PEARL` | An ornament, a ball of glass on a stem | A dark ball turns inside, the ring runs | Glare: beside every other tower door | 30 m, all round |
| `REED` | A thin brass post | The pupil slides in its slit to the height of his eyes | Lifts of the Glare, gates of M3 | 16 m, before it |
| `POST` | A post, as tall as a man | The upper half turns | Manifold: lifts, every fourth tower door | 22 m, all round |
| `COMB` | An insect that has settled there | It cannot turn: those lenses light up that look at him | Manifold: on the canopy of every fourth tower door | 24 m, before it |
| `LID` | Scrap | Open 7 s, shut 19 s, unless it has seen something | Doggerland: three stations of M1, where lifts go up | 15 m, before it |

Nobody watches where he starts (`core_loop.md` §8). A spot is handed in with `Watchers.offer()`, or comes from the doors in `WayMap.levels`.
Before the first time it is used it is asked whether there is a floor under it. Only those within 75 m exist, 24 at most.

## What it does (`Watcher.State`)

The light round the pupil says it: pale blue for nothing, white for looking, amber, red. With amber and red a beam lies on him.

- **SEES.** It turns after him. Nearer than 6 m and into his face it reads the eye (`IrisRecords.note_reading()`), once in 45 s. Alone that is nothing:
  two readings near two deeds are a name (`EyeLog`).
- **KEEPS.** He did something before it (`Incident.Source.DIRECT`): it takes the picture (`VotiveCamera`) and sends it after 7 s in the Glare, 18 s in
  the Manifold, 60 s below. Then it is a report like a witness's (`IncidentRegistry`, `OnAir.file()`). From 6 m it counts as a reading as well.
- **KNOWS.** As much as it makes out of him is looked for (`OnAir.get_price_on_player()`): after 2.5, 4.5 or 9 s in its sight it says where he is (`SIGHTING`).
- **BLIND.** A round, or a fist for those that stand on the ground. What it had not sent is gone. That it says nothing is noticed after 14 s in the Glare and
  40 s in the Manifold, and the BRPD comes to the place, without a suspect. Below nobody notices. It sees again after 12 hours of the city. Saved.

What it makes out goes by distance and by where he faces, as with people: a face up to 18 m, from behind no face.

## Not built

Anybody who minds that he puts one out. Cameras aboard the metro and the buses. Blood on his clothes means nothing to them. Hacking one.

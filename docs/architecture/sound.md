# Sound

What the city sounds like, who says so, and how to add to it. Stan let `SoundSystems` into the
closed set of autoloads on 2026-12-25; until then nothing in the game made a noise.

---

### Who does what

- **`SoundSystems`** (`core/sound/sound_systems.gd`, autoload) is the one door for every sound that
  happens **once**: `play_at(&"doors_open", at)` in the world, `play(&"menu_pick")` on the glass. It
  owns the loudspeakers for those, the buses and how loud the player wants it. A name the bank does
  not have is silence, not an error.
- **`SoundscapeSystem`** (`world/sound/`, the last of `WORLD_SYSTEM_SCRIPTS`) is what the city sounds
  like **from here**: the ears, thirty-odd voices lent to whatever hums near them, the inside of a
  ride, and through its parts the beds (`CityBeds`), the echo (`Surroundings`), the steps
  (`Footfalls`).
- **`data/sound_bank.tres`** (`SoundBank` of `SoundDef`) says how loud a thing is, how far it
  carries, how many of it there may be. Nobody else knows a decibel: a caller says `softer`, never
  how loud.
- **Whoever hums** is in the group `Heard.GROUP` (`&"sounding"`) and has `tell(heard)`, where it calls
  `heard.hum(key, id, at, velocity, loudness, pitch)`. It gets no player and no voice. The same
  thing gives the same key every time.

### Rules

- **The ears are at the player's head**, turned with the camera. Not at the camera: from above, the
  street would sound like the clouds.
- **No sound field in `ComicEffectDef`** (`docs/visual_language.md` §5). The two layers share the
  name of an event and the gates: `ComicEffectSystem` calls `play_at(id, at)` with the word it has
  let out. A word with nothing to hear (`npc_freeze`) is simply not in the bank.
- **A thing one can be inside of has two sounds**, `ride/…` and `inside/…`, and its def is
  `is_vehicle`: whoever is in it does not hear it from outside. The walls of it are the `WALLS` of
  `SoundscapeSystem`, and they are down while its doors are open.
- **The bend of the note is reckoned in `Voice`**, never with `doppler_tracking`: a voice jumps from
  one thing to another, and the engine takes a jump for speed.
- **A step is heard when it is seen**: `Footfalls` reads the bones of the feet. What it sounds like is
  written on the floor by whoever builds it, `set_meta(Underfoot.META, Underfoot.ICE)`; a floor
  without that is a deck.
- **What sounds in a cabin rides along**: `SoundSystems` carries a speaker with the cabin it is in,
  and whoever hums on board gives `heard.ear_velocity` for their own.
- **The game stops its sounds before it closes** and waits 150 ms (`SoundSystems.LAST_MIX`): the
  engine reports whatever it still holds then as an error, and CI fails on it. With `--write-movie`
  there is no mix after the last frame, so whoever only wants pictures starts with `-- --silent`.
- **Nothing hums for free.** `tell()` runs ten times a second. Look first at who is near at all, and
  only then at where exactly.

### Buses (`default_bus_layout.tres`)

| Bus | Goes to | What | Effects |
|---|---|---|---|
| `Outside` | Master | all that a wall keeps out | low-pass |
| `City` | Outside | things out there | echo |
| `Beds` | Outside | the hum of a stratum, the wind | |
| `Here` | Master | in the same place as the player, or in the same cabin | echo |
| `Cabin` | Master | a ride from inside | |
| `Signs` | Master | menu, glass of the eye; pauses for nothing | |

`Master` ends in a limiter with 5 dB of gain before it: that knob is for everything at once. The three sliders of the settings are `SoundSystems.Part` and are kept in
`user://sound.cfg`.

### How loud

Loops are made to −23 LUFS and single sounds to −18 LUFS over their loudest 100 ms, so `loudness` in
the bank compares one with another. What came out of it, headless, over six seconds at a place:

| Place | LUFS |
|---|---|
| CALDERA 01 by night / by day | −33 / −30 |
| a stall on a deck of Doggerland | −26 |
| a square of the Manifold, of the Glare | −25, −25 |
| in a metro car, just off / at 18 m/s with the hoops going by | −28 / −23 |
| in a bus on its way | −29 |
| in a taxi, idle / at 65 m/s | −35 / −23 |
| up the tube | −22 |
| the carbine, one metre away, loudest 400 ms | −8 |

It costs 0.11 ms of a physics tick and 0.05 ms of a frame on a deck full of people.

### To add a sound

1. Make it: a recipe in `tools/sound_kit/make_sounds.py`, out of a CC0 record or of nothing. Then
   `python3 tools/sound_kit/make_sounds.py <records> <name>`. A record from elsewhere goes into
   `docs/CREDITS.md` in the same commit, **with what the archive itself says**: one pack of gunshots
   was CC0 on its page and CC-BY inside, and is not in the game.
2. A loop needs `loop=true` in its `.import`.
3. Give it a `SoundDef` in `data/sound_bank.tres`.
4. Call `play_at()` where it happens, or `hum()` in a `tell()`. By something that stands still put a
   `Hum`: in a scene, or `add_child(Hum.new(&"vent", at))` in whatever builds it. The pump of
   CALDERA 01 and the ducts of Relay Three have theirs.

# Credits and third-party licences

Everything borrowed is listed here with its author, source and licence.
This file is updated in the same commit that adds an asset — not later.

The project's own licence is in `LICENSE`. Nothing on this page is covered
by it; each item below is governed by its own terms.

> **Anything on this page marked "must ship with builds" has to appear in the
> released game as well, not only in this repository.** See the last section.

---

## Engine

**Godot Engine** — <https://godotengine.org>
Copyright (c) 2014-present Godot Engine contributors.
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
Licensed under the MIT License — <https://godotengine.org/license>

Godot also bundles third-party components under their own licences. The
complete, authoritative list is produced by the engine itself:
`Engine.get_license_text()` and `Engine.get_copyright_info()`.
**Must ship with builds** — the MIT notice accompanies the distributed
engine binary.

---

## Editor plugins

| Component | Author | Licence |
|---|---|---|
| Godot AI (`addons/godot_ai/`) | Godot AI contributors | MIT |

Editor-only. Not part of released builds.

---

## Fonts

| Font | Author | Licence |
|---|---|---|
| Averia Libre | © 2011 Dan Sayers | SIL Open Font License 1.1 |
| IM Fell English SC | © 2010 Igino Marini | SIL Open Font License 1.1 |
| Special Elite | © 2011 Astigmatic (AOETI) | Apache License 2.0 |
| CGF Locust Resistance | Chris Garrett | Free for personal and commercial use |
| BlackRock | Nolavel | Project asset — not for redistribution |

OFL: <https://openfontlicense.org> · Apache 2.0:
<https://www.apache.org/licenses/LICENSE-2.0>

**BlackRock** is a custom display typeface made for this project's visual
identity. It is covered by `LICENSE`, not by any open font licence, and is
not a general-purpose font.

**Must ship with builds** — OFL and Apache-2.0 both require their notices to
accompany distribution.

---

## People

Bodies, clothes and movements (`assets/people/`), made by `tools/people_kit/` out of two sources.
Meshes were cut to their clothes and hung on other bones, pictures painted over and made dyeable,
movements put on the same bones, cut and thinned.

**Microsoft Rocketbox Avatar Library** — <https://github.com/microsoft/Microsoft-Rocketbox>:
24 people and the movements of a man and a woman (`moves/man.res`, `moves/woman.res`). MIT License,
which asks for its text wherever they go. **Must ship with builds**:

> Copyright (c) 2020 Microsoft
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
> associated documentation files (the "Software"), to deal in the Software without restriction,
> including without limitation the rights to use, copy, modify, merge, publish, distribute,
> sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or
> substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
> NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
> NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
> DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT
> OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

Its authors would like research that uses it to cite Gonzalez-Franco et al., "The Rocketbox Library and the Utility of
Freely Available Rigged Avatars", Frontiers in Virtual Reality 1 (2020), 561558.

**Mesh2Motion** by Scott Petrovic — <https://github.com/scottpetrovic/mesh2motion-app>: what is the
same for both, fights, weapons, ladders (`moves/common.res`). Its models and animations are
**CC0 1.0**, some of them by Quaternius. Nothing is owed; named with thanks.

---

## Textures

| Asset | Author | Source | Licence |
|---|---|---|---|
| Prototype Textures 1.0 | Kenney | <https://kenney.nl> | CC0 1.0 |

CC0 imposes no obligation; credited because Kenney asks and it costs nothing.

---

## Sounds

`assets/sounds/` is made by `tools/sound_kit/make_sounds.py` out of these records and of nothing
but arithmetic. All of them are **CC0 1.0**
(<https://creativecommons.org/publicdomain/zero/1.0/>), read on the page of each and in the archive
itself, where there is a licence in it. Nobody has to be named; they are, with thanks.

| Record | Author | From |
|---|---|---|
| Sci-Fi Sounds 1.0 | Kenney | <https://opengameart.org/content/sci-fi-sounds> |
| 50 RPG sound effects | Kenney | <https://opengameart.org/content/50-rpg-sound-effects> |
| Interface Sounds 1.0 | Kenney | <https://opengameart.org/content/interface-sounds> |
| 100 CC0 SFX #2 | rubberduck | <https://opengameart.org/content/100-cc0-sfx-2> |
| 100 CC0 metal and wood SFX | rubberduck | <https://opengameart.org/content/100-cc0-metal-and-wood-sfx> |
| 30 CC0 SFX loops | rubberduck | <https://opengameart.org/content/30-cc0-sfx-loops> |
| 42 Snow and Gravel Footsteps | Corsica_S, cut by Iwan Gabovitch | <https://opengameart.org/content/42-snow-and-gravel-footsteps> |
| 37 hits/punches | Independent.nu | <https://opengameart.org/content/37-hitspunches> |
| Crowd Shouting/Speaking Ambience | StarNinjas | <https://opengameart.org/content/crowd-shoutingspeaking-ambience> |
| Scifi City - Ambient Loop | TinyWorlds | <https://opengameart.org/content/scifi-city-ambient-loop> |
| Storm Arwen 2022 | Tsorthan Grove | <https://opengameart.org/content/storm-arwen-2022> |
| 100 CC0 SFX | rubberduck | <https://opengameart.org/content/100-cc0-sfx> |
| Dripping water loop | Independent.nu, submitted by qubodup | <https://opengameart.org/content/dripping-water-loop> |
| Steam release sounds | XilliX | <https://opengameart.org/content/steam-release-sounds> |
| Steam boiler sound loop | bart | <https://opengameart.org/content/steam-boiler-sound-loop> |
| Underwater or space engine rumble | gmason | <https://opengameart.org/content/underwater-or-space-engine-rumble> |

### Voices

`assets/voices/` is synthetic speech made by `tools/sound_kit/make_voices.py` with **Kokoro-82M** by
hexgrad, Apache License 2.0 (<https://huggingface.co/hexgrad/Kokoro-82M>), in the export of
onnx-community (<https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX-timestamped>, Apache 2.0),
voices `bf_emma`, `bm_george`, `af_heart`, `af_bella`, `af_nicole`, `af_kore`, `af_sarah`, `am_michael`,
`am_fenrir`, `am_puck` (<https://github.com/thewh1teagle/kokoro-onnx>, MIT). They are nobody's voices:
no person was recorded or imitated for this game. The model is not in the repository and not in a build.

---

## Shipping these credits

OFL, Apache-2.0 and the MIT notices of Godot and Rocketbox all attach to the
**distributed build**, not to this repository. Putting them only here does
not satisfy them.

Planned: an in-game credits screen fed from this file, plus Godot's own
licence text pulled at runtime via `Engine.get_license_text()`. Until that
screen exists, ship a `CREDITS.txt` alongside the executable containing this
file's contents.

Not yet done. Recorded in `docs/planned_scope.md`.

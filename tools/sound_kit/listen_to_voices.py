#!/usr/bin/env python3
"""Hears assets/voices/ back and says what cannot be made out.

    python3 tools/sound_kit/listen_to_voices.py [names...]

Needs numpy, ffmpeg and faster-whisper (MIT). For whoever makes voices and has no ears: a line another machine
cannot make out through the hiss, a player will not either.
"""
import os
import re
import sys

import numpy as np

from dsp import SR, load, stretch
from voice_lines import SAID

VOICES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "voices")
NUMBERS = {"9": "nine", "2": "two", "3": "three", "61": "sixty one", "14": "fourteen", "1": "one"}


def words(text: str) -> list[str]:
    text = re.sub(r"\b\d+\b", lambda m: NUMBERS.get(m.group(0), m.group(0)), text.lower())
    text = re.sub(r"\b(north|south)[ -](east|west)\b", r"\1\2", text)
    text = text.replace("sixty-one", "sixty one").replace("b.r.p.d", "brpd").replace("okay", "ok")
    return re.findall(r"[a-z0-9']+", re.sub(r"[-,.!?;:]", " ", text.replace("'s", " is")))


def missed(said: list[str], heard: list[str]) -> int:
    """Words to put in, take out or change to get from one to the other."""
    row = list(range(len(heard) + 1))
    for i, a in enumerate(said, 1):
        last, row[0] = row[0], i
        for j, b in enumerate(heard, 1):
            last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (a != b))
    return row[-1]


def main() -> None:
    from faster_whisper import WhisperModel
    model = WhisperModel("small.en", device="cpu", compute_type="int8", cpu_threads=2)
    wanted, wrong, total, lost = sys.argv[1:], 0, 0, 0
    for name, (speaker, text) in SAID.items():
        if wanted and not any(re.match(want, name) or want == speaker for want in wanted):
            continue
        sound = stretch(load(os.path.join(VOICES, speaker, name + ".ogg")), SR / 16000.0).astype(np.float32)
        parts, _ = model.transcribe(sound, beam_size=5, language="en",
                initial_prompt="Blackrock, Maruyama, Doggerland, the Manifold, the Glare, Tange, Caldera, BRPD. East Ice, Outer Ice.")
        heard = " ".join(part.text.strip() for part in parts)
        said = text.split("|")[0]
        gone = missed(words(said), words(heard))
        total += len(words(said))
        lost += gone
        if gone:
            wrong += 1
            print("%d of %d  %-26s %s  <-  %s" % (gone, len(words(said)), name, said, heard), flush=True)
    print("%d lines not heard as written, %.1f%% of the words" % (wrong, 100.0 * lost / max(total, 1)))


if __name__ == "__main__":
    main()

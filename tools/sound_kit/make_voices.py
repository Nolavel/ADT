#!/usr/bin/env python3
"""Says what stands in voice_lines.py: assets/voices/ and data/voice_bank.tres.

    python3 tools/sound_kit/make_voices.py <folder with the model> [names...]

Needs numpy, ffmpeg, onnxruntime and kokoro-onnx (MIT, for the sounds of English) with the
Kokoro-82M model (Apache 2.0): kokoro-timed.onnx and voices.bin in the folder. docs/CREDITS.md says where they come from. Nothing
in the game calls this: what it makes is committed. listen_to_voices.py hears it back.
"""
import os
import re
import sys

import numpy as np

from dsp import *
from voice_lines import SAID, SPEAKERS_SAID

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "voices")
BANK = os.path.join(ROOT, "data", "voice_bank.tres")
## What the model would read as English, by the ear of the one who named it.
SPOKEN = {
    "tˈandʒ": "tˈaŋɡeɪ", "tˈændʒ": "tˈæŋɡeɪ", "tˈeɪndʒ": "tˈeɪŋɡeɪ",
    "mˌɑːɹaɪˈɑːmə": "mˌaɹuːjˈɑːmə", "mˌɑːɹɹaɪˈɑːmə": "mˌɑːɹuːjˈɑːmə",
}


## The model is weak at the end of a line and puts a vowel after it: East Foota. So every
## line is said with another after it, and is cut off where that one begins.
AND_THEN = "Thank you very much."


class Reader:
    """Kokoro with the length of every sound it makes."""

    def __init__(self, folder: str) -> None:
        import onnxruntime
        from kokoro_onnx.tokenizer import Tokenizer
        self.tokenizer = Tokenizer()
        self.voices = np.load(os.path.join(folder, "voices.bin"))
        self.model = onnxruntime.InferenceSession(os.path.join(folder, "kokoro-timed.onnx"),
                providers=["CPUExecutionProvider"])

    def read(self, text: str, voice: str, language: str, speed: float) -> np.ndarray:
        sounds = self.tokenizer.phonemize(text, language) + " "
        for wrong, right in SPOKEN.items():
            sounds = sounds.replace(wrong, right)
        own = len(self.tokenizer.tokenize(sounds))
        tokens = self.tokenizer.tokenize(sounds + self.tokenizer.phonemize(AND_THEN, language))
        waves, lengths = self.model.run(None, {
            "input_ids": np.array([[0, *tokens, 0]], np.int64),
            "style": self.voices[voice][len(tokens)].reshape(1, -1).astype(np.float32),
            "speed": np.array([speed], np.float32),
        })
        waves = np.ravel(waves).astype(np.float64)
        ## The model makes whole frames of these, and none of no length.
        frames = np.maximum(np.round(np.ravel(lengths)), 1.0)
        end = int(frames[:own + 1].sum() * len(waves) / frames.sum())
        return trim(self._cut(stretch(waves, 24000 / SR), int(end * SR / 24000)), -40.0)

    def _cut(self, x: np.ndarray, end: int) -> np.ndarray:
        """At the quietest moment about there."""
        step, about = count(0.004), count(0.07)
        power = [np.mean(x[i:i + step * 5] ** 2) for i in range(end - about, end + about, step)]
        return fade(x[:end - about + (int(np.argmin(power)) + 2) * step], 0.003, 0.015)


def crushed(x: np.ndarray, keep: int) -> np.ndarray:
    return np.repeat(x[::keep], keep)[:len(x)]


def driven(x: np.ndarray, how_hard: float) -> np.ndarray:
    return np.tanh(unit(x) * 0.25 * how_hard) / np.tanh(how_hard)


def vocoded(x: np.ndarray, hz: float, own: float) -> np.ndarray:
    """A machine that speaks on one note. `own` of the first voice stays in it."""
    size, hop = 1024, 256
    t = np.arange(len(x) + size) / SR
    saw = 2.0 * ((t * hz) % 1.0) - 1.0 + 0.6 * (2.0 * ((t * hz * 1.503) % 1.0) - 1.0)
    buzz = saw + 0.35 * np.random.default_rng(5).normal(size=len(t))
    window = np.hanning(size)
    even = np.ones(9) / 9.0
    padded = np.pad(x, (0, size))
    out = np.zeros(len(padded))
    for at in range(0, len(x), hop):
        voice = np.fft.rfft(padded[at:at + size] * window)
        carrier = np.fft.rfft(buzz[at:at + size] * window)
        shape_of_it = np.convolve(np.abs(voice), even, "same") / (np.convolve(np.abs(carrier), even, "same") + 1e-6)
        out[at:at + size] += np.fft.irfft(carrier * shape_of_it, size) * window
    return unit(out[:len(x)]) * (1.0 - own) + unit(x) * own


# ------------------------------------------------------------------ what it comes out of

def pa_low(x: np.ndarray) -> np.ndarray:
    """A loudspeaker of Doggerland: nobody has replaced it. It keeps its consonants all the
    same, or East Ice is East Eyes."""
    x = shape_once(driven(x, 1.3), [(140, -26), (300, -7), (600, 0), (1400, 3), (3200, 4), (6200, 1), (8500, -14), (11000, -36)])
    return room(x, 0.5, [(300, -6), (900, 0), (3000, -6), (7000, -28)], 0.11, 401)


def pa_sky(x: np.ndarray) -> np.ndarray:
    x = shape_once(x, [(70, -24), (150, -3), (400, 0), (3000, 1), (8000, -1), (12000, -14)])
    return room(x, 0.75, [(200, -8), (900, 0), (4000, -5), (9000, -24)], 0.13, 402, 0.012)


def radio(x: np.ndarray) -> np.ndarray:
    """On the shoulder of a patrolman, with a click before it and a breath of noise after."""
    x = shape_once(crushed(driven(x, 3.2), 4), [(200, -42), (430, -10), (750, 0), (2700, 1), (3600, -12), (5200, -44)])
    hiss = noise(len(x) / SR + 0.02, [(300, -24), (900, -4), (2200, 0), (3800, -10), (6000, -44)], 403)[:len(x)]
    x = unit(x) + 0.045 * hiss
    click = burst(0.035, 0.001, [(500, -10), (1500, 0), (4000, -10), (8000, -40)], 404)
    tail = burst(0.13, 0.004, [(500, -12), (1800, 0), (4200, -8), (8000, -40)], 405, 3.0)
    return add(1.4 * click, after(0.055, x), after(0.055 + len(x) / SR, 0.8 * tail))


def hailer(x: np.ndarray) -> np.ndarray:
    """From a cruiser over the roofs, and from the roofs back."""
    x = shape_once(driven(x, 4.0), [(230, -34), (480, -5), (900, 2), (2300, 3), (3500, -8), (6000, -42)])
    return room(x, 2.0, [(250, -4), (800, 0), (2200, -9), (5000, -34)], 0.42, 406, 0.17)


def helmet(x: np.ndarray) -> np.ndarray:
    return shape_once(x, [(100, -14), (250, 0), (1500, 1), (3600, -2), (7000, -15), (12000, -34)])


def at_the_ear(x: np.ndarray) -> np.ndarray:
    """Out of his own Votive, as near as nobody should be."""
    return shape_once(x, [(70, -12), (160, 2), (400, 1), (2500, 0), (6000, 3), (11000, 1), (15000, -10)])


def over_a_counter(x: np.ndarray) -> np.ndarray:
    """With a hood over the pots and a roof close above."""
    x = shape_once(x, [(80, -16), (180, 0), (900, 1), (3000, 2), (7000, -4), (12000, -22)])
    return room(x, 0.35, [(200, -8), (900, 0), (3500, -7), (8000, -26)], 0.10, 407)


def small_speaker(x: np.ndarray) -> np.ndarray:
    return shape_once(x, [(180, -30), (420, -4), (900, 0), (3200, 2), (6000, -6), (10000, -30)])


## Voice of the model, language, speed, what it comes out of.
SPEAKERS = {
    "line_low": ("bf_emma", "en-gb", 0.94, pa_low),
    "line_sky": ("af_heart", "en-us", 0.96, pa_sky),
    "desk_low": ("am_michael", "en-us", 0.95, radio),
    "desk_sky": ("af_bella", "en-us", 0.95, radio),
    "desk_glare": ("af_nicole", "en-us", 1.08, radio),
    "cruiser": ("am_fenrir", "en-us", 1.05, radio),
    "walker": ("am_puck", "en-us", 1.03, radio),
    "robot": ("bm_george", "en-gb", 1.0, lambda x: radio(vocoded(x, 92.0, 0.42))),
    "robot_near": ("bm_george", "en-gb", 0.97, lambda x: small_speaker(vocoded(x, 92.0, 0.25))),
    "drone": ("af_kore", "en-us", 1.0, lambda x: small_speaker(vocoded(x, 168.0, 0.25))),
    "drone_net": ("af_kore", "en-us", 1.02, lambda x: radio(vocoded(x, 168.0, 0.4))),
    "hailer": ("bm_george", "en-gb", 0.9, hailer),
    "inspector": ("af_sarah", "en-us", 1.0, helmet),
    "lender": ("af_nicole", "en-us", 1.02, at_the_ear),
    "cook": ("am_onyx", "en-us", 0.98, over_a_counter),
}


def save_line(path: str, x: np.ndarray) -> str:
    """The loudest 400 ms of every line are as loud."""
    x = fade(trim(x, -52.0), 0.003, 0.04)
    x = x * db(-18.0 - loudness(x, 0.4))
    x = np.tanh(x / 0.8) * 0.8 if np.abs(x).max() > 0.7 else x
    os.makedirs(os.path.dirname(path), exist_ok=True)
    write_ogg(path, x[None], "2")
    return "%-30s %5.2f s  %5.1f LUFS  peak %5.1f" % (os.path.basename(path), len(x) / SR, loudness(x, 0.4),
            20.0 * np.log10(np.abs(x).max()))


def write_bank() -> None:
    names = sorted(SAID)
    out = ['[gd_resource type="Resource" script_class="VoiceBank" format=3]\n',
            '[ext_resource type="Script" path="res://core/sound/voice_bank.gd" id="bank"]',
            '[ext_resource type="Script" path="res://core/sound/voice_line.gd" id="line"]']
    out += ['[ext_resource type="AudioStream" path="res://assets/voices/%s/%s.ogg" id="%s"]'
            % (SAID[name][0], name, name) for name in names]
    for name in names:
        text = SAID[name][1].split("|")[0].replace('"', "'")
        out += ['\n[sub_resource type="Resource" id="line_%s"]' % name, 'script = ExtResource("line")', 'id = &"%s"' % name,
                'speaker = "%s"' % SPEAKERS_SAID[SAID[name][0]], 'text = "%s"' % text, 'stream = ExtResource("%s")' % name]
    out += ['\n[resource]', 'script = ExtResource("bank")', 'lines = Array[ExtResource("line")]([%s])'
            % ", ".join('SubResource("line_%s")' % name for name in names), '']
    with open(BANK, "w", encoding="utf-8") as file:
        file.write("\n".join(out))


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    reader = Reader(sys.argv[1])
    wanted = sys.argv[2:]
    for name, (speaker, text) in SAID.items():
        if wanted and not any(re.match(want, name) or want == speaker for want in wanted):
            continue
        voice, language, speed, comes_out_of = SPEAKERS[speaker]
        x = comes_out_of(reader.read(text.split("|")[-1], voice, language, speed))
        print(save_line(os.path.join(OUT, speaker, name + ".ogg"), x), flush=True)
    write_bank()


if __name__ == "__main__":
    main()

"""What make_sounds.py is made with: noise, hums, records cut into loops, rooms, loudness.

Everything that loops is built in the frequency domain over the whole length of the loop,
or crossfaded into itself, so there is no seam to be heard.
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
## (Hz, dB) pairs: how a filter goes.
Curve = list[tuple[float, float]]


def count(seconds: float) -> int:
    return int(round(seconds * SR))


def unit(x: np.ndarray) -> np.ndarray:
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-12)


def db(level: float) -> float:
    return 10.0 ** (level / 20.0)


def _gain(n: int, curve: Curve) -> np.ndarray:
    hz, level = zip(*curve)
    f = np.maximum(np.fft.rfftfreq(n, 1.0 / SR), 1.0)
    return 10.0 ** (np.interp(np.log2(f), np.log2(hz), level) / 20.0)


def shape(x: np.ndarray, curve: Curve) -> np.ndarray:
    """Filters a loop round its own seam."""
    return np.fft.irfft(np.fft.rfft(x) * _gain(len(x), curve), len(x))


def shape_once(x: np.ndarray, curve: Curve, tail: float = 0.05) -> np.ndarray:
    """Filters what has an end. The filter rings before a sound as well as after it, so
    there is room on both sides, and none of it comes round."""
    before = count(0.4)
    return shape(np.pad(x, (before, before + count(tail))), curve)[before:before + len(x) + count(tail)]


def noise(seconds: float, curve: Curve, seed: int) -> np.ndarray:
    n = count(seconds)
    random = np.random.default_rng(seed)
    waves = random.normal(size=n // 2 + 1) + 1j * random.normal(size=n // 2 + 1)
    return unit(np.fft.irfft(waves * _gain(n, curve), n))


def wide(seconds: float, curve: Curve, seed: int, common: float = 0.5) -> np.ndarray:
    """Noise in stereo: `common` of it is the same in both ears."""
    middle = noise(seconds, curve, seed)
    sides = [noise(seconds, curve, seed + 1), noise(seconds, curve, seed + 2)]
    return np.stack([unit(middle * common + side * (1.0 - common)) for side in sides])


def pipe(seconds: float, first: float, modes: int, width: float, curve: Curve, seed: int) -> np.ndarray:
    """Air in a pipe: noise that rings at every multiple of the first note of it."""
    n = count(seconds)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    ring = sum(1.0 / (1.0 + ((f - first * k) / (width * k ** 0.5)) ** 2) for k in range(1, modes + 1))
    random = np.random.default_rng(seed)
    waves = random.normal(size=f.size) + 1j * random.normal(size=f.size)
    return unit(np.fft.irfft(waves * _gain(n, curve) * (0.06 + ring), n))


def hum(seconds: float, notes: list[tuple[float, float, float]], seed: int) -> np.ndarray:
    """Notes of (Hz, dB, by how many Hz it wanders), each a whole number of waves long."""
    t = np.arange(count(seconds)) / SR
    random = np.random.default_rng(seed)
    out = np.zeros(t.size)
    for hz, level, wander in notes:
        turns = int(random.integers(1, 4))
        phase = 2.0 * np.pi * round(hz * seconds) * t / seconds
        phase += wander * seconds / turns * np.sin(2.0 * np.pi * turns * t / seconds + random.uniform(0.0, 6.28))
        out += db(level) * np.sin(phase + random.uniform(0.0, 6.28))
    return unit(out)


def swell(seconds: float, turns: list[int], depth_db: float, seed: int) -> np.ndarray:
    """Louder and quieter, so many times in the loop."""
    t = np.arange(count(seconds)) / SR
    random = np.random.default_rng(seed)
    wave_sum = sum(np.sin(2.0 * np.pi * k * t / seconds + random.uniform(0.0, 6.28)) for k in turns)
    return 10.0 ** (depth_db * wave_sum / np.sqrt(len(turns)) / 20.0)


def load(path: str, channels: int = 1) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", str(channels), "-ar", str(SR), "-f", "f32le", "-"],
            capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    return x if channels == 1 else x.reshape(-1, channels).T


def stretch(x: np.ndarray, ratio: float) -> np.ndarray:
    """Plays it `ratio` times as fast, higher by as much."""
    n = int(round(x.shape[-1] / ratio))
    waves = np.fft.rfft(x)
    out = np.zeros(waves.shape[:-1] + (n // 2 + 1,), complex)
    keep = min(out.shape[-1], waves.shape[-1])
    out[..., :keep] = waves[..., :keep]
    return np.fft.irfft(out, n) * n / x.shape[-1]


def loop(x: np.ndarray, seconds: float, start: float = 0.0, fade: float = 0.5) -> np.ndarray:
    """A part of a record whose end runs into its beginning."""
    n, f, at = count(seconds), count(fade), count(start)
    if x.shape[-1] < at + n + f:
        raise ValueError("the record is too short: %.2f s" % (x.shape[-1] / SR))
    out = x[..., at:at + n].copy()
    turn = np.linspace(0.0, np.pi / 2.0, f)
    out[..., :f] = out[..., :f] * np.sin(turn) + x[..., at + n:at + n + f] * np.cos(turn)
    return out


def scatter(seconds: float, pieces: list[np.ndarray], many: int, seed: int, spread_db: float = 8.0,
        speed: tuple[float, float] = (0.85, 1.15)) -> np.ndarray:
    """Pieces dropped here and there into a loop, over its seam as well."""
    n = count(seconds)
    random = np.random.default_rng(seed)
    out = np.zeros(n)
    for i in range(many):
        piece = stretch(pieces[int(random.integers(len(pieces)))], random.uniform(*speed))
        at = int((i + random.uniform(0.0, 0.9)) / many * n)
        np.add.at(out, (at + np.arange(len(piece))) % n, piece * db(-random.uniform(0.0, spread_db)))
    return out


def room(x: np.ndarray, seconds: float, curve: Curve, wet: float, seed: int, late: float = 0.0) -> np.ndarray:
    """What comes back from the walls, `late` seconds after."""
    n = count(seconds)
    t = np.arange(n) / SR
    back = np.random.default_rng(seed).normal(size=n) * np.exp(-6.9 * t / seconds)
    back = shape_once(back, curve, 0.0)
    back /= np.sqrt(np.sum(back ** 2))
    size = len(x) + n + count(late)
    far = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(np.pad(back, (count(late), 0)), size), size)
    return np.pad(x, (0, size - len(x))) + far * wet


def bell(hz: float, seconds: float, bright: float = 1.0) -> np.ndarray:
    t = np.arange(count(seconds)) / SR
    parts = [(1.0, 1.0, 1.0), (2.0, 0.42, 1.7), (2.98, 0.22 * bright, 2.8), (5.2, 0.10 * bright, 5.0)]
    out = sum(level * np.sin(2.0 * np.pi * hz * k * t) * np.exp(-t * 5.0 * fall / seconds) for k, level, fall in parts)
    return out * np.minimum(t / 0.004, 1.0)


def tune(notes: list[tuple[float, float]], seconds: float, bright: float = 1.0) -> np.ndarray:
    """Bells of (when, Hz)."""
    out = np.zeros(count(max(at for at, _ in notes) + seconds))
    for at, hz in notes:
        ring = bell(hz, seconds, bright)
        out[count(at):count(at) + len(ring)] += ring
    return out


def burst(seconds: float, attack: float, curve: Curve, seed: int, fall: float = 6.9) -> np.ndarray:
    """Noise that hits and dies away."""
    t = np.arange(count(seconds)) / SR
    return noise(seconds, curve, seed) * np.minimum(t / attack, 1.0) * np.exp(-fall * t / seconds)


def fade(x: np.ndarray, into: float = 0.002, out: float = 0.02) -> np.ndarray:
    a, b = (min(max(count(edge), 1), x.shape[-1]) for edge in (into, out))
    x = x.copy()
    x[..., :a] *= np.linspace(0.0, 1.0, a)
    x[..., -b:] *= np.linspace(1.0, 0.0, b) ** 2
    return x


def trim(x: np.ndarray, below: float = -46.0) -> np.ndarray:
    """Without the silence before and after."""
    loud = np.flatnonzero(np.abs(x) > np.abs(x).max() * db(below))
    return x[max(loud[0] - 40, 0):loud[-1] + 1]


def add(*parts: np.ndarray) -> np.ndarray:
    size = max(len(part) for part in parts)
    return sum(np.pad(part, (0, size - len(part))) for part in parts)


def after(seconds: float, x: np.ndarray) -> np.ndarray:
    return np.pad(x, (count(seconds), 0))


def _k_weighted(x: np.ndarray) -> np.ndarray:
    """As ears weigh it, ITU-R BS.1770."""
    n = x.shape[-1]
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(n, 1.0 / SR) / 48000.0)
    shelf = (1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z ** 2) \
            / (1.0 - 1.69065929318241 * z + 0.73248077421585 * z ** 2)
    high = (1.0 - 2.0 * z + z ** 2) / (1.0 - 1.99004745483398 * z + 0.99007225036621 * z ** 2)
    return np.fft.irfft(np.fft.rfft(x) * np.abs(shelf * high), n)


def loudness(x: np.ndarray, window: float = 0.0) -> float:
    """LUFS of all of it, or of the loudest `window` seconds."""
    power = np.atleast_2d(_k_weighted(x)) ** 2
    power = power.sum(axis=0)
    if window <= 0.0 or len(power) <= count(window):
        mean = power.sum() / max(len(power), count(window))
    else:
        total = np.concatenate([[0.0], np.cumsum(power)])
        mean = (total[count(window):] - total[:-count(window)]).max() / count(window)
    return -0.691 + 10.0 * np.log10(mean + 1e-12)


def write_ogg(path: str, x: np.ndarray, quality: str = "") -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(len(x)), "-i", "-",
            "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis",
            "-q:a", quality or ("4" if len(x) == 2 else "3"), path], input=x.T.astype(np.float32).tobytes(), check=True)


def save_loop(path: str, x: np.ndarray, lufs: float = -23.0) -> str:
    x = np.atleast_2d(x) * db(lufs - loudness(x))
    x = np.tanh(x * 0.9) / 0.9 if np.abs(x).max() > 0.9 else x
    os.makedirs(os.path.dirname(path), exist_ok=True)
    write_ogg(path, x)
    return "%-26s %5.2f s  %5.1f LUFS  peak %5.1f" % (os.path.basename(path), x.shape[-1] / SR, loudness(x),
            20.0 * np.log10(np.abs(x).max()))


def save_once(path: str, x: np.ndarray, lufs: float = -18.0, out: float = 0.03) -> str:
    """One sound, a WAV when it is short and an OGG when it is not. The loudest tenth of a
    second of all of them is as loud, unless it would clip."""
    x = fade(trim(x), out=min(out, len(x) / SR * 0.5))
    x = x * db(lufs - loudness(x, 0.1))
    peak = np.abs(x).max()
    if peak > 0.84:
        x *= 0.84 / peak
    os.makedirs(os.path.dirname(path), exist_ok=True)
    path += ".wav" if len(x) < SR else ".ogg"
    if path.endswith(".ogg"):
        write_ogg(path, x[None])
    else:
        with wave.open(path, "wb") as file:
            file.setparams((1, 2, SR, 0, "NONE", ""))
            file.writeframes((x * 32767.0).astype("<i2").tobytes())
    return "%-26s %5.2f s  %5.1f LUFS  peak %5.1f" % (os.path.basename(path), len(x) / SR, loudness(x, 0.1),
            20.0 * np.log10(np.abs(x).max()))

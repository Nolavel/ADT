#!/usr/bin/env python3
"""Makes assets/sounds/ out of CC0 records and arithmetic.

    python3 tools/sound_kit/make_sounds.py <folder with the unpacked records> [names...]

Needs numpy and ffmpeg. The records and where they come from are in docs/CREDITS.md; each
pack is unpacked into the folder named in PACKS. Nothing in the game calls this: what it
makes is committed. Loops come out at the same loudness, and so do single sounds: how loud
a thing is in the city is said in data/sound_bank.tres and nowhere else.
"""
import glob
import os
import sys

import numpy as np

from dsp import *

PACKS = {
    "scifi": "Kenney, Sci-Fi Sounds",
    "rpg": "Kenney, 50 RPG sound effects",
    "iface": "Kenney, Interface Sounds",
    "sfx2": "rubberduck, 100 CC0 SFX #2",
    "metalwood": "rubberduck, 100 CC0 metal and wood SFX",
    "loops": "rubberduck, 30 CC0 SFX loops",
    "snow": "Corsica_S, 42 snow and gravel footsteps",
    "hits": "Independent.nu, 37 hits/punches",
    "crowd": "StarNinjas, Crowd Shouting/Speaking Ambience",
    "cyber": "TinyWorlds, Scifi City - Ambient Loop",
    "storm": "Tsorthan Grove, Storm Arwen 2022",
    "rumble": "gmason, Underwater or space engine rumble",
    "sfx1": "rubberduck, 100 CC0 SFX",
    "drip": "Independent.nu, dripping water loop",
    "steam": "XilliX, steam release sounds",
    "boiler": "bart, steam boiler sound loop",
}
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sounds")
records = ""


def find(pack: str, name: str) -> list[str]:
    kinds = (".ogg", ".wav", ".flac", ".mp3")
    found = sorted(p for p in glob.glob(os.path.join(records, pack, "**", name), recursive=True) if p.endswith(kinds))
    if not found:
        raise FileNotFoundError("%s/%s, see PACKS and docs/CREDITS.md" % (pack, name))
    return found


def take(pack: str, name: str, channels: int = 1) -> np.ndarray:
    return load(find(pack, name)[0], channels)


# ------------------------------------------------------------------ what flies

def hover(seconds: float, note: float, body: np.ndarray, air: Curve, seed: int) -> np.ndarray:
    """Four fans that never agree on a note, the air they push, and an engine under it."""
    fans = []
    for k, level in ((1, -5.0), (2, -10.0), (3, -15.0), (4, -20.0)):
        fans += [(note * k * apart, level - 2.0 * i, 0.5 * k) for i, apart in enumerate((1.0, 1.017, 0.988))]
    fans += [(note * 8.03, -27.0, 5.0), (note * 8.11, -28.0, 6.0)]
    flutter = swell(seconds, [int(seconds * 9.0), int(seconds * 13.0) + 1], 1.6, seed)
    return unit(0.42 * hum(seconds, fans, seed) + 0.62 * noise(seconds, air, seed + 7) * flutter + 0.55 * unit(body))


def make_car() -> np.ndarray:
    body = loop(take("scifi", "spaceEngineSmall_001.ogg"), 4.4, 0.05)
    return hover(4.4, 176.0, shape(body, [(60, -9), (200, 0), (2500, 0), (9000, -24)]),
            [(50, -40), (150, -13), (420, -3), (900, 0), (2200, -8), (5000, -21), (9000, -38), (16000, -64)], 11)


def make_bus() -> np.ndarray:
    body = loop(take("scifi", "engineCircular_002.ogg"), 4.4, 0.05)
    return hover(4.4, 87.0, shape(body, [(40, -6), (120, 0), (700, -4), (2500, -22), (9000, -50)]),
            [(40, -30), (110, -8), (260, 0), (700, -4), (1800, -14), (5000, -31), (12000, -60)], 23)


def make_metro() -> np.ndarray:
    motors = hum(9.0, [(58, -5, .2), (87, -9, .3), (116, -4, .4), (174, -9, .5), (232, -13, .8), (464, -23, 2),
            (931, -29, 4), (1397, -35, 6)], 31)
    air = noise(9.0, [(35, -16), (80, -6), (240, 0), (700, -5), (1800, -15), (5000, -32), (12000, -62)], 32)
    return unit(0.55 * motors + 0.8 * air * swell(9.0, [31, 44, 58], 1.8, 33))


def make_wail() -> np.ndarray:
    """A BRPD cruiser that has been sent for somebody: two notes, four times over."""
    t = np.arange(count(4.4)) / SR
    step = 0.5 + 0.5 * np.tanh(14.0 * np.sin(2.0 * np.pi * t / 1.1))
    hz = 480.0 + 160.0 * step
    hz *= round(hz.mean() * 4.4) / (hz.mean() * 4.4)
    voice = np.tanh(2.6 * np.sin(2.0 * np.pi * np.cumsum(hz) / SR)) * swell(4.4, [31, 36], 0.8, 45)
    return shape(voice, [(200, -20), (500, 0), (1500, -3), (3500, -10), (8000, -30)])


def make_drone() -> np.ndarray:
    notes = []
    for rotor, hz in enumerate((212.0, 219.0, 226.5, 231.0)):
        notes += [(hz * k, -4.0 - 5.0 * k - rotor, 1.2 * k) for k in range(1, 9)]
    air = noise(3.6, [(150, -40), (500, -10), (1500, 0), (4000, -8), (9000, -26), (16000, -50)], 42)
    return unit(0.8 * hum(3.6, notes, 41) * swell(3.6, [25, 38], 1.5, 43) + 0.35 * air)


def make_artery() -> np.ndarray:
    """A stream of hovers heard from beside it: each comes, drops its note and goes."""
    seconds, many = 16.0, 20
    n = count(seconds)
    voice = make_car()
    random = np.random.default_rng(51)
    out = np.zeros(n)
    for i in range(many):
        speed, away = random.uniform(26.0, 46.0), random.uniform(18.0, 70.0)
        t = (np.arange(n) / SR - (i + random.uniform(0.0, 0.8)) / many * seconds + seconds / 2.0) % seconds - seconds / 2.0
        far = np.sqrt(away ** 2 + (speed * t) ** 2)
        closing = speed * speed * t / far
        note = random.uniform(0.8, 1.25) / (1.0 + closing / 343.0)
        order = np.argsort(t, kind="stable")
        heard = np.empty(n)
        heard[order] = np.interp(np.cumsum(note[order]) % len(voice), np.arange(len(voice)), voice)
        out += heard * (18.0 / far) * np.cos(np.pi * t / seconds) ** 2
    wash = noise(seconds, [(40, -22), (120, -6), (300, 0), (800, -7), (2000, -20), (6000, -44)], 52)
    return unit(shape(out, [(40, -8), (150, 0), (1200, -2), (4000, -16), (10000, -40)]) + 0.10 * wash * unit(out).std())


# ------------------------------------------------------------------ inside of it

def make_inside_metro() -> np.ndarray:
    rumble = wide(12.0, [(24, -9), (60, 0), (140, -5), (400, -17), (1000, -28), (4000, -48), (12000, -75)], 61)
    air = wide(12.0, [(150, -34), (450, -11), (1200, -9), (2600, -18), (6000, -36), (12000, -60)], 64, 0.3)
    motors = hum(12.0, [(58, -4, .2), (116, -3, .4), (174, -8, .5), (348, -17, 1), (696, -26, 3)], 67)
    rattle = [shape_once(trim(load(p)), [(300, -30), (900, 0), (3000, 0), (8000, -26)]) for p in find("metalwood", "metal_hit_0*")]
    ticks = scatter(12.0, rattle, 15, 68, 14.0, (0.7, 1.3))
    return rumble + 0.34 * air * swell(12.0, [9, 14, 23], 1.6, 66) + 0.26 * motors + 0.035 * ticks / np.abs(ticks).max() * 6.0


def make_inside_bus() -> np.ndarray:
    rumble = wide(9.0, [(28, -8), (70, 0), (170, -4), (450, -15), (1200, -28), (5000, -52)], 71)
    air = wide(9.0, [(200, -30), (600, -8), (1400, -10), (3000, -21), (8000, -44)], 74, 0.3)
    fans = hum(9.0, [(87, -3, .4), (88.4, -5, .5), (174, -8, .8), (261, -14, 1), (348, -20, 2)], 77)
    return rumble + 0.22 * air + 0.42 * fans * swell(9.0, [40, 71], 1.0, 78)


def make_inside_car() -> np.ndarray:
    rumble = wide(7.0, [(30, -10), (80, -1), (180, 0), (500, -13), (1500, -27), (6000, -52)], 81)
    air = wide(7.0, [(300, -26), (900, -7), (2000, -9), (4500, -20), (10000, -44)], 84, 0.25)
    fans = hum(7.0, [(88, -4, .4), (176, -3, .8), (179, -5, .8), (352, -13, 2), (704, -24, 4)], 87)
    return rumble + 0.20 * air + 0.36 * fans


def make_inside_tube() -> np.ndarray:
    left = pipe(8.0, 68.0, 14, 5.0, [(30, -14), (90, 0), (500, -4), (1500, -13), (5000, -28), (12000, -50)], 91)
    right = pipe(8.0, 68.0, 14, 5.0, [(30, -14), (90, 0), (500, -4), (1500, -13), (5000, -28), (12000, -50)], 92)
    rush = wide(8.0, [(200, -26), (900, -4), (2500, 0), (6000, -10), (14000, -34)], 93, 0.2)
    return np.stack([left, right]) * swell(8.0, [83, 97], 1.4, 95) + 0.30 * rush * swell(8.0, [11, 17, 26], 1.5, 96)


def make_inside_glass() -> np.ndarray:
    """A tube with a person in it: the air close to the ears, the glass that answers, a beat for every ring."""
    seconds = 8.0
    voice = [(40, -20), (140, -2), (420, 0), (1400, -9), (5000, -26), (12000, -50)]
    glass = np.stack([pipe(seconds, 104.0, 11, 7.0, voice, seed) for seed in (141, 142)])
    rush = wide(seconds, [(120, -22), (500, -6), (1600, 0), (4200, -5), (9000, -18), (15000, -38)], 143, 0.25)
    t = np.arange(count(seconds)) / SR
    rings = (0.5 + 0.5 * np.cos(2.0 * np.pi * 44.0 * t / seconds)) ** 6
    beat = noise(seconds, [(50, -12), (140, 0), (420, -8), (1200, -26), (6000, -60)], 144) * rings
    return 0.45 * glass * swell(seconds, [61, 73], 1.2, 145) + 0.55 * rush * swell(seconds, [9, 14, 23], 1.8, 146) \
            + 0.8 * beat


# ------------------------------------------------------------------ people and their things

def make_murmur() -> np.ndarray:
    """Three times the same crowd at three heights of voice: talk, and no word of it."""
    crowd = take("crowd", "*.ogg")
    out = np.zeros(count(22.0))
    for ratio, start, level in ((0.93, 0.4, 0.0), (1.06, 3.1, -2.0), (0.82, 1.7, -3.0)):
        part = stretch(crowd, ratio)
        out += db(level) * unit(np.roll(loop(np.tile(part, 2), 22.0, start, 1.5), count(start * 4.7)))
    return shape(out, [(90, -30), (180, -6), (350, 0), (1100, -2), (2400, -11), (5000, -28), (12000, -60)])


def make_stall() -> np.ndarray:
    seconds = 15.0
    n = count(seconds)
    random = np.random.default_rng(101)
    drops = np.zeros(n)
    at = random.integers(0, n, int(seconds * 420))
    drops[at] = random.pareto(2.6, at.size) * random.choice((-1.0, 1.0), at.size)
    spit = shape(drops, [(900, -44), (2400, -12), (4500, 0), (8000, -3), (13000, -14), (20000, -40)])
    hiss = noise(seconds, [(800, -36), (2500, -9), (5000, 0), (9000, -6), (15000, -24)], 102)
    pot = loop(take("loops", "water_boiling.ogg"), 3.75, 0.1, 0.4)
    pot = np.tile(pot, 4)[:n]
    clinks = [trim(load(p)) for p in find("rpg", "metalPot*.ogg")]
    clinks = [shape_once(c, [(200, -14), (900, 0), (5000, -4), (12000, -30)]) for c in clinks]
    kitchen = scatter(seconds, clinks, 7, 103, 10.0, (0.95, 1.3))
    spit = np.tanh(unit(spit) * 0.6)
    return 0.55 * unit(spit) * swell(seconds, [3, 7, 11], 2.6, 104) + 0.32 * hiss + 0.55 * unit(pot) \
            + 0.55 * kitchen / np.abs(kitchen).max() * 2.0


def make_pump() -> np.ndarray:
    stroke = take("loops", "pump_02.ogg")
    seconds = 2.0 * len(stroke) / SR
    stroke = shape(np.tile(stroke, 2), [(80, -14), (300, 0), (1500, -5), (4000, -18), (12000, -44)])
    motor = hum(seconds, [(49, -4, .1), (98, 0, .2), (147, -7, .3), (196, -12, .4), (392, -22, 1)], 105)
    water = noise(seconds, [(100, -10), (300, 0), (900, -6), (3000, -20), (9000, -44)], 106)
    size = min(len(stroke), len(motor), len(water))
    return 0.8 * unit(stroke[:size]) + 0.55 * motor[:size] + 0.25 * water[:size]


def make_vent() -> np.ndarray:
    """A fan behind a grille, one blade of it not quite straight."""
    air = noise(7.0, [(50, -14), (150, -2), (420, 0), (1100, -6), (3000, -17), (8000, -40)], 107)
    blades = hum(7.0, [(97, -3, .4), (98.2, -7, .5), (194, -6, .8), (291, -12, 1.2), (388, -18, 1.6)], 108)
    return 0.8 * air * swell(7.0, [43, 86], 1.3, 109) + 0.42 * blades


def make_station() -> np.ndarray:
    """The shaft of a tube: a column of air as long as a stratum."""
    air = pipe(10.0, 41.0, 18, 2.2, [(30, -10), (80, 0), (300, -8), (900, -20), (3000, -38), (10000, -64)], 111)
    top = noise(10.0, [(300, -30), (900, -8), (2200, 0), (5000, -14), (12000, -40)], 112)
    return air * swell(10.0, [2, 3, 5], 1.8, 113) + 0.14 * top * swell(10.0, [3, 8], 2.5, 114)


# ------------------------------------------------------------------ the city itself

def make_bed_low() -> np.ndarray:
    """Doggerland: under everything. The weight of the city above, and the ice below."""
    seconds = 44.0
    deep = shape(loop(take("rumble", "deep_rumble.ogg"), seconds, 5.0, 3.0), [(18, -30), (32, -3), (70, 0), (130, -10), (300, -40)])
    wash = wide(seconds, [(50, -18), (110, -4), (240, 0), (520, -8), (1100, -20), (3000, -42), (9000, -70)], 121, 0.4)
    swells = np.stack([swell(seconds, [3, 5, 8, 13], 3.2, 124), swell(seconds, [3, 5, 8, 13], 3.2, 125)])
    mains = hum(seconds, [(50, -2, .02), (100, 0, .04), (100.3, -4, .04), (150, -9, .05), (200, -12, .08), (300, -20, .1)], 126)
    return 0.75 * unit(deep) + 0.75 * wash * swells + 0.16 * mains


def make_bed_mid() -> np.ndarray:
    """The Manifold: ventilation, transformers, somebody's screens far away."""
    seconds = 40.0
    vents = wide(seconds, [(60, -14), (150, -3), (380, 0), (900, -6), (2200, -17), (6000, -36), (14000, -62)], 131, 0.35)
    swells = np.stack([swell(seconds, [2, 5, 7], 2.0, 134), swell(seconds, [2, 5, 7], 2.0, 135)])
    mains = hum(seconds, [(60, -5, .02), (120, 0, .04), (120.4, -3, .04), (180, -8, .06), (240, -11, .08), (480, -22, .2)], 136)
    screens = stretch(take("cyber", "*.ogg", 2), 0.94)
    screens = loop(np.tile(screens, 2), seconds, 0.0, 3.0)
    screens = np.stack([shape(side, [(70, -20), (200, -2), (900, 0), (2500, -9), (7000, -30)]) for side in screens])
    return 0.75 * vents * swells + 0.20 * mains + 0.42 * unit(screens)


def make_bed_high() -> np.ndarray:
    """The Glare: thin air, and glass that sings a little."""
    seconds = 42.0
    air = wide(seconds, [(80, -30), (250, -12), (700, -3), (1800, 0), (4200, -9), (9000, -24), (16000, -44)], 141, 0.25)
    swells = np.stack([swell(seconds, [2, 3, 7, 11], 3.4, 144), swell(seconds, [2, 3, 7, 11], 3.4, 145)])
    glass = np.stack([hum(seconds, [(220, -8, .05), (330, -9, .08), (440, -12, .1), (659, -16, .2), (988, -22, .3)], 146 + ear)
            * swell(seconds, [1, 2, 4], 4.0, 148 + ear) for ear in (0, 1)])
    low = wide(seconds, [(25, -12), (60, 0), (130, -8), (300, -26), (900, -60)], 150, 0.8)
    return 0.55 * air * swells + 0.20 * glass + 0.40 * low


def make_wind() -> np.ndarray:
    storm = loop(take("storm", "*.flac", 2), 46.0, 44.0, 4.0)
    storm = np.stack([shape(side, [(30, -34), (70, -12), (160, 0), (1200, 0), (3000, -5), (9000, -16)]) for side in storm])
    whistle = wide(46.0, [(300, -44), (520, -7), (640, 0), (780, -7), (1500, -40)], 153, 0.2)
    gusts = np.stack([swell(46.0, [3, 7, 11, 17], 5.0, 156), swell(46.0, [3, 7, 11, 17], 5.0, 157)])
    return unit(storm) + 0.16 * whistle * gusts


# ------------------------------------------------------------------ the belt and the ways into the caldera

def held(x: np.ndarray, top: float) -> np.ndarray:
    """Whoever has long rests between his strokes is made as loud as the others, and then the strokes are too much: they are bent down to `top`
    times what is heard on the average."""
    return top * np.tanh(unit(x) / top)


def blooping(seconds: float, many: int, low: float, high: float, seed: int) -> np.ndarray:
    """Bubbles: each a note that climbs while it dies."""
    random = np.random.default_rng(seed)
    pieces = []
    for i in range(24):
        long = random.uniform(0.03, 0.12)
        t = np.arange(count(long)) / SR
        note = np.exp(random.uniform(np.log(low), np.log(high)))
        pieces.append(fade(np.sin(2.0 * np.pi * note * (t + 0.5 * random.uniform(1.0, 4.0) * t * t)) * np.exp(-t / long * 5.0), 0.002, 0.01))
    return scatter(seconds, pieces, many, seed + 1, 14.0, (0.8, 1.25))


def make_stream() -> np.ndarray:
    """The channel beside the street: a hand deep, and warm."""
    water = loop(np.tile(take("sfx2", "*loop_water_02*"), 3), 16.0, 0.3, 0.8)
    water = shape(water, [(90, -30), (250, -10), (600, -2), (1500, 0), (4000, -6), (9000, -20)])
    return unit(water) * swell(16.0, [3, 5, 11], 1.6, 401) + 0.35 * unit(blooping(16.0, 150, 420.0, 1500.0, 402))


def make_river() -> np.ndarray:
    """The same water where all of it runs together, between two walls of rock."""
    water = loop(np.tile(take("sfx2", "*loop_water_01*"), 4), 18.0, 0.2, 0.8)
    water = shape(water, [(60, -16), (180, -3), (500, 0), (1600, -3), (5000, -13), (11000, -30)])
    low = noise(18.0, [(50, -14), (110, 0), (240, -4), (600, -20), (3000, -50)], 404)
    return unit(water) * swell(18.0, [2, 5, 7], 1.8, 405) + 0.40 * low * swell(18.0, [3, 4], 2.4, 406) \
            + 0.22 * unit(blooping(18.0, 110, 220.0, 800.0, 407))


def make_waterfall() -> np.ndarray:
    """Water over a wall eight metres high, and what it hits below."""
    water = shape(loop(np.tile(take("sfx2", "*loop_water_01*"), 4), 14.0, 0.9, 0.8), [(100, -14), (400, 0), (2500, 0), (7000, -5), (14000, -16)])
    spray = noise(14.0, [(300, -30), (1200, -6), (3500, 0), (8000, -4), (15000, -18)], 410)
    return 0.8 * unit(water) + 0.6 * spray * swell(14.0, [5, 9, 23], 1.5, 411)


def make_pool() -> np.ndarray:
    """A hot spring: slow bubbles from below, and somebody who moves in it now and then."""
    simmer = loop(np.tile(take("loops", "water_boiling.ogg"), 5), 17.0, 0.2, 0.5)
    simmer = stretch(np.tile(simmer, 2), 0.62)[:count(17.0)]
    simmer = loop(np.concatenate([simmer, simmer]), 17.0, 0.0, 1.0)
    simmer = shape(simmer, [(60, -20), (160, -2), (420, 0), (1200, -7), (3500, -22), (9000, -44)])
    laps = [shape_once(trim(load(p)), [(120, -14), (400, 0), (2500, -6), (7000, -26)]) for p in find("sfx1", "splash_0*.ogg")]
    laps = scatter(17.0, laps, 5, 413, 12.0, (0.45, 0.7))
    return held(0.9 * unit(simmer) + 0.45 * unit(blooping(17.0, 70, 120.0, 420.0, 414)) + 0.30 * unit(laps), 5.0)


def make_boiler() -> np.ndarray:
    """A fire behind an iron door, the plates of the boiler as they stretch, and a pipe that knocks."""
    seconds = 20.0
    drum = shape(loop(np.tile(take("boiler", "*.wav"), 2), seconds, 1.0, 1.0), [(35, -10), (80, 0), (220, -2), (700, -12), (2500, -30), (8000, -56)])
    fire = noise(seconds, [(60, -10), (180, 0), (500, -5), (1400, -15), (4000, -30), (10000, -52)], 420) * swell(seconds, [31, 47, 83], 3.0, 421)
    knocks = [shape_once(trim(load(p)), [(90, -8), (260, 0), (900, -4), (2500, -18), (6000, -40)]) for p in find("sfx2", "*metal_hit_0*.ogg")]
    return held(0.8 * unit(drum) + 0.55 * fire + 0.5 * unit(scatter(seconds, knocks, 6, 422, 9.0, (0.45, 0.75))), 5.0)


def make_fire() -> np.ndarray:
    """A fire in a barrel: it breathes in at the holes, and what is damp in it goes off."""
    seconds = 16.0
    draught = noise(seconds, [(40, -8), (110, 0), (300, -6), (900, -18), (3000, -34)], 433) * swell(seconds, [5, 9, 21], 3.0, 434)
    small = [shape_once(burst(0.018 + 0.006 * i, 0.0006, [(500, -14), (1800, 0), (5000, -3), (11000, -12)], 435 + i), [(300, -20), (2000, 0), (9000, -6)]) for i in range(8)]
    big = [burst(0.07 + 0.02 * i, 0.001, [(200, -8), (700, 0), (2600, -4), (8000, -16)], 445 + i) for i in range(4)]
    return held(0.55 * unit(draught) + 0.55 * unit(scatter(seconds, small, 120, 450, 12.0, (0.7, 1.4))) + 0.55 * unit(scatter(seconds, big, 15, 451, 9.0, (0.7, 1.3))), 5.0)


def make_steam() -> np.ndarray:
    """A valve that leaks all the time and lets go three times a round."""
    seconds = 19.0
    leak = noise(seconds, [(700, -34), (2200, -10), (5200, 0), (9000, -3), (15000, -14)], 430)
    puffs = [shape_once(load(p), [(200, -16), (900, -3), (3000, 0), (9000, -5), (15000, -16)]) for p in find("steam", "*.wav")]
    puffs = [p * np.minimum(1.0, np.arange(len(p)) / count(0.08)) * np.exp(-np.arange(len(p)) / count(0.55)) for p in puffs]
    return held(0.22 * leak * swell(seconds, [4, 9], 2.0, 431) + 1.0 * unit(scatter(seconds, puffs, 3, 432, 5.0, (0.8, 1.05))), 4.0)


def make_drip() -> np.ndarray:
    """Drops from a ceiling of rock."""
    drops = take("drip", "*.flac")
    drops = drops[:count(19.0) + count(0.6)]
    return held(shape(loop(drops, 19.0, 0.0, 0.6), [(250, -60), (500, -24), (900, -3), (2500, 0), (8000, -4), (15000, -14)]), 5.0)


def howl(seconds: float, notes: list[tuple[float, float]], seed: int) -> np.ndarray:
    """What wind does to a rope or a slit: a note of nothing but air, that comes and goes by itself."""
    out = np.zeros(count(seconds))
    for i, (hz, level) in enumerate(notes):
        band = noise(seconds, [(hz * 0.86, -50), (hz * 0.975, -4), (hz, 0), (hz * 1.025, -4), (hz * 1.16, -50)], seed + 2 * i)
        out += db(level) * band * swell(seconds, [2 + i, 5 + i, 9 + 2 * i], 5.5, seed + 2 * i + 1)
    return out


def make_nets() -> np.ndarray:
    """The nets above the rampart: steel ropes in the wind, and shackles that knock."""
    ticks = [shape_once(trim(load(p)), [(500, -30), (1500, 0), (5000, -3), (12000, -20)]) for p in find("sfx2", "*metal_0*.ogg")]
    gale = noise(22.0, [(80, -14), (240, 0), (700, -7), (2000, -22), (7000, -46)], 440) * swell(22.0, [2, 3, 7], 4.0, 441)
    return 0.8 * unit(howl(22.0, [(312, -2), (371, 0), (468, -5), (742, -13)], 442)) + 0.55 * gale \
            + 0.16 * unit(scatter(22.0, ticks, 22, 450, 14.0, (1.1, 1.7)))


def make_gates() -> np.ndarray:
    """Wind through a hundred red gates: old wood that works, paper lamps that knock against it."""
    wood = [shape_once(trim(load(p)), [(120, -16), (350, 0), (1400, -3), (5000, -20)]) for p in find("sfx2", "*wood_0*.ogg")]
    gale = noise(24.0, [(70, -16), (200, 0), (520, -4), (1500, -15), (5000, -36)], 455) * swell(24.0, [2, 3, 5], 4.6, 456)
    return held(0.8 * gale + 0.35 * unit(howl(24.0, [(196, 0), (262, -6)], 457)) + 0.34 * unit(scatter(24.0, wood, 13, 461, 12.0, (0.6, 0.95))), 5.0)


def make_slit() -> np.ndarray:
    """Seven hundred metres of slit with the sea at one end: the mountain breathes through it like a pipe of an organ."""
    air = pipe(26.0, 36.7, 14, 1.1, [(28, -8), (74, 0), (150, -3), (300, -12), (700, -30), (3000, -60)], 465)
    voice = howl(26.0, [(110, 0), (165, -5), (220, -9), (330, -17)], 466)
    return unit(air) * swell(26.0, [1, 2, 3], 3.0, 475) + 0.75 * unit(voice)


def make_glasshouse() -> np.ndarray:
    """Pumps for the feed, a fan that turns the warm air over, a mister, drops on leaves."""
    fan = noise(18.0, [(60, -12), (140, 0), (380, -4), (1000, -16), (4000, -40)], 480) * swell(18.0, [54, 108], 1.0, 481)
    mist = noise(18.0, [(1500, -30), (4000, -4), (7000, 0), (12000, -8)], 482)
    gate = np.clip(np.sin(2.0 * np.pi * 3.0 * np.arange(count(18.0)) / count(18.0)) * 6.0, 0.0, 1.0)
    drops = shape(loop(take("drip", "*.flac"), 18.0, 0.8, 0.6), [(500, -50), (1200, -4), (3500, 0), (11000, -8)])
    return held(0.55 * fan + 0.13 * mist * gate + 0.5 * unit(drops) \
            + 0.22 * hum(18.0, [(50, 0, .05), (100, -3, .1), (150, -10, .2), (250, -16, .4)], 483), 5.0)


def make_canvas() -> np.ndarray:
    """A big cloth that the wind lifts and drops."""
    cloth = [shape_once(trim(take("rpg", "cloth%d.ogg" % i)), [(60, -6), (180, 0), (800, -3), (3000, -12), (9000, -30)]) for i in (1, 2, 3, 4)]
    gale = noise(18.0, [(60, -10), (170, 0), (480, -6), (1500, -20), (6000, -44)], 490) * swell(18.0, [2, 5, 7], 4.0, 491)
    return held(0.6 * gale + 0.75 * unit(scatter(18.0, cloth, 21, 492, 11.0, (0.4, 0.7))), 5.0)


def make_neon() -> np.ndarray:
    """A sign that has not been looked after: the mains in the glass, and a contact that sticks."""
    buzz = hum(13.0, [(100, 0, .02), (200, -3, .03), (300, -7, .05), (400, -8, .08), (600, -13, .1), (900, -17, .2), (1500, -20, .4), (3100, -27, .8)], 495)
    random = np.random.default_rng(496)
    lit = np.ones(count(13.0))
    for at in (2.1, 2.24, 2.31, 7.9, 8.02, 10.6):
        lit[count(at):count(at + random.uniform(0.03, 0.11))] = 0.12
    return buzz * lit


def bells(seconds: float, strokes: list[tuple[float, float, float]], bright: float) -> np.ndarray:
    """When, which note, how much softer."""
    out = np.zeros(count(seconds))
    for at, hz, level in strokes:
        stroke = db(level) * fade(bell(hz, 14.0, bright), 0.002, 4.0)
        np.add.at(out, (count(at) + np.arange(len(stroke))) % len(out), stroke)
    return out


def make_rest() -> np.ndarray:
    """In the quiet rock: a bowl that somebody strikes, and long nothing after it."""
    return held(bells(48.0, [(3.0, 174.6, 0.0), (26.5, 233.1, -5.0)], 0.35) + 0.004 * noise(48.0, [(100, 0), (600, -10), (3000, -40)], 498), 5.0)


def make_teahouse() -> np.ndarray:
    """At the top of the red steps: small bells under the eaves, and the gong once a round."""
    random = np.random.default_rng(500)
    notes = (1046.5, 1174.7, 1396.9, 1568.0, 1760.0)
    small = [(random.uniform(0.0, 42.0), notes[int(random.integers(5))], -20.0 - random.uniform(0.0, 9.0)) for _ in range(17)]
    gong = stretch(trim(take("sfx1", "gong_01.ogg")), 0.42)
    gong = gong * np.exp(-np.arange(len(gong)) / count(1.6))
    out = bells(42.0, small, 0.7)
    np.add.at(out, (count(12.0) + np.arange(len(gong))) % len(out), 0.9 * gong / np.abs(gong).max())
    return held(out, 5.0)


# ------------------------------------------------------------------ once

FAR: Curve = [(60, -8), (200, 0), (900, -4), (2500, -16), (7000, -40)]


def make_ice(seed: int) -> np.ndarray:
    """Ice a metre thick cracks a mile away: the high notes run ahead of the low ones."""
    random = np.random.default_rng(160 + seed)
    out = np.zeros(count(2.4))
    for i in range(int(random.integers(1, 4))):
        long = random.uniform(0.28, 0.6)
        t = np.arange(count(long)) / SR
        top, low = random.uniform(1800.0, 3600.0), random.uniform(170.0, 330.0)
        hz = low + (top - low) * np.exp(-t / long * random.uniform(5.0, 8.0))
        chirp = np.sin(2.0 * np.pi * np.cumsum(hz) / SR) * np.exp(-t * 4.2 / long) * np.minimum(t / 0.003, 1.0)
        at = count(random.uniform(0.0, 0.25) + i * random.uniform(0.18, 0.7))
        out[at:at + len(chirp)] += chirp * db(-6.0 * i)
    crack = burst(0.10, 0.001, [(200, -14), (900, 0), (3500, -3), (9000, -18)], 170 + seed)
    boom = burst(1.6, 0.02, [(20, -8), (45, 0), (90, -5), (220, -26), (700, -60)], 180 + seed, 5.0)
    dry = add(out, 0.12 * crack, after(0.05, 0.30 * boom))
    return room(dry, 3.4, FAR, 0.9, 190 + seed, 0.09)


def make_steel(seed: int) -> np.ndarray:
    """The city shifts its weight."""
    names = ("metal_spring_01", "metal_sheet_03", "metal_open_01", "metal_falling_02", "metal_sheet_06")
    piece = stretch(trim(take("metalwood", names[seed] + ".ogg")), (0.24, 0.20, 0.27, 0.30, 0.18)[seed])
    piece = shape_once(piece, [(40, -16), (110, 0), (600, -3), (1600, -18), (5000, -50)])
    return room(piece * np.minimum(np.arange(len(piece)) / count(0.05), 1.0), 4.5, FAR, 1.4, 200 + seed, 0.12)


def make_siren(seed: int) -> np.ndarray:
    seconds = 7.0
    t = np.arange(count(seconds)) / SR
    hz = (560.0 + 150.0 * np.sin(2.0 * np.pi * t / 2.6)) if seed == 0 else np.where(t % 1.1 < 0.55, 466.0, 622.0)
    voice = np.tanh(2.2 * np.sin(2.0 * np.pi * np.cumsum(hz) / SR)) * np.sin(np.pi * t / seconds) ** 1.2
    return room(shape_once(voice, FAR), 3.6, FAR, 1.6, 210 + seed, 0.15)


def make_ring(seed: int) -> np.ndarray:
    """A car goes through a hoop: there are no rails to knock, only this."""
    t = np.arange(count(0.7)) / SR
    puff = np.exp(-((t - 0.13) / 0.052) ** 2)
    low = np.sin(2.0 * np.pi * (62.0 - 26.0 * t) * t) * np.exp(-((t - 0.16) / 0.085) ** 2)
    air = noise(0.7, [(60, -10), (180, 0), (700, -4), (2200, -16), (7000, -40)], 220 + seed) * puff
    return 0.9 * low + 0.55 * air


def make_doors(opens: bool, seed: int) -> np.ndarray:
    gas = stretch(take("scifi", "doorOpen_00%d.ogg" % seed), 0.42)
    gas = shape_once(gas, [(300, -30), (900, -4), (3000, 0), (7000, -9), (14000, -30)])
    slide = burst(1.0, 0.25, [(80, -20), (240, 0), (900, -6), (3000, -22)], 230 + seed, 3.5)
    slab = trim(take("sfx2", "sfx100v2_door_03.ogg"))
    slab = shape_once(slab, [(40, -6), (90, 0), (900, -4), (4000, -14), (12000, -40)])
    if opens:
        return add(0.8 * unit(gas) * 0.2, after(0.12, 0.10 * unit(slide)), after(1.0, 0.35 * slab))
    return add(0.10 * unit(slide), after(0.75, 0.8 * unit(gas) * 0.16), after(1.02, 0.7 * slab))


def make_paid() -> np.ndarray:
    return tune([(0.0, 1174.7), (0.085, 1760.0)], 0.55, 1.4)


def make_refused() -> np.ndarray:
    t = np.arange(count(0.42)) / SR
    gate = ((t < 0.15) | ((t > 0.21) & (t < 0.40))).astype(float)
    gate = np.convolve(gate, np.ones(220) / 220.0, "same")
    buzz = sum(np.sin(2.0 * np.pi * 138.0 * k * t) / k for k in (1, 2, 3, 5, 7)) + 0.6 * np.sin(2.0 * np.pi * 146.0 * t)
    return buzz * gate


def make_on_air() -> np.ndarray:
    """His own Votive, and it is about him: two notes that do not agree, twice, and something that hums under it."""
    notes = tune([(0.0, 466.2), (0.17, 329.6), (0.52, 466.2), (0.69, 311.1)], 1.9, 0.7)
    t = np.arange(len(notes)) / len(notes)
    under = sum(np.sin(2.0 * np.pi * hz * 1.9 * t) * level for hz, level in ((77.8, 1.0), (78.6, 0.8), (116.5, 0.5), (155.6, 0.25)))
    return fade(0.9 * unit(notes) + 0.45 * unit(under) * np.minimum(t * 12.0, 1.0) * (1.0 - t) ** 1.4, 0.004, 0.12)


def make_off_air() -> np.ndarray:
    """It lets go of him: one breath out and up."""
    return fade(0.8 * unit(tune([(0.0, 392.0), (0.19, 587.3)], 1.4, 0.35)), 0.01, 0.2)


def make_shutter() -> np.ndarray:
    """A picture is taken: two leaves of a shutter, and a charge that runs up after it."""
    leaf = [(300, -14.0), (1800, -2.0), (4200, 0.0), (9000, -10.0), (14000, -30.0)]
    n = count(0.5)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for at, level, seed in ((0.0, 1.0, 5), (0.075, 0.7, 6)):
        click = burst(0.05, 0.0006, leaf, seed, 9.0)
        out[count(at):count(at) + len(click)] += level * unit(click)
    return fade(out + 0.07 * np.sin(2.0 * np.pi * (2600.0 * t + 2100.0 * t * t)) * np.minimum(t * 20.0, 1.0) * np.exp(-6.0 * t), 0.0005, 0.08)


def make_watcher_turns() -> np.ndarray:
    """An eye of the city turns to him: something small that runs on oil, and stops."""
    t = np.arange(count(0.55)) / SR
    note = 2.0 * np.pi * np.cumsum(190.0 + 240.0 * np.sin(np.pi * np.minimum(t / 0.42, 1.0))) / SR
    run = np.sin(note) + 0.5 * np.sin(2.01 * note) + 0.22 * np.sin(5.03 * note)
    return fade(unit(run * np.sin(np.pi * np.minimum(t / 0.5, 1.0)) ** 0.7) * 0.7, 0.01, 0.08)


def make_lock_turns() -> np.ndarray:
    """In the dark, close by: a bolt draws back, waits, and goes home again. Somebody breathes out."""
    t = np.arange(count(1.9)) / SR
    out = np.zeros(len(t))
    rng = np.random.default_rng(71)
    for at, high, loud in [(0.10, 2100.0, 0.55), (0.17, 1300.0, 1.0), (0.98, 1700.0, 0.6), (1.06, 900.0, 0.9)]:
        on = np.maximum(t - at, 0.0)
        hit = (t >= at) * np.exp(-on * 95.0)
        ring = (t >= at) * np.exp(-on * 26.0)
        out += loud * (hit * rng.standard_normal(len(t)) * 0.5 + ring * (np.sin(2 * np.pi * high * on) + 0.6 * np.sin(2 * np.pi * high * 1.47 * on) + 0.5 * np.sin(2 * np.pi * 180.0 * on)) * 0.35)
    hum = np.sin(2 * np.pi * 61.0 * t) * np.sin(np.pi * np.minimum(t / 1.9, 1.0)) ** 2 * 0.10
    return fade(unit(out + hum) * 0.8, 0.004, 0.25)


def make_heart_beats() -> np.ndarray:
    """One's own heart, from the inside: two dull knocks, the second one shorter, and the blood after them."""
    t = np.arange(count(0.62)) / SR
    rng = np.random.default_rng(83)
    out = np.zeros(len(t))
    for at, note, loud, fall in [(0.02, 58.0, 1.0, 17.0), (0.21, 74.0, 0.62, 24.0)]:
        on = np.maximum(t - at, 0.0)
        phase = 2 * np.pi * (note * on + 9.0 * (1.0 - np.exp(-on * 40.0)) / 40.0 * 6.0)
        out += (t >= at) * loud * np.exp(-on * fall) * (np.sin(phase) + 0.35 * np.sin(2.01 * phase))
    rush = np.convolve(rng.standard_normal(len(t)), np.ones(90) / 90, "same")
    out += rush * np.exp(-np.maximum(t - 0.05, 0.0) * 7.0) * (t > 0.05) * 0.5
    return fade(unit(out) * 0.8, 0.004, 0.12)


def make_curtain_drops() -> np.ndarray:
    """Light that comes down a hand's breadth and catches: a relay, a buzz that gives way, a knock."""
    t = np.arange(count(0.55)) / SR
    rng = np.random.default_rng(81)
    relay = np.exp(-t * 160.0) * rng.standard_normal(len(t)) * 0.8
    note = 236.0 - 70.0 * np.minimum(t / 0.32, 1.0)
    phase = 2 * np.pi * np.cumsum(note) / SR
    buzz = np.tanh(2.6 * np.sin(phase)) * 0.30 + np.sin(phase * 3.02) * 0.10
    buzz *= np.minimum(t / 0.02, 1.0) * np.clip((0.36 - t) / 0.05, 0.0, 1.0) * (0.75 + 0.25 * np.sign(np.sin(2 * np.pi * 47.0 * t)))
    on = np.maximum(t - 0.34, 0.0)
    knock = (t >= 0.34) * np.exp(-on * 38.0) * (np.sin(2 * np.pi * 142.0 * on) + 0.5 * np.sin(2 * np.pi * 410.0 * on))
    return fade(unit(relay + buzz + knock * 0.7) * 0.8, 0.002, 0.08)


def make_case_calls() -> np.ndarray:
    """A case that has lost its owner asks twice, going up, and gets no answer."""
    t = np.arange(count(0.62)) / SR
    out = np.zeros(len(t))
    for at, low, high in [(0.0, 740.0, 990.0), (0.24, 880.0, 1320.0)]:
        on = np.clip(t - at, 0.0, 0.17)
        note = low + (high - low) * (on / 0.17) ** 1.5
        phase = 2 * np.pi * np.cumsum(note) / SR
        swell = np.maximum(np.sin(np.pi * on / 0.17), 0.0)
        out += np.sin(phase) * swell ** 1.2 + 0.22 * np.sin(2 * phase) * swell ** 2
    return fade(unit(out) * 0.7, 0.003, 0.1)


def make_gust() -> np.ndarray:
    """A hover goes over too low: a wall of air, a slap in the middle of it, and dust that runs on."""
    t = np.arange(count(2.1)) / SR
    rng = np.random.default_rng(91)
    noise = rng.standard_normal(len(t))
    low = np.convolve(noise, np.ones(220) / 220, "same")
    mid = np.convolve(noise, np.ones(26) / 26, "same") - np.convolve(noise, np.ones(160) / 160, "same")
    high = noise - np.convolve(noise, np.ones(7) / 7, "same")
    swell = np.where(t < 0.16, (t / 0.16) ** 2, np.exp(-(t - 0.16) * 2.6))
    out = unit(low) * swell * 1.0 + unit(mid) * swell * 0.8
    out += unit(high) * np.where(t < 0.3, t / 0.3, np.exp(-(t - 0.3) * 1.9)) * 0.16 * (0.7 + 0.3 * np.sin(2 * np.pi * 11.0 * t))
    on = np.maximum(t - 0.13, 0.0)
    out += (t >= 0.13) * np.exp(-on * 16.0) * np.sin(2 * np.pi * (64.0 * on + 5.0 * np.exp(-on * 20.0))) * 0.7
    return fade(unit(out) * 0.85, 0.004, 0.5)


def make_stall_rattles() -> np.ndarray:
    """A roof on two posts, pots on a board: everything loose begins to chatter, faster and louder."""
    t = np.arange(count(2.9)) / SR
    rng = np.random.default_rng(92)
    out = np.zeros(len(t))
    at = 0.0
    while at < 2.6:
        part = at / 2.6
        loud = (0.10 + 0.9 * part ** 1.6) * rng.uniform(0.5, 1.0)
        note = rng.choice([310.0, 530.0, 1240.0, 2150.0, 3300.0], p=[0.3, 0.25, 0.2, 0.15, 0.1])
        on = np.maximum(t - at, 0.0)
        ring = np.exp(-on * rng.uniform(38.0, 90.0)) * (np.sin(2 * np.pi * note * on) + 0.5 * np.sin(2 * np.pi * note * 1.58 * on))
        out += (t >= at) * loud * (ring + np.exp(-on * 400.0) * rng.standard_normal(len(t)) * 0.4)
        at += rng.uniform(0.6, 1.4) * (0.085 - 0.055 * part)
    return fade(unit(out) * 0.75, 0.01, 0.3)


def make_pouch_lands() -> np.ndarray:
    """Something soft, warm and wet, flat on."""
    t = np.arange(count(0.4)) / SR
    rng = np.random.default_rng(93)
    slap = np.convolve(rng.standard_normal(len(t)), np.ones(9) / 9, "same") * np.exp(-t * 55.0)
    thud = np.sin(2 * np.pi * 118.0 * t) * np.exp(-t * 34.0)
    wet = np.sin(2 * np.pi * np.cumsum(420.0 + 260.0 * np.sin(2 * np.pi * 13.0 * t)) / SR) * np.exp(-np.maximum(t - 0.05, 0.0) * 22.0) * (t > 0.05)
    return fade(unit(unit(slap) * 0.9 + thud * 0.7 + wet * 0.16) * 0.8, 0.001, 0.1)


def make_psst() -> np.ndarray:
    """Breath between teeth, through a door: a stop, and then long and sharp."""
    t = np.arange(count(0.55)) / SR
    rng = np.random.default_rng(94)
    noise = rng.standard_normal(len(t))
    sharp = noise - np.convolve(noise, np.ones(7) / 7, "same")
    stop = np.exp(-t * 90.0)
    hiss = np.clip((t - 0.06) / 0.05, 0.0, 1.0) * np.clip((0.44 - t) / 0.05, 0.0, 1.0)
    tick = np.exp(-np.maximum(t - 0.47, 0.0) * 110.0) * (t > 0.47)
    return fade(unit(sharp * (0.55 * stop + 0.8 * hiss + 0.7 * tick)) * 0.7, 0.001, 0.03)


def make_night_lines() -> np.ndarray:
    """What goes through a bad sleep: a picture that will not stand still, heard through the wall of one's head."""
    t = np.arange(count(2.7)) / SR
    rng = np.random.default_rng(72)
    noise = np.cumsum(rng.standard_normal(len(t)))
    noise = np.diff(noise - np.convolve(noise, np.ones(400) / 400, "same"), prepend=0.0)
    gate = np.repeat((rng.random(len(t) // (SR // 14) + 1) > 0.55).astype(float), SR // 14)[:len(t)]
    gate = np.convolve(gate, np.ones(300) / 300, "same")
    whine = np.sin(2 * np.pi * (3150.0 * t + 6.0 * np.sin(2 * np.pi * 0.7 * t))) * 0.05
    low = np.sin(2 * np.pi * 50.0 * t) + 0.5 * np.sin(2 * np.pi * 100.0 * t)
    return fade(unit(noise / np.max(np.abs(noise)) * gate * 0.5 + whine * (0.3 + gate) + low * 0.16) * 0.7, 0.3, 0.7)


def make_watcher_has_him() -> np.ndarray:
    """It has what it wanted: a glass that is struck, and the same a little higher."""
    return fade(unit(tune([(0.0, 1174.7), (0.11, 1396.9)], 1.3, 1.0)), 0.002, 0.2)


def make_watcher_breaks() -> np.ndarray:
    """One is put out: a bulb, its pieces on the floor, and a note that runs down."""
    n = count(1.3)
    t = np.arange(n) / SR
    out = 1.4 * unit(burst(1.3, 0.0005, [(300, -12.0), (2500, 0.0), (7000, 2.0), (15000, -8.0)], 11, 16.0))[:n]
    roll = np.random.default_rng(12)
    for at in np.sort(roll.uniform(0.05, 0.75, 22)):
        ring = bell(float(roll.uniform(2400.0, 6800.0)), 0.25, 0.8)
        first = count(float(at))
        out[first:first + len(ring)] += 0.30 * (1.0 - at) * unit(ring)[:n - first]
    down = np.sin(2.0 * np.pi * np.cumsum(620.0 * np.exp(-2.6 * t) + 40.0) / SR) * np.exp(-3.0 * t)
    return fade(out + 0.5 * down, 0.0005, 0.2)


def make_lender_jingle() -> np.ndarray:
    """Three notes one would hum along with, and the last is a little flat."""
    return fade(0.9 * unit(tune([(0.0, 784.0), (0.13, 987.8), (0.26, 1568.0), (0.44, 1155.0)], 1.5, 0.8)), 0.003, 0.25)


def make_knows() -> np.ndarray:
    """Somebody has seen that face before: one short low stroke."""
    return fade(unit(tune([(0.0, 155.6), (0.05, 220.0)], 0.7, 0.9)), 0.002, 0.1)


def make_gasp(seed: int) -> np.ndarray:
    """Somebody has seen it: a breath that goes in, short, and stays there."""
    t = np.arange(count(0.42)) / SR
    noise = np.random.default_rng(140 + seed).standard_normal(len(t))
    up = np.clip(t / 0.3, 0.0, 1.0)
    out = np.zeros(len(t))
    for low, high, level in ((620.0, 980.0, 1.0), (1500.0, 2300.0, 0.75), (2700.0, 3600.0, 0.4)):
        ## The mouth opens as it goes in, and what it sounds like goes up.
        at = 2.0 * np.pi * np.cumsum((low + (high - low) * up) * (1.0 + 0.06 * (seed - 1))) / SR
        slow = np.convolve(noise, np.ones(160) / 160, "same")
        other = np.convolve(np.roll(noise, 7000), np.ones(160) / 160, "same")
        out += level * (slow * np.sin(at) + other * np.cos(at))
    return fade(unit(out * np.minimum(t / 0.05, 1.0) * np.where(t < 0.27, 0.35 + 2.4 * t, np.exp(-(t - 0.27) * 34.0))) * 0.8, 0.004, 0.03)


def make_votive_aims() -> np.ndarray:
    """It looks for him: something very small that runs up and does not get there."""
    t = np.arange(count(0.6)) / SR
    note = 2.0 * np.pi * np.cumsum(900.0 + 1900.0 * np.minimum(t / 0.5, 1.0) ** 1.6) / SR
    ticks = (np.sin(2.0 * np.pi * np.cumsum(14.0 + 46.0 * t / 0.6) / SR) > 0.2).astype(float)
    ticks = np.convolve(ticks, np.ones(160) / 160, "same")
    return fade(unit((np.sin(note) + 0.3 * np.sin(2.0 * note)) * (0.3 + 0.7 * ticks) * np.minimum(t / 0.2, 1.0)) * 0.6, 0.004, 0.05)


def make_votive_lowers() -> np.ndarray:
    """It had nobody before it: the same, and down again."""
    t = np.arange(count(0.5)) / SR
    note = 2.0 * np.pi * np.cumsum(1500.0 * np.exp(-3.4 * t) + 210.0) / SR
    return fade(unit((np.sin(note) + 0.25 * np.sin(2.0 * note)) * np.exp(-4.0 * t)) * 0.6, 0.004, 0.08)


def make_votive_checks() -> np.ndarray:
    """One is held against another: two dry ticks, a little way apart, and a hum between them."""
    n = count(0.5)
    t = np.arange(n) / SR
    out = 0.10 * np.sin(2.0 * np.pi * 410.0 * t) * np.clip(t / 0.05, 0.0, 1.0) * np.clip((0.34 - t) / 0.05, 0.0, 1.0)
    for at, seed, high in ((0.0, 31, 0.0), (0.30, 32, 3.0)):
        tick = burst(0.05, 0.0005, [(300, -20.0), (1600, 0.0), (3800, -4.0 + high), (9000, -18.0)], seed, 5.0)
        out[count(at):count(at) + len(tick)] += unit(tick)
    return fade(out, 0.0005, 0.06)


def make_votive_sends() -> np.ndarray:
    """A piece of it has gone: one short hard beat."""
    return fade(unit(tune([(0.0, 622.3), (0.045, 932.3)], 0.22, 0.35)) * 0.8, 0.002, 0.06)


def make_hunter_runs() -> np.ndarray:
    """He makes off, and now they run: a stroke, and a harder one under it."""
    return fade(unit(tune([(0.0, 220.0), (0.10, 146.8), (0.20, 110.0)], 0.7, 1.0)), 0.002, 0.1)


def make_hunter_loses() -> np.ndarray:
    """He is gone: breath let out through the nose, and the tongue against the teeth."""
    t = np.arange(count(0.7)) / SR
    noise = np.random.default_rng(151).standard_normal(len(t))
    soft = np.convolve(noise, np.ones(26) / 26, "same")
    out = unit(soft * np.clip(t / 0.06, 0.0, 1.0) * np.exp(-6.5 * t)) * 0.7
    click = burst(0.05, 0.0007, [(300, -12.0), (1400, 0.0), (2600, -2.0), (7000, -14.0)], 33, 7.0)
    out[count(0.46):count(0.46) + len(click)] += unit(click)
    return fade(out, 0.004, 0.06)


def make_votive(seed: int) -> np.ndarray:
    """What a Votive says to another: talk as fast as light through a hair."""
    talk = take("scifi", "computerNoise_00%d.ogg" % seed)
    talk = talk[count(0.4 + seed * 0.7):][:count(0.62)]
    beat = (np.sin(2.0 * np.pi * 17.0 * np.arange(len(talk)) / SR + seed) > -0.35).astype(float)
    beat = np.convolve(beat, np.ones(300) / 300.0, "same")
    return shape_once(talk * beat, [(400, -30), (1400, -5), (2800, 0), (6000, -10), (12000, -34)])


def make_step(kind: str, seed: int) -> np.ndarray:
    if kind == "gravel":
        return shape_once(trim(load(find("snow", "*covered_gravel_[0-9]*")[seed])), [(80, -10), (250, 0), (6000, 0), (12000, -10)])
    if kind == "ice":
        crunch = trim(load(find("snow", "*gravel_and_ice_*")[seed]))
        return add(shape_once(crunch, [(80, -8), (400, 0), (9000, 0)]), 0.35 * trim(take("rpg", "footstep0%d.ogg" % seed)))
    if kind == "water":
        splash = trim(load(find("sfx2", "*footstep_wet_0*")[seed % 3]))
        lap = shape_once(trim(load(find("sfx1", "splash_0*")[seed % 2])), [(150, -10), (500, 0), (5000, -4), (12000, -16)])
        return add(stretch(splash, 0.80 + 0.045 * seed), 0.55 * stretch(lap, 0.9 + 0.07 * (seed % 5)))
    step = trim(take("rpg", "footstep0%d.ogg" % seed))
    if kind == "stone":
        return add(step, 0.05 * burst(0.09, 0.002, [(400, -20), (2000, 0), (6000, -8)], 240 + seed))
    if kind == "wood":
        return add(0.6 * step, trim(load(find("sfx2", "*footstep_wood_0*")[seed % 4])))
    ring = trim(load(find("metalwood", "metal_hit_0*")[seed % 5]))
    ring = shape_once(ring, [(150, -24), (500, -3), (1600, 0), (3500, -10), (9000, -34)])
    return add(step, (0.10 if kind == "deck" else 0.34) * ring / np.abs(ring).max() * np.abs(step).max())


def make_hit(seed: int) -> np.ndarray:
    number = (9, 25, 30, 31, 32, 36)[seed]
    return shape_once(trim(load(find("hits", "hit%02d*" % number)[0])), [(40, -8), (90, 0), (3500, 0), (9000, -10)])


def make_fall(seed: int) -> np.ndarray:
    """A blow, and somebody going down after it."""
    body = trim(load(find("hits", "hit%02d*" % (7, 22, 33)[seed])[0]))
    cloth = trim(take("rpg", "cloth%d.ogg" % (seed + 1)))
    hand = trim(load(find("sfx2", "*footstep_wood_0*")[seed]))
    return add(0.8 * unit(make_hit(seed)), after(0.16, 0.25 * unit(cloth)), after(0.42 + 0.05 * seed, 0.9 * unit(body)),
            after(0.60 + 0.06 * seed, 0.35 * unit(hand)))


def make_swing(seed: int) -> np.ndarray:
    t = np.arange(count(0.26)) / SR
    return noise(0.26, [(150, -24), (500, -2), (1100, 0), (2600, -9), (8000, -34)], 250 + seed) \
            * np.exp(-((t - 0.12 - 0.012 * seed) / 0.042) ** 2)


def make_shot(seed: int) -> np.ndarray:
    """The carbine: a crack, a blow, and the towers giving it back."""
    crack = burst(0.05, 0.0004, [(200, -10), (1200, 0), (6000, 0), (14000, -8)], 260 + seed, 9.0)
    blow = burst(0.30, 0.0012, [(30, -8), (90, 0), (400, -3), (1500, -10), (6000, -26)], 270 + seed, 8.0)
    deep = trim(take("scifi", "lowFrequency_explosion_001.ogg"))[:count(0.5)]
    bolt = trim(take("rpg", "metalClick.ogg"))
    dry = add(0.55 * crack, 0.8 * blow, 0.9 * fade(deep, 0.001, 0.2), after(0.13, 0.12 * bolt))
    return room(np.tanh(1.6 * dry), 2.6, [(60, -4), (250, 0), (1200, -5), (4000, -18), (9000, -40)], 0.55, 280 + seed, 0.11)


def make_eat(seed: int) -> np.ndarray:
    random = np.random.default_rng(290 + seed)
    sip = burst(0.34, 0.12, [(700, -26), (1800, -3), (3400, 0), (7000, -14)], 291 + seed, 4.0)
    sip *= 1.0 + 0.7 * np.sin(2.0 * np.pi * (21.0 + 4.0 * seed) * np.arange(len(sip)) / SR)
    bowl = trim(take("rpg", "metalPot%d.ogg" % (seed + 1)))
    bowl = stretch(bowl, 1.7) * 0.22
    return add(bowl, after(0.22, 0.10 * sip), after(0.86 + random.uniform(0.0, 0.1), 0.08 * sip), after(1.35, 0.6 * bowl))


def make_tube(goes: bool) -> np.ndarray:
    seconds = 1.7
    t = np.arange(count(seconds)) / SR
    way = t / seconds if goes else 1.0 - t / seconds
    voice = pipe(seconds, 68.0, 14, 9.0, [(30, -14), (90, 0), (600, -3), (2500, -10), (9000, -30)], 300 + goes)
    at = np.cumsum(0.5 + 1.1 * way ** 2)
    rush = np.interp(at % len(voice), np.arange(len(voice)), voice) * way ** 1.6 * np.minimum((seconds - t) / 0.18, 1.0)
    clank = trim(take("metalwood", "metal_slam_01.ogg"))
    clank = shape_once(clank, [(50, -4), (140, 0), (1200, -6), (5000, -24)])
    lock = 0.55 * clank / np.abs(clank).max()
    return add(lock, 0.30 * rush) if goes else add(0.30 * rush, after(seconds - 0.16, lock))


def make_tube_takes() -> np.ndarray:
    """The bell draws breath and swallows."""
    seconds = 0.95
    t = np.arange(count(seconds)) / SR
    way = np.minimum(t / 0.42, 1.0)
    gulp = np.sin(2.0 * np.pi * np.cumsum(150.0 * 3.6 ** way) / SR) * np.exp(-((t - 0.27) / 0.17) ** 2)
    voice = pipe(seconds, 90.0, 12, 10.0, [(40, -16), (150, 0), (700, -3), (2600, -9), (9000, -28)], 151)
    at = np.cumsum(0.6 + 1.6 * way ** 1.5)
    rush = np.interp(at % len(voice), np.arange(len(voice)), voice) * np.sin(np.pi * np.sqrt(t / seconds))
    return add(0.55 * unit(rush), 0.75 * gulp)


def make_tube_throws() -> np.ndarray:
    """A cork, and the breath behind it."""
    seconds = 0.8
    t = np.arange(count(seconds)) / SR
    cork = np.sin(2.0 * np.pi * np.cumsum(88.0 + 340.0 * np.exp(-t / 0.04)) / SR) * np.exp(-t / 0.085)
    breath = burst(seconds, 0.012, [(80, -10), (300, 0), (1500, -5), (5000, -18), (12000, -42)], 152, 5.5)
    return add(1.5 * cork, 0.5 * unit(breath) * np.exp(-t / 0.3))


def tuned(notes: list[tuple[float, float]], seconds: float = 1.5) -> np.ndarray:
    return room(tune(notes, seconds, 0.8), 1.1, [(200, -8), (700, 0), (3000, -5), (8000, -26)], 0.35, 310)


def record(pack: str, name: str, curve: Curve = [(40, 0), (16000, 0)], speed: float = 1.0) -> np.ndarray:
    return shape_once(stretch(trim(take(pack, name)), speed), curve)


def make_horn() -> np.ndarray:
    """Two driven diaphragms. Integer cycles of the reeds and their slow flutter."""
    t = np.arange(count(2.0)) / SR
    out = np.zeros_like(t)
    for f, flutter in [(172.5, 6.5), (216.0, 8.0)]:
        phase = 2 * np.pi * f * t + 0.067 * np.sin(2 * np.pi * flutter * t)
        reed = np.tanh(2.7 * np.sin(phase) + 0.65 * np.sin(2 * phase + 0.4))
        out += reed + 0.62 * np.sin(phase * 2) + 0.26 * np.sin(phase * 4 + 0.57)
    return shape(out, [(60, -30), (156, -4), (380, 1), (860, 0), (1550, -6), (3700, -24), (10000, -50)])


def make_horn_release() -> np.ndarray:
    t = np.arange(count(0.32)) / SR
    clack = burst(0.32, 0.002, [(90, -32), (580, -4), (1620, 1), (4600, -16), (12000, -39)], 261, 65)
    ring = sum(np.sin(2 * np.pi * (f - 16 * t) * t) for f in (341, 427, 851, 1304))
    return clack * 0.55 + ring * np.exp(-21 * t) * (1 - np.exp(-700 * t))


LOOPS = {
    "ride/horn": make_horn,
    "ride/car": make_car, "ride/bus": make_bus, "ride/metro": make_metro, "ride/drone": make_drone,
    "ride/wail": make_wail,
    "ride/artery": make_artery, "inside/metro": make_inside_metro, "inside/bus": make_inside_bus,
    "inside/car": make_inside_car, "inside/tube": make_inside_tube, "inside/glass": make_inside_glass, "people/murmur": make_murmur,
    "people/stall": make_stall, "city/station": make_station, "city/pump": make_pump, "city/vent": make_vent, "city/low": make_bed_low,
    "city/mid": make_bed_mid, "city/high": make_bed_high, "city/wind": make_wind,
    "place/stream": make_stream, "place/river": make_river, "place/fall": make_waterfall, "place/pool": make_pool,
    "place/boiler": make_boiler, "place/fire": make_fire, "place/steam": make_steam, "place/drip": make_drip, "place/nets": make_nets,
    "place/gates": make_gates, "place/slit": make_slit, "place/glasshouse": make_glasshouse, "place/canvas": make_canvas,
    "place/neon": make_neon, "place/rest": make_rest, "place/teahouse": make_teahouse,
}
ONCE = {
    "ride/horn_release": make_horn_release,
    **{"city/ice_%d" % i: (lambda i=i: make_ice(i)) for i in range(6)},
    **{"city/steel_%d" % i: (lambda i=i: make_steel(i)) for i in range(5)},
    **{"city/siren_%d" % i: (lambda i=i: make_siren(i)) for i in range(2)},
    **{"ride/ring_%d" % i: (lambda i=i: make_ring(i)) for i in range(3)},
    **{"ride/doors_open_%d" % i: (lambda i=i: make_doors(True, i)) for i in range(2)},
    **{"ride/doors_close_%d" % i: (lambda i=i: make_doors(False, i)) for i in range(2)},
    "ride/tube_go": lambda: make_tube(True), "ride/tube_stop": lambda: make_tube(False),
    "ride/tube_takes": make_tube_takes, "ride/tube_throws": make_tube_throws,
    "sign/line_m1": lambda: tuned([(0.0, 659.3), (0.24, 523.3), (0.48, 392.0)]),
    "sign/line_m2": lambda: tuned([(0.0, 392.0), (0.20, 587.3), (0.40, 493.9), (0.60, 784.0)]),
    "sign/line_m3": lambda: tuned([(0.0, 880.0), (0.30, 1318.5)], 2.0),
    "sign/bus": lambda: tuned([(0.0, 587.3), (0.22, 440.0)], 1.1),
    "sign/closing": lambda: tuned([(0.0, 988.0), (0.16, 988.0), (0.32, 988.0)], 0.5),
    "sign/paid": make_paid, "sign/refused": make_refused,
    "sign/on_air": make_on_air, "sign/off_air": make_off_air, "sign/knows": make_knows, "sign/votive_aims": make_votive_aims, "sign/votive_lowers": make_votive_lowers, "sign/votive_checks": make_votive_checks,
    "sign/votive_sends": make_votive_sends, "sign/hunter_runs": make_hunter_runs, "body/hunter_loses": make_hunter_loses, **{"body/gasp_%d" % i: (lambda i=i: make_gasp(i)) for i in range(3)}, "sign/shutter": make_shutter,
    "sign/watcher_turns": make_watcher_turns, "body/lock_turns": make_lock_turns, "sign/gust": make_gust, "sign/stall_rattles": make_stall_rattles, "sign/pouch_lands": make_pouch_lands, "sign/psst": make_psst, "body/heart_beats": make_heart_beats, "sign/curtain_drops": make_curtain_drops, "sign/case_calls": make_case_calls, "body/night_lines": make_night_lines, "sign/watcher_has_him": make_watcher_has_him, "sign/watcher_breaks": make_watcher_breaks, "sign/lender_jingle": make_lender_jingle,
    **{"sign/votive_%d" % i: (lambda i=i: make_votive(i)) for i in range(4)},
    **{"step/%s_%d" % (kind, i): (lambda k=kind, i=i: make_step(k, i))
            for kind in ("deck", "metal", "stone", "gravel", "ice", "wood", "water") for i in range(8)},
    **{"body/hit_%d" % i: (lambda i=i: make_hit(i)) for i in range(6)},
    **{"body/fall_%d" % i: (lambda i=i: make_fall(i)) for i in range(3)},
    **{"body/swing_%d" % i: (lambda i=i: make_swing(i)) for i in range(3)},
    **{"body/shot_%d" % i: (lambda i=i: make_shot(i)) for i in range(3)},
    **{"body/eat_%d" % i: (lambda i=i: make_eat(i)) for i in range(3)},
    "body/coins_0": lambda: record("rpg", "handleCoins.ogg"), "body/coins_1": lambda: record("rpg", "handleCoins2.ogg"),
    "body/cloth_0": lambda: record("rpg", "cloth1.ogg"), "body/cloth_1": lambda: record("rpg", "cloth3.ogg"),
    "body/draw": lambda: record("rpg", "beltHandle1.ogg"), "body/stow": lambda: record("rpg", "clothBelt2.ogg"),
    "menu/turn": lambda: record("rpg", "metalClick.ogg"), "menu/pick": lambda: record("rpg", "metalLatch.ogg"),
    "menu/tick": lambda: record("iface", "click_002.ogg"),
}


def main() -> None:
    global records
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    records = sys.argv[1]
    wanted = sys.argv[2:]
    for name, make in {**LOOPS, **ONCE}.items():
        if wanted and not any(name.startswith(want) for want in wanted):
            continue
        if name in LOOPS:
            print(save_loop(os.path.join(OUT, name + ".ogg"), make()))
        else:
            print(save_once(os.path.join(OUT, name), make()))


if __name__ == "__main__":
    main()

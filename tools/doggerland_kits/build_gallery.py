"""Generate the great gallery through the rim of the caldera: a bay of it in several kinds and the
gate at its mouths and bends.

Run via:
  blender -b --python-exit-code 1 -P tools/doggerland_kits/build_gallery.py [-- GalleryBay ...]
and then export_kits.py on each .blend it saves.

The idea is a picture Stan chose (26.12.2026): leaning slabs, light in stripes from one side between
them, green at their feet, a heavy leaning wall with reliefs on the other side.

In the frame of a bay one walks along -Z. On the right (+X) is the wall, on the left (-X) the
pillars and what is behind them. The origin is on the floor in the middle of where one walks, a bay
is LONG metres of it. world/ways/gallery.gd knows the same numbers.
"""
import math
import random
import sys
from pathlib import Path
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import kit_common as kc

LONG = 9.0
HALF = LONG * 0.5
# The line of the inner face of the wall and of the pillars: foot, ridge.
WALL = ((7.4, 0.5), (0.5, 17.3))
PILLAR = ((-8.6, 1.5), (-0.5, 17.3))
# Along the bay: where the pillar stands, and the gap the light comes through.
PILLAR_Z = (-HALF, -0.9)
GAP_Z = (-0.9, HALF)


class Lean:
    """Things on a leaning face: `t` metres up along it, `out` metres into the room."""

    def __init__(self, kb, line, room_is_right: bool):
        self.kb = kb
        a, b = Vector(line[0]), Vector(line[1])
        self.foot = a
        self.long = (b - a).length
        self.up = (b - a).normalized()
        self.out = Vector((self.up.y, -self.up.x)) * (1.0 if room_is_right else -1.0)

    def at(self, t: float, out: float):
        p = self.foot + self.up * t + self.out * out
        return (p.x, p.y)

    def slab(self, t0, t1, out0, out1, z0, z1, mat, bevel=0.0, top_out=None):
        top0, top1 = (out0, out1) if top_out is None else top_out
        self.kb.prism_xy([self.at(t0, out0), self.at(t0, out1), self.at(t1, top1), self.at(t1, top0)], z0, z1, mat, bevel)


def _floor(kb, detail, rng):
    kb.box((13.4, 0.3, LONG), (-0.2, -0.15, 0.0), "stone_warm")
    # Where the shadow of a pillar falls lies a dark band, and one runs along either side.
    kb.box((12.8, 0.03, 1.5), (0.1, 0.0, -3.0), "inlay")
    for x, w in ((-5.55, 0.5), (5.75, 0.5)):
        kb.box((w, 0.034, LONG), (x, 0.0, 0.0), "inlay")
    if detail == 0:
        kb.box((12.8, 0.03, 0.22), (0.1, 0.0, -1.75), "stone_pale")
        kb.box((12.8, 0.03, 0.22), (0.1, 0.0, -4.25), "stone_pale")
        for z in (0.2, 2.35):
            kb.box((10.6, 0.02, 0.05), (0.1, 0.0, z), "inlay")
        for k in range(6):
            kb.box((0.34, 0.044, 0.34), (5.75, 0.0, -3.75 + k * 1.5), "teal_trim", rot_euler_godot=(0.0, math.pi / 4, 0.0))
        for _ in range(9):
            x, z = rng.uniform(-5.4, 3.5), rng.uniform(-HALF + 0.2, HALF - 0.2)
            turn = rng.uniform(0, math.tau)
            kb.blade((x, 0.03, z), (x + math.cos(turn) * 0.14, 0.035, z + math.sin(turn) * 0.14), 0.08,
                     rng.choice(("leaf_light", "leaf", "rust")), 0.12)


def _wall(kb, detail, kind, rng, is_open):
    wall = Lean(kb, WALL, False)
    wall.slab(-0.6, wall.long + 0.8, 0.0, -1.1, -HALF - 0.02, HALF + 0.02, "basalt")
    # The ledge one sits on, and what stands on it.
    for z0, z1 in ([(-HALF, HALF)] if kind == "plain" else [(-HALF, -0.45), (3.85, HALF)]):
        kb.box((1.7, 0.46, z1 - z0), (7.35, 0.23, (z0 + z1) * 0.5), "stone_warm")
        kb.box((1.8, 0.1, z1 - z0), (7.32, 0.5, (z0 + z1) * 0.5), "stone_pale")
    # The rib across from the pillar.
    wall.slab(-0.2, wall.long, 0.0, 0.75, -4.1, -1.9, "stone_warm", 0.06 if detail == 0 else 0.0, (0.0, 0.5))
    if detail == 2:
        return
    wall.slab(0.0, wall.long, 0.5, 0.95, -3.55, -2.45, "basalt", 0.0, (0.3, 0.62))
    # Bands from rib to rib.
    for t, h, out in ((4.6, 0.55, 0.34), (5.3, 0.16, 0.2), (10.2, 0.5, 0.3), (14.6, 0.6, 0.4)):
        wall.slab(t, t + h, 0.0, out, -1.9, HALF, "stone_warm")
        wall.slab(t, t + h, 0.0, out, -HALF, -4.1, "stone_warm")
    # Reliefs: the city, row over row, as it stood on the day it was cut.
    rows = ((5.7, 4.3), (11.0, 3.4))
    for row, (t, high) in enumerate(rows):
        count = 11 if detail == 0 else 5
        wide = 6.0 / count
        for k in range(count):
            z = -1.6 + (k + 0.5) * wide
            tall = high * (0.32 + 0.66 * rng.random())
            wall.slab(t, t + tall, 0.0, 0.12 + 0.16 * rng.random(), z - wide * 0.36, z + wide * 0.36,
                      "basalt" if rng.random() < 0.55 else "stone_warm")
            if detail == 0 and rng.random() < 0.7:
                wall.slab(t + tall, t + tall + 0.35, 0.0, 0.1, z - 0.04, z + 0.04, "stone_warm")
    if detail == 0:
        # A pipe along the foot, for there is always a pipe.
        for t, r, mat in ((1.25, 0.2, "rust"), (1.62, 0.12, "rust_dark")):
            x, y = wall.at(t, 0.3)
            if kind == "plain":
                kb.beam((x, y, -1.9), (x, y, HALF + 0.05), r, r, mat)
                kb.beam((x, y, -HALF - 0.05), (x, y, -4.1), r, r, mat)
        x, y = wall.at(3.3, 1.02)
        kb.box((0.34, 0.12, 0.5), (x - 0.1, y + 0.1, -3.0), "steel")
        kb.box((0.2, 0.16, 0.36), (x - 0.12, y - 0.02, -3.0), "sodium")
    if is_open and detail <= 1:
        for z in (-3.0, 1.5):
            wall.slab(1.0, wall.long, -1.1, -1.7, z - 0.4, z + 0.4, "basalt_dark")


def _pillar(kb, detail, rng, is_open):
    pillar = Lean(kb, PILLAR, True)
    z0, z1 = PILLAR_Z
    pillar.slab(-1.2, pillar.long + 0.5, 0.0, -2.2, z0, z1, "basalt", 0.08 if detail == 0 else 0.0, (0.0, -1.5))
    if detail == 2:
        return
    # Its edge towards the light is the paler one.
    pillar.slab(-0.6, pillar.long, 0.1, -2.05, z1 - 0.12, z1 + 0.14, "stone_pale", 0.0, (0.08, -1.4))
    pillar.slab(-0.6, pillar.long, 0.0, 0.16, z1 - 0.75, z1 + 0.14, "stone_warm")
    pillar.slab(-0.6, pillar.long, 0.0, 0.16, z0, z0 + 0.6, "stone_warm")
    for t in (5.4, 11.2):
        pillar.slab(t, t + 0.22, 0.0, 0.22, z0, z1 + 0.18, "stone_warm")
    if detail == 0:
        # What climbs on it, thick below and thin above.
        for _ in range(95):
            t = pillar.long * rng.random() ** 1.7 * 0.8
            z = rng.uniform(z0 + 0.5, z1 - 0.6) if rng.random() < 0.75 else z1 + 0.16
            out = 0.05 if z < z1 else -rng.uniform(0.1, 1.7)
            x, y = pillar.at(t, out)
            x2, y2 = pillar.at(t - rng.uniform(0.25, 0.6), out + (0.22 if z < z1 else 0.0))
            kb.blade((x, y, z), (x2, y2, z + rng.uniform(-0.22, 0.22) + (0.16 if z > z1 else 0.0)), rng.uniform(0.18, 0.34),
                     rng.choice(("leaf_dark", "leaf_dark", "leaf")), 0.3)


def _tuft(kb, rng, x, y, z, high, count, mats, wide=0.16, spread=0.55):
    for k in range(count):
        turn = math.tau * (k + rng.random()) / count
        reach = high * spread * rng.uniform(0.5, 1.1)
        kb.blade((x, y, z), (x + math.cos(turn) * reach, y + high * rng.uniform(0.6, 1.0), z + math.sin(turn) * reach),
                 wide * rng.uniform(0.8, 1.4), rng.choice(mats), 0.3)


def _bank(kb, detail, rng, is_open):
    # The slope at the feet of the pillars.
    end = -10.9 if is_open else -14.6
    kb.prism_xy([(-6.9, -0.2), (-6.9, 0.62), (-9.4, 2.5), (end, 2.7), (end, -0.2)], -HALF, HALF, "stone_warm")
    if detail <= 1:
        kb.box((0.5, 0.14, LONG), (-7.1, 0.66, 0.0), "stone_pale")
    # A planter in the light, out onto the floor.
    z0, z1 = -0.4, 3.9
    mid, long = (z0 + z1) * 0.5, z1 - z0
    kb.box((1.7, 0.78, long), (-7.1, 0.39, mid), "stone_warm", bevel=0.05 if detail == 0 else 0.0)
    kb.box((1.4, 0.1, long - 0.3), (-7.1, 0.8, mid), "earth")
    if detail == 0:
        for x, wide, z, deep in ((-6.3, 0.18, mid, long + 0.06), (-7.9, 0.18, mid, long + 0.06)):
            kb.box((wide, 0.12, deep), (x, 0.82, z), "stone_pale")
        for z in (z0 + 0.05, z1 - 0.05):
            kb.box((1.7, 0.12, 0.18), (-7.1, 0.82, z), "stone_pale")
        for k in range(9):
            z = z0 + 0.4 + k * (long - 0.8) / 8
            _tuft(kb, rng, -7.1 + rng.uniform(-0.4, 0.4), 0.84, z, rng.uniform(0.35, 0.6), 6, ("leaf", "leaf_dark", "leaf_light"))
        for k in range(17):
            x, z = -7.1 + rng.uniform(-0.55, 0.5), rng.uniform(z0 + 0.3, z1 - 0.3)
            high = rng.uniform(0.42, 0.72)
            kb.beam((x, 0.84, z), (x + 0.02, 0.84 + high, z), 0.025, 0.025, "leaf")
            for p in range(4):
                turn = math.tau * p / 4 + k
                kb.blade((x, 0.82 + high, z), (x + math.cos(turn) * 0.13, 0.84 + high + 0.17, z + math.sin(turn) * 0.13), 0.12,
                         "petal" if (k + p) % 3 else "petal_pale", 0.35)
        # Bushes on the bank, dark against the light.
        for k in range(5):
            z = GAP_Z[0] + 0.7 + k * 1.05
            _tuft(kb, rng, -10.1 + rng.uniform(-0.5, 0.7) + (0.6 if is_open else 0.0), 2.5, z, rng.uniform(1.0, 1.9), 11, ("leaf", "leaf_dark", "leaf_light"), 0.3, 0.8)
    elif detail == 1:
        kb.box((1.2, 0.4, long - 0.4), (-7.1, 1.0, mid), "leaf")
        kb.box((1.3, 1.0, 4.4), (-10.1, 3.1, 1.8), "leaf_dark")


def _well(kb, detail):
    """Behind the gap the rock is cut out up to where the light comes from (LightWells)."""
    kb.box((0.5, 13.6, LONG), (-14.85, 6.6, 0.0), "basalt_dark")
    kb.prism_xy([(-14.8, 13.0), (-14.8, 14.4), (-3.0, 16.6), (-3.4, 15.2)], -HALF, HALF, "basalt_dark")
    if detail <= 1:
        kb.box((5.6, 13.0, 0.3), (-12.0, 8.0, GAP_Z[0] - 0.1), "basalt")
        kb.box((5.6, 13.0, 0.3), (-12.0, 8.0, HALF - 0.14), "basalt")


def _ridge(kb, detail):
    kb.box((2.0, 1.3, LONG), (0.0, 17.75, 0.0), "basalt", bevel=0.0)
    if detail <= 1:
        kb.box((1.1, 0.35, LONG), (0.0, 16.95, 0.0), "stone_warm")


def _door(kb, detail):
    """A porch in the wall, with a door that people come out of."""
    kb.box((2.4, 3.1, 2.9), (7.6, 1.55, 1.5), "basalt", bevel=0.05 if detail == 0 else 0.0)
    kb.box((2.8, 0.34, 3.4), (7.5, 3.2, 1.5), "stone_warm")
    with kb.facing("-x"):
        kb.recessed_door((-6.38, 0.0, -1.5), 1.5, 2.35, "teal_trim", detail=detail)
    if detail == 0:
        for z in (-0.05, 3.05):
            kb.box((0.5, 3.0, 0.36), (6.3, 1.5, z), "stone_pale", bevel=0.03)


def _niche(kb, detail):
    """Two walls and an awning for a stall (Stall), its counter towards those who go by."""
    for z in (-0.35, 3.75):
        kb.box((2.6, 3.0, 0.34), (7.0, 1.5, z), "basalt", bevel=0.04 if detail == 0 else 0.0)
    kb.box((3.0, 0.3, 4.7), (6.9, 3.12, 1.7), "stone_warm")
    if detail <= 1:
        kb.prism_xy([(5.5, 3.0), (5.5, 3.12), (3.9, 2.72), (3.9, 2.62)], -0.4, 3.8, "tarp_ochre")
    if detail == 0:
        for z in (-0.2, 3.6):
            kb.beam((5.6, 2.2, z), (4.0, 2.66, z), 0.06, 0.06, "steel")
        kb.box((0.16, 0.12, 3.4), (5.45, 2.86, 1.7), "sodium")


def build_bay(kind: str, is_open: bool = False):
    def build(kb, detail):
        rng = random.Random("gallery " + kind)
        _floor(kb, detail, rng)
        _wall(kb, detail, kind, rng, is_open)
        _pillar(kb, detail, rng, is_open)
        _bank(kb, detail, rng, is_open)
        _ridge(kb, detail)
        if not is_open:
            _well(kb, detail)
        if kind == "door":
            _door(kb, detail)
        elif kind == "stall":
            _niche(kb, detail)
    return build


def build_gate(kb, detail, hood=0.0):
    """Four metres of masonry with a three-cornered way through. In the mountain it hides where the
    gallery bends. At a mouth it stands in the rock, and a hood goes back from it under the ground."""
    wide, high, half = 15.6, 20.6, 2.0
    foot_left, foot_right, top = (-9.3, 0.0), (7.7, 0.0), (-0.1, 17.2)
    for pts in ([(-wide, -0.6), (-wide, high), (top[0], high), top, foot_left, (foot_left[0], -0.6)],
                [(wide, -0.6), (wide, high), (top[0], high), top, foot_right, (foot_right[0], -0.6)]):
        kb.prism_xy(pts, -half, half, "basalt", 0.0)
    kb.box((foot_right[0] - foot_left[0] + 0.4, 0.3, half * 2.0), ((foot_left[0] + foot_right[0]) * 0.5, -0.15, 0.0), "stone_warm")
    for side in (-1.0, 1.0):
        z = side * half
        # Two steps of a frame round the opening, and a line of light along its edge.
        for grow, deep, mat in ((1.5, 0.45, "stone_warm"), (0.65, 0.8, "stone_pale")):
            for foot, sx in ((foot_left, -1.0), (foot_right, 1.0)):
                a, b = Vector(foot), Vector(top)
                up = (b - a).normalized()
                out = Vector((-up.y, up.x)) if sx < 0 else Vector((up.y, -up.x))
                if out.x * sx < 0:
                    out = -out
                p = [a, b + up * 0.3, b + up * 0.3 + out * grow + up * grow * 0.4, a + out * grow]
                kb.prism_xy([(q.x, q.y) for q in p], min(z, z + side * deep), max(z, z + side * deep), mat, 0.0)
        if detail <= 1:
            for foot in (foot_left, foot_right):
                a, b = Vector((foot[0], foot[1] + 0.2, z + side * 0.84)), Vector((top[0], top[1] + 0.2, z + side * 0.84))
                kb.beam(a, b, 0.16, 0.12, "sodium")
        for x in (-13.0, 12.0):
            kb.prism_xy([(x - 1.3, -0.6), (x + 1.3, -0.6), (x + 1.1, high - 3.0), (x - 1.1, high - 3.0)],
                        min(z, z + side * 1.3), max(z, z + side * 1.3), "stone_warm", 0.06 if detail == 0 else 0.0)
            if detail == 0:
                kb.box((1.0, 0.26, 0.24), (x, 5.6, z + side * 1.42), "steel")
                kb.box((0.7, 0.2, 0.18), (x, 5.4, z + side * 1.44), "sodium")
        if detail <= 1:
            # The city again, over the gate, and a board for the name.
            rng = random.Random("gate")
            for k in range(26 if detail == 0 else 12):
                step = 23.0 / (26 if detail == 0 else 12)
                x = -11.4 + (k + 0.5) * step
                if abs(x) < 3.6:
                    continue
                tall = 1.2 + 4.2 * rng.random() * min(1.0, abs(x) / 9.0 + 0.2)
                foot = 11.0 if abs(x) > 6.0 else 14.2
                kb.box((step * 0.7, min(tall, high - 1.6 - foot), 0.3), (x, foot + min(tall, high - 1.6 - foot) * 0.5, z + side * 0.1), "stone_warm" if k % 3 else "basalt")
            kb.box((11.5, 1.7, 0.4), (-0.1, 19.45, z + side * 0.3), "basalt_dark")
    kb.box((wide * 2.0 + 0.8, 0.7, half * 2.0 + 1.4), (0.0, high + 0.2, 0.0), "stone_warm", bevel=0.08 if detail == 0 else 0.0)
    if hood > 0.0:
        middle = -half - hood * 0.5
        kb.box((wide * 2.0, 1.4, hood), (0.0, high - 0.7, middle), "basalt_dark")
        for x in (-wide + 0.4, wide - 0.4):
            kb.box((0.8, high, hood), (x, high * 0.5, middle), "basalt_dark")


KITS = {
    "GalleryBay": build_bay("plain"),
    "GalleryBayDoor": build_bay("door"),
    "GalleryBayStall": build_bay("stall"),
    "GalleryBaySea": build_bay("plain", True),
    "GalleryGate": build_gate,
    "GalleryMouth": lambda kb, detail: build_gate(kb, detail, 13.0),
}


def main():
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(KITS)
    for name in wanted:
        kc.reset_scene()
        mats = kc.ensure_materials()
        for detail in (0, 1, 2):
            kb = kc.KitBuilder(f"LOD{detail}", mats)
            KITS[name](kb, detail)
            obj = kb.finalize()
            obj.data.calc_loop_triangles()
            print(f"  [{name}] LOD{detail}: {len(obj.data.loop_triangles)} tris")
        bpy.data.collections["LOD1"].hide_viewport = True
        bpy.data.collections["LOD2"].hide_viewport = True
        out = HERE / f"{name}.blend"
        bpy.ops.wm.save_as_mainfile(filepath=str(out))
        print(f"SAVED {out}")


if __name__ == "__main__":
    main()

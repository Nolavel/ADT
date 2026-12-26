"""Generate the houses for where there is hardly any room: between a street and the foot of a tower.

Run via:
  blender -b --python-exit-code 1 -P tools/doggerland_kits/build_slum_kits.py [-- RowHouse ...]
and then export_kits.py on each .blend it saves.

RowHouse and RowHouseShut are five metres of front and four storeys high, CellStack a frame with rooms
pushed into it, OverStreet a house across the street that one walks under, and TowerCling hangs on the
wall of a tower. As with the other kits the street is before +X and the origin on the floor.
"""
import random
import sys
from pathlib import Path
import bpy

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import kit_common as kc


def _cable(kb, a, b, detail):
    if detail == 0:
        kb.beam(a, b, 0.035, 0.035, "win_dark")


def _washing(kb, x, y, z0, z1, rng):
    """On a rail before a window."""
    kb.beam((x, y, z0), (x, y, z1), 0.03, 0.03, "steel")
    z = z0 + 0.15
    while z < z1 - 0.3:
        w = rng.uniform(0.3, 0.55)
        h = rng.uniform(0.45, 0.85)
        kb.box((0.03, h, w), (x, y - h * 0.5, z + w * 0.5), rng.choice(("tarp_ochre", "concrete_patch", "teal_trim", "steel_light", "tarp_tin")))
        z += w + rng.uniform(0.06, 0.2)


def _room(kb, x0, x1, y, h, z0, z1, mat, detail, lit, shut=False):
    """A cell that somebody lives in: a box with ribs and a window to the front."""
    kb.box((x1 - x0, h, z1 - z0), ((x0 + x1) * 0.5, y + h * 0.5, (z0 + z1) * 0.5), mat, bevel=0.04 if detail == 0 else 0.0)
    mid, wide = (z0 + z1) * 0.5, z1 - z0
    if detail == 2:
        return
    if detail == 0:
        for k in range(int(wide / 0.7)):
            z = z0 + 0.35 + k * 0.7
            if abs(z - mid) > 0.85:
                kb.box((0.05, h - 0.3, 0.12), (x1 + 0.02, y + h * 0.5, z), "rust_dark" if mat.startswith("rust") else "steel")
        kb.box((x1 - x0 + 0.1, 0.12, wide + 0.1), ((x0 + x1) * 0.5, y + 0.05, mid), "steel")
    kb.plain_window((x1 + 0.02, y + h * 0.56, mid), 1.25, 1.05, lit, detail)
    if shut and detail == 0:
        for k in range(5):
            kb.box((0.06, 0.09, 1.2), (x1 + 0.1, y + h * 0.56 - 0.4 + k * 0.2, mid), "steel_light", rot_euler_godot=(0.0, 0.0, -0.5))


def build_row_house(is_shut: bool):
    def build(kb, detail):
        rng = random.Random("row shut" if is_shut else "row")
        half = 2.55
        # The ground floor stands back from the street, the rest leans out over it.
        if is_shut:
            kb.box((7.7, 3.1, half * 2), (-0.35, 1.55, 0.0), "concrete_dark")
        else:
            # Hollow where the counter is.
            kb.box((6.0, 3.1, half * 2), (-1.2, 1.55, 0.0), "concrete_dark")
            kb.box((1.7, 3.1, 1.6), (2.65, 1.55, 1.75), "concrete_dark")
            kb.box((1.7, 3.1, 0.1), (2.65, 1.55, -half + 0.05), "concrete_dark")
        kb.box((8.9, 5.7, half * 2), (0.25, 5.95, 0.0), "concrete_worn" if is_shut else "concrete", bevel=0.05 if detail == 0 else 0.0)
        kb.box((8.0, 2.8, half * 2 - 0.1), (-0.2, 10.2, 0.0), "tarp_tin" if is_shut else "concrete_dark", bevel=0.05 if detail == 0 else 0.0)
        for y in (3.1, 5.9, 8.75):
            kb.box((9.1 if y < 8 else 9.3, 0.2, half * 2 + 0.06), (0.25, y, 0.0), "concrete_dark")
        kb.box((8.3, 0.24, half * 2 + 0.1), (-0.15, 11.7, 0.0), "steel_light")
        if detail == 2:
            kb.box((0.08, 1.2, 1.2), (4.72, 4.6, -1.0), "win_warm_dim")
            return
        front = 4.7
        if is_shut:
            kb.rolled_shutter((3.52, 0.0, -0.75), 2.7, 2.4, 0.12, "steel_light", detail)
        else:
            # Open: behind the counter (Stall) is a back wall with shelves.
            kb.box((0.06, 2.9, 3.3), (1.84, 1.45, -0.8), "concrete_patch")
            kb.prism_xy([(4.3, 2.75), (4.3, 2.9), (6.0, 2.45), (6.0, 2.36)], -2.4, 0.85, "tarp_ochre")
        kb.recessed_door((3.52, 0.0, 1.72), 1.05, 2.2, "teal_trim" if is_shut else "rust", detail=detail)
        # First floor: a rail to dry things on. Second: a box pushed out. Third: a loggia.
        kb.plain_window((front, 4.55, -1.15), 1.35, 1.3, not is_shut, detail)
        kb.plain_window((front, 4.55, 1.15), 1.1, 1.3, is_shut, detail)
        box_z = 0.9 if is_shut else -0.95
        kb.box((1.15, 2.1, 2.5), (front + 0.5, 7.35, box_z), "rust", bevel=0.05 if detail == 0 else 0.0)
        kb.plain_window((front + 1.09, 7.45, box_z), 1.3, 1.05, is_shut, detail)
        kb.plain_window((front, 7.35, -box_z * 1.35), 0.95, 1.2, False, detail)
        kb.baluster_rail((front + 0.02, 8.85, -half + 0.1), (front + 0.02, 8.85, half - 0.1), 1.0, 1.0, "rust_dark", solid_lod=detail >= 1)
        kb.plain_window((3.82, 10.2, 0.9), 1.1, 1.3, not is_shut, detail)
        # The back, on the lane.
        with kb.facing("-x"):
            kb.windows(4.2, [(4.6, -1.1, False), (4.6, 1.2, is_shut), (7.4, 0.0, not is_shut), (10.2, 1.0, False)], 1.0, 1.05, detail)
            kb.pipe_run(4.2, 2.6, -half, half, 0.2, detail)
            if detail == 0:
                kb.recessed_door((4.2, 0.0, 1.5), 0.95, 2.1, "steel", detail=0)
                kb.ac_unit((4.45, 6.0, -1.5))
                kb.downpipe(4.2, -2.3, 11.4, 0)
        # The sides show over a lower neighbour.
        for side in ("+z", "-z"):
            with kb.facing(side):
                kb.windows(half, [(10.2, -1.6, side == "+z"), (7.4, 1.8, False)], 0.9, 0.95, detail)
        kb.box((2.6, 1.5, 2.2), (-1.8, 12.4, -0.9 if is_shut else 0.8), "tarp_tin", bevel=0.03 if detail == 0 else 0.0)
        if detail == 0:
            _washing(kb, front + 0.75, 5.65, -2.3, 0.1 if is_shut else -0.2, rng)
            for z in (-2.3, 0.1):
                kb.beam((front, 5.7, z), (front + 0.8, 5.68, z), 0.04, 0.04, "steel")
            kb.ac_unit((front + 0.28, 6.35, 1.75 if not is_shut else -1.7))
            for z in (box_z - 0.9, box_z + 0.9):
                kb.beam((front, 5.95, z), (front + 1.0, 6.3, z), 0.1, 0.1, "rust_dark")
            kb.flanged_pipe((front + 0.14, 3.1, half - 0.18), 8.6, 0.09, False, "steel", detail=0)
            kb.hanging_sign((front - 0.1, 4.9, half - 0.35), detail)
            kb.cylinder_y((1.8, 11.8, 1.2), 0.55, 1.3, "rust", segments=10, smooth=True)
            for k in range(3):
                x = rng.uniform(-3.4, 2.5)
                kb.beam((x, 11.8, -2.0 + k * 1.7), (x, 13.2 + rng.random() * 1.6, -2.0 + k * 1.7), 0.05, 0.05, "steel")
            kb.wall_lamp(3.52, 2.62, 0.95, 0)
            _cable(kb, (front, 5.8, -2.5), (front, 5.2, 2.5), 0)
            kb.crate_stack((4.15, 0.0, -2.0) if is_shut else (-4.8, 0.0, -1.6), 2)
        elif detail == 1:
            kb.hanging_sign((front - 0.1, 4.9, half - 0.35), detail)
    return build


def build_cell_stack(kb, detail):
    rng = random.Random("cells")
    half, deep, levels, step = 3.2, 3.0, 5, 2.75
    mats = ("rust", "tarp_ochre", "steel_light", "concrete_patch", "teal_trim", "tarp_tin", "rust_dark")
    # The frame.
    if detail <= 1:
        for x in (-deep + 0.1, deep - 0.75):
            for z in (-half + 0.1, 0.0, half - 0.1):
                kb.box((0.2, levels * step + 0.9, 0.2), (x, (levels * step + 0.9) * 0.5, z), "rust_dark")
    # Under them a room of concrete with a door, and a hole where things are kept.
    kb.box((5.2, 2.6, 2.7), (-0.35, 1.3, -1.7), "concrete_dark")
    kb.box((5.0, 2.6, 0.3), (-0.4, 1.3, half - 0.2), "concrete_dark")
    kb.box((0.3, 2.6, half * 2), (-deep + 0.2, 1.3, 0.0), "concrete_dark")
    kb.recessed_door((2.25, 0.0, -1.6), 1.1, 2.15, "teal_trim", detail=detail)
    for level in range(1, levels):
        y = level * step
        kb.box((deep * 2 + 0.5, 0.16, half * 2 + 0.2), (0.15, y, 0.0), "steel")
        z = -half + 0.12
        splits = [rng.uniform(2.7, 3.5)]
        spans = [(z, z + splits[0]), (z + splits[0] + 0.1, half - 0.12)]
        for k, (z0, z1) in enumerate(spans):
            out = rng.uniform(-0.35, 0.55)
            mat = mats[(level * 3 + k * 2) % len(mats)]
            _room(kb, -deep + 0.2, deep - 1.0 + out, y + 0.1, step - 0.35, z0, z1, mat, detail, (level * 5 + k * 3) % 4 == 1, (level + k) % 3 == 0)
            with kb.facing("-x"):
                if (level + k) % 2 == 0:
                    # Turned about the other way things run against Z.
                    kb.windows(deep - 0.2, [(y + 1.5, -(z0 + z1) * 0.5, (level + k) % 4 == 0)], 0.9, 0.9, detail)
        kb.baluster_rail((deep + 0.32, y + 0.08, -half), (deep + 0.32, y + 0.08, half), 0.95, 1.1, "rust_dark", solid_lod=detail >= 1)
        if detail == 0:
            for sz in (-1.0, 1.0):
                kb.beam((-deep, y, sz * (half - 0.1)), (deep - 0.7, y - step + 0.2, sz * (half - 0.1)), 0.07, 0.07, "rust")
            if level % 2 == 1:
                _washing(kb, deep + 0.36, y + 1.0, -2.6, 0.4, rng)
            # From landing to landing.
            a, b = (2.75, 0.6) if level % 2 else (0.6, 2.75)
            if level > 1:
                kb.beam((deep + 0.75, y - step + 0.1, a), (deep + 0.75, y + 0.05, b), 0.08, 0.7, "steel")
                kb.beam((deep + 1.1, y - step + 1.0, a), (deep + 1.1, y + 0.95, b), 0.05, 0.05, "rust_dark")
    top = levels * step
    kb.box((deep * 2 + 0.3, 0.2, half * 2 + 0.3), (0.0, top + 0.05, 0.0), "steel_light")
    if detail <= 1:
        kb.box((2.4, 1.7, 2.6), (-1.2, top + 1.0, -1.4), "tarp_tin")
        kb.cistern_on_legs((-0.6, top + 0.1, 1.6), 0.8, 1.5, 0.8, max(detail, 1))
    if detail == 0:
        for k in range(4):
            kb.beam((-2.4 + k * 1.3, top, 2.9), (-2.4 + k * 1.3, top + rng.uniform(1.2, 2.8), 2.9), 0.05, 0.05, "steel")
        kb.crate_stack((1.6, 0.0, 1.2), 3)
        kb.fuel_drum((2.0, 0.0, 2.3), "teal_trim")
        kb.wall_lamp(2.3, 2.5, -0.6, 0)
        kb.box((0.12, 0.1, 2.2), (2.2, 2.55, 1.5), "sodium")
        kb.flanged_pipe((-deep - 0.12, 0.0, 0.0), top + 0.6, 0.12, True, "rust", detail=0)
    elif detail == 1:
        kb.box((0.12, 0.1, 2.2), (2.2, 2.55, 1.5), "sodium")


def build_over_street(kb, detail):
    rng = random.Random("over")
    wide, half, low, high = 3.62, 3.3, 4.4, 10.2
    # On four posts against the houses on both sides.
    if detail <= 1:
        for x in (-wide + 0.12, wide - 0.12):
            for z in (-half + 0.4, half - 0.4):
                kb.box((0.3, low, 0.42), (x, low * 0.5, z), "rust_dark")
                if detail == 0:
                    kb.beam((x, low - 1.3, z), (x - (1.2 if x > 0 else -1.2), low - 0.05, z), 0.14, 0.14, "rust")
    kb.box((wide * 2, 0.36, half * 2 + 0.3), (0.0, low + 0.1, 0.0), "steel")
    kb.box((wide * 2 - 0.1, 2.9, half * 2), (0.0, low + 1.7, 0.0), "concrete_worn", bevel=0.05 if detail == 0 else 0.0)
    kb.box((wide * 2 - 0.1, 0.2, half * 2 + 0.5), (0.0, low + 3.15, 0.0), "concrete_dark")
    kb.box((wide * 2 - 0.9, 2.6, half * 2 - 1.0), (0.2, low + 4.5, 0.2), "rust", bevel=0.05 if detail == 0 else 0.0)
    kb.box((wide * 2 - 0.5, 0.22, half * 2 - 0.5), (0.2, high - 0.5, 0.2), "steel_light")
    if detail == 2:
        return
    for turn, side in enumerate(("+z", "-z")):
        with kb.facing(side):
            kb.windows(half, [(low + 1.75, x, (k + turn) % 3 == 0) for k, x in enumerate((-2.5, -0.85, 0.85, 2.5))], 1.15, 1.25, detail)
            kb.windows(half - 0.35, [(low + 4.6, x, (k + turn) % 2 == 1) for k, x in enumerate((-1.8, 0.3, 2.1))], 1.0, 1.0, detail)
            if detail == 0:
                kb.pipe_run(half, low + 0.55, -wide + 0.2, wide - 0.2, 0.22, 0)
                kb.ac_unit((half + 0.25, low + 3.8, -2.6))
                kb.baluster_rail((half + 0.2, low + 3.25, -wide + 0.2), (half + 0.2, low + 3.25, wide - 0.2), 0.95, 1.1, "rust_dark")
                _washing(kb, half + 0.22, low + 4.2, 0.2, 2.9, rng)
    if detail == 0:
        # What one sees from under it.
        for z in (-2.2, 0.0, 2.2):
            kb.box((wide * 2 - 0.4, 0.26, 0.24), (0.0, low - 0.18, z), "rust_dark")
        kb.beam((-2.4, low - 0.28, -half), (-2.4, low - 0.28, half), 0.2, 0.2, "rust")
        kb.beam((-2.05, low - 0.22, -half), (-2.05, low - 0.22, half), 0.11, 0.11, "steel_light")
        for z in (-1.1, 1.1):
            kb.box((0.24, 0.1, 1.5), (0.6, low - 0.14, z), "sodium")
        kb.cylinder_y((-1.7, high - 0.4, -0.8), 0.75, 1.5, "rust", segments=10, smooth=True)
        for k in range(3):
            kb.beam((1.0 + k * 0.7, high - 0.4, 1.8), (1.0 + k * 0.7, high + rng.uniform(0.9, 2.2), 1.8), 0.05, 0.05, "steel")
    else:
        kb.box((0.24, 0.1, 3.7), (0.6, low - 0.14, 0.0), "sodium")


def build_tower_cling(kb, detail):
    """Its back is the wall of the tower, at x = -2. One walks under it."""
    rng = random.Random("cling")
    half, low, step = 5.0, 5.6, 2.8
    mats = ("rust", "steel_light", "tarp_ochre", "concrete_patch", "rust_dark", "teal_trim", "tarp_tin")
    if detail <= 1:
        for z in (-4.4, -1.5, 1.5, 4.4):
            kb.beam((-1.95, low - 2.6, z), (1.7, low - 0.1, z), 0.26, 0.22, "rust_dark")
            kb.box((3.9, 0.3, 0.24), (0.0, low - 0.05, z), "rust_dark")
    lengths = ((-5.0, 5.0), (-5.0, 2.4), (-2.2, 4.6), (-1.6, 1.9))
    for level, (from_z, to_z) in enumerate(lengths):
        y = low + level * step
        kb.box((4.2, 0.18, to_z - from_z + 0.2), (0.1, y + 0.05, (from_z + to_z) * 0.5), "steel")
        z, k = from_z, 0
        while z < to_z - 1.5:
            long = min(rng.uniform(2.3, 3.3), to_z - z)
            if to_z - z - long < 1.5:
                long = to_z - z
            out = rng.uniform(-0.3, 0.45)
            _room(kb, -1.9, 0.95 + out, y + 0.12, step - 0.35, z + 0.06, z + long - 0.06, mats[(level * 2 + k * 3) % len(mats)], detail,
                  (level * 3 + k * 2) % 5 == 1, (level + k) % 3 == 1)
            z += long
            k += 1
        kb.baluster_rail((2.12, y + 0.14, from_z), (2.12, y + 0.14, to_z), 0.95, 1.15, "rust_dark", solid_lod=detail >= 1)
        if detail == 0:
            _washing(kb, 2.16, y + 1.05, from_z + 0.4, from_z + 0.4 + rng.uniform(1.4, 3.0), rng)
    if detail <= 1:
        # What feeds it climbs up the tower and goes down into the lane.
        for z, r, top in ((-4.75, 0.17, 24.0), (4.8, 0.13, 21.0), (3.1, 0.1, 23.0)):
            kb.box((r * 2, top, r * 2), (-1.8, top * 0.5, z), "rust" if r > 0.12 else "steel_light")
            if detail == 0:
                for i in range(int(top / 3.2)):
                    kb.box((r * 2 + 0.16, 0.12, r * 2 + 0.16), (-1.8, 1.4 + i * 3.2, z), "steel")
    if detail == 0:
        for z in (-3.0, 0.0, 3.0):
            kb.box((0.2, 0.1, 1.1), (0.4, low - 0.12, z), "sodium")
        kb.beam((2.5, low + 0.2, -2.0), (2.5, low + step + 0.1, 0.6), 0.08, 0.6, "steel")
        kb.beam((2.5, low + step + 0.2, 0.8), (2.5, low + step * 2 + 0.1, -1.6), 0.08, 0.6, "steel")
        for k in range(3):
            kb.beam((-0.6 + k * 0.8, low + step * 4, 0.0), (-0.6 + k * 0.8, low + step * 4 + rng.uniform(1.0, 2.4), 0.0), 0.05, 0.05, "steel")
        kb.box((0.26, 0.26, 0.26), (-0.6, low + step * 4 + 2.4, 0.0), "amber_beacon")


KITS = {
    "RowHouse": build_row_house(False),
    "RowHouseShut": build_row_house(True),
    "CellStack": build_cell_stack,
    "OverStreet": build_over_street,
    "TowerCling": build_tower_cling,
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

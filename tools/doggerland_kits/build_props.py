"""Generate four game-ready Lower Doggerland landscape & utility props in Blender (LOD0 / LOD1 / LOD2).

Props match docs/doggerland_expansion_study.md (zero wheeled-road furniture):
  - DrainChannel.blend  (4.0 x 0.90 x 0.25 m) — recessed stormwater sluice + steel grating
  - LanternBollard.blend (0.34 x 0.34 x 1.15 m) — cast-steel sodium pedestrian bollard
  - PlazaBench.blend    (3.2 x 1.05 x 0.60 m) — brutalist concrete + slatted steel bench
  - PipeBridge.blend    (8.0 x 1.50 x 1.35 m) — flanged overhead brine/water pipe rack

Run via:
  blender -b --python-exit-code 1 -P tools/doggerland_kits/build_props.py
"""
import sys
from pathlib import Path
import bpy

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import kit_common as kc


def _save_prop(filename: str, build_fn):
    kc.reset_scene()
    mats = kc.ensure_materials()
    for detail in (0, 1, 2):
        kb = kc.KitBuilder(f"LOD{detail}", mats)
        build_fn(kb, detail)
        obj = kb.finalize()
        print(f"  [{filename}] LOD{detail}: {len(obj.data.polygons)} faces")
    bpy.data.collections["LOD1"].hide_viewport = True
    bpy.data.collections["LOD2"].hide_viewport = True
    out = HERE / filename
    bpy.ops.wm.save_as_mainfile(filepath=str(out))
    print(f"SAVED {out}")


def build_drain_channel(kb: kc.KitBuilder, detail: int):
    # Centered on X=0, Z=0, running along Z (length = 4.0 m, width = 0.94 m, flush top Y=0.05)
    length, width = 4.0, 0.94
    if detail >= 2:
        kb.box((width, 0.08, length), (0.0, 0.01, 0.0), "steel")
        return
    # Side concrete haunches + dark trough floor
    for sx in (-1.0, 1.0):
        kb.box((0.17, 0.14, length), (sx * (width * 0.5 - 0.085), -0.02, 0.0),
               "concrete_dark", bevel=0.02 if detail == 0 else 0.0)
    kb.box((width - 0.34, 0.08, length), (0.0, -0.06, 0.0), "win_dark")
    # Bolted steel drainage grate bars
    bar_count = 16 if detail == 0 else 6
    step = length / bar_count
    for i in range(bar_count):
        gz = -length * 0.5 + (i + 0.5) * step
        kb.box((width - 0.30, 0.04, 0.06 if detail == 0 else 0.12), (0.0, 0.025, gz), "steel_light")
    if detail == 0:
        for sx in (-0.28, 0.28):
            kb.box((0.04, 0.045, length), (sx, 0.028, 0.0), "steel")


def build_lantern_bollard(kb: kc.KitBuilder, detail: int):
    if detail >= 2:
        kb.box((0.26, 1.12, 0.26), (0.0, 0.56, 0.0), "steel")
        kb.box((0.22, 0.22, 0.22), (0.0, 0.90, 0.0), "sodium")
        return
    segs = 8 if detail == 0 else 6
    # Heavy anchor plinth + steel shaft + protective sodium lantern cage
    kb.cylinder_y((0.0, 0.0, 0.0), 0.19, 0.16, "concrete_dark", segments=segs)
    kb.cylinder_y((0.0, 0.16, 0.0), 0.12, 0.58, "steel", segments=segs)
    kb.cylinder_y((0.0, 0.74, 0.0), 0.10, 0.24, "sodium", segments=segs)
    kb.cylinder_y((0.0, 0.98, 0.0), 0.16, 0.14, "rust_dark", segments=segs, radius_top=0.11)
    if detail == 0:
        # Four cage guard ribs around the sodium lens
        import math
        for k in range(4):
            ang = k * math.pi * 0.5 + math.pi * 0.25
            rx, rz = math.cos(ang) * 0.135, math.sin(ang) * 0.135
            kb.box((0.03, 0.30, 0.03), (rx, 0.86, rz), "rust_dark")
        kb.cylinder_y((0.0, 0.72, 0.0), 0.15, 0.04, "rust_dark", segments=segs)


def build_plaza_bench(kb: kc.KitBuilder, detail: int):
    # Brutalist poured-concrete bench with weathered timber/rust seat slats (width 3.2 m along X)
    if detail >= 2:
        kb.box((3.2, 0.48, 0.72), (0.0, 0.24, 0.0), "concrete")
        return
    for sx in (-1.2, 1.2):
        kb.box((0.36, 0.42, 0.68), (sx, 0.21, 0.0), "concrete_dark", bevel=0.03 if detail == 0 else 0.0)
    kb.box((3.2, 0.10, 0.72), (0.0, 0.44, 0.0), "concrete", bevel=0.02 if detail == 0 else 0.0)
    if detail == 0:
        for sz in (-0.22, 0.0, 0.22):
            kb.box((3.04, 0.055, 0.17), (0.0, 0.515, sz), "tarp_tin", bevel=0.01)
        # Center steel armrest divider (anti-wear detail, clear silhouette)
        kb.box((0.08, 0.22, 0.56), (0.0, 0.62, 0.0), "steel")
        kb.box((0.12, 0.05, 0.60), (0.0, 0.73, 0.0), "rust_dark")
    else:
        kb.box((3.04, 0.06, 0.62), (0.0, 0.52, 0.0), "tarp_tin")


def build_pipe_bridge(kb: kc.KitBuilder, detail: int):
    # 8.0 m flanged utility pipe rack spanning along X between Pump House & uphill blocks
    span = 8.0
    if detail >= 2:
        kb.box((span, 0.48, 0.90), (0.0, 0.42, 0.0), "rust")
        return
    segs = 8 if detail == 0 else 6
    # Twin horizontal heavy brine/water mains along X (rotate via beam)
    kb.beam((-span * 0.5, 0.34, -0.26), (span * 0.5, 0.34, -0.26), 0.34, 0.34, "rust")
    kb.beam((-span * 0.5, 0.34, 0.26), (span * 0.5, 0.34, 0.26), 0.26, 0.26, "rust_dark")
    # Support steel gantry frames at ends & middle
    for sx in (-3.6, 0.0, 3.6):
        kb.box((0.22, 0.18, 1.18), (sx, 0.12, 0.0), "steel")
        kb.box((0.22, 0.14, 1.18), (sx, 0.60, 0.0), "steel")
        for sz in (-0.54, 0.54):
            kb.box((0.18, 0.72, 0.14), (sx, 0.36, sz), "rust_dark")
    if detail == 0:
        # Bolted pipe flange collars + subtle amber caution strip
        for sx in (-2.4, -1.2, 1.2, 2.4):
            kb.box((0.12, 0.46, 0.46), (sx, 0.34, -0.26), "steel")
            kb.box((0.12, 0.38, 0.38), (sx, 0.34, 0.26), "steel")
        kb.box((0.22, 0.12, 0.12), (0.0, 0.72, -0.54), "amber_beacon")
        # Thin cable conduit mounted on side
        kb.beam((-span * 0.5, 0.56, 0.48), (span * 0.5, 0.56, 0.48), 0.09, 0.09, "steel_light")


def main():
    _save_prop("DrainChannel.blend", build_drain_channel)
    _save_prop("LanternBollard.blend", build_lantern_bollard)
    _save_prop("PlazaBench.blend", build_plaza_bench)
    _save_prop("PipeBridge.blend", build_pipe_bridge)


if __name__ == "__main__":
    main()

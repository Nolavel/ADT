"""Generate all five game-ready Lower Doggerland Blender source files with LOD0 / LOD1 / LOD2.

Run via:
  blender -b --python-exit-code 1 -P tools/doggerland_kits/build_kits.py
Saves editable .blend sources directly under tools/doggerland_kits/.
"""
import sys
from pathlib import Path
import bpy

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import kit_common as kc


def _save_kit(filename: str, build_fn):
    kc.reset_scene()
    mats = kc.ensure_materials()
    for detail in (0, 1, 2):
        kb = kc.KitBuilder(f"LOD{detail}", mats)
        build_fn(kb, detail)
        obj = kb.finalize()
        print(f"  [{filename}] LOD{detail}: {len(obj.data.polygons)} faces")
    # Save LOD0 visible, LOD1/LOD2 hidden in viewport so opening in Blender shows hero mesh cleanly.
    bpy.data.collections["LOD1"].hide_viewport = True
    bpy.data.collections["LOD2"].hide_viewport = True
    out = HERE / filename
    bpy.ops.wm.save_as_mainfile(filepath=str(out))
    print(f"SAVED {out}")


# ── Kit 01: Tenement Hive (8.8 x 12.6 x 9.6 m) ──────────────────────────────
def build_tenement_hive(kb: kc.KitBuilder, detail: int):
    w, d, h = 8.8, 12.6, 9.6
    hw = w * 0.5
    kb.box((w, h, d), (0.0, h * 0.5, 0.0), "concrete_dark", bevel=0.06 if detail == 0 else 0.0)
    if detail <= 1:
        kb.slab_band(3.3, w, d)
        kb.slab_band(6.6, w, d)
    kb.parapet_ring(h, w, d, 0.52, 0.28, detail=detail)

    if detail <= 1:
        kb.recessed_door((hw, 0.0, -d * 0.30), 1.32, 2.32, "teal_trim", detail=detail)
    if detail == 0:
        kb.flanged_pipe((hw + 0.14, 0.0, d * 0.44), h + 0.3, 0.12, False, "steel", detail=0)
        kb.drain_grate((hw + 0.52, 0.0, d * 0.44))

    for row_i in range(3):
        wy = 1.65 + row_i * 3.15
        for c_i in range(3):
            wz = -d * 0.30 + c_i * (d * 0.30)
            if row_i == 0 and c_i == 0:
                continue
            is_lit = ((row_i * 7 + c_i * 3 + 1) % 5) == 0
            if detail <= 1:
                kb.recessed_window((hw, wy, wz), 1.18, 1.32, is_lit, c_i == 2,
                                   row_i == 1 and c_i == 0, detail=detail)
            if detail == 0 and c_i == 1 and row_i >= 1:
                kb.ac_unit((hw + 0.24, wy - 0.55, wz + 1.02))

    # Asymmetric cantilevered rusty sleeping pods with gusseted I-beam brackets
    pod_sz = (1.58, 2.58, 3.65)
    pod_y, pod_z = 4.85, d * 0.24
    kb.box(pod_sz, (hw + pod_sz[0] * 0.45, pod_y, pod_z), "rust", bevel=0.05 if detail == 0 else 0.0)
    kb.box((pod_sz[0] + 0.36, 0.15, pod_sz[2] + 0.32),
           (hw + pod_sz[0] * 0.52, pod_y + pod_sz[1] * 0.5 + 0.07, pod_z), "rust_dark")
    if detail <= 1:
        kb.recessed_window((hw + pod_sz[0] * 0.95, pod_y + 0.12, pod_z), 1.10, 0.92, True, False, False, detail=detail)
        kb.balcony((hw, 3.38, -d * 0.26), 1.12, 3.2, detail=detail)
        kb.balcony((hw, 6.68, -d * 0.06), 1.05, 3.0, detail=detail)
    if detail == 0:
        for bz in (-1.25, 1.25):
            kb.i_beam_bracket((hw, pod_y - pod_sz[1] * 0.5 - 0.04, pod_z + bz), 1.40, 1.15)
        kb.i_beam_bracket((hw, 6.80, -d * 0.32), 1.20, 0.95)

    # Upper corner pod + roof plant
    kb.box((1.38, 2.38, 2.85), (hw + 0.56, 8.0, -d * 0.32), "rust_dark", bevel=0.04 if detail == 0 else 0.0)
    kb.roof_hatch((-1.4, h, -2.6), (2.4, 2.2, 2.8), detail=detail)
    kb.cistern_on_legs((-0.8, h, 3.2), 1.05, 2.2, 1.2, detail=detail)
    if detail <= 1:
        kb.cylinder_y((-2.4, h, -3.2), 0.055, 4.5, "steel", segments=6)


# ── Kit 02: Market Arcade (8.8 x 13.0 x 6.4 m) ──────────────────────────────
def build_market_arcade(kb: kc.KitBuilder, detail: int):
    w, d, h = 8.8, 13.0, 6.4
    hw = w * 0.5
    kb.box((w - 2.0, 3.2, d), (-1.0, 1.6, 0.0), "concrete_worn")
    kb.box((w, 3.2, d), (0.0, 4.8, 0.0), "concrete", bevel=0.05 if detail == 0 else 0.0)
    if detail <= 1:
        kb.slab_band(3.22, w, d)
    kb.parapet_ring(h, w, d, 0.46, 0.26, detail=detail)

    # Sheltered colonnade piers along +X
    if detail <= 1:
        for pi in range(4):
            pz = -d * 0.44 + pi * (d * 0.293)
            kb.box((0.48, 3.2, 0.48), (hw - 0.24, 1.6, pz), "concrete_dark", bevel=0.04 if detail == 0 else 0.0)
        kb.rolled_shutter((hw - 1.98, 0.0, -d * 0.29), 3.1, 2.75, 0.05, "steel_light", detail=detail)
        kb.rolled_shutter((hw - 1.98, 0.0, 0.0), 3.3, 2.75, 0.92, "tarp_tin", detail=detail)
        kb.rolled_shutter((hw - 1.98, 0.0, d * 0.29), 3.1, 2.75, 0.35, "teal_trim", detail=detail)

    # Open stall counter, stools & sodium bar
    if detail == 0:
        kb.box((0.96, 1.02, 3.2), (hw - 1.15, 0.51, 0.0), "concrete_dark")
        kb.box((1.14, 0.11, 3.45), (hw - 1.12, 1.06, 0.0), "rust", bevel=0.03)
        for si in range(3):
            kb.cylinder_y((hw - 0.40, 0.0, -1.0 + si * 1.0), 0.18, 0.54, "rust_dark", segments=8)
            kb.cylinder_y((hw - 0.40, 0.54, -1.0 + si * 1.0), 0.22, 0.06, "steel_light", segments=8)
        kb.box((0.20, 0.12, 2.95), (hw - 0.88, 2.68, 0.0), "sodium")
        # Angled steel tie-rods holding awnings
        for bi in range(3):
            bz = -d * 0.29 + bi * (d * 0.29)
            for sz in (-1.35, 1.35):
                kb.beam((hw + 0.02, 3.42, bz + sz), (hw + 1.25, 2.66, bz + sz), 0.04, 0.04, "steel")

    # Deep tilted corrugated ochre/tin awnings
    for bi in range(3):
        bz = -d * 0.29 + bi * (d * 0.29)
        mat = "tarp_ochre" if bi == 1 else "tarp_tin"
        kb.box((1.70, 0.10, 3.60), (hw + 0.62, 2.84, bz), mat, bevel=0.02 if detail == 0 else 0.0,
               rot_euler_godot=(0.0, 0.0, -0.26))

    if detail <= 1:
        for mi in range(3):
            mz = -d * 0.29 + mi * (d * 0.29)
            kb.recessed_window((hw, 4.8, mz), 2.4, 1.25, mi == 1, False, False, detail=detail)
        kb.hanging_sign((hw, 4.2, -d * 0.44), detail=detail)
    if detail == 0:
        kb.crate_stack((hw - 0.85, 0.0, d * 0.35), 3)
        kb.crate_stack((-1.4, h, 2.6), 2)
    kb.roof_hatch((-1.2, h, -3.5), (2.2, 2.0, 2.5), detail=detail)


# ── Kit 03: Hover Repair Dock (9.6 x 13.0 x 5.8 m) ──────────────────────────
def build_hover_repair_dock(kb: kc.KitBuilder, detail: int):
    w, d, h = 9.6, 13.0, 5.8
    hw = w * 0.5
    kb.box((w, h, d), (0.0, h * 0.5, 0.0), "concrete", bevel=0.06 if detail == 0 else 0.0)
    if detail <= 1:
        kb.slab_band(3.0, w, d)
    kb.parapet_ring(h, w, d, 0.38, 0.24, detail=detail)

    # Large rolled-up garage bay door + recessed shadow + hazard lintel
    kb.box((0.20, 4.1, 5.4), (hw - 0.01, 2.05, -0.4), "win_dark")
    if detail <= 1:
        kb.rolled_shutter((hw + 0.06, 0.0, -0.4), 5.2, 4.0, 0.68, "steel_light", detail=detail)
        kb.box((0.20, 0.14, 4.6), (hw + 0.28, 4.48, -0.4), "sodium")
        kb.box((0.22, 0.17, 5.85), (hw + 0.11, 4.64, -0.4), "hazard_yel")
    if detail == 0:
        kb.fuel_drum((hw + 0.54, 0.0, 3.2), "rust")
        kb.fuel_drum((hw + 0.54, 0.0, 4.0), "teal_trim")
        kb.fuel_drum((hw + 0.54, 0.0, -3.8), "rust_dark")
        kb.recessed_door((hw, 0.0, 4.8), 1.15, 2.2, "rust_dark", detail=0)
        kb.ac_unit((hw + 0.25, 3.8, 4.8))
        kb.fuel_drum((-3.2, h, -1.6), "rust")
        kb.fuel_drum((-3.2, h, -2.35), "hazard_yel")

    # Twin sawtooth skylights along rear strip (clear of 5x7 m pad!)
    for si in range(2):
        sx = -2.6 + si * 2.4
        kb.box((2.15, 0.16, 1.95), (sx, h + 0.56, -5.2), "rust_dark",
               bevel=0.02 if detail == 0 else 0.0, rot_euler_godot=(0.36, 0.0, 0.0))
        if detail <= 1:
            kb.box((1.88, 0.56, 0.09), (sx, h + 0.36, -4.35), "win_warm_dim")

    kb.hover_pad((0.4, h + 0.02, 1.2), open_front=True, open_back=False, detail=detail)
    kb.gantry_crane((-3.3, h, 3.6), jib_dir=1.0, mast_h=4.8, jib_len=4.4, detail=detail)


# ── Kit 04: Utility Pump House (9.2 x 12.6 x 6.2 m) ─────────────────────────
def build_utility_pump_house(kb: kc.KitBuilder, detail: int):
    w, d, h = 9.2, 12.6, 6.2
    hw = w * 0.5
    kb.box((w, h, d), (0.0, h * 0.5, 0.0), "concrete_dark", bevel=0.06 if detail == 0 else 0.0)
    if detail <= 1:
        kb.slab_band(3.6, w, d)
    kb.parapet_ring(h, w, d, 0.48, 0.32, "concrete", detail=detail)

    # Heavy sloped poured-concrete buttresses gripping street edge (+X)
    for bi in range(3):
        bz = -d * 0.34 + bi * (d * 0.34)
        kb.prism_xy([(hw, 0.0), (hw, 4.4), (hw + 0.46, 4.4), (hw + 1.36, 0.0)],
                    bz - 0.45, bz + 0.45, "concrete", bevel=0.03 if detail == 0 else 0.0)

    # Flanged vertical manifold pipes + valve wheel + drain grate + transformer
    if detail <= 1:
        kb.flanged_pipe((hw + 0.36, -0.4, -1.6), h + 0.6, 0.22, valve=True, mat="rust", detail=detail)
        kb.flanged_pipe((hw + 0.36, -0.4, -0.7), h + 0.6, 0.17, valve=False, mat="rust_dark", detail=detail)
        kb.box((0.86, 1.56, 1.46), (hw + 0.45, 0.78, 2.2), "steel", bevel=0.03 if detail == 0 else 0.0)
        kb.box((0.07, 0.11, 0.38), (hw + 0.90, 1.24, 2.2), "amber_beacon")
        # Door positioned in the clear bay between front buttress and manifold pipes
        kb.recessed_door((hw, 0.0, -2.95), 1.08, 2.15, "steel_light", detail=detail)
        kb.balcony((hw, 3.85, 2.0), 1.15, 3.4, detail=detail)
    if detail == 0:
        kb.drain_grate((hw + 0.66, 0.0, -0.7))

    # Twin cylindrical rusted brine cisterns on braced legs + exhaust stacks
    kb.cistern_on_legs((-1.4, h, -2.5), 1.38, 3.3, 2.0, detail=detail)
    kb.cistern_on_legs((-1.4, h, 2.2), 1.22, 2.8, 1.8, detail=detail)
    kb.box((2.15, 1.42, 3.25), (2.2, h + 0.71, 2.4), "steel", bevel=0.04 if detail == 0 else 0.0)
    for st in range(2):
        kb.cylinder_y((2.2, h + 1.40, 1.6 + st * 1.4), 0.30, 2.2, "steel_light", segments=8 if detail == 0 else 6)
    kb.box((0.26, 0.26, 0.26), (2.2, h + 3.74, 1.6), "amber_beacon")


# ── Kit 05: Freight & Taxi Transfer (9.4 x 12.6 x 5.6 m + 11.4 m lift) ──────
def build_freight_taxi_transfer(kb: kc.KitBuilder, detail: int):
    w, d, h = 9.4, 12.6, 5.6
    hw = w * 0.5
    kd = d - 3.0  # 9.6 m kiosk shifted to z = +1.5
    kb.box((w, h, kd), (0.0, h * 0.5, 1.5), "concrete", bevel=0.06 if detail == 0 else 0.0)
    if detail <= 1:
        kb.box((w + 0.16, 0.20, kd + 0.16), (0.0, 2.9, 1.5), "concrete_dark", bevel=0.02 if detail == 0 else 0.0)
    # Parapet ring centered around z=+1.5
    hx, hz = w * 0.5, kd * 0.5
    for sx in (-1.0, 1.0):
        kb.box((0.24, 0.36, kd), (sx * (hx - 0.12), h + 0.18, 1.5), "concrete_dark")
        if detail == 0:
            kb.box((0.33, 0.10, kd + 0.09), (sx * (hx - 0.12), h + 0.41, 1.5), "steel_light")
    for sz in (-1.0, 1.0):
        kb.box((w, 0.36, 0.24), (0.0, h + 0.18, 1.5 + sz * (hz - 0.12)), "concrete_dark")
        if detail == 0:
            kb.box((w + 0.09, 0.10, 0.33), (0.0, h + 0.41, 1.5 + sz * (hz - 0.12)), "steel_light")

    kb.truss_lift_tower((0.8, 0.0, -4.6), 3.1, 3.1, 11.4, 0.45, detail=detail)

    # Loading dock ledge, shutter & canopy
    kb.box((2.15, 0.72, 5.25), (hw + 0.9, 0.36, 2.0), "concrete_dark", bevel=0.04 if detail == 0 else 0.0)
    if detail <= 1:
        kb.rolled_shutter((hw + 0.04, 0.72, 2.0), 3.6, 2.4, 0.75, "rust", detail=detail)
        kb.recessed_window((hw, 4.35, 1.8), 3.2, 1.15, True, False, False, detail=detail)
    if detail == 0:
        kb.crate_stack((hw + 1.1, 0.72, 3.6), 2)
        for sz in (-0.3, 4.3):
            kb.beam((hw + 0.02, 4.25, sz), (hw + 1.95, 3.32, sz), 0.045, 0.045, "steel")
    kb.box((2.25, 0.11, 5.45), (hw + 1.1, 3.55, 2.0), "tarp_tin",
           bevel=0.02 if detail == 0 else 0.0, rot_euler_godot=(0.0, 0.0, -0.22))

    kb.hover_pad((-0.2, h + 0.02, 1.6), open_front=True, open_back=False, detail=detail)
    kb.cylinder_y((-3.8, h, 5.4), 0.09, 4.6, "steel", segments=6)
    kb.box((0.30, 0.30, 0.30), (-3.8, h + 4.74, 5.4), "amber_beacon")


def main():
    _save_kit("TenementHive.blend", build_tenement_hive)
    _save_kit("MarketArcade.blend", build_market_arcade)
    _save_kit("HoverRepairDock.blend", build_hover_repair_dock)
    _save_kit("UtilityPumpHouse.blend", build_utility_pump_house)
    _save_kit("FreightTaxiTransfer.blend", build_freight_taxi_transfer)


if __name__ == "__main__":
    main()

"""Generate Kits 07, 08, and 09 for Lower Doggerland in Blender (LOD0 / LOD1 / LOD2):

  - Kit 07: HeavyRepairBay.blend  (12.6 x 16.4 x 8.4 m) — heavy hover-truck hangar bay,
            external braced steel portal gantry crane, sawtooth clerestory, exhaust stacks
  - Kit 08: MedClinic.blend       (10.2 x 13.8 x 9.2 m) — pale weathered concrete aid post,
            sheltered triage porte-cochere, muted crimson cross lightbox, cryo tanks,
            rooftop 5x7 m Med-Evac H-pad
  - Kit 09: CapsuleHotel.blend    ( 9.2 x 13.6 x 16.4 m) — Metabolist twin-core concrete
            spine with 22 staggered jutting sleeping pods & recessed porthole windows,
            lobby reception, vertical sign totem (19.2 m beacon)

Run via:
  blender -b --python-exit-code 1 -P tools/doggerland_kits/build_kits_07_09.py
"""
import math
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Matrix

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
    bpy.data.collections["LOD1"].hide_viewport = True
    bpy.data.collections["LOD2"].hide_viewport = True
    out = HERE / filename
    bpy.ops.wm.save_as_mainfile(filepath=str(out))
    print(f"SAVED {out}")


def _pod_with_porthole(kb: kc.KitBuilder, center, sx: float, sy: float, sz: float,
                       pod_mat: str, lit: bool, face_sign: float, detail: int):
    """Single prefabricated Metabolist capsule pod with bevelled collar and recessed porthole."""
    cx, cy, cz = center
    kb.box((sx, sy, sz), center, pod_mat, bevel=0.08 if detail == 0 else 0.0)
    if detail <= 1:
        fx = cx + face_sign * (sx * 0.5 + 0.02)
        # Bevelled steel frame collar + clearly proud glass pane (zero coplanar Z-fighting!)
        kb.box((0.09, 0.96, 1.10), (fx, cy + 0.04, cz), "steel_light" if detail == 0 else "steel")
        kb.box((0.05, 0.72, 0.86), (fx + face_sign * 0.05, cy + 0.04, cz), "win_warm" if lit else "win_dark")
        if detail == 0:
            # Subtle steel maintenance louver / rain hood above porthole
            kb.box((0.18, 0.06, 1.18), (fx + face_sign * 0.07, cy + 0.56, cz), "steel")
            kb.box((0.08, 0.24, 0.42), (fx + face_sign * 0.03, cy - 0.58, cz), "steel")


# ── Kit 07: Heavy Repair Block (12.6 x 16.4 x 8.4 m) ────────────────────────
def build_heavy_repair_bay(kb: kc.KitBuilder, detail: int):
    w, d, h = 12.6, 16.4, 8.4
    hw, hd = w * 0.5, d * 0.5
    bev = 0.06 if detail == 0 else 0.0

    # Broad muscular poured-concrete hangar hull + heavy structural side pilasters
    kb.box((w, h, d), (0.0, h * 0.5, 0.0), "concrete_dark", bevel=bev)
    kb.slab_band(4.4, w, d, h=0.28, mat="concrete")
    kb.parapet_ring(h, w, d, 0.54, 0.34, "concrete", detail=detail)

    for sz in (-1.0, 1.0):
        for px in (-4.4, -1.4, 1.4, 4.4):
            kb.box((0.52, h, 0.42), (px, h * 0.5, sz * (hd + 0.12)), "concrete", bevel=0.03 if detail == 0 else 0.0)

    # Massive 9.2 x 6.0 m heavy hover-truck hangar bay on +X facade
    kb.box((0.28, 6.2, 9.6), (hw - 0.02, 3.1, 0.0), "win_dark")
    if detail <= 1:
        kb.rolled_shutter((hw + 0.08, 0.0, 0.0), 9.0, 5.9, 0.72, "steel_light", detail=detail)
        kb.box((0.28, 0.24, 10.2), (hw + 0.18, 6.32, 0.0), "hazard_yel")
        kb.box((0.22, 0.16, 8.6), (hw + 0.38, 6.05, 0.0), "sodium")
        # Side heavy steel bumper bollards flanking bay (no wheeled markings!)
        for sz in (-5.2, 5.2):
            kb.cylinder_y((hw + 0.72, 0.0, sz), 0.22, 1.25, "hazard_yel", segments=8 if detail == 0 else 6)
            kb.cylinder_y((hw + 0.72, 0.0, sz), 0.26, 0.16, "steel", segments=8 if detail == 0 else 6)
        # Side personnel door & workshop windows
        kb.recessed_door((hw, 0.0, -6.5), 1.25, 2.35, "rust_dark", detail=detail)
        kb.recessed_window((hw, 5.8, 6.4), 2.1, 1.25, True, False, False, detail=detail)
    if detail == 0:
        # Spare thruster oil drums & crates stacked right beside bay
        for dz in (6.1, 6.85):
            kb.fuel_drum((hw + 0.80, 0.0, dz), "rust")
        kb.fuel_drum((hw + 1.50, 0.0, 6.45), "teal_trim")
        kb.crate_stack((hw + 1.0, 0.0, -5.8), 3)
        # Side exhaust louver banks
        for sz in (-1.0, 1.0):
            kb.box((3.2, 1.6, 0.24), (0.0, 6.2, sz * (hd + 0.12)), "win_dark")
            for li in range(5):
                kb.box((3.0, 0.08, 0.28), (0.0, 5.6 + li * 0.30, sz * (hd + 0.16)), "steel_light")

    # External massive yellow/rust portal gantry frame protruding in front of bay (+X)
    g_x = hw + 2.6
    if detail <= 1:
        for sz in (-5.6, 5.6):
            kb.box((0.52, 7.6, 0.52), (g_x, 3.8, sz), "rust", bevel=0.03 if detail == 0 else 0.0)
            kb.box((0.76, 0.42, 0.76), (g_x, 0.21, sz), "concrete_dark")
            if detail == 0:
                kb.beam((hw + 0.1, 7.2, sz), (g_x, 7.2, sz), 0.34, 0.34, "rust_dark")
                kb.beam((hw + 0.1, 5.2, sz), (g_x, 7.0, sz), 0.16, 0.16, "steel")
        # Overhead travelling crane girder beam spanning across bay!
        kb.box((0.72, 0.82, 12.2), (g_x, 7.72, 0.0), "hazard_yel", bevel=0.04 if detail == 0 else 0.0)
        kb.box((0.46, 0.34, 0.62), (g_x, 7.12, -1.2), "steel")  # hoist trolley
        if detail == 0:
            kb.cylinder_y((g_x, 4.95, -1.2), 0.04, 2.05, "steel", segments=6)
            kb.box((0.36, 0.42, 0.32), (g_x, 4.82, -1.2), "hazard_yel")
    else:
        kb.box((0.8, 0.9, 12.0), (g_x, 7.7, 0.0), "hazard_yel")

    # Rooftop sawtooth skylights + twin heavy diesel/thermal exhaust stacks
    for si in range(3 if detail <= 1 else 2):
        sx = -3.4 + si * 3.1
        kb.box((2.4, 0.18, 9.6), (sx, h + 0.88, -1.2), "rust_dark",
               rot_euler_godot=(0.0, 0.0, 0.38))
        if detail <= 1:
            kb.box((0.12, 0.82, 9.2), (sx + 1.05, h + 0.56, -1.2), "win_warm_dim")
    kb.box((3.2, 1.8, 4.2), (-2.8, h + 0.9, 5.4), "steel", bevel=0.04 if detail == 0 else 0.0)
    for px in (-3.6, -2.0):
        kb.cylinder_y((px, h + 1.75, 5.4), 0.42, 3.6, "rust", segments=8 if detail == 0 else 6)
    kb.box((0.26, 0.26, 0.26), (-3.6, h + 5.5, 5.4), "amber_beacon")


# ── Kit 08: Aid Post / Medical Clinic (10.2 x 13.8 x 9.2 m) ─────────────────
def build_med_clinic(kb: kc.KitBuilder, detail: int):
    w, d, h = 10.2, 13.8, 9.2
    hw, hd = w * 0.5, d * 0.5
    bev = 0.06 if detail == 0 else 0.0

    # Pale weathered civic concrete shell (starkly distinguishable from grey/rust blocks!)
    kb.box((w, h, d), (0.0, h * 0.5, 0.0), "clinic_white", bevel=bev)
    kb.box((w + 0.22, 1.35, d + 0.22), (0.0, 0.675, 0.0), "concrete_dark")  # clean dark splash plinth
    kb.slab_band(4.6, w, d, h=0.26, mat="teal_trim")
    kb.parapet_ring(h, w, d, 0.46, 0.30, "concrete_dark", detail=detail)

    # Sheltered triage porte-cochere canopy along +X entrance
    canopy_w = 3.2
    kb.box((canopy_w, 0.42, 8.6), (hw + canopy_w * 0.5, 3.95, 0.0), "clinic_white", bevel=bev)
    kb.box((canopy_w + 0.14, 0.18, 8.76), (hw + canopy_w * 0.5, 4.18, 0.0), "teal_trim")
    if detail <= 1:
        # Paired chamfered concrete columns supporting canopy
        for sz in (-3.8, 3.8):
            kb.box((0.46, 3.85, 0.46), (hw + canopy_w - 0.38, 1.925, sz), "concrete_dark", bevel=0.04 if detail == 0 else 0.0)
        # Soft cool-teal diffused light panel underneath porte-cochere
        kb.box((1.15, 0.08, 6.2), (hw + canopy_w * 0.45, 3.70, 0.0), "med_teal_light")
        # Wide sliding triage glass entrance (stepped cleanly proud to avoid Z-fighting!)
        kb.box((0.16, 2.65, 3.4), (hw + 0.02, 1.325, 0.0), "steel")
        kb.box((0.05, 2.42, 3.0), (hw + 0.13, 1.24, 0.0), "med_teal_light")
        if detail == 0:
            kb.box((0.04, 2.44, 0.08), (hw + 0.165, 1.24, 0.0), "steel_light")
            # Reception waiting window on flank + recessed upper clinic windows
            kb.recessed_window((hw, 1.9, -4.8), 2.1, 1.25, True, False, False, detail=0)
            kb.recessed_window((hw, 1.9, 4.8), 2.1, 1.25, True, False, False, detail=0)
        for wz in (-4.4, -1.5, 1.5, 4.4):
            kb.recessed_window((hw, 6.8, wz), 1.85, 1.35, (wz < 2.0), False, False, detail=detail)

    # Signature visual icon: muted backlit crimson medical cross on recessed lightbox (+X facade & roof!)
    kb.box((0.22, 2.35, 2.35), (hw + canopy_w + 0.04, 5.25, 0.0), "concrete_dark", bevel=0.03 if detail == 0 else 0.0)
    kb.box((0.10, 1.85, 0.56), (hw + canopy_w + 0.14, 5.25, 0.0), "med_cross")
    kb.box((0.10, 0.56, 1.85), (hw + canopy_w + 0.14, 5.25, 0.0), "med_cross")
    # Second side cross facing -Z/+Z so readable from approach avenues
    for sz in (-1.0, 1.0):
        kb.box((2.1, 2.1, 0.22), (0.0, 6.8, sz * (hd + 0.08)), "concrete_dark")
        kb.box((0.50, 1.60, 0.10), (0.0, 6.8, sz * (hd + 0.18)), "med_cross")
        kb.box((1.60, 0.50, 0.10), (0.0, 6.8, sz * (hd + 0.18)), "med_cross")

    # Rooftop Med-Evac 5x7 m H-pad (with subtle crimson cross!) + cryo/O2 tanks
    kb.hover_pad((0.4, h + 0.02, -0.8), open_front=True, open_back=False, detail=detail)
    # Subtle crimson cross overlay on pad center for instant airborne med-evac read
    kb.box((0.36, 0.05, 2.2), (0.4, h + 0.135, -0.8), "med_cross")
    kb.box((2.2, 0.05, 0.36), (0.4, h + 0.135, -0.8), "med_cross")

    # Twin cryo-oxygen tanks in steel cage + compact HVAC unit on rear strip
    segs = 10 if detail == 0 else 6
    for tx in (-2.9, -1.6):
        kb.cylinder_y((tx, h + 0.1, 4.9), 0.52, 2.4, "clinic_white", segments=segs, smooth=(detail == 0))
        kb.cylinder_y((tx, h + 2.5, 4.9), 0.50, 0.32, "teal_trim", segments=segs, radius_top=0.14)
    if detail <= 1:
        kb.box((2.4, 1.3, 2.2), (2.2, h + 0.65, 5.0), "steel_light")


# ── Kit 09: Capsule Hotel (9.2 x 13.6 x 16.4 m, Metabolist twin-core) ───────
def build_capsule_hotel(kb: kc.KitBuilder, detail: int):
    w, d, h = 9.2, 13.6, 16.4
    hw, hd = w * 0.5, d * 0.5
    bev = 0.05 if detail == 0 else 0.0

    # Recessed dark lobby plinth (0 – 3.6 m) with glowing reception & overhang canopy
    kb.box((w - 0.8, 3.6, d - 0.4), (-0.4, 1.8, 0.0), "concrete_dark", bevel=bev)
    kb.box((w, 0.36, d), (0.0, 3.68, 0.0), "concrete", bevel=bev)
    if detail <= 1:
        # Warm reception lobby window + recessed double entry + vertical totem sign
        kb.recessed_door((hw - 0.8, 0.0, -2.8), 1.65, 2.45, "teal_trim", detail=detail)
        kb.recessed_window((hw - 0.8, 1.85, 2.0), 4.4, 1.75, True, False, False, detail=detail)
        kb.box((2.2, 0.18, 9.6), (hw + 0.1, 3.25, 0.0), "rust_dark", bevel=0.03 if detail == 0 else 0.0)
        kb.box((0.20, 0.12, 6.0), (hw + 0.5, 3.12, 0.0), "sodium")
        # Vertical hotel sign totem mounted along +Z corner
        kb.box((0.78, 7.2, 0.24), (hw + 0.65, 9.2, -hd + 0.6), "rust_dark")
        kb.box((0.52, 1.1, 0.28), (hw + 0.65, 11.4, -hd + 0.6), "sodium")
        kb.box((0.52, 1.1, 0.28), (hw + 0.65, 9.2, -hd + 0.6), "amber_beacon")
        kb.box((0.52, 1.1, 0.28), (hw + 0.65, 7.0, -hd + 0.6), "sodium")

    # Twin vertical concrete structural elevator/stair cores flanking the capsule grid
    kb.box((w - 1.2, h - 3.6, d - 1.0), (-0.4, 3.6 + (h - 3.6) * 0.5, 0.0), "concrete_dark")
    for sz in (-hd + 1.2, hd - 1.2):
        kb.box((w - 0.2, h, 2.1), (-0.1, h * 0.5, sz), "concrete", bevel=bev)
    kb.parapet_ring(h, w - 0.6, d - 0.6, 0.52, 0.30, "concrete_dark", detail=detail)

    # Stacked asymmetric jutting Metabolist capsule pods (4 floors × 3 columns per side!)
    pod_mats = ["pod_cream", "pod_olive", "rust", "concrete_patch"]
    pod_y_levels = [4.95, 7.90, 10.85, 13.80]
    pod_z_cols = [-3.35, 0.0, 3.35]

    for fi, py in enumerate(pod_y_levels):
        for ci, pz in enumerate(pod_z_cols):
            # Front (+X) staggered pods (iconic asymmetric push-pull!)
            jut_f = 0.55 + ((fi * 3 + ci * 5) % 4) * 0.24
            mat_f = pod_mats[(fi + ci * 2) % len(pod_mats)]
            lit_f = ((fi * 7 + ci * 3) % 3) == 0
            _pod_with_porthole(kb, (hw - 0.5 + jut_f * 0.5, py, pz),
                               2.2 + jut_f, 2.28, 2.72, mat_f, lit_f, 1.0, detail)
            # Rear (-X) pods (keep strong 360-degree architectural read!)
            if detail <= 1 or (fi % 2 == 0):
                jut_b = 0.35 + ((fi + ci) % 3) * 0.22
                mat_b = pod_mats[(fi * 3 + ci + 1) % len(pod_mats)]
                lit_b = ((fi * 5 + ci * 2) % 4) == 0
                _pod_with_porthole(kb, (-hw + 0.5 - jut_b * 0.5, py, pz),
                                   2.0 + jut_b, 2.28, 2.72, mat_b, lit_b, -1.0, detail)

    # Rooftop stair bulkhead, water cistern & 19.2 m beacon mast
    kb.roof_hatch((-1.6, h, -3.2), (2.8, 2.3, 3.2), detail=detail)
    kb.cistern_on_legs((1.2, h, 3.4), 1.05, 2.1, 1.1, detail=detail)
    kb.cylinder_y((-1.8, h + 2.3, -3.2), 0.08, 2.8, "steel", segments=6)
    kb.box((0.28, 0.28, 0.28), (-1.8, 19.2, -3.2), "amber_beacon")


def main():
    _save_kit("HeavyRepairBay.blend", build_heavy_repair_bay)
    _save_kit("MedClinic.blend", build_med_clinic)
    _save_kit("CapsuleHotel.blend", build_capsule_hotel)


if __name__ == "__main__":
    main()

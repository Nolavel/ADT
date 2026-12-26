"""Generate Kit 06 — Hydroponic & Condensate Stack (.blend with LOD0 / LOD1 / LOD2).

Standalone generator so hand-edited Kits 01–05 .blend files are never overwritten.
Matches approved scheme docs/concepts/doggerland_lower/kit06_hydroponic_scheme.jpg
and kit06_opposite_shore_view.jpg:
  - Footprint: 9.6 x 13.8 m (Godot local +X street facade, +Y up, +Z length)
  - Main body: 15.2 m (4–5 storeys: thermal plinth 0–3.8 m + 3 ribbed grow-bay storeys)
  - Exhaust stack + aviation beacon: 19.5 m
  - Zero H-pad (preserves scarcity of rooftop landing pads)

Run via:
  blender -b --python-exit-code 1 -P tools/doggerland_kits/build_kit06.py
  blender -b tools/doggerland_kits/HydroponicStack.blend --python-exit-code 1 -P tools/doggerland_kits/export_kits.py
"""
import math
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import kit_common as kc


def _cylinder_z(kb: kc.KitBuilder, center, radius: float, length: float, mat_name: str,
                segments: int = 12, smooth: bool = True):
    """Horizontal cylinder aligned along Godot Z (Blender Y)."""
    cx, cy, cz = center
    rot = Matrix.Rotation(math.pi * 0.5, 4, "X")
    xf = Matrix.Translation(kc.to_b(cx, cy, cz)) @ rot
    res = bmesh.ops.create_cone(
        kb.bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=xf,
    )
    vset = set(res["verts"])
    faces = [f for f in kb.bm.faces if all(v in vset for v in f.verts)]
    idx = kb.mat_idx[mat_name]
    for f in faces:
        f.material_index = idx
        f.smooth = smooth and abs(f.normal.y) < 0.7


def _cylinder_x(kb: kc.KitBuilder, center, radius: float, length: float, mat_name: str,
                segments: int = 12, smooth: bool = True):
    """Horizontal cylinder aligned along Godot X (Blender X)."""
    cx, cy, cz = center
    rot = Matrix.Rotation(math.pi * 0.5, 4, "Y")
    xf = Matrix.Translation(kc.to_b(cx, cy, cz)) @ rot
    res = bmesh.ops.create_cone(
        kb.bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=xf,
    )
    vset = set(res["verts"])
    faces = [f for f in kb.bm.faces if all(v in vset for v in f.verts)]
    idx = kb.mat_idx[mat_name]
    for f in faces:
        f.material_index = idx
        f.smooth = smooth and abs(f.normal.x) < 0.7


def _prism_yz(kb: kc.KitBuilder, pts_zy, x0: float, x1: float, mat_name: str, bevel: float = 0.0):
    """Extrude a 2D polygon in Godot (Z, Y) across Godot X in [x0, x1] (for battered side plinth)."""
    left_v = [kb.bm.verts.new(kc.to_b(x0, py, pz)) for (pz, py) in pts_zy]
    right_v = [kb.bm.verts.new(kc.to_b(x1, py, pz)) for (pz, py) in pts_zy]
    n = len(pts_zy)
    faces = [kb.bm.faces.new(left_v), kb.bm.faces.new(list(reversed(right_v)))]
    for i in range(n):
        j = (i + 1) % n
        faces.append(kb.bm.faces.new([left_v[i], right_v[i], right_v[j], left_v[j]]))
    bmesh.ops.recalc_face_normals(kb.bm, faces=faces)
    kb._tag_faces(faces, mat_name)
    if bevel > 0.0:
        vset = set(left_v + right_v)
        edges = [e for e in kb.bm.edges if e.verts[0] in vset and e.verts[1] in vset]
        bev = bmesh.ops.bevel(kb.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        kb._tag_faces(bev["faces"], mat_name)


def build_hydroponic_stack(kb: kc.KitBuilder, detail: int):
    w, d = 9.6, 13.8
    hw, hd = w * 0.5, d * 0.5
    plinth_h = 3.8
    body_h = 15.2
    grow_top = 14.2
    bev = 0.06 if detail == 0 else 0.0

    # ── 1. Battered Poured-Concrete Thermal Plinth (0.0 – 3.8 m) ─────────────
    # Slightly wider at base (batter = 0.55 m outward) anchoring firmly into basalt
    kb.box((w, plinth_h, d), (0.0, plinth_h * 0.5, 0.0), "concrete_dark", bevel=bev)
    kb.prism_xy([(-hw - 0.58, 0.0), (hw + 0.58, 0.0), (hw, plinth_h), (-hw, plinth_h)],
                -hd, hd, "concrete_worn", bevel=0.04 if detail == 0 else 0.0)
    if detail <= 1:
        _prism_yz(kb, [(-hd - 0.52, 0.0), (hd + 0.52, 0.0), (hd, plinth_h), (-hd, plinth_h)],
                  -hw, hw, "concrete_worn", bevel=0.04 if detail == 0 else 0.0)
    # Heavy plinth cap ledge (separates thermal bunker from translucent grow-bays)
    kb.box((w + 0.42, 0.34, d + 0.42), (0.0, plinth_h + 0.12, 0.0), "concrete_dark", bevel=bev * 0.6)

    # Plinth street facade (+X): airlock loading bay, ration pickup window, flanged brine pipes
    if detail <= 1:
        # Recessed armored double airlock loading door framed cleanly proud of battered plinth
        kb.box((0.58, 2.72, 2.78), (hw + 0.34, 1.36, -2.1), "concrete_dark", bevel=0.04 if detail == 0 else 0.0)
        kb.box((0.14, 2.34, 2.26), (hw + 0.58, 1.19, -2.1), "steel_light")
        kb.box((0.20, 0.12, 2.50), (hw + 0.68, 2.60, -2.1), "sodium")
        if detail == 0:
            # Door seam, locking bars & heavy steel sill
            kb.box((0.06, 2.30, 0.06), (hw + 0.66, 1.19, -2.1), "steel")
            kb.box((0.28, 0.14, 2.42), (hw + 0.66, 0.07, -2.1), "steel")
            for sz in (-0.38, 0.38):
                kb.box((0.08, 0.36, 0.08), (hw + 0.68, 1.16, -2.1 + sz), "rust_dark")
        # Warm amber ration pickup window framed cleanly proud of battered plinth
        kb.box((0.46, 1.44, 2.56), (hw + 0.30, 1.72, 3.05), "concrete_dark", bevel=0.03 if detail == 0 else 0.0)
        kb.box((0.10, 1.06, 2.15), (hw + 0.50, 1.72, 3.05), "win_warm")
        if detail == 0:
            kb.box((0.08, 1.06, 0.06), (hw + 0.54, 1.72, 3.05), "steel")
            kb.box((0.52, 0.11, 2.62), (hw + 0.72, 1.14, 3.05), "rust") # pickup ledge
            kb.box((1.05, 0.08, 2.95), (hw + 0.88, 2.54, 3.05), "tarp_tin",
                   rot_euler_godot=(0.0, 0.0, -0.32))
            for sz in (-1.2, 1.2):
                kb.beam((hw + 0.44, 3.08, 3.05 + sz), (hw + 1.26, 2.38, 3.05 + sz), 0.04, 0.04, "steel")
        # Flanged twin brine intake pipes descending from plinth into basalt + floor drain grate
        kb.flanged_pipe((hw + 0.76, -0.35, -5.0), plinth_h + 0.55, 0.20, valve=(detail == 0), mat="rust", detail=detail)
        kb.flanged_pipe((hw + 0.76, -0.35, -4.15), plinth_h + 0.55, 0.15, valve=False, mat="rust_dark", detail=detail)
        if detail == 0:
            kb.drain_grate((hw + 1.12, 0.0, -4.15))
            # Wall louver vent on plinth
            kb.box((0.14, 0.72, 1.50), (hw + 0.36, 2.75, 0.25), "win_dark")
            for li in range(4):
                kb.box((0.17, 0.05, 1.44), (hw + 0.39, 2.48 + li * 0.18, 0.25), "steel_light")

    # ── 2. Three Stacked Hydroponic Grow-Bay Storeys (3.8 – 14.2 m) ──────────
    core_w, core_d = w - 0.56, d - 0.56
    kb.box((core_w, grow_top - plinth_h, core_d), (0.0, (plinth_h + grow_top) * 0.5, 0.0), "concrete")
    # Slab bands defining each grow-bay storey (3 storeys of ~3.45 m floor-to-floor)
    storey_ys = [3.8, 7.25, 10.70, 14.20]
    for sy in storey_ys[1:]:
        kb.slab_band(sy, w, d, h=0.34, mat="concrete_dark")

    # Perimeter parapet wall up to 15.2 m (keeps skylight roof clean!)
    kb.parapet_ring(grow_top, w, d, h=(body_h - grow_top), t=0.38, mat="concrete_dark", detail=detail)

    # Vertical concrete pilasters along +X and -X facades + recessed glowing grow-bays
    n_bays_z = 4
    bay_len_z = (d - 1.2) / n_bays_z  # ~3.15 m bay pitch
    for sx in (-1.0, 1.0):
        # Pilasters between bays
        for pi in range(n_bays_z + 1):
            pz = -(d * 0.5 - 0.6) + pi * bay_len_z
            kb.box((0.46, grow_top - plinth_h, 0.56), (sx * (hw - 0.08), (plinth_h + grow_top) * 0.5, pz),
                   "concrete_dark", bevel=0.03 if detail == 0 else 0.0)
        if detail <= 1:
            for si in range(3):
                by0 = storey_ys[si] + 0.34
                by1 = storey_ys[si + 1] - 0.22
                b_mid_y = (by0 + by1) * 0.5
                b_h = by1 - by0
                for bi in range(n_bays_z):
                    bz = -(d * 0.5 - 0.6) + (bi + 0.5) * bay_len_z
                    # Alternate subtle muted sage-green and warm sodium-amber grow racks
                    use_amber = ((si + bi) % 3 == 1)
                    if detail == 1:
                        mat = "grow_sage_dim" if not use_amber else "win_warm_dim"
                    else:
                        mat = "grow_amber" if use_amber else "grow_sage"
                    # Recessed bay glass panel
                    kb.box((0.08, b_h - 0.22, bay_len_z - 0.64),
                           (sx * (hw - 0.24), b_mid_y, bz), mat)
                    # Concrete sill apron + steel mullion grid
                    if detail == 0:
                        kb.box((0.28, 0.14, bay_len_z - 0.42), (sx * (hw - 0.14), by0 + 0.06, bz), "steel_light")
                        kb.box((0.24, 0.12, bay_len_z - 0.42), (sx * (hw - 0.16), by1 - 0.05, bz), "concrete_dark")
                        kb.box((0.12, b_h - 0.18, 0.07), (sx * (hw - 0.19), b_mid_y, bz), "steel")
                        for mi in (-0.42, 0.42):
                            kb.box((0.12, 0.065, bay_len_z - 0.58), (sx * (hw - 0.19), b_mid_y + mi, bz), "steel")

    # End-wall (+Z / -Z) narrow grow-bay slits & concrete pilasters
    n_bays_x = 2
    bay_len_x = (w - 1.2) / n_bays_x
    for sz in (-1.0, 1.0):
        for pi in range(n_bays_x + 1):
            px = -(w * 0.5 - 0.6) + pi * bay_len_x
            kb.box((0.56, grow_top - plinth_h, 0.46), (px, (plinth_h + grow_top) * 0.5, sz * (hd - 0.08)),
                   "concrete_dark", bevel=0.03 if detail == 0 else 0.0)
        if detail <= 1:
            for si in range(3):
                by0 = storey_ys[si] + 0.34
                by1 = storey_ys[si + 1] - 0.22
                b_mid_y = (by0 + by1) * 0.5
                b_h = by1 - by0
                for bi in range(n_bays_x):
                    bx = -(w * 0.5 - 0.6) + (bi + 0.5) * bay_len_x
                    mat = "grow_sage" if (detail == 0 and (si + bi) % 2 == 0) else "grow_sage_dim"
                    kb.box((bay_len_x - 0.68, b_h - 0.24, 0.08),
                           (bx, b_mid_y, sz * (hd - 0.24)), mat)
                    if detail == 0:
                        kb.box((0.07, b_h - 0.20, 0.12), (bx, b_mid_y, sz * (hd - 0.19)), "steel")
                        kb.box((bay_len_x - 0.62, 0.065, 0.12), (bx, b_mid_y, sz * (hd - 0.19)), "steel")

    # ── 3. External Braced Condensate Scrubber Riser (flank +Z, right side) ───
    rx, rz = 2.0, hd + 0.72
    if detail <= 1:
        kb.cylinder_y((rx, 0.0, rz), 0.58, 15.2, "steel_light", segments=10 if detail == 0 else 8, smooth=(detail == 0))
        # Structural steel frame collar cage around riser
        for sy in (2.0, 5.2, 8.4, 11.6, 14.5):
            kb.box((1.58, 0.18, 1.56), (rx, sy, rz - 0.12), "rust_dark")
        if detail == 0:
            for ex in (-0.72, 0.72):
                kb.box((0.12, 14.8, 0.12), (rx + ex, 7.4, rz + 0.58), "rust")
            # Cross-bracing on scrubber cage
            for y0 in (2.0, 5.2, 8.4, 11.6):
                kb.beam((rx - 0.72, y0, rz + 0.58), (rx + 0.72, y0 + 3.2, rz + 0.58), 0.065, 0.065, "rust_dark")
                kb.beam((rx + 0.72, y0, rz + 0.58), (rx - 0.72, y0 + 3.2, rz + 0.58), 0.065, 0.065, "rust_dark")
            # Top elbow connecting scrubber into louvered fan penthouse
            kb.box((1.35, 1.15, 2.35), (rx, 15.35, hd - 0.35), "steel", bevel=0.05)
    else:
        kb.box((1.25, 15.2, 1.25), (rx, 7.6, rz), "steel_light")

    # Compact exterior ladder + maintenance balcony landings along +X/+Z corner
    if detail == 0:
        for ly in (7.3, 10.75):
            kb.box((1.10, 0.14, 1.85), (hw + 0.52, ly, 4.9), "steel")
            kb.baluster_rail((hw + 1.04, ly + 0.07, 4.02), (hw + 1.04, ly + 0.07, 5.78), 0.96, 0.88, "rust_dark")
        # Ladder rails climbing +X facade near +Z end
        for lz in (4.55, 5.05):
            kb.box((0.06, 10.8, 0.06), (hw + 0.34, 9.2, lz), "rust")
        for ri in range(18):
            kb.box((0.05, 0.04, 0.50), (hw + 0.34, 4.2 + ri * 0.58, 4.8), "steel_light")

    # ── 4. Rooftop Plant (14.2 – 19.5 m): Sawtooth Skylights, Tanks, Stack ────
    # 4 pitched sawtooth glass clerestory skylights on the -Z half of the roof
    for si in range(4 if detail <= 1 else 2):
        sz = -5.0 + si * (2.05 if detail <= 1 else 3.8)
        kb.box((4.4, 0.14, 1.95), (-1.9, grow_top + 0.95, sz), "rust_dark",
               bevel=0.02 if detail == 0 else 0.0, rot_euler_godot=(0.48, 0.0, 0.0))
        if detail <= 1:
            kb.box((4.15, 0.88, 0.10), (-1.9, grow_top + 0.62, sz + 0.72), "glass_frost")

    # Twin horizontal cylindrical nutrient tanks on steel saddles (+X/-Z side)
    segs = 12 if detail == 0 else (8 if detail == 1 else 6)
    for tx in (1.5, 3.25):
        _cylinder_z(kb, (tx, grow_top + 1.38, -2.6), 0.72, 3.9, "rust", segments=segs, smooth=(detail == 0))
        if detail == 0:
            for sz_off in (-1.3, 0.0, 1.3):
                _cylinder_z(kb, (tx, grow_top + 1.38, -2.6 + sz_off), 0.76, 0.12, "steel", segments=segs, smooth=False)
                kb.box((1.12, 0.72, 0.18), (tx, grow_top + 0.36, -2.6 + sz_off), "steel")

    # Louvered fan penthouse (+Z half of roof)
    kb.box((3.8, 2.75, 4.1), (0.8, grow_top + 1.38, 3.6), "concrete_dark", bevel=0.05 if detail == 0 else 0.0)
    if detail == 0:
        kb.box((0.12, 1.45, 2.8), (2.72, grow_top + 1.65, 3.6), "win_dark")
        for li in range(6):
            kb.box((0.16, 0.06, 2.72), (2.76, grow_top + 1.05 + li * 0.22, 3.6), "steel_light")
        kb.box((0.20, 0.12, 1.0), (2.76, grow_top + 0.55, 3.6), "teal_trim")

    # Tall tapered exhaust stack rising to 19.5 m with flanged collar & amber beacon!
    kb.cylinder_y((1.65, grow_top + 2.72, 4.85), 0.68, 2.58, "rust", segments=segs, radius_top=0.52, smooth=(detail == 0))
    if detail <= 1:
        kb.cylinder_y((1.65, grow_top + 5.10, 4.85), 0.60, 0.24, "steel", segments=segs)
    kb.box((0.28, 0.28, 0.28), (1.65, 19.5, 4.85), "amber_beacon")


def main():
    kc.reset_scene()
    mats = kc.ensure_materials()
    for detail in (0, 1, 2):
        kb = kc.KitBuilder(f"LOD{detail}", mats)
        build_hydroponic_stack(kb, detail)
        obj = kb.finalize()
        print(f"  [HydroponicStack.blend] LOD{detail}: {len(obj.data.polygons)} faces")
    bpy.data.collections["LOD1"].hide_viewport = True
    bpy.data.collections["LOD2"].hide_viewport = True
    out = HERE / "HydroponicStack.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(out))
    print(f"SAVED {out}")


if __name__ == "__main__":
    main()

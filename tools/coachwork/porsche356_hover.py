"""Blender 4.0+: Porsche 356 Revival (H. David Willke) — Hover Coupe conversion (v2).

Run from repo root:
    blender -b -t 4 --python-exit-code 1 -P tools/coachwork/porsche356_hover.py

Saves:
    tools/coachwork/Porsche356Hover.blend     (LOD0 + LOD1 collections, named parts)
    assets/vehicles/porsche356_hover.glb      (clean merged hero LOD0 PBR export)
    assets/vehicles/porsche356_hover_lod1.glb (clean merged LOD1 PBR export)

Model-space helper coordinates match tools/coachwork (Godot X right, Y up, Z aft),
converted to Blender Z-up via (x, -z, y) so glTF exports with nose at Godot -Z.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
BLEND_OUT = ROOT / "tools/coachwork/Porsche356Hover.blend"
GLB_OUT = ROOT / "assets/vehicles/porsche356_hover.glb"
GLB_LOD1_OUT = ROOT / "assets/vehicles/porsche356_hover_lod1.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ── Coordinate & math helpers ────────────────────────────────────────────────

def xyz(p):
    """Godot (x, y, z aft) -> Blender (x, -z forward, y up)."""
    return Vector((float(p[0]), -float(p[2]), float(p[1])))


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0)) if e1 != e0 else 0.0
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def gauss(x, mu, sigma):
    d = (x - mu) / sigma
    return math.exp(-d * d)


def interp_curve(pts, x):
    """Smooth Catmull-Rom interpolation over sorted (x, y) control points."""
    if x <= pts[0][0]:
        return pts[0][1]
    if x >= pts[-1][0]:
        return pts[-1][1]
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            p0 = pts[max(0, i - 1)][1]
            p1 = y0
            p2 = y1
            p3 = pts[min(len(pts) - 1, i + 2)][1]
            t2 = t * t
            t3 = t2 * t
            return 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
    return pts[-1][1]


# ── PBR Materials (Blender 4.0 Principled BSDF + glTF clean export) ─────────

def make_mat(name, hex_rgb, metallic=0.0, roughness=0.4, clearcoat=0.0,
             clearcoat_rough=0.1, emission_hex=None, emission_strength=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    rgb = [((int(hex_rgb[i:i + 2], 16) / 255.0 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)]
    m.diffuse_color = rgb + [alpha]
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgb + [1.0]
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
        bsdf.inputs["Coat Roughness"].default_value = clearcoat_rough
    if emission_hex and emission_strength > 0.0:
        ergb = [((int(emission_hex[i:i + 2], 16) / 255.0 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)]
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = ergb + [1.0]
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
        m.shadow_method = "NONE"
    return m


MATS = {
    # Signature satin-dark anthracite / graphite liquid paint from the Instagram refs.
    "BodyPaint": make_mat("BodyPaint", "1c232a", metallic=0.80, roughness=0.25, clearcoat=0.95, clearcoat_rough=0.09),
    "TrimDark": make_mat("TrimDark", "070a0d", metallic=0.14, roughness=0.62),
    "Carbon": make_mat("Carbon", "0e1318", metallic=0.24, roughness=0.40, clearcoat=0.25, clearcoat_rough=0.24),
    "LouverDark": make_mat("LouverDark", "0b0f14", metallic=0.32, roughness=0.34),
    "Titanium": make_mat("Titanium", "434e59", metallic=0.92, roughness=0.26),
    "AlloyBright": make_mat("AlloyBright", "9aa8b6", metallic=0.96, roughness=0.18),
    "Chrome": make_mat("Chrome", "dce4eb", metallic=1.0, roughness=0.12),
    "SkidRubber": make_mat("SkidRubber", "06080a", metallic=0.0, roughness=0.90),
    "SeatHide": make_mat("SeatHide", "151313", metallic=0.0, roughness=0.72),
    "Glass": make_mat("Glass", "121c26", metallic=0.22, roughness=0.07, clearcoat=1.0, clearcoat_rough=0.04, alpha=0.66),
    "GlassDark": make_mat("GlassDark", "0a1118", metallic=0.28, roughness=0.09, clearcoat=1.0, clearcoat_rough=0.04, alpha=1.0),
    "DRLWhite": make_mat("DRLWhite", "f7faff", metallic=0.0, roughness=0.1, emission_hex="eef5ff", emission_strength=6.5),
    "FogCyan": make_mat("FogCyan", "9be5ff", metallic=0.0, roughness=0.1, emission_hex="6dd6ff", emission_strength=6.0),
    "HoverCore": make_mat("HoverCore", "52e4ff", metallic=0.0, roughness=0.14, emission_hex="2ccfff", emission_strength=4.2),
    "HoverAccent": make_mat("HoverAccent", "48d8ff", metallic=0.0, roughness=0.16, emission_hex="20c2ff", emission_strength=3.0),
    "TailBlade": make_mat("TailBlade", "ffd0c4", metallic=0.0, roughness=0.12, emission_hex="ff5032", emission_strength=6.5),
    "BadgeGold": make_mat("BadgeGold", "cca446", metallic=0.92, roughness=0.22),
    "BadgeRed": make_mat("BadgeRed", "9e1f1c", metallic=0.45, roughness=0.32),
    "HeadlightBowl": make_mat("HeadlightBowl", "050709", metallic=0.45, roughness=0.35),
}


# ── Collection / Mesh Builders ───────────────────────────────────────────────

_cur_col = None


def new_collection(name):
    global _cur_col
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    _cur_col = c
    return c


def finish_object(bm, name, mat_name, smooth=True, sharp_deg=None, weld=0.0004):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if weld > 0.0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(MATS[mat_name])
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    _cur_col.objects.link(ob)
    if sharp_deg is not None:
        es = ob.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        es.use_edge_angle = True
        es.split_angle = math.radians(sharp_deg)
    return ob


def make_loft(rings, name, mat_name, cap_start=True, cap_end=True, smooth=True, sharp_deg=None, weld=0.0004):
    bm = bmesh.new()
    n = len(rings[0])
    vrings = [[bm.verts.new(xyz(p)) for p in r] for r in rings]
    for k in range(len(vrings) - 1):
        r0, r1 = vrings[k], vrings[k + 1]
        for i in range(n):
            j = (i + 1) % n
            try:
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            except ValueError:
                pass
    if cap_start:
        try:
            bm.faces.new(list(reversed(vrings[0])))
        except ValueError:
            pass
    if cap_end:
        try:
            bm.faces.new(vrings[-1])
        except ValueError:
            pass
    return finish_object(bm, name, mat_name, smooth=smooth, sharp_deg=sharp_deg, weld=weld)


def make_grid(rows, name, mat_name, smooth=True, sharp_deg=None, solidify=0.0):
    bm = bmesh.new()
    nr = len(rows)
    nc = len(rows[0])
    vgrid = [[bm.verts.new(xyz(p)) for p in r] for r in rows]
    for r in range(nr - 1):
        for c in range(nc - 1):
            try:
                bm.faces.new((vgrid[r][c], vgrid[r][c + 1], vgrid[r + 1][c + 1], vgrid[r + 1][c]))
            except ValueError:
                pass
    ob = finish_object(bm, name, mat_name, smooth=smooth, sharp_deg=sharp_deg, weld=0.0002)
    if solidify > 0.0:
        md = ob.modifiers.new("Solid", "SOLIDIFY")
        md.thickness = solidify
        md.offset = 0.0
    return ob


def make_box_at(center, size, name, mat_name, rot_euler=(0.0, 0.0, 0.0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    mat = (
        Matrix.Translation(xyz(center))
        @ Matrix.Rotation(rot_euler[1], 4, "Z")
        @ Matrix.Rotation(-rot_euler[0], 4, "X")
        @ Matrix.Rotation(rot_euler[2], 4, "Y")
        @ Matrix.Diagonal((sx, sz, sy, 1.0))
    )
    bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    return finish_object(bm, name, mat_name, smooth=(bevel > 0.0), sharp_deg=40 if bevel > 0 else None, weld=0.0)


def make_tube(path, r, name, mat_name, segs=12, closed=False, cap_ends=True):
    bm = bmesh.new()
    pts = [xyz(p) for p in path]
    n_pts = len(pts)
    rings = []
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % n_pts] - pts[(i - 1) % n_pts]).normalized()
        else:
            t = (pts[min(i + 1, n_pts - 1)] - pts[max(0, i - 1)]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.85 else Vector((1, 0, 0))
        a = t.cross(ref).normalized()
        b = t.cross(a).normalized()
        rv = r[i] if isinstance(r, (list, tuple)) else r
        rings.append([bm.verts.new(p + rv * (a * math.cos(j * math.tau / segs) + b * math.sin(j * math.tau / segs)))
                      for j in range(segs)])
    end = n_pts if closed else n_pts - 1
    for i in range(end):
        r0 = rings[i]
        r1 = rings[(i + 1) % n_pts]
        for j in range(segs):
            k = (j + 1) % segs
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
    if not closed and cap_ends:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    return finish_object(bm, name, mat_name, smooth=True, weld=0.0001)


def make_revolve_local(profile_rz, center, axis_godot, name, mat_name, segs=32, smooth=True, sharp_deg=42):
    bm = bmesh.new()
    c = xyz(center)
    ax = Vector((axis_godot[0], -axis_godot[2], axis_godot[1])).normalized()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.85 else Vector((1, 0, 0))
    u = ax.cross(ref).normalized()
    v = ax.cross(u).normalized()
    rings = []
    for r, d in profile_rz:
        rr = max(0.0001, r)
        rings.append([bm.verts.new(c + ax * d + rr * (u * math.cos(j * math.tau / segs) + v * math.sin(j * math.tau / segs)))
                      for j in range(segs)])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(segs):
            k = (j + 1) % segs
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
    return finish_object(bm, name, mat_name, smooth=smooth, sharp_deg=sharp_deg, weld=0.0003)


# ── Exact Porsche 356 Revival Surface Curves (Refs 1–4, sleek low GT stance!) ─

WIDTH_CURVE = [
    (-2.22, 0.42),
    (-2.14, 0.72),
    (-1.98, 0.86),
    (-1.74, 0.935),
    (-1.42, 0.985),  # muscular front fender crest
    (-1.08, 0.960),
    (-0.70, 0.900),
    (-0.22, 0.870),  # deep coke-bottle waist
    (0.28, 0.905),
    (0.78, 0.980),
    (1.22, 1.035),   # wide iconic rear hip
    (1.52, 1.022),
    (1.80, 0.945),
    (2.02, 0.790),
    (2.16, 0.545),
    (2.24, 0.24),
]

CENTER_TOP_CURVE = [
    (-2.22, 0.28),
    (-2.12, 0.35),
    (-1.96, 0.425),  # crest badge sits cleanly here
    (-1.72, 0.50),
    (-1.42, 0.585),
    (-1.12, 0.655),  # low cowl / base of windscreen
    (-0.80, 0.700),
    (0.60, 0.835),   # inside cabin
    (1.12, 0.820),   # bottom of rear oval glass
    (1.48, 0.748),   # sloping louver deck
    (1.78, 0.665),
    (1.98, 0.585),   # above razor-thin tail blade
    (2.14, 0.485),
    (2.24, 0.385),
]

SHOULDER_TOP_CURVE = [
    (-2.22, 0.28),
    (-2.10, 0.42),
    (-1.94, 0.575),  # upright round headlight sits seamlessly INSIDE this crest
    (-1.76, 0.695),
    (-1.50, 0.738),  # front fender peak
    (-1.20, 0.732),
    (-0.86, 0.692),  # sleek low door beltline
    (-0.35, 0.682),
    (0.22, 0.718),
    (0.76, 0.795),   # rising powerfully into rear hip
    (1.22, 0.818),
    (1.56, 0.770),
    (1.84, 0.668),
    (2.04, 0.572),
    (2.16, 0.460),
    (2.24, 0.375),
]

BOTTOM_CURVE = [
    (-2.22, 0.145),
    (-2.04, 0.135),
    (-1.60, 0.142),
    (-0.95, 0.146),
    (0.95, 0.148),
    (1.56, 0.172),
    (1.88, 0.245),   # crisp rising rear diffuser
    (2.08, 0.320),
    (2.24, 0.355),
]

# Lower, sleeker, longer fastback teardrop roof matching Ref 1 / 3 / 4!
CANOPY_H_CURVE = [
    (-1.14, 0.650),
    (-0.90, 0.845),
    (-0.58, 1.032),
    (-0.22, 1.135),
    (0.14, 1.158),   # sleek low GT peak (was 1.215)
    (0.48, 1.120),
    (0.82, 1.005),
    (1.10, 0.865),
    (1.24, 0.785),
]

CANOPY_W_CURVE = [
    (-1.14, 0.755),
    (-0.84, 0.725),
    (-0.42, 0.665),
    (0.05, 0.625),
    (0.48, 0.580),
    (0.84, 0.505),
    (1.10, 0.405),
    (1.24, 0.295),
]

FRONT_BAY_Z, FRONT_BAY_X, FRONT_BAY_Y, FRONT_BAY_R = -1.30, 0.805, 0.34, 0.325
REAR_BAY_Z, REAR_BAY_X, REAR_BAY_Y, REAR_BAY_R = 1.30, 0.845, 0.35, 0.345


def body_surface_y(x_abs, z):
    w = max(0.05, interp_curve(WIDTH_CURVE, z))
    u = clamp(x_abs / w)
    yc = interp_curve(CENTER_TOP_CURVE, z)
    ys = interp_curve(SHOULDER_TOP_CURVE, z)

    front_wt = smoothstep(-0.35, -1.15, z) * smoothstep(-2.22, -1.85, z)
    rear_wt = smoothstep(-0.15, 0.85, z) * smoothstep(2.24, 1.75, z)
    door_wt = 1.0 - max(front_wt, rear_wt)

    fender_hump = math.exp(-((u - 0.72) / 0.22) ** 2) * (ys - yc) * 1.10
    front_y = yc + fender_hump - max(0.0, (u - 0.84) / 0.16) ** 2 * 0.095

    rear_arch = math.sin(u * math.pi * 0.52) ** 1.35 * (ys - yc) * 1.06
    rear_y = yc + rear_arch - max(0.0, (u - 0.86) / 0.14) ** 2 * 0.082

    door_y = lerp(yc, ys, smoothstep(0.35, 0.82, u)) - max(0.0, (u - 0.86) / 0.14) ** 2 * 0.058

    return front_y * front_wt + rear_y * rear_wt + door_y * door_wt


def canopy_surface_point(u, z):
    """Unified exact canopy dome formula shared by CanopyGlass, RoofCap & C-pillars (zero gaps!)."""
    ch = interp_curve(CANOPY_H_CURVE, z)
    cw = interp_curve(CANOPY_W_CURVE, z)
    au = abs(u)
    base_x = cw * 1.16
    x = u * base_x * (0.86 + 0.14 * (1.0 - au * au))
    base_y = body_surface_y(abs(x), z) - 0.014
    dome = math.cos(clamp(au, 0.0, 1.0) * math.pi * 0.5) ** 0.74
    y = lerp(base_y, ch, dome)
    z_off = 0.0
    if z < -0.25:
        bow = (1.0 - u * u) * smoothstep(-0.25, -0.98, z)
        z_off = -bow * 0.105
    elif z > 0.55:
        bow = (1.0 - u * u) * smoothstep(0.55, 1.18, z)
        z_off = bow * 0.072
    return (x, y, z + z_off)


# Sampled outer rear profile helper so TailLightBlade ALWAYS hugs cleanly outside the body skin!
_REAR_SAMPLES = {}


def _rear_vent_dip(x_abs, z):
    """Smooth oval recess under the 31 rear cooling louvers so BodyPaint never Z-fights."""
    rz = (z - 1.485) / 0.315
    rx = x_abs / 0.54
    d2 = rx * rx + rz * rz
    if d2 >= 1.0:
        return 0.0
    return (1.0 - smoothstep(0.62, 1.0, math.sqrt(d2))) * 0.032


def build_body_shell(detail=1.0):
    nz = int(96 if detail > 0.5 else 40)
    na = int(48 if detail > 0.5 else 24)

    rings = []
    for iz in range(nz + 1):
        t = iz / nz
        u_z = 0.5 - 0.5 * math.cos(t * math.pi)
        z = lerp(-2.22, 2.24, u_z)

        w = interp_curve(WIDTH_CURVE, z)
        yc = interp_curve(CENTER_TOP_CURVE, z)
        yb = interp_curve(BOTTOM_CURVE, z)

        pts_r = []
        n_top = int(na * 0.44)
        n_side = int(na * 0.36)
        n_bot = na - n_top - n_side

        for i in range(n_top + 1):
            uu = (i / n_top) * 0.90
            x = uu * w
            y = body_surface_y(x, z) - _rear_vent_dip(x, z)
            tip_tuck = smoothstep(-2.06, -2.22, z) + smoothstep(2.06, 2.24, z)
            y = lerp(y, (yc + yb) * 0.54 + (y - yc) * 0.28, tip_tuck * 0.45)
            pts_r.append((x, y, z))

        top_edge_x, top_edge_y, _ = pts_r[-1]

        for i in range(1, n_side + 1):
            s = i / n_side
            bulge = math.sin(s * math.pi)
            x = lerp(top_edge_x, w * 0.92, s) + bulge * (w * 0.10)
            y = lerp(top_edge_y, yb + 0.032, s ** 0.92)
            zz = z

            # Deep sculpted side intake waist scoop behind front thruster bay!
            door_scoop = gauss(z, -0.22, 0.52) * gauss(s, 0.66, 0.22)
            x -= door_scoop * 0.068
            intake_lip = gauss(z, 0.58, 0.14) * gauss(s, 0.64, 0.18)
            x -= intake_lip * 0.042

            # Smooth C1 Gaussian thruster-bay tuck (ZERO jagged sawtooth triangles!).
            for bz, by, br in [
                (FRONT_BAY_Z, FRONT_BAY_Y, FRONT_BAY_R),
                (REAR_BAY_Z, REAR_BAY_Y, REAR_BAY_R),
            ]:
                dz = z - bz
                dy = y - by
                dist = math.sqrt(dz * dz + (dy * 0.96) ** 2)
                tuck = 1.0 - smoothstep(br * 0.66, br * 1.18, dist)
                x -= tuck * 0.175

            # Cleanly recess lower front cheek corners backward so dark intakes, slats & blue fog lenses sit 100% proud!
            jaw_w = smoothstep(-1.78, -2.02, z) * smoothstep(0.32, 0.78, s) * (1.0 - smoothstep(0.86, 0.98, s))
            jaw_x = gauss(abs(x) / max(0.05, w), 0.72, 0.24)
            zz += jaw_w * jaw_x * 0.14
            x -= jaw_w * jaw_x * 0.055

            pts_r.append((max(0.02, x), y, zz))

        bx, by, _ = pts_r[-1]
        for i in range(1, n_bot + 1):
            s = i / n_bot
            x = lerp(bx, 0.0, s)
            y = lerp(by, yb, smoothstep(0.0, 0.45, s))
            pts_r.append((x, y, z))

        full_ring = pts_r + [(-p[0], p[1], p[2]) for p in pts_r[-2:0:-1]]
        rings.append(full_ring)

    return make_loft(rings, "BodyShell", "BodyPaint", cap_start=True, cap_end=True, smooth=True, weld=0.0005)


def sample_hull_outer(body_ob, origin_godot, dir_godot, offset=0.02):
    """Raycast onto actual BodyShell mesh and pull strictly back toward the ray origin (-d)
    so lamps/trim stay cleanly proud of steeply sloped nose/tail overhangs!
    """
    deps = bpy.context.evaluated_depsgraph_get()
    o = xyz(origin_godot)
    d = Vector((dir_godot[0], -dir_godot[2], dir_godot[1])).normalized()
    ok, loc, _norm, _ = body_ob.ray_cast(o, d, distance=3.0, depsgraph=deps)
    if ok:
        p_bl = loc - d * offset
        return (p_bl.x, p_bl.z, -p_bl.y)
    return origin_godot


def build_front_face(body_ob, detail=1.0):
    for s in [-1, 1]:
        # Sleek upright round recessed headlight eye nestled closer to the nose tip!
        cx = s * 0.655
        cy = 0.542
        cz = -1.985
        axis = (s * 0.14, 0.14, -0.980)

        make_revolve_local(
            [(0.120, -0.055), (0.136, 0.020), (0.156, 0.032), (0.172, -0.008), (0.178, -0.072)],
            (cx, cy, cz), axis, f"HeadlightCollar_{'R' if s > 0 else 'L'}", "BodyPaint",
            segs=32 if detail > 0.5 else 16, sharp_deg=50
        )
        make_revolve_local(
            [(0.114, -0.068), (0.128, 0.020), (0.140, 0.028), (0.144, -0.044)],
            (cx, cy, cz), axis, f"HeadlightRing_{'R' if s > 0 else 'L'}", "Carbon",
            segs=30 if detail > 0.5 else 16, sharp_deg=48
        )
        make_revolve_local(
            [(0.004, -0.026), (0.092, -0.022), (0.128, 0.002), (0.128, -0.040)],
            (cx, cy, cz), axis, f"HeadlightBowl_{'R' if s > 0 else 'L'}", "HeadlightBowl",
            segs=28 if detail > 0.5 else 14
        )
        bar_pts = [
            (cx - s * 0.096, cy - 0.002, cz - 0.036 + s * 0.014),
            (cx, cy + 0.004, cz - 0.046),
            (cx + s * 0.096, cy + 0.006, cz - 0.030 - s * 0.014),
        ]
        make_tube(bar_pts, 0.0105, f"DRL_{'R' if s > 0 else 'L'}", "DRLWhite", segs=10)

        # Flush sculpted lower cheek intake, 7 vertical slats & round ice-blue fog eye snapped to BodyShell!
        hit_c = sample_hull_outer(body_ob, (s * 0.615, 0.305, -2.65), (0.0, 0.0, 1.0), offset=0.004)
        make_box_at((hit_c[0], 0.312, hit_c[2] + 0.012), (0.24, 0.145, 0.024),
                    f"CheekIntake_{'R' if s > 0 else 'L'}", "TrimDark",
                    rot_euler=(0.24, s * 0.30, 0.0), bevel=0.008)
        if detail > 0.5:
            for k in range(7):
                fx = s * 0.615 + (k - 3.0) * 0.030
                hit_s = sample_hull_outer(body_ob, (fx, 0.355, -2.65), (0.0, 0.0, 1.0), offset=0.012)
                make_box_at((hit_s[0], 0.352, hit_s[2] + 0.008), (0.006, 0.072, 0.014),
                            f"FrontSlat_{'R' if s > 0 else 'L'}_{k}", "Carbon",
                            rot_euler=(0.20, s * 0.26, 0.0))

        # Round glowing ice-blue fog/lidar projector nestled cleanly flush on lower outer cheek!
        hit_f = sample_hull_outer(body_ob, (s * 0.640, 0.270, -2.65), (0.0, 0.0, 1.0), offset=0.010)
        lx, ly, lz = hit_f[0], 0.270, hit_f[2] + 0.008
        l_axis = (s * 0.26, 0.06, -0.964)
        make_revolve_local(
            [(0.038, -0.022), (0.046, 0.010), (0.055, 0.014), (0.059, -0.022)],
            (lx, ly, lz), l_axis, f"FogBezel_{'R' if s > 0 else 'L'}", "Titanium",
            segs=24 if detail > 0.5 else 12
        )
        make_revolve_local(
            [(0.004, 0.014), (0.032, 0.010), (0.040, -0.004), (0.040, -0.020)],
            (lx, ly, lz), l_axis, f"FogLens_{'R' if s > 0 else 'L'}", "FogCyan",
            segs=22 if detail > 0.5 else 12
        )

    # Wide dark recessed central chin intake mouth
    mouth_rows = []
    for dy, dz in [(0.0, 0.0), (0.140, 0.025)]:
        row = []
        for i in range(17):
            u = (i / 16.0) * 2.0 - 1.0
            x = u * 0.54
            z = -2.185 + (u * u) * 0.19 + dz
            y = 0.150 + dy + (u * u) * 0.010
            row.append((x, y, z))
        mouth_rows.append(row)
    make_grid(mouth_rows, "FrontMouthBack", "TrimDark", smooth=True, solidify=0.045)

    lip_pts = []
    for i in range(25):
        u = (i / 24.0) * 2.0 - 1.0
        x = u * 0.775
        z = -2.238 + (u * u) * 0.30
        y = 0.148 + (u * u) * 0.014
        lip_pts.append((x, y, z))
    make_tube(lip_pts, 0.016, "FrontSplitterLip", "Carbon", segs=10)

    for s in [-1, 1]:
        make_box_at((s * 0.235, 0.205, -2.165), (0.020, 0.11, 0.11),
                    f"MouthStrake_{'R' if s > 0 else 'L'}", "Carbon", bevel=0.005)

    if detail > 0.5:
        for s in [-1, 1]:
            hood_path = []
            for i in range(15):
                t = i / 14.0
                z = lerp(-1.82, -1.11, t)
                x = s * lerp(0.39, 0.52, t ** 0.7)
                y = body_surface_y(abs(x), z) + 0.003
                hood_path.append((x, y, z))
            make_tube(hood_path, 0.0038, f"HoodSeam_{'R' if s > 0 else 'L'}", "TrimDark", segs=6)
        front_arc = []
        for i in range(19):
            u = (i / 18.0) * 2.0 - 1.0
            x = u * 0.39
            z = -1.82 - (1.0 - u * u) * 0.015
            y = body_surface_y(abs(x), z) + 0.003
            front_arc.append((x, y, z))
        make_tube(front_arc, 0.0038, "HoodSeamFront", "TrimDark", segs=6)

    ez = -1.94
    ey = body_surface_y(0.0, ez) + 0.008
    make_box_at((0.0, ey, ez), (0.056, 0.006, 0.072), "NoseCrestGold", "BadgeGold",
                rot_euler=(0.24, 0.0, 0.0), bevel=0.005)
    if detail > 0.5:
        make_box_at((0.0, ey + 0.002, ez - 0.004), (0.036, 0.005, 0.046), "NoseCrestRed", "BadgeRed",
                    rot_euler=(0.24, 0.0, 0.0))


def build_greenhouse(detail=1.0):
    nz = int(42 if detail > 0.5 else 22)
    nu = int(24 if detail > 0.5 else 12)

    glass_rows = [[canopy_surface_point((iu / nu) * 2.0 - 1.0, lerp(-1.14, 1.24, iz / nz))
                   for iu in range(nu + 1)] for iz in range(nz + 1)]
    make_grid(glass_rows, "CanopyGlass", "Glass" if detail > 0.5 else "GlassDark", smooth=True, solidify=0.010)

    # Flush satin-graphite roof cap strictly above CanopyGlass (+0.005 outer face -> ZERO Z-fighting!).
    r_nz = int(22 if detail > 0.5 else 10)
    r_nu = int(16 if detail > 0.5 else 8)
    roof_rows = []
    for iz in range(r_nz + 1):
        t = iz / r_nz
        z = lerp(-0.34, 0.66, t)
        u_lim = lerp(0.76, 0.62, t)
        row = []
        for iu in range(r_nu + 1):
            u = ((iu / r_nu) * 2.0 - 1.0) * u_lim
            x, y, zp = canopy_surface_point(u, z)
            row.append((x, y + 0.0095, zp))
        roof_rows.append(row)
    make_grid(roof_rows, "RoofCap", "BodyPaint", smooth=True, solidify=0.005)

    # Smooth flush C-pillar fastback flanks strictly above CanopyGlass!
    for s in [-1, 1]:
        c_rows = []
        p_nz = 20 if detail > 0.5 else 10
        for iz in range(p_nz + 1):
            t = iz / p_nz
            z = lerp(0.24, 1.24, t)
            u_in = s * lerp(0.92, 0.58, smoothstep(0.0, 0.80, t))
            u_out = s * 1.00
            row = []
            for k in range(5):
                u = lerp(u_in, u_out, k / 4.0)
                x, y, zp = canopy_surface_point(u, z)
                row.append((x, y + 0.0090, zp))
            c_rows.append(row)
        make_grid(c_rows, f"CPillar_{'R' if s > 0 else 'L'}", "BodyPaint", smooth=True, solidify=0.006)

    for s in [-1, 1]:
        make_box_at((s * 1.00, 0.755, -0.78), (0.30, 0.015, 0.052),
                    f"MirrorBlade_{'R' if s > 0 else 'L'}", "BodyPaint",
                    rot_euler=(0.0, s * -0.10, s * 0.04), bevel=0.004)
        make_box_at((s * 1.135, 0.755, -0.768), (0.040, 0.012, 0.032),
                    f"MirrorCam_{'R' if s > 0 else 'L'}", "TrimDark", bevel=0.003)
        if detail > 0.5:
            make_box_at((s * 0.875, 0.718, -0.79), (0.050, 0.068, 0.058),
                        f"MirrorBase_{'R' if s > 0 else 'L'}", "Carbon",
                        rot_euler=(0.0, s * 0.15, s * 0.25), bevel=0.006)

    if detail > 0.5:
        make_box_at((0.0, 0.34, 0.08), (1.14, 0.14, 1.40), "CabinFloor", "TrimDark")
        make_box_at((0.0, 0.59, -0.64), (1.10, 0.22, 0.30), "CabinDash", "TrimDark", bevel=0.04)
        for s in [-1, 1]:
            make_box_at((s * 0.34, 0.53, 0.20), (0.40, 0.42, 0.15),
                        f"SeatBack_{'R' if s > 0 else 'L'}", "SeatHide",
                        rot_euler=(-0.34, 0.0, 0.0), bevel=0.04)
            make_box_at((s * 0.34, 0.75, 0.29), (0.18, 0.18, 0.11),
                        f"Headrest_{'R' if s > 0 else 'L'}", "SeatHide",
                        rot_euler=(-0.22, 0.0, 0.0), bevel=0.03)
        make_box_at((-0.34, 0.64, -0.46), (0.24, 0.10, 0.030), "DriverYoke", "Carbon",
                    rot_euler=(-0.35, 0.0, 0.0), bevel=0.008)


def build_rear_signature(body_ob, detail=1.0):
    # 1. Clean recessed fan-shaped engine vent well (BodyShell dips beneath it — ZERO Z-fighting!)
    well_rows = []
    n_wr, n_wc = (10, 20) if detail > 0.5 else (6, 10)
    for ir in range(n_wr + 1):
        tr = ir / n_wr
        z = lerp(1.18, 1.79, tr)
        half_w = 0.54 * math.sin(lerp(0.18, 0.90, tr) * math.pi)
        row = []
        for ic in range(n_wc + 1):
            u = (ic / n_wc) * 2.0 - 1.0
            x = u * half_w
            y = body_surface_y(abs(x), z) - 0.012
            row.append((x, y, z))
        well_rows.append(row)
    make_grid(well_rows, "RearVentRecess", "TrimDark", smooth=True, solidify=0.014)

    n_slats = 31 if detail > 0.5 else 15
    for i in range(n_slats):
        u = (i / (n_slats - 1)) * 2.0 - 1.0
        x = u * 0.50
        span = math.sqrt(max(0.0, 1.0 - (u * 0.96) ** 2))
        if span < 0.14:
            continue
        z0 = 1.485 - 0.295 * span
        z1 = 1.485 + 0.305 * span
        steps = 6 if detail > 0.5 else 3
        slat_rows = []
        for k in range(steps + 1):
            z = lerp(z0, z1, k / steps)
            y_surf = body_surface_y(abs(x), z)
            slat_rows.append([(x - 0.006, y_surf + 0.005, z), (x + 0.006, y_surf + 0.005, z)])
        make_grid(slat_rows, f"RearSlat_{i}", "LouverDark", smooth=False, solidify=0.015)

    # 2. UNBROKEN full-width razor-thin glowing tail light blade raycast directly onto BodyShell!
    blade_pts = []
    chan_pts = []
    pivot = Vector((0.0, 0.565, 1.38))
    n_b = 52 if detail > 0.5 else 24
    for i in range(n_b + 1):
        u = (i / n_b) * 2.0 - 1.0
        ang = u * math.radians(74.0)  # wraps cleanly around entire rounded bathtub rear!
        y_line = 0.562 - (u * u) * 0.016
        orig = (pivot.x + math.sin(ang) * 1.9, y_line, pivot.z + math.cos(ang) * 1.9)
        ray_dir = (-math.sin(ang), 0.0, -math.cos(ang))
        p_ch = sample_hull_outer(body_ob, orig, ray_dir, offset=0.005)
        p_bl = sample_hull_outer(body_ob, orig, ray_dir, offset=0.020)
        chan_pts.append(p_ch)
        blade_pts.append(p_bl)
    make_tube(chan_pts, 0.012, "TailLightChannel", "TrimDark", segs=8)
    make_tube(blade_pts, 0.0085, "TailLightBlade", "TailBlade", segs=10)

    if detail > 0.5:
        _build_word_porsche((0.0, 0.618, 1.915), height=0.022, spacing=0.038)

    diff_rows = []
    for dy, dz in [(0.0, 0.0), (0.11, 0.05)]:
        row = []
        for i in range(19):
            u = (i / 18.0) * 2.0 - 1.0
            x = u * 0.66
            z = 2.06 - (u * u) * 0.22 - dz
            y = 0.265 + dy + (u * u) * 0.035
            row.append((x, y, z))
        diff_rows.append(row)
    make_grid(diff_rows, "RearDiffuser", "Carbon", smooth=True, solidify=0.035)

    for s in [-1, 1]:
        ex, ey, ez = s * 0.34, 0.295, 1.975
        make_box_at((ex, ey, ez), (0.26, 0.068, 0.14),
                    f"BoostNozzle_{'R' if s > 0 else 'L'}", "Titanium",
                    rot_euler=(-0.18, s * 0.12, 0.0), bevel=0.012)
        make_box_at((ex, ey, ez + 0.056), (0.20, 0.034, 0.026),
                    f"BoostGlow_{'R' if s > 0 else 'L'}", "HoverCore",
                    rot_euler=(-0.18, s * 0.12, 0.0), bevel=0.004)
        for k in [-1, 0, 1]:
            make_box_at((s * 0.34 + k * 0.085, 0.242, 1.935),
                        (0.012, 0.048, 0.16), f"DiffFin_{'R' if s > 0 else 'L'}_{k + 1}", "TrimDark")


def _build_word_porsche(center, height=0.022, spacing=0.038):
    word = "PORSCHE"
    glyphs = {
        "P": [((0, 0), (0, 1)), ((0, 1), (0.75, 1)), ((0.75, 1), (0.75, 0.52)), ((0.75, 0.52), (0, 0.52))],
        "O": [((0, 0), (0, 1)), ((0, 1), (0.78, 1)), ((0.78, 1), (0.78, 0)), ((0.78, 0), (0, 0))],
        "R": [((0, 0), (0, 1)), ((0, 1), (0.75, 1)), ((0.75, 1), (0.75, 0.52)), ((0.75, 0.52), (0, 0.52)), ((0.35, 0.52), (0.78, 0))],
        "S": [((0.78, 1), (0, 1)), ((0, 1), (0, 0.52)), ((0, 0.52), (0.78, 0.52)), ((0.78, 0.52), (0.78, 0)), ((0.78, 0), (0, 0))],
        "C": [((0.78, 1), (0, 1)), ((0, 1), (0, 0)), ((0, 0), (0.78, 0))],
        "H": [((0, 0), (0, 1)), ((0.78, 0), (0.78, 1)), ((0, 0.52), (0.78, 0.52))],
        "E": [((0.78, 1), (0, 1)), ((0, 1), (0, 0)), ((0, 0), (0.78, 0)), ((0, 0.52), (0.62, 0.52))],
    }
    bm = bmesh.new()
    cx, cy, cz = center
    total_w = (len(word) - 1) * spacing
    thickness = height * 0.16
    for idx, ch in enumerate(word):
        lx = cx - total_w * 0.5 + idx * spacing - height * 0.39
        for (x0, y0), (x1, y1) in glyphs[ch]:
            p0 = Vector((lx + x0 * height, cy + 0.009 - (y0 - 0.5) * height * 0.38, cz - (y0 - 0.5) * height))
            p1 = Vector((lx + x1 * height, cy + 0.009 - (y1 - 0.5) * height * 0.38, cz - (y1 - 0.5) * height))
            d = (p1 - p0)
            if d.length < 1e-6:
                continue
            perp = d.cross(Vector((0, 1, 0))).normalized() * (thickness * 0.5)
            up = Vector((0, 0.006, 0))
            pts = [p0 - perp, p1 - perp, p1 + perp, p0 + perp]
            vb = [bm.verts.new(xyz(p)) for p in pts]
            vt = [bm.verts.new(xyz(p + up)) for p in pts]
            bm.faces.new(vt)
            bm.faces.new(list(reversed(vb)))
            for j in range(4):
                k = (j + 1) % 4
                bm.faces.new((vb[j], vb[k], vt[k], vt[j]))
    finish_object(bm, "RearBadgePORSCHE", "Chrome", smooth=False, weld=0.0001)


def build_hover_thrusters_and_underbody(detail=1.0):
    """Tucked downward vectored ring-nacelle hover turbines (100% INSIDE the under-arch —
    NEVER protruding through the outer turbine side disc!) + crisp machined carbon arch rims,
    alloy bezels, subtle cyan stator halo rings, and 6 angled turbine spokes.
    """
    corners = [
        ("FL", -1, FRONT_BAY_X, FRONT_BAY_Z, 0.315, 0.285),
        ("FR", +1, FRONT_BAY_X, FRONT_BAY_Z, 0.315, 0.285),
        ("RL", -1, REAR_BAY_X, REAR_BAY_Z, 0.325, 0.305),
        ("RR", +1, REAR_BAY_X, REAR_BAY_Z, 0.325, 0.305),
    ]
    segs = 36 if detail > 0.5 else 18

    for tag, s, bx, bz, cy, rad in corners:
        # Downward-facing thruster tucked cleanly inside underbody (never pokes through side disc!).
        tx = s * (bx - 0.24)
        tr = rad * 0.84
        axis_dn = (s * 0.08, -0.996, 0.0)
        axis_out = (s * 1.0, -0.05, 0.0)

        # 1. Clean circular machined dark-carbon arch surround rim
        make_revolve_local(
            [(rad * 0.96, -0.03), (rad * 1.12, -0.03), (rad * 1.15, 0.06), (rad * 1.03, 0.10), (rad * 0.96, 0.05)],
            (s * (bx + 0.045), cy + 0.025, bz), axis_out,
            f"ArchTrim_{tag}", "Carbon", segs=segs, sharp_deg=44
        )
        make_revolve_local(
            [(0.005, -0.08), (rad * 1.04, -0.06), (rad * 1.06, 0.06)],
            (s * (bx - 0.10), cy + 0.025, bz), axis_out,
            f"ThrusterWell_{tag}", "TrimDark", segs=24 if detail > 0.5 else 12
        )

        # 2. Tucked downward machined titanium repulsor nacelle (only cleanly visible below belly!)
        make_revolve_local(
            [
                (tr * 0.68, 0.02),
                (tr * 0.94, 0.02),
                (tr * 1.00, 0.10),
                (tr * 1.00, 0.205),
                (tr * 0.88, 0.235),
                (tr * 0.74, 0.215),
                (tr * 0.68, 0.10),
                (tr * 0.68, 0.02),
            ],
            (tx, cy - 0.005, bz), axis_dn, f"HoverNacelle_{tag}", "Titanium",
            segs=segs, sharp_deg=38
        )
        make_revolve_local(
            [(tr * 0.75, 0.195), (tr * 0.90, 0.195), (tr * 0.92, 0.228), (tr * 0.77, 0.228)],
            (tx, cy - 0.005, bz), axis_dn, f"HoverLip_{tag}", "AlloyBright",
            segs=segs, sharp_deg=32
        )
        make_revolve_local(
            [(tr * 0.36, 0.205), (tr * 0.68, 0.205), (tr * 0.68, 0.220), (tr * 0.36, 0.220)],
            (tx, cy - 0.005, bz), axis_dn, f"HoverGlowRing_{tag}", "HoverCore", segs=segs
        )
        make_revolve_local(
            [(0.005, 0.232), (tr * 0.18, 0.205), (tr * 0.32, 0.145), (tr * 0.30, 0.06)],
            (tx, cy - 0.005, bz), axis_dn, f"HoverHub_{tag}", "Carbon",
            segs=24 if detail > 0.5 else 12
        )

        # 3. Clean unobstructed outer aerodynamic turbine wheel-disc + alloy bezel + thin cyan stator halo!
        make_revolve_local(
            [(rad * 0.20, -0.02), (rad * 0.84, -0.02), (rad * 0.94, 0.045), (rad * 0.84, 0.095), (rad * 0.20, 0.095)],
            (s * (bx + 0.022), cy + 0.025, bz), axis_out,
            f"HoverSideCowl_{tag}", "Carbon", segs=segs, sharp_deg=38
        )
        make_revolve_local(
            [(rad * 0.72, 0.088), (rad * 0.88, 0.088), (rad * 0.90, 0.106), (rad * 0.74, 0.106)],
            (s * (bx + 0.024), cy + 0.025, bz), axis_out,
            f"HoverSideRing_{tag}", "AlloyBright", segs=segs, sharp_deg=30
        )
        make_revolve_local(
            [(rad * 0.58, 0.094), (rad * 0.625, 0.094), (rad * 0.625, 0.103), (rad * 0.58, 0.103)],
            (s * (bx + 0.026), cy + 0.025, bz), axis_out,
            f"HoverSideGlow_{tag}", "HoverAccent", segs=segs
        )
        if detail > 0.5:
            for k in range(6):
                ang = k * (math.tau / 6.0) + 0.25
                dy = math.sin(ang) * rad * 0.39
                dz = math.cos(ang) * rad * 0.39
                make_box_at((s * (bx + 0.118), cy + 0.025 + dy, bz + dz),
                            (0.018, 0.044, rad * 0.44),
                            f"SideBlade_{tag}_{k}", "Titanium",
                            rot_euler=(ang, 0.0, s * 0.06), bevel=0.004)
            make_revolve_local(
                [(0.005, 0.115), (rad * 0.16, 0.106), (rad * 0.24, 0.075)],
                (s * (bx + 0.026), cy + 0.025, bz), axis_out,
                f"SideCap_{tag}", "AlloyBright", segs=20
            )
            for k in range(8):
                ang = k * (math.tau / 8.0)
                vx = tx + math.cos(ang) * tr * 0.52
                vz = bz + math.sin(ang) * tr * 0.52
                make_box_at((vx, cy - 0.195, vz), (tr * 0.36, 0.014, 0.022),
                            f"StatorVane_{tag}_{k}", "Titanium",
                            rot_euler=(0.0, ang, 0.25))
            for k_z in [-0.11, 0.11]:
                make_box_at((s * (bx - 0.30), cy + 0.03, bz + k_z), (0.30, 0.038, 0.048),
                            f"HoverStrut_{tag}_{'F' if k_z < 0 else 'R'}", "Titanium",
                            rot_euler=(0.0, 0.0, s * -0.15), bevel=0.005)

    make_box_at((0.0, 0.140, 0.0), (1.26, 0.036, 3.16), "BellyPan", "Carbon", bevel=0.014)
    make_box_at((0.0, 0.126, 0.0), (0.34, 0.030, 2.86), "BellyKeel", "TrimDark", bevel=0.009)
    for s in [-1, 1]:
        make_box_at((s * 0.40, 0.126, 0.0), (0.12, 0.022, 2.04),
                    f"VenturiRail_{'R' if s > 0 else 'L'}", "Titanium", bevel=0.005)
        for z_skid in [-0.88, 0.88]:
            make_box_at((s * 0.56, 0.112, z_skid), (0.13, 0.024, 0.38),
                        f"LandingSkid_{'R' if s > 0 else 'L'}_{'F' if z_skid < 0 else 'R'}", "SkidRubber", bevel=0.007)


def build_variant(col_name, detail):
    col = new_collection(col_name)
    body_ob = build_body_shell(detail=detail)
    bpy.context.view_layer.update()
    build_front_face(body_ob, detail=detail)
    build_greenhouse(detail=detail)
    build_rear_signature(body_ob, detail=detail)
    build_hover_thrusters_and_underbody(detail=detail)
    return col


def count_tris(col):
    total = 0
    for ob in col.objects:
        if ob.type == "MESH":
            me = ob.data
            me.calc_loop_triangles()
            total += len(me.loop_triangles)
    return total


def export_collection_glb(col, out_path):
    was_hidden_vp = col.hide_viewport
    was_hidden_rn = col.hide_render
    col.hide_viewport = False
    col.hide_render = False
    bpy.context.view_layer.update()

    dups = []
    for ob in list(col.objects):
        if ob.type != "MESH":
            continue
        cp = ob.copy()
        cp.data = ob.data.copy()
        col.objects.link(cp)
        dups.append(cp)

    bpy.ops.object.select_all(action="DESELECT")
    for cp in dups:
        cp.hide_viewport = False
        cp.hide_render = False
        cp.select_set(True)
    bpy.context.view_layer.objects.active = dups[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = col.name
    merged.data.name = col.name

    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=False,
        export_cameras=False,
        export_lights=False,
    )

    tmp_mesh = merged.data
    bpy.data.objects.remove(merged, do_unlink=True)
    if tmp_mesh.users == 0:
        bpy.data.meshes.remove(tmp_mesh)

    col.hide_viewport = was_hidden_vp
    col.hide_render = was_hidden_rn


def main():
    lod0 = build_variant("LOD0", detail=1.0)
    lod1 = build_variant("LOD1", detail=0.35)

    t0 = count_tris(lod0)
    t1 = count_tris(lod1)

    lod1.hide_viewport = True
    lod1.hide_render = True

    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))

    export_collection_glb(lod0, GLB_OUT)
    export_collection_glb(lod1, GLB_LOD1_OUT)

    print(f"[Porsche356Hover] SAVED {BLEND_OUT}")
    print(f"[Porsche356Hover] LOD0: {t0} tris -> {GLB_OUT} ({GLB_OUT.stat().st_size // 1024} KB)")
    print(f"[Porsche356Hover] LOD1: {t1} tris -> {GLB_LOD1_OUT} ({GLB_LOD1_OUT.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()

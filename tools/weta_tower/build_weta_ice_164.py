"""Blender 4.0+: Export game-ready multi-LOD Weta Workshop 2016 tower for ice_164.

Builds:
  assets/buildings/towers/weta_ice_164.glb
containing three clean LOD meshes (`LOD0`, `LOD1`, `LOD2`) with packed weathered
patina textures and alpha-cutout diamond-mesh screens (replacing ~110k tris of 3D
lattice bars with 2-tri alpha-masked quads -> LOD0 ~35k, LOD1 ~12k, LOD2 ~3.5k tris).

Run:
  blender -b -t 4 --python-exit-code 1 -P tools/weta_tower/build_weta_ice_164.py
"""
import math
import random
import shutil
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = Path(__file__).resolve().parent / "_tex"
TEX_DIR.mkdir(parents=True, exist_ok=True)
OUT_DIR = ROOT / "assets" / "buildings" / "towers"
OUT_DIR.mkdir(parents=True, exist_ok=True)
OUT_GLB = OUT_DIR / "weta_ice_164.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)


# ── Procedural Texture Generators (pure Blender Python, packed into GLB) ─────

def _tile_noise(size, seed, octaves=(4, 8, 16, 32)):
    rng = random.Random(seed)
    grid = [0.0] * (size * size)
    for freq in octaves:
        amp = 1.0 / freq
        cells = [[rng.random() for _ in range(freq)] for _ in range(freq)]
        for y in range(size):
            fy = (y / size) * freq
            iy0 = int(fy) % freq
            iy1 = (iy0 + 1) % freq
            ty = fy - int(fy)
            ty = ty * ty * (3.0 - 2.0 * ty)
            for x in range(size):
                fx = (x / size) * freq
                ix0 = int(fx) % freq
                ix1 = (ix0 + 1) % freq
                tx = fx - int(fx)
                tx = tx * tx * (3.0 - 2.0 * tx)
                c00 = cells[iy0][ix0]
                c10 = cells[iy0][ix1]
                c01 = cells[iy1][ix0]
                c11 = cells[iy1][ix1]
                v0 = c00 + (c10 - c00) * tx
                v1 = c01 + (c11 - c01) * tx
                grid[y * size + x] += (v0 + (v1 - v0) * ty) * amp
    lo, hi = min(grid), max(grid)
    span = max(hi - lo, 1e-6)
    return [(v - lo) / span for v in grid]


def make_weathered_img(name, rgb_dark, rgb_mid, rgb_dust, seed, vertical_streak=0.35):
    size = 128
    n_base = _tile_noise(size, seed, (4, 8, 16, 32))
    n_fine = _tile_noise(size, seed + 17, (16, 32))
    rng = random.Random(seed + 99)
    col_streaks = [0.6 * (0.5 + 0.5 * math.sin(x * math.tau / size * 5.0 + seed)) + 0.4 * rng.random()
                   for x in range(size)]
    d = [c / 255.0 for c in rgb_dark]
    m = [c / 255.0 for c in rgb_mid]
    u_c = [c / 255.0 for c in rgb_dust]

    pixels = [1.0] * (size * size * 4)
    for y in range(size):
        row = y * size
        for x in range(size):
            t = 0.65 * n_base[row + x] + 0.35 * n_fine[row + x]
            t = t * (1.0 - vertical_streak) + col_streaks[x] * vertical_streak
            t = max(0.0, min(1.0, (t - 0.12) / 0.76))
            idx = (row + x) * 4
            if t < 0.55:
                k = t / 0.55
                pixels[idx] = d[0] + (m[0] - d[0]) * k
                pixels[idx + 1] = d[1] + (m[1] - d[1]) * k
                pixels[idx + 2] = d[2] + (m[2] - d[2]) * k
            else:
                k = (t - 0.55) / 0.45
                pixels[idx] = m[0] + (u_c[0] - m[0]) * k
                pixels[idx + 1] = m[1] + (u_c[1] - m[1]) * k
                pixels[idx + 2] = m[2] + (u_c[2] - m[2]) * k

    img = bpy.data.images.new(name, width=size, height=size, alpha=False)
    img.pixels.foreach_set(pixels)
    img.filepath_raw = str(TEX_DIR / f"{name}.png")
    img.file_format = "PNG"
    img.save()
    return img


def make_diamond_mesh_img(name, torn_mode=None):
    """256x256 RGBA alpha-cutout silver expanded-metal diamond mesh texture."""
    size = 256
    n_x, n_y = 14.0, 9.0

    def is_cut(u, v):
        if torn_mode == "tl":
            return (u - v) < -0.20 + 0.07 * math.sin(u * 19.0)
        if torn_mode == "tr":
            return (u + v) > 0.24 + 0.06 * math.cos(u * 17.0)
        if torn_mode == "bl":
            return (u + v) < -0.26 + 0.06 * math.sin(v * 21.0)
        return False

    pixels = [0.0] * (size * size * 4)
    for py in range(size):
        v = py / size - 0.5
        cy_frac = (py / size) * n_y
        fy = cy_frac - math.floor(cy_frac)
        iy_cell = (math.floor(cy_frac) + 0.5) / n_y - 0.5
        border_y = (py < 3 or py >= size - 3)
        row = py * size
        for px in range(size):
            u = px / size - 0.5
            cx_frac = (px / size) * n_x
            fx = cx_frac - math.floor(cx_frac)
            ix_cell = (math.floor(cx_frac) + 0.5) / n_x - 0.5
            idx = (row + px) * 4

            if border_y or px < 3 or px >= size - 3:
                pixels[idx], pixels[idx + 1], pixels[idx + 2], pixels[idx + 3] = 0.43, 0.45, 0.42, 1.0
                continue
            if torn_mode and is_cut(ix_cell, iy_cell):
                continue

            d1 = abs(fx - fy)
            d2 = abs(fx + fy - 1.0)
            d = min(d1, d2)
            if d < 0.115:
                pixels[idx], pixels[idx + 1], pixels[idx + 2], pixels[idx + 3] = 0.82, 0.84, 0.81, 1.0
            elif d < 0.155:
                pixels[idx], pixels[idx + 1], pixels[idx + 2], pixels[idx + 3] = 0.36, 0.38, 0.37, 1.0

    img = bpy.data.images.new(name, width=size, height=size, alpha=True)
    img.pixels.foreach_set(pixels)
    img.filepath_raw = str(TEX_DIR / f"{name}.png")
    img.file_format = "PNG"
    img.save()
    return img


print("[WetaExport] Generating procedural patina & diamond-mesh PNGs...")
TEX_IMGS = {
    "olive": make_weathered_img("patina_olive", (80, 84, 68), (112, 116, 94), (146, 148, 124), 101, 0.35),
    "pier": make_weathered_img("patina_pier", (72, 76, 61), (104, 108, 87), (136, 138, 114), 102, 0.45),
    "dark": make_weathered_img("patina_dark", (34, 37, 31), (52, 56, 47), (72, 76, 64), 103, 0.25),
    "armor": make_weathered_img("patina_armor", (62, 65, 60), (90, 94, 87), (124, 110, 90), 104, 0.30),
    "copper": make_weathered_img("patina_copper", (106, 70, 46), (154, 104, 66), (194, 144, 102), 105, 0.20),
    "panel_olive": make_weathered_img("patina_panel_olive", (86, 84, 70), (124, 118, 98), (160, 152, 126), 106, 0.20),
    "brass": make_weathered_img("patina_brass", (106, 92, 58), (154, 136, 86), (194, 172, 116), 107, 0.25),
    "drum": make_weathered_img("patina_drum", (78, 82, 74), (114, 118, 107), (148, 152, 139), 108, 0.15),
    "deck": make_weathered_img("patina_deck", (66, 72, 78), (96, 104, 112), (126, 134, 142), 109, 0.15),
    "apron": make_weathered_img("patina_apron", (76, 80, 84), (106, 112, 118), (136, 140, 146), 110, 0.12),
    "timber": make_weathered_img("patina_timber", (102, 66, 40), (144, 96, 58), (176, 124, 80), 111, 0.55),
    "mesh_full": make_diamond_mesh_img("mesh_full", None),
    "mesh_tl": make_diamond_mesh_img("mesh_tl", "tl"),
    "mesh_tr": make_diamond_mesh_img("mesh_tr", "tr"),
    "mesh_bl": make_diamond_mesh_img("mesh_bl", "bl"),
}


# ── Blender Materials (clean glTF-2.0 compatible PBR!) ──────────────────────

def hex_lin(hex_rgb):
    return [((int(hex_rgb[i:i + 2], 16) / 255.0 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)]


def make_tex_mat(name, tex_key, metallic=0.2, roughness=0.72, alpha_clip=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = TEX_IMGS[tex_key]
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_clip:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        m.blend_method = "CLIP"
        m.alpha_threshold = 0.45
        m.use_backface_culling = False
    return m


def make_solid_mat(name, hex_rgb, metallic=0.1, roughness=0.58, emission_hex=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    rgb = hex_lin(hex_rgb)
    bsdf.inputs["Base Color"].default_value = rgb + [1.0]
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_hex and emission_strength > 0.0:
        ergb = hex_lin(emission_hex)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = ergb + [1.0]
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


MATS = {
    "FrameOlive": make_tex_mat("FrameOlive", "olive", metallic=0.0, roughness=0.86),
    "PierOlive": make_tex_mat("PierOlive", "pier", metallic=0.0, roughness=0.84),
    "DarkRecess": make_tex_mat("DarkRecess", "dark", metallic=0.0, roughness=0.92),
    "ArmorPlate": make_tex_mat("ArmorPlate", "armor", metallic=0.22, roughness=0.72),
    "CopperPanel": make_tex_mat("CopperPanel", "copper", metallic=0.45, roughness=0.52),
    "OlivePanel": make_tex_mat("OlivePanel", "panel_olive", metallic=0.12, roughness=0.76),
    "HeroBrass": make_tex_mat("HeroBrass", "brass", metallic=0.58, roughness=0.46),
    "CrownDrum": make_tex_mat("CrownDrum", "drum", metallic=0.18, roughness=0.74),
    "DeckSteel": make_tex_mat("DeckSteel", "deck", metallic=0.05, roughness=0.86),
    "ApronStone": make_tex_mat("ApronStone", "apron", metallic=0.0, roughness=0.88),
    "Timber": make_tex_mat("Timber", "timber", metallic=0.0, roughness=0.78),
    "MeshSilver": make_solid_mat("MeshSilver", "a4a9a4", metallic=0.72, roughness=0.38),
    "MeshCutFull": make_tex_mat("MeshCutFull", "mesh_full", metallic=0.72, roughness=0.38, alpha_clip=True),
    "MeshCutTL": make_tex_mat("MeshCutTL", "mesh_tl", metallic=0.72, roughness=0.38, alpha_clip=True),
    "MeshCutTR": make_tex_mat("MeshCutTR", "mesh_tr", metallic=0.72, roughness=0.38, alpha_clip=True),
    "MeshCutBL": make_tex_mat("MeshCutBL", "mesh_bl", metallic=0.72, roughness=0.38, alpha_clip=True),
    "AwningRust": make_solid_mat("AwningRust", "9a4633", metallic=0.0, roughness=0.84),
    "AwningOchre": make_solid_mat("AwningOchre", "ad7f38", metallic=0.0, roughness=0.84),
    "AwningTeal": make_solid_mat("AwningTeal", "3a6a70", metallic=0.0, roughness=0.84),
    "TarpCream": make_solid_mat("TarpCream", "b5a996", metallic=0.0, roughness=0.88),
    "HvacUnit": make_solid_mat("HvacUnit", "707778", metallic=0.22, roughness=0.64),
    "LobbyGlass": make_solid_mat("LobbyGlass", "284152", metallic=0.18, roughness=0.24),
    "HazardYellow": make_solid_mat("HazardYellow", "d99e2e", metallic=0.08, roughness=0.52),
    "LobbyWarm": make_solid_mat("LobbyWarm", "ffd79c", metallic=0.0, roughness=0.40, emission_hex="ffb65e", emission_strength=1.8),
    "GlowAmber": make_solid_mat("GlowAmber", "f0a630", metallic=0.0, roughness=0.35, emission_hex="e89828", emission_strength=2.6),
    "GlowSoft": make_solid_mat("GlowSoft", "d99e66", metallic=0.0, roughness=0.48, emission_hex="d99450", emission_strength=1.4),
    "GlowWhite": make_solid_mat("GlowWhite", "ebe9de", metallic=0.0, roughness=0.35, emission_hex="dcd8cc", emission_strength=2.2),
    "GlowCRT": make_solid_mat("GlowCRT", "7ab2c2", metallic=0.0, roughness=0.40, emission_hex="6ba8b8", emission_strength=1.5),
    "PadTeal": make_solid_mat("PadTeal", "6ad6e3", metallic=0.0, roughness=0.25, emission_hex="5ad0e0", emission_strength=3.0),
    "BeaconRed": make_solid_mat("BeaconRed", "ff3828", metallic=0.0, roughness=0.22, emission_hex="ff2c1c", emission_strength=6.0),
}

AWNING_MATS = ["AwningRust", "AwningOchre", "AwningTeal"]


# ── Geometry Helpers with Clean Box-Projected UVs ────────────────────────────

class MeshBuilder:
    def __init__(self, name):
        self.name = name
        self.bms = {}

    def bm(self, mat):
        if mat not in self.bms:
            bm = bmesh.new()
            bm.loops.layers.uv.new("UVMap")
            self.bms[mat] = bm
        return self.bms[mat]

    def _copy_tmp(self, tmp, bm, uv_scale=0.06, custom_uvs=None):
        uv_lay = bm.loops.layers.uv["UVMap"]
        vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
        for f in tmp.faces:
            nf = bm.faces.new([vmap[v] for v in f.verts])
            n = f.normal
            for idx, loop in enumerate(nf.loops):
                if custom_uvs is not None:
                    loop[uv_lay].uv = custom_uvs[idx]
                else:
                    co = loop.vert.co
                    if abs(n.z) > 0.7:
                        loop[uv_lay].uv = (co.x * uv_scale, co.y * uv_scale)
                    elif abs(n.x) > abs(n.y):
                        loop[uv_lay].uv = (co.y * uv_scale, co.z * uv_scale)
                    else:
                        loop[uv_lay].uv = (co.x * uv_scale, co.z * uv_scale)
        tmp.free()

    def box(self, center, size, mat, rot=(0.0, 0.0, 0.0), bevel=0.0):
        m = (Matrix.Translation(Vector(center))
             @ Matrix.Rotation(rot[2], 4, "Z")
             @ Matrix.Rotation(rot[1], 4, "Y")
             @ Matrix.Rotation(rot[0], 4, "X"))
        self.box_xform(m, size, mat, bevel=bevel)

    def box_xform(self, xform, size, mat, bevel=0.0):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        bmesh.ops.transform(tmp, matrix=xform @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=tmp.verts)
        if bevel > 0.0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._copy_tmp(tmp, self.bm(mat))

    def cyl(self, p0, p1, r, mat, segs=10, r2=None):
        a, b = Vector(p0), Vector(p1)
        vec = b - a
        L = vec.length
        if L < 0.04:
            return
        q = vec.normalized().to_track_quat("Z", "X")
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=segs,
                              radius1=r, radius2=(r if r2 is None else r2), depth=L)
        bmesh.ops.transform(tmp, matrix=Matrix.Translation((a + b) * 0.5) @ q.to_matrix().to_4x4(), verts=tmp.verts)
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._copy_tmp(tmp, self.bm(mat))

    def ring(self, center, axis, r_in, r_out, depth, mat, segs=16):
        ax = Vector(axis).normalized()
        q = ax.to_track_quat("Z", "X").to_matrix()
        c = Vector(center)
        bm = self.bm(mat)
        uv_lay = bm.loops.layers.uv["UVMap"]
        rings = []
        for z_off in (-depth * 0.5, depth * 0.5):
            rin = [bm.verts.new(c + q @ Vector((r_in * math.cos(i * math.tau / segs),
                                                r_in * math.sin(i * math.tau / segs), z_off))) for i in range(segs)]
            rout = [bm.verts.new(c + q @ Vector((r_out * math.cos(i * math.tau / segs),
                                                 r_out * math.sin(i * math.tau / segs), z_off))) for i in range(segs)]
            rings.append((rin, rout))
        for i in range(segs):
            j = (i + 1) % segs
            for vs in (
                (rings[0][1][i], rings[0][1][j], rings[1][1][j], rings[1][1][i]),
                (rings[0][0][j], rings[0][0][i], rings[1][0][i], rings[1][0][j]),
                (rings[1][0][i], rings[1][1][i], rings[1][1][j], rings[1][0][j]),
                (rings[0][1][i], rings[0][0][i], rings[0][0][j], rings[0][1][j]),
            ):
                f = bm.faces.new(vs)
                for lp in f.loops:
                    lp[uv_lay].uv = (lp.vert.co.x * 0.08, lp.vert.co.y * 0.08)

    def cutout_quad(self, xform, w, h, y_off, mat):
        """2-tri alpha-cutout quad facing +Y in local face space with exact [0..1] UVs."""
        bm = self.bm(mat)
        uv_lay = bm.loops.layers.uv["UVMap"]
        pts = [
            xform @ Vector((-w * 0.5, y_off, -h * 0.5)),
            xform @ Vector((w * 0.5, y_off, -h * 0.5)),
            xform @ Vector((w * 0.5, y_off, h * 0.5)),
            xform @ Vector((-w * 0.5, y_off, h * 0.5)),
        ]
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        vs = [bm.verts.new(p) for p in pts]
        f = bm.faces.new(vs)
        for lp, uv in zip(f.loops, uvs):
            lp[uv_lay].uv = uv

    def prism_oct(self, pts_xy, z0, z1, mat, scale0=1.0, scale1=1.0):
        bm = self.bm(mat)
        uv_lay = bm.loops.layers.uv["UVMap"]
        v0 = [bm.verts.new((p[0] * scale0, p[1] * scale0, z0)) for p in pts_xy]
        v1 = [bm.verts.new((p[0] * scale1, p[1] * scale1, z1)) for p in pts_xy]
        f0 = bm.faces.new(list(reversed(v0)))
        f1 = bm.faces.new(v1)
        for cap_f in (f0, f1):
            for lp in cap_f.loops:
                lp[uv_lay].uv = (lp.vert.co.x * 0.05, lp.vert.co.y * 0.05)
        for i in range(len(pts_xy)):
            j = (i + 1) % len(pts_xy)
            f = bm.faces.new((v0[i], v0[j], v1[j], v1[i]))
            for lp in f.loops:
                lp[uv_lay].uv = ((lp.vert.co.x + lp.vert.co.y) * 0.05, lp.vert.co.z * 0.05)

    def finalize_object(self):
        """Join all material sub-bmeshes into a single multi-material Object named self.name."""
        merged = bmesh.new()
        merged_uv = merged.loops.layers.uv.new("UVMap")
        mat_list = list(self.bms.keys())
        for mat_idx, mat_name in enumerate(mat_list):
            sub = self.bms[mat_name]
            bmesh.ops.recalc_face_normals(sub, faces=sub.faces)
            sub_uv = sub.loops.layers.uv["UVMap"]
            vmap = {v: merged.verts.new(v.co) for v in sub.verts}
            for f in sub.faces:
                nf = merged.faces.new([vmap[v] for v in f.verts])
                nf.material_index = mat_idx
                for lp_s, lp_d in zip(f.loops, nf.loops):
                    lp_d[merged_uv].uv = lp_s[sub_uv].uv
            sub.free()
        me = bpy.data.meshes.new(self.name)
        merged.to_mesh(me)
        merged.free()
        for mat_name in mat_list:
            me.materials.append(MATS[mat_name])
        me.calc_loop_triangles()
        tris = len(me.loop_triangles)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        print(f"[WetaExport] {self.name}: {tris} tris, {len(mat_list)} materials")
        return ob


# ── Shared Tower Layout Constants (56 x 56 m, 300 m superstructure + 20 m ice skirt) ─

HALF = 28.0
CUT = 12.2
CROWN_Z0 = 282.0
N_TIERS = 28
TIER_H = CROWN_Z0 / N_TIERS  # 10.0714 m
SLAB_H = 2.95
OPEN_H = TIER_H - SLAB_H

OCT_PTS = [
    (-HALF + CUT, -HALF),   # 0: S left
    (HALF - CUT, -HALF),    # 1: S right
    (HALF, -HALF + CUT),    # 2: E bottom
    (HALF, HALF - CUT),     # 3: E top
    (HALF - CUT, HALF),     # 4: N right
    (-HALF + CUT, HALF),    # 5: N left
    (-HALF, HALF - CUT),    # 6: W top
    (-HALF, -HALF + CUT),   # 7: W bottom
]

BAYS = []
for i in range(8):
    p0 = Vector(OCT_PTS[i])
    p1 = Vector(OCT_PTS[(i + 1) % 8])
    if i % 2 == 0:
        mid = (p0 + p1) * 0.5
        BAYS.append((p0, mid, True, i, 0))
        BAYS.append((mid, p1, True, i, 1))
    else:
        BAYS.append((p0, p1, False, i, 0))

PIERS = []
for k in range(12):
    pt = BAYS[k][0]
    p_prev = BAYS[(k - 1) % 12][0]
    p_next = BAYS[(k + 1) % 12][0]
    t1 = (pt - p_prev).normalized()
    t2 = (p_next - pt).normalized()
    nb = (Vector((t1.y, -t1.x)) + Vector((t2.y, -t2.x))).normalized()
    PIERS.append((pt, nb, (k % 3 in (0, 1))))


def face_frame(p0, p1, z):
    a = Vector((p0[0], p0[1], 0.0))
    b = Vector((p1[0], p1[1], 0.0))
    t = (b - a).normalized()
    n = Vector((t.y, -t.x, 0.0))
    mid = (a + b) * 0.5
    rot = Matrix((
        (t.x, n.x, 0.0, mid.x),
        (t.y, n.y, 0.0, mid.y),
        (0.0, 0.0, 1.0, z),
        (0.0, 0.0, 0.0, 1.0),
    ))
    return rot, (b - a).length


# Deterministic bay layout table (computed once so LOD0/LOD1/LOD2 agree 100%!)
def generate_layout():
    rng = random.Random(20162)
    special = {
        (24, 1): "mesh_tl", (22, 0): "mesh", (25, 1): "armor", (23, 0): "armor",
        (21, 1): "armor", (20, 0): "armor", (24, 2): "mesh_bl", (22, 2): "mesh",
        (25, 3): "mesh", (19, 3): "mesh", (15, 2): "mesh", (13, 0): "glow_amber",
        (12, 1): "glow_white", (17, 11): "mesh_tl", (14, 10): "mesh",
        (23, 10): "hero_hatch", (24, 10): "skip",
        (24, 5): "mesh_tl", (21, 6): "mesh", (18, 7): "mesh_tr", (22, 8): "mesh",
        (16, 4): "mesh", (11, 5): "mesh", (9, 8): "mesh_bl", (14, 6): "armor",
    }
    grid = {}
    for t in range(2, N_TIERS):
        for b_idx, (p0, p1, is_wide, _, _) in enumerate(BAYS):
            sp = special.get((t, b_idx))
            if sp is None:
                roll = rng.random()
                if roll < 0.13:
                    sp = "armor"
                elif roll < 0.20:
                    sp = "mesh"
                elif roll < 0.37:
                    sp = rng.choice(["glow_soft", "glow_soft", "glow_amber", "glow_crt", "glow_white"])
                else:
                    sp = "loggia"
            n_pan = 4 if is_wide else 2
            panels = ["CopperPanel" if rng.random() < 0.62 else "OlivePanel" for _ in range(n_pan)]
            has_ac = rng.random() < 0.42
            ac_side = 1.0 if rng.random() < 0.5 else -1.0
            awn = rng.choice(AWNING_MATS) if rng.random() < 0.22 else None
            has_tarp = (awn is None) and (rng.random() < 0.16)
            grid[(t, b_idx)] = (sp, panels, has_ac, ac_side, awn, has_tarp)
    return grid


LAYOUT = generate_layout()


def add_hover_car(mb, center, yaw_deg, body_mat, lod):
    rot = Matrix.Translation(Vector(center)) @ Matrix.Rotation(math.radians(yaw_deg), 4, "Z")
    mb.box_xform(rot @ Matrix.Translation((0.0, 0.0, 0.42)), (4.5, 1.82, 0.68), body_mat, bevel=0.14 if lod == 0 else 0.0)
    mb.box_xform(rot @ Matrix.Translation((-0.25, 0.0, 0.92)), (2.2, 1.48, 0.56), "ArmorPlate")
    if lod == 0:
        mb.box_xform(rot @ Matrix.Translation((-0.20, 0.0, 0.92)), (1.9, 1.52, 0.42), "LobbyGlass")
        for sy in (-0.98, 0.98):
            mb.box_xform(rot @ Matrix.Translation((-0.95, sy, 0.38)), (1.85, 0.42, 0.48), "DeckSteel")
        mb.box_xform(rot @ Matrix.Translation((2.24, 0.0, 0.42)), (0.14, 1.55, 0.22), "GlowWhite")
        mb.box_xform(rot @ Matrix.Translation((-2.24, 0.0, 0.46)), (0.14, 1.45, 0.22), "BeaconRed")


def build_lod(lod_idx):
    """Build LOD0 (full detail), LOD1 (mid), or LOD2 (lightweight far silhouette)."""
    mb = MeshBuilder(f"LOD{lod_idx}")

    # 1. Ice plinth skirt (-20..0 m) & sidewalk apron (0..0.7 m)
    mb.prism_oct(OCT_PTS, -20.0, 0.0, "ArmorPlate", scale0=1.03, scale1=1.0)
    mb.box((0.0, -2.5, 0.35), (58.0, 63.0, 0.7), "ApronStone")
    if lod_idx <= 1:
        mb.box((0.0, -27.2, 0.85), (30.5, 6.2, 0.55), "ApronStone")
        mb.box((0.0, -30.2, 0.70), (26.0, 1.4, 0.30), "HazardYellow")

    # 2. Inner shaft cores (lower 0..20.14 m + upper 20.14..282 m)
    mb.prism_oct(OCT_PTS, 0.7, 20.14, "DarkRecess", scale0=0.832, scale1=0.832)
    mb.prism_oct(OCT_PTS, 20.14, CROWN_Z0, "DarkRecess", scale0=0.857, scale1=0.857)

    # 3. 12 Continuous structural piers + footing shoes
    for k, (pt, nb, is_corner) in enumerate(PIERS):
        t_dir = Vector((-nb.y, nb.x, 0.0))
        n_dir = Vector((nb.x, nb.y, 0.0))
        rot_p = Matrix((
            (t_dir.x, n_dir.x, 0.0, pt.x),
            (t_dir.y, n_dir.y, 0.0, pt.y),
            (0.0, 0.0, 1.0, CROWN_Z0 * 0.5),
            (0.0, 0.0, 0.0, 1.0),
        ))
        w = 2.85 if is_corner else 2.55
        mb.box_xform(rot_p @ Matrix.Translation((0.0, -1.7, 0.0)), (w, 3.4, CROWN_Z0), "PierOlive")
        if lod_idx == 0:
            for fu in (-w * 0.34, 0.0, w * 0.34):
                mb.box_xform(rot_p @ Matrix.Translation((fu, 0.16, 0.0)), (w * 0.22, 0.42, CROWN_Z0), "FrameOlive")
        if lod_idx <= 1:
            rot_foot = Matrix((
                (t_dir.x, n_dir.x, 0.0, pt.x),
                (t_dir.y, n_dir.y, 0.0, pt.y),
                (0.0, 0.0, 1.0, 2.1),
                (0.0, 0.0, 0.0, 1.0),
            ))
            mb.box_xform(rot_foot @ Matrix.Translation((0.0, -1.4, 0.0)), (3.4, 3.9, 3.2), "ArmorPlate")
            mb.box_xform(rot_foot @ Matrix.Translation((0.0, -1.4, 1.75)), (3.1, 3.6, 0.55), "HeroBrass")
    if lod_idx == 0:
        for idx_p in (4, 8, 10):
            pt, nb, _ = PIERS[idx_p]
            px, py = pt.x - nb.x * 2.4, pt.y - nb.y * 2.4
            mb.cyl((px, py, 20.0), (px, py, CROWN_Z0 - 2.0), 0.36, "HvacUnit", segs=8)

    # 4. Ground Entrance Portal, Diner, Side Shops & Street Life
    # Bay 1 (X=+7.9): Main Entrance Lobby + Marquee Canopy
    mb.box((7.9, -23.55, 4.7), (12.4, 0.45, 7.2), "LobbyWarm")
    if lod_idx <= 1:
        mb.box((7.9, -23.85, 4.7), (12.8, 0.25, 7.4), "LobbyGlass")
        for mx in (2.2, 4.8, 11.0, 13.6):
            mb.box((mx, -24.02, 4.7), (0.36, 0.45, 7.4), "ArmorPlate")
        mb.box((7.9, -24.02, 6.2), (12.8, 0.42, 0.36), "ArmorPlate")
        mb.box((7.9, -24.0, 3.6), (4.4, 0.9, 5.2), "DarkRecess")
        mb.box((7.9, -24.15, 3.5), (3.6, 0.35, 4.6), "LobbyWarm")
        mb.box((7.9, -24.35, 3.5), (0.28, 0.45, 4.8), "ArmorPlate")
        mb.box((7.9, -24.35, 6.1), (5.4, 1.4, 0.55), "HeroBrass")
        mb.box((5.6, -24.25, 3.5), (0.48, 1.2, 5.0), "ArmorPlate")
        mb.box((10.2, -24.25, 3.5), (0.48, 1.2, 5.0), "ArmorPlate")

    # Bay 0 (X=-7.9): Corner Diner / Shop + Rust Awning
    mb.box((-7.9, -23.55, 4.4), (12.2, 0.45, 6.6), "GlowSoft")
    if lod_idx <= 1:
        mb.box((-7.9, -23.85, 4.4), (12.6, 0.25, 6.8), "LobbyGlass")
        for mx in (-13.6, -10.8, -7.9, -5.0, -2.2):
            mb.box((mx, -24.02, 4.4), (0.34, 0.42, 6.8), "ArmorPlate")
        mb.box((-7.9, -24.02, 5.4), (12.6, 0.40, 0.32), "ArmorPlate")
        mb.box((-7.9, -25.4, 7.4), (12.6, 3.8, 0.32), "AwningRust", rot=(math.radians(-14), 0.0, 0.0))

    # Mezzanine windows (+14.5 m) & Entrance Marquee Canopy (+8.2 m)
    for mu in (-10.6, -5.2, 5.2, 10.6):
        mb.box((mu, -23.55, 14.5), (4.4, 0.4, 4.6), "GlowSoft" if mu > 0 else "LobbyWarm")
        if lod_idx == 0:
            mb.box((mu - 2.3, -23.75, 14.5), (0.35, 0.45, 4.8), "ArmorPlate")
    mb.box((7.9, -27.2, 8.2), (14.4, 8.2, 1.25), "FrameOlive")
    if lod_idx <= 1:
        mb.box((7.9, -31.35, 8.3), (7.6, 0.45, 0.72), "GlowAmber")
        mb.box((7.9, -31.15, 8.3), (8.2, 0.35, 1.05), "ArmorPlate")
    if lod_idx == 0:
        mb.box((7.9, -27.2, 8.9), (13.4, 7.2, 0.35), "ArmorPlate")
        for sx in (3.0, 7.9, 12.8):
            mb.cyl((sx, -23.8, 11.4), (sx, -30.4, 8.5), 0.20, "MeshSilver", segs=6)
        for lx in (4.5, 7.9, 11.3):
            mb.box((lx, -27.2, 7.52), (2.6, 3.0, 0.16), "LobbyWarm")

    # Side & Corner Ground Arcades
    for b_idx, (p0, p1, _, _, _) in enumerate(BAYS):
        if b_idx in (0, 1):
            continue
        rot_g, L = face_frame(p0, p1, 4.6)
        rot_m, _ = face_frame(p0, p1, 14.2)
        clear_w = L - 2.65
        if b_idx in (2, 11):
            mb.box_xform(rot_g @ Matrix.Translation((0.0, -3.9, 0.0)), (clear_w * 0.86, 0.4, 6.2),
                         "LobbyWarm" if b_idx == 11 else "GlowSoft")
            if lod_idx <= 1:
                for mu in (-clear_w * 0.28, 0.0, clear_w * 0.28):
                    mb.box_xform(rot_g @ Matrix.Translation((mu, -3.65, 0.0)), (0.34, 0.42, 6.4), "ArmorPlate")
                mb.box_xform(rot_g @ Matrix.Translation((0.0, -3.65, 1.1)), (clear_w * 0.88, 0.42, 0.34), "ArmorPlate")
                mb.box_xform(rot_g @ Matrix.Translation((0.0, -2.5, 2.8)), (clear_w * 0.92, 3.2, 0.35),
                             "AwningOchre" if b_idx == 11 else "AwningTeal")
                mb.box_xform(rot_g @ Matrix.Translation((clear_w * 0.42, -0.6, 2.4)), (0.35, 1.1, 3.4), "GlowAmber")
        elif lod_idx <= 1:
            is_shop = (b_idx in (3, 10))
            mb.box_xform(rot_g @ Matrix.Translation((0.0, -3.8, 0.0)), (clear_w * 0.88, 0.45, 6.0),
                         "GlowSoft" if is_shop else "ArmorPlate")
        if lod_idx <= 1 and b_idx in (2, 5, 8, 11):
            mb.box_xform(rot_m @ Matrix.Translation((0.0, -3.8, 0.0)), (clear_w * 0.82, 0.35, 4.4), "GlowSoft")

    # Street Kiosk, Benches, Lamps & SW Hover-Drop Bay (LOD0/LOD1)
    if lod_idx <= 1:
        mb.box((-14.5, -26.8, 2.0), (5.0, 2.8, 2.6), "Timber")
        mb.box((-14.5, -28.2, 2.2), (4.2, 0.35, 1.3), "LobbyWarm")
        mb.box((-14.5, -27.4, 3.45), (5.8, 3.6, 0.28), "AwningRust", rot=(math.radians(-12), 0.0, 0.0))
        mb.box((-21.5, -35.0, 0.15), (12.5, 6.8, 0.30), "DeckSteel")
        mb.box((-21.5, -38.1, 0.32), (11.6, 0.35, 0.08), "HazardYellow")
        mb.box((-21.5, -31.9, 0.32), (11.6, 0.35, 0.08), "HazardYellow")
        add_hover_car(mb, (-21.5, -35.0, 0.30), 12.0, "HazardYellow", lod_idx)
    if lod_idx == 0:
        for bx in (7.5, 12.0):
            mb.box((bx, -28.5, 1.0), (2.4, 0.8, 0.65), "Timber")
        for lx in (-18.5, -10.5, -4.5, 4.5, 10.5, 18.5):
            mb.cyl((lx, -31.8, 0.65), (lx, -31.8, 3.6), 0.14, "ArmorPlate", segs=6)
            mb.box((lx, -31.8, 3.7), (0.55, 0.55, 0.55), "LobbyWarm")
        mb.box((-27.5, -35.0, 0.95), (0.6, 0.6, 1.6), "ArmorPlate")
        mb.box((-27.5, -35.0, 1.65), (0.45, 0.45, 0.30), "PadTeal")
        mb.box((17.0, -24.5, 1.8), (3.8, 2.4, 2.2), "HvacUnit")
        mb.cyl((16.2, -24.5, 2.9), (16.2, -24.5, 6.2), 0.45, "FrameOlive", segs=8)
        mb.cyl((17.8, -24.5, 2.9), (17.8, -24.5, 6.2), 0.45, "FrameOlive", segs=8)

    # 5. Rooftop Hover-Parking Deck & Weta Buttress Crown (+282..+300 m)
    mb.box((-7.5, 8.5, 289.8), (27.0, 21.0, 15.6), "CrownDrum")
    mb.box((-14.5, 1.5, 289.0), (13.0, 12.0, 14.0), "CrownDrum")
    if lod_idx == 0:
        for rz in range(283, 297):
            mb.box((-7.5, 8.5, rz + 0.3), (27.6, 21.6, 0.36), "FrameOlive")
            if rz < 296:
                mb.box((-14.5, 1.5, rz + 0.3), (13.6, 12.6, 0.36), "FrameOlive")
        mb.box((6.3, 8.5, 291.5), (0.5, 11.0, 6.2), "DarkRecess")
        for gz in (289.5, 291.0, 292.5, 294.0):
            mb.box((6.5, 8.5, gz), (0.35, 10.6, 0.36), "FrameOlive")
    # Rooftop elevator airlock vestibule
    mb.box((-6.5, -2.5, 287.2), (10.5, 5.2, 5.4), "ArmorPlate")
    mb.box((-6.5, -5.2, 287.0), (8.6, 0.4, 3.6), "LobbyWarm")
    if lod_idx <= 1:
        for mx in (-9.0, -6.5, -4.0):
            mb.box((mx, -5.35, 287.0), (0.28, 0.38, 3.8), "ArmorPlate")
        mb.box((-6.5, -6.4, 289.3), (10.8, 2.8, 0.35), "AwningRust", rot=(math.radians(-12), 0.0, 0.0))

    # Deck floor slab (+282.2 .. +284.2 m)
    mb.prism_oct(OCT_PTS, 282.2, 284.2, "DeckSteel", scale0=0.90, scale1=0.90)

    # Main 'H' Hover Landing Pad + 3 Stalls + 2 Parked HoverCars
    pad_c = Vector((4.5, -9.5, 284.35))
    if lod_idx <= 1:
        mb.ring(pad_c, (0, 0, 1), 6.4, 7.2, 0.16, "HazardYellow", segs=16 if lod_idx == 0 else 10)
        mb.box((pad_c.x - 1.8, pad_c.y, 284.42), (0.65, 4.2, 0.08), "HazardYellow")
        mb.box((pad_c.x + 1.8, pad_c.y, 284.42), (0.65, 4.2, 0.08), "HazardYellow")
        mb.box((pad_c.x, pad_c.y, 284.42), (3.6, 0.65, 0.08), "HazardYellow")
        for k in range(8):
            ang = k * math.tau / 8.0
            mb.box((pad_c.x + math.cos(ang) * 7.6, pad_c.y + math.sin(ang) * 7.6, 284.45),
                   (0.75, 0.75, 0.35), "PadTeal")
        for sx, sy in [(13.5, 3.8), (13.5, 9.6), (13.5, 15.4)]:
            mb.box((sx, sy, 284.32), (6.4, 3.4, 0.14), "ArmorPlate")
            mb.box((sx, sy - 1.9, 284.42), (6.4, 0.28, 0.10), "HazardYellow")
            mb.box((sx, sy + 1.9, 284.42), (6.4, 0.28, 0.10), "HazardYellow")
            if lod_idx == 0:
                mb.box((sx - 2.9, sy, 284.52), (0.45, 2.8, 0.30), "HeroBrass")
                mb.box((sx - 3.6, sy + 1.1, 285.15), (0.55, 0.55, 1.7), "HvacUnit")
                mb.box((sx - 3.6, sy + 1.1, 286.10), (0.42, 0.42, 0.28), "PadTeal")
        add_hover_car(mb, (13.6, 9.6, 284.39), 0.0, "AwningTeal", lod_idx)
        add_hover_car(mb, (13.6, 15.4, 284.39), 3.0, "AwningRust", lod_idx)
    if lod_idx == 0:
        for hx, hy in [(-15.5, -9.5), (-15.5, -14.5)]:
            mb.box((hx, hy, 285.6), (4.2, 3.6, 2.8), "HvacUnit")
            mb.ring((hx, hy, 287.1), (0, 0, 1), 0.7, 1.25, 0.35, "DarkRecess", segs=10)
        mb.box((1.5, -1.5, 285.0), (2.2, 1.4, 1.3), "Timber")
        mb.box((3.8, -1.8, 284.85), (1.4, 1.2, 1.0), "HeroBrass")

    # Approach threshold curb + East perimeter safety beam
    for b_idx in (0, 1, 2):
        p0, p1, *_ = BAYS[b_idx]
        rot_b, L = face_frame(p0, p1, 284.9)
        mb.box_xform(rot_b @ Matrix.Translation((0.0, -0.7, 0.0)), (L - 1.5, 0.9, 1.2), "ArmorPlate")
        mb.box_xform(rot_b @ Matrix.Translation((0.0, -0.7, 0.70)), (L - 2.5, 0.35, 0.22), "GlowAmber")
    if lod_idx <= 1:
        for b_idx in range(3, 11):
            p0, p1, *_ = BAYS[b_idx]
            rot_b, L = face_frame(p0, p1, 285.5)
            mb.box_xform(rot_b @ Matrix.Translation((0.0, -0.8, 0.0)), (L - 2.2, 0.35, 0.35), "FrameOlive")

    # 12 Crown Buttress Ribs (piers 1 & 2 open for aerial flight approach!)
    for k, (pt, nb, _) in enumerate(PIERS):
        t_dir = Vector((-nb.y, nb.x, 0.0))
        n_dir = Vector((nb.x, nb.y, 0.0))
        rot_p = Matrix((
            (t_dir.x, n_dir.x, 0.0, pt.x),
            (t_dir.y, n_dir.y, 0.0, pt.y),
            (0.0, 0.0, 1.0, CROWN_Z0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        if k in (1, 2):
            mb.box_xform(rot_p @ Matrix.Translation((0.0, -0.9, 3.2)), (2.7, 2.8, 6.4), "PierOlive")
            mb.box_xform(rot_p @ Matrix.Translation((0.0, -0.9, 6.7)), (1.8, 1.8, 0.6), "HazardYellow")
            mb.box_xform(rot_p @ Matrix.Translation((0.0, -1.6, 7.2)), (1.4, 0.8, 0.55), "PadTeal")
        else:
            mb.box_xform(rot_p @ Matrix.Translation((0.0, -0.9, 5.4)), (2.75, 2.8, 10.8), "PierOlive")
            m_arch = rot_p @ Matrix.Translation((0.0, -3.5, 13.6)) @ Matrix.Rotation(math.radians(42), 4, "X")
            mb.box_xform(m_arch, (2.65, 2.4, 10.4), "PierOlive")
            if lod_idx == 0:
                mb.box_xform(rot_p @ Matrix.Translation((0.0, 0.55, 5.4)), (0.95, 0.45, 10.6), "FrameOlive")
                m_rib = rot_p @ Matrix.Translation((0.0, -2.55, 14.5)) @ Matrix.Rotation(math.radians(42), 4, "X")
                mb.box_xform(m_rib, (0.95, 0.45, 9.8), "FrameOlive")

    mb.cyl((-14.5, 12.5, 297.6), (-14.5, 12.5, 299.2), 0.35, "MeshSilver", segs=6)
    mb.cyl((-14.5, 12.5, 299.2), (-14.5, 12.5, 300.0), 0.65, "BeaconRed", segs=8)

    # 6. Shaft Tiers 2..27 + Alpha-Cutout Mesh + Hero Twin-Hatch Pod + Lived-In Loggias
    if lod_idx == 2:
        # LOD2: clean horizontal girder bands + key glowing bays + armor/mesh slabs for ultra-low tris!
        for t in range(1, N_TIERS):
            z_g = t * TIER_H + SLAB_H * 0.5
            mb.prism_oct(OCT_PTS, z_g - SLAB_H * 0.5, z_g + SLAB_H * 0.5, "FrameOlive", scale0=1.0, scale1=1.0)
        for (t, b_idx), (sp, panels, _, _, _, _) in LAYOUT.items():
            p0, p1, is_wide, _, _ = BAYS[b_idx]
            z_open = t * TIER_H + SLAB_H + OPEN_H * 0.5
            rot_o, L = face_frame(p0, p1, z_open)
            clear_w = L - 2.65
            if sp == "hero_hatch":
                mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.85, TIER_H * 0.45)),
                             (clear_w * 0.96, 2.2, TIER_H * 1.48), "HeroBrass")
            elif sp == "armor":
                mb.box_xform(rot_o @ Matrix.Translation((0.0, -0.85, 0.0)),
                             (clear_w + 0.15, 0.55, OPEN_H + 0.15), "ArmorPlate")
            elif sp in ("glow_amber", "glow_soft", "glow_white", "glow_crt"):
                wmat = {"glow_amber": "GlowAmber", "glow_soft": "GlowSoft",
                        "glow_white": "GlowWhite", "glow_crt": "GlowCRT"}[sp]
                mb.box_xform(rot_o @ Matrix.Translation((0.0, -3.1, 0.35)),
                             (2.8 if is_wide else 1.8, 0.3, 3.4), wmat)
            elif sp in ("mesh", "mesh_tl", "mesh_tr", "mesh_bl"):
                cut_m = {"mesh": "MeshCutFull", "mesh_tl": "MeshCutTL",
                         "mesh_tr": "MeshCutTR", "mesh_bl": "MeshCutBL"}[sp]
                mb.cutout_quad(rot_o, clear_w, OPEN_H, -0.6, cut_m)
        return mb.finalize_object()

    # LOD0 and LOD1 share full bay rhythm; LOD1 merges small balcony panels & skips tiny AC/tarps/grooves
    for z_g in (TIER_H, 2.0 * TIER_H):
        z_slab = z_g - SLAB_H * 0.5
        for b_idx, (p0, p1, _, _, _) in enumerate(BAYS):
            if z_g < 15.0 and b_idx in (0, 1):
                continue
            rot_s, L = face_frame(p0, p1, z_slab)
            mb.box_xform(rot_s @ Matrix.Translation((0.0, -1.75, 0.0)), (L + 0.25, 3.9, SLAB_H), "FrameOlive")

    for t in range(2, N_TIERS):
        z_bot = t * TIER_H
        z_slab = z_bot + SLAB_H * 0.5
        z_open = z_bot + SLAB_H + OPEN_H * 0.5
        is_mid_walk = (t == 14)

        for b_idx, (p0, p1, is_wide, _, _) in enumerate(BAYS):
            rot_s, L = face_frame(p0, p1, z_slab)
            rot_o, _ = face_frame(p0, p1, z_open)
            clear_w = L - 2.65

            mb.box_xform(rot_s @ Matrix.Translation((0.0, -1.75, 0.0)), (L + 0.25, 3.9, SLAB_H), "FrameOlive")
            if lod_idx == 0:
                for gz in (-0.95, 0.0, 0.95):
                    mb.box_xform(rot_s @ Matrix.Translation((0.0, 0.14, gz)), (L - 0.15, 0.36, 0.62), "PierOlive")
                for su in (-L * 0.28, L * 0.28):
                    mb.box_xform(rot_s @ Matrix.Translation((su, 0.26, 0.0)), (0.28, 0.22, SLAB_H * 0.92), "DarkRecess")
            if is_mid_walk and b_idx in (0, 1, 2, 11):
                mb.box_xform(rot_s @ Matrix.Translation((0.0, 1.35, -0.55)), (L - 0.6, 2.2, 0.55), "DeckSteel")
                if lod_idx == 0:
                    mb.box_xform(rot_s @ Matrix.Translation((0.0, 2.35, 0.45)), (L - 0.8, 0.14, 0.14), "MeshSilver")

            sp, panels, has_ac, ac_side, awn, has_tarp = LAYOUT[(t, b_idx)]
            if sp == "hero_hatch":
                pod_w = clear_w * 0.96
                pod_h = TIER_H * 1.48
                rot_h, _ = face_frame(p0, p1, z_open + TIER_H * 0.45)
                mb.box_xform(rot_h @ Matrix.Translation((0.0, 0.85, 0.0)), (pod_w, 2.2, pod_h), "HeroBrass")
                for sgn in (-1, 1):
                    hx = sgn * (pod_w * 0.24)
                    mb.box_xform(rot_h @ Matrix.Translation((hx, 2.05, 0.0)), (pod_w * 0.44, 0.85, pod_h * 0.86), "HeroBrass")
                    if lod_idx == 0:
                        for lz in (-pod_h * 0.24, 0.0, pod_h * 0.24):
                            mb.box_xform(rot_h @ Matrix.Translation((hx, 2.48, lz)), (pod_w * 0.34, 0.28, 0.62), "DarkRecess")
                        for cz in (-pod_h * 0.28, pod_h * 0.28):
                            mb.box_xform(rot_h @ Matrix.Translation((sgn * pod_w * 0.04, 2.55, cz)),
                                         (0.55, 0.35, 1.35), "MeshSilver")
                continue
            if sp == "skip":
                continue

            if sp == "armor":
                mb.box_xform(rot_o @ Matrix.Translation((0.0, -0.85, 0.0)),
                             (clear_w + 0.15, 0.55, OPEN_H + 0.15), "ArmorPlate")
            elif sp in ("mesh", "mesh_tl", "mesh_tr", "mesh_bl"):
                cut_m = {"mesh": "MeshCutFull", "mesh_tl": "MeshCutTL",
                         "mesh_tr": "MeshCutTR", "mesh_bl": "MeshCutBL"}[sp]
                mb.cutout_quad(rot_o, clear_w, OPEN_H, -0.58, cut_m)
            else:
                w_mat = {"glow_amber": "GlowAmber", "glow_soft": "GlowSoft",
                         "glow_white": "GlowWhite", "glow_crt": "GlowCRT"}.get(sp)
                if w_mat:
                    for wu in (-0.95, 0.95) if is_wide else (-0.45, 0.45):
                        mb.box_xform(rot_o @ Matrix.Translation((wu, -3.18, 0.35)),
                                     (1.22 if is_wide else 0.80, 0.28, 3.45), w_mat)
                elif lod_idx == 0:
                    for wu in (-0.95, 0.95) if is_wide else (-0.45, 0.45):
                        mb.box_xform(rot_o @ Matrix.Translation((wu, -3.22, 0.35)),
                                     (1.15 if is_wide else 0.75, 0.24, 3.35), "DarkRecess")
                if lod_idx == 0:
                    n_pan = len(panels)
                    pan_w = (clear_w - 0.5) / n_pan
                    for pi, pmat in enumerate(panels):
                        pu = -clear_w * 0.5 + 0.25 + (pi + 0.5) * pan_w
                        mb.box_xform(rot_o @ Matrix.Translation((pu, -0.78, -OPEN_H * 0.5 + 1.05)),
                                     (pan_w - 0.28, 0.38, 1.92), pmat)
                    mb.box_xform(rot_o @ Matrix.Translation((0.0, -0.72, -OPEN_H * 0.5 + 2.22)),
                                 (clear_w, 0.16, 0.16), "PierOlive")
                    if has_ac:
                        mb.box_xform(rot_o @ Matrix.Translation((ac_side * clear_w * 0.34, -2.55, -0.45)),
                                     (1.35, 0.75, 1.05), "HvacUnit")
                    if awn:
                        mb.box_xform(rot_o @ Matrix.Translation((0.0, -1.65, OPEN_H * 0.5 - 0.55))
                                     @ Matrix.Rotation(math.radians(-18), 4, "X"),
                                     (clear_w * 0.72, 1.75, 0.16), awn)
                    elif has_tarp:
                        mb.box_xform(rot_o @ Matrix.Translation((-clear_w * 0.25, -1.15, -OPEN_H * 0.5 + 1.45)),
                                     (1.45, 0.22, 1.35), "TarpCream")
                else:
                    # LOD1 single merged balcony wall bar!
                    mb.box_xform(rot_o @ Matrix.Translation((0.0, -0.78, -OPEN_H * 0.5 + 1.05)),
                                 (clear_w - 0.3, 0.38, 1.92), panels[0])

    return mb.finalize_object()


def main():
    objs = [build_lod(0), build_lod(1), build_lod(2)]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_cameras=False,
        export_lights=False,
    )
    shutil.rmtree(TEX_DIR, ignore_errors=True)
    print(f"[WetaExport] WROTE {OUT_GLB} ({OUT_GLB.stat().st_size} bytes)")


if __name__ == "__main__":
    main()

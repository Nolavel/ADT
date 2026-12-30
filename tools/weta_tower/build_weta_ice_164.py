"""Blender 4.0+: Export game-ready multi-LOD Weta Workshop 2016 tower for ice_164.

Rebuilt for proper ICE_INNER structural integration and repo shader contracts:
  - Y = -20.0 .. +35.0 m : Heavy reinforced concrete ice-breaker caissons, sea-ice
    fender collars, and angled steel transfer trusses (no street props on bare ice!).
  - Y = +35.0 .. +57.5 m : Elevated Transfer Podium & Promenade Plaza at exact
    WaySystem DECK_LEVEL (+37.5 m relative = 82.5 m world), flush with the 4 perimeter
    PLATE bridges & DOOR entries, with recessed glass lobby, corner diner, kiosk, and
    cantilevered SW Hover-Parking / Drop Bay ('P', real Blackrock car added in bake).
  - Y = +57.5 .. +282.0 m: 22-tier 12-sided Weta brutalist shaft with alpha-cutout
    expanded-metal diamond-mesh screens, lived-in balconies, copper/olive/timber cladding,
    and brass Twin-Hatch escape pod.
  - Y = +282.0 .. +300.0 m: Rooftop Hover-Parking Deck ('P' parking emblem + 3 stalls,
    open SE flight approach, airlock vestibule, HVAC, crown buttresses, mast beacon).

Materials match repo shaders cleanly (zero noisy patina PNGs):
  - WetaKit   -> overridden in Godot with res://assets/tres/doggerland_kit.tres
  - WetaNight -> overridden in Godot with res://assets/tres/doggerland_kit_night.tres
  - WetaGlass -> overridden in Godot with res://assets/tres/cabin_glass.tres
  - MeshCut*  -> 4 small 256x256 alpha-scissor diamond-mesh screens (packed in GLB)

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


# ── Procedural Diamond-Mesh Alpha-Cutout PNGs (packed into GLB) ─────────────

def make_diamond_mesh_img(name, torn_mode=None):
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
        cy_frac = (py / size) * n_y
        fy = cy_frac - math.floor(cy_frac)
        iy_cell = (math.floor(cy_frac) + 0.5) / n_y - 0.5
        border_y = (py < 3 or py >= size - 3)
        row = py * size
        for px in range(size):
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
                pixels[idx], pixels[idx + 1], pixels[idx + 2], pixels[idx + 3] = 0.78, 0.80, 0.77, 1.0
            elif d < 0.155:
                pixels[idx], pixels[idx + 1], pixels[idx + 2], pixels[idx + 3] = 0.34, 0.36, 0.35, 1.0

    img = bpy.data.images.new(name, width=size, height=size, alpha=True)
    img.pixels.foreach_set(pixels)
    img.filepath_raw = str(TEX_DIR / f"{name}.png")
    img.file_format = "PNG"
    img.save()
    return img


print("[WetaExport] Generating 4 diamond-mesh cutout PNGs...")
MESH_IMGS = {
    "mesh_full": make_diamond_mesh_img("mesh_full", None),
    "mesh_tl": make_diamond_mesh_img("mesh_tl", "tl"),
    "mesh_tr": make_diamond_mesh_img("mesh_tr", "tr"),
    "mesh_bl": make_diamond_mesh_img("mesh_bl", "bl"),
}


# ── Repo Shader Palette (linear RGB + alpha for doggerland_kit.gdshader) ────

def hex_rgba(hex_rgb, alpha=1.0):
    """bmesh BYTE_COLOR stores sRGB bytes; glTF exporter linearizes sRGB->linear once."""
    h = hex_rgb.lstrip("#")
    return (
        int(h[0:2], 16) / 255.0,
        int(h[2:4], 16) / 255.0,
        int(h[4:6], 16) / 255.0,
        alpha,
    )


# Tag table: material_key -> (export_surface_slot, sRGB_hex, alpha)
# Alpha < 1.0 drives doggerland_kit.gdshader emission: EMISSION = COLOR.rgb * (1-alpha) * 7.5
TAGS = {
    "FrameOlive":   ("WetaKit",   "5d6653", 1.00),
    "PierOlive":    ("WetaKit",   "545c4b", 1.00),
    "PilingConc":   ("WetaKit",   "4b5257", 1.00),
    "IceCollar":    ("WetaKit",   "293238", 1.00),
    "DarkRecess":   ("WetaKit",   "1c2226", 1.00),
    "ArmorPlate":   ("WetaKit",   "454c50", 1.00),
    "SteelBeam":    ("WetaKit",   "34424c", 1.00),
    "CopperPanel":  ("WetaKit",   "864a32", 1.00),
    "OlivePanel":   ("WetaKit",   "6c7460", 1.00),
    "HeroBrass":    ("WetaKit",   "8c7848", 1.00),
    "CrownDrum":    ("WetaKit",   "505752", 1.00),
    "DeckSteel":    ("WetaKit",   "384856", 1.00),  # WaySystem DeckBuilder.STEEL
    "DeckDark":     ("WetaKit",   "202d35", 1.00),  # WaySystem DeckBuilder.DARK
    "Timber":       ("WetaKit",   "7c5030", 1.00),
    "MeshSilver":   ("WetaKit",   "8b9499", 1.00),
    "AwningRust":   ("WetaKit",   "8e3f2d", 1.00),
    "AwningOchre":  ("WetaKit",   "9c7333", 1.00),
    "AwningTeal":   ("WetaKit",   "355c62", 1.00),
    "TarpCream":    ("WetaKit",   "9c9484", 1.00),
    "HvacUnit":     ("WetaKit",   "566166", 1.00),
    "MarkYellow":   ("WetaKit",   "edac45", 1.00),  # WaySystem DeckBuilder.MARK
    # Always-on emissive architectural fixtures (lobby interior, marquee, bollards, beacon)
    "LobbyWarm":    ("WetaKit",   "ffdca8", 0.86),
    "PadMark":      ("WetaKit",   "edac45", 0.84),
    "PadTeal":      ("WetaKit",   "8ce5df", 0.56),  # HoverShapes.ICE
    "BeaconRed":    ("WetaKit",   "ff3828", 0.25),
    # Night-only residential/office windows (controlled by city_lights via by_night=true)
    "GlowAmber":    ("WetaNight", "ffab4a", 0.58),
    "GlowSoft":     ("WetaNight", "e2a262", 0.72),
    "GlowWhite":    ("WetaNight", "e8eef0", 0.64),
    "GlowCRT":      ("WetaNight", "7ec6d6", 0.66),
    # Tinted transparent glass (overridden with cabin_glass.tres)
    "LobbyGlass":   ("WetaGlass", "182832", 1.00),
    # 4 diamond-mesh cutout surfaces
    "MeshCutFull":  ("MeshCutFull", "b4bab4", 1.00),
    "MeshCutTL":    ("MeshCutTL",   "b4bab4", 1.00),
    "MeshCutTR":    ("MeshCutTR",   "b4bab4", 1.00),
    "MeshCutBL":    ("MeshCutBL",   "b4bab4", 1.00),
}

AWNING_MATS = ["AwningRust", "AwningOchre", "AwningTeal"]


def make_paint_carrier(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.76
    bsdf.inputs["Metallic"].default_value = 0.10
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Paint"
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def make_cutout_mat(name, img):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.68
    bsdf.inputs["Roughness"].default_value = 0.42
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    m.blend_method = "CLIP"
    m.alpha_threshold = 0.45
    m.use_backface_culling = False
    return m


EXPORT_MATS = {
    "WetaKit":     make_paint_carrier("WetaKit"),
    "WetaNight":   make_paint_carrier("WetaNight"),
    "WetaGlass":   make_paint_carrier("WetaGlass"),
    "MeshCutFull": make_cutout_mat("MeshCutFull", MESH_IMGS["mesh_full"]),
    "MeshCutTL":   make_cutout_mat("MeshCutTL",   MESH_IMGS["mesh_tl"]),
    "MeshCutTR":   make_cutout_mat("MeshCutTR",   MESH_IMGS["mesh_tr"]),
    "MeshCutBL":   make_cutout_mat("MeshCutBL",   MESH_IMGS["mesh_bl"]),
}


# ── MeshBuilder grouped by export surface + Paint BYTE_COLOR ────────────────

class MeshBuilder:
    def __init__(self, name):
        self.name = name
        self.bms = {}

    def _slot_bm(self, slot_name):
        if slot_name not in self.bms:
            bm = bmesh.new()
            bm.loops.layers.uv.new("UVMap")
            bm.loops.layers.color.new("Paint")
            self.bms[slot_name] = bm
        return self.bms[slot_name]

    def _copy_tmp(self, tmp, tag, uv_scale=0.06, custom_uvs=None):
        slot_name, hex_col, alpha = TAGS[tag]
        rgba = hex_rgba(hex_col, alpha)
        bm = self._slot_bm(slot_name)
        uv_lay = bm.loops.layers.uv["UVMap"]
        col_lay = bm.loops.layers.color["Paint"]
        vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
        for f in tmp.faces:
            nf = bm.faces.new([vmap[v] for v in f.verts])
            n = f.normal
            for idx, loop in enumerate(nf.loops):
                loop[col_lay] = rgba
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

    def box(self, center, size, tag, rot=(0.0, 0.0, 0.0), bevel=0.0):
        m = (Matrix.Translation(Vector(center))
             @ Matrix.Rotation(rot[2], 4, "Z")
             @ Matrix.Rotation(rot[1], 4, "Y")
             @ Matrix.Rotation(rot[0], 4, "X"))
        self.box_xform(m, size, tag, bevel=bevel)

    def box_xform(self, xform, size, tag, bevel=0.0):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        bmesh.ops.transform(tmp, matrix=xform @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=tmp.verts)
        if bevel > 0.0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._copy_tmp(tmp, tag)

    def cyl(self, p0, p1, r, tag, segs=10, r2=None):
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
        self._copy_tmp(tmp, tag)

    def ring(self, center, axis, r_in, r_out, depth, tag, segs=16):
        ax = Vector(axis).normalized()
        q = ax.to_track_quat("Z", "X").to_matrix()
        c = Vector(center)
        slot_name, hex_col, alpha = TAGS[tag]
        rgba = hex_rgba(hex_col, alpha)
        bm = self._slot_bm(slot_name)
        uv_lay = bm.loops.layers.uv["UVMap"]
        col_lay = bm.loops.layers.color["Paint"]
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
                    lp[col_lay] = rgba

    def cutout_quad(self, xform, w, h, y_off, tag):
        slot_name, hex_col, alpha = TAGS[tag]
        rgba = hex_rgba(hex_col, alpha)
        bm = self._slot_bm(slot_name)
        uv_lay = bm.loops.layers.uv["UVMap"]
        col_lay = bm.loops.layers.color["Paint"]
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
            lp[col_lay] = rgba

    def prism_oct(self, pts_xy, z0, z1, tag, scale0=1.0, scale1=1.0):
        slot_name, hex_col, alpha = TAGS[tag]
        rgba = hex_rgba(hex_col, alpha)
        bm = self._slot_bm(slot_name)
        uv_lay = bm.loops.layers.uv["UVMap"]
        col_lay = bm.loops.layers.color["Paint"]
        v0 = [bm.verts.new((p[0] * scale0, p[1] * scale0, z0)) for p in pts_xy]
        v1 = [bm.verts.new((p[0] * scale1, p[1] * scale1, z1)) for p in pts_xy]
        f0 = bm.faces.new(list(reversed(v0)))
        f1 = bm.faces.new(v1)
        for cap_f in (f0, f1):
            for lp in cap_f.loops:
                lp[uv_lay].uv = (lp.vert.co.x * 0.05, lp.vert.co.y * 0.05)
                lp[col_lay] = rgba
        for i in range(len(pts_xy)):
            j = (i + 1) % len(pts_xy)
            f = bm.faces.new((v0[i], v0[j], v1[j], v1[i]))
            for lp in f.loops:
                lp[uv_lay].uv = ((lp.vert.co.x + lp.vert.co.y) * 0.05, lp.vert.co.z * 0.05)
                lp[col_lay] = rgba

    def parking_P(self, cx, cy, z_top, scale=1.0, tag="MarkYellow"):
        """Draw crisp upright 'P' parking stencil + frame ring/brackets."""
        s = scale
        # Vertical stem (left)
        self.box((cx - 1.35 * s, cy, z_top), (0.85 * s, 4.8 * s, 0.08), tag)
        # Top horizontal bar
        self.box((cx + 0.15 * s, cy + 2.00 * s, z_top), (2.4 * s, 0.80 * s, 0.08), tag)
        # Middle horizontal bar
        self.box((cx + 0.15 * s, cy + 0.05 * s, z_top), (2.4 * s, 0.80 * s, 0.08), tag)
        # Right loop upright bar + chamfered corners
        self.box((cx + 1.45 * s, cy + 1.02 * s, z_top), (0.82 * s, 1.85 * s, 0.08), tag)
        self.box((cx + 1.15 * s, cy + 1.72 * s, z_top), (0.70 * s, 0.70 * s, 0.08), tag,
                 rot=(0.0, 0.0, math.radians(45)))
        self.box((cx + 1.15 * s, cy + 0.32 * s, z_top), (0.70 * s, 0.70 * s, 0.08), tag,
                 rot=(0.0, 0.0, math.radians(45)))

    def finalize_object(self):
        merged = bmesh.new()
        merged_uv = merged.loops.layers.uv.new("UVMap")
        merged_col = merged.loops.layers.color.new("Paint")
        slot_list = list(self.bms.keys())
        for mat_idx, slot_name in enumerate(slot_list):
            sub = self.bms[slot_name]
            bmesh.ops.recalc_face_normals(sub, faces=sub.faces)
            sub_uv = sub.loops.layers.uv["UVMap"]
            sub_col = sub.loops.layers.color["Paint"]
            vmap = {v: merged.verts.new(v.co) for v in sub.verts}
            for f in sub.faces:
                nf = merged.faces.new([vmap[v] for v in f.verts])
                nf.material_index = mat_idx
                for lp_s, lp_d in zip(f.loops, nf.loops):
                    lp_d[merged_uv].uv = lp_s[sub_uv].uv
                    lp_d[merged_col] = lp_s[sub_col]
            sub.free()
        me = bpy.data.meshes.new(self.name)
        merged.to_mesh(me)
        merged.free()
        if "Paint" in me.color_attributes:
            me.color_attributes.active_color = me.color_attributes["Paint"]
            me.color_attributes.render_color_index = 0
        for slot_name in slot_list:
            me.materials.append(EXPORT_MATS[slot_name])
        me.calc_loop_triangles()
        tris = len(me.loop_triangles)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        print(f"[WetaExport] {self.name}: {tris} tris, {len(slot_list)} surfaces ({slot_list})")
        return ob


# ── Structural Layout Constants ─────────────────────────────────────────────
# ICE_INNER ground ice = 0.0 m (45 m world). WaySystem DECK_LEVEL = +37.5 m (82.5 m world).
DECK_Z = 37.5
PODIUM_TOP_Z = 57.5
CROWN_Z0 = 282.0
N_TIERS = 22
TIER_H = (CROWN_Z0 - PODIUM_TOP_Z) / N_TIERS  # 10.2045 m
SLAB_H = 1.65
OPEN_H = TIER_H - SLAB_H

R_OCT = 26.8
ANG = 22.5 * math.pi / 180.0
C_OCT = R_OCT * math.cos(ANG)
S_OCT = R_OCT * math.sin(ANG)

OCT_PTS = [
    (0.0, -C_OCT), (S_OCT, -C_OCT), (C_OCT, -S_OCT),
    (C_OCT, 0.0), (C_OCT, S_OCT), (S_OCT, C_OCT),
    (0.0, C_OCT), (-S_OCT, C_OCT), (-C_OCT, S_OCT),
    (-C_OCT, 0.0), (-C_OCT, -S_OCT), (-S_OCT, -C_OCT),
]
OCT_PTS.reverse()

PIERS = []
BAYS = []
for i in range(12):
    a = Vector(OCT_PTS[i])
    b = Vector(OCT_PTS[(i + 1) % 12])
    edge = (b - a).normalized()
    nrm = Vector((edge.y, -edge.x)).normalized()
    BAYS.append((a, b, (b - a).length > 13.0, edge, nrm))
    a_prev = Vector(OCT_PTS[(i - 1) % 12])
    e_prev = (a - a_prev).normalized()
    n_prev = Vector((e_prev.y, -e_prev.x)).normalized()
    n_bis = (nrm + n_prev).normalized()
    is_corner = a.length > 26.0
    # The ones at the corners stand 0.3 m further in: their feet were in the way on the bridges round the podium (check_ways_cli.gd).
    PIERS.append((a * (1.0 - 0.3 / R_OCT) if is_corner else a, n_bis, is_corner))


def face_frame(p0, p1, z_c):
    edge = (p1 - p0).normalized()
    out_n = Vector((edge.y, -edge.x)).normalized()
    mid = (p0 + p1) * 0.5
    m = Matrix((
        (edge.x, out_n.x, 0.0, mid.x),
        (edge.y, out_n.y, 0.0, mid.y),
        (0.0,    0.0,     1.0, z_c),
        (0.0,    0.0,     0.0, 1.0),
    ))
    return m, (p1 - p0).length


def build_bay_layout():
    rng = random.Random(201607)
    layout = {}
    for t in range(N_TIERS):
        for b_idx in range(12):
            if b_idx == 1 and t in (10, 11):
                layout[(t, b_idx)] = ("hero_hatch" if t == 10 else "skip",
                                      ["HeroBrass"], False, False, None, 1)
                continue
            r = rng.random()
            if (b_idx + t * 3) % 11 == 0 and t >= 2:
                sp = rng.choice(["mesh", "mesh", "mesh_tl", "mesh_tr", "mesh_bl"])
            elif r < 0.06 and t >= 2:
                sp = "armor"
            elif r < 0.13:
                sp = "glow_amber"
            elif r < 0.25:
                sp = "glow_soft"
            elif r < 0.285:
                sp = "glow_white"
            elif r < 0.305:
                sp = "glow_crt"
            else:
                sp = "open"

            c_type = rng.random()
            if c_type < 0.36:
                panels = ["CopperPanel", "CopperPanel"]
            elif c_type < 0.58:
                panels = ["OlivePanel", "OlivePanel"]
            elif c_type < 0.72:
                panels = ["ArmorPlate", "CopperPanel"]
            elif c_type < 0.84:
                panels = ["Timber", "OlivePanel"]
            elif c_type < 0.93:
                panels = ["CopperPanel", "ArmorPlate"]
            else:
                panels = ["ArmorPlate", "ArmorPlate"]
            if rng.random() < 0.24:
                panels = panels + [rng.choice(["OlivePanel", "CopperPanel", "Timber"])]
            has_ac = rng.random() < 0.42
            has_tarp = (not has_ac) and rng.random() < 0.22
            awn = rng.choice(AWNING_MATS) if rng.random() < 0.12 else None
            layout[(t, b_idx)] = (sp, panels, has_ac, has_tarp, awn, 1 if rng.random() < 0.5 else -1)
    return layout


LAYOUT = build_bay_layout()


def build_lod(lod_idx):
    mb = MeshBuilder(f"weta_ice_164_LOD{lod_idx}")

    # ── 1. Ice-Breaker Foundation & Pilings (-20.0 .. +35.0 m) ──────────────
    # Zero inhabited props on bare ice! Massive chamfered concrete caissons + steel trusses
    # rising out of frozen sea to carry the +37.5 m WaySystem Transfer Podium.
    mb.box((0.0, 0.0, 7.5), (14.5, 14.5, 55.0), "PilingConc")
    mb.box((0.0, 0.0, 0.5), (17.0, 17.0, 5.5), "IceCollar")

    corner_pilings = [(-20.5, -20.5), (20.5, -20.5), (-20.5, 20.5), (20.5, 20.5)]
    for px, py in corner_pilings:
        mb.box((px, py, 7.5), (9.4, 9.4, 55.0), "PilingConc", bevel=0.35 if lod_idx == 0 else 0.0)
        # Ice-breaker collar at frozen sea waterline (Y = -1.5 .. +4.5 m)
        mb.box((px, py, 1.5), (11.6, 11.6, 6.0), "IceCollar")
        if lod_idx <= 1:
            mb.box((px, py, 4.9), (10.6, 10.6, 1.1), "ArmorPlate")
            # Capital corbel flaring under Transfer Podium slab
            mb.box((px, py, 33.4), (11.4, 11.4, 3.2), "PilingConc")
            # Structural diagonal steel brace back to central caisson
            mb.cyl((px * 0.85, py * 0.85, 21.0), (px * 0.25, py * 0.25, 34.0), 0.72, "SteelBeam", segs=8)
            mb.cyl((px * 0.90, py * 0.90, 8.0), (px * 0.90, py * 0.90, 32.0), 0.45, "SteelBeam", segs=6)
    if lod_idx <= 1:
        # Cross tie-beams connecting the 4 caissons above ice (+18 m and +29 m)
        for z_tie in (18.0, 29.0):
            for sgn in (-1.0, 1.0):
                mb.box((0.0, sgn * 20.5, z_tie), (32.0, 1.8, 2.2), "SteelBeam")
                mb.box((sgn * 20.5, 0.0, z_tie), (1.8, 32.0, 2.2), "SteelBeam")

    # ── 2. Elevated Transfer Podium Slab (+35.0 .. +37.5 m = DECK_LEVEL) ────
    # Flush with WaySystem perimeter PLATE walkways (+-27.95 m, Y = +37.47 m)!
    mb.box((0.0, 0.0, DECK_Z - 1.25), (55.8, 55.8, 2.5), "DeckDark")
    mb.box((0.0, 0.0, DECK_Z - 0.12), (55.8, 55.8, 0.24), "DeckSteel")
    if lod_idx <= 1:
        # Chamfered under-skirt fascia around Transfer Podium perimeter
        for sgn in (-1.0, 1.0):
            mb.box((0.0, sgn * 27.5, DECK_Z - 1.5), (54.0, 1.1, 2.8), "ArmorPlate")
            mb.box((sgn * 27.5, 0.0, DECK_Z - 1.5), (1.1, 54.0, 2.8), "ArmorPlate")

    # Cantilevered SW Hover-Parking & Drop Bay ('P') flush with Transfer Deck (+37.5 m)
    # Positioned at X = -21.5, Z_godot = +36.0 (Blender Y = -36.0), clear of South PLATE!
    mb.box((-21.5, -36.0, DECK_Z - 0.55), (14.2, 8.6, 1.10), "DeckSteel")
    mb.box((-21.5, -40.0, DECK_Z + 0.03), (13.4, 0.35, 0.08), "MarkYellow")
    mb.box((-21.5, -32.0, DECK_Z + 0.03), (13.4, 0.35, 0.08), "MarkYellow")
    mb.box((-28.4, -36.0, DECK_Z + 0.03), (0.35, 8.0, 0.08), "MarkYellow")
    if lod_idx <= 1:
        # Crisp 'P' parking stencil on elevated drop bay (NO 'H'!)
        mb.parking_P(-24.8, -36.0, DECK_Z + 0.03, scale=0.58, tag="MarkYellow")
        # Structural steel cantilever trusses anchored under SW caisson piling!
        for bx in (-26.5, -21.5, -16.5):
            mb.cyl((bx, -23.0, DECK_Z - 7.5), (bx, -39.2, DECK_Z - 0.9), 0.48, "SteelBeam", segs=8)
            mb.box((bx, -35.5, DECK_Z - 1.25), (0.65, 7.6, 0.70), "SteelBeam")
        # Hover-docking bollards with PadTeal indicator
        for bx in (-27.8, -15.2):
            mb.box((bx, -39.4, DECK_Z + 0.75), (0.55, 0.55, 1.5), "ArmorPlate")
            mb.box((bx, -39.4, DECK_Z + 1.45), (0.42, 0.42, 0.25), "PadTeal")

    # ── 3. Inner Shaft Core (+37.5 .. +282.0 m) & 12 Outer Piers ────────────
    mb.prism_oct(OCT_PTS, DECK_Z, PODIUM_TOP_Z, "DarkRecess", scale0=0.88, scale1=0.88)
    mb.prism_oct(OCT_PTS, PODIUM_TOP_Z, CROWN_Z0, "DarkRecess", scale0=0.857, scale1=0.857)
    mb.prism_oct(OCT_PTS, PODIUM_TOP_Z - 0.6, PODIUM_TOP_Z + 0.6, "FrameOlive", scale0=1.01, scale1=1.01)

    for pt, nb, is_corner in PIERS:
        t_dir = Vector((-nb.y, nb.x, 0.0))
        n_dir = Vector((nb.x, nb.y, 0.0))
        h_pier = CROWN_Z0 - DECK_Z
        rot_p = Matrix((
            (t_dir.x, n_dir.x, 0.0, pt.x),
            (t_dir.y, n_dir.y, 0.0, pt.y),
            (0.0, 0.0, 1.0, DECK_Z + h_pier * 0.5),
            (0.0, 0.0, 0.0, 1.0),
        ))
        w = 2.75 if is_corner else 2.55
        mb.box_xform(rot_p @ Matrix.Translation((0.0, -1.7, 0.0)), (w, 3.4, h_pier), "PierOlive")
        if lod_idx == 0:
            for fu in (-w * 0.26, w * 0.26):
                mb.box_xform(rot_p @ Matrix.Translation((fu, 0.14, 0.0)), (w * 0.20, 0.38, h_pier), "FrameOlive")
            # Podium pier plinth collars on Transfer Deck (+37.5 .. +40.8 m)
            rot_foot = Matrix((
                (t_dir.x, n_dir.x, 0.0, pt.x),
                (t_dir.y, n_dir.y, 0.0, pt.y),
                (0.0, 0.0, 1.0, DECK_Z + 1.65),
                (0.0, 0.0, 0.0, 1.0),
            ))
            mb.box_xform(rot_foot @ Matrix.Translation((0.0, -1.4, 0.0)), (3.3, 3.8, 3.3), "ArmorPlate")
            mb.box_xform(rot_foot @ Matrix.Translation((0.0, -1.4, 1.8)), (3.0, 3.5, 0.48), "HeroBrass")
    if lod_idx == 0:
        for idx_p in (4, 8, 10):
            pt, nb, _ = PIERS[idx_p]
            px, py = pt.x - nb.x * 2.4, pt.y - nb.y * 2.4
            mb.cyl((px, py, PODIUM_TOP_Z), (px, py, CROWN_Z0 - 2.0), 0.36, "HvacUnit", segs=8)

    # ── 4. Podium Promenade Lobby, Diner, Kiosk & 4 WaySystem Doors (Y=+37.5m) ─
    # Bay 1 (X=+7.9, South +Z): Main Recessed Entrance Lobby + Marquee Canopy
    mb.box((7.9, -23.55, DECK_Z + 4.0), (12.4, 0.45, 7.2), "LobbyWarm")
    if lod_idx <= 1:
        mb.box((7.9, -23.85, DECK_Z + 4.0), (12.8, 0.25, 7.4), "LobbyGlass")
        for mx in (2.2, 4.8, 11.0, 13.6):
            mb.box((mx, -24.02, DECK_Z + 4.0), (0.36, 0.45, 7.4), "ArmorPlate")
        mb.box((7.9, -24.02, DECK_Z + 5.6), (12.8, 0.42, 0.36), "ArmorPlate")
        mb.box((7.9, -24.00, DECK_Z + 2.8), (4.4, 0.9, 5.2), "DarkRecess")
        mb.box((7.9, -24.15, DECK_Z + 2.7), (3.6, 0.35, 4.6), "LobbyWarm")
        mb.box((7.9, -24.35, DECK_Z + 2.7), (0.28, 0.45, 4.8), "ArmorPlate")
        mb.box((7.9, -24.35, DECK_Z + 5.4), (5.4, 1.4, 0.55), "HeroBrass")
        mb.box((5.6, -24.25, DECK_Z + 2.7), (0.48, 1.2, 5.0), "ArmorPlate")
        mb.box((10.2, -24.25, DECK_Z + 2.7), (0.48, 1.2, 5.0), "ArmorPlate")

    # Bay 0 (X=-7.9, South +Z): Corner Diner + Rust Awning
    mb.box((-7.9, -23.55, DECK_Z + 3.8), (12.2, 0.45, 6.6), "LobbyWarm")
    if lod_idx <= 1:
        mb.box((-7.9, -23.85, DECK_Z + 3.8), (12.6, 0.25, 6.8), "LobbyGlass")
        for mx in (-13.6, -10.8, -7.9, -5.0, -2.2):
            mb.box((mx, -24.02, DECK_Z + 3.8), (0.34, 0.42, 6.8), "ArmorPlate")
        mb.box((-7.9, -24.02, DECK_Z + 4.8), (12.6, 0.40, 0.32), "ArmorPlate")
        mb.box((-7.9, -25.4, DECK_Z + 6.9), (12.6, 3.8, 0.32), "AwningRust", rot=(math.radians(-14), 0.0, 0.0))

    # Mezzanine windows (DECK_Z + 13.8 m) & Entrance Marquee Canopy (DECK_Z + 7.6 m)
    for mu in (-10.6, -5.2, 5.2, 10.6):
        mb.box((mu, -23.55, DECK_Z + 13.8), (4.4, 0.4, 4.6), "LobbyWarm" if mu < 0 else "GlowSoft")
        if lod_idx == 0:
            mb.box((mu - 2.3, -23.75, DECK_Z + 13.8), (0.35, 0.45, 4.8), "ArmorPlate")
    mb.box((7.9, -26.4, DECK_Z + 7.6), (14.4, 6.2, 1.15), "FrameOlive")
    if lod_idx <= 1:
        mb.box((7.9, -29.55, DECK_Z + 7.7), (7.6, 0.45, 0.72), "PadMark")
        mb.box((7.9, -29.35, DECK_Z + 7.7), (8.2, 0.35, 1.05), "ArmorPlate")
    if lod_idx == 0:
        mb.box((7.9, -26.4, DECK_Z + 8.2), (13.4, 5.4, 0.35), "ArmorPlate")
        for sx in (3.0, 7.9, 12.8):
            mb.cyl((sx, -23.8, DECK_Z + 10.6), (sx, -28.8, DECK_Z + 7.9), 0.20, "MeshSilver", segs=6)
        for lx in (4.5, 7.9, 11.3):
            mb.box((lx, -26.4, DECK_Z + 6.96), (2.6, 2.4, 0.16), "LobbyWarm")

    # Side & North Arcade Doors matching WaySystem DOORs at +-28 m, Y=+37.5 m!
    for b_idx, (p0, p1, _, _, _) in enumerate(BAYS):
        if b_idx in (0, 1):
            continue
        rot_g, L = face_frame(p0, p1, DECK_Z + 4.0)
        rot_m, _ = face_frame(p0, p1, DECK_Z + 13.6)
        clear_w = L - 2.65
        if b_idx in (2, 11):
            mb.box_xform(rot_g @ Matrix.Translation((0.0, 3.35, 0.0)), (clear_w * 0.86, 0.4, 6.2), "LobbyWarm")
            if lod_idx <= 1:
                mb.box_xform(rot_g @ Matrix.Translation((0.0, 3.10, 0.0)), (clear_w * 0.88, 0.22, 6.3), "LobbyGlass")
                for mu in (-clear_w * 0.28, 0.0, clear_w * 0.28):
                    mb.box_xform(rot_g @ Matrix.Translation((mu, 3.00, 0.0)), (0.34, 0.42, 6.4), "ArmorPlate")
                mb.box_xform(rot_g @ Matrix.Translation((0.0, 1.80, 2.8)), (clear_w * 0.92, 3.0, 0.35),
                             "AwningOchre" if b_idx == 11 else "AwningTeal")
        elif b_idx in (4, 7, 10) and lod_idx <= 1:
            # Cardinal face doors meeting North/East/West WaySystem bridges at (0, +-28) and (+-28, 0)
            mb.box_xform(rot_g @ Matrix.Translation((0.0, 2.60, -0.5)), (3.8, 0.6, 4.8), "DarkRecess")
            mb.box_xform(rot_g @ Matrix.Translation((0.0, 2.75, -0.5)), (3.0, 0.3, 4.2), "LobbyWarm")
            mb.box_xform(rot_g @ Matrix.Translation((0.0, 1.80, 2.2)), (5.2, 2.4, 0.35), "ArmorPlate")
        elif lod_idx <= 1:
            is_shop = (b_idx in (3, 9))
            mb.box_xform(rot_g @ Matrix.Translation((0.0, 3.20, 0.0)), (clear_w * 0.88, 0.45, 6.0),
                         "GlowSoft" if is_shop else "ArmorPlate")
        if lod_idx <= 1 and b_idx in (2, 5, 8, 11):
            mb.box_xform(rot_m @ Matrix.Translation((0.0, 3.35, 0.0)), (clear_w * 0.82, 0.35, 4.4), "GlowSoft")

    # Podium Kiosk, Benches & Deck Bollards on elevated Transfer Promenade (Y = +37.5 m)
    if lod_idx <= 1:
        mb.box((-15.0, -25.6, DECK_Z + 1.3), (4.6, 2.6, 2.6), "Timber")
        mb.box((-15.0, -27.0, DECK_Z + 1.5), (3.8, 0.35, 1.3), "LobbyWarm")
        mb.box((-15.0, -26.2, DECK_Z + 2.75), (5.4, 3.4, 0.28), "AwningRust", rot=(math.radians(-12), 0.0, 0.0))
    if lod_idx == 0:
        for bx in (5.2, 10.6):
            mb.box((bx, -26.5, DECK_Z + 0.35), (2.4, 0.8, 0.65), "Timber")
        for lx in (-18.0, -10.5, -4.5, 4.5, 10.5, 18.0):
            mb.cyl((lx, -27.2, DECK_Z), (lx, -27.2, DECK_Z + 3.2), 0.14, "ArmorPlate", segs=6)
            mb.box((lx, -27.2, DECK_Z + 3.35), (0.50, 0.50, 0.48), "LobbyWarm")

    # ── 5. Rooftop Hover-Parking Deck ('P') & Crown Buttresses (+282..+300 m) ─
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

    # Rooftop elevator airlock vestibule (CabinGlass over warm LobbyWarm hall)
    mb.box((-6.5, -2.5, 287.2), (10.5, 5.2, 5.4), "ArmorPlate")
    mb.box((-6.5, -5.0, 287.0), (8.6, 0.35, 3.6), "LobbyWarm")
    if lod_idx <= 1:
        mb.box((-6.5, -5.25, 287.0), (8.8, 0.18, 3.7), "LobbyGlass")
        for mx in (-9.0, -6.5, -4.0):
            mb.box((mx, -5.38, 287.0), (0.28, 0.38, 3.8), "ArmorPlate")
        mb.box((-6.5, -6.4, 289.3), (10.8, 2.8, 0.35), "AwningRust", rot=(math.radians(-12), 0.0, 0.0))

    # Rooftop deck floor slab (+282.2 .. +284.2 m)
    mb.prism_oct(OCT_PTS, 282.2, 284.2, "DeckSteel", scale0=0.90, scale1=0.90)

    # Main 'P' Hover-Parking Pad + Directional Chevrons + 3 Stalls (NO 'H'!)
    pad_c = Vector((3.5, -9.5, 284.26))
    if lod_idx <= 1:
        mb.ring(pad_c, (0, 0, 1), 6.2, 7.0, 0.10, "MarkYellow", segs=16 if lod_idx == 0 else 10)
        # Bold crisp 'P' parking emblem centered on landing pad!
        mb.parking_P(pad_c.x, pad_c.y, 284.28, scale=1.05, tag="MarkYellow")
        # Approach chevrons along SE flight corridor -> 'P'
        for ch_off in (8.6, 10.2):
            cx, cy = pad_c.x + ch_off * 0.65, pad_c.y - ch_off * 0.65
            mb.box((cx - 0.55, cy + 0.15, 284.28), (1.35, 0.36, 0.08), "MarkYellow", rot=(0, 0, math.radians(-12)))
            mb.box((cx + 0.15, cy - 0.55, 284.28), (0.36, 1.35, 0.08), "MarkYellow", rot=(0, 0, math.radians(-78)))
        for k in range(8):
            ang = k * math.tau / 8.0
            mb.box((pad_c.x + math.cos(ang) * 7.4, pad_c.y + math.sin(ang) * 7.4, 284.35),
                   (0.65, 0.65, 0.25), "PadTeal")
        # 3 Hover-Parking Stalls on East apron (real Blackrock cars added in Godot bake!)
        for sx, sy in [(13.5, 3.8), (13.5, 9.6), (13.5, 15.4)]:
            mb.box((sx, sy, 284.26), (6.4, 3.4, 0.12), "DeckDark")
            mb.box((sx, sy - 1.9, 284.31), (6.4, 0.28, 0.08), "MarkYellow")
            mb.box((sx, sy + 1.9, 284.31), (6.4, 0.28, 0.08), "MarkYellow")
            if lod_idx == 0:
                mb.box((sx - 2.9, sy, 284.48), (0.45, 2.8, 0.32), "HeroBrass")
                mb.box((sx - 3.6, sy + 1.1, 285.10), (0.55, 0.55, 1.65), "HvacUnit")
                mb.box((sx - 3.6, sy + 1.1, 286.02), (0.42, 0.42, 0.25), "PadTeal")
    if lod_idx == 0:
        for hx, hy in [(-15.5, -9.5), (-15.5, -14.5)]:
            mb.box((hx, hy, 285.6), (4.2, 3.6, 2.8), "HvacUnit")
            mb.ring((hx, hy, 287.1), (0, 0, 1), 0.7, 1.25, 0.35, "DarkRecess", segs=10)
        mb.box((1.5, -1.5, 284.85), (2.2, 1.4, 1.2), "Timber")
        mb.box((3.8, -1.8, 284.72), (1.4, 1.2, 0.95), "HeroBrass")

    # Approach threshold curb + perimeter safety beam
    for b_idx in (0, 1, 2):
        p0, p1, *_ = BAYS[b_idx]
        rot_b, L = face_frame(p0, p1, 284.9)
        mb.box_xform(rot_b @ Matrix.Translation((0.0, -0.7, 0.0)), (L - 1.5, 0.9, 1.2), "ArmorPlate")
        mb.box_xform(rot_b @ Matrix.Translation((0.0, -0.7, 0.70)), (L - 2.5, 0.35, 0.22), "PadMark")
    if lod_idx <= 1:
        for b_idx in range(3, 11):
            p0, p1, *_ = BAYS[b_idx]
            rot_b, L = face_frame(p0, p1, 285.5)
            mb.box_xform(rot_b @ Matrix.Translation((0.0, -0.8, 0.0)), (L - 2.2, 0.35, 0.35), "FrameOlive")

    # 12 Crown Buttress Ribs (piers 1 & 2 open for SE hover flight approach)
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
            mb.box_xform(rot_p @ Matrix.Translation((0.0, -0.9, 6.7)), (1.8, 1.8, 0.6), "MarkYellow")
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

    # ── 6. Shaft Tiers 0..21 (+57.5 .. +282.0 m) ──────────────────────────────
    if lod_idx == 2:
        for t in range(1, N_TIERS):
            z_g = PODIUM_TOP_Z + t * TIER_H + SLAB_H * 0.5
            mb.prism_oct(OCT_PTS, z_g - SLAB_H * 0.5, z_g + SLAB_H * 0.5, "FrameOlive", scale0=1.0, scale1=1.0)
        for (t, b_idx), (sp, panels, _, _, _, _) in LAYOUT.items():
            p0, p1, is_wide, _, _ = BAYS[b_idx]
            z_open = PODIUM_TOP_Z + t * TIER_H + SLAB_H + OPEN_H * 0.5
            rot_o, L = face_frame(p0, p1, z_open)
            clear_w = L - 2.65
            if sp == "hero_hatch":
                rot_h, _ = face_frame(p0, p1, z_open + TIER_H * 0.45)
                mb.box_xform(rot_h @ Matrix.Translation((0.0, -0.35, 0.0)), (clear_w * 0.96, 2.5, TIER_H * 1.48), "HeroBrass")
            elif sp in ("glow_amber", "glow_soft", "glow_white", "glow_crt"):
                w_mat = {"glow_amber": "GlowAmber", "glow_soft": "GlowSoft",
                         "glow_white": "GlowWhite", "glow_crt": "GlowCRT"}[sp]
                mb.box_xform(rot_o @ Matrix.Translation((0.0, 3.15, 0.35)), (clear_w * 0.42, 0.35, 3.4), w_mat)
            elif sp == "armor":
                mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.65, 0.0)), (clear_w + 0.15, 0.55, OPEN_H + 0.15), "ArmorPlate")
            elif sp in ("mesh", "mesh_tl", "mesh_tr", "mesh_bl"):
                mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.55, 0.0)), (clear_w, 0.25, OPEN_H), "ArmorPlate")
            else:
                mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.55, -OPEN_H * 0.5 + 1.05)), (clear_w - 0.3, 0.38, 1.92), panels[0])
        return mb.finalize_object()

    # LOD0 & LOD1 detailed shaft tiers
    for t in range(N_TIERS):
        z_girder = PODIUM_TOP_Z + t * TIER_H + SLAB_H * 0.5
        z_open = PODIUM_TOP_Z + t * TIER_H + SLAB_H + OPEN_H * 0.5
        if t > 0:
            mb.prism_oct(OCT_PTS, z_girder - SLAB_H * 0.5, z_girder + SLAB_H * 0.5, "FrameOlive", scale0=1.0, scale1=1.0)
        for b_idx, (p0, p1, is_wide, _, _) in enumerate(BAYS):
            rot_g, L = face_frame(p0, p1, z_girder)
            rot_o, _ = face_frame(p0, p1, z_open)
            clear_w = L - 2.65
            sp, panels, has_ac, has_tarp, awn, ac_side = LAYOUT[(t, b_idx)]

            if t > 0 and lod_idx == 0:
                for rz in (-0.36, 0.0, 0.36):
                    mb.box_xform(rot_g @ Matrix.Translation((0.0, -0.05, rz)), (clear_w + 0.35, 0.45, 0.24), "FrameOlive")
                mb.box_xform(rot_g @ Matrix.Translation((-clear_w * 0.28, 0.02, 0.0)), (0.30, 0.52, SLAB_H - 0.1), "ArmorPlate")
                mb.box_xform(rot_g @ Matrix.Translation((clear_w * 0.28, 0.02, 0.0)), (0.30, 0.52, SLAB_H - 0.1), "ArmorPlate")

            if sp not in ("armor", "skip"):
                rot_s, _ = face_frame(p0, p1, PODIUM_TOP_Z + t * TIER_H + SLAB_H)
                mb.box_xform(rot_s @ Matrix.Translation((0.0, 1.35, -0.55)), (L - 0.6, 2.2, 0.55), "DeckSteel")

            if sp == "hero_hatch":
                pod_w = clear_w * 0.96
                pod_h = TIER_H * 1.48
                rot_h, _ = face_frame(p0, p1, z_open + TIER_H * 0.45)
                mb.box_xform(rot_h @ Matrix.Translation((0.0, -0.35, 0.0)), (pod_w, 2.2, pod_h), "HeroBrass")
                for sgn in (-1, 1):
                    hx = sgn * (pod_w * 0.24)
                    mb.box_xform(rot_h @ Matrix.Translation((hx, -1.25, 0.0)), (pod_w * 0.44, 0.85, pod_h * 0.86), "HeroBrass")
                    if lod_idx == 0:
                        for lz in (-pod_h * 0.24, 0.0, pod_h * 0.24):
                            mb.box_xform(rot_h @ Matrix.Translation((hx, -1.68, lz)), (pod_w * 0.34, 0.28, 0.62), "DarkRecess")
                        for cz in (-pod_h * 0.28, pod_h * 0.28):
                            mb.box_xform(rot_h @ Matrix.Translation((sgn * pod_w * 0.04, -1.75, cz)),
                                         (0.55, 0.35, 1.35), "MeshSilver")
                continue
            if sp == "skip":
                continue

            if sp == "armor":
                mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.65, 0.0)),
                             (clear_w + 0.15, 0.55, OPEN_H + 0.15), "ArmorPlate")
            elif sp in ("mesh", "mesh_tl", "mesh_tr", "mesh_bl"):
                cut_m = {"mesh": "MeshCutFull", "mesh_tl": "MeshCutTL",
                         "mesh_tr": "MeshCutTR", "mesh_bl": "MeshCutBL"}[sp]
                mb.cutout_quad(rot_o, clear_w, OPEN_H, 0.55, cut_m)
            else:
                w_mat = {"glow_amber": "GlowAmber", "glow_soft": "GlowSoft",
                         "glow_white": "GlowWhite", "glow_crt": "GlowCRT"}.get(sp)
                if w_mat:
                    for wu in (-0.95, 0.95) if is_wide else (-0.45, 0.45):
                        mb.box_xform(rot_o @ Matrix.Translation((wu, 3.15, 0.35)),
                                     (1.22 if is_wide else 0.80, 0.28, 3.45), w_mat)
                elif lod_idx == 0:
                    for wu in (-0.95, 0.95) if is_wide else (-0.45, 0.45):
                        mb.box_xform(rot_o @ Matrix.Translation((wu, 3.20, 0.35)),
                                     (1.15 if is_wide else 0.75, 0.24, 3.35), "DarkRecess")
                if lod_idx == 0:
                    n_pan = len(panels)
                    pan_w = (clear_w - 0.5) / n_pan
                    for pi, pmat in enumerate(panels):
                        pu = -clear_w * 0.5 + 0.25 + (pi + 0.5) * pan_w
                        mb.box_xform(rot_o @ Matrix.Translation((pu, 0.55, -OPEN_H * 0.5 + 1.05)),
                                     (pan_w - 0.28, 0.38, 1.92), pmat)
                    mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.52, -OPEN_H * 0.5 + 2.22)),
                                 (clear_w, 0.16, 0.16), "PierOlive")
                    if has_ac:
                        mb.box_xform(rot_o @ Matrix.Translation((ac_side * clear_w * 0.34, 2.45, -0.45)),
                                     (1.35, 0.75, 1.05), "HvacUnit")
                    if awn:
                        mb.box_xform(rot_o @ Matrix.Translation((0.0, -0.35, OPEN_H * 0.5 - 0.55))
                                     @ Matrix.Rotation(math.radians(-18), 4, "X"),
                                     (clear_w * 0.72, 1.75, 0.16), awn)
                    elif has_tarp:
                        mb.box_xform(rot_o @ Matrix.Translation((-clear_w * 0.25, 0.72, -OPEN_H * 0.5 + 1.45)),
                                     (1.45, 0.22, 1.35), "TarpCream")
                else:
                    mb.box_xform(rot_o @ Matrix.Translation((0.0, 0.55, -OPEN_H * 0.5 + 1.05)),
                                 (clear_w - 0.3, 0.38, 1.92), panels[0])

    return mb.finalize_object()


def main():
    objs = [build_lod(0), build_lod(1), build_lod(2)]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)

    options = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    extra = {"export_vertex_color": "ACTIVE"} if "export_vertex_color" in options else {}
    bpy.ops.export_scene.gltf(
        **extra,
        filepath=str(OUT_GLB),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_attributes=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_cameras=False,
        export_lights=False,
    )
    shutil.rmtree(TEX_DIR, ignore_errors=True)
    print(f"[WetaExport] WROTE {OUT_GLB} ({OUT_GLB.stat().st_size} bytes)")


if __name__ == "__main__":
    main()

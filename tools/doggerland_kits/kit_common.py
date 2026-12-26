"""Shared bpy geometry, UV, bevel, vertex-paint, and LOD helpers for Lower Doggerland kits.

Authoring convention:
  Positions and sizes passed into helper functions are in Godot local metres:
    +X = active street facade outward
    +Y = up (base Y = 0.0)
    +Z = along street facade
  Converted cleanly to Blender Z-up via to_b(x, y, z) = (x, -z, y) so glTF export
  (+Y up) lands identically in Godot without extra rotations.
"""
import math
from contextlib import contextmanager
import bpy
import bmesh
from mathutils import Matrix, Vector

# Shared muted industrial palette (sRGB hex, matching docs/3D_ART_BIBLE.md §7).
PALETTE = {
    "concrete":       ("5e666b", 1.00),
    "concrete_dark":  ("3b4247", 1.00),
    "concrete_worn":  ("4f565b", 1.00),
    "concrete_patch": ("6b706d", 1.00),
    "rust":           ("864a32", 1.00),
    "rust_dark":      ("522d20", 1.00),
    "steel":          ("34424c", 1.00),
    "steel_light":    ("566670", 1.00),
    "tarp_ochre":     ("8c7442", 1.00),
    "tarp_tin":       ("63483b", 1.00),
    "teal_trim":      ("336364", 1.00),
    "hazard_yel":     ("cca342", 1.00),
    "win_dark":       ("12191f", 1.00),
    # The great gallery (build_gallery.py): stone, inlays, what grows there.
    "basalt":         ("454c50", 1.00),
    "basalt_dark":    ("2a3034", 1.00),
    "stone_warm":     ("7c7468", 1.00),
    "stone_pale":     ("948c7e", 1.00),
    "inlay":          ("23292d", 1.00),
    "earth":          ("2a221d", 1.00),
    "leaf":           ("55703f", 1.00),
    "leaf_dark":      ("33492f", 1.00),
    "leaf_light":     ("8a9a52", 1.00),
    "petal":          ("7d6ab0", 1.00),
    "petal_pale":     ("c3b6d6", 1.00),
    # Emissive entries (alpha < 1.0 -> doggerland_kit.gdshader emission = rgb * (1-a) * 7.5)
    "win_warm":       ("f0b468", 0.72),
    "win_warm_dim":   ("d89b56", 0.80),
    "grow_sage":      ("7f9d6d", 0.88),
    "grow_sage_dim":  ("69825a", 0.93),
    "grow_amber":     ("c28e4a", 0.89),
    "glass_frost":    ("5a6f6c", 0.94),
    "sodium":         ("ffab4a", 0.48),
    "amber_beacon":   ("ff922b", 0.40),
}

PAD_SIZE = (5.0, 7.0)


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba_linear(hex_str: str, alpha: float = 1.0):
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def to_b(x: float, y: float, z: float) -> Vector:
    return Vector((x, -z, y))


def ensure_materials():
    """Create readable viewport preview materials + single glTF export carrier."""
    mats = {}
    for name, (hex_col, alpha) in PALETTE.items():
        if name in bpy.data.materials:
            mat = bpy.data.materials[name]
        else:
            mat = bpy.data.materials.new(name=name)
            mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            rgba = hex_rgba_linear(hex_col, 1.0)
            bsdf.inputs["Base Color"].default_value = rgba
            bsdf.inputs["Roughness"].default_value = 0.72 if alpha >= 1.0 else 0.35
            if alpha < 1.0 and "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = rgba
                bsdf.inputs["Emission Strength"].default_value = (1.0 - alpha) * 4.0
            mat.diffuse_color = hex_rgba_linear(hex_col, alpha)
        mats[name] = mat
    return mats


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ensure_materials()


class KitBuilder:
    """Builds a named LOD collection directly into a clean bmesh with material tags."""

    def __init__(self, col_name: str, mats: dict):
        self.col_name = col_name
        self.mats = mats
        self.bm = bmesh.new()
        self.mat_list = list(mats.keys())
        self.mat_idx = {k: i for i, k in enumerate(self.mat_list)}
        self.col = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(self.col)
        self._turned = (1.0, 0.0)

    @contextmanager
    def facing(self, side: str):
        """Every helper builds onto a wall that looks along +X. Inside of this it is another
        wall of the house: "+z", "-z" or "-x". What was along Z runs along that wall."""
        self._turned = {"+z": (0.0, -1.0), "-z": (0.0, 1.0), "-x": (-1.0, 0.0)}[side]
        yield
        self._turned = (1.0, 0.0)

    def _put(self, x: float, y: float, z: float) -> Vector:
        cos, sin = self._turned
        return to_b(x * cos + z * sin, y, -x * sin + z * cos)

    def _tag_faces(self, faces, mat_name: str):
        idx = self.mat_idx[mat_name]
        for f in faces:
            f.material_index = idx
            f.smooth = False

    def box(self, size, center, mat_name: str, bevel: float = 0.0, rot_euler_godot=(0.0, 0.0, 0.0)):
        """Add an axis-aligned or rotated box (Godot metres). Optional architectural chamfer."""
        sx, sy, sz = size
        cx, cy, cz = center
        # Build in Godot local space, rotate in Godot space, then map each vert to Blender.
        m_rot = Matrix.Identity(4)
        if any(abs(a) > 1e-6 for a in rot_euler_godot):
            rx, ry, rz = rot_euler_godot
            m_rot = (
                Matrix.Rotation(ry, 4, "Y")
                @ Matrix.Rotation(rx, 4, "X")
                @ Matrix.Rotation(rz, 4, "Z")
            )
        m_scale = Matrix.Diagonal((sx, sy, sz, 1.0))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m_scale)
        verts = res["verts"]
        for v in verts:
            gv = (m_rot @ v.co) + Vector((cx, cy, cz))
            v.co = self._put(gv.x, gv.y, gv.z)
        vert_set = set(verts)
        edges = [e for e in self.bm.edges if e.verts[0] in vert_set and e.verts[1] in vert_set]
        faces = [f for f in self.bm.faces if all(v in vert_set for v in f.verts)]
        self._tag_faces(faces, mat_name)
        if bevel > 0.0:
            bev = bmesh.ops.bevel(
                self.bm,
                geom=edges,
                offset=min(bevel, min(sx, sy, sz) * 0.28),
                segments=1,
                affect="EDGES",
                clamp_overlap=True,
            )
            self._tag_faces(bev["faces"], mat_name)

    def beam(self, a_godot, b_godot, thickness: float, width: float, mat_name: str):
        """Add a strut/cable/brace connecting two Godot-space 3D points."""
        a = Vector(a_godot)
        b = Vector(b_godot)
        delta = b - a
        length = delta.length
        if length < 1e-4:
            return
        mid = (a + b) * 0.5
        dir_g = delta.normalized()
        up_ref = Vector((0.0, 1.0, 0.0)) if abs(dir_g.y) < 0.96 else Vector((1.0, 0.0, 0.0))
        right_g = up_ref.cross(dir_g).normalized()
        up_g = dir_g.cross(right_g).normalized()
        # Local X=right, Y=up, Z=dir
        rot_g = Matrix((
            (right_g.x, up_g.x, dir_g.x, 0.0),
            (right_g.y, up_g.y, dir_g.y, 0.0),
            (right_g.z, up_g.z, dir_g.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=Matrix.Diagonal((width, thickness, length, 1.0)))
        verts = res["verts"]
        for v in verts:
            gv = (rot_g @ v.co) + mid
            v.co = self._put(gv.x, gv.y, gv.z)
        vert_set = set(verts)
        faces = [f for f in self.bm.faces if all(v in vert_set for v in f.verts)]
        self._tag_faces(faces, mat_name)

    def cylinder_y(self, base_center, radius: float, height: float, mat_name: str,
                   segments: int = 12, radius_top: float = None, smooth: bool = False):
        """Vertical cylinder/cone along Godot +Y starting at base_center."""
        if radius_top is None:
            radius_top = radius
        bx, by, bz = base_center
        res = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius,
            radius2=radius_top,
            depth=height,
            matrix=Matrix.Translation(self._put(bx, by + height * 0.5, bz)),
        )
        vert_set = set(res["verts"])
        faces = [f for f in self.bm.faces if all(v in vert_set for v in f.verts)]
        idx = self.mat_idx[mat_name]
        for f in faces:
            f.material_index = idx
            f.smooth = smooth and abs(f.normal.z) < 0.7

    def prism_xy(self, pts_xy, z0: float, z1: float, mat_name: str, bevel: float = 0.0):
        """Extrude a 2D polygon in Godot (X, Y) across Godot Z in [z0, z1] (e.g. sloped buttresses)."""
        front_verts = [self.bm.verts.new(self._put(px, py, z0)) for (px, py) in pts_xy]
        back_verts = [self.bm.verts.new(self._put(px, py, z1)) for (px, py) in pts_xy]
        n = len(pts_xy)
        faces = []
        faces.append(self.bm.faces.new(front_verts))
        faces.append(self.bm.faces.new(list(reversed(back_verts))))
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.bm.faces.new([front_verts[i], back_verts[i], back_verts[j], front_verts[j]]))
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        self._tag_faces(faces, mat_name)
        if bevel > 0.0:
            vset = set(front_verts + back_verts)
            edges = [e for e in self.bm.edges if e.verts[0] in vset and e.verts[1] in vset]
            bev = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
            self._tag_faces(bev["faces"], mat_name)

    def blade(self, foot, tip, width: float, mat_name: str, belly: float = 0.25):
        """A leaf, seen from both sides: four faces, its ridge `belly` widths off the straight."""
        a, b = Vector(foot), Vector(tip)
        along = (b - a)
        if along.length < 1e-3:
            return
        up = Vector((0.0, 1.0, 0.0)) if abs(along.normalized().y) < 0.9 else Vector((1.0, 0.0, 0.0))
        aside = up.cross(along).normalized() * width * 0.5
        lift = along.cross(aside).normalized() * width * belly
        mid = a.lerp(b, 0.42)
        verts = [self.bm.verts.new(self._put(*p)) for p in (a - lift * 0.2, mid - aside, mid + aside, b)]
        ridge = self.bm.verts.new(self._put(*(mid + lift)))
        faces = [self.bm.faces.new([verts[i] for i in f] + [ridge]) for f in ((0, 1), (1, 3), (3, 2), (2, 0))]
        faces += [self.bm.faces.new([verts[i] for i in f]) for f in ((0, 2, 1), (1, 2, 3))]
        self._tag_faces(faces, mat_name)

    # ── Reusable architectural details ────────────────────────────────────────

    def parapet_ring(self, y: float, w: float, d: float, h: float = 0.48, t: float = 0.28,
                     mat: str = "concrete_dark", detail: int = 0, gaps=()):
        """`gaps`: (side along Z, from x, to x), left open where one steps onto the roof."""
        hx, hz = w * 0.5, d * 0.5
        for sx in (-1.0, 1.0):
            self.box((t, h, d), (sx * (hx - t * 0.5), y + h * 0.5, 0.0), mat)
            if detail == 0:
                self.box((t + 0.09, 0.10, d + 0.09), (sx * (hx - t * 0.5), y + h + 0.05, 0.0), "steel_light", bevel=0.02)
        for sz in (-1.0, 1.0):
            spans = [(-hx, hx)]
            for side, x0, x1 in gaps:
                if side == sz:
                    spans = [(-hx, x0), (x1, hx)]
            for x0, x1 in spans:
                if x1 - x0 < 0.05:
                    continue
                self.box((x1 - x0, h, t), ((x0 + x1) * 0.5, y + h * 0.5, sz * (hz - t * 0.5)), mat)
                if detail == 0:
                    self.box((x1 - x0 + 0.09, 0.10, t + 0.09), ((x0 + x1) * 0.5, y + h + 0.05, sz * (hz - t * 0.5)), "steel_light", bevel=0.02)

    def slab_band(self, y: float, w: float, d: float, h: float = 0.20, mat: str = "concrete_dark"):
        self.box((w + 0.16, h, d + 0.16), (0.0, y, 0.0), mat, bevel=0.02)

    def baluster_rail(self, a, b, h: float = 1.0, step: float = 1.15, mat: str = "rust_dark", solid_lod: bool = False):
        va, vb = Vector(a), Vector(b)
        length = (vb - va).length
        if length < 0.2:
            return
        if solid_lod:
            self.beam(va + Vector((0, h * 0.5, 0)), vb + Vector((0, h * 0.5, 0)), h, 0.06, mat)
            return
        self.beam(va + Vector((0, h, 0)), vb + Vector((0, h, 0)), 0.075, 0.075, mat)
        self.beam(va + Vector((0, h * 0.52, 0)), vb + Vector((0, h * 0.52, 0)), 0.05, 0.055, mat)
        posts = max(2, int(math.ceil(length / step)) + 1)
        for i in range(posts):
            t = i / float(posts - 1)
            p = va.lerp(vb, t)
            self.box((0.075, h, 0.075), (p.x, p.y + h * 0.5, p.z), mat)

    def recessed_window(self, pos, w: float, h: float, lit: bool, shutter: bool = False,
                        awning: bool = False, detail: int = 0):
        px, py, pz = pos
        if detail >= 1:
            mat = "win_warm_dim" if lit else "win_dark"
            self.box((0.08, h, w), (px + 0.02, py, pz), mat)
            return
        self.box((0.22, 0.13, w + 0.26), (px + 0.07, py + h * 0.5 + 0.065, pz), "concrete_dark", bevel=0.02)
        self.box((0.26, 0.11, w + 0.24), (px + 0.09, py - h * 0.5 - 0.055, pz), "steel_light", bevel=0.02)
        for sz in (-1.0, 1.0):
            self.box((0.18, h, 0.11), (px + 0.05, py, pz + sz * (w * 0.5 + 0.055)), "concrete_dark")
        self.box((0.05, h - 0.06, w - 0.06), (px + 0.01, py, pz), "win_warm" if lit else "win_dark")
        self.box((0.08, h - 0.04, 0.055), (px + 0.045, py, pz), "steel")
        self.box((0.08, 0.055, w - 0.04), (px + 0.045, py + 0.07, pz), "steel")
        if shutter:
            self.box((0.15, 0.24, w + 0.14), (px + 0.11, py + h * 0.5 - 0.04, pz), "steel", bevel=0.02)
            for s in range(3):
                self.box((0.06, 0.07, w - 0.06), (px + 0.09, py + h * 0.28 - s * 0.10, pz), "steel_light")
        if awning:
            self.box((0.86, 0.06, w + 0.44), (px + 0.42, py + h * 0.5 - 0.02, pz), "tarp_tin",
                     bevel=0.01, rot_euler_godot=(0.0, 0.0, -0.34))

    # ── The walls nobody designed: what one sees of a house from the next yard ──

    def plain_window(self, pos, w: float, h: float, lit: bool, detail: int = 0):
        """A hole in the wall with a sill: a quarter of the faces of recessed_window."""
        px, py, pz = pos
        self.box((0.06, h, w), (px + 0.01, py, pz), ("win_warm" if detail == 0 else "win_warm_dim") if lit else "win_dark")
        if detail == 0:
            self.box((0.2, 0.12, w + 0.22), (px + 0.08, py + h * 0.5 + 0.05, pz), "concrete_dark")
            self.box((0.24, 0.1, w + 0.18), (px + 0.1, py - h * 0.5 - 0.05, pz), "steel_light")
            self.box((0.09, h, 0.06), (px + 0.03, py, pz), "steel")

    def windows(self, x: float, spots, w: float, h: float, detail: int = 0):
        """`spots`: (height, along, lit)."""
        if detail <= 1:
            for y, z, lit in spots:
                self.plain_window((x, y, z), w, h, lit, detail)

    def downpipe(self, x: float, z: float, h: float, detail: int = 0):
        if detail == 0:
            self.cylinder_y((x + 0.12, 0.05, z), 0.1, h, "steel", segments=6)
            for y in (0.9, h * 0.5, h - 0.7):
                self.box((0.26, 0.1, 0.28), (x + 0.1, y, z), "rust_dark")

    def pipe_run(self, x: float, y: float, z0: float, z1: float, size: float = 0.24, detail: int = 0):
        """Pipes along a wall, on brackets."""
        if detail >= 2:
            return
        self.box((size, size, z1 - z0), (x + size * 0.5 + 0.12, y, (z0 + z1) * 0.5), "rust")
        if detail == 0:
            self.box((size * 0.6, size * 0.6, z1 - z0 - 0.5), (x + size * 0.5 + 0.1, y + size * 1.3, (z0 + z1) * 0.5 - 0.2), "rust_dark")
            for k in range(max(2, int((z1 - z0) / 2.2))):
                z = z0 + 0.4 + k * (z1 - z0 - 0.8) / max(1, max(2, int((z1 - z0) / 2.2)) - 1)
                self.box((size + 0.3, 0.07, 0.12), (x + size * 0.5 + 0.08, y - size * 0.62, z), "steel")
                self.box((size + 0.1, size + 0.1, 0.1), (x + size * 0.5 + 0.12, y, z + 0.5), "steel")

    def louvre(self, x: float, y: float, z: float, w: float = 1.3, h: float = 0.9, detail: int = 0):
        if detail >= 2:
            return
        self.box((0.12, h, w), (x + 0.04, y, z), "win_dark")
        if detail == 0:
            for k in range(4):
                self.box((0.14, 0.09, w + 0.04), (x + 0.07, y - h * 0.38 + k * h * 0.25, z), "steel_light", rot_euler_godot=(0.0, 0.0, -0.5))
            self.box((0.18, 0.09, w + 0.2), (x + 0.07, y + h * 0.5 + 0.03, z), "steel")

    def wall_lamp(self, x: float, y: float, z: float, detail: int = 0):
        if detail == 0:
            self.box((0.3, 0.07, 0.34), (x + 0.15, y + 0.1, z), "steel")
            self.box((0.16, 0.12, 0.22), (x + 0.16, y, z), "sodium")

    def recessed_door(self, base_pos, w: float = 1.28, h: float = 2.28, door_mat: str = "teal_trim", detail: int = 0):
        px, py, pz = base_pos
        cy = py + h * 0.5
        if detail >= 1:
            self.box((0.14, h, w), (px + 0.04, cy, pz), door_mat)
            return
        for sz in (-1.0, 1.0):
            self.box((0.26, h, 0.15), (px + 0.07, cy, pz + sz * (w * 0.5 + 0.075)), "concrete_dark", bevel=0.02)
        self.box((0.52, 0.17, w + 0.52), (px + 0.20, cy + h * 0.5 + 0.085, pz), "steel", bevel=0.03)
        self.box((0.09, h - 0.04, w), (px - 0.01, cy, pz), door_mat)
        self.box((0.12, 0.09, w * 0.86), (px + 0.07, py + 0.045, pz), "steel_light")
        self.box((0.06, 0.28, 0.055), (px + 0.055, cy - 0.10, pz + w * 0.34), "steel_light")
        self.box((0.15, 0.09, 0.72), (px + 0.28, cy + h * 0.5 + 0.22, pz), "sodium")

    def rolled_shutter(self, base_pos, w: float, h: float, open_frac: float = 0.0,
                       mat: str = "steel_light", detail: int = 0):
        px, py, pz = base_pos
        if detail >= 1:
            drop_h = h * max(0.14, min(1.0, 1.0 - open_frac))
            self.box((0.16, drop_h, w), (px + 0.05, py + h - drop_h * 0.5, pz), mat)
            return
        self.box((0.38, 0.38, w + 0.28), (px + 0.15, py + h + 0.17, pz), "steel", bevel=0.04)
        for sz in (-1.0, 1.0):
            self.box((0.20, h, 0.13), (px + 0.07, py + h * 0.5, pz + sz * (w * 0.5 + 0.065)), "steel")
        drop_h = h * max(0.12, min(1.0, 1.0 - open_frac))
        slats = max(2, int(drop_h / 0.22))
        slat_h = drop_h / slats
        for i in range(slats):
            sy = py + h - (i + 0.5) * slat_h
            self.box((0.09, slat_h * 0.88, w - 0.04), (px + 0.02, sy, pz),
                     "steel" if (i % 2 == 0 and mat == "steel_light") else mat)

    def i_beam_bracket(self, wall_pos, reach: float, drop: float):
        """Real gusseted I-beam cantilever bracket extending along +X."""
        wx, wy, wz = wall_pos
        self.box((0.14, drop + 0.38, 0.28), (wx + 0.06, wy - drop * 0.5, wz), "steel")  # wall plate
        # Top flange + web
        self.box((reach, 0.05, 0.22), (wx + reach * 0.5, wy + 0.06, wz), "rust_dark")
        self.box((reach, 0.14, 0.08), (wx + reach * 0.5, wy - 0.02, wz), "rust")
        # Diagonal brace strut
        self.beam((wx + 0.08, wy - drop, wz), (wx + reach * 0.92, wy - 0.08, wz), 0.16, 0.12, "rust_dark")

    def flanged_pipe(self, base_pos, h: float, radius: float = 0.16, valve: bool = False,
                     mat: str = "rust", detail: int = 0):
        px, py, pz = base_pos
        self.cylinder_y((px, py, pz), radius, h, mat, segments=8 if detail == 0 else 6, smooth=False)
        if detail == 0:
            collars = max(2, int(h / 1.8) + 1)
            for i in range(collars):
                cy = py + i * (h / max(1, collars - 1))
                self.cylinder_y((px, cy - 0.06, pz), radius * 1.38, 0.12, "steel", segments=8)
            if valve:
                vy = py + min(1.45, h * 0.45)
                self.box((0.28, 0.10, 0.10), (px + radius + 0.10, vy, pz), "steel")
                # Octagonal spoked valve wheel
                wx = px + radius + 0.26
                for k in range(8):
                    a0 = k * math.pi * 0.25
                    a1 = (k + 1) * math.pi * 0.25
                    r = 0.25
                    self.beam((wx, vy + math.cos(a0) * r, pz + math.sin(a0) * r),
                              (wx, vy + math.cos(a1) * r, pz + math.sin(a1) * r), 0.045, 0.045, "rust")
                self.beam((wx, vy - 0.25, pz), (wx, vy + 0.25, pz), 0.04, 0.04, "rust_dark")
                self.beam((wx, vy, pz - 0.25), (wx, vy, pz + 0.25), 0.04, 0.04, "rust_dark")

    def drain_grate(self, pos):
        px, py, pz = pos
        self.box((0.78, 0.05, 0.78), (px, py + 0.025, pz), "steel")
        for i in range(4):
            self.box((0.64, 0.06, 0.06), (px, py + 0.032, pz - 0.24 + i * 0.16), "win_dark")

    def ac_unit(self, pos):
        px, py, pz = pos
        self.box((0.46, 0.56, 0.88), (px, py, pz), "steel_light", bevel=0.03)
        self.box((0.06, 0.40, 0.40), (px + 0.22, py, pz - 0.14), "win_dark")
        for g in range(3):
            self.box((0.08, 0.03, 0.38), (px + 0.23, py - 0.12 + g * 0.12, pz - 0.14), "steel")
        self.box((0.06, 0.36, 0.22), (px + 0.22, py, pz + 0.24), "steel")
        for sz in (-0.30, 0.30):
            self.box((0.52, 0.08, 0.07), (px - 0.02, py - 0.32, pz + sz), "rust_dark")

    def cistern_on_legs(self, base_pos, radius: float = 1.25, tank_h: float = 3.2,
                        leg_h: float = 2.0, detail: int = 0):
        bx, by, bz = base_pos
        if detail <= 1:
            for sx in (-1.0, 1.0):
                for sz in (-1.0, 1.0):
                    self.box((0.18, leg_h, 0.18),
                             (bx + sx * radius * 0.74, by + leg_h * 0.5, bz + sz * radius * 0.74), "steel")
        if detail == 0:
            for sz in (-1.0, 1.0):
                self.beam((bx - radius * 0.74, by + 0.2, bz + sz * radius * 0.74),
                          (bx + radius * 0.74, by + leg_h - 0.15, bz + sz * radius * 0.74), 0.08, 0.08, "rust_dark")
                self.beam((bx + radius * 0.74, by + 0.2, bz + sz * radius * 0.74),
                          (bx - radius * 0.74, by + leg_h - 0.15, bz + sz * radius * 0.74), 0.08, 0.08, "rust_dark")
        segs = 12 if detail == 0 else (8 if detail == 1 else 6)
        tank_y = by + (leg_h if detail <= 1 else leg_h * 0.35)
        self.cylinder_y((bx, tank_y, bz), radius, tank_h, "rust", segments=segs, smooth=(detail == 0))
        self.cylinder_y((bx, tank_y + tank_h, bz), radius * 1.03, 0.42, "rust_dark",
                        segments=segs, radius_top=0.14, smooth=(detail == 0))
        if detail == 0:
            for frac in (0.18, 0.52, 0.84):
                self.cylinder_y((bx, tank_y + tank_h * frac, bz), radius * 1.05, 0.11, "steel", segments=segs)

    def roof_hatch(self, base_pos, size=(2.4, 2.2, 2.8), detail: int = 0):
        px, py, pz = base_pos
        sx, sy, sz = size
        self.box(size, (px, py + sy * 0.5, pz), "concrete", bevel=0.04 if detail == 0 else 0.0)
        self.box((sx + 0.26, 0.18, sz + 0.26), (px, py + sy + 0.08, pz), "concrete_dark", bevel=0.03 if detail == 0 else 0.0)
        if detail == 0:
            self.box((0.10, 1.9, 1.0), (px + sx * 0.5 + 0.02, py + 0.95, pz), "teal_trim")
            self.cylinder_y((px - 0.5, py + sy + 0.16, pz - 0.6), 0.12, 0.95, "steel", segments=6)

    def balcony(self, wall_pos, depth: float = 1.15, width: float = 3.2, detail: int = 0):
        wx, wy, wz = wall_pos
        self.box((depth, 0.15, width), (wx + depth * 0.5, wy, wz), "steel", bevel=0.02 if detail == 0 else 0.0)
        if detail == 0:
            for sz in (-1.0, 1.0):
                self.i_beam_bracket((wx, wy - 0.06, wz + sz * (width * 0.42)), depth * 0.94, 0.72)
        p0 = (wx + depth - 0.06, wy + 0.07, wz - width * 0.5 + 0.06)
        p1 = (wx + depth - 0.06, wy + 0.07, wz + width * 0.5 - 0.06)
        self.baluster_rail(p0, p1, 0.98, 0.95, "rust_dark", solid_lod=(detail >= 1))
        self.baluster_rail((wx + 0.06, wy + 0.07, wz - width * 0.5 + 0.06), p0, 0.98, 0.95, "rust_dark", solid_lod=(detail >= 1))
        self.baluster_rail((wx + 0.06, wy + 0.07, wz + width * 0.5 - 0.06), p1, 0.98, 0.95, "rust_dark", solid_lod=(detail >= 1))

    def hanging_sign(self, wall_pos, detail: int = 0):
        wx, wy, wz = wall_pos
        if detail == 0:
            self.box((0.92, 0.08, 0.08), (wx + 0.46, wy + 0.92, wz), "steel")
            self.box((0.92, 0.08, 0.08), (wx + 0.46, wy - 0.92, wz), "steel")
        self.box((0.64, 1.68, 0.13), (wx + 0.56, wy, wz), "rust", bevel=0.02 if detail == 0 else 0.0)
        if detail <= 1:
            self.box((0.50, 0.16, 0.16), (wx + 0.56, wy + 0.54, wz), "sodium")
            self.box((0.44, 0.11, 0.16), (wx + 0.56, wy - 0.45, wz), "amber_beacon")

    def gantry_crane(self, base_pos, jib_dir: float = 1.0, mast_h: float = 4.8,
                     jib_len: float = 4.4, detail: int = 0):
        bx, by, bz = base_pos
        if detail >= 2:
            self.box((0.75, mast_h, 0.75), (bx, by + mast_h * 0.5, bz), "rust")
            self.box((jib_len, 0.42, 0.56), (bx + jib_dir * jib_len * 0.36, by + mast_h + 0.25, bz), "hazard_yel")
            return
        for sx in (-0.32, 0.32):
            for sz in (-0.32, 0.32):
                self.box((0.11, mast_h, 0.11), (bx + sx, by + mast_h * 0.5, bz + sz), "rust")
        for yi in range(4):
            ry = by + 1.0 + yi * 1.1
            self.box((0.74, 0.09, 0.74), (bx, ry, bz), "rust_dark")
        if detail == 0:
            for yi in range(3):
                y0 = by + 1.0 + yi * 1.1
                self.beam((bx - 0.32, y0, bz + 0.32), (bx + 0.32, y0 + 1.1, bz + 0.32), 0.06, 0.06, "rust_dark")
                self.beam((bx + 0.32, y0, bz - 0.32), (bx - 0.32, y0 + 1.1, bz - 0.32), 0.06, 0.06, "rust_dark")
        top_y = by + mast_h
        self.box((1.15, 0.46, 0.94), (bx, top_y + 0.14, bz), "steel", bevel=0.04 if detail == 0 else 0.0)
        self.box((jib_len, 0.38, 0.50), (bx + jib_dir * jib_len * 0.38, top_y + 0.36, bz), "hazard_yel", bevel=0.03 if detail == 0 else 0.0)
        self.box((1.45, 0.58, 0.88), (bx - jib_dir * 0.95, top_y + 0.38, bz), "concrete_dark", bevel=0.04 if detail == 0 else 0.0)
        if detail == 0:
            hx = bx + jib_dir * jib_len * 0.72
            self.box((0.46, 0.24, 0.54), (hx, top_y + 0.10, bz), "steel")
            self.cylinder_y((hx, top_y - 1.95, bz), 0.032, 2.0, "steel", segments=6)
            self.box((0.26, 0.30, 0.22), (hx, top_y - 2.08, bz), "hazard_yel", bevel=0.03)

    def truss_lift_tower(self, base_pos, sx: float, sz: float, h: float, cab_frac: float = 0.45, detail: int = 0):
        bx, by, bz = base_pos
        hx, hz = sx * 0.5, sz * 0.5
        if detail >= 2:
            self.box((sx, h, sz), (bx, by + h * 0.5, bz), "rust_dark")
            self.box((sx + 0.35, 1.2, sz + 0.35), (bx, by + h + 0.6, bz), "concrete_dark")
            self.box((0.32, 0.32, 0.32), (bx, by + h + 1.38, bz), "amber_beacon")
            return
        for ex in (-1.0, 1.0):
            for ez in (-1.0, 1.0):
                self.box((0.23, h, 0.23), (bx + ex * hx, by + h * 0.5, bz + ez * hz), "rust_dark")
        bays = max(3, int(h / 3.0))
        step_h = h / bays
        for b in range(bays + 1):
            y = by + b * step_h
            for ez in (-1.0, 1.0):
                self.box((sx, 0.14, 0.14), (bx, y, bz + ez * hz), "steel")
            for ex in (-1.0, 1.0):
                self.box((0.14, 0.14, sz), (bx + ex * hx, y, bz), "steel")
            if detail == 0 and b < bays:
                for ez in (-1.0, 1.0):
                    self.beam((bx - hx, y, bz + ez * hz), (bx + hx, y + step_h, bz + ez * hz), 0.085, 0.085, "rust")
                for ex in (-1.0, 1.0):
                    self.beam((bx + ex * hx, y, bz - hz), (bx + ex * hx, y + step_h, bz + hz), 0.085, 0.085, "rust")
        cab_y = by + h * cab_frac
        self.box((sx - 0.54, 2.5, sz - 0.54), (bx, cab_y, bz), "steel_light", bevel=0.04 if detail == 0 else 0.0)
        self.box((sx - 0.80, 0.20, sz - 0.80), (bx, cab_y + 1.16, bz), "sodium")
        self.box((sx + 0.36, 1.24, sz + 0.36), (bx, by + h + 0.62, bz), "concrete_dark", bevel=0.05 if detail == 0 else 0.0)
        self.box((0.30, 0.30, 0.30), (bx, by + h + 1.42, bz), "amber_beacon")

    def hover_pad(self, center, open_front: bool = True, open_back: bool = False, detail: int = 0):
        cx, cy, cz = center
        pw, pl = PAD_SIZE
        hw, hl = pw * 0.5, pl * 0.5
        self.box((pw + 0.72, 0.10, pl + 0.72), (cx, cy + 0.05, cz), "concrete_dark")
        # Raised yellow border + crisp H mark
        for sx in (-1.0, 1.0):
            self.box((0.28, 0.04, pl), (cx + sx * (hw - 0.14), cy + 0.12, cz), "hazard_yel")
        for sz in (-1.0, 1.0):
            self.box((pw, 0.04, 0.28), (cx, cy + 0.12, cz + sz * (hl - 0.14)), "hazard_yel")
        self.box((0.28, 0.04, 2.8), (cx - 0.95, cy + 0.12, cz), "hazard_yel")
        self.box((0.28, 0.04, 2.8), (cx + 0.95, cy + 0.12, cz), "hazard_yel")
        self.box((2.1, 0.04, 0.28), (cx, cy + 0.12, cz), "hazard_yel")
        for sx in (-1.0, 1.0):
            for sz in (-1.0, 1.0):
                px = cx + sx * (hw + 0.35)
                pz = cz + sz * (hl + 0.35)
                self.box((0.14, 1.08, 0.14), (px, cy + 0.54, pz), "rust_dark")
                self.box((0.24, 0.22, 0.24), (px, cy + 1.18, pz), "amber_beacon")
        if detail <= 1:
            if not open_front:
                self.baluster_rail((cx - hw - 0.35, cy + 0.06, cz - hl - 0.35),
                                   (cx + hw + 0.35, cy + 0.06, cz - hl - 0.35), 0.98, 1.15, "rust_dark", detail >= 1)
            if not open_back:
                self.baluster_rail((cx - hw - 0.35, cy + 0.06, cz + hl + 0.35),
                                   (cx + hw + 0.35, cy + 0.06, cz + hl + 0.35), 0.98, 1.15, "rust_dark", detail >= 1)

    def fuel_drum(self, base_pos, mat: str = "rust"):
        bx, by, bz = base_pos
        self.cylinder_y((bx, by, bz), 0.30, 0.90, mat, segments=10, smooth=True)
        self.cylinder_y((bx, by + 0.28, bz), 0.32, 0.06, "steel", segments=10)
        self.cylinder_y((bx, by + 0.58, bz), 0.32, 0.06, "steel", segments=10)

    def crate_stack(self, base_pos, count: int = 2):
        bx, by, bz = base_pos
        self.box((0.96, 0.72, 0.86), (bx, by + 0.36, bz), "tarp_tin", bevel=0.03)
        self.box((1.00, 0.08, 0.90), (bx, by + 0.68, bz), "rust_dark")
        if count >= 2:
            self.box((0.72, 0.58, 0.72), (bx + 0.08, by + 1.01, bz - 0.04), "concrete_patch", bevel=0.02)
        if count >= 3:
            self.box((0.66, 0.52, 0.62), (bx - 0.78, by + 0.26, bz + 0.18), "rust_dark", bevel=0.02)

    # ── Finalize to Blender Mesh Object with clean box UVs & Paint vertex color ─

    def finalize(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        uv_layer = self.bm.loops.layers.uv.new("UVMap")
        # Box-project UVs in metres (ready for future texture baking/atlas work)
        scale = 0.25
        for f in self.bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * scale, co.y * scale
                elif ax >= ay:
                    u, v = co.y * scale, co.z * scale
                else:
                    u, v = co.x * scale, co.z * scale
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.col_name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        for mname in self.mat_list:
            mesh.materials.append(self.mats[mname])

        # Author clean linear BYTE_COLOR attribute named "Paint" directly in the .blend
        # so both viewport materials and glTF COLOR_0 export stay lossless.
        col_attr = mesh.color_attributes.new(name="Paint", type="BYTE_COLOR", domain="CORNER")
        for poly in mesh.polygons:
            mname = self.mat_list[poly.material_index]
            hex_c, alpha = PALETTE[mname]
            rgba = hex_rgba_linear(hex_c, alpha)
            for li in poly.loop_indices:
                col_attr.data[li].color = rgba

        obj = bpy.data.objects.new(self.col_name, mesh)
        self.col.objects.link(obj)
        return obj

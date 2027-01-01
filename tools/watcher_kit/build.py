"""The six things of Blackrock that watch (world/watchers/): Bloom, Pearl, Comb, Reed, Lid, Post.

    blender -b --python tools/watcher_kit/build.py -- [out dir] [preview dir]

Each is one .glb. What moves is an object of its own, its origin where it turns: `Eye` looks along -Z of the game,
`Brow` turns about X, `Head` about the upright with the eye in it, `Ring` about its own axis. The petals of the Bloom open by the shape key `open`.
Materials go by name, the game puts its own light on `glow` (Watcher.gd).
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "assets/watchers"
PREVIEW = ARGS[1] if len(ARGS) > 1 else ""
TAU = math.tau

LOOKS = {  # colour, metallic, roughness, alpha, emission
    "porcelain": ((0.90, 0.88, 0.83), 0.0, 0.32, 1.0, 0.0), "brass": ((0.66, 0.43, 0.17), 0.6, 0.30, 1.0, 0.0),
    "dark": ((0.012, 0.015, 0.020), 0.1, 0.10, 1.0, 0.0), "glass": ((0.80, 0.92, 0.97), 0.0, 0.03, 0.16, 0.0),
    "iron": ((0.075, 0.066, 0.060), 0.75, 0.62, 1.0, 0.0), "rust": ((0.28, 0.115, 0.045), 0.1, 0.9, 1.0, 0.0),
    "teal": ((0.045, 0.155, 0.170), 0.55, 0.35, 1.0, 0.0), "amber": ((0.62, 0.34, 0.09), 0.0, 0.14, 1.0, 0.25),
    "ochre": ((0.78, 0.36, 0.035), 0.0, 0.42, 1.0, 0.0),
    "lens": ((0.05, 0.085, 0.11), 0.2, 0.06, 1.0, 0.0), "glow": ((0.45, 0.88, 1.0), 0.0, 0.5, 1.0, 5.0),
}


def look(name):
    m = bpy.data.materials.get(name)
    if m: return m
    c, metal, rough, alpha, light = LOOKS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    if light: b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = light
    if alpha < 1: m.surface_render_method = "BLENDED"
    return m


class Form:
    """A mesh of several materials that grows piece by piece. +Z up, it looks along +Y."""
    def __init__(self, name, parent=None, at=(0, 0, 0)):
        self.bm = bmesh.new(); self.name = name; self.looks = []; self.parent = parent; self.at = at

    def _slot(self, name):
        if name not in self.looks: self.looks.append(name)
        return self.looks.index(name)

    def add(self, verts, faces, name, smooth=True, m=Matrix()):
        vs = [self.bm.verts.new(m @ Vector(v)) for v in verts]; s = self._slot(name); made = []
        for f in faces:
            try: face = self.bm.faces.new([vs[i] for i in f])
            except ValueError: continue
            face.material_index = s; face.smooth = smooth; made.append(face)
        return vs

    def lathe(self, profile, name, n=24, m=Matrix(), smooth=True, flutes=0, deep=0.0, squash=1.0):
        """(radius, height) from below to above."""
        v, f = [], []
        for r, z in profile:
            for i in range(n):
                a = TAU * i / n; rr = r * (1 - deep * (0.5 + 0.5 * math.cos(a * flutes)) if flutes else 1)
                v.append((rr * math.cos(a), rr * math.sin(a) * squash, z))
        for k in range(len(profile) - 1):
            for i in range(n): f.append((k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i))
        f.append(tuple(reversed(range(n)))); f.append(tuple(range((len(profile) - 1) * n, len(profile) * n)))
        self.add(v, f, name, smooth, m)

    def ball(self, r, name, m=Matrix(), n=24, rings=14, smooth=True, low=-90, high=90):
        self.lathe([(max(r * math.cos(math.radians(low + (high - low) * k / rings)), 1e-4), r * math.sin(math.radians(low + (high - low) * k / rings))) for k in range(rings + 1)], name, n, m, smooth)

    def ring(self, r, thick, name, m=Matrix(), n=48, k=8):
        v = [((r + thick * math.cos(TAU * j / k)) * math.cos(TAU * i / n), (r + thick * math.cos(TAU * j / k)) * math.sin(TAU * i / n), thick * math.sin(TAU * j / k)) for i in range(n) for j in range(k)]
        f = [(i * k + j, ((i + 1) % n) * k + j, ((i + 1) % n) * k + (j + 1) % k, i * k + (j + 1) % k) for i in range(n) for j in range(k)]
        self.add(v, f, name, True, m)

    def pipe(self, points, r, name, k=8):
        pts = [Vector(p) for p in points]; v, f = [], []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); a = d.orthogonal().normalized() if i == 0 else (last - d * last.dot(d)).normalized(); last = a; b = d.cross(a)
            v += [tuple(p + (a * math.cos(TAU * j / k) + b * math.sin(TAU * j / k)) * r) for j in range(k)]
        for i in range(len(pts) - 1):
            for j in range(k): f.append((i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j))
        self.add(v, f, name)

    def done(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces); me = bpy.data.meshes.new(self.name); self.bm.to_mesh(me); self.bm.free()
        for n in self.looks: me.materials.append(look(n))
        o = bpy.data.objects.new(self.name, me); bpy.context.collection.objects.link(o); o.location = self.at
        if self.parent: o.parent = self.parent
        return o


AHEAD = Matrix.Rotation(-math.pi / 2, 4, "X")  # what is turned on +Z looks along +Y


def eye(r, parent, at, shell="dark", glow_at=0.62):
    """A dark ball, and set into its front a cone of rings round the pupil."""
    e = Form("Eye", parent, at); e.ball(r, shell, n=28, rings=16)
    z = r * 0.93
    e.lathe([(r * 0.66, z * 0.80), (r * 0.70, z * 0.93), (r * 0.60, z * 0.99), (r * 0.56, z * 0.90)], "brass", 28, AHEAD)
    e.lathe([(r * glow_at * 0.86, z * 0.93), (r * glow_at * 0.86, z * 0.965), (r * glow_at * 0.60, z * 0.955), (r * glow_at * 0.60, z * 0.92)], "glow", 28, AHEAD)
    e.lathe([(r * 0.40, z * 0.90), (r * 0.37, z * 0.99), (r * 0.22, z * 1.05), (0.001, z * 1.07)], "lens", 24, AHEAD)
    return e.done()


def bloom():
    root = bpy.data.objects.new("Bloom", None); bpy.context.collection.objects.link(root); hang = -0.62
    b = Form("Body", root)
    b.lathe([(0.055, -0.03), (0.062, -0.012), (0.05, 0.0)], "brass", 24); b.pipe([(0, 0, -0.02), (0, 0, hang + 0.05)], 0.0035, "brass", 6)
    b.ring(0.046, 0.0035, "brass", Matrix.Translation((0, 0, hang + 0.155))); b.lathe([(0.030, hang - 0.03), (0.046, hang + 0.005), (0.032, hang + 0.05), (0.008, hang + 0.10), (0.004, hang + 0.13)], "brass", 20)
    b.done()
    long, wide = 0.40, 0.165
    def petals(name, n, turn, size, stuff):
        p = Form(name, root, (0, 0, hang)); U, V = 6, 12; where = []
        for k in range(n):
            a0 = TAU * (k + turn) / n
            def at(u, v, off=0.0):
                r = 0.030 + (wide * (1.0 if size > 0.9 else 0.52)) * math.sin(math.pi * min(v * 0.93 + 0.02, 1)) ** 0.8 * (1 - 0.15 * v); half = math.pi / n * 1.32 * math.sin(math.pi * min(0.16 + v * 0.84, 1)) ** 0.62
                return Vector((r + 0.012 * (1 - u * u) * math.sin(math.pi * v) + 0.022 * u * math.sin(math.pi * min(v + 0.1, 1)) + off, u * half * (r + 0.012), -long * size * v))
            grid = [at(-1 + 2 * i / U, j / V) for j in range(V + 1) for i in range(U + 1)]
            f = [(j * (U + 1) + i, j * (U + 1) + i + 1, (j + 1) * (U + 1) + i + 1, (j + 1) * (U + 1) + i) for j in range(V) for i in range(U)]
            spin = Matrix.Rotation(a0, 4, "Z"); p.add(grid, f, stuff, True, spin); where += [(k, a0, g) for g in grid]
            rim = [at(-1, j / V) for j in range(V + 1)] + [at(1, j / V) for j in range(V - 1, -1, -1)]
            m = len(rim); inner = [at(-0.83, j / V, 0.004) for j in range(V + 1)] + [at(0.83, j / V, 0.004) for j in range(V - 1, -1, -1)]
            edge = [r + Vector((0.004, 0, 0)) for r in rim]
            p.add(edge + inner, [(i, i + 1, m + i + 1, m + i) for i in range(m - 1)], "brass", True, spin); where += [(k, a0, g) for g in edge + inner]
        o = p.done(); o.shape_key_add(name="Basis"); key = o.shape_key_add(name="open")
        for i, (k, a0, g) in enumerate(where):
            v = min(max(-g.z / (long * size), 0), 1); turn_by = math.radians(104) * (0.42 + 0.58 * v ** 0.8); h = Vector((0.030, 0, 0)); d = g - h
            q = Vector((h.x + d.x * math.cos(turn_by) - d.z * math.sin(turn_by), g.y * (1 + 0.45 * v), h.z + d.x * math.sin(turn_by) + d.z * math.cos(turn_by)))
            key.data[i].co = Matrix.Rotation(a0, 4, "Z") @ q
        return o
    petals("PetalsOuter", 7, 0.0, 1.0, "porcelain"); petals("PetalsInner", 5, 0.25, 0.74, "porcelain")
    eye(0.076, root, (0, 0, hang - 0.13)); return root


def pearl():
    root = bpy.data.objects.new("Pearl", None); bpy.context.collection.objects.link(root); up = 2.28
    b = Form("Body", root)
    b.lathe([(0.21, 0.0), (0.20, 0.018), (0.10, 0.045), (0.040, 0.13), (0.026, 0.40), (0.019, 1.10), (0.017, 1.55), (0.024, 1.72), (0.075, 1.80), (0.150, 1.865), (0.158, 1.875), (0.145, 1.872), (0.070, 1.825), (0.001, 1.815)], "brass", 32)
    b.ring(0.105, 0.006, "glow", Matrix.Translation((0, 0, 1.856)))
    b.done()
    g = Form("Glass", root, (0, 0, up)); g.ball(0.265, "glass", n=40, rings=22); g.done()
    i = Form("Band", root, (0, 0, up)); i.lathe([(0.246, -0.034), (0.252, -0.026), (0.252, 0.026), (0.246, 0.034), (0.238, 0.026), (0.238, -0.026)], "dark", 48)
    i.ring(0.247, 0.0045, "brass", Matrix.Translation((0, 0, 0.040)), 56, 6); i.ring(0.247, 0.0045, "brass", Matrix.Translation((0, 0, -0.040)), 56, 6); i.done()
    r = Form("Ring", root, (0, 0, up)); r.ring(0.335, 0.0055, "brass", Matrix.Rotation(math.radians(62), 4, "X"), 72, 8)
    for s in (-1, 1): r.ball(0.016, "brass", Matrix.Rotation(math.radians(62), 4, "X") @ Matrix.Translation((0.335 * s, 0, 0)), 12, 8)
    r.done(); eye(0.118, root, (0, 0, up)); return root


def comb():
    """An insect that sits on an edge and looks out along -Y (the +Z of the game)."""
    root = bpy.data.objects.new("Comb", None); bpy.context.collection.objects.link(root); R = 0.27; OUTWARD = Matrix.Rotation(math.pi / 2, 4, "X")
    b = Form("Body", root)
    b.lathe([(0.355, 0.0), (0.365, 0.02), (0.335, 0.055), (0.290, 0.075), (0.262, 0.095)], "teal", 40, OUTWARD); b.ring(0.305, 0.011, "glow", OUTWARD @ Matrix.Translation((0, 0, 0.070)), 56, 6)
    b.ball(R - 0.018, "dark", OUTWARD @ Matrix.Translation((0, 0, 0.075)), 32, 12, True, 0, 90)
    for s in (-1, 1):  # six legs, and what it sits on is 0.42 below
        for out, back, knee in ((0.50, -0.16, 0.05), (0.60, 0.10, 0.16), (0.46, 0.34, 0.20)):
            b.pipe([(s * 0.24, -0.03, -0.08), (s * (out * 0.74), -0.03 + back * 0.3, knee), (s * out, back * 0.75, -0.16), (s * (out - 0.05), back, -0.42)], 0.017, "teal", 8); b.ball(0.026, "brass", Matrix.Translation((s * (out * 0.74), -0.03 + back * 0.3, knee)), 10, 6)
            b.ball(0.030, "brass", Matrix.Translation((s * (out - 0.05), back, -0.41)), 10, 6)
    b.done()
    l = Form("Lenses", root); n = 47
    for i in range(n):
        z = 1 - (i + 0.35) / n * 0.93; a = i * math.pi * (3 - math.sqrt(5)); s = math.sqrt(1 - z * z); d = OUTWARD.to_3x3() @ Vector((s * math.cos(a), s * math.sin(a), z)); c = Vector((0, -0.075, 0)) + d * (R - 0.022)
        m = Matrix.Translation(c) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4(); w = 0.036 - 0.006 * (i / n)
        l.lathe([(w, 0.0), (w, 0.024), (w * 0.84, 0.031), (w * 0.80, 0.022)], "brass", 6, m, False); l.lathe([(w * 0.80, 0.018), (w * 0.72, 0.030), (w * 0.42, 0.040), (0.001, 0.043)], "lens", 12, m)
    l.done(); return root


def reed():
    root = bpy.data.objects.new("Reed", None); bpy.context.collection.objects.link(root)
    b = Form("Body", root); high = 2.42
    b.lathe([(0.190, 0.0), (0.185, 0.02), (0.110, 0.055), (0.088, 0.16), (0.078, 0.42)], "brass", 36, squash=0.86)
    b.lathe([(0.078, 0.42), (0.080, 0.60), (0.084, 1.4), (0.080, 2.06), (0.074, 2.16)], "brass", 72, flutes=18, deep=0.10, squash=0.86)
    b.lathe([(0.074, 2.16), (0.084, 2.19), (0.080, 2.22), (0.052, 2.30), (0.020, 2.38), (0.003, high)], "brass", 36, squash=0.86)
    for z in (0.43, 2.165): b.ring(0.083, 0.006, "glow", Matrix.Diagonal((1, 0.87, 1, 1)) @ Matrix.Translation((0, 0, z)))
    w, y0 = 0.031, 0.050
    outline = [(w * math.cos(t), 1.96 + w * math.sin(t)) for t in [math.pi * k / 10 for k in range(11)]] + [(w * math.cos(t), 0.94 + w * math.sin(t)) for t in [math.pi + math.pi * k / 10 for k in range(11)]]; m = len(outline)
    fat = [(x * 1.42, z + (0.013 if z > 1.5 else -0.013)) for x, z in outline]
    b.add([(x, 0.083, z) for x, z in outline], [tuple(range(m))], "dark", False)
    b.add([(x, 0.083, z) for x, z in outline] + [(x, 0.084, z) for x, z in fat] + [(x, y0, z) for x, z in fat], [(i, (i + 1) % m, m + (i + 1) % m, m + i) for i in range(m)] + [(m + i, m + (i + 1) % m, 2 * m + (i + 1) % m, 2 * m + i) for i in range(m)], "brass", False)
    b.done()
    e = Form("Eye", root, (0, 0.078, 1.62)); e.ball(0.040, "dark", Matrix.Diagonal((0.72, 0.62, 1.15, 1)), 24, 14)
    e.lathe([(0.0235, 0.018), (0.0245, 0.027), (0.0185, 0.0285), (0.0175, 0.02)], "glow", 24, AHEAD); e.lathe([(0.0165, 0.018), (0.013, 0.030), (0.001, 0.034)], "lens", 20, AHEAD); e.done(); return root


def lid():
    """Hung from above, on an arm."""
    root = bpy.data.objects.new("Lid", None); bpy.context.collection.objects.link(root); down = -0.74; R = 0.27
    b = Form("Body", root); AT = Matrix.Translation((0, 0, down)); ASIDE = Matrix.Rotation(math.pi / 2, 4, "Y")
    b.lathe([(0.13, -0.05), (0.14, -0.035), (0.13, 0.0)], "iron", 8, smooth=False); b.pipe([(0, 0, -0.04), (0, -0.02, -0.16), (0, -0.15, -0.30), (0, -0.25, -0.46), (0, -0.25, -0.60), (0, -0.20, -0.70)], 0.034, "iron", 8)
    b.pipe([(0.05, 0, -0.04), (0.13, -0.10, -0.24), (0.10, -0.27, -0.44), (0.05, -0.27, -0.66)], 0.012, "rust"); b.pipe([(-0.05, 0, -0.04), (-0.10, -0.14, -0.30), (-0.12, -0.28, -0.50), (-0.05, -0.27, -0.68)], 0.010, "rust")
    back = AT @ Matrix.Rotation(math.pi / 2, 4, "X"); b.ball(R, "iron", back, 20, 7, False, -12, 90)
    b.lathe([(R * 1.00, -0.075), (R * 1.13, -0.060), (R * 1.15, 0.0), (R * 1.08, 0.030), (R * 0.97, 0.030)], "iron", 20, AT @ AHEAD @ Matrix.Translation((0, 0, 0.035)), False)
    for k in range(10):
        a = TAU * (k + 0.5) / 10; b.ball(0.017, "rust", AT @ Matrix.Translation((R * 1.10 * math.cos(a), 0.075, R * 1.10 * math.sin(a))), 8, 5)
    for s in (-1, 1): b.lathe([(0.055, 0.0), (0.060, 0.03), (0.045, 0.055), (0.018, 0.060)], "rust", 10, AT @ Matrix.Translation((s * R * 1.10, 0.02, 0)) @ (ASIDE if s > 0 else Matrix.Rotation(-math.pi / 2, 4, "Y")), False)
    low = Form("Jaw", root, (0, 0, down)); half_shell(low, R * 1.05, "iron", -80, -42); low.done(); b.done()
    up = Form("Brow", root, (0, 0, down)); half_shell(up, R * 1.08, "iron", -46, 78); up.pipe([(R * 1.09 * math.cos(math.radians(t)), R * 1.09 * math.sin(math.radians(t)) * math.cos(math.radians(-46)), R * 1.09 * math.sin(math.radians(t)) * math.sin(math.radians(-46))) for t in range(8, 173, 12)], 0.017, "rust"); up.done()
    e = Form("Eye", root, (0, 0, down)); e.ball(R * 0.90, "amber", n=28, rings=16); z = R * 0.90
    e.lathe([(R * 0.50, z * 0.80), (R * 0.52, z * 0.90), (R * 0.44, z * 0.94), (R * 0.42, z * 0.86)], "iron", 20, AHEAD, False); e.lathe([(R * 0.40, z * 0.88), (R * 0.39, z * 0.935), (R * 0.31, z * 0.95), (R * 0.30, z * 0.90)], "glow", 24, AHEAD); e.lathe([(R * 0.29, z * 0.89), (R * 0.25, z * 0.97), (0.001, z * 1.03)], "dark", 20, AHEAD); e.done()
    return root


def post():
    """As tall as a man, and its upper half turns. The eye sits in a niche cut into it."""
    root = bpy.data.objects.new("Post", None); bpy.context.collection.objects.link(root); R, SEAM, TOP, AT = 0.135, 1.16, 1.86, 1.60
    b = Form("Body", root)
    b.lathe([(R * 1.22, 0.0), (R * 1.22, 0.012), (R * 1.04, 0.022), (R * 1.04, 0.05)], "iron", 40); b.lathe([(R - 0.004, 0.05), (R, 0.056), (R, SEAM - 0.012), (R - 0.005, SEAM - 0.006)], "ochre", 48)
    b.lathe([(R - 0.018, SEAM - 0.01), (R - 0.018, SEAM + 0.01)], "dark", 40); b.ring(R - 0.016, 0.0045, "glow", Matrix.Translation((0, 0, SEAM)), 56, 6); b.done()
    h = Form("Head", root, (0, 0, SEAM)); h.lathe([(R - 0.005, 0.006), (R, 0.012), (R, TOP - SEAM - 0.012), (R - 0.004, TOP - SEAM - 0.004), (R - 0.012, TOP - SEAM)], "ochre", 72); head = h.done()
    w, half = 0.074, 0.085
    def outline(k, n=14): return [(w * k * math.cos(math.pi * i / n), half + w * k * math.sin(math.pi * i / n)) for i in range(n + 1)] + [(w * k * math.cos(math.pi + math.pi * i / n), -half + w * k * math.sin(math.pi + math.pi * i / n)) for i in range(n + 1)]
    def deep(x, y): return (x[0], y, AT - SEAM + x[1])
    c = Form("Cut", None); o = outline(1.0); m = len(o)
    c.add([deep(p, 0.005) for p in o] + [deep(p, 0.30) for p in o], [tuple(range(m)), tuple(range(m, 2 * m))] + [(i, (i + 1) % m, m + (i + 1) % m, m + i) for i in range(m)], "dark", False); cut = c.done(); cut.location = (0, 0, SEAM)
    mod = head.modifiers.new("niche", "BOOLEAN"); mod.object = cut; mod.solver = "EXACT"; mod.operation = "DIFFERENCE"
    bpy.context.view_layer.objects.active = head; head.select_set(True); bpy.ops.object.modifier_apply(modifier="niche"); bpy.data.objects.remove(cut)
    rim = Form("Rim", head)
    skin = lambda x: math.sqrt(R * R - x * x)
    inner, outer = outline(0.97), outline(1.07)
    rim.add([(p[0], skin(p[0]) + 0.003, AT - SEAM + p[1]) for p in outer] + [(p[0], skin(p[0]) + 0.003, AT - SEAM + p[1]) for p in inner] + [(p[0], skin(p[0]) - 0.02, AT - SEAM + p[1]) for p in inner],
        [(i, (i + 1) % m, m + (i + 1) % m, m + i) for i in range(m)] + [(m + i, m + (i + 1) % m, 2 * m + (i + 1) % m, 2 * m + i) for i in range(m)], "iron", False); rim.done()
    eye(0.066, head, (0, 0.062, AT - SEAM)); return root


def half_shell(form, r, name, low, high, n=14, rings=6):
    """Part of a ball before the face, between two heights in degrees, its poles to the left and right."""
    v = []
    for j in range(rings + 1):
        t = math.radians(low + (high - low) * j / rings)
        for i in range(n + 1):
            a = math.pi * i / n; v.append((r * math.cos(a), r * math.sin(a) * math.cos(t), r * math.sin(a) * math.sin(t)))
    m = len(v); v += [tuple(c * 0.955 for c in p) for p in v]; w = n + 1
    f = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(rings) for i in range(n)]
    f += [(m + (j + 1) * w + i, m + (j + 1) * w + i + 1, m + j * w + i + 1, m + j * w + i) for j in range(rings) for i in range(n)]
    f += [(i + 1, i, m + i, m + i + 1) for i in range(n)] + [(rings * w + i, rings * w + i + 1, m + rings * w + i + 1, m + rings * w + i) for i in range(n)]
    form.add(v, f, name, False)


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(root, name):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_apply=False, export_morph=True, export_morph_normal=True, export_animations=False, export_cameras=False, export_lights=False)
    print("WATCHER", name, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "faces")


def preview(name, middle, far, pose):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 48; s.cycles.use_denoising = True; s.render.resolution_x = 620; s.render.resolution_y = 900; s.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.19, 0.24, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    for at, size, power, c in (((1.6, 2.2, 2.2), 1.4, 85, (1, .93, .84)), ((-2.2, 1.2, 0.6), 1.2, 40, (.55, .8, 1)), ((0.4, -2.0, 1.8), 1.0, 70, (1, .55, .75))):
        l = bpy.data.lights.new("l", "AREA"); l.size = size; l.energy = power * far * far * 0.25; l.color = c; o = bpy.data.objects.new("l", l); bpy.context.collection.objects.link(o); o.location = Vector(middle) + Vector(at) * far * 0.6; o.rotation_euler = (Vector(middle) - o.location).to_track_quat("-Z", "Y").to_euler()
    c = bpy.data.cameras.new("c"); c.lens = 70; o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); s.camera = o
    for tag, do, side in pose:
        do(); d = Vector((0.55, 1.0, 0.16)) if side > 0 else Vector((0.55, -1.0, 0.10)); o.location = Vector(middle) + d.normalized() * far; o.rotation_euler = (Vector(middle) - o.location).to_track_quat("-Z", "Y").to_euler(); s.render.filepath = os.path.join(PREVIEW, f"{name}_{tag}.png"); bpy.ops.render.render(write_still=True)


def get(n): return bpy.data.objects[n]
def petal_open(v):
    for n in ("PetalsOuter", "PetalsInner"): get(n).data.shape_keys.key_blocks["open"].value = v
def turn(n, x=0, z=0): get(n).rotation_euler = (math.radians(x), 0, math.radians(z))


ALL = {
    "bloom": (bloom, (0, 0, -0.68), 1.75, [("shut", lambda: petal_open(0), 1), ("open", lambda: (petal_open(1), turn("Eye", -18, -24)), 1)]),
    "pearl": (pearl, (0, 0, 1.98), 2.5, [("idle", lambda: turn("Eye", 0, 40), 1), ("sees", lambda: turn("Eye", -6, -26), 1)]),
    "comb": (comb, (0, -0.1, 0.12), 2.1, [("sees", lambda: None, -1)]),
    "reed": (reed, (0, 0, 1.22), 5.6, [("sees", lambda: None, 1)]),
    "post": (post, (0, 0, 1.45), 2.9, [("away", lambda: turn("Head", 0, 62), 1), ("sees", lambda: turn("Head", 0, -26), 1)]),
    "lid": (lid, (0, 0, -0.55), 2.5, [("sleeps", lambda: None, 1), ("wakes", lambda: (turn("Brow", 66), turn("Eye", -8, -20)), 1)]),
}
only = ARGS[2:] or list(ALL)
for name in only:
    clear(); make, middle, far, pose = ALL[name]; export(make(), name)
    if PREVIEW: os.makedirs(PREVIEW, exist_ok=True); preview(name, middle, far, pose)

# From a street of the kit to what the game loads: three levels of detail of every group, and in every corner how
# much light falls there. Cycles knows that better than any screen effect, and it costs the game nothing.
#
#   blender -b -P tools/street_kit/bake.py -- piece=bimini_line [samples=96] [only=north_0,ground]
#   godot --headless --script res://tools/street_kit/pack_cli.gd -- bimini_line
#
# Three lights are baked apart, for the hours change them apart: the warm one of everything that burns in the street
# (red, green, blue), the cold one of the floodlights over it (one number) and how much of the sky gets there (one
# number, 1 in the open). A face that gets none of them is a face nobody sees, and is left out.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib, json, struct, time
import numpy as np
import kit
from kit import *

arg = dict(a.split('=') for a in sys.argv[sys.argv.index('--') + 1:]) if '--' in sys.argv else {}
PIECE = importlib.import_module(arg.get('piece', 'bimini_line')); SAMPLES = int(arg.get('samples', 96)); OUT = BUILD + arg.get('piece', 'bimini_line') + '/'
ONLY = arg['only'].split(',') if 'only' in arg else None
# How far apart light is asked for on a big face, by level of detail, metres; a floor shows more of it.
CELL = (.85, 2.4, 6.0); FLOOR_CELL = (.45, 1.2, 4.0)
# Narrower than this a face has one light across, and if it is no longer either, one light at all.
NARROW = .36


class Faces:
    """The faces of a group cut into cells, and the points where light is asked for."""

    def __init__(s): s.points, s.normals, s.cells = [], [], []

    def ask(s, p, n): s.points.append(p); s.normals.append(n); return len(s.points) - 1

    def add(s, corners, material, detail):
        c = np.asarray(corners, float); n = np.zeros(3)
        for i in range(len(c)): n += np.cross(c[i] - c[0], c[(i + 1) % len(c)] - c[0])
        L = np.linalg.norm(n)
        if L < 1e-9: return
        n /= L; middle = c.mean(0)
        if len(c) != 4:
            asked = [s.ask(p + (middle - p) * .25, n) for p in c] if L > .3 else [s.ask(middle, n)] * len(c)
            s.cells += [((c[0], c[i], c[i + 1]), n, (asked[0], asked[i], asked[i + 1]), material) for i in range(1, len(c) - 1)]; return
        a = max(np.linalg.norm(c[1] - c[0]), np.linalg.norm(c[2] - c[3])); b = max(np.linalg.norm(c[3] - c[0]), np.linalg.norm(c[2] - c[1])); step = (FLOOR_CELL if n[2] > .9 else CELL)[detail]
        na, nb = (max(1, int(np.ceil(v / step - .2))) for v in (a, b)); at = lambda u, v: (c[0] * (1 - u) + c[1] * u) * (1 - v) + (c[3] * (1 - u) + c[2] * u) * v
        # A corner lies on its neighbours: light is asked for a little further in.
        ia, ib = min(.05 / max(a, 1e-6), .5 / na, .25), min(.05 / max(b, 1e-6), .5 / nb, .25); us = np.linspace(0, 1, na + 1); vs = np.linspace(0, 1, nb + 1); inner = lambda t, e: min(max(t, e), 1 - e); asked = {}
        for i, u in enumerate(us):
            for j, v in enumerate(vs):
                key = (0 if a < NARROW else i, 0 if b < NARROW else j)
                if key not in asked: asked[key] = s.ask(at(.5 if a < NARROW else inner(u, ia), .5 if b < NARROW else inner(v, ib)), n)
        ask = lambda i, j: asked[(0 if a < NARROW else i, 0 if b < NARROW else j)]
        for i in range(na):
            for j in range(nb): s.cells.append(((at(us[i], vs[j]), at(us[i + 1], vs[j]), at(us[i + 1], vs[j + 1]), at(us[i], vs[j + 1])), n, (ask(i, j), ask(i + 1, j), ask(i + 1, j + 1), ask(i, j + 1)), material))


def light_at(points, normals, samples, size=.012, lift=.006):
    """What falls on each point, as the brightness of something white there. The points become tiny triangles, and Cycles bakes them."""
    n = len(points); P = np.asarray(points, float); N_ = np.asarray(normals, float); h = np.where(np.abs(N_[:, 2:3]) < .9, np.array([[0, 0, 1.0]]), np.array([[1.0, 0, 0]])); u = np.cross(N_, h); u /= np.linalg.norm(u, axis=1)[:, None]; v = np.cross(N_, u); c = P + N_ * lift
    V = np.stack([c + u * size, c - u * size * .5 + v * size * .866, c - u * size * .5 - v * size * .866], 1).reshape(-1, 3)
    me = bpy.data.meshes.new('probe'); me.vertices.add(3 * n); me.vertices.foreach_set('co', V.astype(np.float32).ravel()); me.loops.add(3 * n); me.loops.foreach_set('vertex_index', np.arange(3 * n, dtype=np.int32)); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(0, 3 * n, 3, dtype=np.int32)); me.polygons.foreach_set('loop_total', np.full(n, 3, dtype=np.int32)); me.update(calc_edges=True)
    m = bpy.data.materials.new('probe'); m.use_nodes = True; me.materials.append(m); b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (1, 1, 1, 1); b.inputs['Specular IOR Level'].default_value = 0
    me.color_attributes.active_color = me.color_attributes.new('Light', 'FLOAT_COLOR', 'CORNER'); o = bpy.data.objects.new('probe', me); sc = bpy.context.scene; sc.collection.objects.link(o); o.visible_shadow = False
    sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.device = 'CPU'; cy.samples = samples; cy.use_adaptive_sampling = False; cy.max_bounces = 4; cy.diffuse_bounces = 3; cy.caustics_reflective = cy.caustics_refractive = False; cy.sample_clamp_indirect = 3.0; cy.use_light_tree = True
    for q in bpy.context.view_layer.objects: q.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, target='VERTEX_COLORS')
    got = np.empty(3 * n * 4, np.float32); me.color_attributes['Light'].data.foreach_get('color', got); bpy.data.objects.remove(o); bpy.data.meshes.remove(me); bpy.data.materials.remove(m); return got.reshape(n, 3, 4)[:, :, :3].mean(1)


def make(k, detail):
    kit.DETAIL, kit.DRAWS, kit.HELD = detail, detail == 0, []; PIECE.build(k); groups = {}
    for group, v, faces, materials, both in kit.HELD:
        if ONLY and group not in ONLY: continue
        f = groups.setdefault(group, Faces())
        for face, material, two in zip(faces, materials, both):
            c = [v[i] for i in face]; f.add(c, material, detail)
            if two and abs(c[0][2] - c[1][2]) + abs(c[1][2] - c[2][2]) > 1e-4: f.add(c[::-1], material, detail)
    return groups


def write(path, cells, warm, cold, sky, names):
    """Corners that share a cell's side share a vertex. Godot's axes: x along, y up, -z across."""
    P, N_, C, K, I = [], [], [], [], []; seen = {}
    for corners, n, asked, material in cells:
        w = [warm[a] for a in asked]; s = [(cold[a], sky[a]) for a in asked]; dark = [x.max() < 1e-5 and max(y) < 1e-5 for x, y in zip(w, s)]
        if all(dark): continue
        if any(dark): ok = [i for i in range(len(asked)) if not dark[i]]; mw = np.mean([w[i] for i in ok], 0); ms = np.mean([s[i] for i in ok], 0); w = [mw if d else x for x, d in zip(w, dark)]; s = [ms if d else x for x, d in zip(s, dark)]
        code = names.index(material); ids = []; bits = lambda x, top: int(round(255 * min(1.0, math.sqrt(max(0.0, x) / top))))
        for p, wi, (ci, si) in zip(corners, w, s):
            col = tuple(bits(x, WARM_TOP) for x in wi) + (bits(si, 1.0),); chill = bits(ci, COLD_TOP)
            key = (round(p[0], 4), round(p[1], 4), round(p[2], 4), round(n[0], 3), round(n[1], 3), round(n[2], 3), code, col, chill)
            if key not in seen: seen[key] = len(P); P.append((p[0], p[2], -p[1])); N_.append((n[0], n[2], -n[1])); C.append(col); K.append((code, chill))
            ids.append(seen[key])
        # The engine wants the front of a triangle to go round with the clock.
        for i in range(1, len(ids) - 1): I += [ids[0], ids[i + 1], ids[i]]
    with open(path, 'wb') as f:
        f.write(struct.pack('<ii', len(P), len(I))); f.write(np.asarray(P, np.float32).tobytes()); f.write(np.asarray(N_, np.float32).tobytes()); f.write(np.asarray(C, np.uint8).tobytes()); f.write(np.asarray(K, np.uint8).tobytes()); f.write(np.asarray(I, np.int32).tobytes())
    return len(P), len(I) // 3


# White next to a lit canopy is brighter than one: this much of it fits in eight bits, by its square root.
WARM_TOP = 6.0; COLD_TOP = 4.0


def only(what):
    """Which light there is: 'warm', 'cold' or 'sky'."""
    for o in bpy.data.objects:
        if o.type == 'LIGHT': o.hide_render = what == 'sky' or (what == 'cold') != bool(o.get('cold'))
    for m in bpy.data.materials:
        for node in (m.node_tree.nodes if m.node_tree else ()):
            if node.type == 'EMISSION' and what != 'warm':
                for link in list(node.inputs['Strength'].links): m.node_tree.links.remove(link)
                node.inputs['Strength'].default_value = 0.0
    b = bpy.context.scene.world.node_tree.nodes['Background']; b.inputs[0].default_value = (1, 1, 1, 1); b.inputs[1].default_value = 1.0 if what == 'sky' else 0.0

if __name__ == '__main__':
    t0 = time.time(); begin((0, 0, 0), 0.0); k = Kit(); os.makedirs(OUT, exist_ok=True); levels = [make(k, d) for d in (0, 1, 2)]; names = list(PAINTS); print('made in %.1f s' % (time.time() - t0))
    order = [(d, g) for d in (0, 1, 2) for g in levels[d]]; points = [p for d, g in order for p in levels[d][g].points]; normals = [p for d, g in order for p in levels[d][g].normals]; print(len(points), 'points')
    got = {}
    for what in ('warm', 'cold', 'sky'): t = time.time(); only(what); got[what] = light_at(points, normals, SAMPLES); print('%s %.1f s' % (what, time.time() - t), flush=True)
    warm, cold, sky = got['warm'], got['cold'].mean(1), got['sky'].mean(1); start = 0; report = {}
    for d, g in order:
        f = levels[d][g]; n = len(f.points); q = slice(start, start + n); report.setdefault(g, []).append(write(OUT + '%s_%d.bin' % (g, d), f.cells, warm[q], cold[q], sky[q], names)); start += n
    json.dump({'groups': list(report), 'warm_top': WARM_TOP, 'cold_top': COLD_TOP, 'paints': [dict(PAINTS[n], name=n) for n in names]}, open(OUT + 'piece.json', 'w'), indent=1)
    for g, q in report.items(): print('%-10s' % g, '  '.join('%6d v %6d t' % x for x in q))
    print('all', [sum(q[d][1] for q in report.values()) for d in (0, 1, 2)], 'triangles, %.1f s' % (time.time() - t0))

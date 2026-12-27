# The shelf: the outer street cut into the hill, on the real heights of the island, with the real towers
# out on the ice. Uphill a wall with a gutter at its foot and houses on it, downhill houses on legs.
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import numpy as np
from mathutils import noise as mnoise, kdtree
arg = dict(a.split('=') for a in sys.argv[sys.argv.index('--') + 1:]) if '--' in sys.argv else {}
W, H, S = int(arg.get('w', 960)), int(arg.get('h', 540)), int(arg.get('s', 20)); OUT = os.path.abspath(arg.get('out', BUILD + 'shelf.png')); PI = math.pi
HG = np.fromfile(BUILD + 'heights.f32', '<f4').reshape(701, 701); J = np.array(json.load(open(HERE + '/island_streets.json'))['shelf']); Q = J[:, [0, 2]]; Y = J[:, 1]
at_i, way = int(arg.get('i', 1848)), int(arg.get('way', -1)); LONG = 420


def ground(x, z):
    gx = np.clip((np.asarray(x, float) + 1750) / 5, 0, 699.99); gz = np.clip((np.asarray(z, float) + 1750) / 5, 0, 699.99); ix = gx.astype(int); iz = gz.astype(int); fx = gx - ix; fz = gz - iz
    return (HG[iz, ix] * (1 - fx) + HG[iz, ix + 1] * fx) * (1 - fz) + (HG[iz + 1, ix] * (1 - fx) + HG[iz + 1, ix + 1] * fx) * fz


# the street from 60 m behind the camera to LONG ahead, in a frame of its own: X ahead, Y uphill, Z over the street here
idx = [(at_i + way * k) % len(Q) for k in range(-15, LONG // 4 + 1)]; C = Q[at_i]; lv0 = Y[at_i]; f = Q[(at_i + way * 3) % len(Q)] - C; f = f / np.linalg.norm(f); l = np.array([f[1], -f[0]])
to = lambda p: np.stack([(p - C) @ f, (p - C) @ l], -1); back = lambda X, Yb: (C[0] + X * f[0] + Yb * l[0], C[1] + X * f[1] + Yb * l[1])
raw = to(Q[idx]); lev = Y[idx] - lv0; s4 = np.arange(len(raw)) * 4.0 - 60; fine = np.arange(-58, LONG - 2, 1.0); path = np.stack([np.interp(fine, s4, raw[:, 0]), np.interp(fine, s4, raw[:, 1])], 1); level = np.interp(fine, s4, lev)
for _ in range(10): path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
tan = np.gradient(path, axis=0); tan /= np.linalg.norm(tan, axis=1)[:, None]; left = np.stack([-tan[:, 1], tan[:, 0]], 1)
K = kdtree.KDTree(len(path)); [K.insert((p[0], p[1], 0), i) for i, p in enumerate(path)]; K.balance()


def on(d, s=0.0, z=0.0):
    i = min(max(d + 58, 0), len(path) - 1.001); a = int(i); t = i - a; p = path[a] * (1 - t) + path[a + 1] * t; n = left[a] * (1 - t) + left[a + 1] * t; return Vector((p[0] + n[0] * s, p[1] + n[1] * s, level[a] * (1 - t) + level[a + 1] * t + z))


def yaw(d): i = min(max(int(d + 58), 0), len(path) - 1); return math.atan2(tan[i][1], tan[i][0])


begin((.27, .345, .375), 1.0); k = Kit(); k.street_power = 3800; r = random.Random(5)
STREET, WALL, TERRACE, DEEP = 3.6, 4.5, 6.4, 19.0
# where houses stand on the wall: from, to along the street; between them the bare hill comes down to it
TOP = [(-38, 31), (36, 74), (92, 134), (150, 196), (214, 262), (280, 330)]; STAIRS = (33.5, 143)
in_top = lambda d: any(a <= d <= b for a, b in TOP)


def rocky(X, Yb, n, steep):
    v = Vector((X * .055, Yb * .055, 3.1)); a = mnoise.hetero_terrain(v, .9, 2.1, 5, .75, noise_basis='VORONOI_F2F1'); b = mnoise.noise(Vector((X * .19, Yb * .19, 7.7))); return (a * 1.5 + b * .9 - 1.0) * (.5 + 1.5 * steep)


def hill(X, Yb):
    """Height of the finished hill: the island as it is, broken into rock, with the shelf and the terraces cut in."""
    x, z = back(X, Yb); n = float(ground(x, z)) - lv0; e = 3.0; gx = float(ground(*back(X + e, Yb)) - ground(*back(X - e, Yb))) / (2 * e); gy = float(ground(*back(X, Yb + e)) - ground(*back(X, Yb - e))) / (2 * e); st = min(1.4, math.hypot(gx, gy))
    q, i, dist = K.find((X, Yb, 0)); p = path[i]; s = (X - p[0]) * left[i][0] + (Yb - p[1]) * left[i][1]; d = i - 58; L = level[i]; y = n + rocky(X, Yb, n, st) * min(1.0, max(0.0, (abs(s) - 5) / 7))
    if dist > 60: return y
    if -4.6 <= s <= WALL + 2.4: return L - .5
    if s > WALL:
        if in_top(d): edge = max(0.0, min(1.0, (s - DEEP) / 3.0)); return (L + TERRACE - .1) * (1 - edge) + max(y, L + TERRACE) * edge
        return max(L + 2.4, y) if s < WALL + 6 else y
    t = min(1.0, (-s - 4.6) / 5.0); return min(y, L - .5 - t * 2.5) if s > -12 else min(y, L - 3.0)


def sheet(name, x0, x1, y0, y1, step_, fn, m, drop=None):
    xs = np.arange(x0, x1 + .1, step_); ys = np.arange(y0, y1 + .1, step_); v = [(x, y, fn(x, y)) for y in ys for x in xs]; n = len(xs); fc = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(len(ys) - 1) for i in range(n - 1) if drop is None or not drop(xs[i], ys[j])]
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], fc); me.materials.append(m); me.update(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


R = rock('rock'); near = (-40, 330, -120, 150)
sheet('hill', *near, 1.6 if W > 1200 else 2.2, hill, R)
sheet('island', -400, 1500, -900, 1500, 12.0, lambda x, y: float(ground(*back(x, y))) - lv0 + rocky(x, y, 0, .8) * 1.5 - (30.0 if near[0] - 2 < x < near[1] + 2 and near[2] - 2 < y < near[3] + 2 else 0), R)

# the street itself: slabs, a gutter under the wall, a kerb over the drop
def ribbon(p, s0, s1, z0, z1, a, b, m, step_=2.0):
    n = int(round((b - a) / step_)); c = [(on(a + (b - a) * i / n, s0), on(a + (b - a) * i / n, s1)) for i in range(n + 1)]; v = []
    for u, w in c: v += [u + Vector((0, 0, z0)), w + Vector((0, 0, z0)), w + Vector((0, 0, z1)), u + Vector((0, 0, z1))]
    fc = [(i * 4 + 3, i * 4 + 2, i * 4 + 6, i * 4 + 7) for i in range(n)] + [(i * 4 + 2, i * 4 + 1, i * 4 + 5, i * 4 + 6) for i in range(n)] + [(i * 4, i * 4 + 3, i * 4 + 7, i * 4 + 4) for i in range(n)] + [(i * 4 + 1, i * 4, i * 4 + 4, i * 4 + 5) for i in range(n)]; p.add(v, fc, m)


g = Part('street'); END = 330
ribbon(g, -3.9, 2.95, -.5, 0, -40, END, k.paving); ribbon(g, 2.95, 3.20, -.6, .03, -40, END, k.pale); ribbon(g, 3.20, 4.20, -.7, -.13, -40, END, k.water); ribbon(g, 4.20, 4.45, -.6, .10, -40, END, k.stone); ribbon(g, -4.35, -3.9, -.9, .16, -40, END, k.stone); ribbon(g, -4.7, -4.35, -2.4, -.05, -40, END, k.heavy)
for i in range(-14, 150):
    d = i * 1.0
    if (i // 4) % 3 == 0 or 30 < d < 37: q = Matrix.Translation(on(d, 3.70)) @ Matrix.Rotation(yaw(d), 4, 'Z'); [g.box(-.46 + j * .145, -.56, -.03, -.41 + j * .145, .54, .03, k.rust, q) for j in range(7)]; [g.box(-.5, e, -.02, .5, e + .06, .035, k.rust, q) for e in (-.56, .48)]
    elif (i // 4) % 3 == 1 and i % 4 < 2 and d > 4: q = Matrix.Translation(on(d, 3.70)) @ Matrix.Rotation(yaw(d), 4, 'Z'); g.box(-.48, -.60, -.05, .48, .58, .07, k.pale, q)
g.done()


def top_of_wall(d):
    if in_top(d): return TERRACE
    p = on(d, WALL + 3.4); return max(2.6, hill(p.x, p.y) - p.z + .6)


w = Part('wall'); step_ = 2.0
for i in range(int(END / step_) + 16):
    d = -32 + i * step_
    if any(abs(d + 1 - s) < 1.7 for s in STAIRS): continue
    a, b = on(d, WALL - .1), on(d + step_, WALL - .1); ha, hb = top_of_wall(d), top_of_wall(d + step_); n1 = on(d, WALL + .9) - on(d, WALL - .1); n1.normalize(); lean = .075
    v = [a + Vector((0, 0, -.6)), b + Vector((0, 0, -.6)), b + n1 * hb * lean + Vector((0, 0, hb)), a + n1 * ha * lean + Vector((0, 0, ha)), a + n1 * 3.4 + Vector((0, 0, -.6)), b + n1 * 3.4 + Vector((0, 0, -.6)), b + n1 * 3.4 + Vector((0, 0, hb)), a + n1 * 3.4 + Vector((0, 0, ha))]
    w.add(v, [(0, 1, 2, 3), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)], k.wall[(i // 6) % 3 if (i // 6) % 4 else 0]); c = [a + n1 * (ha * lean - .16) + Vector((0, 0, ha)), b + n1 * (hb * lean - .16) + Vector((0, 0, hb))]; w.add([c[0], c[1], c[1] + n1 * 3.2, c[0] + n1 * 3.2] + [p + Vector((0, 0, .24)) for p in (c[0], c[1], c[1] + n1 * 3.2, c[0] + n1 * 3.2)], [(0, 1, 5, 4), (4, 5, 6, 7), (0, 3, 2, 1), (1, 2, 6, 5), (3, 0, 4, 7)], k.stone)
    q = Matrix.Translation(on(d, WALL - .1)) @ Matrix.Rotation(yaw(d), 4, 'Z')
    if i % 3 == 0 and ha > 3.5: w.prism([(-.85, -.6), (.3, -.6), (.3 + ha * lean, ha - .3), (.05, ha - .3)], -.42, .42, k.stone, q)
    elif ha > 2.8 and d < 200:
        for zz in (1.1, 2.9, 4.7):
            if zz < ha - .6: w.tube([(.7, .4, zz), (.7, -.16, zz - .05)], .07, k.pipe[1], q, 7)
w.done()

# what the hill gives up runs out of the wall into the gutter; lamps on the wall between
fl = Part('water of the hill')
for d in (.9, 6.9, 12.2, 27.6, 44, 52, 66, 84, 98):
    q = Matrix.Translation(on(d, WALL - .1)) @ Matrix.Rotation(yaw(d), 4, 'Z'); z = 1.55 if d < 60 else 2.2; fl.tube([(0, .6, z + .12), (0, -.34, z)], .15, k.pipe[1], q, 12); fl.tube([(0, -.30, z), (0, -.40, z)], .185, k.iron, q, 12)
    for j, (a, b, c) in enumerate(((-.40, 0, .10), (-.46, -.25, .11), (-.55, -.9, .13), (-.62, -z - .12, .19))): 
        if j: a0, b0, c0 = last; fl.add([q @ Vector(v) for v in ((-c0, a0, z + b0), (c0, a0, z + b0), (c, a, z + b), (-c, a, z + b))], [(0, 1, 2, 3)], k.fall)
        last = (a, b, c)
    fl.box(-.16, .02, .0, .16, .06, z - .1, k.dark, q)
for d in (2.3, 9.4, 30, 47, 56, 70, 90, 110): 
    q = Matrix.Translation(on(d, WALL - .1)) @ Matrix.Rotation(yaw(d), 4, 'Z'); fl.box(-.22, -.18, 3.0, .22, .05, 3.24, k.iron, q); fl.box(-.17, -.15, 2.94, .17, .02, 3.0, k.lamp, q); L = bpy.data.lights.new('wall lamp', 'POINT'); L.energy = 330; L.color = (1.0, .64, .30); L.shadow_soft_size = .15; o = bpy.data.objects.new('wall lamp', L); bpy.context.scene.collection.objects.link(o); o.matrix_world = q @ Matrix.Translation((0, -.45, 2.8))
fl.done()

# stairs along the wall: from the street up to the walk, over the gutter
sw = Part('stairs along the wall'); a, n = 13.5, 24
for i in range(n):
    q = Matrix.Translation(on(a + i * .5, WALL - .15)) @ Matrix.Rotation(yaw(a + i * .5), 4, 'Z'); zt = (i + 1) * TERRACE / n; sw.box(0, -1.75, max(-.05, zt - 1.0), .52, 0, zt, k.floor, q); sw.box(0, -1.95, max(-.05, zt - 1.15), .52, -1.75, zt + .10, k.stone, q)
    if i % 2 == 0: sw.bar(q @ Vector((.1, -1.85, zt)), q @ Vector((.1, -1.85, zt + 1.0)), .05, k.rust)
    if i > 9 and i % 5 == 0: sw.box(0, -1.9, -.05, .5, -1.45, zt - .9, k.stone, q)
top = [on(a + i * .5, WALL - 2.0, (i + 1) * TERRACE / n + 1.0) for i in range(0, n, 2)] + [on(a + n * .5, WALL - 2.0, TERRACE + 1.0)]; sw.tube(top, .035, k.rust, None, 6); q = Matrix.Translation(on(a + n * .5, WALL - .15)) @ Matrix.Rotation(yaw(a + n * .5), 4, 'Z'); sw.box(0, -1.95, TERRACE - .5, 2.4, .6, TERRACE, k.stone, q); sw.rail([(0, -1.85, TERRACE), (2.3, -1.85, TERRACE), (2.3, .1, TERRACE)], k.rust, q); sw.bar((2.1, -1.7, -.1), (2.1, -1.7, TERRACE - .4), .3, k.stone, q); sw.done()

# a lattice of beams where nobody builds on the wall
b_ = Part('lattice')
for a, b in ((74, 92), (134, 150), (196, 214), (262, 280)):
    cols = [a + i * 2.4 for i in range(int((b - a) / 2.4) + 1)]; rows = [WALL + 1.6 + j * 2.4 for j in range(9)]; P_ = {(i, j): (lambda p: Vector((p.x, p.y, hill(p.x, p.y) + .12)))(on(d, s)) for i, d in enumerate(cols) for j, s in enumerate(rows)}
    for (i, j), p in P_.items():
        for n2 in ((i + 1, j), (i, j + 1)):
            if n2 in P_: b_.bar(p, P_[n2], .42, k.wall[1])
b_.done()
ch = Part('stepped channels')
for d in (35.2, 83, 142, 205, 271):
    pts = []; s0 = WALL + (.6 if not in_top(d) else DEEP)
    for j in range(60): p = on(d, s0 + j * 1.3); pts.append(Vector((p.x, p.y, hill(p.x, p.y) + .25)))
    for a, b in zip(pts, pts[1:]):
        t2 = (b - a); t2.z = 0; t2.normalize(); n2 = Vector((-t2.y, t2.x, 0)); hi = max(a.z, b.z); lo = min(a.z, b.z)
        ch.add([a - n2 * .75 + Vector((0, 0, lo - a.z)), a + n2 * .75 + Vector((0, 0, lo - a.z)), b + n2 * .75 + Vector((0, 0, lo - b.z)), b - n2 * .75 + Vector((0, 0, lo - b.z))], [(0, 1, 2, 3)], k.fall); ch.add([b - n2 * .75 + Vector((0, 0, lo - b.z)), b + n2 * .75 + Vector((0, 0, lo - b.z)), b + n2 * .75 + Vector((0, 0, hi - b.z)), b - n2 * .75 + Vector((0, 0, hi - b.z))], [(0, 1, 2, 3)], k.fall)
        for e_ in (-1, 1): ch.bar(a + n2 * e_ * .95 + Vector((0, 0, .1)), b + n2 * e_ * .95 + Vector((0, 0, .1)), .34, k.pale)
ch.done()

# stairs up through the wall, a stepped channel beside them
st = Part('stairs')
for d in STAIRS:
    q = Matrix.Translation(on(d, WALL - .4)) @ Matrix.Rotation(yaw(d) + PI / 2, 4, 'Z'); n = 26; run = 11.5
    for i in range(n): st.box(i * run / n, -1.05, -.6, (i + 1) * run / n + .02, 1.05, (i + 1) * TERRACE / n, k.floor, q); st.box(i * run / n, 1.2, -.6, (i + 1) * run / n + .02, 1.75, (i + 1) * TERRACE / n - .16, k.water, q)
    for y0, y1 in ((-1.45, -1.05), (1.05, 1.2), (1.75, 2.05)): st.prism([(-.2, -.6), (run + .4, -.6), (run + .4, TERRACE + .55), (-.2, .55)], y0, y1, k.stone, q, axis='y')
    st.rail([(0, -1.2, .7), (run, -1.2, TERRACE + .55)], k.rust, q, .75, 1.6)
    for i in range(16): st.box(run + .3 + i * .36, -1.05, TERRACE - 1, run + .7 + i * .36, 1.05, TERRACE + (i + 1) * .2, k.floor, q)
st.done()

NAMES = ['BROTH', 'WIRE', 'BEDS', 'TEA', 'FISH', 'BOOTS', 'PAWN', 'COAL', 'SOUP', 'ROPE', 'REPAIR', 'NOODLES']
def shops(n, sd): q = random.Random(sd); return tuple((q.choice(('counter', 'shut', 'door')), None) if q.random() < .5 else ('counter', q.choice(NAMES)) for _ in range(n))


# on the wall: a walk with a rail, houses behind it
up = Part('walk')
for a, b in TOP:
    ribbon(up, WALL + .2, WALL + 4.8, TERRACE - .3, TERRACE + .02, a - .5, b + .5, k.floor)
    for i in range(int((b - a) / 2)): d = a + i * 2; q = [on(d, WALL + .2, TERRACE), on(d + 2, WALL + .2, TERRACE)]; up.rail(q, k.rust, None, 1.05, 1.0)
    d = a + .5; n = 0
    while d < b - 8:
        w_ = r.choice((3.1, 3.4)); bays = 3 if b - d < 14 else r.choice((3, 4)); L = bays * w_
        if d + L > b + 1: break
        k.house(Matrix.Translation(on(d + L, WALL + 4.0, TERRACE)) @ Matrix.Rotation(yaw(d + L / 2) + PI, 4, 'Z'), bays, w_, r.choice((2, 3, 3, 4)) if d < 160 else r.choice((3, 4, 5)), 9.5, int(d) + 7, arcade=1.9, ground=3.5, shops=shops(3 if bays > 3 else 2, int(d)), canopy=('LONG LIGHT' if 36 <= d < 40 else None), lit=.55, pods=.3, cages=.35, big=d < 160); d += L + r.choice((.15, .15, 1.6)); n += 1
up.done()

# over the drop: houses on legs, their backs to the sea and to whoever looks across the gully
def legs(M, L, deep, z0):
    p = Part('legs')
    for x in np.arange(.5, L, 3.4):
        for y in (-1.2, -deep * .5, -deep + .4): c = M @ Vector((x, y, -.3)); g_ = hill(c.x, c.y) - c.z; p.bar((x, y, -.3), (x, y, g_ - 1), .42, k.rust, M);
        c = M @ Vector((x, -deep + .4, -.3)); h_ = hill(c.x, c.y) - c.z; p.bar((x, -deep + .4, h_ * .6), (x, -1.2, -.4), .22, k.rust, M); p.bar((x, -deep + .4, -.4), (x, -1.2, max(h_ * .7, -6)), .22, k.rust, M)
    p.box(0, -deep, -.7, L, .4, -.25, k.heavy, M); p.done()


d = float(arg.get('first', 62))
while d < 318:
    w_ = r.choice((3.2, 3.5)); bays = r.choice((3, 4, 4)); L = bays * w_; deep = r.choice((8.5, 10)); fl = r.choice((1, 2, 2, 3)); M = Matrix.Translation(on(d, -3.7)) @ Matrix.Rotation(yaw(d + L / 2), 4, 'Z'); sd = int(d) + 90
    k.house(M, bays, w_, fl, deep, sd, arcade=2.4, ground=3.7, shops=shops(3, sd), canopy=None if r.random() < .6 else r.choice(('ROOMS', 'BROTH', 'BATHS')), lit=.5, pods=.3, cages=.3, big=False); legs(M, L, deep, 0)
    bk = Part('back'); q = M @ place(L, -deep - .3, 0, PI); k.front(bk, bays, w_, fl + 1, .1, 3.0, q, random.Random(sd), k.wall[sd % 4], lit=.6, pods=.35, cages=.35); k.guts(bk, L, -1, 6, q, random.Random(sd), True); bk.done(); d += L + r.choice((.2, 3.5, 7))

# cells further up the hill and down it, each on a little wall or on legs
cell = Part('cells')
for i in range(150):
    d = r.uniform(20, 322); s = r.uniform(25, 95) if r.random() < .68 else -r.uniform(17, 46); p = on(d, s); z = hill(p.x, p.y) + (1.4 if s > 0 else 2.4); w_, dp, h_ = r.uniform(4, 8), r.uniform(4, 6), r.choice((2.7, 5.2, 5.2, 7.8)); q = Matrix.Translation((p.x, p.y, z)) @ Matrix.Rotation(yaw(d) + PI + r.uniform(-.25, .25), 4, 'Z'); m = r.choice(k.tin + k.wall + k.wall)
    cell.box(0, -dp, 0, w_, 0, h_, m, q); cell.box(-.3, -dp - .2, -4.5, w_ + .3, .7, 0, k.stone if s > 0 else k.rust, q); cell.box(-.2, -dp, h_, w_ + .2, .25, h_ + .25, r.choice(k.tin), q)
    for fl in range(int(h_ / 2.6)):
        for j in range(int(w_ / 2.4)): k.window(cell, .5 + j * 2.4, fl * 2.6 + .8, 1.2, 1.1, q @ place(0, .28), r.random() < .55, r, 0)
    if r.random() < .5: cell.rail([(-.2, .65, 0), (w_ + .2, .65, 0)], k.iron, q, 1.0, 1.2)
    if r.random() < .4: cell.tube([(w_ * .5, -dp * .5, h_), (w_ * .5, -dp * .5, h_ + 2.4)], .16, k.pipe[1], q, 8)
cell.done()

# at the edge: a rail, a bench, a stall, lamps, things
e = Part('edge');
for i in range(-9, 31): e.rail([on(i * 2, -4.1, .16), on(i * 2 + 2, -4.1, .16)], k.rust, None, 1.05, 1.0, .06)
for d in (15, 45, 82, 120, 160, 205, 250): k.lampost(e, 0, 0, Matrix.Translation(on(d, 3.1)) @ Matrix.Rotation(yaw(d) + PI, 4, 'Z'), 5.4, 1.7)
q = Matrix.Translation(on(17, -3.55)) @ Matrix.Rotation(yaw(17), 4, 'Z'); k.shop(e, 0, 4.4, .1, 2.35, q @ Matrix.Translation((0, .6, 0)), r, 'counter'); e.box(-.1, -1.5, 2.45, 4.5, .75, 2.6, k.tin[1], q); e.prism([(.5, 2.62), (2.35, 2.18), (2.35, 2.24), (.5, 2.7)], -.2, 4.6, k.tin[0], q); [e.bar((x, 2.2, 0), (x, 2.2, 2.2), .07, k.iron, q) for x in (0, 4.4)]; [k.stool(e, .6 + j * .8, 1.75, q) for j in range(5)]
[e.box(.3 + i * .9, 2.24, 1.86, 1.0 + i * .9, 2.28, 2.2, k.cloth[1], q) for i in range(5)]; k.word('SOUP', q @ place(2.2, .78, 2.62), .6, k.warm)
for d, s in ((12.6, -3.2), (24.5, -3.2), (29.5, 2.3), (41, 2.4), (50, -3.2), (58, 2.5)): k.clutter(e, 0, 0, Matrix.Translation(on(d, s)) @ Matrix.Rotation(yaw(d), 4, 'Z'), r, 6, 1.1)
e.tube([on(i * 4 - 30, WALL - .35, 5.05 if i * 4 - 30 < 74 else 5.05 if in_top(i * 4 - 30) else 2.4) for i in range(42)], .24, k.pipe[1], None, 10, 2.0, k.iron); e.tube([on(i * 4 - 30, WALL - .25, 4.5 if i * 4 - 30 < 74 else 4.5 if in_top(i * 4 - 30) else 1.9) for i in range(42)], .11, k.pipe[0], None, 8, 2.0, k.iron)
for i in range(18): d = r.uniform(4, 120); e.wire(on(d, 5, r.uniform(6, 9)), on(d + r.uniform(-4, 8), -4.2 if d > 62 else 3.1, r.uniform(5, 8)), k.dark, .5, .02)
e.done()

for i, (d, s, a) in enumerate(((7.5, 1.3, 1), (11, -1.6, 0), (13.5, .4, 0), (20.5, 1.5, 1), (24, -.6, 1), (27, 1.9, 0), (31, -1.8, 1), (35, .8, 0), (38, -2.2, 1), (44, 1.2, 1), (50, -.4, 0), (55, 1.4, 1), (63, .2, 0), (72, 1.0, 1), (80, -1, 0), (91, .6, 1), (104, 0, 0), (118, 1, 1))): p = on(d, s); person('walk', i * 5 + 2, p.x, p.y, p.z, yaw(d) + (PI if a else 0) + r.uniform(-.15, .15))
for j, i in ((0, 0), (1, 1), (3, 3)): p = q @ Vector((.6 + j * .8, 1.82, 0)); person('sit', i, p.x, p.y, p.z + .16, yaw(17) - PI / 2, i + 1)
p = q @ Vector((2.4, -.1, .1)); person('work', 0, p.x, p.y, p.z, yaw(17) + PI / 2, 6)
for d, s, a, i in ((9.2, -3.45, -1.5, 1), (10.1, -3.4, -1.9, 4), (34, 2.6, 2.6, 2), (35, 2.9, -1.2, 3), (26, 5.6, -1.4, 5), (47, 6, -1.6, 0), (58, 6.2, -1.4, 6)): p = on(d, s, TERRACE + .1 if s > 4.5 else 0); person('stand', i, p.x, p.y, p.z, yaw(d) + a)

# the frozen sea and the towers that stand in it

m, t = __import__('kit')._tree('ice'); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; v = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .028}, feature='DISTANCE_TO_EDGE').outputs[0]; v2 = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .11}, feature='DISTANCE_TO_EDGE').outputs[0]
c = mix(t, step(t, noise(t, p, .02, 4.0), .35, .65), (.30, .37, .40), (.48, .54, .56)); c = mix(t, mth(t, 'SUBTRACT', 1.0, step(t, v, .015, .05)), c, (.020, .045, .055)); c = mix(t, mth(t, 'MULTIPLY', mth(t, 'SUBTRACT', 1.0, step(t, v2, .01, .04)), .5), c, (.05, .09, .10)); ice = out(t, N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': .45}).outputs[0], m)
sp = Part('sea'); z = 45 - lv0; sp.add([(-3000, -5000, z), (5000, -5000, z), (5000, 5000, z), (-3000, 5000, z)], [(0, 1, 2, 3)], ice); sp.done()
tw = Part('towers'); line = [glow('line_amber', (1.0, .42, .10), 1.6, uneven=0), glow('line_teal', (.2, .8, .75), 1.1, uneven=0)]; rn = random.Random(3)
for x, zc, sx, sz, y0, high in json.load(open(BUILD + 'towers.json')):
    q = to(np.array([x, zc])); X, Yb = float(q[0]), float(q[1]); D = math.hypot(X, Yb)
    if X < -200 or D > 3600 or D < 60: continue
    a = math.atan2(-(f[1]), f[0]); M = Matrix.Translation((X, Yb, y0 - lv0 - 40)) @ Matrix.Rotation(-math.atan2(-f[1], f[0]) if False else math.atan2(f[1], f[0]) * 1.0, 4, 'Z'); hh = min(high, 1400); mm = k.heavy; s2 = sx / 2; tw.box(-s2, -s2, 0, s2, s2, hh, mm, M); tw.box(-s2 - 1, -s2 - 1, 0, s2 + 1, s2 + 1, 62, k.wall[2], M)
    if D < 1700:
        for e_ in range(5): u = -s2 + (e_ + .5) * sx / 5; [tw.box(*(u - 1.6, sg * s2 - .9, 0, u + 1.6, sg * s2 + .9, hh) if ax == 0 else (sg * s2 - .9, u - 1.6, 0, sg * s2 + .9, u + 1.6, hh), k.wall[2], M) for sg in (-1, 1) for ax in (0, 1)]
        lm = line[rn.randrange(2)]; tw.box(-s2 - 1.2, -s2 - 1.2, 60, -s2 - .6, -s2 - .6, hh, lm, M); tw.box(-s2 - 1.2, -s2 - 1.2, 58.4, s2 + 1.2, s2 + 1.2, 59, lm, M)
        for _ in range(130): fc_ = rn.randrange(4); u = rn.uniform(-s2 + 2, s2 - 4); zz = rn.uniform(8, min(hh, 520)); w2 = rn.uniform(1.6, 5); tw.box(*(((u, -s2 - 1.0, zz, u + w2, -s2 - .85, zz + 1.7), (u, s2 + .85, zz, u + w2, s2 + 1.0, zz + 1.7), (-s2 - 1.0, u, zz, -s2 - .85, u + w2, zz + 1.7), (s2 + .85, u, zz, s2 + 1.0, u + w2, zz + 1.7))[fc_]), k.lit, M)
tw.done()

# light of a dull evening: the sky over the sea is pale, the hill is dark, the lamps are on
light('SUN', (0, 0, 100), (30, 18, 60), 1.1, (.74, .86, .95), .5); light('AREA', (60, -140, 90), (60, 10, 0), 60000, (.62, .78, .86), 120)
cam = {'a': (on(-5.0, -1.2, 1.72), on(40, -.6, 2.5), 22), 'b': (on(30, -3.0, 1.65), on(120, 6, 6), 26), 'c': (on(-6, 26, 17), on(90, -6, -2), 24)}[arg.get('cam', 'a')]
mist = steam('mist', (.62, .68, .68), .55, .5); gm = steam('gm', (1, .66, .38), .5, .45)
for d, s, z, w_, h_, mm in ((22, -2.6, .8, 2.6, 3.6, gm), (33.5, 4.2, 0, 4, 6, mist), (62, 3, 0, 6, 8, mist)): card(on(d, s, z), w_, h_, cam[0], mm)
shoot(OUT, cam[0], cam[1], cam[2], (W, H), S, fog=(.235, .305, .325), near=30, far=1500, thick=.95, shift=(0, float(arg.get('up', .10))), paint_size=int(arg.get('paint', 0)), exposure=float(arg.get('ev', .45)))

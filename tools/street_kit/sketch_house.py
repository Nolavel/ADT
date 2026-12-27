# one house in its three layers, and the kinds the same parts make
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as kk
from kit import *
arg = dict(a.split('=') for a in sys.argv[sys.argv.index('--') + 1:]) if '--' in sys.argv else {}
S = int(arg.get('s', 24)); Q = float(arg.get('q', 1)); OUT = BUILD + 'house/'; os.makedirs(OUT, exist_ok=True); PI = math.pi

class Layers(Kit):
    layer = 3
    def cooler(s, *a, **k):
        if s.layer >= 2: super().cooler(*a, **k)
    def guts(s, *a, **k):
        if s.layer >= 2: super().guts(*a, **k)
    def cage(s, p, x, z, w, h, at, lit, r):
        q = r.getstate()
        if s.layer >= 3: super().cage(p, x, z, w, h, at, lit, r)
        else: s.window(p, x + .15, z + .55, w - .3, 1.5, at, lit, r)
        r.setstate(q)
    def pod(s, p, x, z, w, h, d, at, lit, r):
        q = r.getstate()
        if s.layer >= 3: super().pod(p, x, z, w, h, d, at, lit, r)
        else: s.window(p, x + .3, z + .55, w - .6, 1.4, at, lit, r)
        r.setstate(q)
    def canopy_run(s, *a, **k):
        if s.layer >= 3: super().canopy_run(*a, **k)

def ground_(k, y=26):
    g = Part('ground'); g.box(-30, .55, -.4, 60, y, 0, k.paving); k.gutter(g, -30, 60, 1.1, Matrix()); g.box(-30, -30, -.6, 60, .55, -.02, k.stone); g.done()

def lights(c=(6, 0, 4)): light('AREA', (c[0] - 16, 22, 20), c, 5200, (.66, .82, .92), 14); light('AREA', (c[0] + 22, 12, 16), c, 2600, (.55, .75, .85), 12); light('POINT', (c[0], 5, 3.2), c, 160, (1, .66, .34), .5)

def view(name, cam, look, lens, size=(560, 514)): shoot(OUT + name + '.png', cam, look, lens, (int(size[0] * Q), int(size[1] * Q)), S, fog=(.055, .085, .095), near=24, far=80, thick=.9, paint_size=max(2, int(4 * Q)), exposure=.75, bloom=.45)

todo = arg.get('do', 'l1,l2,l3,wall,legs,tower,over,machine').split(',')
for n in todo:
    begin((.10, .15, .17), .7); kk._cloth.clear(); kk._people.clear(); k = Layers(); k.street_power = 900
    if n[0] == 'l' and n[1].isdigit():
        k.layer = int(n[1]); r = random.Random(4); ground_(k); h = dict(shops=(('counter', 'BROTH' if k.layer > 2 else None), ('shut', None), ('door', None)), canopy='COLD PLATES', lit=.5 if k.layer > 1 else .28, pods=.3, cages=.3, cells=2 if k.layer > 2 else 0)
        k.house(place(0, 0), 4, 3.3, 3, 11, 10, **h)
        if k.layer > 2: p = Part('sign'); k.sign(p, 10.4, 5.9, 5.4, Matrix(), 'BEDS', k.sign_red, 1.1, .95); k.clutter(p, 4.6, 2.2, Matrix(), r, 6, 1.0); p.done()
        for i, (x, y, a) in enumerate(((3.4, 3.4, 0), (8.6, 4.4, PI), (10.2, 2.4, 0))): person('walk', i * 4 + 1, x, y, 0, a)
        lights(); view(n, (17.2, 17.8, 4.4), (5.9, -1.2, 7.0), 35, (918, 780))
    elif n == 'wall':
        g = Part('w'); ground_(k); g.prism([(-.0, -.5), (-.5, 6.4), (-14, 6.4), (-14, -.5)], -20, 40, k.wall[0]); [g.prism([(.85, -.5), (-.3, -.5), (-.5, 6.1), (-.35, 6.1)], x - .4, x + .4, k.stone) for x in range(-18, 40, 6)]; k.rail if False else None; g.rail([(-20, -.7, 6.4), (40, -.7, 6.4)], k.rust); [g.tube([(x, -.6, 1.7), (x, .45, 1.6)], .15, k.pipe[1]) for x in (3, 9.4)]; g.tube([(-20, .15, 5.0), (40, .15, 5.0)], .24, k.pipe[1], None, 10, 2.0, k.iron); g.done()
        k.house(place(0, -4.4, 6.4), 4, 3.2, 2, 9, 23, arcade=1.9, ground=3.5, shops=(('counter', 'TEA'), ('door', None)), lit=.6, pods=.35, cages=.3); [person('walk', i * 3, 3 + i * 5, 3.2, 0, 0) for i in (0, 1)]; person('stand', 2, 6, -1.6, 6.4, 1.2); lights((6, 0, 6)); view(n, (15.5, 16.5, 4.2), (6.2, -2.4, 7.8), 32)
    elif n == 'legs':
        g = Part('w'); R = rock('rock'); g.box(-30, -.5, -.6, 60, 8, 0, k.paving); g.done(); xs = [i * 1.4 - 24 for i in range(60)]; ys = [-.4 - i * 1.2 for i in range(24)]; from mathutils import noise as mn; zz = lambda x, y: -1 + (y + .4) * .74 + (mn.hetero_terrain(Vector((x * .13, y * .13, 2)), .9, 2.1, 5, .7, noise_basis='VORONOI_F2F1') * .9 if y < -1 else 0); me = bpy.data.meshes.new('hill'); me.from_pydata([(x, y, zz(x, y)) for y in ys for x in xs], [], [(j * 60 + i, (j + 1) * 60 + i, (j + 1) * 60 + i + 1, j * 60 + i + 1) for j in range(23) for i in range(59)]); me.materials.append(R); hill_ = bpy.data.objects.new('hill', me); bpy.context.scene.collection.objects.link(hill_); k.house(place(0, 0), 4, 3.2, 1, 9, 31, arcade=2.4, ground=3.7, shops=(('counter', 'FISH'), ('shut', None)), lit=.6, big=False)
        b = Part('b'); q = place(12.8, -9.3, 0, PI); k.front(b, 4, 3.2, 2, .1, 3.0, q, random.Random(8), k.wall[1], lit=.65, pods=.4, cages=.3); k.guts(b, 12.8, -1, 6, q, random.Random(3), True); b.box(0, -9.2, -3.0, 12.8, -1, -.3, k.tin[0]); [k.window(b, .8 + i * 3.1, .6, 1.5, 1.2, q @ place(0, .3, -3.0), i != 1, random.Random(i), 1) for i in range(4)]
        for x in (.6, 4.4, 8.4, 12.2):
            for y in (-9, -5): b.bar((x, y, -3), (x, y, -.7 * -y - 1.5), .42, k.rust)
            b.bar((x, -9, -3.1), (x, -4, -4.4), .24, k.rust)
        b.done(); light('AREA', (-10, -28, 14), (6, -6, 0), 5200, (.66, .82, .92), 14); light('AREA', (26, -18, 8), (6, -6, 0), 3400, (.6, .78, .88), 10); person('walk', 3, 14.6, 1.9, 0, 0); g2 = Part('rail'); g2.rail([(13.4, -.2, 0), (40, -.2, 0)], k.rust); g2.done(); view(n, (28.5, -17.5, 1.2), (6.4, -4.4, .5), 33)
    elif n == 'tower':
        ground_(k); t = Part('t'); t.box(-30, -40, -1, 60, -7.6, 90, k.heavy); [t.prism([(-8, -1), (-5.0, -1), (-5.0, 9), (-5.8, 14), (-5.8, 90), (-8, 90)], x, x + 3.5, k.wall[2]) for x in (-9.5, -1.9, 5.6, 13.2, 20.8)]; am = glow('l', (1, .42, .1), 2.2, uneven=0); t.box(9.6, -7.6, 16, 9.9, -7.3, 90, am); t.tube([(4.4, -3.9, 6), (4.4, -3.9, 15), (4.4, -8, 17)], .95, k.pipe[1], None, 16, 1.8, k.iron); t.tube([(-30, -5, 13), (60, -5, 13)], .4, k.pipe[0], None, 12, 3, k.iron); k.pod(t, 0, 0, 4.2, 2.7, 2.6, place(8.6, -5.7, 17.2), True, random.Random(3)); t.done()
        k.house(place(0, 0), 4, 3.3, 1, 5.4, 52, shops=(('counter', 'TEA'), ('shut', None)), canopy='LAUNDRY', lit=.6, cells=2); [person('walk', i * 3, 4 + i * 5, 3.4, 0, 0) for i in (0, 1)]; lights(); light('SPOT', (-14, 26, 30), (6, -6, 20), 26000, (.6, .8, .92), 2, 60); view(n, (16.5, 17, 3.0), (6, -3, 9.4), 27)
    elif n == 'over':
        ground_(k); kk_ = k.house(place(-13.4, -4.6, 0, 0), 4, 3.3, 3, 10, 6, shops=(('shut', None), ('counter', 'PAWN')), lit=.5); b = Part('o'); b.box(1.2, -5, 6.4, 7.2, 12, 15, k.wall[2]); b.box(.9, -5, 6.0, 7.5, 12, 6.5, k.rust); q = place(7.2, 12, 0, -PI / 2); rr = random.Random(2)
        [k.window(b, 1.0 + i * 3.2, 7.2 + f * 2.85, 1.9, 1.5, q @ place(0, .3), rr.random() < .65, rr, rr.choice((0, 1))) for f in range(3) for i in range(5)]; k.guts(b, 17, 7, 15, q, rr, True); [b.bar((x, y, 0), (x, y, 6.1), .5, k.heavy) for x in (1.6, 6.8) for y in (-3.4, 8.6)]; [b.bar((x, y, 4.4), (x, y + s_ * 1.9, 6.1), .2, k.rust) for x in (1.6, 6.8) for y, s_ in ((-3.4, 1), (8.6, -1))]; b.done(); k.sign(b2 := Part('s'), 5.5, 7.6, 4.6, q, 'BATHS', k.sign_red, .9, .8); b2.done()
        [person('walk', i * 3, 2 + i * 4, 1 + i * 1.5, 0, 0) for i in (0, 1, 2)]; lights((4, 2, 6)); light('POINT', (4, 2, 5), (0, 0, 0), 300, (1, .66, .34), .4); view(n, (21.5, 9, 2.4), (3.4, 1.6, 7.6), 28)
    elif n == 'machine':
        ground_(k, 40); src = open(os.path.dirname(os.path.abspath(__file__)) + '/slot.py').read(); a = src.index('# the machine that will not'); z = src.index('# people: a stream each way'); r = random.Random(11); M1 = place(-13.4 + 3, 6.0, 0, 0); exec(src[a:z]); lights((5, 6, 2)); light('AREA', (0, 2, 9), (6, 7, 0), 900, (.6, .8, .9), 6); view(n, (-1.6, -2.4, 2.0), (6.4, 6.4, 1.75), 33)

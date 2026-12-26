# The first piece of the Bimini Line: the slot at the foot of tower A1, from Panama Circle towards Darwin's Gate.
# 33 m from the wall of the market to the tower, 9.7 m between the upper fronts, arcades of 3 m, a bend after 40 m.
# X = 0 is x 322 of the game, Y = 0 is z -175.5 and grows towards the market, Z = 0 is the street, y 110.
#
# build() is what stands in the game, stage() what the game has of its own and the sketch only borrows.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *

PI = math.pi; F = 4.85; OUT_ = 2.6; BEND = math.atan2(-9, 28); LEN2 = math.hypot(9, 28); T = -15.4
M1 = Matrix.Translation((0, 2.5, 0)); M2 = Matrix.Translation((30, 2.5, 0)) @ Matrix.Rotation(BEND, 4, 'Z'); M3 = Matrix.Translation((58, -6.5, 0))
north = lambda x1, M=M1, o=0.0: M @ place(x1, F - o, 0, PI)
south = lambda x0, M=M1, o=0.0: M @ place(x0, -F + o, 0, 0)

# name: where, bays, how wide, floors, how deep, seed, and the rest of Kit.house
HOUSES = {
    # the north row: its back to the market. After the second house the steps to the market
    'north_0': (north(12.6), 4, 3.15, 3, 8.3, 3, dict(shops=(('counter', 'BROTH'), ('shut', None), ('door', 'BEDS')), canopy='COLD PLATES', lit=.45)),
    'north_1': (north(26.0), 4, 3.3, 4, 8.3, 8, dict(shops=(('shut', None), ('counter', 'WIRE'), ('shut', None)), canopy=None, lit=.4, pods=.4, cages=.4)),
    'north_2': (north(18.6, M2), 5, 3.5, 4, 10.5, 5, dict(shops=(('counter', 'HOT BUNS'), ('shut', None), ('counter', 'REPAIR'), ('door', None)), canopy='LONG LIGHT', lit=.55, pods=.35)),
    'north_3': (north(28.0, M2, OUT_), 3, 3.05, 3, 11, 33, dict(shops=(('shut', None), ('counter', 'TEETH')), canopy=None, lit=.55, pods=.3)),
    'north_4': (north(15.8, M3), 4, 3.4, 4, 11.5, 14, dict(shops=(('counter', 'BROTH'), ('shut', None), ('shut', None)), canopy='BATHS', lit=.4)),
    'north_5': (north(30.0, M3), 4, 3.5, 3, 11.5, 15, dict(shops=(('counter', 'TEA'), ('shut', None), ('door', None)), lit=.45)),
    # the south row: its back to the tower, lower and thinner as the tower comes nearer
    'south_0': (south(-1.0), 4, 3.3, 3, 10, 6, dict(shops=(('shut', None), ('counter', 'PAWN'), ('door', None)), canopy=None, lit=.5, pods=.2, cages=.45)),
    'south_1': (south(12.9), 4, 3.25, 3, 10, 17, dict(shops=(('counter', 'WIRE'), ('shut', None), ('counter', 'SOUP')), canopy='RED EEL', lit=.45, pods=.35, cages=.35, cells=2)),
    'south_2': (south(.6, M2, OUT_), 3, 3.0, 2, 10, 29, dict(shops=(('counter', 'BOOTS'), ('door', None)), canopy='ROOMS 40', lit=.55, cells=2)),
    'south_3': (south(9.9, M2), 5, 3.4, 2, 9, 41, dict(shops=(('counter', 'FISH'), ('shut', None), ('counter', 'COAL'), ('door', None)), canopy='DRY DOCK', lit=.5, cells=2)),
    'south_4': (south(-1.2, M3), 4, 3.4, 1, 5.3, 52, dict(shops=(('shut', None), ('counter', 'TEA'), ('shut', None)), canopy=None, lit=.5, cells=1)),
    'south_5': (south(12.8, M3), 4, 3.6, 1, 5.3, 60, dict(shops=(('counter', 'BROTH'), ('shut', None), ('shut', None)), canopy='LAUNDRY', lit=.5, cells=1)),
}


def middle(x):
    """Where the middle of the street is across, at x."""
    return 2.5 if x < 30 else 2.5 - 9 * (x - 30) / 28 if x < 58 else -6.5


def build(k):
    r = random.Random(11); k.street_power = 900
    # ground: three straights, a shift of 9 m between the first and the last
    for n, (M, a, b) in enumerate(((M1, -.5, 31), (M2, -1.2, LEN2 + 1.2), (M3, -1, 30))):
        kit.GROUP = 'ground_%d' % n; g = Part('ground'); g.box(a, -3.2, -.4, b, 3.2, 0 if M is not M2 else -.004, k.paving, M)
        for e in (-1, 1): k.gutter(g, a + .6, b - .6, e * 3.5, M); g.box(a, min(e * 3.9, e * 4.9), -.3, b, max(e * 3.9, e * 4.9), .05, k.stone, M)
        if n == 0: [g.tube([(x, y + 2.5, -.05), (x, y + 2.5, .012)], .42, k.iron, None, 20) for x, y in ((6.5, .9), (15, -1.2), (24, 1.6))]
        g.done()
    # behind the houses: the lane along the wall of the market, and what is left towards the tower
    kit.GROUP = 'lanes'; g = Part('lanes'); slant = 1 / math.cos(BEND)
    for x in range(0, 88):
        a, b = middle(x), middle(x + 1); w = 4.7 * (slant if 30 <= x < 58 else 1)
        g.add([(x, a + w, -.02), (x + 1, b + w, -.02), (x + 1, 17.5, -.02), (x, 17.5, -.02)], [(0, 1, 2, 3)], k.floor); g.add([(x, T, -.02), (x + 1, T, -.02), (x + 1, b - w, -.02), (x, a - w, -.02)], [(0, 1, 2, 3)], k.floor)
    g.done()

    for name, (at, bays, wide, floors, deep, seed, more) in HOUSES.items(): kit.GROUP = name; k.house(at, bays, wide, floors, deep, seed, name=name, **more)
    # an old painted advertisement on the end wall that looks at the first straight
    kit.GROUP = 'south_2'; q = M2 @ place(.6, -F + OUT_, 0, 0) @ place(0, -10, 0, PI / 2); k.word('BOOTS', q @ place(4.6, .012, 6.4), 1.7, k.faded, wide=6.0, deep=.004); k.word('RESOLED WHILE YOU WAIT', q @ place(4.6, .012, 5.6), .5, k.faded, wide=6.0, deep=.004)
    for name, x, z, h, text, m, o, w in (('north_0', 2.4, 5.7, 5.2, 'BEDS', k.sign_red, 1.1, .95), ('south_2', 7.6, 5.9, 4.4, 'EEL', k.sign_teal, 1.0, .9), ('north_2', 9.0, 6.6, 6.6, 'BATHS', k.sign_red, 1.3, 1.05)): kit.GROUP = name; b = Part(name); k.sign(b, x, z, h, HOUSES[name][0], text, m, o, w); b.done()

    # a house over the street closes the view
    kit.GROUP = 'over'; b = Part('over'); b.box(20.5, -F - .3, 7.6, 26.5, F + .3, 16.4, k.wall[2], M3)
    for f in range(3):
        for i in range(3): k.window(b, .8 + i * 3.2, 8.4 + f * 2.85, 1.9, 1.5, M3 @ place(20.5 - .3, -F - .3, 0, PI / 2), r.random() < .6, r, r.choice((0, 1)))
    b.box(20.1, -F - .3, 7.3, 26.8, F + .3, 7.7, k.rust, M3); b.done()

    # what comes out of the tower, and nests nailed to it
    [r.random() < .30 and r.choice((0, 1.3, 2.4)) for i in range(6) for f in range(40)]
    kit.GROUP = 'tower'; d = Part('ducts')
    for x, z, y, R_, up in ((43.4, 13.6, -11.2, 1.05, 14), (47.4, 13.6, -11.6, 1.05, 10.5), (56.5, 13, -13.2, .85, 17), (66, 10, -13.4, .7, 11)): d.tube([(x, y, z - 3), (x, y, z + up), (x, T + .2, z + up + 2.6), (x, T - 3, z + up + 2.6)], R_, k.pipe[1], None, 18, 1.9, k.iron); [d.bar((x, y, z + up * q_), (x, T, z + up * q_ - 1.2), .16, k.iron) for q_ in (.35, .8)]
    d.box(41, -15.2, 10.4, 50, -9.6, 13.4, k.tin[3]); [d.box(41.4 + i * .42, -9.62, 10.8, 41.62 + i * .42, -9.5, 13.0, k.dark) for i in range(20)]
    for z in (22, 24.4): d.tube([(30, T + 1.2, z), (92, T + 1.2, z)], .42, k.pipe[0], None, 12, 3.0, k.iron)
    for x, z in ((52, 24), (61, 17), (56.5, 31), (70, 24), (77, 15), (81, 21)): k.pod(d, 0, 0, 4.2, 2.7, 2.6, place(x, T - .6, z), True, r)
    d.done()

    # overhead: a second walk, bridges, lines
    kit.GROUP = 'overhead'; o = Part('over head')
    for M, x, z in ((M1, 25.6, 5.9), (M2, 12.3, 8.7)):
        o.box(x - .9, -F, z - .16, x + .9, F, z, k.iron, M); [o.rail([(x + e, -F, z), (x + e, F, z)], k.rust, M, every=1.1) for e in (-.88, .88)]; [o.bar((x + e, s_ * F, z - 1.2), (x + e, s_ * (F - 1.4), z - .16), .1, k.rust, M) for e in (-.7, .7) for s_ in (-1, 1)]
    for i in range(26): x = r.uniform(1.5, 86); M = M1 if x < 29 else M2 if x < 57 else M3; x = x if x < 29 else x - 28 if x < 57 else x - 57; o.wire((x, -F, r.uniform(6, 13)), (x + r.uniform(-3, 3), F, r.uniform(6, 13)), k.dark, r.uniform(.3, 1.1), r.choice((.014, .02, .035)), M)
    for x, z in ((9.4, 8.2), (18.6, 10.2), (35.5, 9.4)):
        M = M1 if x < 29 else M2; x = x if x < 29 else x - 30; o.wire((x, -F, z), (x + .8, F, z + .5), k.dark, .35, .012, M); [o.box(x + .15 + .08 * i - .02, -3.4 + i * 1.15, z - 1.35 + .05 * i, x + .15 + .08 * i + .02, -2.55 + i * 1.15, z - .32 + .05 * i, r.choice(k.cloth), M) for i in range(6) if r.random() < .8]
    for M, x, e in ((M1, 13.4, 1), (M1, 27.6, -1), (M2, 14.6, 1), (M3, 6, -1)): k.lampost(o, 0, 0, M @ place(x, e * 3.05, 0, 0 if e < 0 else PI), 5.2, 1.5)
    o.done()

    # things that stand about
    kit.GROUP = 'things'; c = Part('clutter')
    for x, y in ((3.2, -4.3), (8.6, 4.35), (12.8, -4.25), (17.5, 4.35), (22.4, -4.3)): k.clutter(c, x, y, M1, r, 7, 1.2)
    for x, y in ((3, 4.3), (12, -4.2), (17, 4.3), (24, -4.2)): k.clutter(c, x, y, M2, r, 6, 1.2)
    c.done(); machine(k, r)

    # light: warm below, cold from above, one shaft where the street turns
    k.flood('AREA', (30, 6, 60), (34, 0, 0), 9000, (.55, .80, .92), 24); k.flood('SPOT', *SHAFT, 90000, (.70, .90, 1.0), .8, 26, .7); k.flood('AREA', (62, -4, 20), (30, 0, 3), 5200, (.45, .80, .80), 14)
    k.flood('AREA', (20, 0, 15), (20, 0, 0), 1500, (.45, .72, .80), 12); k.flood('SPOT', (22, 14, 34), (54, -15, 26), 150000, (.62, .82, .95), 2, 62, .8)


SHAFT = ((53, 14, 46), (43, -1.5, 0))
KITCHEN = M1 @ place(13.4, 1.35, 0, math.radians(-24))
HATCH = KITCHEN @ place(.35, -1.40, 0, PI) @ place(-4.5, 0)


def machine(k, r):
    """The machine that will not move again, and the kitchen in it."""
    kit.GROUP = 'machine'; v = Part('machine'); q = KITCHEN; w = HATCH; Y = k.yellow
    low = [(-1.42, .55), (1.42, .55), (1.50, 1.20), (-1.50, 1.20)]; v.prism(low, -.2, 7.0, k.heavy, q); v.prism([(-1.40, 1.2), (1.40, 1.2), (1.40, 1.32), (-1.40, 1.32)], 0, 5.2, Y, q)
    v.prism([(-1.40, 2.45), (1.40, 2.45), (1.22, 2.95), (-1.22, 2.95)], 0, 5.2, Y, q); v.box(4.9, -1.40, 1.3, 5.2, 1.40, 2.5, Y, q); v.box(0, -1.40, 1.3, .3, 1.40, 2.5, Y, q); v.box(0, 1.1, 1.3, 5.2, 1.40, 2.5, Y, q)
    v.prism([(5.2, 1.2), (7.0, 1.2), (7.0, 1.55), (5.95, 2.45), (5.2, 2.75)], -1.36, 1.36, Y, q, axis='y'); v.prism([(5.75, 1.62), (6.86, 1.62), (5.98, 2.36), (5.75, 2.36)], -1.39, 1.39, k.glass, q, axis='y')
    for e in (-1.44, 1.44): [v.tube([(x, e, .42), (x + 1.25, e, .42)], .42, k.iron, q, 14, .6, k.rust) for x in (.2, 5.0)]
    for x in (.3, 6.2): v.box(x, -1.1, 0, x + .5, 1.1, .6, k.rust, q)
    k.shop(v, 0, 4.5, 1.32, 1.12, w @ Matrix.Translation((0, -.02, 0)), r, 'hatch'); v.prism([(0, 2.62), (1.75, 2.30), (1.75, 2.36), (0, 2.70)], -.2, 4.7, k.tin[0], w); [v.bar((x, 1.66, .0), (x, 1.66, 2.3), .06, k.iron, w) for x in (0, 4.5)]
    v.box(-.05, .02, 1.22, 4.55, .52, 1.30, k.wood, w); [v.tube([(x, .3, 1.3), (x, .3, 1.3 + h)], h * .55, m, w, 10) for x, h, m in ((.5, .16, k.pale), (1.35, .14, k.red), (1.6, .2, k.dark), (2.5, .16, k.pale), (3.3, .13, k.pale), (3.9, .24, k.pipe[2]))]
    for i in range(5): v.box(.3 + i * .85, 1.60, 1.95, .95 + i * .85, 1.64, 2.32, k.cloth[1], w); v.tube([(.62 + i * .85, 1.35, 2.22), (.62 + i * .85, 1.35, 2.05)], .10, k.lamp if i % 2 else k.warm, w, 10)
    for i in range(6): k.stool(v, .35 + i * .75, 1.05, w)
    v.box(1.0, -.6, 2.95, 2.6, .6, 3.5, k.pale, q); v.tube([(3.6, .3, 2.9), (3.6, .3, 4.6)], .17, k.pipe[1], q, 10, .8, k.iron); v.box(.2, -1.42, 2.98, 4.6, -1.30, 3.62, k.dark, q); k.word('NOODLES', w @ place(2.25, .14, 3.06), .56, k.warm, wide=4.0); v.done()
    k.lamp_at('shop', w @ Matrix.Translation((2.2, .9, 2.25)) @ Matrix.Rotation(math.radians(-17), 4, 'X'), 130, (1.0, .60, .28), (1.6, 1.6))


def stage(k, cam):
    """The tower, far towers, people, steam and the light of the sketch."""
    r = random.Random(12); g = Part('around'); g.box(-16, -16, -.5, 100, 18, -.35, k.floor); g.box(-20, 18.2, -.5, 60, 60, 3.6, k.stone); g.box(-16, -.7, -.4, -.5, 5.7, 0, k.paving); g.done()
    t = Part('tower'); t.box(37.5, T - 52, -2, 89.5, T - 2.4, 190, k.heavy)
    for i in range(7): x = 37.5 + i * 7.55; t.prism([(T - 3, -2), (T + .1, -2), (T + .1, 9), (T - .7, 14), (T - .7, 190), (T - 3, 190)], x, x + 3.5, k.wall[2])
    for z in range(16, 190, 8): t.box(37.4, T - 2.5, z, 89.6, T - 1.5, z + .9, k.heavy)
    for i in range(6):
        for f in range(40):
            if r.random() < .30: x = 41.4 + i * 7.55 + r.choice((0, 1.3, 2.4)); t.box(x, T - 2.45, 17.4 + f * 4, x + .95, T - 2.36, 19.2 + f * 4, k.lit)
    am = glow('tower line', (1.0, .42, .10), 2.2, uneven=0); t.box(37.2, T - .9, 14, 37.6, T - .3, 190, am); t.box(37.3, T - .4, 13.4, 89.6, T - .1, 13.9, am); t.done()
    far = Part('far')
    for x, y, w_, z in ((167, 42, 52, 900), (225, -57, 52, 900), (300, 60, 60, 900), (250, 150, 60, 900), (130, 120, 52, 900), (400, -20, 70, 900), (330, -140, 60, 900)): far.box(x - w_ / 2, y - w_ / 2, -20, x + w_ / 2, y + w_ / 2, z, k.heavy); [far.box(x - w_ / 2 - .5, y - w_ / 2 + i * w_ / 8, -20, x - w_ / 2, y - w_ / 2 + i * w_ / 8 + 2.4, z, k.wall[2]) for i in range(9)]
    far.done()

    yaw = math.atan2(*(HATCH.to_3x3() @ Vector((0, -1, 0))).yx)
    for i in (0, 1, 3, 5): p = HATCH @ Vector((.35 + i * .75, 1.12, 0)); person('sit', i, p.x, p.y, .16, yaw, i + 1)
    p = HATCH @ Vector((2.2, -1.0, 0)); person('work', 0, p.x, p.y, .85, yaw + PI, 6)
    stream = [(5.6, 1.5, PI), (7.4, -1.6, 0), (9.2, 2.5, PI), (10.4, -.4, 0), (11.6, -2.6, PI), (14.5, -2.9, 0), (20.5, -2.4, PI), (21.6, 2.9, PI), (23.5, -2.7, 0), (25.2, 1.0, PI), (27, -1.2, 0), (28.6, 2.2, PI), (31, -.2, 0), (32.4, 1.7, PI), (34.5, -2, 0), (37, .6, PI), (39.5, -1.1, 0)]
    for i, (x, y, a) in enumerate(stream): p = (M1 if x < 29 else M2) @ Vector((x if x < 29 else x - 29, y, 0)); person('walk', i * 5, p.x, p.y, 0, a + r.uniform(-.2, .2) + (0 if x < 29 else BEND))
    for i in range(18): x, y = r.uniform(6, 27), r.uniform(-1.9, 1.9); p = (M2 if i % 3 else M3) @ Vector((x, y, 0)); person('walk', i * 3 + 1, p.x, p.y, 0, r.choice((0, PI)) + BEND + r.uniform(-.25, .25))
    for i, (x, y, a) in enumerate(((2.6, 6.0, 1.8), (3.5, 6.4, -.3), (10.6, 6.6, 1.2), (9.0, -6.2, -1.4), (19.0, 6.2, 1.6), (20.0, 6.5, 1.4), (24.0, -6.0, -1.6), (22.5, 6.2, 1.5), (7.0, 5.0, -2.2))): person('stand', i, x, y + 2.5, .12, a)
    [person('stand', i, 25.6 + .3, -.5 + i * 1.6, 5.9, -.6 + i) for i in (0, 1)]
    person('work', 1, 10.7, 11.5, .12, -PI / 2, 6); person('work', 0, 5.0, -6.5, .12, PI / 2, 3)

    # one shaft where the street turns, and steam
    cone(SHAFT[0], (42.5, -2, -4), 1.2, 9.5, shaft('shaft', (.62, .84, .92), 1.1))
    mist = steam('mist', (.55, .62, .60), .42, .55); glowmist = steam('glowmist', (1.0, .62, .32), .55, .5)
    for x, y, z, w_, h_, m in ((9.6, 6.1, 0, 3.0, 4.2, glowmist), (20.5, -.9, 0, 3.4, 5.5, mist), (16.8, 2.9, 2.6, 2.6, 4.0, glowmist), (30, 5.3, 0, 4.5, 7, mist), (38, -2.0, 0, 5, 8, mist), (24, 6.5, 6.0, 3.5, 5, mist), (50, -3, 0, 9, 11, mist)): card((x, y, z), w_, h_, cam, m)


CAMERAS = {'a': ((-3.4, 1.0, 1.62), (30, 1.6, 3.0), 20), 'b': ((8.2, -5.9, 1.62), (26, 1.6, 3.0), 22), 'c': ((33, 1.0, 1.65), (56, -6, 9.0), 20), 'd': ((26.4, 4.2, 7.6), (50, -9.5, 14.6), 17)}

if __name__ == '__main__':
    arg = dict(a.split('=') for a in sys.argv[sys.argv.index('--') + 1:]) if '--' in sys.argv else {}
    cam = CAMERAS[arg.get('cam', 'a')]; begin((.075, .125, .15), .55); k = Kit(); build(k); stage(k, cam[0])
    shoot(os.path.abspath(arg.get('out', BUILD + 'bimini_%s.png' % arg.get('cam', 'a'))), cam[0], cam[1], cam[2], (int(arg.get('w', 960)), int(arg.get('h', 540))), int(arg.get('s', 24)), fog=(.085, .145, .16), near=12, far=150, thick=.93, shift=(0, .11), exposure=.8)

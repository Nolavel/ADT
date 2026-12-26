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
# The second walk: over the canopies, on the level of the second floors.
UP = 7.0
north = lambda x1, M=M1, o=0.0: M @ place(x1, F - o, 0, PI)
south = lambda x0, M=M1, o=0.0: M @ place(x0, -F + o, 0, 0)

# name: where, bays, how wide, floors, how deep, seed, and the rest of Kit.house
HOUSES = {
    # the north row: its back to the market. After the second house the steps to the market
    'north_0': (north(12.6), 4, 3.15, 3, 8.3, 3, dict(shops=(('counter', 'BROTH'), ('shut', None), ('door', 'BEDS')), canopy='COLD PLATES', lit=.45, walk=UP, back=True, sides=(None, 0))),
    'north_1': (north(26.0), 4, 3.3, 4, 8.3, 8, dict(shops=(('shut', None), ('counter', 'WIRE'), ('shut', None)), canopy=None, lit=.4, pods=.4, cages=.4, walk=UP, back=True, sides=(None, None))),
    'north_2': (north(18.6, M2), 5, 3.5, 4, 9.0, 5, dict(shops=(('counter', 'HOT BUNS'), ('shut', None), ('counter', 'REPAIR'), ('door', None)), canopy='LONG LIGHT', lit=.55, pods=.35, walk=UP, back=True, sides=(0, 2))),
    'north_3': (north(28.0, M2, OUT_), 3, 3.05, 3, 11, 33, dict(shops=(('shut', None), ('counter', 'TEETH')), canopy=None, lit=.55, pods=.3, back=True)),
    'north_4': (north(15.8, M3), 4, 3.4, 4, 11.5, 14, dict(shops=(('counter', 'BROTH'), ('shut', None), ('shut', None)), canopy='BATHS', lit=.4, back=True)),
    'north_5': (north(26.5, M3), 3, 3.5, 3, 11.5, 15, dict(shops=(('counter', 'TEA'), ('shut', None), ('door', None)), lit=.45, back=True)),
    # the south row: its back to the tower, lower and thinner as the tower comes nearer
    'south_0': (south(-1.0), 4, 3.3, 3, 10, 6, dict(shops=(('shut', None), ('counter', 'PAWN'), ('door', None)), canopy=None, lit=.5, pods=.2, cages=.45, sides=(0, None))),
    'south_1': (south(12.9), 4, 3.25, 3, 10, 17, dict(shops=(('counter', 'WIRE'), ('shut', None), ('counter', 'SOUP')), canopy='RED EEL', lit=.45, pods=.35, cages=.35, cells=2, walk=UP, land=(3,), sides=(None, 0))),
    'south_2': (south(.6, M2, OUT_), 3, 3.0, 2, 10, 29, dict(shops=(('counter', 'BOOTS'), ('door', None)), canopy='ROOMS 40', lit=.55, cells=2)),
    'south_3': (south(9.9, M2), 5, 3.4, 2, 9, 41, dict(shops=(('counter', 'FISH'), ('shut', None), ('counter', 'COAL'), ('door', None)), canopy='DRY DOCK', lit=.5, cells=2, walk=UP, land=(0,))),
    # they are nailed to the wall of the tower
    'south_4': (south(-1.2, M3), 4, 3.4, 1, 5.3, 52, dict(room=.95, shops=(('shut', None), ('counter', 'TEA'), ('shut', None)), canopy=None, lit=.5, cells=1)),
    'south_5': (south(12.8, M3), 4, 3.6, 1, 5.3, 60, dict(room=.95, shops=(('counter', 'BROTH'), ('shut', None), ('shut', None)), canopy='LAUNDRY', lit=.5, cells=1)),
}


def slope(X, Y):
    """How high the island is there over the street."""
    return kit.ground(322 + X, -175.5 - Y) - 110


# From the ring: where its middle is, and where the square before the street begins.
RING = (-43.2, 1.5); SQUARE = (-14.0, 1.5)
# Where the ground is open under all this, seen from above; the game cuts it there (GroundOpenings). Each of them convex.
OPEN = [[(-1, -12.0), (25.4, -12.0), (25.4, 17.9), (-1, 17.9)], [(25.4, -9.9), (27.2, -9.9), (27.2, 17.9), (25.4, 17.9)], [(27.2, -9.1), (35.3, -11.7), (35.3, 17.9), (27.2, 17.9)], [(35.3, -11.7), (35.9, -13.3), (50, -15.2), (50, 17.9), (35.3, 17.9)],
    [(50, -15.3), (90, -15.3), (90, 17.9), (50, 17.9)], [(27.9, 17.9), (30.7, 17.9), (30.7, 24.6), (27.9, 24.6)]]


# Groups the lamps of the street light in the game, for the shadows of whoever walks there: their light is not baked into these.
LIT = ('ground_0', 'ground_1', 'ground_2', 'square', 'causeway')


# The floodlight where the street turns, and the dust one sees it by: from, to, how wide at both ends.
SHAFT = ((53, 14, 46), (43, -1.5, 0)); SHAFTS = [(SHAFT[0], (42.5, -2, -4), 1.2, 9.5)]
# What wet stone mirrors: the middle of a box on the floor, which way it is turned, its size, and where in it somebody
# would have to stand to see it: not inside of the kitchen.
MIRRORS = [((-6, 1, 0), 0, (17, 16, 14), (0, 0, 2)), ((5.5, 2.5, 0), 0, (11, 9.8, 15), (0, -.8, 2)), ((20.5, 2.5, 0), 0, (20, 9.8, 15), (2.6, -1.8, 2)), ((43.5, -1.8, 0), BEND, (31, 9.8, 15), (0, 0, 2)), ((73.5, -6.5, 0), 0, (31, 9.8, 12), (0, 0, 2))]
# Where its air stands.
AIRS = [((-12, -14, -2), (90, 17, 20))]


def middle(x):
    """Where the middle of the street is across, at x."""
    return 2.5 if x < 30 else 2.5 - 9 * (x - 30) / 28 if x < 58 else -6.5


def build(k):
    r = random.Random(11); k.street_power = 900
    # ground: three straights, a shift of 9 m between the first and the last
    for n, (M, a, b) in enumerate(((M1, -.5, 31), (M2, -1.2, LEN2 + 1.2), (M3, -1, 32))):
        kit.GROUP = 'ground_%d' % n; g = Part('ground'); g.box(a, -3.2, -.4, b, 3.2, 0 if M is not M2 else -.004, k.paving, M)
        for e in (-1, 1): k.gutter(g, a + .6, b - .6, e * 3.5, M); g.box(a, min(e * 3.9, e * 4.9), -.3, b, max(e * 3.9, e * 4.9), .05, k.stone, M)
        if n == 0: [g.tube([(x, y + 2.5, -.05), (x, y + 2.5, .012)], .42, k.iron, None, 20) for x, y in ((6.5, .9), (15, -1.2), (24, 1.6))]
        g.done()
    lanes(k); approach(k); yard(k); east(k)

    for name, (at, bays, wide, floors, deep, seed, more) in HOUSES.items(): kit.GROUP = name; k.house(at, bays, wide, floors, deep, seed, name=name, **more)
    # an old painted advertisement on the end wall that looks at the first straight
    kit.GROUP = 'south_2'; q = M2 @ place(.6, -F + OUT_, 0, 0) @ place(0, -10, 0, PI / 2); k.word('BOOTS', q @ place(4.6, .012, 6.4), 1.7, k.faded, wide=6.0, deep=.004); k.word('RESOLED WHILE YOU WAIT', q @ place(4.6, .012, 5.6), .5, k.faded, wide=6.0, deep=.004)
    for name, x, z, h, text, m, o, w in (('north_0', 2.4, 5.7, 5.2, 'BEDS', k.sign_red, 1.75, .95), ('south_2', 7.6, 5.9, 4.4, 'EEL', k.sign_teal, 1.0, .9), ('north_2', 9.0, 6.6, 6.6, 'BATHS', k.sign_red, 1.85, 1.05)): kit.GROUP = name; b = Part(name); k.sign(b, x, z, h, HOUSES[name][0], text, m, o, w, (.15, .85) if text != 'BATHS' else (.02, .85)); b.done()

    # and small ones at their backs, for whoever takes the lane
    for name, x, text, m in (('north_0', 9.4, 'ROOMS', k.sign_teal), ('north_1', 3.2, 'TEETH', k.sign_red), ('north_2', 6.0, 'MEDIC', k.sign_teal), ('north_4', 4.4, 'STEAM', k.sign_red), ('north_5', 7.0, 'KEYS', k.sign_teal)):
        at, bays, wide, floors, deep, *_ = HOUSES[name]; kit.GROUP = name; b = Part(name); k.sign(b, x, 3.0, 2.3, at @ place(bays * wide, -deep, 0, PI), text, m, .22, .46); b.done()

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
    for M, x, z in ((M1, 24.4, UP), (M2, 11.6, UP)):
        o.box(x - .9, -F, z - .16, x + .9, F - 1.5, z, k.iron, M); k.floor_at('steel', x - .9, -F, x + .9, F - 1.4, z, M); [k.fence(o, [(x + e, -F, z), (x + e, F - 1.5, z)], k.rust, M, every=1.1) for e in (-.88, .88)]; [o.bar((x + e, s_ * F, z - 1.2), (x + e, s_ * (F - 1.4), z - .16), .1, k.rust, M) for e in (-.7, .7) for s_ in (-1, 1)]
    for i in range(26): x = r.uniform(1.5, 84); M = M1 if x < 29 else M2 if x < 57 else M3; x = x if x < 29 else x - 28 if x < 57 else x - 57; z, y = r.uniform(6, 13), r.uniform(6, 13); over = lambda v, b: v if b or v < 6.6 else max(v, 10.4) + r.uniform(0, .8); near = abs(x - (24.4 if M is M1 else 11.6)) < 4.5; o.wire((x, -F, (y if y > 10 else y + 4.2) if near and M is not M3 else y), (x + r.uniform(-3, 3), F, over(z + 4 if near and M is not M3 else z, M is M3)), k.dark, r.uniform(.3, .6), r.choice((.014, .02, .035)), M)
    for x, z in ((9.4, 8.2), (18.6, 10.2), (35.5, 9.4)):
        M = M1 if x < 29 else M2; x = x if x < 29 else x - 30; o.bar((x + .8, F - 1.5, UP), (x + .8, F - 1.5, z + .55), .06, k.rust, M); o.wire((x, -F, z), (x + .8, F - 1.5, z + .5), k.dark, .35, .012, M); [o.box(x + .15 + .08 * i - .02, -3.4 + i * 1.15, z - 1.35 + .05 * i, x + .15 + .08 * i + .02, -2.55 + i * 1.15, z - .32 + .05 * i, r.choice(k.cloth), M) for i in range(6) if r.random() < .8 and not (i == 5 and z == 8.2)]
    for M, x, e in ((M1, 11.8, 1), (M1, 27.6, -1), (M2, 14.6, 1), (M3, 6, -1)): k.lampost(o, 0, 0, M @ place(x, e * 3.05, 0, 0 if e < 0 else PI), 5.2, 1.5)
    o.done()

    # things that stand about
    kit.GROUP = 'things'; c = Part('clutter')
    for x, y in ((3.2, -4.3), (8.6, 4.35), (12.8, -5.5), (17.5, 4.9), (22.4, -4.9)): k.clutter(c, x, y, M1, r, 7, 1.2)
    for x, y in ((3, 4.8), (12, -4.8), (17, 4.8), (24, -4.8)): k.clutter(c, x, y, M2, r, 6, 1.2)
    c.done(); machine(k, r)

    people_and_steam(k)
    # light: warm below, cold from above, one shaft where the street turns
    k.flood('AREA', (30, 6, 60), (34, 0, 0), 9000, (.55, .80, .92), 24); k.flood('SPOT', *SHAFT, 90000, (.70, .90, 1.0), .8, 26, .7); k.flood('AREA', (62, -4, 20), (30, 0, 3), 5200, (.45, .80, .80), 14)
    k.flood('AREA', (20, 0, 15), (20, 0, 0), 1500, (.45, .72, .80), 12); k.flood('SPOT', (22, 14, 34), (54, -15, 26), 150000, (.62, .82, .95), 2, 62, .8)


SHAFT = ((53, 14, 46), (43, -1.5, 0))
def lanes(k):
    """Behind the houses: the lane along the wall that holds up the market, and rooms stacked against it."""
    I = Matrix(); kit.GROUP = 'lanes'; g = Part('lanes'); slant = 1 / math.cos(BEND)
    for x in range(0, 90):
        a, b = middle(x), middle(x + 1); w = 4.7 * (slant if 30 <= x < 58 else 1)
        g.add([(x, a + w, -.02), (x + 1, b + w, -.02), (x + 1, 17.5, -.02), (x, 17.5, -.02)], [(0, 1, 2, 3)], k.floor); g.add([(x, T if x > 35 else -12.3, -.02), (x + 1, T if x > 35 else -12.3, -.02), (x + 1, b - w, -.02), (x, a - w, -.02)], [(0, 1, 2, 3)], k.floor)
    k.retain(g, (-2.6, 17.5), (27.9, 17.5), slope); k.retain(g, (30.7, 17.5), (90, 17.5), slope); k.wall_at(36, -15.8, 0, 90, -15.4, 3, I); k.retain(g, (27.6, -9.7), (25.6, -9.7), slope, drips=False)
    # a runnel at its foot
    for x0, x1 in ((-2.6, 27.8), (30.8, 58)): g.box(x0, 17.08, -.03, x1, 17.42, .03, k.stone); g.box(x0, 17.14, .03, x1, 17.36, .034, k.water)
    r = random.Random(77); k.clutter(g, 8, 17.14, I, r, 3, 1.5, .03); k.clutter(g, 14.6, 17.14, I, r, 3, 1.2, .03); k.clutter(g, 48, 15.6, I, r, 6, 1.6); k.clutter(g, 86, 12, I, r, 5, 1.2); k.clutter(g, 27.2, -8.2, I, r, 5, .6); g.done()
    kit.GROUP = 'hive'; h = Part('hive'); k.hive(h, place(84.1, 17.4, 0, PI), 9, 3, 23); h.done()
    # what carries it where the island lies lower
    kit.GROUP = 'plinth'; b = Part('plinth')
    for x0, y0, x1, y1 in ((SQUARE[0], -5.6, 0, 8.4), (-2.6, 8.4, 0, 17.5), (-1, -12.3, 12, -5.6), (60, -15.2, 90, 18.0)): b.box(x0, y0, -5.5, x1, y1, -.05, k.stone); k.wall_at(x0, y0, -5.5, x1, y1, -.6, I)
    b.done()
    for kind, x0, y0, x1, y1 in (('stone', SQUARE[0], -5.6, 0, 8.4), ('stone', -2.6, 8.4, 0, 17.5), ('stone', 0, -12.0, 26.3, 17.5), ('stone', 26.3, -9.7, 36, 17.5), ('stone', 36, -15.2, 90, 17.5)): k.floor_at(kind, x0, y0, x1, y1, 0, I)


def approach(k):
    """From Panama Circle: a causeway over the hollow, a gate, and a small square before the street."""
    I = Matrix(); a = Vector((*RING, slope(*RING) + .01)); b = Vector((*SQUARE, 0.0)); d = b - a; L = d.length; M = Matrix.Translation(a) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z') @ Matrix.Rotation(-math.asin(d.z / L), 4, 'Y'); r = random.Random(31)
    kit.GROUP = 'causeway'; g = Part('causeway'); g.box(-.2, -3.4, -.3, L + .1, 3.4, 0, k.paving, M); g.box(-.2, -3.9, -.75, L + .1, 3.9, -.3, k.stone, M); kit.FLIGHTS.append(('stone', M @ Vector((-.2, 0, 0)), M @ Vector((L, 0, 0)), 7.0))
    for e in (-1, 1):
        # clear of the ring, which goes by at a slant
        A, B = .3 if e > 0 else 4.4, L; k.gutter(g, A, L - .3, e * 3.08, M, wide=.36); g.box(A, min(e * 3.45, e * 3.85), -.3, B, max(e * 3.45, e * 3.85), .55, k.stone, M); g.box(A - .1, min(e * 3.38, e * 3.92), .55, B, max(e * 3.38, e * 3.92), .66, k.wall[1], M)
        g.rail([(A + .1, e * 3.65, .64), (B - .1, e * 3.65, .64)], k.rust, M, high=.5, every=1.9); kit.RAILS.append((M @ Vector((A, e * 3.62, 0)), M @ Vector((B, e * 3.62, 0)))); g.tube([(1, e * 4.25, -.45), (L + 1.5, e * 4.25, -.45)], .27, k.pipe[1 if e > 0 else 0], M, 10, 2.4, k.iron); g.tube([(1, e * 4.12, -.95), (L + 1.5, e * 4.12, -.95)], .11, k.pipe[2], M, 7)
    for x in (10.5, 16.5, 22.5):
        for e in (-1, 1): g.prism([(e * 2.0, -.7), (e * 3.2, -.7), (e * 3.6, -8.5), (e * 1.7, -8.5)], x - .55, x + .55, k.heavy, M)
        g.box(x - .7, -3.7, -1.25, x + .7, 3.7, -.7, k.stone, M); k.wall_at(x - .55, -3.4, -8, x + .55, 3.4, -.8, M)
    # the gate, read from both sides
    M = M @ place(4.3, 0)
    for e in (-1, 1): g.box(1.0, e * 4.1 - .45, -1.0, 1.9, e * 4.1 + .45, 5.3, k.heavy, M); g.box(.85, e * 4.1 - .6, -1.0, 2.05, e * 4.1 + .6, .5, k.stone, M); g.box(.98, e * 4.1 - .2, 1.0, 1.92, e * 4.1 + .2, 4.2, k.tin[1], M); k.wall_at(.85, e * 4.1 - .6, -1, 2.05, e * 4.1 + .6, 5.4, M)
    g.box(1.1, -4.9, 4.5, 1.8, 4.9, 4.75, k.rust, M); g.box(1.2, -3.9, 4.75, 1.7, 3.9, 5.85, k.dark, M); g.box(1.05, -4.0, 5.85, 1.85, 4.0, 5.98, k.rust, M); [g.box(1.15 if e < 0 else 1.72, -3.7, 4.62, 1.18 if e < 0 else 1.75, 3.7, 4.70, k.lamp, M) for e in (-1, 1)]
    k.word('BIMINI LINE', M @ place(1.18, 0, 4.98, PI / 2), .78, k.sign_red, wide=6.6); k.word('PANAMA CIRCLE', M @ place(1.72, 0, 4.98, -PI / 2), .78, k.warm, wide=6.6)
    for x, e in ((7.5, 1), (17.0, -1)): k.lampost(g, 0, 0, M @ place(x, e * 3.62, .5, 0 if e < 0 else PI), 5.0, 1.5)
    g.done()

    kit.GROUP = 'square'; g = Part('square'); X0 = SQUARE[0]; g.box(X0, -5.6, -.3, .1, 8.4, -.004, k.paving); g.box(-2.6, 8.4, -.3, .1, 17.5, -.01, k.floor)
    # walls round it, but for where one comes in
    for line in (((X0, -2.3), (X0, -5.4)), ((X0, -5.4), (-1.1, -5.4)), ((X0, 8.2), (X0, 5.3)), ((-2.7, 8.2), (X0, 8.2)), ((-2.45, 17.4), (-2.45, 8.2))):
        (x0, y0), (x1, y1) = line; n = max(1, round(math.hypot(x1 - x0, y1 - y0) / 3)); low = min(x0, x1) - .2, min(y0, y1) - .2, max(x0, x1) + .2, max(y0, y1) + .2; g.box(low[0], low[1], -.3, low[2], low[3], .55, k.stone); g.box(low[0] - .06, low[1] - .06, .55, low[2] + .06, low[3] + .06, .66, k.wall[1]); g.rail([(x0, y0, .64), (x1, y1, .64)], k.rust, high=.5, every=1.6); kit.RAILS.append((Vector((x0, y0, 0)), Vector((x1, y1, 0))))
    # up to the second walk, and what stands under the flight
    k.steps(g, (-12.4, 6.6, 0), (-.2, 6.6, UP), 1.6, k.iron, k.rust, solid=False); [k.fence(g, [(-12.3, 6.6 + e * .8, .05), (-.2, 6.6 + e * .8, UP)], k.rust, every=1.4) for e in (-1, 1)]
    for x in (-8.6, -4.6): h = UP * (x + 12.4) / 12.2; [g.box(x - .1, 6.6 + e * .72 - .1, 0, x + .1, 6.6 + e * .72 + .1, h - .1, k.rust) for e in (-1, 1)]; k.wall_at(x - .12, 5.8, 0, x + .12, 7.4, h - .1, I)
    k.clutter(g, -6.3, 7.4, I, r, 6, 1.4); k.clutter(g, -12.4, -4.7, I, r, 5, .9); k.lampost(g, -10.4, -5.0, I, 5.2, 1.5); k.lampost(g, -3.2, -5.0, I, 5.2, 1.5)
    # a board that says where one is
    [g.box(-11.08, y - .07, 0, -10.92, y + .07, 3.15, k.iron) for y in (3.25, 5.45)]; g.box(-11.06, 3.25, 1.85, -10.94, 5.45, 3.05, k.dark); k.wall_at(-11.1, 3.18, 0, -10.9, 5.52, 3, I)
    for e, x in ((PI / 2, -11.065), (-PI / 2, -10.935)):
        for i, t in enumerate(('BIMINI LINE', 'MARKET STEPS 40 M', 'THE HOLLOW 120 M')): k.word(t, place(x, 4.35, 2.62 - i * .33, e), .26 if i == 0 else .2, k.warm, wide=2.0, deep=.008)
    g.done()


def yard(k):
    """Between the second and the third house: steps to the market, a stair to the second walk, and that walk itself."""
    I = Matrix(); r = random.Random(41); kit.GROUP = 'yard'; g = Part('yard'); k.steps(g, (29.3, 17.5, 0), (29.3, 24.5, 3.6), 2.6, k.stone, k.wall[1])
    for x in (27.6, 30.6):
        for i in range(4): y = 17.5 + i * 1.75; h = max(slope(x, y + 1), 3.6 * (i + 1) / 4 + .1) + .5; g.box(x, y, -.3, x + .4, y + 1.75, h, k.stone); g.box(x - .05, y, h, x + .45, y + 1.75, h + .1, k.wall[1]); k.wall_at(x, y, -.3, x + .4, y + 1.75, h + .1, I)
    # two runs, a landing between them
    k.steps(g, (27.95, 8.3, 0), (27.95, 14.3, UP / 2), 1.2, k.iron, k.rust, solid=False); k.steps(g, (26.65, 14.3, UP / 2), (26.65, 8.3, UP), 1.2, k.iron, k.rust, solid=False)
    g.box(26.05, 14.3, UP / 2 - .1, 28.6, 15.5, UP / 2, k.iron); k.floor_at('steel', 26.05, 14.3, 28.6, 15.5, UP / 2, I); g.box(26.05, 5.85, UP - .1, 27.3, 8.3, UP, k.iron); k.floor_at('steel', 26.0, 5.85, 27.3, 8.3, UP, I)
    k.fence(g, [(28.55, 8.4, .05), (28.55, 14.3, UP / 2), (28.55, 15.45, UP / 2), (26.1, 15.45, UP / 2)], k.rust); k.fence(g, [(27.3, 14.3, UP / 2), (27.3, 8.3, UP)], k.rust); [g.box(x - .08, y - .08, 0, x + .08, y + .08, h, k.rust) for x, y, h in ((28.5, 15.4, UP / 2), (26.15, 15.4, UP / 2), (28.5, 14.3, UP / 2), (27.25, 8.2, UP - .1))]
    k.wall_at(27.35, 11.0, 0, 28.55, 15.4, 1.5, I)
    # over the yard to the third house
    a = Vector((27.3, 6.6, UP)); b = M2 @ Vector((1.0, F - .75, UP)); d = b - a; q = Matrix.Translation(a) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z'); g.box(-.05, -.75, -.1, d.length + .3, .75, 0, k.iron, q); [g.box(-.05, e * .75 - .05, -.3, d.length + .3, e * .75 + .05, .02, k.rust, q) for e in (-1, 1)]; k.fence(g, [(.1, .72, 0), (d.length - .1, .72, 0)], k.rust, q); k.fence(g, [(-.1, -.72, 0), (d.length + .1, -.72, 0)], k.rust, q); k.floor_at('steel', -.2, -.75, d.length + .3, .75, 0, q)
    k.clutter(g, 31.6, 14.6, I, r, 5, .9); g.done()
    kit.GROUP = 'walk'; w = Part('walk'); k.catwalk(w, 0, 26.0, place(0, 7.35, 0, PI) @ place(-26.0, 0), UP, gaps=((.65, 2.55),)); k.fence(w, [(26.0, 5.89, UP), (27.3, 5.89, UP)], k.rust); k.catwalk(w, 0, 17.4, M2 @ place(18.5, F, 0, PI), UP, gaps=((5.95, 7.85),)); k.fence(w, [(18.45, F, UP), (18.45, F - 1.5, UP)], k.rust, M2); w.done()


KITCHEN = M1 @ place(13.4, 2.15, 0, math.radians(-18))
HATCH = KITCHEN @ place(.35, -1.40, 0, PI) @ place(-4.5, 0)


def east(k):
    """Where it will go on to Darwin's Gate one day: a hoarding, and steps to the hollow beside it."""
    I = Matrix(); r = random.Random(61); kit.GROUP = 'east'; g = Part('east'); g.box(89.95, -15.2, -.3, 90.25, 17.6, .16, k.stone)
    for i in range(12): y = -12.0 + i * .92; h = 3.0 + .25 * (i % 3); g.box(89.72, y, .05, 89.78, y + .90, h, k.tin[(i * 5) % 4]); g.bar((89.95, y + .45, 0), (89.95, y + .45, 3.6), .08, k.iron)
    g.box(89.62, -12.0, 2.75, 89.72, -1.0, 2.87, k.wood); g.box(89.62, -12.0, .8, 89.72, -1.0, .92, k.wood); k.wall_at(89.6, -12.0, 0, 90.0, -1.0, 3.6, I)
    g.box(89.45, -9.6, 3.5, 89.7, -3.4, 5.6, k.dark); [g.box(89.6, y - .08, 0, 89.8, y + .08, 5.6, k.rust) for y in (-9.3, -3.7)]; k.word("DARWIN'S GATE", place(89.44, -6.5, 4.62, PI / 2), .72, k.sign_teal, wide=5.6); k.word('THE WAY THROUGH IS BEING CUT', place(89.44, -6.5, 4.0, PI / 2), .3, k.warm, wide=5.4, deep=.01)
    for y in (-11.2, -6.5, -1.9): g.tube([(89.6, y, 3.35), (89.4, y, 3.35)], .11, k.sign_red, None, 8)
    k.fence(g, [(89.95, -1.0, .1), (89.95, 3.5, .1)], k.rust); k.fence(g, [(89.95, 7.3, .1), (89.95, 17.4, .1)], k.rust); k.fence(g, [(89.95, -15.1, .1), (89.95, -12.0, .1)], k.rust); k.clutter(g, 88.9, -10.8, I, r, 6, .6); k.lampost(g, 89.5, -.6, I, 5.2, 1.5); g.done()


def people_and_steam(k):
    """Where somebody hangs about, and what steams."""
    I = Matrix(); D = math.radians
    for M, x, y, z, a in ((M1, 2.0, 6.2, .12, 150), (M1, 7.6, 6.4, .12, 200), (M1, 15.2, 6.1, .12, 170), (M1, 23.8, 6.3, .12, 120), (M1, 3.6, -6.4, .12, 20), (M1, 9.4, -6.7, .12, -40), (M1, 15.0, -6.1, .12, 10), (M1, 20.6, -6.5, .12, 60),
            (M2, 6.0, 6.3, .12, 190), (M2, 13.4, 6.6, .12, 160), (M2, 13.6, -6.2, .12, 15), (M2, 21.2, -6.4, .12, -30), (M2, 23.6, 3.9, .12, 170), (M3, 4.8, 6.4, .12, 175), (M3, 18.0, 6.2, .12, 200), (M3, 5.6, -6.0, .12, 10), (M3, 16.4, -6.1, .12, -20), (M3, 27.6, 6.2, .12, 150),
            (I, -9.8, 4.4, 0, 60), (I, -4.2, -4.4, 0, 25), (I, -9.0, -4.5, 0, -35), (I, -1.5, 9.8, 0, 80), (I, -12.8, 6.4, 0, -60), (I, 32.0, 13.0, 0, 150), (I, 30.9, 8.4, 0, 60), (I, 88.4, 5.4, 0, -90)): k.spot('haunt', x, y, z, D(a), M)
    # and where no way leads that a crowd could take: over the street, in the lane, in a nook
    for M, x, y, z, a in ((I, 27.3, -7.7, 0, -20), (I, 9.6, 16.2, 0, 90), (I, 62.0, 12.4, 0, 10), (I, 74.2, 11.0, 0, 170), (I, 83.0, 12.4, 0, 90), (I, 45.4, 14.8, 0, -160), (I, 8.2, 6.5, UP, 180), (I, 15.4, 6.5, UP, 190), (I, 25.4, -1.4, UP, -90), (M2, 7.6, 4.0, UP, 180), (M2, 12.3, -3.9, UP, 0)): k.spot('post', x, y, z, D(a), M)
    # over the pots, the grates and the chimney of the kitchen
    for M, x, y, z, w, h, warm in ((M1, 9.6, 3.6, 0, 3.0, 4.2, 1), (M1, 16.8, .4, 2.6, 2.6, 4.0, 1), (M1, 20.5, -3.5, 0, 3.0, 4.6, 0), (M2, 5.0, 3.5, 0, 3.4, 5.6, 0), (M2, 16.5, -3.5, 0, 3.6, 5.6, 0), (M3, 9.0, 3.5, 0, 3.2, 4.8, 0), (M3, 24.0, -3.5, 0, 3.2, 4.4, 0), (I, 27.6, -8.6, 0, 2.6, 4.0, 0), (I, 16.0, 17.2, 0, 2.2, 3.4, 0)): k.steam_at(x, y, z, w, h, warm, M)
    # and what hums: the ducts of the tower, coolers over the lane, the hood of the kitchen, the sign with the loose tube
    for what, M, x, y, z, pitch in (('vent', I, 45.4, -11.4, 11.5, .82), ('pump', I, 14.0, 16.0, 4.5, 1.1), ('vent', KITCHEN, 1.8, 0, 3.3, 1.22), ('pump', I, 66.0, 11.0, 3.0, .92), ('vent', M2, 9.6, 7.2, 8.0, 1.34)): k.hum_at(what, x, y, z, pitch, M)
    q = KITCHEN @ Vector((3.6, .3, 4.6)); k.steam_at(q.x, q.y, q.z, 2.2, 3.6, 0, I)


def machine(k, r):
    """The machine that will not move again, and the kitchen in it."""
    kit.GROUP = 'machine'; v = Part('machine'); q = KITCHEN; w = HATCH; Y = k.yellow
    low = [(-1.42, .55), (1.42, .55), (1.50, 1.20), (-1.50, 1.20)]; v.prism(low, -.2, 7.0, k.heavy, q); v.prism([(-1.40, 1.2), (1.40, 1.2), (1.40, 1.32), (-1.40, 1.32)], 0, 5.2, Y, q)
    v.prism([(-1.40, 2.45), (1.40, 2.45), (1.22, 2.95), (-1.22, 2.95)], 0, 5.2, Y, q); v.box(4.9, -1.40, 1.3, 5.2, 1.40, 2.5, Y, q); v.box(0, -1.40, 1.3, .3, 1.40, 2.5, Y, q); v.box(0, 1.1, 1.3, 5.2, 1.40, 2.5, Y, q)
    v.prism([(5.2, 1.2), (7.0, 1.2), (7.0, 1.55), (5.95, 2.45), (5.2, 2.75)], -1.36, 1.36, Y, q, axis='y'); v.prism([(5.75, 1.62), (6.86, 1.62), (5.98, 2.36), (5.75, 2.36)], -1.39, 1.39, k.glass, q, axis='y')
    for e in (-1.44, 1.44): [v.tube([(x, e, .42), (x + 1.25, e, .42)], .42, k.iron, q, 14, .6, k.rust) for x in (.2, 5.0)]
    for x in (.3, 6.2): v.box(x, -1.1, 0, x + .5, 1.1, .6, k.rust, q)
    k.shop(v, 0, 4.5, 1.32, 1.12, w @ Matrix.Translation((0, -.02, 0)), r, 'hatch'); v.prism([(0, 2.62), (1.75, 2.30), (1.75, 2.36), (0, 2.70)], -.2, 4.7, k.tin[0], w); [v.bar((x, 1.71, .0), (x, 1.71, 2.3), .06, k.iron, w) for x in (0, 4.5)]
    v.box(-.05, .02, 1.22, 4.55, .52, 1.30, k.wood, w); [v.tube([(x, .3, 1.3), (x, .3, 1.3 + h)], h * .55, m, w, 10) for x, h, m in ((.5, .16, k.pale), (1.35, .14, k.red), (1.6, .2, k.dark), (2.5, .16, k.pale), (3.3, .13, k.pale), (3.9, .24, k.pipe[2]))]
    for i in range(5): v.box(.3 + i * .85, 1.60, 2.03, .95 + i * .85, 1.64, 2.34, k.cloth[1], w); v.tube([(.62 + i * .85, 1.35, 2.22), (.62 + i * .85, 1.35, 2.05)], .10, k.lamp if i % 2 else k.warm, w, 10)
    for i in range(3): k.stool(v, .3 + i * .65, 1.05, w)
    v.box(1.0, -.6, 2.95, 2.6, .6, 3.5, k.pale, q); v.tube([(3.6, .3, 2.9), (3.6, .3, 4.6)], .17, k.pipe[1], q, 10, .8, k.iron); v.box(.2, -1.42, 2.98, 4.6, -1.30, 3.62, k.dark, q); k.word('NOODLES', w @ place(2.25, .14, 3.06), .56, k.warm, wide=4.0); v.done()
    [k.spot('seat', .3 + i * .65, 1.05, .64, PI, w) for i in range(3)]; k.spot('counter', 3.35, -.14, 0, 0, w, 'NOODLES|0'); k.wall_at(-.05, 0, 0, 4.55, .5, 1.3, w)
    # solid, but for the room behind the hatch: whoever cooks stands on the floor of the machine
    for box in ((-.2, -.4, 0, 7.0, 1.5, 2.95), (-.2, -1.5, 0, .35, -.4, 2.95), (4.85, -1.5, 0, 7.0, -.4, 2.95), (.35, -1.5, 2.44, 4.85, -.4, 2.95)): k.wall_at(*box, q)
    k.floor_at('stone', .35, -1.20, 4.85, -.40, .5, q)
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
    for i in range(3): p = HATCH @ Vector((.3 + i * .65, 1.12, 0)); person('sit', i, p.x, p.y, .16, yaw, i + 1)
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

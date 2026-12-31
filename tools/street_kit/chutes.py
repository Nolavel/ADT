# The Chutes: the first gap between the western four (docs/tower_feet_plan.md), a rough draft. What two towers throw out comes down into a
# yard between them, and three rows of low houses live on it: one nailed to either tower, a thin one in the middle.
# The towers stand askew: the northern half has a wall in the west only, the southern one in the east only, and in the yard they face each other.
#
# Everything is said in the frame L: X along the street towards the south, Y towards the east, Z = 0 is 112 m. Its origin is ORIGIN of the game.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *

PI = math.pi; ORIGIN = (-336.2, 112.0, 252.0); L = Matrix.Rotation(-PI / 2, 4, 'Z'); LONG = 106.0
WEST, EAST = -13.7, 13.8                # the walls of the two towers
TOWERS = ((8.4, 60.4), (52.7, 104.7))   # and from where to where they stand there: in the west, in the east
LANE, BACK, FRONT, STREET = -5.4, -3.0, 2.6, 7.2   # front of the west row; back and front of the middle row; front of the east row
YARD = (46.0, 62.4)
# The cutting from Panama Circle: where it leaves the square, and the middle of the ring.
MOUTH, RING, HALF = Vector((-4.5, 8.0, 0)), Vector((-11.6, 36.0, 0)), 2.7
SQUARE = (-8.0, 0.0, 0.0, 11.0)


def on_map(x, y): return ORIGIN[0] + y, ORIGIN[2] + x


def high(x, y):
    """How high the island is there over the street."""
    return kit.ground(*on_map(x, y)) - ORIGIN[1]


def slope(X, Y): return kit.ground(ORIGIN[0] + X, ORIGIN[2] - Y) - ORIGIN[1]


AHEAD = (RING - MOUTH).normalized(); ASIDE = Vector((-AHEAD.y, AHEAD.x, 0)); CUT = (RING - MOUTH).length
def beside(t, y): return MOUTH + AHEAD * t + ASIDE * y


def ground_open(*points): return [tuple((L @ Vector((x, y, 0)))[:2]) for x, y in points]


OPEN = [ground_open((-.4, WEST - .5), (LONG + .4, WEST - .5), (LONG + .4, EAST + .6), (-.4, EAST + .6)), ground_open((-8.4, -.4), (-.4, -.4), (-.4, 11.4), (-8.4, 11.4)),
    ground_open(*(tuple(beside(t, y)[:2]) for t, y in ((0, -HALF - .4), (CUT - .1, -HALF - .4), (CUT - .1, HALF + .4), (0, HALF + .4))))]
LIT = ('ground_0', 'ground_1', 'yard_floor', 'cutting')
SHAFT = (L @ Vector((44, -2, 46)), L @ Vector((54.5, -8.5, 1))); SHAFTS = [(SHAFT[0], SHAFT[1], 1.2, 7.5)]
AIRS = [(tuple(L @ Vector((-4, EAST, -2))), tuple(L @ Vector((LONG, WEST, 20))))]; AIRS = [(tuple(min(a, b) for a, b in zip(*AIRS[0])), tuple(max(a, b) for a, b in zip(*AIRS[0])))]


def east_of(x, y): return L @ place(x, y, 0, 0)           # its front looks east, it begins at x
def west_of(x, y): return L @ place(x, y, 0, PI)          # its front looks west, it ends at x


# name: where, bays, how wide, floors, how deep, seed, and the rest of Kit.house
HOUSES = {
    'west_0': (east_of(9.0, LANE), 4, 3.3, 3, 8.2, 20, dict(arcade=1.0, ground=3.4, room=.8, shops=(('door', None), ('shut', None)), sides=(0, 1))),
    'west_1': (east_of(23.4, LANE), 5, 3.4, 2, 8.2, 21, dict(arcade=1.0, ground=3.4, room=.8, shops=(('shut', None), ('door', 'BEDS'), ('shut', None)), sides=(1, 0))),
    'west_2': (east_of(63.4, LANE), 4, 3.2, 3, 8.2, 22, dict(arcade=1.0, ground=3.4, room=.8, shops=(('shut', None), ('door', None)), sides=(0, 1))),
    'west_3': (east_of(77.6, LANE), 5, 3.3, 2, 8.2, 23, dict(arcade=1.0, ground=3.4, room=.8, shops=(('door', None), ('shut', None), ('door', 'BATHS')), sides=(1, 0))),
    'mid_0': (east_of(6.0, FRONT), 4, 3.2, 2, 5.6, 40, dict(shops=(('counter', 'LENSES'), ('shut', None), ('door', None)))),
    'mid_1': (east_of(20.2, FRONT), 4, 3.3, 1, 5.6, 41, dict(shops=(('shut', None), ('counter', 'MOTORS'), ('shut', None)))),
    'mid_2': (east_of(35.6, FRONT), 3, 3.2, 2, 5.6, 42, dict(shops=(('door', None), ('counter', 'SCRAP')))),
    'mid_3': (east_of(63.4, FRONT), 4, 3.2, 1, 5.6, 43, dict(shops=(('counter', 'GLASS'), ('shut', None), ('shut', None)))),
    'mid_4': (east_of(79.4, FRONT), 4, 3.3, 2, 5.6, 44, dict(shops=(('shut', None), ('door', None), ('counter', 'RADIOS')))),
    'east_0': (west_of(18.4, STREET), 4, 3.3, 3, 6.3, 60, dict(shops=(('shut', None), ('counter', 'WIRE'), ('door', None)), sides=(1, 0))),
    'east_1': (west_of(33.4, STREET), 4, 3.45, 4, 6.3, 61, dict(shops=(('counter', 'BROTH'), ('door', None), ('shut', None)), canopy='WARM HERE', sides=(None, None))),
    'east_2': (west_of(45.4, STREET), 3, 3.6, 3, 6.3, 62, dict(shops=(('shut', None), ('counter', 'BATTERIES')), sides=(0, None))),
    'east_3': (west_of(76.4, STREET), 4, 3.3, 4, 6.3, 63, dict(shops=(('counter', 'TEA'), ('shut', None), ('door', None)), sides=(None, 0))),
    'east_4': (west_of(91.6, STREET), 4, 3.5, 3, 6.3, 64, dict(shops=(('shut', None), ('counter', 'BOLTS'), ('shut', None)), canopy='SORTED', sides=(None, None))),
    'east_5': (west_of(103.6, STREET), 3, 3.6, 2, 6.3, 65, dict(shops=(('door', None), ('shut', None)), sides=(0, None))),
}


def build(k):
    r = random.Random(17); k.street_power = 900
    floor(k); cutting(k); south_end(k); yard(k, random.Random(5)); overhead(k, r)
    for name, (at, bays, wide, floors, deep, seed, more) in HOUSES.items():
        kit.GROUP = name; more = dict(more)
        if name[:3] == 'mid': more = dict(arcade=3.0, ground=3.5, room=1.5, back=True, sides=(0, 0), **more)
        if name[:4] == 'east': more = dict(arcade=3.0, ground=4.0, room=1.7, **more)
        k.house(at, bays, wide, floors, deep, seed, name=name, lit=.5, pods=.36, cages=.34, cells=1, **more)
        if name in ('west_2', 'west_3'): # their backs look down the slope
            p = Part(name); q = at @ place(bays * wide, -deep, 0, PI); w = random.Random(seed)
            for f in range(floors):
                for b in range(bays): w.random() < .75 and k.window(p, b * wide + .9, 3.4 + f * 2.9 + .8, 1.3, 1.3, q @ place(0, .28), w.random() < .5, w, w.choice((0, 1, 2)))
            k.guts(p, bays * wide, -1.5, 3.4 + floors * 2.9, q, w); p.done()
    for name, x, z, h, text, m, o, w in (('mid_2', 8.4, 4.9, 4.6, 'SCRAP', k.sign_red, 1.1, .95), ('east_1', 4.2, 5.8, 4.6, 'EAT', k.sign_teal, 1.0, .9), ('east_4', 11.2, 5.6, 4.4, 'BUY', k.sign_red, 1.0, .9)): kit.GROUP = name; b = Part(name); k.sign(b, x, z, h, HOUSES[name][0], text, m, o, w); b.done()
    people(k)
    # warm below, cold from above, one shaft into the yard
    for x in (14, 54, 92): k.flood('AREA', L @ Vector((x, 2, 52)), L @ Vector((x, 1, 0)), 6500, (.55, .80, .92), 22)
    k.flood('SPOT', *SHAFT, 80000, (.70, .90, 1.0), .8, 24, .7)


def floor(k):
    """What one walks on, what carries it where the hill lies lower, and the walls that hold the hill where it lies higher."""
    for n, (a, b) in enumerate(((-.2, YARD[0]), (YARD[1], LONG))):
        kit.GROUP = 'ground_%d' % n; g = Part('ground'); g.box(a, FRONT + .1, -.4, b, STREET - .1, 0, k.paving, L); g.box(a, WEST, -.4, b, FRONT + .1, -.01, k.floor, L); g.box(a, STREET - .1, -.4, b, EAST, -.01, k.floor, L); k.gutter(g, a + .8, b - .6, FRONT + .42, L, wide=.4); k.gutter(g, a + .8, b - .6, BACK - .42, L, wide=.34)
        c = random.Random(30 + n); [k.clutter(g, x, y, L, c, 4, .8, .2) for x, y in (((4.4, -11.5), (43.2, -11.8), (34.5, -1.0), (3.0, 11.6)) if n == 0 else ((77.9, -.5), (97.5, -11.4), (104.4, 11.4)))]; g.done()
    k.floor_at('stone', -.2, WEST, LONG, EAST, 0, L); kit.GROUP = 'plinth'; b = Part('plinth'); b.box(-.3, WEST - .5, -7, LONG + .3, EAST + .6, -.42, k.stone, L)
    for x in range(64, 106, 6): b.prism([(WEST - .4, -7), (WEST - 1.5, -7), (WEST - .8, -.6), (WEST - .4, -.6)], x - .5, x + .5, k.heavy, L)
    b.done(); kit.GROUP = 'walls'; w = Part('walls'); at = lambda x, y: tuple((L @ Vector((x, y, 0)))[:2])
    for a, b in (((TOWERS[0][0], WEST), (-.2, WEST)), ((LONG, WEST), (TOWERS[0][1], WEST)), ((-.2, WEST), (-.2, 0)), ((-.2, 11.0), (-.2, EAST)), ((-.2, EAST), (TOWERS[1][0], EAST)), ((LONG, EAST), (LONG, 6.6)), ((LONG, 3.2), (LONG, WEST))): k.retain(w, at(*a), at(*b), slope)
    w.done()


def cutting(k):
    """From Panama Circle, level through the hill: one goes in between two walls and comes out between two towers."""
    kit.GROUP = 'cutting'; g = Part('cutting'); r = random.Random(3); x0, y0, x1, y1 = SQUARE; at = lambda v: tuple((L @ Vector((v[0], v[1], 0)))[:2]); end = CUT - 4.6
    g.box(x0, y0, -.4, x1, y1, -.006, k.paving, L); k.floor_at('stone', x0, y0, x1, y1, 0, L)
    low = high(RING.x, RING.y) + .06; a, b = L @ (MOUTH + Vector((0, 0, -.01))), L @ (RING + Vector((0, 0, low))); d = b - a; M = Matrix.Translation(a) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z') @ Matrix.Rotation(-math.asin(d.z / d.length), 4, 'Y')
    g.box(1.2, -HALF, -.4, d.length, HALF, 0, k.paving, M); kit.FLIGHTS.append(('stone', a, b, 2 * HALF - .7)); [k.gutter(g, 3.0, end - .4, e * (HALF - .4), M, wide=.36) for e in (-1, 1)]
    left = (x0 - MOUTH.x - ASIDE.x * HALF) / AHEAD.x; right = (y1 - MOUTH.y + ASIDE.y * HALF) / AHEAD.y
    for p, q in (((x1, y0), (x0, y0)), ((x0, y0), (x0, beside(left, HALF).y)), (beside(left, HALF), beside(end, HALF)), (beside(end, -HALF), beside(right, -HALF)), ((beside(right, -HALF).x, y1), (x1, y1))): k.retain(g, at(p), at(q), slope, foot=-.4)
    # the gate, read from both sides
    M = M @ place(end - 1.4, 0)
    for e in (-1, 1): g.box(-.4, e * 2.45 - .3, -.6, .4, e * 2.45 + .3, 5.0, k.heavy, M); k.wall_at(-.4, e * 2.45 - .3, -.6, .4, e * 2.45 + .3, 5.0, M)
    g.box(-.3, -3.3, 4.3, .3, 3.3, 4.5, k.rust, M); g.box(-.25, -3.0, 4.5, .25, 3.0, 5.5, k.dark, M); k.word('THE CHUTES', M @ place(.27, 0, 4.7, -PI / 2), .72, k.sign_red, wide=5.0); k.word('PANAMA CIRCLE', M @ place(-.27, 0, 4.7, PI / 2), .72, k.warm, wide=5.0)
    k.lampost(g, -7.4, 1.4, L @ place(0, 0), 5.0, 1.4); k.lampost(g, 0, 0, M @ place(-12.0, -HALF + .3, .3), 4.6, 1.2); k.clutter(g, -5.0, .8, L, r, 5, 1.0, .2)
    # a pipe from the towers comes along with one
    g.tube([L @ (beside(end, HALF - .1) + Vector((0, 0, 2.6))), L @ (beside(left + .3, HALF - .1) + Vector((0, 0, 2.6)))], .3, k.pipe[1], None, 12, 2.4, k.iron); g.done()


TOP = round(high(LONG + 1.5, 4.9) + .12, 2)
def south_end(k):
    """Up onto the snow, and the lamps along the way round the tower to the ring."""
    kit.GROUP = 'south_end'; g = Part('south end'); run = TOP / .5; x = LONG + .2 - run; k.steps(g, L @ Vector((x, 4.9, 0)), L @ Vector((LONG + .2, 4.9, TOP)), 3.2, k.stone, k.wall[1])
    g.box(LONG + .2, 3.2, -1.5, LONG + 2.6, 6.6, TOP, k.stone, L); k.floor_at('stone', LONG + .1, 3.3, LONG + 2.6, 6.5, TOP, L)
    for y in (3.05, 6.75): k.fence(g, [(x, y, 0), (LONG + .2, y, TOP)], k.rust, L)
    k.lampost(g, x - 1.2, 1.7, L, 5.0, 1.3); g.done(); kit.GROUP = 'far_lamps'; g = Part('lamps')
    for X, Z in LAMPS_ON_SNOW: x, y = Z - ORIGIN[2], X - ORIGIN[0]; k.lampost(g, 0, 0, L @ place(x, y, high(x, y) - .1), 4.4, 1.0)
    g.done()


# Where they stand on the map: beside the way over the snow, not in it.
LAMPS_ON_SNOW = ((-322.0, 361.6), (-296.0, 366.0), (-268.0, 363.0), (-246.0, 346.5))


# Barrels with a fire in them: along the street, across it.
FIRES = ((61.4, 9.4), (44.0, -9.8), (98.6, -7.4), (2.0, -9.6))


def heap(k, p, x, y, wide, tall, r, n):
    """A mound of what came down, and the things one can still tell apart on it."""
    m, rows = 14, 4; v, f = [], []
    for j in range(rows + 1):
        t = j / rows; R = wide * (1 - t) ** .8
        for i in range(m): a = 2 * PI * i / m; q = R * r.uniform(.86, 1.1) if j < rows else .3; v.append(L @ Vector((x + q * math.cos(a), y + q * math.sin(a), -.05 if j == 0 else tall * t * r.uniform(.9, 1.08))))
    f = [(j * m + i, j * m + (i + 1) % m, (j + 1) * m + (i + 1) % m, (j + 1) * m + i) for j in range(rows) for i in range(m)] + [tuple(rows * m + i for i in range(m))]; p.add(v, f, k.rust)
    for i in range(n):
        a, t = r.uniform(0, 2 * PI), r.uniform(.05, .92); R = wide * (1 - t) ** .8 * .97; q = L @ place(x + R * math.cos(a), y + R * math.sin(a), tall * t) @ Matrix.Rotation(r.uniform(0, 6.3), 4, 'Z') @ Matrix.Rotation(r.uniform(-.8, .8), 4, 'X') @ Matrix.Rotation(r.uniform(-.5, .5), 4, 'Y'); c = r.random(); M = r.choice(k.tin + k.pipe + [k.pale, k.yellow, k.red, k.iron, k.dark])
        if c < .45: u, w, h = r.uniform(.25, .7), r.uniform(.2, .5), r.uniform(.15, .45); p.box(-u, -w, -h, u, w, h, M, q)
        elif c < .7: p.box(-r.uniform(.6, 1.2), -.5, -.035, r.uniform(.6, 1.2), .5, .035, r.choice(k.tin), q)
        elif c < .9: p.tube([(-r.uniform(.5, 1.5), 0, 0), (r.uniform(.5, 1.5), 0, 0)], r.uniform(.06, .2), M, q, 8)
        else: p.tube([(0, 0, -.12), (0, 0, .12)], r.uniform(.3, .55), k.dark, q, 12)
    for j in range(3): R = wide * (.86 - .27 * j) * .72; k.wall_at(x - R, y - R, 0, x + R, y + R, tall * (.42 + .26 * j), L); j == 0 and [k.wall_at(x - R * 1.32 if s else x - R * .6, y - R * .6 if s else y - R * 1.32, 0, x + R * 1.32 if s else x + R * .6, y + R * .6 if s else y + R * 1.32, tall * .3, L) for s in (0, 1)]


def chute(k, p, x, y0, z0, y1, z1, wide):
    """An open trough on legs from a hatch in the wall of a tower down to a heap."""
    s = 1 if y1 > y0 else -1; h = wide / 2; d = Vector((0, y1 - y0, z1 - z0)); q = L @ place(x, y0, z0) @ Matrix.Rotation(math.atan2(d.z, d.y * s) * s, 4, 'X'); n = d.length * s
    a, b = sorted((0.0, n)); p.box(-h, a, -.12, h, b, 0, k.tin[0], q); [p.box(e * h - .06, a, -.2, e * h + .06, b, 1.0, k.rust, q) for e in (-1, 1)]; [p.box(-h - .14, c - .07, -.3, h + .14, c + .07, 1.08, k.iron, q) if False else p.box(-h - .14, c - .07, -.3, h + .14, c + .07, -.12, k.iron, q) for c in [a + (b - a) * i / 6 for i in range(7)]]
    for t in (.45, .8):
        c = Vector((x, y0, z0)).lerp(Vector((x, y1, z1)), t); [p.bar((x + e * h, c.y, 0), (x + e * h, c.y, c.z - .2), .2, k.rust, L) for e in (-1, 1)]; p.bar((x - h, c.y, .4), (x + h, c.y, c.z - .5), .1, k.rust, L); [k.wall_at(x + e * h - .14, c.y - .14, 0, x + e * h + .14, c.y + .14, 3, L) for e in (-1, 1)]
    # the hatch it comes from
    u, w = sorted((y0 - s * .1, y0 + s * .7)); p.box(x - h - .7, u, z0 - .6, x + h + .7, w, z0 + 2.6, k.heavy, L); u, w = sorted((y0 + s * .7, y0 + s * .76)); p.box(x - h, u, z0 - .1, x + h, w, z0 + 2.0, k.dark, L)
    u, w = sorted((y0 + s * .7, y0 + s * .95)); p.box(x - h - .3, u, z0 + 2.1, x + h + .3, w, z0 + 2.3, k.lamp, L); LAMP = L @ place(x, y0 + s * 1.3, z0 + 1.9); k.lamp_at('door', LAMP, 260, (1, .60, .28), .3)


def yard(k, r):
    """Where the towers face each other: two chutes, two heaps, a beam wedged between the walls, and the table where it is all gone through."""
    kit.GROUP = 'yard_floor'; g = Part('yard floor'); g.box(YARD[0], WEST, -.4, YARD[1], EAST, 0, k.paving, L); g.box(YARD[0], FRONT + .2, 0, YARD[1], FRONT + .32, .012, k.yellow, L); g.box(YARD[0], STREET - .3, 0, YARD[1], STREET - .18, .012, k.yellow, L); g.done()
    kit.GROUP = 'heaps'; p = Part('heaps'); heap(k, p, 53.6, -9.4, 3.9, 3.3, r, 70); heap(k, p, 57.6, 11.1, 2.5, 2.0, r, 34); p.done()
    kit.GROUP = 'chutes'; p = Part('chutes'); chute(k, p, 53.6, WEST, 17.5, -10.4, 4.4, 2.6); chute(k, p, 57.6, EAST, 11.5, 11.4, 3.0, 1.9)
    # the beam, and what hangs from it
    X = 56.6
    for e in (-.55, .55): p.box(X + e - .12, WEST, 9.4, X + e + .12, EAST, 10.2, k.yellow, L)
    for y in range(-13, 14, 2): p.box(X - .5, y - .06, 9.7, X + .5, y + .06, 9.85, k.iron, L)
    for y, s in ((WEST, 1), (EAST, -1)): u, w = sorted((y, y + s * .5)); p.box(X - 1.2, u, 8.6, X + 1.2, w, 10.8, k.heavy, L)
    p.box(X - .9, -8.6, 10.2, X + .9, -6.8, 11.0, k.tin[3], L); [p.bar((X + e, -7.7, 6.3), (X + e, -7.7, 10.2), .05, k.dark, L) for e in (-.3, .3)]; p.tube([(X, -7.7, 5.7), (X, -7.7, 6.3)], 1.0, k.iron, L, 16); p.tube([(X, -7.7, 6.3), (X, -7.7, 6.6)], .5, k.yellow, L, 12)
    c = Part('hanging'); [c.box(X + a, -7.7 + b, 5.7 - h, X + a + .4, -7.7 + b + .3, 5.7, r.choice(k.tin + k.pipe), L) for a, b, h in ((-.7, -.4, .5), (-.2, .1, .8), (.3, -.5, .4), (.1, .3, .3))]; c.done()
    for x, y in ((X, -3.6), (X, 5.2)): p.tube([(x, y, 9.4), (x, y, 8.4)], .03, k.dark, L, 5); p.tube([(x, y, 8.4), (x, y, 8.0)], .34, k.iron, L, 12); p.tube([(x, y, 8.0), (x, y, 7.95)], .28, k.lamp, L, 12); k.lamp_at('street', L @ place(x, y, 7.8), 1100, (1.0, .68, .36), .25)
    p.done()
    # what has been gone through stands pressed and tied, higher than a man
    kit.GROUP = 'bales'; b = Part('bales')
    for x, y, n, m in ((47.4, -12.4, 3, 3), (47.4, 12.3, 2, 3), (61.3, 12.3, 1, 4), (60.6, -6.6, 1, 3), (49.2, 12.3, 1, 2)):
        for i in range(n):
            for j in range(m - (i % 2)): q = L @ place(x + i * 1.32 + r.uniform(-.05, .05), y, j * 1.02, r.uniform(-.06, .06)); b.box(-.62, -.5, 0, .62, .5, 1.0, r.choice(k.tin + k.pipe + [k.rust]), q); [b.box(e - .03, -.52, 0, e + .03, .52, 1.02, k.dark, q) for e in (-.3, .3)]
        k.wall_at(x - .7, y - .55, 0, x - .62 + n * 1.32, y + .55, m * 1.0, L)
    b.done()
    # and it is cold: whoever waits stands round a barrel
    kit.GROUP = 'fires'; f = Part('fires'); k.ember = getattr(k, 'ember', None) or glow('ember', (1.0, .34, .06), 9.0, uneven=.5)
    for x, y in FIRES:
        f.tube([(x, y, 0), (x, y, .88)], .31, k.rust, L, 14, .3, k.iron); f.tube([(x, y, .80), (x, y, .90)], .26, k.ember, L, 12); [f.box(x + .33 * math.cos(a) - .06, y + .33 * math.sin(a) - .06, .30, x + .33 * math.cos(a) + .06, y + .33 * math.sin(a) + .06, .42, k.ember, L) for a in (.4, 1.9, 3.5, 5.1)]
        k.wall_at(x - .3, y - .3, 0, x + .3, y + .3, .95, L); k.lamp_at('door', L @ place(x, y, 1.25), 210, (1.0, .46, .16), .3); k.steam_at(x, y, .9, 1.5, 3.0, 1, L); k.hum_at('pump', x, y, .8, .55, L)
    f.done()
    # the table under its roof of tin: one stands at it on both sides
    kit.GROUP = 'table'; t = Part('table'); a, b, y0, y1 = 49.6, 55.4, -1.7, -.1
    t.box(a, y0, .82, b, y1, .92, k.tin[3], L); [t.box(x, y, 0, x + .1, y + .1, .82, k.rust, L) for x in (a, (a + b) / 2, b - .1) for y in (y0, y1 - .1)]; k.wall_at(a, y0, 0, b, y1, 1.0, L); t.box(a, y0, .92, b, y0 + .05, 1.06, k.rust, L)
    for i in range(26): x, y, h = r.uniform(a + .2, b - .3), r.uniform(y0 + .15, y1 - .25), r.uniform(.05, .22); t.box(x, y, .92, x + r.uniform(.08, .3), y + r.uniform(.08, .2), .92 + h, r.choice(k.pipe + [k.yellow, k.red, k.pale, k.dark]), L)
    for i, x in enumerate((47.2, 47.2, 47.2)): y = -3.0 + i * 1.3; m = (k.pipe[2], k.red, k.yellow)[i]; t.box(x, y, 0, x + 1.1, y + 1.1, .9, m, L); t.box(x + .1, y + .1, .84, x + 1.0, y + 1.0, .98, r.choice((k.rust, k.iron, k.dark)), L); k.wall_at(x, y, 0, x + 1.1, y + 1.1, .95, L)
    for x in (a - .3, b + .2): t.box(x, y0 - .2, 0, x + .1, y0 - .1, 2.9, k.rust, L); t.box(x, y1 + .1, 0, x + .1, y1 + .2, 2.7, k.rust, L); [k.wall_at(x - .02, y - .02, 0, x + .12, y + .12, 2.7, L) for y in (y0 - .2, y1 + .1)]
    t.prism([(y0 - 1.0, 2.95), (y1 + 1.0, 2.62), (y1 + 1.0, 2.68), (y0 - 1.0, 3.01)], a - .7, b + .7, k.tin[1], L); [t.box(x - .6, -.95, 2.66, x + .6, -.85, 2.72, k.tube, L) for x in (51.0, 54.0)]; [k.lamp_at('door', L @ place(x, -.9, 2.45), 150, (.80, .95, 1.0), .3) for x in (51.0, 54.0)]; t.done()


def overhead(k, r):
    """What the towers wear on the outside, rooms nailed to them, and lines from house to house."""
    kit.GROUP = 'tower'; d = Part('ducts')
    for x, z, s in ((17, 15, 1), (31, 12.5, 1), (67, 17, -1), (82, 13.5, -1), (97, 10.5, -1)): y = WEST if s > 0 else EAST; d.tube([(x, y - s * 2, z + 7), (x, y + s * .9, z + 7), (x, y + s * 1.4, z), (x, y + s * 3.0, z - 2.2)], .55, k.pipe[r.randrange(2)], L, 12, 2.4, k.iron); k.steam_at(x, y + s * 3.4, z - 2.4, 3.0, 4.6, 0, L)
    for z, s in ((22, 1), (24, 1), (20, -1), (22.5, -1)): y = WEST + .5 if s > 0 else EAST - .5; a, b = TOWERS[0 if s > 0 else 1]; d.tube([(a + 1, y, z), (b - 1, y, z)], .32, k.pipe[r.randrange(3)], L, 10, 3.0, k.iron)
    for x, z, s in ((12, 19, 1), (24, 25, 1), (38, 17.5, 1), (45, 27, 1), (66, 24, -1), (74, 26, -1), (88, 17.5, -1), (100, 24, -1)): k.pod(d, 0, 0, 4.0, 2.7, 2.4, L @ (place(x, WEST, z) if s > 0 else place(x + 4, EAST, z, PI)), True, r)
    d.done(); kit.GROUP = 'overhead'; o = Part('over head')
    for i in range(20): x = r.choice((r.uniform(5, 45), r.uniform(64, 102))); o.wire((x, FRONT, r.uniform(7, 10)), (x + r.uniform(-3, 3), STREET, r.uniform(8, 12)), k.dark, r.uniform(.3, .6), r.choice((.014, .02, .035)), L)
    for x, z in ((12, 9.0), (26.5, 8.2), (71, 8.4), (86, 9.4)):
        o.wire((x, LANE, z), (x + .6, BACK, z - .1), k.dark, .3, .012, L); [o.box(x + .1 + .1 * i, LANE + .2 + i * .55, z - 1.3, x + .14 + .1 * i, LANE + .65 + i * .55, z - .25, r.choice(k.cloth), L) for i in range(4)]
    for x, e in ((10, 1), (38, -1), (72, 1), (99, -1)): k.lampost(o, 0, 0, L @ (place(x, FRONT + .1) if e > 0 else place(x, STREET - .1, 0, PI)), 5.0, 1.4) if x in (99,) else None
    o.done()


def people(k):
    D = math.radians
    for x, y, a in ((50.6, .6, 180), (53.0, .6, 175), (52.0, -2.4, 5), (54.6, -2.4, -10), (57.6, -5.2, 160), (48.6, 9.4, -60)): k.spot('post', x, y, 0, D(a), L)
    for x, y, a in ((8.4, 8.5, 200), (22.0, 8.6, 170), (30.4, 1.6, 20), (41.6, 8.8, 190), (66.0, 8.7, 180), (74.4, 1.5, -10), (89.0, 8.6, 200), (100.0, 8.9, 150), (-6.6, 3.0, 20)): k.spot('haunt', x, y, .12 if 6.8 < y < 10 and not 46 < x < 62 or 0 < y < 2.4 else 0, D(a), L)
    for x, y in FIRES: [k.spot('post' if i else 'haunt', x + 1.05 * math.cos(a), y + 1.05 * math.sin(a), 0, a + PI / 2, L) for i, a in enumerate((2.6, 3.9) if y > 0 else (.6, 2.0))]
    for x, y, z, w, h, warm in ((28.2, 7.4, 0, 2.4, 4.4, 1), (12.0, FRONT + .4, 0, 3.0, 4.6, 0), (39.0, BACK - .4, 0, 2.6, 4.0, 0), (70.0, FRONT + .4, 0, 3.2, 5.0, 0), (89.0, BACK - .4, 0, 2.6, 4.0, 0), (53.6, -9.4, 3.0, 4.2, 5.0, 0)): k.steam_at(x, y, z, w, h, warm, L)
    for what, x, y, z, pitch in (('vent', 17, -11.5, 13, .8), ('pump', 40, -3.4, 2.4, 1.05), ('vent', 82, 11.5, 12, .9), ('pump', 56.6, -7.7, 10.6, .8)): k.hum_at(what, x, y, z, pitch, L)


if __name__ == '__main__':
    arg = dict(a.split('=') for a in sys.argv[sys.argv.index('--') + 1:]) if '--' in sys.argv else {}
    view = {'yard': ((40, 5.6, 1.7), (58, -5.0, 4.6), 18), 'street': ((3, 5.0, 1.7), (40, 4.9, 3.6), 22), 'top': ((20, 40, 60), (54, 0, 0), 24)}[arg.get('cam', 'yard')]
    begin((.075, .125, .15), .55); k = Kit(); build(k); t = Part('towers')
    for (a, b), y0, y1 in ((TOWERS[0], WEST - 52, WEST), (TOWERS[1], EAST, EAST + 52)): t.box(a, y0, -10, b, y1, 160, k.heavy, L)
    t.done(); shoot(os.path.abspath(arg.get('out', BUILD + 'chutes.png')), L @ Vector(view[0]), L @ Vector(view[1]), view[2], (960, 540), int(arg.get('s', 20)), fog=(.085, .145, .16), near=12, far=150, thick=.9, exposure=.8)

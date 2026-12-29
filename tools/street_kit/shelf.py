# The Shelf for the game, a rough draft of its first 240 m: from the terrace of Darwin's Gate northwards along the outer
# slope. The sketch it follows is sketch_shelf.py. A street cut into the hill, on its left a wall with a gutter at its
# foot and houses on it, on its right the drop, with houses on legs. Up the stairs, back along the walk on the wall: a round.
#   shelf_south  five stretches, past the tower on the slope
#   shelf_north  five more, to where the hill is still in the way
# In a stretch: X ahead, Y up the hill, Z over 100 m. Where it runs: shelf_line.json, tools/way_planner/shelf_table.gd reads it too.
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from types import SimpleNamespace
import kit
from kit import *

LINE = json.load(open(HERE + '/shelf_line.json')); PI = math.pi; ORIGIN = (1160.0, 100.0, -240.0)
NODES = [Vector((x - ORIGIN[0], -(z - ORIGIN[2]), 0)) for x, z in LINE['nodes']]; LEVELS = [y - ORIGIN[1] for y in LINE['levels']]; BACKS = LINE['backs']; WALK = LINE['walk'] - ORIGIN[1]
OUT_, IN_, WALL, FRONT, STEPS_AT, STEPS_LONG = -4.0, 3.2, 4.5, 8.8, 3.0, 1.7
HALF = [0.0] + [(NODES[i + 1] - NODES[i]).to_2d().angle_signed((NODES[i] - NODES[i - 1]).to_2d()) / 2 for i in range(1, len(NODES) - 1)] + [0.0]

class Stretch:
    def __init__(s, i):
        d = NODES[i + 1] - NODES[i]; s.i, s.long, s.a, s.b = i, d.length, LEVELS[i], LEVELS[i + 1]; s.at = Matrix.Translation(NODES[i]) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z')
        s.low = min(s.a, s.b); s.t0, s.t1 = math.tan(HALF[i]), math.tan(HALF[i + 1]); s.r = random.Random(40 + i)

    def x0(s, y): return y * s.t0
    def x1(s, y): return s.long - y * s.t1
    def back(s, x): return BACKS[s.i] + (BACKS[s.i + 1] - BACKS[s.i]) * x / s.long
    def under(s, x, y): p = s.at @ Vector((x, y, 0)); return kit.ground(ORIGIN[0] + p.x, ORIGIN[2] - p.y) - ORIGIN[1]
    def put(s, x, y, z=0.0, yaw=0.0): return s.at @ place(x, y, z, yaw)

    def slab(s, p, ya, yb, za, zb, m, a=None, b=None):
        """A strip along the street, cut at its ends as the street bends, or straight at a, b."""
        q = [(s.x0(ya) if a is None else a, ya), (s.x1(ya) if b is None else b, ya), (s.x1(yb) if b is None else b, yb), (s.x0(yb) if a is None else a, yb)]; p.prism(q, za, zb, m, s.at, axis='z')

    def floor(s, k, ya, yb, z, a=None, b=None): k.floor_at('stone', min(s.x0(ya), s.x0(yb)) if a is None else a, ya, max(s.x1(ya), s.x1(yb)) if b is None else b, yb, z, s.at)


def ground_(k, s, stairs):
    """The street, the wall, the terrace on it and what holds the hill back behind it."""
    i, r = s.i, s.r; g = Part('street'); has = abs(s.a - s.b) > .01; e0, e1 = STEPS_AT, STEPS_AT + STEPS_LONG
    for z, a, b in ((s.a, None, e0), (s.b, e1, None)) if has else ((s.a, None, None),):
        s.slab(g, OUT_, IN_, z - .5, z, k.paving, a, b); s.slab(g, IN_, IN_ + .18, z - .6, z + .03, k.pale, a, b); s.slab(g, IN_ + .18, WALL - .25, z - .7, z - .16, k.water, a, b); s.slab(g, WALL - .25, WALL + .2, z - .6, z + .10, k.stone, a, b); s.slab(g, OUT_ - .4, OUT_, z - .9, z + .14, k.stone, a, b)
        s.floor(k, OUT_ - .3, WALL, z, a, b)
        x = s.x0(IN_) + .2 if a is None else a
        while x < (s.x1(IN_) if b is None else b) - 1.2: g.box(x, IN_ + .14, z - .04, x + 1.1, WALL - .2, z + .02, k.iron, s.at) if int(x / 1.2) % 4 < 2 else None; x += 1.2
    if has:
        up = s.b > s.a; foot, head = (Vector((e0 if up else e1, .05, s.low)), Vector((e1 if up else e0, .05, max(s.a, s.b)))); k.steps(g, s.at @ foot, s.at @ head, WALL + .1 - OUT_ + .4, k.stone, k.pale); kit.FLIGHTS[-1] = (*kit.FLIGHTS[-1][:3], 8.0); g.box(e0, OUT_ - .4, s.low - 1, e1, WALL + .2, s.low - .25, k.stone, s.at)
    n = max(1, round(s.long / 3.0))
    for j in range(n): # under its outer edge
        a, b = s.long * j / n, s.long * (j + 1) / n; g.box(a - .05, OUT_ - .35, min(s.under(a, OUT_ - .4), s.under(b, OUT_ - .4)) - 1.5, b + .05, OUT_ + .1, s.low - .45, k.heavy if j % 2 else k.stone, s.at)
    # the wall
    m = k.wall[(i // 2) % 4]; s.slab(g, WALL, WALL + .8, s.low - 1, WALK - .3, m); s.slab(g, WALL - .22, max(BACKS[i], BACKS[i + 1]) + .3, WALK - .32, WALK, k.floor); k.wall_at(s.x0(WALL) - .3, WALL, s.low - 1, s.x1(WALL) + .3, WALL + 2, WALK - .25, s.at); s.floor(k, WALL - .15, max(BACKS[i], BACKS[i + 1]), WALK)
    for j in range(int(s.long / 5.5) + 1):
        x = 1.0 + j * 5.5
        if x > s.x1(WALL) - .6 or stairs and stairs[0] - 1 < x < stairs[0] + stairs[1] + 2.2: continue
        g.prism([(WALL + .1, s.low - .6), (WALL - .75, s.low - .6), (WALL - .25, WALK - .4), (WALL + .1, WALK - .4)], x - .4, x + .4, k.stone, s.at); k.wall_at(x - .4, WALL - .6, s.low - .5, x + .4, WALL, WALK - .5, s.at)
    for z, R, m in ((WALK - .75, .22, k.pipe[1]), (WALK - 1.25, .10, k.pipe[0])): g.tube([(s.x0(WALL) - .1, WALL - .34, z), (s.x1(WALL) + .1, WALL - .34, z)], R, m, s.at, 9, 2.4, k.iron)
    for x in (6.5, 14.5, 21.0): # what the hill gives up
        if stairs and stairs[0] - 1 < x < stairs[0] + stairs[1] + 2.5: continue
        g.tube([(x, WALL + .2, s.low + 2.3), (x, WALL - .5, s.low + 2.2)], .15, k.pipe[1], s.at, 9); q = [(x - .12, WALL - .56, s.low + 2.2), (x + .12, WALL - .56, s.low + 2.2), (x + .2, WALL - .72, s.low - .1), (x - .2, WALL - .72, s.low - .1)]; g.add([s.at @ Vector(v) for v in q], [(0, 1, 2, 3)], k.fall)
    for x in (4.2, 11.5, 18.5): k.bulb(g, 0, 3.0, s.put(x, WALL, s.b, PI), watts=150)
    # behind the terrace
    a, b = s.at @ Vector((s.x0(BACKS[i]), BACKS[i], 0)), s.at @ Vector((s.x1(BACKS[i + 1]), BACKS[i + 1], 0)); k.retain(g, (a.x, a.y), (b.x, b.y), lambda x, y: kit.ground(ORIGIN[0] + x, ORIGIN[2] - y) - ORIGIN[1], thick=.7, foot=WALK, low=WALK + 2.4); g.done()


def stair(k, s, a, run):
    """From the street up along the wall to the walk on it."""
    p = Part('stair'); y0, y1 = 2.3, 3.8; k.steps(p, s.at @ Vector((a, (y0 + y1) / 2, s.b)), s.at @ Vector((a + run, (y0 + y1) / 2, WALK)), y1 - y0, k.stone, k.pale); p.prism([(a, s.b - .2), (a + run, s.b - .2), (a + run, WALK - .3), (a + .3, s.b)], y0, WALL, k.wall[1], s.at, axis='y')
    for j in range(1, 7): h = (WALK - s.b) * j / 7; k.wall_at(a + run * j / 7, y0, s.b, a + run * (j + 1) / 7, WALL, s.b + h - .45, s.at)
    e = a + run; p.box(e, y0, WALK - .4, e + 1.8, WALL, WALK, k.stone, s.at); k.floor_at('stone', e - .1, y0, e + 1.8, WALL + .2, WALK, s.at); p.box(e + 1.5, y0 + .05, s.b - .5, e + 1.8, y0 + .4, WALK - .4, k.stone, s.at); k.wall_at(e, y0, s.b, e + 1.8, y1, WALK - .5, s.at); p.box(e, y0 + .1, s.b - .5, e + 1.7, y1, WALK - .4, k.wall[1], s.at)
    k.fence(p, [(a, y0 + .06, s.b), (e, y0 + .06, WALK), (e + 1.74, y0 + .06, WALK), (e + 1.74, WALL, WALK)], k.rust, s.at); p.done(); return a + run, e + 1.8


NAMES = ('BROTH', 'WIRE', 'BEDS', 'TEA', 'FISH', 'BOOTS', 'PAWN', 'COAL', 'SOUP', 'ROPE', 'REPAIR', 'NOODLES')
def shops(n, r): return tuple(('counter', r.choice(NAMES)) if r.random() < .55 else (r.choice(('shut', 'door')), None) for _ in range(n))


def houses_up(k, s):
    """On the wall. Where the tower stands close behind it there is only room for a hive of tin."""
    B = min(BACKS[s.i], BACKS[s.i + 1]); a = max(s.x0(FRONT), s.x0(B)) + .5; b = min(s.x1(FRONT), s.x1(B)) - .5; r = s.r
    if B < 14:
        kit.GROUP = 'up_%d' % s.i; p = Part('hive'); n = int((b - a) / 2.9); k.hive(p, s.put(b, B - .1, WALK, PI), n, 3, 30 + s.i, deep=2.3, walk=.8); p.done(); return
    n, x, j = int((b - a) / 3.2), b, 0
    while n >= 3:
        c = 3 if n >= 6 or n == 3 else min(n, 4); kit.GROUP = 'up_%d_%d' % (s.i, j); W = c * 3.2; k.house(s.put(x, FRONT, WALK, PI), c, 3.2, r.choice((2, 3, 3, 4)), B - FRONT - .3, 100 + s.i * 10 + j, arcade=3.0, ground=3.7, shops=shops(2, r), canopy='LONG LIGHT' if (s.i, j) == (4, 0) else None, lit=.55, pods=.3, cages=.35, name='up'); x -= W + .3; n = int((x - a) / 3.2); j += 1


def house_down(k, s, a, bays, floors, canopy=None):
    """Over the drop, on legs."""
    kit.GROUP = 'down_%d' % s.i; W, D = bays * 3.3, 9.0; at = s.put(a, OUT_ - .1, s.b); k.house(at, bays, 3.3, floors, D, 200 + s.i, arcade=3.0, ground=3.7, shops=shops(3, s.r), canopy=canopy, lit=.55, pods=.3, cages=.3, name='down', back=False)
    p = Part('legs'); p.box(0, -D, -.8, W, .3, -.28, k.heavy, at); k.wall_at(0, -D, -.8, W, 0, -.3, at); [k.fence(p, [(x, .05, .12), (x, -3.0, .12)], k.rust, at) for x in (.06, W - .06)]
    for x in (.5, W / 2, W - .5):
        f = lambda y: s.under(a + x, OUT_ - .1 + y) - s.b - 1.0
        for y in (-1.2, -D / 2, -D + .4): p.bar((x, y, -.3), (x, y, min(f(y), -1)), .42, k.rust, at)
        p.bar((x, -D + .4, min(-1, f(-D + .4) * .6)), (x, -1.2, -.4), .22, k.rust, at)
    q = at @ place(W, -D - .02, 0, PI); k.front(p, bays, 3.3, floors + 1, .6, 2.9, q, random.Random(s.i), k.wall[s.i % 4], lit=.6, pods=.35, cages=.3); p.done()


def edge(k, s, a, b, bare=False):
    """Where nobody has built over the drop one looks out over the ice."""
    kit.GROUP = 'edge_%d' % s.i; p = Part('edge'); r = s.r; e0, e1 = STEPS_AT, STEPS_AT + STEPS_LONG; y = OUT_ - .15; pts = [(a, y, s.a if a < e0 else s.b)]
    if a < e0 < b: pts += [(e0, y, s.a), (e1, y, s.b)]
    k.fence(p, pts + [(b, y, s.b)], k.rust, s.at)
    if b - max(a, e1) > 8:
        x = max(a, e1) + 3; k.lampost(p, 0, 0, s.put(x, OUT_ + .25, s.b), 5.2, 1.6); x += 2.2; p.box(x, OUT_ + .3, s.b, x + 2.4, OUT_ + .85, s.b + .45, k.stone, s.at); k.wall_at(x, OUT_ + .3, s.b, x + 2.4, OUT_ + .85, s.b + .45, s.at); k.spot('seat', x + 1.2, OUT_ + .58, s.b + .45, 0, s.at)
        if not bare:
            k.clutter(p, x + 5, OUT_ + .8, s.put(0, 0, s.b), r, 4, .9)
            k.spot('haunt', x + 3.6, OUT_ + .8, s.b, PI, s.at)
    p.done()


def stall(k, s, x, name):
    p = Part('stall'); q = s.put(x, OUT_ + 1.55, s.b); k.shop(p, 0, 3.6, 0, 2.4, q, s.r, 'counter', name, room=1.0); p.box(-.2, -1.3, 2.45, 3.8, 1.2, 2.6, k.tin[1], q); [p.box(e, -1.2, 0, e + .1, 0, 2.45, k.tin[0], q) for e in (0, 3.5)]; k.wall_at(0, -1.3, 0, 3.6, -1.0, 2.6, q); k.wall_at(0, -.06, 0, 3.6, .32, 1.05, q); p.done()


def cells(k, first, last):
    """Rooms further up the hill and down it, each on a little wall or on legs. Nobody gets there."""
    kit.GROUP = 'far_cells_%d' % first; c = Part('cells'); r = random.Random(first)
    for _ in range(34):
        s = Stretch(r.randrange(first, last)); x = r.uniform(0, 24); y = r.uniform(25, 62) if r.random() < .7 else -r.uniform(19, 36); p = s.at @ Vector((x, y, 0)); X, Z = ORIGIN[0] + p.x, ORIGIN[2] - p.y; w, d, h = r.uniform(4, 8), r.uniform(4, 6), r.choice((2.7, 5.2, 5.2, 7.8)); lean = r.uniform(-.25, .25)
        if X < 1172 and -222 < Z < -140 and y > 0: continue # the tower
        q = s.put(x, y, s.under(x, y) + (1.4 if y > 0 else 2.6), PI + lean); c.box(0, -d, 0, w, 0, h, r.choice(k.tin + k.wall), q); c.box(-.3, -d - .2, -5, w + .3, .7, 0, k.stone if y > 0 else k.rust, q); c.box(-.2, -d, h, w + .2, .25, h + .25, r.choice(k.tin), q); k.wall_at(-.3, -d - .2, -5, w + .3, .7, h, q)
        for f in range(int(h / 2.6)):
            for j in range(int(w / 2.4)): k.window(c, .5 + j * 2.4, f * 2.6 + .8, 1.2, 1.1, q @ place(0, .28), r.random() < .55, r, 0)
    c.done()


# Which stretches have stairs (from where, how long), a house over the drop (from where, bays, floors, canopy) or a stall.
STAIRS = {0: (6.0, 12.0), 5: (8.5, 9.0), 9: (6.5, 12.4)}
DOWN = {2: (4.5, 5, 2, None), 4: (6.5, 4, 1, 'ROOMS'), 5: (6.0, 5, 3, None), 6: (6.5, 5, 2, 'BATHS')}
STALLS = {3: (13.0, 'SOUP'), 8: (13.0, 'FISH')}


def stretch(k, i):
    s = Stretch(i); kit.GROUP = 'ground_%d' % i; ground_(k, s, STAIRS.get(i)); hole = None
    if i in STAIRS: kit.GROUP = 'ground_%d' % i; hole = stair(k, s, *STAIRS[i])
    kit.GROUP = 'ground_%d' % i; p = Part('walk'); y = WALL - .1; a, b = s.x0(y), s.x1(y)
    for u, v in ((a, hole[0]), (hole[1], b)) if hole else ((a, b),): k.fence(p, [(u, y, WALK), (v, y, WALK)], k.rust, s.at)
    k.spot('haunt', 11 if i % 2 else 5, WALL + .8, WALK, PI, s.at); k.spot('haunt', 20.5, 1.9, s.b, PI if i % 2 else 0, s.at); p.done(); houses_up(k, s)
    if i in DOWN: x, bays, floors, canopy = DOWN[i]; house_down(k, s, x, bays, floors, canopy); edge(k, s, s.x0(OUT_), x); edge(k, s, x + bays * 3.3, s.x1(OUT_)) if s.x1(OUT_) - x - bays * 3.3 > .3 else None
    else: edge(k, s, s.x0(OUT_), s.x1(OUT_), i in STALLS)
    if i in STALLS: kit.GROUP = 'edge_%d' % i; stall(k, s, *STALLS[i])
    kit.GROUP = 'ground_%d' % i; w = Part('wires')
    for _ in range(0 if i in STAIRS else 4): x = s.r.uniform(3, 20); w.wire((x, FRONT, s.r.uniform(WALK + 4, WALK + 7)), (x + s.r.uniform(-4, 4), OUT_ - (.2 if i in DOWN else 0), s.b + 5.2), k.dark, .7, .022, s.at)
    w.done(); return s


def ends(k):
    """Where the hill is still in the way, the street stops at a wall with a gate nobody has opened yet."""
    s = Stretch(9); kit.GROUP = 'ground_9'; p = Part('end'); top = lambda x, y: kit.ground(ORIGIN[0] + x, ORIGIN[2] - y) - ORIGIN[1]
    for a, b, foot, low in ((BACKS[10] + .7, WALL - .2, WALK, WALK + 2.4), (WALL + .3, OUT_ - .4, s.b, s.b + 3.2)): u, v = s.at @ Vector((s.long, a, 0)), s.at @ Vector((s.long, b, 0)); k.retain(p, (u.x, u.y), (v.x, v.y), top, thick=.7, foot=foot, low=low)
    q = s.put(s.long - .06, -.4, s.b, PI / 2); p.box(-1.7, 0, 0, 1.7, .14, 2.8, k.tin[2], q); [p.box(x, -.02, 0, x + .14, .22, 2.95, k.iron, q) for x in (-1.8, -.07, 1.66)]; p.box(-1.8, -.02, 2.8, 1.8, .22, 3.0, k.iron, q); k.word('NORTH', q @ place(0, .24, 2.3), .42, k.warm, wide=2.6, deep=.01); p.done()


def south(k): [stretch(k, i) for i in range(5)]; cells(k, 0, 5)
def north(k): [stretch(k, i) for i in range(5, 10)]; ends(k); cells(k, 5, 10)


def hole(i):
    """What of the hill has to go for a stretch."""
    s = Stretch(i); a0 = -.5 if i == 0 else None; q = [(s.x0(OUT_ - .3) if a0 is None else a0, OUT_ - .3), (s.x1(OUT_ - .3), OUT_ - .3), (s.x1(BACKS[i + 1] + .35), BACKS[i + 1] + .35), (s.x0(BACKS[i] + .35) if a0 is None else a0, BACKS[i] + .35)]
    return [tuple((s.at @ Vector((x, y, 0)))[:2]) for x, y in q]


PIECES = {'shelf_south': SimpleNamespace(build=south, OPEN=[hole(i) for i in range(5)]), 'shelf_north': SimpleNamespace(build=north, OPEN=[hole(i) for i in range(5, 10)])}

# The Shelf for the game, a rough draft of its first 500 m: from the terrace of Darwin's Gate northwards along the outer
# slope. The sketch it follows is sketch_shelf.py. A street cut into the hill, on its left a wall with a gutter at its
# foot, on its right the parapet of the belt with its line of light and the drop. Up the stairs, back along the walk on the wall: a round.
# It is tight where a tower stands over it (TIGHT) and gets air from there on: a house, then a yard, then a house, and one looks out.
#   shelf_south  five stretches, past the tower on the slope
#   shelf_north  five more
#   shelf_gallery  where the hill is steepest: the street goes under a roof on columns, the houses stand on it
#   shelf_rooms  three more between houses
#   shelf_square  and three with a square out over the drop, to where the hill is still in the way
# In a stretch: X ahead, Y up the hill, Z over 100 m. Where it runs: shelf_line.json, tools/way_planner/shelf_table.gd reads it too.
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from types import SimpleNamespace
import kit
from kit import *

LINE = json.load(open(HERE + '/shelf_line.json')); PI = math.pi; ORIGIN = (1160.0, 100.0, -240.0)
NODES = [Vector((x - ORIGIN[0], -(z - ORIGIN[2]), 0)) for x, z in LINE['nodes']]; LEVELS = [y - ORIGIN[1] for y in LINE['levels']]; BACKS = LINE['backs']; WALK = LINE['walk'] - ORIGIN[1]
OUT_, IN_, WALL, FRONT, STEPS_AT, STEPS_LONG = -4.0, 3.2, 4.5, 8.8, 3.0, 1.7; NICHE = 3.6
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


def ground_(k, s, stairs, niches=(), roofed=False):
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
    m = k.wall[(i // 2) % 4]; ends_ = [None] + [v for x, _ in niches for v in (x, x + NICHE)] + [None]
    for a, b in zip(ends_[::2], ends_[1::2]): s.slab(g, WALL, WALL + .8, s.low - 1, WALK - .3, m, a, b); k.wall_at(s.x0(WALL) - .3 if a is None else a, WALL, s.low - 1, s.x1(WALL) + .3 if b is None else b, WALL + 2, WALK - .25, s.at)
    s.slab(g, WALL - .22, max(BACKS[i], BACKS[i + 1]) + .3, WALK - .32, WALK, k.floor); s.floor(k, WALL - .15, max(BACKS[i], BACKS[i + 1]), WALK)
    for j in range(int(s.long / 5.5) + 1):
        x = 1.0 + j * 5.5
        if x > s.x1(WALL) - .6 or any(q - .6 < x < q + NICHE + .6 for q, _ in niches) or stairs and stairs[0] - 1 < x < stairs[0] + stairs[1] + 2.2: continue
        g.prism([(WALL + .1, s.low - .6), (WALL - .75, s.low - .6), (WALL - .25, WALK - .4), (WALL + .1, WALK - .4)], x - .4, x + .4, k.stone, s.at); k.wall_at(x - .4, WALL - .6, s.low - .5, x + .4, WALL, WALK - .5, s.at)
    for z, R, m in ((WALK - (1.25 if roofed else .75), .22, k.pipe[1]), (WALK - (1.75 if roofed else 1.25), .10, k.pipe[0])): g.tube([(s.x0(WALL) - .1, WALL - .34, z), (s.x1(WALL) + .1, WALL - .34, z)], R, m, s.at, 9, 2.4, k.iron)
    for x in (6.5, 14.5, 21.0): # what the hill gives up
        if any(q - .5 < x < q + NICHE + .5 for q, _ in niches) or stairs and stairs[0] - 1 < x < stairs[0] + stairs[1] + 2.5: continue
        g.tube([(x, WALL + .2, s.low + 2.3), (x, WALL - .5, s.low + 2.2)], .15, k.pipe[1], s.at, 9); q = [(x - .12, WALL - .56, s.low + 2.2), (x + .12, WALL - .56, s.low + 2.2), (x + .2, WALL - .72, s.low - .1), (x - .2, WALL - .72, s.low - .1)]; g.add([s.at @ Vector(v) for v in q], [(0, 1, 2, 3)], k.fall)
    for x in (4.2, 11.5, 18.5):
        if not any(q - .3 < x < q + NICHE + .3 for q, _ in niches): k.bulb(g, 0, 3.0, s.put(x, WALL, s.b, PI), watts=240)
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
        kit.GROUP = 'up_%d' % s.i; p = Part('hive'); n = int((b - a) / 2.9); k.hive(p, s.put(b, B - .1, WALK, PI), n, 3, 30 + s.i, deep=2.3 if B >= 11 else 1.9, walk=.8 if B >= 11 else .7); p.done(); return
    if s.i not in TIGHT: # one house, and room beside it
        kit.GROUP = 'up_%d' % s.i; W = 5 * 3.2; x = b - 1.0 if s.i % 2 else a + W + 1.0; k.house(s.put(x, FRONT, WALK, PI), 5, 3.2, r.choice((2, 3)), B - FRONT - .3, 100 + s.i * 10, arcade=3.0, ground=3.7, shops=shops(3, r), lit=.55, pods=.3, cages=.35, name='up'); return
    n, x, j = int((b - a) / 3.2), b, 0
    while n >= 3:
        c = 3 if n >= 6 or n == 3 else min(n, 4); kit.GROUP = 'up_%d_%d' % (s.i, j); W = c * 3.2; k.house(s.put(x, FRONT, WALK, PI), c, 3.2, r.choice((2, 3, 3, 4)), B - FRONT - .3, 100 + s.i * 10 + j, arcade=3.0, ground=3.7, shops=shops(2, r), canopy='LONG LIGHT' if (s.i, j) == (4, 0) else None, lit=.55, pods=.3, cages=.35, name='up'); x -= W + .3; n = int((x - a) / 3.2); j += 1


def yard(k, s, y0, y1, kind):
    """Nothing but air on the wall or on the roof: washing, or fish on racks, and somebody who looks out over the ice. y1 is up the hill."""
    kit.GROUP = 'yard_%d' % s.i; p, r, z = Part('yard'), s.r, WALK; a, b = max(s.x0(y0), s.x0(y1)) + 2.0, min(s.x1(y0), s.x1(y1)) - 2.0; rows = (y0 + .8, y0 + 2.4) if y1 - y0 > 3 else (y0 + .8,)
    if kind == 0:
        for y in rows:
            [p.bar((x, y, z), (x, y, z + 3.0), .09, k.iron, s.at) for x in (a, b)]; p.wire((a, y, z + 2.95), (b, y, z + 2.95), k.dark, .35, .015, s.at); x = a + r.uniform(.5, 1.6)
            while x < b - 1.6: w = r.uniform(.7, 1.3); p.box(x, y - .02, z + r.uniform(1.45, 1.75), x + w, y + .02, z + 2.68, r.choice(k.cloth), s.at); x += w + r.uniform(.3, 2.6)
        k.hum_at('canvas', (a + b) / 2, y0 + 1.5, z + 2, 1.4 + .1 * (s.i % 4), s.at)
    else:
        for x in (a + 1.0, a + 6.2, a + 11.4):
            for y in rows:
                for e in (x, x + 3.6): p.bar((e, y - .5, z), (e, y, z + 2.1), .08, k.wood, s.at); p.bar((e, y + .5, z), (e, y, z + 2.1), .08, k.wood, s.at)
                p.bar((x - .2, y, z + 2.05), (x + 3.8, y, z + 2.05), .07, k.wood, s.at); q = x + .25
                while q < x + 3.4: h = r.uniform(.35, .6); p.prism([(q + .05, z + 2.03), (q, z + 2.03 - h * .6), (q + .03, z + 2.03 - h), (q + .07, z + 2.03 - h), (q + .10, z + 2.03 - h * .6)], y - .025, y + .025, k.wood if r.random() < .5 else k.rust, s.at, axis='y'); q += r.uniform(.16, .5)
    y = (y0 + y1) / 2; p.wire((a - .6, y, z + 3.6), (b + .6, y, z + 3.6), k.dark, .3, .015, s.at); [p.bar((x, y, z), (x, y, z + 3.6), .1, k.iron, s.at) for x in (a - .6, b + .6)]
    for n in range(5): x = a + (b - a) * (n + .5) / 5; p.box(x - .16, y - .16, z + 2.85, x + .16, y + .16, z + 3.25, k.warm, s.at); k.lamp_at('street', s.at @ Matrix.Translation((x, y, z + 2.7)), 420, (1.0, .66, .32), .16)
    k.lampost(p, 0, 0, s.put(b + .6, y0 + .1, z, 0), 4.4, 1.2); e = b - 4.2; y = y0 - .55; p.box(e, y, z, e + 2.4, y + .5, z + .45, k.wood, s.at); k.wall_at(e, y, z, e + 2.4, y + .5, z + .45, s.at); k.spot('seat', e + .7, y + .25, z + .45, PI, s.at); k.spot('haunt', a + 2.4, y0 - .4, z, PI, s.at); k.clutter(p, a - .6, y1 - .9, s.put(0, 0, z), r, 5, .8); p.done()


def niche(k, s, x, name):
    """A shop in the rock behind the wall, a plate over the gutter before it."""
    p = Part('niche'); q = s.put(x + NICHE, WALL + .1, s.b, PI); k.shop(p, 0, NICHE, 0, 2.7, q, s.r, 'counter', name, room=1.3); p.box(0, -1.5, 2.72, NICHE, .1, WALK - s.b - .3, k.stone, q); p.box(0, -1.6, -.3, NICHE, 0, 0, k.floor, q); p.box(0, .1, -.05, NICHE, 1.5, .03, k.iron, q); p.box(0, -1.7, 0, NICHE, -1.4, 2.8, k.heavy, q)
    for a, b in ((-.12, 0), (NICHE, NICHE + .12)): p.box(a, -1.5, 0, b, .15, 2.8, k.stone, q)
    k.floor_at('stone', 0, -1.4, NICHE, .2, 0, q); k.wall_at(0, -1.9, 0, NICHE, -1.4, WALK - s.b - .2, q); k.wall_at(0, -1.4, 2.9, NICHE, 0, WALK - s.b - .3, q); k.wall_at(0, -.06, 0, NICHE, .32, 1.05, q); p.done()


def roof_ends(k, s, p):
    for x, is_end in ((s.x0(0) + .1, s.i - 1 not in NICHES), (s.x1(0) - .1, s.i + 1 not in NICHES)): # across the ends of the roof
        if is_end: k.fence(p, [(x, OUT_ - .55, WALK), (x, WALL - .1, WALK)], k.rust, s.at)


def gallery(k, s):
    """The roof over the street, what carries it, and the houses on it with their backs to the sea."""
    g = Part('roof'); s.slab(g, OUT_ - .7, WALL, WALK - .75, WALK, k.heavy); s.slab(g, OUT_ - .8, OUT_ - .5, WALK - 1.0, WALK + .12, k.stone); s.floor(k, OUT_ - .6, WALL, WALK); k.wall_at(s.x0(OUT_), OUT_ - .6, WALK - .7, s.x1(OUT_), WALL, WALK - .1, s.at)
    for x in (1.2, 6.6, 12.0, 17.4, 22.6):
        if x > s.x1(OUT_) - .3: continue
        z = s.a if x < STEPS_AT else s.b; k.column(g, x, OUT_ + .5, z, WALK - 1.3, s.at, .5); k.wall_at(x - .62, OUT_ - .1, z, x + .62, OUT_ + 1.1, WALK - .8, s.at); g.box(x - .35, OUT_ - .4, WALK - 1.3, x + .35, WALL, WALK - .75, k.heavy, s.at)
    for x in (4.0, 9.3, 14.7, 20.0): g.box(x - .7, -.5, WALK - .86, x + .7, -.2, WALK - .75, k.lamp, s.at); k.lamp_at('street', s.at @ Matrix.Translation((x, -.35, WALK - .9)), 900, (1.0, .70, .38), .25)
    for x, y in ((7.9, -1.9), (17.6, .5)): g.box(x, y, WALK - 2.75, x + .03, y + 1.9, WALK - .8, k.cloth[1], s.at); g.bar((x, y - .1, WALK - .85), (x, y + 2.0, WALK - .85), .06, k.iron, s.at)
    g.done(); kit.GROUP = 'roof_%d' % s.i
    if s.i not in ON_ROOF: # open to the sea
        p = Part('seaward'); y = OUT_ - .55; k.fence(p, [(s.x0(y), y, WALK), (s.x1(y), y, WALK)], k.rust, s.at); roof_ends(k, s, p); p.done(); yard(k, s, .2, 3.4, s.i % 2); return
    a = s.x0(OUT_) + (.3 if s.i % 2 else 5.2); bays = 5; W, D = bays * 3.2, 8.4; at = s.put(a, 3.9, WALK); floors = (2, 1, 3, 2, 2)[s.i % 5]
    k.house(at, bays, 3.2, floors, D, 300 + s.i, arcade=3.0, ground=3.7, shops=shops(3, s.r), canopy='ROOMS' if s.i == 14 else None, lit=.55, pods=.3, cages=.35, name='on the roof'); p = Part('seaward')
    q = at @ place(W, -D - .02, 0, PI); k.front(p, bays, 3.2, floors + 1, .8, 2.9, q, random.Random(s.i), k.wall[s.i % 4], lit=.6, pods=.35, cages=.3); y = OUT_ - .55
    for u, v in ((s.x0(y), a), (a + W, s.x1(y))):
        if v - u > .3: k.fence(p, [(u, y, WALK), (v, y, WALK)], k.rust, s.at)
    roof_ends(k, s, p)
    k.fence(p, [(.06, .05, .12), (.06, -3.0, .12)], k.rust, at) if a - s.x0(y) > 1.5 else None; p.done()


def square(k, s):
    """A square out over the drop, on a wall with rooms in it: stalls, benches, a wide view."""
    g = Part('square'); z, y0, a, b = s.b, -16.0, 2.0, 22.0; g.box(a, y0, z - .5, b, OUT_, z, k.paving, s.at); foot = min(s.under(x, y) for x in (a, b) for y in (y0, OUT_)) - 1.5; g.box(a + .3, y0 + .3, foot, b - .3, OUT_ - .2, z - .5, k.wall[2], s.at); k.floor_at('stone', a, y0, b, OUT_ - .2, z, s.at); k.wall_at(a, y0, z - 3, b, OUT_, z - .4, s.at)
    g.box(a, y0 - .15, z - .7, b, y0 + .2, z + .14, k.stone, s.at); k.fence(g, [(a, OUT_ - .15, z), (a, y0 + .1, z), (b, y0 + .1, z), (b, OUT_ - .15, z)], k.rust, s.at); k.front(g, 6, 3.3, 2, -6.4, 2.9, s.put(b, y0 + .3, z, PI), random.Random(5), k.wall[2], lit=.6, pods=.2, cages=.3)
    for x, y, w in ((5, -13.6, 0), (19, -13.6, 0), (12, -9.2, 0)): k.lampost(g, 0, 0, s.put(x, y, z, w), 5.4, 1.6)
    for x, y in ((8.0, -15.0), (14.5, -15.0), (6.2, -7.0), (12.6, -7.0)): g.box(x, y, z, x + 2.6, y + .6, z + .45, k.stone, s.at); k.wall_at(x, y, z, x + 2.6, y + .6, z + .45, s.at); k.spot('seat', x + 1.3, y + .3, z + .45, PI if y < -10 else 0, s.at)
    for x, y, w in ((4.6, -10.4, 1.2), (12.0, -13.0, PI), (13.4, -12.6, 2.6), (18.6, -10.8, -1.4), (9.6, -6.0, .4)): k.spot('haunt', x, y, z, w, s.at)
    g.done(); stall(k, s, 9.0, 'BROTH', y=-11.4, yaw=0); stall(k, s, 20.6, 'FISH', y=-9.6, yaw=PI / 2); stall(k, s, 3.4, 'TEA', y=-6.4, yaw=-PI / 2); k.steam_at(10.8, -11.8, z + 2.4, 1.4, 3.0, 1, s.at)


def house_down(k, s, a, bays, floors, canopy=None):
    """Over the drop, on legs."""
    kit.GROUP = 'down_%d' % s.i; W, D = bays * 3.3, 9.0; at = s.put(a, OUT_ - .1, s.b); k.house(at, bays, 3.3, floors, D, 200 + s.i, arcade=3.0, ground=3.7, shops=shops(3, s.r), canopy=canopy, lit=.55, pods=.3, cages=.3, name='down', back=False)
    p = Part('legs'); p.box(0, -D, -.8, W, .3, -.28, k.heavy, at); k.wall_at(0, -D, -.8, W, 0, -.3, at); [k.fence(p, [(x, .05, .12), (x, -3.0, .12)], k.rust, at) for x in (.06, W - .06)]
    for x in (.5, W / 2, W - .5):
        f = lambda y: s.under(a + x, OUT_ - .1 + y) - s.b - 1.0
        for y in (-1.2, -D / 2, -D + .4): p.bar((x, y, -.3), (x, y, min(f(y), -1)), .42, k.rust, at)
        p.bar((x, -D + .4, min(-1, f(-D + .4) * .6)), (x, -1.2, -.4), .22, k.rust, at)
    q = at @ place(W, -D - .02, 0, PI); k.front(p, bays, 3.3, floors + 1, .6, 2.9, q, random.Random(s.i), k.wall[s.i % 4], lit=.6, pods=.35, cages=.3); p.done()


def parapet(k, s, a, b):
    """The one of the belt, level by level, a pier beside the steps between them."""
    m = _line.setdefault(0, None) or glow('belt_line_0', AMBER, 5.0, uneven=0); _line[0] = m; e0, e1 = STEPS_AT - .15, STEPS_AT + STEPS_LONG + .15; has = abs(s.a - s.b) > .01; p, q = Part('parapet'), Part('line'); here = kit.GROUP; ya, yb = OUT_ - .35, OUT_
    runs = [(u, v, z) for u, v, z in ((a, min(b, e0), s.a), (max(a, e1), b, s.b)) if v - u > .05] if has else [(a, b, s.b)]
    for u, v, z in runs:
        # An end of the stretch is cut as the street bends.
        c, d = (None if abs(e - f) < .01 else e for e, f in ((u, s.x0(OUT_)), (v, s.x1(OUT_)))); s.slab(p, ya, yb, z - .3, z + .92, k.stone, c, d); s.slab(p, ya - .1, yb + .08, z + .92, z + 1.04, k.pale, c, d); s.slab(q, yb, yb + .07, z + .58, z + .80, m, c, d); s.slab(q, ya - .12, ya, z + .40, z + .80, m, c, d)
        k.wall_at(u - .1, ya - .05, z - .2, v + .1, yb, z + 1.04, s.at); kit.RAILS.append((s.at @ Vector((u, OUT_ - .1, z)), s.at @ Vector((v, OUT_ - .1, z))))
    if has and a < e0 and b > e1: h = max(s.a, s.b) + 1.12; p.box(e0, ya - .1, s.low - .3, e1, yb + .08, h, k.stone, s.at); k.wall_at(e0, ya - .1, s.low - .3, e1, yb + .08, h, s.at); kit.RAILS.append((s.at @ Vector((e0, OUT_ - .1, s.a)), s.at @ Vector((e1, OUT_ - .1, s.b))))
    p.done(); kit.GROUP = 'line_%d' % (s.i // 4); q.done(); kit.GROUP = here


def edge(k, s, a, b, bare=False):
    """Where nobody has built over the drop one looks out over the ice."""
    kit.GROUP = 'edge_%d' % s.i; parapet(k, s, a, b); p = Part('edge'); r = s.r; e1 = STEPS_AT + STEPS_LONG
    if b - max(a, e1) > 8:
        x = max(a, e1) + 3; k.lampost(p, 0, 0, s.put(x, OUT_ + .25, s.b), 5.2, 1.6); x += 2.2; p.box(x, OUT_ + .3, s.b, x + 2.4, OUT_ + .85, s.b + .45, k.stone, s.at); k.wall_at(x, OUT_ + .3, s.b, x + 2.4, OUT_ + .85, s.b + .45, s.at); k.spot('seat', x + 1.2, OUT_ + .58, s.b + .45, 0, s.at)
        if not bare:
            k.clutter(p, x + 5, OUT_ + .8, s.put(0, 0, s.b), r, 4, .9)
            k.spot('haunt', x + 3.6, OUT_ + .8, s.b, PI, s.at)
    p.done()


def stall(k, s, x, name, y=OUT_ + 1.55, yaw=0.0):
    p = Part('stall'); q = s.put(x, y, s.b, yaw); k.shop(p, 0, 3.6, 0, 2.4, q, s.r, 'counter', name, room=1.0); p.box(-.2, -1.3, 2.45, 3.8, 1.2, 2.6, k.tin[1], q); p.box(0, -1.3, 0, 3.6, -1.2, 2.45, k.tin[2], q); [p.box(e, -1.2, 0, e + .1, 0, 2.45, k.tin[0], q) for e in (0, 3.5)]; k.wall_at(0, -1.3, 0, 3.6, -1.0, 2.6, q); k.wall_at(0, -.06, 0, 3.6, .32, 1.05, q); p.done()


def cells(k, first, last):
    """Six rooms further up the hill, wall to wall, each on a little wall of its own. Nobody gets there."""
    kit.GROUP = 'far_cells_%d' % first; c = Part('cells'); r = random.Random(first + 7); s = Stretch(HAMLETS[first][0]); x, y = 1.0, HAMLETS[first][1]
    for n in range(6):
        w, d, h, yy = r.uniform(4, 6.5), r.uniform(4, 6), r.choice((2.7, 5.2, 5.2)), y + r.uniform(-2.5, 2.5); q = s.put(x + w, yy, max(s.under(x, yy), s.under(x + w, yy)) + .6, PI + r.uniform(-.08, .08)); x += w + r.uniform(.4, 1.8)
        c.box(0, -d, 0, w, 0, h, r.choice(k.tin + k.wall), q); c.box(-.3, -d - .2, -6, w + .3, .7, 0, k.stone, q); c.box(-.2, -d, h, w + .2, .25, h + .25, r.choice(k.tin), q); k.wall_at(-.3, -d - .2, -6, w + .3, .7, h, q)
        for f in range(int(h / 2.6)):
            for m in range(int(w / 2.4)): k.window(c, .5 + m * 2.4, f * 2.6 + .8, 1.2, 1.1, q @ place(0, .28), r.random() < .55, r, 0)
    c.done()


# Which stretches have stairs (from where, how long), a house over the drop (from where, bays, floors, canopy) or a stall.
STAIRS = {0: (6.0, 12.0), 5: (8.5, 9.0), 9: (6.5, 12.4), 15: (6.5, 12.4), 20: (6.5, 9.4)}
DOWN = {2: (4.5, 5, 2, None), 4: (6.5, 4, 1, 'ROOMS'), 16: (5.5, 4, 3, 'ROOMS')}
STALLS = {3: (13.0, 'SOUP'), 8: (13.0, 'FISH'), 12: (12.0, 'SOUP'), 20: (13.0, 'TEA')}
# Under the roof: shops in the rock. And where the square is.
NICHES = {10: ((8.0, 'WIRE'), (15.5, 'TEA')), 11: ((9.5, 'NOODLES'),), 13: ((12.0, 'LAMPS'),), 14: ((8.0, 'PAWN'), (15.5, 'BROTH'))}
SQUARE = 19
# At the foot of the tower the houses stand wall to wall. Farther on these have one on the wall, those one on the roof, the others a yard.
TIGHT, HOUSES, ON_ROOF = range(5), (7, 9, 15, 18), (10, 14)
# For each piece: where the rooms on the hill are, a stretch and how far up.
HAMLETS = {0: (4, 36), 5: (8, 40), 10: (12, 34), 15: (17, 44), 18: (19, 32)}
AMBER, _line = (1.0, .52, .14), {} # as on the lived-in slope, belt.py


def under_roof(k, s):
    i = s.i; [niche(k, s, *q) for q in NICHES[i]]; gallery(k, s); kit.GROUP = 'edge_%d' % i; parapet(k, s, s.x0(OUT_), s.x1(OUT_)); p = Part('edge'); x = 9.0; p.box(x - 1.2, OUT_ + .25, s.b, x + 1.2, OUT_ + .8, s.b + .45, k.stone, s.at); k.wall_at(x - 1.2, OUT_ + .25, s.b, x + 1.2, OUT_ + .8, s.b + .45, s.at); k.spot('seat', x, OUT_ + .53, s.b + .45, 0, s.at)
    k.spot('haunt', 14.8, OUT_ + .6, s.b, PI, s.at); k.spot('haunt', 20.4, 6.0, WALK, PI, s.at); b_ = Part('lane'); [k.bulb(b_, 0, 3.0, s.put(x, s.back(x) - .1, WALK, PI), watts=130) for x in (5.0, 13.0, 21.0)]; b_.done(); p.done()


def stretch(k, i):
    s = Stretch(i); kit.GROUP = 'ground_%d' % i; roofed = i in NICHES; ground_(k, s, STAIRS.get(i), NICHES.get(i, ()), roofed); hole = None
    if roofed: under_roof(k, s); return s
    if i in STAIRS: kit.GROUP = 'ground_%d' % i; hole = stair(k, s, *STAIRS[i])
    if i == SQUARE: kit.GROUP = 'square'; square(k, s)
    kit.GROUP = 'ground_%d' % i; p = Part('walk'); y = WALL - .1; a, b = s.x0(y), s.x1(y)
    for u, v in ((a, hole[0]), (hole[1], b)) if hole else ((a, b),): k.fence(p, [(u, y, WALK), (v, y, WALK)], k.rust, s.at)
    (i in TIGHT or i in HOUSES) and k.spot('haunt', 11 if i % 2 else 5, WALL + .8, WALK, PI, s.at); k.spot('haunt', 20.5, 1.9, s.b, PI if i % 2 else 0, s.at); p.done(); i % 2 == 0 and k.hum_at('stream', 12.0, IN_ + .7, s.b, .92 + .04 * (i % 5), s.at)
    if i in TIGHT or i in HOUSES: houses_up(k, s)
    else: yard(k, s, FRONT - .3, min(BACKS[i], BACKS[i + 1]), i // 2 % 2)
    if i in DOWN: x, bays, floors, canopy = DOWN[i]; house_down(k, s, x, bays, floors, canopy); edge(k, s, s.x0(OUT_), x); edge(k, s, x + bays * 3.3, s.x1(OUT_)) if s.x1(OUT_) - x - bays * 3.3 > .3 else None
    elif i == SQUARE: edge(k, s, s.x0(OUT_), 2.0); edge(k, s, 22.0, s.x1(OUT_))
    else: edge(k, s, s.x0(OUT_), s.x1(OUT_), i in STALLS)
    if i in STALLS: kit.GROUP = 'edge_%d' % i; stall(k, s, *STALLS[i])
    kit.GROUP = 'ground_%d' % i; w = Part('wires')
    for _ in range(3 if i in (1, 2, 3) else 0): x = s.r.uniform(3, 20); w.wire((x, FRONT, s.r.uniform(WALK + 4, WALK + 7)), (x + s.r.uniform(-4, 4), OUT_ - (.2 if i in DOWN else 0), s.b + 5.2), k.dark, .7, .022, s.at)
    w.done(); return s


def ends(k):
    """The street goes on as the belt (belt.py), the walk over the wall ends there."""
    last = len(NODES) - 2; s = Stretch(last); kit.GROUP = 'ground_%d' % last; p = Part('end'); u, v = s.at @ Vector((s.long, BACKS[-1] + .7, 0)), s.at @ Vector((s.long, WALL - .2, 0)); k.retain(p, (u.x, u.y), (v.x, v.y), lambda x, y: kit.ground(ORIGIN[0] + x, ORIGIN[2] - y) - ORIGIN[1], thick=.7, foot=WALK, low=WALK + 2.4); p.done()


def build(first, last):
    """The stretches from first up to last, a piece of its own in the game."""
    def made(k): [stretch(k, i) for i in range(first, last)]; ends(k) if last == len(NODES) - 1 else None; cells(k, first, last)
    return made


def hole(i):
    """What of the hill has to go for a stretch."""
    s = Stretch(i); a0 = -.5 if i == 0 else None; q = [(s.x0(OUT_ - .3) if a0 is None else a0, OUT_ - .3), (s.x1(OUT_ - .3), OUT_ - .3), (s.x1(BACKS[i + 1] + .35), BACKS[i + 1] + .35), (s.x0(BACKS[i] + .35) if a0 is None else a0, BACKS[i] + .35)]
    return [tuple((s.at @ Vector((x, y, 0)))[:2]) for x, y in q]


PIECES = {name: SimpleNamespace(build=build(*of), OPEN=[hole(i) for i in range(*of)]) for name, of in LINE['pieces'].items()}

# The belt round the island, plain (docs/island_belt_plan.md): 7.2 km of street from the end of the Shelf to the terrace of
# Darwin's Gate, so that one can go round. In every stretch the same four things: the street, the warm channel on the side of the
# hill, the parapet with the line of light whose colour says where one is, and the pipe. What the hill does decides the rest: a wall
# where it is cut, a mole where it falls away a little, legs where it falls away much.
#   piece=belt_01 ... belt_19, from belt_line.json (belt_fit.py)
# In a stretch: X ahead, Y up the hill, Z up from the street.
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from types import SimpleNamespace
import kit
from kit import *

LINE = json.load(open(HERE + '/belt_line.json')); PI = math.pi; NODES = [Vector((x, -z, 0)) for x, z in LINE['nodes']]; LEVELS = LINE['levels']; LAST = len(NODES) - 2
OUT_, IN_, WALL = -4.0, 3.1, 4.7
HALF = [0.0] + [(NODES[i + 1] - NODES[i]).to_2d().angle_signed((NODES[i] - NODES[i - 1]).to_2d()) / 2 for i in range(1, len(NODES) - 1)] + [0.0]
# The lived-in slope has the amber of the Shelf.
AMBER = (1.0, .52, .14); _lines = {}


def line_of(place, soft=False):
    """soft: for what repeats it within a place."""
    if (place, soft) not in _lines: _lines[(place, soft)] = glow('belt_line_%d%s' % (place + 1, '_soft' if soft else ''), tuple(LINE['places'][place]['colour']) if place >= 0 else AMBER, 1.5 if soft else 5.0, uneven=0)
    return _lines[(place, soft)]


class Stretch:
    def __init__(s, i, origin):
        d = NODES[i + 1] - NODES[i]; s.i, s.long, s.rise, s.origin = i, d.length, LEVELS[i + 1] - LEVELS[i], origin; turn = Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z')
        s.at = Matrix.Translation(NODES[i] - Vector((origin[0], -origin[2], 0)) + Vector((0, 0, LEVELS[i] - origin[1]))) @ turn; s.tilted = s.at @ Matrix.Rotation(-math.atan2(s.rise, s.long), 4, 'Y')
        s.t0, s.t1 = math.tan(HALF[i]), math.tan(HALF[i + 1]); s.r = random.Random(900 + i)

    def x0(s, y): return y * s.t0 - (.6 if s.i == 0 else 0)
    def x1(s, y): return s.long - y * s.t1 + (.6 if s.i == LAST else 0)
    def z(s, x): return s.rise * x / s.long
    def under(s, x, y): p = s.at @ Vector((x, y, 0)); return kit.ground(s.origin[0] + p.x, s.origin[2] - p.y) - (s.at.translation.z + s.origin[1]) - s.z(x)
    def put(s, x, y, z=0.0, yaw=0.0): return s.at @ place(x, y, s.z(x) + z, yaw)

    def slab(s, p, ya, yb, za, zb, m, a=None, b=None):
        """A strip along the street, climbing with it, cut at its ends as the street bends, or straight at a, b."""
        q = [(s.x0(ya) if a is None else a, ya), (s.x1(ya) if b is None else b, ya), (s.x1(yb) if b is None else b, yb), (s.x0(yb) if a is None else a, yb)]; v = [s.at @ Vector((x, y, s.z(x) + z)) for z in (za, zb) for x, y in q]
        p.add(v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0), (4, 5, 6, 7)], m, fine=min(abs(yb - ya), max(abs(zb - za), .05)) if zb - za < .5 else abs(yb - ya))


def street(k, s, bay, pipe=True, steam=True):
    g = Part('street'); s.slab(g, OUT_, IN_, -.5, 0, k.paving); s.slab(g, IN_, IN_ + .2, -.6, .04, k.pale); s.slab(g, IN_ + .2, WALL - .25, -.75, -.22, k.water); s.slab(g, WALL - .25, WALL + .1, -.75, .12, k.stone)
    e = .25; k.floor_at('stone', min(s.x0(OUT_), s.x0(WALL)) - e, OUT_ - .4, max(s.x1(OUT_), s.x1(WALL)) + e, WALL + .1, 0, s.tilted)
    for x in (4.0, 12.0, 20.0): g.box(x, IN_ + .1, -.06, x + 1.6, WALL - .2, .03, k.iron, s.put(0, 0) @ Matrix.Translation((0, 0, s.z(x) - s.z(0)))) # plates over the channel
    # the pipe of the city, on brackets over the channel
    if pipe: g.tube([(s.x0(WALL - .35), WALL - .35, .62 + s.z(s.x0(WALL - .35))), (s.x1(WALL - .35), WALL - .35, .62 + s.z(s.x1(WALL - .35)))], .24, k.pipe[1], s.at, 9, 4.0, k.iron); [g.box(x - .08, WALL - .7, s.z(x) - .1, x + .08, WALL + .1, s.z(x) + .4, k.iron, s.at) for x in (2.5, 8.5, 14.5, 20.5)]
    if pipe: k.wall_at(0, WALL - .62, -.2, s.long, WALL, .86, s.tilted)
    s.i % 2 == 0 and k.hum_at('stream', 12.0, IN_ + .8, s.z(12), .92 + .16 * ((s.i * 7) % 5) / 4, s.at)
    if s.i % 2 and steam: k.steam_at(*(s.at @ Vector((10.0, IN_ + .7, s.z(10) - .1))), 1.5, 2.6, 0, Matrix.Identity(4))
    g.done()


# Where a way into the caldera begins: from where to where the wall of the hill is open for it (links.py).
MOUTHS = {39: (6.0, 18.0), 141: (6.0, 18.0)}


def hill_side(k, s, posts=True):
    """What holds the slope back, as high as the slope is there; where it is low, posts with lamps."""
    g = Part('hill side'); n = 8; tops = []
    for j in range(n):
        a, b = s.long * j / n, s.long * (j + 1) / n; m = (a + b) / 2; h = max(s.under(a, WALL + .9), s.under(m, WALL + .9), s.under(b, WALL + .9)) + .45; h = round(max(1.1, h) / .5) * .5; tops.append(h); z = s.z(m)
        if s.i in MOUTHS and MOUTHS[s.i][0] - .1 < m < MOUTHS[s.i][1] + .1: continue
        g.box(a - .08, WALL, z - 4.0, b + .08, WALL + .8, z + h, k.wall[(s.i // 3 + (j == 3)) % 4], s.at); g.box(a - .1, WALL - .08, z + h - .05, b + .1, WALL + .95, z + h + .12, k.stone, s.at); k.wall_at(a - .1, WALL, z - 1, b + .1, WALL + .8, z + h, s.at)
        if h > 3 and j % 2 == 0: g.prism([(WALL + .1, -.6), (WALL - .22, -.6), (WALL - .06, h - .3), (WALL + .1, h - .3)], a + .1, a + .8, k.stone, s.at @ Matrix.Translation((0, 0, z)))
    for x in (6.0, 18.0) if s.i not in MOUTHS else ():
        if tops[int(x / s.long * n)] > 3.2: k.bulb(g, 0, 2.7, s.put(x, WALL, 0, PI), watts=170)
        elif posts and x < 12: k.lampost(g, 0, 0, s.put(x, WALL - .95, 0, PI), 4.8, 1.5)
    g.done(); return tops


def sea_side(k, s, bay, ways=()):
    """The parapet, and what the street stands on. bay: from where to where it is open for a look-out. ways: the same for
    a stop of the carriage."""
    g = Part('sea side'); n = 8; drop = [s.under(s.long * (j + .5) / n, OUT_ - .5) for j in range(n)]; cut = [d > .5 for d in drop]; y = OUT_ - .4
    for j in range(n):
        a, b = s.long * j / n, s.long * (j + 1) / n; m = (a + b) / 2; z = s.z(m)
        if cut[j]: h = max(1.0, round((drop[j] + .8) / .5) * .5); g.box(a - .08, OUT_ - .8, z - .8, b + .08, OUT_, z + h, k.wall[(s.i // 3) % 4], s.at); g.box(a - .1, OUT_ - .9, z + h - .05, b + .1, OUT_ + .06, z + h + .12, k.stone, s.at); k.wall_at(a - .1, OUT_ - .8, z - .8, b + .1, OUT_, z + h, s.at)
        elif drop[j] > -9: g.box(a - .05, OUT_ - .3, z + min(s.under(a, OUT_ - .4), s.under(b, OUT_ - .4)) - 1.5, b + .05, OUT_ + .3, z - .45, k.heavy if j % 2 else k.stone, s.at)
        elif j % 3 == 1: # legs
            for yy in (OUT_ + .5, WALL - 1.0): g.box(m - .5, yy - .45, z + min(s.under(m, yy) - 2, -1), m + .5, yy + .45, z - .7, k.heavy, s.at)
            g.box(m - .6, OUT_ - .2, z - 1.5, m + .6, WALL, z - .5, k.stone, s.at)
    if min(drop) <= -9: s.slab(g, OUT_ - .1, WALL, -1.0, -.5, k.heavy)
    runs = pieces_of([bay] if bay else ways)
    if not any(cut):
        for a, b in runs: s.slab(g, OUT_ - .35, OUT_, -.5, .92, k.stone, a, b); s.slab(g, OUT_ - .45, OUT_ + .08, .92, 1.04, k.pale, a, b); u, v = s.x0(OUT_) if a is None else a, s.x1(OUT_) if b is None else b; k.wall_at(u - .1, OUT_ - .4, -.2, v + .1, OUT_, 1.04, s.tilted); kit.RAILS.append((s.at @ Vector((u, OUT_ - .1, s.z(u))), s.at @ Vector((v, OUT_ - .1, s.z(v)))))
    else:
        for j in range(n):
            for a, b in () if cut[j] else [(max(s.long * j / n, a or 0), min(s.long * (j + 1) / n, b or s.long)) for a, b in runs]:
                if b - a < .05: continue
                s.slab(g, OUT_ - .35, OUT_, -.5, .92, k.stone, a - .1, b + .1); s.slab(g, OUT_ - .45, OUT_ + .08, .92, 1.04, k.pale, a - .1, b + .1); k.wall_at(a - .1, OUT_ - .4, -.2, b + .1, OUT_, 1.04, s.tilted); kit.RAILS.append((s.at @ Vector((a, OUT_ - .1, s.z(a))), s.at @ Vector((b, OUT_ - .1, s.z(b)))))
    if bay: # out over the edge
        a, b = bay; m = (a + b) / 2; q = s.put(m, 0); w = (b - a) / 2; g.box(-w, OUT_ - 3.6, -.45, w, OUT_, 0, k.floor, q); g.prism([(OUT_ - 3.4, -.45), (OUT_ + .2, -.45), (OUT_ + .2, -2.6)], -w + .4, -w + .8, k.rust, q); g.prism([(OUT_ - 3.4, -.45), (OUT_ + .2, -.45), (OUT_ + .2, -2.6)], w - .8, w - .4, k.rust, q); k.floor_at('stone', -w, OUT_ - 3.6, w, OUT_ + .2, 0, q)
        k.fence(g, [(-w, OUT_ - .1, 0), (-w + .05, OUT_ - 3.55, 0), (w - .05, OUT_ - 3.55, 0), (w, OUT_ - .1, 0)], k.rust, q); g.box(-1.5, OUT_ - 1.7, 0, 1.5, OUT_ - 1.1, .45, k.stone, q); k.wall_at(-1.5, OUT_ - 1.7, 0, 1.5, OUT_ - 1.1, .45, q); k.spot('seat', -.6, OUT_ - 1.4, .45, 0, q); k.spot('haunt', w - .8, OUT_ - 2.9, 0, 0, q)
    g.done(); return any(cut)


def light_line(k, s, bay, cut, ways=()):
    """Along the parapet, or along the wall where the street is in a cutting, and seen from the sea as well."""
    p = Part('line'); m = line_of(LINE['place'][s.i])
    for a, b in pieces_of([bay] if bay else ways): s.slab(p, OUT_, OUT_ + .07, .58, .80, m, a, b); s.slab(p, OUT_ - .92 if cut else OUT_ - .47, OUT_ - .80 if cut else OUT_ - .35, .40, .80, m, a, b)
    p.done()


def pieces_of(gaps):
    """What is left of a stretch between some gaps: from and to, None for its ends."""
    ends = [None] + [v for gap in gaps for v in gap] + [None]; return list(zip(ends[::2], ends[1::2]))


def gate(k, s):
    """Where a place begins: a frame over the street with its name on it."""
    m = line_of(LINE['place'][s.i]); p = Part('gate'); q = s.put(2.0, 0)
    for y in (OUT_ + .1, IN_ - .75): p.box(-.35, y, -.3, .35, y + .7, 5.4, k.heavy, q); k.wall_at(-.35, y, 0, .35, y + .7, 5.4, q); p.box(-.4, y + .25, .3, -.35, y + .45, 5.2, m, q); p.box(.35, y + .25, .3, .4, y + .45, 5.2, m, q)
    p.box(-.45, OUT_, 5.2, .45, IN_, 6.5, k.stone, q); name = LINE['places'][LINE['place'][s.i]]['name']
    for a, x in ((PI / 2, -.46), (-PI / 2, .46)): k.word(name, q @ Matrix.Translation((x, (OUT_ + IN_) / 2, 5.55)) @ Matrix.Rotation(a, 4, 'Z'), .62, k.warm, wide=5.8, deep=.02)
    p.done()


def gate_here(k, s):
    if LINE['place'][s.i] >= 0 and LINE['place'][s.i] != LINE['place'][s.i - 1]: gate(k, s)


def build(first, last, origin):
    def made(k):
        k.street_power = 1500
        for i in range(first, last):
            s = Stretch(i, origin); kit.GROUP = 'belt_%d' % ((i - first) // 2)
            if i in belt_stops.AT: belt_stops.stop(k, s); kit.GROUP = 'belt_%d' % ((i - first) // 2)
            if i in belt_places.BUILT: belt_places.BUILT[i](k, s); continue
            if i in belt_more.MORE: gate_here(k, s); belt_more.MORE[i](k, s); continue
            ways = belt_stops.gaps(s)
            high = max(s.under(x, OUT_ - .5) for x in (3, 8, 12, 16, 21)); bay = (8.0, 16.0) if i % 5 == 2 and high < -2.5 and not ways else None
            street(k, s, bay, pipe=i not in MOUTHS)
            if i in MOUTHS: p = Part('plate'); p.box(MOUTHS[i][0], IN_ + .1, -.06, MOUTHS[i][1], WALL + .3, .03, k.pale, s.put(0, 0)); p.done(); belt_places.pipe_dives(k, s, s.x0(WALL), 1); belt_places.pipe_dives(k, s, s.x1(WALL), -1)
            tops = hill_side(k, s); cut = sea_side(k, s, bay, ways)
            if i % 5 == 4 and i not in MOUTHS and min(tops[3:6]) > 2.4: # a bench over the warm channel
                p = Part('bench'); q = s.put(12.0, 0); p.box(-1.5, IN_ + .05, .0, 1.5, IN_ + .6, .45, k.wood, q); k.wall_at(-1.5, IN_ + .05, 0, 1.5, IN_ + .6, .45, q); k.spot('seat', -.7, IN_ + .33, .45, PI, q); k.spot('seat', .7, IN_ + .33, .45, PI, q); p.done()
            if i % 5 in (0, 3) and not ways: k.spot('haunt', 15.0, OUT_ + .7, s.z(15), PI, s.at)
            gate_here(k, s)
            kit.GROUP = 'line_%d' % ((i - first) // 4); light_line(k, s, bay, cut, ways)
    return made


def holes(s, ya, yb):
    """What of the hill has to go between two lines along a stretch, seen from above. Where it lies well under the street it stays: from
    below one would look through the hole at the ice."""
    n = 4; X = lambda t, y: s.x0(y) + (s.x1(y) - s.x0(y)) * t; begins = []
    for j in range(n):
        y = ya
        while y < yb and max(s.under(X((j + t) / n, y), y) for t in (0, .25, .5, .75, 1)) < -1.5: y += .5
        begins.append(max(ya, y - 1.0) if y < yb else None)
    if all(y == ya for y in begins): return [[(X(0, ya), ya), (X(1, ya), ya), (X(1, yb), yb), (X(0, yb), yb)]]
    return [[(X(j / n, y), y), (X((j + 1) / n, y), y), (X((j + 1) / n, yb), yb), (X(j / n, yb), yb)] for j, y in enumerate(begins) if y is not None]


def openings(first, last, origin):
    return [[tuple((s.at @ Vector((x, y, 0)))[:2]) for x, y in q] for s in (Stretch(i, origin) for i in range(first, last)) for q in holes(s, OUT_ - .95, WALL + .85) + belt_places.ahead(s) + belt_more.ahead_of(s)]


def piece(first, last): origin = (LINE['nodes'][first][0], 100.0, LINE['nodes'][first][1]); return SimpleNamespace(build=build(first, last, origin), OPEN=openings(first, last, origin), WIDE=2.0, KEEP=('tomb',))


import belt_places, belt_stops, belt_more  # they need what is above

PIECES = {name: piece(*of) for name, of in LINE['pieces'].items()}

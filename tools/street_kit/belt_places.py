# Four of the ten places on the belt (docs/island_belt_plan.md), rough. Each is what the hill offers there:
#   the wall house   51-79    one house of 700 m between the street and the north wind, five openings through it to the sea
#   the theatre      112-117  the hill makes a bay that looks west: steps in it, a stage over the drop, a frame round the sunset
#   the pass         216-220  a level spur where the road over the saddle comes down: a market under a roof like a fan
#   the baths        262-269  a gentle spur towards the morning sun: four rows of pools down to the ice
# belt.py asks BUILT for a stretch, and AHEAD for what else of the hill has to go there.
# In a stretch: X ahead, Y up the hill, Z up. Its `flat` frame has the height of the piece (100 m) instead of the street's.
from belt import *
import belt_stops

NAMES = ('BROTH', 'WIRE', 'TEA', 'FISH', 'BOOTS', 'COAL', 'SOUP', 'ROPE', 'NOODLES', 'LAMPS', 'PAWN', 'SALT')


# ---------------------------------------------------------------- what all of them need

def flat(s): return Matrix.Translation((0, 0, -s.at.translation.z)) @ s.at
def land(s, x, y): p = s.at @ Vector((x, y, 0)); return kit.ground(s.origin[0] + p.x, s.origin[2] - p.y) - s.origin[1]
def level(s, x): return s.at.translation.z + s.z(x)


def strip(s, p, ya, yb, za, zb, m, a=None, b=None, fine=None):
    """Like Stretch.slab, but level, at heights of the piece."""
    q = [(s.x0(ya) if a is None else a, ya), (s.x1(ya) if b is None else b, ya), (s.x1(yb) if b is None else b, yb), (s.x0(yb) if a is None else a, yb)]; f = flat(s)
    p.add([f @ Vector((x, y, z)) for z in (za, zb) for x, y in q], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0), (4, 5, 6, 7)], m, fine=fine or sorted((abs(yb - ya), abs(zb - za), 3))[1])


def floor(k, s, ya, yb, z, a=None, b=None, kind='stone', tilted=False):
    k.floor_at(kind, min(s.x0(ya), s.x0(yb)) if a is None else a, ya, max(s.x1(ya), s.x1(yb)) if b is None else b, yb, z, s.tilted if tilted else flat(s))


def bank(k, p, s, a, b, z, rail='fence', m=None, thick=.5, every=3.0):
    """What a floor ends at, from a to b with the floor to the left of it: a wall where the ground is higher, and where it is lower a wall down to it
    and a railing. z: how high the floor is, or how high at a and at b."""
    za, zb = z if isinstance(z, tuple) else (z, z); A, B = Vector((*a, 0)), Vector((*b, 0)); L = (B - A).length
    if L < .05: return
    f = flat(s) @ Matrix.Translation(A) @ Matrix.Rotation(math.atan2(B.y - A.y, B.x - A.x), 4, 'Z'); n = max(1, round(L / every)); m = m or k.wall[(s.i // 3) % 4]
    def under(x): q = f @ Vector((x, -thick - .7, 0)); return kit.ground(s.origin[0] + q.x, s.origin[2] - q.y) - s.origin[1]
    for j in range(n):
        x0, x1 = L * j / n, L * (j + 1) / n; h = [under(x) for x in (x0, (x0 + x1) / 2, x1)]; u, v = za + (zb - za) * j / n, za + (zb - za) * (j + 1) / n; e = .04
        if max(h) > min(u, v) + .4: t = round((max(max(h) + .45, max(u, v) + 1.05)) / .5 + .3) * .5; p.box(x0 - e, -thick, min(u, v) - 1.2, x1 + e, 0, t, m, f); p.box(x0 - e, -thick - .12, t - .05, x1 + e, .08, t + .12, k.stone, f); k.wall_at(x0 - e, -thick - .4, min(u, v) - 1, x1 + e, 0, t, f); continue
        p.box(x0 - e, -thick, min(h) - 1.5, x1 + e, 0, min(u, v) - .02, m, f); j % 2 == 0 and max(u, v) - min(h) > 5 and p.prism([(-thick - 1.0, min(h) - 1.5), (0, min(h) - 1.5), (0, min(u, v) - .6), (-thick - .1, min(u, v) - .6)], (x0 + x1) / 2 - .35, (x0 + x1) / 2 + .35, k.heavy, f)  # not where two of them meet: a face with all its corners covered counts as one nobody sees
        if rail == 'parapet': p.prism([(-.35, 0), (0, 0), (0, 1.0), (-.35, 1.0)], x0 - e, x1 + e, k.stone, f @ Matrix.Translation((0, 0, min(u, v)))); k.wall_at(x0 - e, -.4, min(u, v) - .2, x1 + e, 0, max(u, v) + 1.04, f); kit.RAILS.append((f @ Vector((x0, -.1, u)), f @ Vector((x1, -.1, v))))
        elif rail: k.fence(p, [(x0, -.12, u), (x1, -.12, v)], k.rust, f)


def booth(k, q, r, name=None, w=3.4):
    """A stall under an awning of cloth, q its left foot, it sells towards +y. Without a name its shutter is down."""
    p = Part('booth'); c = r.choice(k.cloth + [k.faded]); k.shop(p, 0, w, 0, 2.35, q, r, 'counter' if name else 'shut', name, room=1.0); p.box(0, -1.35, 0, w, -1.25, 2.9, r.choice(k.tin), q); k.wall_at(0, -1.35, 0, w, -1.0, 2.8, q); k.wall_at(0, -.2, 0, w, .32, 1.05 if name else 2.4, q)
    for e in (0, w - .08): p.box(e, -1.3, 0, e + .08, 0, 2.6, k.tin[r.randrange(4)], q); k.wall_at(e, -1.3, 0, e + .08, 0, 2.4, q); p.bar((e + .04, 1.45, 2.75), (e + .04, -.05, 2.3), .05, k.iron, q)
    p.add([q @ Vector(v) for v in ((-.25, -1.5, 3.25), (w + .25, -1.5, 3.25), (w + .25, 1.6, 2.72), (-.25, 1.6, 2.72))], [(0, 1, 2, 3)], c); [p.box(-.25 + j * (w + .5) / 6, 1.57, 2.45, -.25 + (j + .92) * (w + .5) / 6, 1.61, 2.74, c, q) for j in range(6)]
    for x in (.35, w - .35): lamp(k, p, q @ Matrix.Translation((x, 1.25, 2.34)))
    p.done()


def lamp(k, p, at, wide=.26):
    """A paper lamp."""
    p.box(-wide / 2, -wide / 2, -.16, wide / 2, wide / 2, .2, k.canopy, at); p.box(-.01, -.01, .2, .01, .01, .6, k.dark, at)


def string(k, p, a, b, at, n=6, sag=.7):
    """Lamps on a wire from a to b."""
    a, b = Vector(a), Vector(b); p.wire(a, b, k.dark, sag, .015, at, 8)
    for j in range(1, n): t = j / n; q = a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t) + .3)); lamp(k, p, at @ Matrix.Translation(q), .3)


def pipe_dives(k, s, x, back):
    """Where there is no room for the pipe of the city it goes down into the channel."""
    p = Part('pipe'); y = WALL - .35; z = level(s, x); p.tube([(x - back * .7, y, z + .62), (x + back * .5, y, z + .62), (x + back * .5, y, z - .6)], .24, k.pipe[1], flat(s), 9); p.done()


def sea_parapet(k, s, p, gaps=()):
    """The parapet of the belt with ways out through it: from, to."""
    a = None
    for g0, g1 in list(gaps) + [(None, None)]:
        s.slab(p, OUT_ - .35, OUT_, -.5, .92, k.stone, a, g0); s.slab(p, OUT_ - .45, OUT_ + .08, .92, 1.04, k.pale, a, g0); u, v = s.x0(OUT_) if a is None else a, s.x1(OUT_) if g0 is None else g0; k.wall_at(u - .05, OUT_ - .4, -.2, v + .05, OUT_, 1.04, s.tilted); kit.RAILS.append((s.at @ Vector((u, OUT_ - .1, s.z(u))), s.at @ Vector((v, OUT_ - .1, s.z(v))))); a = g1


# ---------------------------------------------------------------- the wall house

HOUSE, FRONT_, BACK_, GROUND_, HIGH, TOP = range(51, 80), -4.6, -15.0, 4.1, 3.0, 16.1
PORTALS, UP = (52, 61, 67, 71, 77), (51, 55, 60, 65, 70, 76)
SELLS = {52: 'TEA', 54: 'WIRE', 57: 'BROTH', 59: 'BOOTS', 62: 'NOODLES', 64: 'PAWN', 68: 'SOUP', 71: 'FISH', 74: 'LAMPS', 77: 'COAL'}


def wall_house(k, s):
    s.i in PORTALS and k.hum_at('nets', 10.0, -9.0, s.z(10) + 5, .84, s.at); s.i in UP and k.hum_at('vent', 6.0, -3.0, s.z(6) + 4, .9, s.at)
    i, r = s.i, random.Random(5100 + s.i); portal = (7.0, 17.0) if i in PORTALS else None; street(k, s, None); hill_side(k, s, posts=False); place_ = line_of(LINE['place'][i])
    # its mass, and the side that takes the wind: small deep windows and buttresses
    kit.GROUP = 'line_hull_%d' % (i // 2); g = Part('hull'); m = k.wall[(i // 6) % 4]; foot = min(s.under(x, BACK_ - .6) for x in (0, 6, 12, 18, 24)) - 1.5; foot = min(foot, -2); sides = [(None, portal[0]), (portal[1], None)] if portal else [(None, None)]; low = GROUND_ + HIGH if portal else GROUND_
    for a, b in sides:
        s.slab(g, BACK_, FRONT_ - 2.1, foot, GROUND_, m, a, b); u, v = min(s.x0(BACK_), s.x0(FRONT_)) if a is None else a, max(s.x1(BACK_), s.x1(FRONT_)) if b is None else b
        if portal: s.slab(g, BACK_, FRONT_, GROUND_, low, m, a, b); k.wall_at(u, BACK_, -1, v, FRONT_ - 2.1, low, s.tilted); k.wall_at(u, BACK_, GROUND_ - .1, v, FRONT_, low, s.tilted)
    s.slab(g, BACK_, FRONT_, low, TOP, m); s.slab(g, BACK_ - .25, FRONT_ + .2, TOP, TOP + .35, k.stone); u, v = min(s.x0(BACK_), s.x0(FRONT_)), max(s.x1(BACK_), s.x1(FRONT_)); k.wall_at(u, BACK_, low, v, FRONT_, TOP, s.tilted); s.slab(g, BACK_ - .3, BACK_ - .2, TOP + .02, TOP + .3, place_)
    L = s.x1(BACK_) - s.x0(BACK_); n = max(3, round(L / 3.0)); w = L / n; q = s.put(s.x1(BACK_), BACK_, 0, PI)
    for j in range(n):
        x = j * w; mid = s.x1(BACK_) - x - w / 2; ground = s.under(mid, BACK_ - 1.0)
        for f in range(-3, 5):
            z = (f * HIGH + GROUND_ - HIGH if f > 0 else f * HIGH) + .95
            if z - .5 < ground or r.random() < .16 or portal and f < 2 and portal[0] - 1.2 < mid < portal[1] + 1.2 and f >= 0: continue
            ww = r.choice((1.1, 1.1, 1.5, 2.1)); xx = x + (w - ww) / 2; g.add([q @ Vector(c) for c in ((xx, .05, z), (xx + ww, .05, z), (xx + ww, .05, z + 1.25), (xx, .05, z + 1.25))], [(0, 1, 2, 3)], k.lit if r.random() < .6 else k.glass); g.box(xx - .16, 0, z - .16, xx + ww + .16, .45, z, k.stone, q); g.box(xx - .16, 0, z + 1.25, xx + ww + .16, .55, z + 1.42, k.stone, q)
        if j % 3 == 0 and not (portal and portal[0] - .8 < mid + w / 2 < portal[1] + .8): h = min(ground, s.under(mid + w / 2, BACK_ - 1.5)) - 1.5; g.prism([(0, h), (2.0, h), (.55, TOP - 2.4), (0, TOP - 2.0)], x - .3, x + .3, k.heavy, q)
    g.done()
    # the street side: rooms on the ground, three galleries with a door for everybody
    kit.GROUP = 'house_%d' % i; p = Part('house'); f0 = s.x0(FRONT_) + .1; f1 = s.x1(FRONT_) - .1
    for a, b in ([(f0, portal[0]), (portal[1], f1)] if portal else [(f0, f1)]):
        W = b - a; n = max(1, round(W / 4.8)); at = s.put(a, FRONT_); kinds = [(('counter', SELLS[i]) if i in SELLS and j == n // 2 and (not portal or a > 10) else ('shut' if i in UP and j in (1, 2) else r.choice(('door', 'door', 'shut')), None)) for j in range(n)]; k.rooms(W, 0.0, 10.2, GROUND_, kinds, at, 1.9); p.box(0, -2.1, -.3, W, .5, .12, k.floor, at); p.box(0, -2.1, 3.1, W, -.05, GROUND_, m, at)
        for j, (kind, name) in enumerate(kinds): k.shop(p, j * W / n, W / n, .12, 3.0, at, r, kind, name)
        for j in range(n + 1): p.box(j * W / n - .22, -2.1, 0, j * W / n + .22, .12, GROUND_, k.heavy, at)
    for f in range(4):
        z = GROUND_ + f * HIGH; n = 7; w = (f1 - f0) / n; q = s.put(f0, FRONT_)
        for j in range(n):
            if portal and f == 0 and portal[0] - .3 < f0 + (j + 1) * w and f0 + j * w < portal[1] + .3: continue
            zz = z + s.z(f0 + (j + .5) * w) - s.z(f0)
            if f < 3 and (j + f) % 2: k.door(p, (j + .5) * w, zz, q, r.choice((k.pipe[2], k.pipe[1], k.wood, k.red)), .95, r.random() < .6)
            else: shallow_window(k, p, (j + .5) * w - .8, zz + .9, 1.6, 1.2, q, r.random() < .55, r)
            if f == 1 and r.random() < .5: p.box(j * w + .4, 1.5, zz + .25, j * w + r.uniform(1.2, 2.2), 1.56, zz + 1.02, r.choice(k.cloth), q)
        if f < 3:
            for x in (4.4, 18.0): portal and f == 0 or k.bulb(p, x, z + 2.76, s.put(0, FRONT_, s.z(x) - s.z(0)), watts=110)
            s.slab(p, FRONT_, -3.0, z - .22, z, k.stone); hole = (13.3, 14.9) if f == 0 and i in UP else None
            runs = [(s.x0(-3.0), hole[0]), (hole[1], s.x1(-3.0))] if hole else [(s.x0(-3.0), s.x1(-3.0))]
            for a, b in runs: (k.fence if f == 0 else lambda p, pts, m, at: p.rail(pts, m, at))(p, [(a, -3.06, z + s.z(a)), (b, -3.06, z + s.z(b))], k.rust, s.at)
    floor(k, s, FRONT_, -3.0, GROUND_, kind='steel', tilted=True); k.spot('haunt', 5.0, -3.6, GROUND_ + s.z(5), 0, s.at)
    if portal: k.fence(p, [(x, FRONT_ + .08, GROUND_ + s.z(x)) for x in portal], k.rust, s.at)
    if i in UP: # up to the first of them
        k.steps(p, s.at @ Vector((5.4, -2.3, s.z(5.4))), s.at @ Vector((13.3, -2.3, GROUND_ + s.z(13.3))), 1.3, k.iron, k.rust, solid=False); p.box(13.3, -3.0, GROUND_ - .15 + s.z(14), 14.9, -1.65, GROUND_ + s.z(14), k.iron, s.at); k.floor_at('steel', 13.3, -3.05, 14.9, -1.65, GROUND_, s.tilted)
        for y in (-2.95, -1.65): k.fence(p, [(5.4, y, s.z(5.4)), (13.3, y, GROUND_ + s.z(13.3))], k.rust, s.at)
        k.fence(p, [(13.3, -1.65, GROUND_ + s.z(13.3)), (14.9, -1.65, GROUND_ + s.z(14.9)), (14.9, -3.0, GROUND_ + s.z(14.9))], k.rust, s.at); p.box(14.7, -1.8, 0, 14.85, -1.65, GROUND_, k.rust, s.at)
        for j in range(3, 8): x = 5.4 + 7.9 * j / 8; k.wall_at(x, -2.95, 0, x + 1.0, -1.65, GROUND_ * j / 8 - .35 + s.z(x), s.at)
    if portal: # through it, and out over the drop, or to where the carriage stops
        a, b = portal; stops = i in belt_stops.AT; far = BACK_ if stops else BACK_ - 3.4; s.slab(p, far, OUT_, -.5, 0, k.paving, a, b); s.slab(p, BACK_ - .1, FRONT_, foot, -.5, k.stone, a, b); floor(k, s, far, OUT_, 0, a, b, tilted=True)
        if not stops: k.fence(p, [(x, y, s.z(x)) for x, y in ((a + .1, BACK_), (a + .1, BACK_ - 3.35), (b - .1, BACK_ - 3.35), (b - .1, BACK_))], k.rust, s.at)
        for x in () if stops else (a + 1, b - 1.4): p.prism([(BACK_ - 3.2, -.5), (BACK_, -.5), (BACK_, -3.6)], x, x + .4, k.rust, s.at)
        for y in (-7.5, -12.0): p.box((a + b) / 2 - .5, y, low - .1, (a + b) / 2 + .5, y + .25, low - .02, k.lamp, s.at); k.lamp_at('street', s.at @ Matrix.Translation(((a + b) / 2, y, low - .2)), 900, (1.0, .70, .38), .25)
        if not stops: p.box(a + 1.2, BACK_ - 2.7, 0, a + 3.6, BACK_ - 2.1, .45, k.stone, s.at); k.wall_at(a + 1.2, BACK_ - 2.7, 0, a + 3.6, BACK_ - 2.1, .45, s.at); k.spot('seat', a + 2.4, BACK_ - 2.4, .45 + s.z(a), PI, s.at); k.spot('haunt', b - 1.5, BACK_ - 2.4, s.z(b), PI, s.at)
        k.spot('haunt', b - 2.0, -9.0, s.z(b), PI, s.at)
        for x in (a, b): s.slab(p, BACK_ - .05, FRONT_, 2.7, 2.95, place_, x - .04, x + .04)
    p.done(); kit.GROUP = 'roof_%d' % i; glass_roof(k, s, r)
    if i % 2: kit.GROUP = 'top_%d' % i; p = Part('top'); W = min(s.x1(BACK_), s.x1(FRONT_)) - max(s.x0(BACK_), s.x0(FRONT_)) - 1.5; k.roof(p, W, 9.6, TOP + .3, s.put(max(s.x0(BACK_), s.x0(FRONT_)) + .7, FRONT_ - .4), r, 1); p.done()
    kit.GROUP = 'line_%d' % (i // 4); p = Part('line'); s.slab(p, -3.0, -2.92, GROUND_ - .24, GROUND_ - .02, place_); p.done()


def shallow_window(k, p, x, z, w, h, at, lit, r):
    """On a gallery nothing may stand out from the wall: one walks along it."""
    p.add([at @ Vector(v) for v in ((x, .03, z), (x + w, .03, z), (x + w, .03, z + h), (x, .03, z + h))], [(0, 1, 2, 3)], k.lit if lit else k.glass)
    for a, b, c, d in ((-.09, -.12, w + .09, 0), (-.09, h, w + .09, h + .1), (-.09, 0, 0, h), (w, 0, w + .09, h), (w / 2 - .03, 0, w / 2 + .03, h)): p.box(x + a, 0, z + b, x + c, .10, z + d, k.stone if b < 0 or b == h else k.iron, at)
    if r.random() < .35: p.box(x, .03, z + h * r.uniform(.3, .7), x + w, .06, z + h, r.choice(k.cloth), at)


def glass_roof(k, s, r):
    """From the house to the hill, over the street. Half of its panes are gone, and what was at hand has taken the place of some."""
    p = Part('glass roof'); y0, z0, y1, z1 = FRONT_ + .2, 13.4, 5.0, 9.4; up = lambda x, t, d=0.0: s.at @ Vector((x, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + d + s.z(x))); xs = [1.0, 7.3, 13.6, 19.9]
    for x in xs:
        p.bar(up(x, 0), up(x, 1), .30, k.iron); p.bar(up(x, .02, -1.5), up(x, .62, -.1), .14, k.iron); p.bar(up(x, .62, -.1), up(x, 1, -1.3), .14, k.iron); p.box(x - .16, y1 - .25, 0, x + .16, y1 + .05, z1 + s.z(x), k.iron, s.at)
        for t in (.2, .4): p.bar(up(x, t, -.15), up(x, t, -1.5 + 1.4 * t / .62), .09, k.iron)
    for t in (0, .25, .5, .75, 1): p.bar(up(s.x0(y0 + (y1 - y0) * t), t, .16), up(s.x1(y0 + (y1 - y0) * t), t, .16), .12, k.rust)
    for j in range(16):
        x = 24.0 * j / 16; p.bar(up(x, 0, .2), up(x, 1, .2), .045, k.iron)
        for t in range(4):
            if r.random() < .40: u, v = t / 4, (t + 1) / 4; p.add([up(x, u, .24), up(x + 1.5, u, .24), up(x + 1.5, v, .24), up(x, v, .24)], [(0, 1, 2, 3)], r.choice((k.pale, k.tin[1], k.tin[3], k.glass, k.pale)))
    for x in (7.3, 19.9): p.wire(up(x, .5, -.3), s.at @ Vector((x, .1, 6.3 + s.z(x))), k.dark, 0, .02); p.box(x - .5, -.1, 6.05 + s.z(x), x + .5, .3, 6.3 + s.z(x), k.dark, s.at); p.box(x - .42, -.04, 6.02 + s.z(x), x + .42, .24, 6.05 + s.z(x), k.lamp, s.at); k.lamp_at('street', s.at @ Matrix.Translation((x, .1, 5.95 + s.z(x))), 2400, (1.0, .70, .38), .25)
    if r.random() < .7: x = r.choice(xs) + .1; [p.box(x, y, 6.6, x + .03, y + 1.1, 9.6 - .3 * j, k.cloth[(s.i + j) % len(k.cloth)], s.at) for j, y in enumerate((-2.6, 1.4)) if j or s.i not in UP]
    p.done()


# ---------------------------------------------------------------- the theatre

STAND = range(112, 118); STAGE = {113: -12.0, 114: -20.0, 115: -20.0, 116: -12.0}; DEEP_, RISE_, ROWS, BASE = .9, .45, 12, -.15
Y1, Y2 = 6.0, 6.0 + ROWS * DEEP_ + 2.2; Y3 = Y2 + ROWS * DEEP_; Y4 = Y3 + 3.4; Z2 = BASE + ROWS * RISE_; Z3 = BASE + 2 * ROWS * RISE_


def theatre(k, s):
    s.i in (113, 115) and k.hum_at('canvas', 12.0, -9.0, s.z(12) + 5, .9 + .1 * (s.i % 4 == 3), s.at)
    i, r = s.i, random.Random(1120 + s.i); f = flat(s); pink = line_of(LINE['place'][i]); street(k, s, None, pipe=False); aisles = (5.0, 19.0)
    if i == STAND[0]: pipe_dives(k, s, s.x0(WALL), 1)
    if i == STAND[-1]: pipe_dives(k, s, s.x1(WALL), -1)
    kit.GROUP = 'stand_%d' % i; g = Part('stand'); s.slab(g, WALL - .2, Y1 + .1, -.5, 0, k.paving); floor(k, s, WALL - .1, Y1, 0, tilted=True)
    for x in aisles: g.box(x - 1.2, IN_ + .1, -.06, x + 1.2, WALL - .2, .03, k.pale, s.at @ Matrix.Translation((0, 0, s.z(x))))
    for y0, z0 in ((Y1, BASE), (Y2, Z2)):
        for n in range(ROWS):
            y, z = y0 + n * DEEP_, z0 + (n + 1) * RISE_; strip(s, g, y, y + DEEP_ + .06, z - RISE_ - .15, z, k.stone if n % 6 else k.pale, fine=RISE_); ends = [s.x0(y) + .3] + [e for x in aisles for e in (x - .85, x + .85)] + [s.x1(y) - .3]
            for a, b in zip(ends[::2], ends[1::2]): strip(s, g, y + .02, y + .44, z, z + .05, k.wood if (n + i) % 5 else k.cloth[(n + i) % len(k.cloth)], a, b, fine=.08)
            for x in aisles: g.box(x - .75, y + DEEP_ * .5, z, x + .75, y + DEEP_ + .02, z + RISE_ / 2, k.pale, f)
            for x in [x for x in (1.8, 8.0, 10.4, 12.0, 14.2, 16.0, 21.6) if r.random() < .13]: k.spot('seat', x, y + .2, z + .05, PI, f)
        # One walks up over the rows: a ramp through the middle of the steps.
        a, b = min(s.x0(y0), s.x0(y0 + ROWS * DEEP_)), max(s.x1(y0), s.x1(y0 + ROWS * DEEP_)); u, v = a, b; ye = y0 + ROWS * DEEP_; a = max(s.x0(y0), s.x0(ye)) if i == STAND[0] else a + .7; b = min(s.x1(y0), s.x1(ye)) - .3 if i == STAND[-1] else b - .7
        for n in range(ROWS): [k.wall_at(e0, y0 + n * DEEP_, z0 + n * RISE_ - .4, e1, y0 + (n + 1) * DEEP_, z0 + (n + 1) * RISE_ - .25, f) for e0, e1 in ((u, a), (b, v)) if e1 - e0 > .15]
        kit.FLIGHTS.append(('steps', f @ Vector(((a + b) / 2, y0 - .4, z0)), f @ Vector(((a + b) / 2, y0 + ROWS * DEEP_ - .4, z0 + ROWS * RISE_)), b - a))
    for ya, yb, z in ((Y2 - 2.2, Y2, Z2), (Y3, Y4, Z3)): strip(s, g, ya, yb + .1, z - .6, z, k.paving); floor(k, s, ya - .45, yb, z)
    for x, y, z in ((12.0, Y2 - 1.1, Z2), (4.0, Y4 - 1.0, Z3)): k.spot('haunt', x, y, z, PI, f)
    g.box(9.0, Y4 - .75, Z3, 15.0, Y4 - .15, Z3 + .45, k.stone, f); k.wall_at(9.0, Y4 - .75, Z3, 15.0, Y4 - .15, Z3 + .45, f); k.spot('seat', 10.5, Y4 - .45, Z3 + .45, PI, f); k.spot('seat', 13.4, Y4 - .45, Z3 + .45, PI, f)
    bank(k, g, s, (s.x1(Y4), Y4), (s.x0(Y4), Y4), Z3); steps = ((Y4, Y3, Z3, Z3), (Y3, Y2, Z3, Z2), (Y2, Y2 - 2.2, Z2, Z2), (Y2 - 2.2, Y1, Z2, BASE), (Y1, WALL + .9, 0, 0))
    if i == STAND[0]: [bank(k, g, s, (s.x0(ya), ya), (s.x0(yb), yb), (za, zb)) for ya, yb, za, zb in steps]
    if i == STAND[-1]: [bank(k, g, s, (s.x1(yb), yb), (s.x1(ya), ya), (zb, za)) for ya, yb, za, zb in steps]
    for x, y, z in ((12.0, Y2 - 1.9, Z2), (2.5, Y4 - .4, Z3), (21.5, Y4 - .4, Z3)): k.lampost(g, 0, 0, f @ place(x, y, z, PI), 5.2, 1.6)
    g.done(); kit.GROUP = 'line_stand_%d' % (i // 2); p = Part('lines')
    for y0, z0 in ((Y1, BASE), (Y2, Z2)): [strip(s, p, y0 + n * DEEP_ - .05, y0 + n * DEEP_, z0 + n * RISE_ + .10, z0 + n * RISE_ + .24, line_of(LINE['place'][i], True)) for n in (0, 4, 8)]
    strip(s, p, Y3 - .05, Y3, Z3 - .3, Z3 - .1, pink); p.done()
    if i not in STAGE: ways = belt_stops.gaps(s); kit.GROUP = 'belt_%d' % (i // 2); cut = sea_side(k, s, None, ways); kit.GROUP = 'line_%d' % (i // 4); light_line(k, s, None, cut, ways); return
    # the stage, on legs over the drop
    kit.GROUP = 'stage_%d' % i; g = Part('stage'); y = STAGE[i]; s.slab(g, y, OUT_, -.45, 0, k.floor); s.slab(g, y + .4, OUT_ + 2, -1.3, -.45, k.heavy); s.slab(g, y - .1, y + .25, -.8, .1, k.stone); floor(k, s, y, OUT_ + .1, 0, tilted=True); edge = [(s.x0(y), y), (s.x1(y), y)]
    if y > STAGE.get(i - 1, OUT_) - .1 or STAGE.get(i - 1, OUT_) > y: v = STAGE.get(i - 1, OUT_); edge = ([(s.x0(v), v)] if v > y else []) + edge
    v = STAGE.get(i + 1, OUT_); edge += [(s.x1(v), v)] if v > y else []; k.fence(g, [(x, yy + .12, s.z(x)) for x, yy in edge], k.rust, s.at)
    for x in (3.5, 12.0, 20.5):
        for yy in (-6.0, -11.0) + ((-18.0,) if y < -15 else ()): h = s.under(x, yy) - 2; g.box(x - .55, yy - .55, min(h, -2), x + .55, yy + .55, -1.2, k.heavy, s.at)
        if y < -15: g.bar((x, -18.0, s.under(x, -18.0) * .55), (x, -11.0, -1.4), .35, k.rust, s.at)
    for x, yy in ((6.0, y + 2.2), (15.0, y + 2.2)): g.box(x, yy, s.z(x), x + 2.6, yy + .6, s.z(x) + .45, k.stone, s.at); k.wall_at(x, yy, s.z(x), x + 2.6, yy + .6, s.z(x) + .45, s.at); k.spot('seat', x + .7, yy + .3, s.z(x) + .45, PI, s.at); k.spot('seat', x + 1.9, yy + .3, s.z(x) + .45, PI, s.at)
    for x, yy, w in ((9.0, y + 4.5, .4), (10.2, y + 4.9, 2.6), (18.0, y + 1.4, PI), (4.0, -6.0, 1.0)): k.spot('haunt', x, yy, s.z(x), w, s.at)
    for x in (4.0, 20.0): k.lampost(g, 0, 0, s.put(x, y + .7, 0, 0), 5.4, 1.8)
    g.done()
    if i in (113, 116): booth(k, s.put(9.0, -9.3), r, 'BROTH' if i == 113 else 'TEA'); k.steam_at(*(s.at @ Vector((10.6, -9.9, 2.6))), 1.2, 2.6, 1, Matrix.Identity(4))
    kit.GROUP = 'line_stage_%d' % (i // 2); p = Part('edge'); s.slab(p, y - .18, y - .1, -.55, -.2, pink); s.slab(p, OUT_ + .02, OUT_ + .14, .005, .02, pink); p.done()
    if i == 115: # the frame round the sunset
        kit.GROUP = 'line_frame'; p = Part('frame'); q = s.at @ Matrix.Rotation(-HALF[i], 4, 'Z') @ Matrix.Translation((0, -18.6, 0)); w, h = 17.0, 15.0
        for a, b, c, d in ((-w - 1.2, -w, -1, h), (w, w + 1.2, -1, h), (-w - 1.2, w + 1.2, h, h + 1.3)): p.box(a, -.5, c, b, .5, d, k.heavy, q)
        for a, b, c, d in ((-w - .02, -w + .12, .2, h), (w - .12, w + .02, .2, h), (-w, w, h - .12, h + .02)): p.box(a, -.35, c, b, .35, d, pink, q)
        for e in (-1, 1): k.wall_at(min(e * w, e * (w + 1.2)), -.5, 0, max(e * w, e * (w + 1.2)), .5, h, q); p.bar((e * (w + .6), .4, h * .72), (e * (w + .6), 5.4, .1), .35, k.rust, q)
        p.done()


# ---------------------------------------------------------------- the pass

HALL = range(216, 221); SEA_, HILL_ = -22.0, 22.0; GATE_, STAIR_AT, HEAD_AT = 218, (8.5, 15.5), 36.4
SPANS = ((21.9, 9.4, 1.0), (13.0, 8.3, 1.7), (5.6, 7.6, 2.4), (-5.5, 8.0, 2.6), (-15.0, 9.6, 2.0), (-27.0, 12.8, .5))
MARKET = {216: ((3.0, 10.4, 'SALT'), (8.2, 10.4, None), (13.4, 10.4, 'ROPE'), (5.0, 17.0, None), (11.0, 17.0, 'COAL'), (4.0, -8.6, 'BROTH'), (10.0, -8.6, None), (16.0, -8.6, 'FISH')),
          217: ((2.0, 10.4, 'NOODLES'), (7.4, 10.4, 'WIRE'), (13.0, 10.4, None), (3.5, 17.0, None), (10.5, 17.0, 'BOOTS'), (3.0, -14.8, 'TEA'), (17.5, -14.8, None), (17.0, -8.6, 'SOUP')),
          218: ((2.2, 10.4, 'LAMPS'), (17.6, 10.4, 'BROTH'), (2.0, -8.6, None), (18.0, -8.6, 'FISH'), (18.0, -14.8, None)),
          219: ((2.0, 10.4, None), (7.6, 10.4, 'TEA'), (13.4, 10.4, 'PAWN'), (4.0, 17.0, 'WIRE'), (11.0, 17.0, None), (3.0, -8.6, 'NOODLES'), (18.0, -14.8, 'ROPE')),
          220: ((3.0, 10.4, 'FISH'), (9.0, 10.4, None), (14.5, 10.4, 'SALT'), (6.0, 17.0, None), (4.0, -8.6, None), (10.0, -8.6, 'SOUP'), (16.0, -8.6, None))}


def market(k, s):
    s.i in (216, 218, 220) and k.hum_at('canvas', 12.0, 2.0, s.z(12) + 9, .84 + .05 * (s.i - 216), s.at)
    i, r = s.i, random.Random(2160 + s.i); f = flat(s); yellow = line_of(LINE['place'][i]); street(k, s, None, pipe=False); L = lambda x: level(s, x)
    if i == HALL[0]: pipe_dives(k, s, s.x0(WALL), 1)
    if i == HALL[-1]: pipe_dives(k, s, s.x1(WALL), -1)
    kit.GROUP = 'hall_%d' % i; g = Part('hall'); s.slab(g, SEA_, OUT_, -.5, 0, k.floor); s.slab(g, WALL - .2, HILL_, -.5, 0, k.floor); floor(k, s, SEA_, OUT_ + .1, 0, tilted=True); floor(k, s, WALL - .1, HILL_, 0, tilted=True); g.box(9.5, IN_ + .1, -.05, 14.5, WALL - .1, .03, k.pale, s.put(0, 0) @ Matrix.Translation((0, 0, s.z(12))))
    quay = (9.0, 15.0) if i in (217, 218, 219) else None; a, b = s.x0(SEA_), s.x1(SEA_); e0, e1 = s.x0(HILL_), s.x1(HILL_)
    for u, v, rail in ((a, quay[0], 'parapet'), (*quay, None), (quay[1], b, 'parapet')) if quay else ((a, b, 'parapet'),): bank(k, g, s, (u, SEA_), (v, SEA_), (L(u), L(v)), rail)
    for u, v in ((e1, STAIR_AT[1]), (STAIR_AT[0], e0)) if i == GATE_ else ((e1, e0),): bank(k, g, s, (u, HILL_), (v, HILL_), (L(u), L(v)))
    if i == HALL[0]: bank(k, g, s, (s.x0(HILL_), HILL_), (s.x0(WALL + .9), WALL + .9), L(0)); bank(k, g, s, (s.x0(OUT_ - .4), OUT_ - .4), (s.x0(SEA_), SEA_), L(0), 'parapet')
    if i == HALL[-1]: bank(k, g, s, (s.x1(WALL + .9), WALL + .9), (s.x1(HILL_), HILL_), L(24)); bank(k, g, s, (s.x1(SEA_), SEA_), (s.x1(OUT_ - .4), OUT_ - .4), L(24), 'parapet')
    # what carries the roof
    at = lambda t, y: s.x0(y) + (s.x1(y) - s.x0(y)) * t
    for t in (0, .5) + ((1,) if i == HALL[-1] else ()):
        for y in (7.4, -6.2, -19.0):
            x = at(t, y)
            if quay and y < -15 and quay[0] - 1 < x < quay[1] + 1: x = quay[0] - 1.2
            if i == GATE_ and y > 0 and t == .5: x = STAIR_AT[0] - 1.0
            v = next(za + (zb - za) * (y - ya) / (yb - ya) for (ya, za, _), (yb, zb, _) in zip(SPANS, SPANS[1:]) if yb <= y <= ya); h = v - 2.2; k.column(g, x, y, L(x), L(x) + h, f, .42); k.wall_at(x - .5, y - .5, L(x) - .2, x + .5, y + .5, L(x) + h, f)
            for ex, ey in ((-3.0, 0), (3.0, 0), (0, -3.2), (0, 3.2)): g.bar((x, y, L(x) + h - .1), (x + ex, y + ey, L(x) + v + (1.0 if ex else .2)), .2, k.rust, f)
    g.done()
    if quay: finger(k, s, quay)
    if i == GATE_: over_the_pass(k, s)
    for n, (x, y, name) in enumerate(MARKET[i]): kit.GROUP = 'stalls_%d_%d' % (i, y > 0); booth(k, s.put(x + 3.4, y, 0, PI) if y > 0 else s.put(x, y), r, name)
    kit.GROUP = 'stalls_%d_1' % i; c = Part('things'); [k.clutter(c, x, y, s.put(0, 0), r, 5, 1.0) for x, y in ((12.0, 20.6) if i != GATE_ else (3.5, 20.6), (20.0, 14.0))]
    for x0, y0, x1, y1 in ((3, -6.0, 9, 7.0), (15, -6.0, 13, 7.0), (4, 7.5, 19, 8.0), (20, -6.5, 4, -7.0)): string(k, c, (x0, y0, L(x0) + 5.4), (x1, y1, L(x1) + 5.4), f)
    for x in (3.0, 20.0): k.bulb(c, 0, 3.0, f @ place(x, HILL_, L(x), PI), watts=420)
    c.done()
    for x, y, w in ((6.5, 7.6, PI), (12.5, 8.2, 0), (17.0, 13.6, 1.0), (7.0, -11.5, PI), (13.0, -18.0, PI), (20.5, -20.4, PI)): k.spot('haunt', x, y, s.z(x), w, s.at)
    for x, y in ((4.0, 13.4), (18.0, 13.4), (11.0, 0.0), (4.0, -12.4), (18.0, -12.4)): k.lamp_at('street', f @ Matrix.Translation((x, y, L(x) + 6.6)), 3400, (1.0, .72, .42), .3)
    fan(k, s, yellow)


def fan(k, s, yellow):
    """The roof: folds that spread towards the sea, because the spur does. A line of light on every ridge."""
    kit.GROUP = 'line_fan_%d' % s.i; p = Part('fan'); f = flat(s); X = lambda t, y: s.x0(y) + (s.x1(y) - s.x0(y)) * t
    def at(t, n, d=0.0): y, v, up = SPANS[n]; x = X(t, y); return f @ Vector((x, y, level(s, x) + v + (up if t in (.25, .75) else 0) + d))
    for n in range(len(SPANS) - 1):
        for j, (t, u) in enumerate(((0, .25), (.25, .5), (.5, .75), (.75, 1))): p.add([at(t, n), at(u, n), at(u, n + 1), at(t, n + 1)], [(0, 1, 2, 3)], k.tin[(2, 3, 2, 1)[(j // 2 + s.i) % 4]])
        for t in (0, .5): p.bar(at(t, n, -.1), at(t, n + 1, -.1), .3, k.rust)
        for t in (.25, .75): p.bar(at(t, n, .12), at(t, n + 1, .12), .16, yellow); p.bar(at(t, n, -.2), at(t, n + 1, -.2), .12, k.tube if n % 2 else yellow)
    for t, u in ((0, .25), (.25, .5), (.5, .75), (.75, 1)): p.bar(at(t, 5), at(u, 5), .3, k.iron)
    p.done()


def finger(k, s, quay):
    """Somewhere to tie up: a hover has landed at its end."""
    kit.GROUP = 'quay_%d' % s.i; p = Part('quay'); f = flat(s); a, b = quay; z = level(s, (a + b) / 2); y = SEA_ - 13.0; p.box(a, y, z - .4, b, SEA_ + .1, z, k.iron, f); k.floor_at('steel', a, y, b, SEA_ + .1, z, f); k.floor_at('pad', a + .5, y + .6, b - .5, y + 7.6, z, f)
    k.fence(p, [(a + .06, SEA_ - .3, z), (a + .06, y + .06, z), (b - .06, y + .06, z), (b - .06, SEA_ - .3, z)], k.rust, f)
    for x in (a + .4, b - .4): p.prism([(y + 1, z - .4), (SEA_ - .4, z - .4), (SEA_ - .4, z - 5.0)], x - .2, x + .2, k.rust, f); [p.box(x - .12, v, z + .01, x + .12, v + 1.2, z + .03, k.yellow, f) for v in (y + 1, y + 4, y + 7)]
    for x in (a, b): k.lampost(p, 0, 0, f @ place(x + (-.6 if x == a else .6), SEA_ + .9, z, -PI / 2 if x == a else PI / 2), 4.4, 1.0)
    p.done(); kit.GROUP = 'line_quay_%d' % s.i; p = Part('line'); m = line_of(LINE['place'][s.i]); p.box(a - .04, y - .06, z - .34, b + .04, y, z - .1, m, f); [p.box(e - .06, y, z - .34, e, SEA_, z - .1, m, f) for e in (a, b + .06)]; p.done()


# One leaves it to the side, along the slope: whoever comes running down the hill must not go down the stair in one leap.
WAY_OUT = (HEAD_AT + .2, HEAD_AT + 2.8)
def head_of(s): return land(s, STAIR_AT[1] + 1.6, HEAD_AT + 1.6) - .1


def over_the_pass(k, s):
    """The stair to the road over the saddle: out through the back of the hall and up in a cutting."""
    kit.GROUP = 'stair'; p = Part('stair'); f = flat(s); a, b = STAIR_AT; m = (a + b) / 2; z0, z1 = level(s, m), head_of(s); y0 = 12.4; w = b - a - .4; k.steps(p, f @ Vector((m, y0, z0)), f @ Vector((m, HEAD_AT, z1)), w, k.stone, k.pale); at = lambda y: z0 + (z1 - z0) * (y - y0) / (HEAD_AT - y0)
    for j in range(7): y = y0 + 1.2 + j * 1.25; k.wall_at(a, y, z0 - .5, b, y + 1.25, at(y) - .35, f)
    for x in (a + .1, b - .1): k.fence(p, [(x, y0 + .3, at(y0 + .3)), (x, HILL_, at(HILL_))], k.rust, f)
    p.box(a, HEAD_AT - .1, z1 - .6, b, HEAD_AT + 4.4, z1, k.paving, f); k.floor_at('stone', a, HEAD_AT - .1, b, HEAD_AT + 4.4, z1, f); end = HEAD_AT + 4.3; p.box(b - .1, WAY_OUT[0], z1 - .6, b + 1.2, WAY_OUT[1], z1, k.paving, f); k.floor_at('stone', b - .1, WAY_OUT[0], b + 1.2, WAY_OUT[1], z1, f)
    bank(k, p, s, (a, HEAD_AT), (a, HILL_), (z1, at(HILL_))); bank(k, p, s, (a, end), (a, HEAD_AT), z1); bank(k, p, s, (b, HILL_), (b, WAY_OUT[0]), (at(HILL_), z1)); bank(k, p, s, (b, WAY_OUT[1]), (b, end), z1); bank(k, p, s, (b, end), (a, end), z1)
    p.box(a - .3, HILL_ - .35, z0 + 8.6, b + .3, HILL_, z0 + 9.9, k.stone, f); k.word('OVER THE PASS', f @ place(m, HILL_ - .36, z0 + 8.95, PI), .62, k.warm, wide=6.0, deep=.02)
    for y in (26.0, 31.0, 36.0): k.bulb(p, 0, 3.3, f @ place(a, y, at(y), -PI / 2), watts=220)
    p.box(a + 1.4, end - .2, z1 + 1.2, b - 1.4, end - .05, z1 + 2.3, k.dark, f); k.word('PANAMA CIRCLE', f @ place(m, end - .21, z1 + 1.5, PI), .5, k.warm, wide=3.8, deep=.02)
    k.spot('haunt', a + 1.0, HEAD_AT + 1.6, z1, PI, f); k.spot('haunt', a + 2.6, HEAD_AT + 3.2, z1, PI, f); k.lampost(p, 0, 0, f @ place(b - .5, HEAD_AT + 3.6, z1, PI / 2), 4.8, 1.4); p.done()


# ---------------------------------------------------------------- the baths

POOLS = ((262, 269), (263, 269), (264, 268), (265, 267)); HOUSES_ = (265, 266); WIDE_ = 9.2
def edge_of(n): return OUT_ - .4 - WIDE_ * n
def deep_of(n): return -1.6 - 3.2 * n
DOWNS = {(263, 0): 8.2, (267, 0): 8.2, (264, 1): 5.0, (268, 1): 5.0, (265, 2): 5.0, (267, 2): 5.0, (266, 3): 5.0}


def rows_at(i): return [n for n, (a, b) in enumerate(POOLS) if a <= i <= b]


def baths(k, s):
    i, r = s.i, random.Random(2620 + s.i); f = flat(s); teal = line_of(LINE['place'][i]); has = i in HOUSES_; k.pool = getattr(k, 'pool', None) or flow('pool', .06, (.016, .125, .120)); street(k, s, None, pipe=not has)
    if i == HOUSES_[0]: pipe_dives(k, s, s.x0(WALL), 1)
    if i == HOUSES_[-1]: pipe_dives(k, s, s.x1(WALL), -1)
    if has: bathhouse(k, s, i); k.hum_at('steam', 12.0, 8.0, s.z(12) + 4, .9 + .15 * (i % 2), s.at)
    else: hill_side(k, s)
    way = DOWNS.get((i, 0)); gap = [(way + 3.4, way + 5.0)] if way else []; kit.GROUP = 'belt_%d' % (i // 2); p = Part('parapet'); sea_parapet(k, s, p, gap); strip(s, p, OUT_ - .5, OUT_, deep_of(0) - .6, -.3, k.stone); p.done(); kit.GROUP = 'line_%d' % (i // 4); p = Part('line')
    for a, b in ((None, gap[0][0]), (gap[0][1], None)) if gap else ((None, None),): s.slab(p, OUT_, OUT_ + .07, .58, .80, teal, a, b); s.slab(p, OUT_ - .47, OUT_ - .35, .40, .80, teal, a, b)
    p.done(); kit.GROUP = 'belt_%d' % (i // 2)
    for n in rows_at(i): pools(k, s, n, r, teal)
    if i % 2 == 0: k.spot('haunt', 18.0, OUT_ + .7, s.z(18), PI, s.at)


def pools(k, s, n, r, teal):
    i = s.i; f = flat(s); y0, y1, z = edge_of(n), edge_of(n + 1), deep_of(n); below = n + 1 in rows_at(i); kit.GROUP = 'pools_%d_%d' % (i, n); g = Part('pools'); ya, yb = y0 - 2.6, y1 + 1.6; a, b = max(s.x0(ya), s.x0(yb)) + 1.3, min(s.x1(ya), s.x1(yb)) - 1.3
    strip(s, g, ya, y0, z - .4, z, k.paving); strip(s, g, y1, yb, z - .4, z, k.paving); strip(s, g, yb, ya, z - .4, z, k.paving, None, a); strip(s, g, yb, ya, z - .4, z, k.paving, b, None)
    floor(k, s, ya, y0, z); floor(k, s, y1, yb, z); floor(k, s, yb, ya, z, None, a); floor(k, s, yb, ya, z, b, None); floor(k, s, yb, ya, z - .85, a, b, 'water'); k.hum_at('pool', (a + b) / 2, (ya + yb) / 2, z, .88 + .06 * ((i + n) % 5), f); n and i % 2 == 0 and k.hum_at('fall', 13.4, y0, z + 1, 1.1 + .08 * n, f)
    for x0, u, x1, v in ((a - .25, yb - .25, b + .25, yb), (a - .25, ya, b + .25, ya + .25), (a - .25, yb, a, ya), (b, yb, b + .25, ya)): g.box(x0, u, z - 1.2, x1, v, z + .015, k.pale, f); k.wall_at(x0, u, z - 1.2, x1, v, z - .08, f)
    # What one wades through is a group of its own: check_ways_cli.gd knows it by its name.
    here = kit.GROUP; kit.GROUP = 'pools_water_%d_%d' % (i, n); w = Part('water'); w.add([f @ Vector(v) for v in ((a, yb, z - .12), (b, yb, z - .12), (b, ya, z - .12), (a, ya, z - .12))], [(0, 1, 2, 3)], k.pool); m = (ya + yb) / 2; e = b; kit.FLIGHTS.append(('steps', f @ Vector((e - 1.9, m, z - .85)), f @ Vector((e, m, z)), 2.4))
    for j in range(2): w.box(e - .5 - .5 * j, m - 1.2, z - .3, e - .5 * j, m + 1.2, z - .06 - .05 * j, k.pale, f)
    w.rail([(e - 1.6, m - 1.3, z - .5), (e + .2, m - 1.3, z)], k.iron, f, .95, 1.0); w.done(); kit.GROUP = here
    # the wall behind it, with cabins in it
    if n:
        strip(s, g, y0, y0 + .5, z - .5, deep_of(n - 1) - .35, k.wall[(i + n) % 4]); q = f @ place(0, y0, z, PI); way = DOWNS.get((i, n))
        for x in (16.5, 19.5) + (() if way else (5.0, 9.0)): k.door(g, -x, 0, q, r.choice((k.pipe[2], k.wood, k.red)), .9, r.random() < .7)
        for x in (18.0, 12.9 if way else 7.0): k.bulb(g, -x, 2.55, q, watts=360)
        for x in (12.6, 14.2): g.box(x - .45, y0 - .06, z, x + .45, y0 - .01, deep_of(n - 1) - .3, k.fall, f)
    if (i, n) in DOWNS: stair_down(k, s, g, n, DOWNS[(i, n)])
    # its outer edge
    hole = (DOWNS[(i, n + 1)] + 5.9, DOWNS[(i, n + 1)] + 7.4) if (i, n + 1) in DOWNS else None; u, v = s.x0(y1), s.x1(y1)
    if below: [k.fence(g, [(p0, y1 + .1, z), (p1, y1 + .1, z)], k.rust, f) for p0, p1 in (((u, hole[0]), (hole[1], v)) if hole else ((u, v),))]
    else: bank(k, g, s, (u, y1), (v, y1), z)
    if i == POOLS[n][0]: bank(k, g, s, (s.x0(y0), y0), (s.x0(y1), y1), z)
    if i == POOLS[n][1]: bank(k, g, s, (s.x1(y1), y1), (s.x1(y0), y0), z)
    if (i + n) % 2: k.lampost(g, 0, 0, f @ place(2.0 if i > POOLS[n][0] else 4.0, y1 + .5, z), 4.2, 1.2)
    # who sits on the rim with their feet in it
    for x in [x for x in (a + 1.6, a + 4.2, a + 5.6, a + 9.0, a + 12.0) if x < b - 3 and r.random() < .55]: k.spot('seat', x, ya + .16, z + .02, PI, f)
    for x in [x for x in (a + 3.0, a + 8.0, a + 13.0) if x < b - 3 and r.random() < .5]: k.spot('seat', x, yb - .16, z + .02, 0, f)
    r.random() < .6 and k.spot('haunt', 21.0, y0 - 1.2, z, PI, f); x = a + (b - a) * r.uniform(.3, .7); k.steam_at(x, (ya + yb) / 2, z - .1, 5.5, 4.2, 0, f); g.done()
    kit.GROUP = 'line_pools_%d_%d' % (i // 2, n); p = Part('line')
    soft = line_of(LINE['place'][s.i], True)
    for u, v in ((ya - .05, ya), (yb, yb + .05)): p.box(a, u, z - .11, b, v, z - .01, soft, f)
    strip(s, p, y1 - .07, y1 - .01, z - .32, z - .16, soft); p.done()


def stair_down(k, s, g, n, x):
    """From the row above, or the street, along the wall down to this row."""
    f = flat(s); y = edge_of(n); z = deep_of(n); top = level(s, x + 4) if n == 0 else deep_of(n - 1); run = 3.4 if n == 0 else 5.9; y0, y1 = y - 1.45, y - .05; e = x + run; back = OUT_ + .05 if n == 0 else y + .2; k.steps(g, f @ Vector((x, (y0 + y1) / 2, z)), f @ Vector((e, (y0 + y1) / 2, top)), y1 - y0, k.stone, k.pale)
    g.box(e, y0, z - .3, e + 1.55, back, top, k.stone, f); k.floor_at('stone', e - .05, y0, e + 1.55, back, top, f); k.wall_at(e, y0, z - .3, e + 1.55, y, top - .45, f)
    for j in range(1, 6): k.wall_at(x + run * j / 6, y0, z - .2, x + run * (j + 1) / 6, y1, z + (top - z) * j / 6 - .4, f)
    k.fence(g, [(x, y0 + .06, z), (e, y0 + .06, top), (e + 1.5, y0 + .06, top), (e + 1.5, y, top)], k.rust, f)


def bathhouse(k, s, i):
    """Over the hollow on the side of the hill: where one leaves one's clothes and pays."""
    kit.GROUP = 'bathhouse_%d' % i; W, D = 6 * 3.3, 10.0; x = 2.1; at = s.put(x + W, 5.35, 0, PI); base = min(land(s, u, v) for u in (0, 12, 24) for v in (5, 10, 16)) - 2 - s.at.translation.z
    k.house(at, 6, 3.3, 3 if i == HOUSES_[0] else 2, D, 700 + i, arcade=3.0, ground=4.1, shops=(('door', None), ('counter', 'TOWELS' if i == HOUSES_[0] else 'EGGS'), ('door', None)), canopy='THE BATHS' if i == HOUSES_[0] else 'HOT WATER', lit=.62, pods=.2, cages=.25, name='bathhouse')
    p = Part('base'); p.box(-.3, -D - .4, base, W + .3, .7, -.25, k.stone, at); p.box(0, .5, -.05, W, 2.3, .03, k.pale, at)
    for u, v in ((s.x0(WALL), x), (x + W, s.x1(WALL))): p.box(u - .05, WALL, base, v + .05, WALL + 1.0, 2.6, k.wall[2], s.at); k.wall_at(u - .05, WALL, -1, v + .05, WALL + 1.0, 2.6, s.at)
    p.done()
    if i == HOUSES_[1]: # one finds it from everywhere
        kit.GROUP = 'line_chimney'; p = Part('chimney'); q = s.at @ Matrix.Translation((12.0, 19.0, 0)); p.tube([(0, 0, base - 2), (0, 0, 12), (0, 0, 40)], 1.7, k.wall[3], q, 14, 7.0, k.iron); m = line_of(LINE['place'][i]); [p.tube([(0, 0, z), (0, 0, z + .5)], 1.85, m, q, 14) for z in (20.0, 27.0, 34.0, 39.2)]; k.wall_at(-1.7, -1.7, base - 2, 1.7, 1.7, 40, q); p.done(); k.steam_at(0, 0, 40, 6.0, 16.0, 0, q)


# ---------------------------------------------------------------- for belt.py

BUILT = {**{i: wall_house for i in HOUSE}, **{i: theatre for i in STAND}, **{i: market for i in HALL}, **{i: baths for i in range(262, 270)}}


def ahead(s):
    """Where else the hill has to go, seen from above: convex outlines in the frame of the stretch."""
    i = s.i; four = lambda ya, yb: [(s.x0(ya), ya), (s.x1(ya), ya), (s.x1(yb), yb), (s.x0(yb), yb)]
    if i in STAND: return holes(s, WALL, Y4 + .45)
    if i in HALL: a, b = STAIR_AT; return [four(WALL, HILL_ + .45), four(SEA_ - .4, OUT_)] + ([[(a - .4, HILL_), (b + .4, HILL_), (b + .4, HEAD_AT + 4.3), (a - .4, HEAD_AT + 4.3)]] if i == GATE_ else [])
    if i in BUILT and BUILT[i] is baths: return [four(edge_of(len(rows_at(i))) - .4, OUT_)]
    return [four(BACK_ + .2, OUT_)] if i in PORTALS else []

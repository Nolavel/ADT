# The three ways from the belt into the caldera (docs/island_belt_plan.md, The links), rough. Where they run: link_fit.py, link_line.json.
#   north  THE WARM RIVER   a lava tube. The hot water of the springs runs out through it and on into the channel of the belt
#   west   LAST LIGHT       a slit through the mountain, straight and level: every evening the sun goes down in the end of it. Inside a pit of steps to sit on
#   south  THE RED STEPS    a stair over the saddle under red gates, a tea house at the top, both sides of the world to see from it
#   piece=link_n1 ... n5, link_w1 ... w4, link_s1 ... s4
# In a stretch: X from the belt towards the caldera, Y to the left, Z up from the floor.
from belt import *
from belt_places import flat, land, level, strip, floor, bank, booth, lamp, string

WAY = json.load(open(HERE + '/link_line.json')); SHELL, NAMES_ = 1.2, ('SOUP', 'TEA', 'SOCKS', 'BROTH', 'EGGS', 'BATTERIES', 'RICE', 'PATCHES')
TEAL, SUN, RED = (.16, .95, .85), (1.0, .56, .20), (1.0, .10, .05)


class Link(Stretch):
    def __init__(s, name, i, origin):
        q = WAY['links'][name]; P = [Vector((x, -z, 0)) for x, z in q['nodes']]; U = q['levels']; n = len(P) - 1; d = P[i + 1] - P[i]; s.name, s.i, s.kind, s.last, s.kinds = name, i, q['kinds'][i], n - 1, q['kinds']; s.long, s.rise, s.origin = d.length, U[i + 1] - U[i], origin; turn = Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z')
        s.at = Matrix.Translation(P[i] - Vector((origin[0], -origin[2], 0)) + Vector((0, 0, U[i] - origin[1]))) @ turn; s.tilted = s.at @ Matrix.Rotation(-math.atan2(s.rise, s.long), 4, 'Y')
        half = lambda j: (P[j + 1] - P[j]).to_2d().angle_signed((P[j] - P[j - 1]).to_2d()) / 2 if 0 < j < n else 0.0
        s.t0, s.t1 = math.tan(half(i)), math.tan(half(i + 1)); s.r = random.Random('%s %d' % (name, i)); s.levels = U; s.nodes = P

    def x0(s, y): return y * s.t0
    def x1(s, y): return s.long - y * s.t1


def lights(k):
    """What only these three have."""
    if not hasattr(k, 'link_teal'):
        k.link_teal, k.link_sun, k.link_red = glow('link_teal', TEAL, 3.4, uneven=0), glow('link_sun', SUN, 4.6, uneven=0), glow('link_red', RED, 5.0, uneven=0); k.basalt = rock('basalt', (.060, .058, .056), frost=0, moss=.05); k.gold = paint('link_gold', (.30, .17, .055), rust=.35, rough=.32, metal=.8); k.gate_red = paint('gate_red', (.36, .030, .018), rust=.25, rough=.5, metal=0)


def sheet(p, verts, faces, m):
    """A skin one sees from one side only, that of its faces: the kit would turn an open one round as it likes. In triangles, for light is asked for
    in the plane of a face, and a bent one of four corners asks for it behind the rock."""
    k = len(p.v); p.v += [tuple(v) for v in verts]; i = p.mat(m)
    for f in [t for a, b, c, d in faces for t in ((a, b, c), (a, c, d))]: p.f.append([k + a for a in f]); p.m.append(i); p.uv.append(None); p.both.append(False)


def board(k, p, at, text, w, m=None):
    p.box(-w / 2 - .3, -.12, -.25, w / 2 + .3, .12, .95, k.dark, at); [k.word(text, at @ place(0, e * .13, 0, 0 if e > 0 else PI), .62, m or k.warm, wide=w, deep=.02) for e in (1, -1)]


# ---------------------------------------------------------------- north: the warm river

WIDE = {12: 9.6, 13: 11.5, 14: 9.4, 26: 9.2, 27: 11.0, 28: 9.6}      # by node: how far the wall is from the middle of the river, 6.6 elsewhere
RIVER, BANKED = 1.9, 2.15


def wide(i): return WIDE.get(i, 6.6)


def river(k, s, p, ya=RIVER):
    """The water in the middle, its two edges, a line of light under either, and steam."""
    s.slab(p, -ya, ya, -.6, -.10, k.water)
    for e in (1, -1): u, v = sorted((e * ya, e * (ya + .25))); s.slab(p, u, v, -.6, .02, k.stone); u, v = sorted((e * (ya - .09), e * ya)); s.slab(p, u, v, -.12, -.06, k.link_teal)
    k.floor_at('water', -.2, -ya, s.long + .2, ya, -.18, s.tilted); k.hum_at('river', s.long / 2, 0, s.z(s.long / 2), .9 + .05 * (s.i * 3 % 5), s.at); s.i % 2 and k.steam_at(*(s.at @ Vector((s.long * .4, 0, s.z(s.long * .4) - .4))), 2.6, 3.4, 0, Matrix.Identity(4))


def plank(k, s, p, x, ya=RIVER):
    q = s.put(x, 0); p.box(-1.0, -ya - .5, .10, 1.0, ya + .5, .22, k.wood, q); k.floor_at('stone', -1.0, -ya - .5, 1.0, ya + .5, .22, q); [k.fence(p, [(e * .95, -ya - .4, .22), (e * .95, ya + .4, .22)], k.rust, q) for e in (1, -1)]


def tube(k, s):
    i = s.i; g = Part('tube'); L = s.long; n, m = 4, 14; kit.GROUP = 'tube_%s%d' % (s.name[0], i); river(k, s, g)
    for e in (1, -1): # the two banks, out to the wall
        a, b = wide(i) + 1.0, wide(i + 1) + 1.0; q = [(s.x0(e * BANKED), e * BANKED), (s.x1(e * BANKED), e * BANKED), (s.x1(e * b), e * b), (s.x0(e * a), e * a)]; z = lambda x: s.z(x); g.add([s.at @ Vector((x, y, z(x) + h)) for h in (-.4, 0) for x, y in q], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0), (4, 5, 6, 7)], k.paving)
        w = max(a, b) - .6; u, v = sorted((e * BANKED, e * w)); k.floor_at('stone', min(s.x0(u), s.x0(v)) - .2, u, max(s.x1(u), s.x1(v)) + .2, v, 0, s.tilted)
    # the rock overhead: rings that belong to a node or a place between two, so that the next stretch begins with the same one
    def ring(j):
        t = j / n; r = random.Random('ring %s %d' % (s.name, i * n + j)); R = wide(i) + (wide(i + 1) - wide(i)) * t; out_ = []
        for c in range(m + 1):
            a = math.radians(-9 + 198 * c / m); w = 1 + r.uniform(-.07, .09); y = R * math.cos(a) * w; z = max(-.6, .8 + (5.4 + (R - 6.6) * .45) * math.sin(a) * w); x = s.x0(y) + (s.x1(y) - s.x0(y)) * t; out_.append(s.at @ Vector((x, y, z + s.z(x))))
        return out_
    V = [v for j in range(n + 1) for v in ring(j)]; sheet(g, V, [(j * (m + 1) + c, (j + 1) * (m + 1) + c, (j + 1) * (m + 1) + c + 1, j * (m + 1) + c + 1) for j in range(n) for c in range(m)], k.basalt)
    for j in range(5):
        t0, t1 = j / 5, (j + 1) / 5; R = min(wide(i) + (wide(i + 1) - wide(i)) * t for t in (t0, t1)) * .97
        for e in (1, -1): u, v = sorted((e * (R - .3), e * (R + 1.2))); xs = [s.x0(e * R) + (s.x1(e * R) - s.x0(e * R)) * t for t in (t0, t1)]; k.wall_at(xs[0] - .3, u, -.5, xs[1] + .3, v, 5.0, s.tilted)
    k.wall_at(0, -6.0, 6.4, L, 6.0, 7.4, s.tilted) # nobody gets there, but an echo does
    i % 3 == 1 and k.hum_at('drip', L * .5, 3.0, s.z(L * .5) + 4, .88 + .06 * (i % 4), s.at)
    # light: paper lamps on a wire over the water, their light on the banks
    a, b = 1.0, L - 1.0; z0, z1 = s.z(a) + 5.0, s.z(b) + 5.0; string(k, g, (a, -1.2 if i % 2 else 1.2, z0), (b, 1.2 if i % 2 else -1.2, z1), s.at, 5, .6); [k.lamp_at('door', s.at @ Matrix.Translation((x, y, s.z(x) + 3.6)), 850, (1.0, .62, .30), .25) for x, y in ((L * .28, .6), (L * .74, -.6))]
    if i % 4 == 2: plank(k, s, g, L / 2)
    if i == 0: # out into the channel of the belt
        q = s.put(-.3, 0); o = 1.4
        for e in (1, -1): u, v = sorted((e * 5.2, e * 7.0)); g.box(-.7, u, -.5, 1.2, v, 9.2, k.stone, q); k.wall_at(-.7, u, -.5, 1.2, v, 9, q)
        g.box(-.7, -7.0, 7.2, 1.2, 7.0, 9.2, k.stone, q); g.box(-.76, -5.2, 7.0, -.6, 5.2, 7.18, k.link_teal, q); board(k, g, q @ Matrix.Translation((-.85, 0, 7.75)) @ Matrix.Rotation(PI / 2, 4, 'Z'), 'THE WARM RIVER', 7.0); g.box(-1.6, -RIVER - .3, -.08, .6, RIVER + .3, .03, k.iron, q); k.floor_at('stone', -1.6, -6.6, 1.0, 6.6, 0, q)
    # who lives there
    big = wide(i) > 8 and wide(i + 1) > 8
    if big:
        for e, x in ((1, 11.5), (-1, 5.0)): booth(k, s.put(x, e * 7.4, 0, PI) if e > 0 else s.put(x, e * 7.4), s.r, NAMES_[(i + (e > 0)) % len(NAMES_)])
    elif i % 3 == 1 and i > 1: # a ledge where the rock is warm: people sleep and sit there
        e = 1 if i % 2 else -1; q = s.put(L * .55, 0); u, v = sorted((e * 4.7, e * 5.6)); g.box(-2.4, u, 0, 2.4, v, .45, k.wood, q); k.wall_at(-2.4, u, 0, 2.4, v, .45, q); [k.spot('seat', x, e * 5.0, .45, PI if e > 0 else 0, q) for x in (-1.4, .9)]; [g.box(x, u + .1, .45, x + .7, v - .1, .62, s.r.choice(k.cloth), q) for x in (-.6, 1.6)]
    k.spot('haunt', L * .3, -4.2 if i % 2 else 4.2, s.z(L * .3), 0 if i % 2 else PI, s.at); g.done()


def cut(k, s):
    """Under the open sky between two towers, still with the river, until where it comes out of the ground."""
    i = s.i; g = Part('cut'); L = s.long; first = s.kinds[i - 1] == 'tube'; last = s.kinds[i + 1] != 'cut'; W = 6.4; kit.GROUP = 'cut_%d' % i; river(k, s, g)
    for e in (1, -1): u, v = sorted((e * BANKED, e * W)); s.slab(g, u, v, -.5, 0, k.paving); k.floor_at('stone', min(s.x0(u), s.x0(v)) - .15, u, max(s.x1(u), s.x1(v)) + .15, v, 0, s.tilted)
    a, b = level(s, 0), level(s, L); bank(k, g, s, (s.x1(W), W), (s.x0(W), W), (b, a)); bank(k, g, s, (s.x0(-W), -W), (s.x1(-W), -W), (a, b))
    if first:
        h = land(s, -1.0, 0) + .6; f = flat(s); g.box(-.9, -W - 1.5, a + 6.2, .3, W + 1.5, max(h, a + 9), k.stone, f)
        for e in (1, -1): u, v = sorted((e * 5.3, e * (W + 1.5))); g.box(-.9, u, a - .5, .3, v, a + 6.4, k.stone, f); k.wall_at(-.9, u, a - .5, .3, v, a + 6.3, f)
        g.box(.3, -5.3, a + 6.0, .42, 5.3, a + 6.18, k.link_teal, f); board(k, g, f @ Matrix.Translation((.5, 0, a + 6.7)) @ Matrix.Rotation(-PI / 2, 4, 'Z'), 'THE WARM RIVER', 7.0)
    if last: # the spring
        q = s.put(L - 7.0, 0); g.box(-.2, -RIVER - .3, -.6, 7.1, RIVER + .3, .02, k.stone, q); k.floor_at('stone', -.2, -RIVER - .3, 7.1, RIVER + .3, .02, q); g.box(-.5, -RIVER, -.6, .2, RIVER, .7, k.stone, q); g.box(-.6, -1.3, -.2, -.5, 1.3, .55, k.fall, q); k.wall_at(-.5, -RIVER, -.6, .2, RIVER, .7, q); k.steam_at(-1.9, 0, 0, 4.2, 6.0, 1, q); k.hum_at('fall', -.6, 0, .4, 1.15, q); k.hum_at('pool', -2.5, 0, 0, .9, q)
    for x, e in ((4.0, 1), (14.0, -1)): k.lampost(g, 0, 0, s.put(x, e * (W - .7), 0, PI if e > 0 else 0), 4.8, 1.6)
    if i % 3 == 1: plank(k, s, g, L * .5)
    g.done(); kit.GROUP = 'cut_house_%d' % i
    if land(s, L / 2, W + 1.5) - a > 5: p = Part('hive'); k.hive(p, s.put(15.4, W - .1, 0, PI), 4, 2, 4100 + i, deep=1.9, walk=.7); p.done()
    elif i % 2: booth(k, s.put(12.5, W - 1.4, 0, PI), s.r, NAMES_[i % len(NAMES_)])
    k.spot('haunt', 6.0, -4.6, s.z(6.0), PI, s.at)


# ---------------------------------------------------------------- the lanes and the stairs

def lane(k, s, W=2.7, line=None, houses=False):
    """A street on the ground, no wider than it has to be; where it climbs, a flight between two landings."""
    i = s.i; g = Part('lane'); kit.GROUP = 'lane_%s%d' % (s.name[0], i); f = flat(s); a, b = level(s, 0), level(s, s.long); climbs = s.kind == 'steps'; e0 = max(s.x0(W), s.x0(-W)) + .9; e1 = min(s.x1(W), s.x1(-W)) - .9
    if climbs:
        strip(s, g, -W, W, a - .5, a, k.paving, None, e0); strip(s, g, -W, W, b - .5, b, k.paving, e1, None); floor(k, s, -W, W, a, None, e0); floor(k, s, -W, W, b, e1, None)
        up, u, v = (1, e0, e1) if b > a else (-1, e1, e0); lo, hi = min(a, b), max(a, b); k.steps(g, f @ Vector((u, 0, lo)), f @ Vector((v, 0, hi)), 2 * W, k.stone, k.pale); n = max(1, round(abs(v - u) / 2.5))
        cuts = [(None, e0, a, a), (e0, e1, a, b), (e1, None, b, b)]
    else: s.slab(g, -W, W, -.5, 0, k.paving); k.floor_at('stone', min(s.x0(W), s.x0(-W)) - .15, -W, max(s.x1(W), s.x1(-W)) + .15, W, 0, s.tilted); cuts = [(None, None, a, b)]
    for u, v, za, zb in cuts:
        for e in (1, -1):
            p, q = (s.x0(e * W) if u is None else u), (s.x1(e * W) if v is None else v)
            if q - p < .1 or e > 0 and s.kind == 'rest': continue
            if e > 0: bank(k, g, s, (q, W), (p, W), (zb, za))
            else: bank(k, g, s, (p, -W), (q, -W), (za, zb))
    return g, cuts


def alley(k, s):
    """Between the last towers and Panama Circle: houses on either side where there is room, their backs to the towers."""
    g, _ = lane(k, s, 2.7); i = s.i; x = s.long / 2; y = 2.35; k.lampost(g, 0, 0, flat(s) @ place(max(s.x0(y), s.x0(-y)) + .3, y, level(s, 0), PI), 4.6, 1.5) if i % 2 == 0 else None; s.kind == 'lane' and s.long > 8 and k.spot('haunt', x - 3, -1.9, s.z(x - 3), 0, s.at)
    if i == s.last: q = s.put(s.long - 1.2, 0); [g.box(-.25, y, -.4, .25, y + .5, 5.0, k.heavy, q) for y in (-3.1, 2.6)]; [k.wall_at(-.25, y, -.4, .25, y + .5, 5, q) for y in (-3.1, 2.6)]; board(k, g, q @ Matrix.Translation((0, 0, 4.4)) @ Matrix.Rotation(PI / 2, 4, 'Z'), {'north': 'THE WARM RIVER', 'west': 'LAST LIGHT'}[s.name], 4.6)
    g.done()


# ---------------------------------------------------------------- west: last light

HALF_, HIGH, ROOMS = 3.5, 14.0, (11, 23)


def slit(k, s):
    i = s.i; g = Part('slit'); L = s.long; kit.GROUP = 'slit_%d' % i; q = s.at; hall = i in ROOMS; w = SHELL if i < 2 or s.kind == 'foot' else .5; W = HALF_ + (6.0 if hall else 0)
    g.box(-.05, -W - w, -.6, L + .05, W + w, 0, k.paving, q); k.floor_at('stone', -.1, -W, L + .1, W, 0, q)
    g.box(0, -.35, 0, L, .35, .02, k.water, q); [g.box(0, min(e * .35, e * .42), 0, L, max(e * .35, e * .42), .03, k.link_sun, q) for e in (1, -1)] # a thread of water down the middle, for the sun to lie on
    if hall:
        for e in (1, -1):
            u, v = sorted((e * W, e * (W + w))); g.box(0, u, -.5, L, v, 6.2, k.basalt, q); k.wall_at(0, u, -.5, L, v, 6, q); u, v = sorted((e * HALF_, e * (W + w))); g.box(0, u, 6.0, L, v, 6.6, k.stone, q); k.wall_at(0, u, 6.0, L, v, 6.6, q); g.prism([(e * HALF_, 6.4), (e * (HALF_ + .5), 6.4), (e * 2.1, HIGH), (e * 1.6, HIGH)], 0, L, k.basalt, q)
            for x in (0.0, L - .5): u, v = sorted((e * HALF_, e * (W + w))); g.box(x, u, -.5, x + .5, v, 6.2, k.basalt, q); k.wall_at(x, u, -.5, x + .5, v, 6, q)
            for x in (6.6, 13.4): k.column(g, x, e * (HALF_ + .5), 0, 5.4, q, .4); k.wall_at(x - .5, e * HALF_ + min(0, e), 0, x + .5, e * HALF_ + max(0, e), 5.4, q)
            for x in (5.0, 13.6): booth(k, s.put(x + (3.4 if e > 0 else 0) - 1.7, e * (W - 1.4), 0, PI if e > 0 else 0), s.r, NAMES_[(i + int(x) + (e > 0)) % len(NAMES_)])
            k.spot('haunt', 10.0, e * 6.0, 0, 0 if e < 0 else PI, q); k.lamp_at('door', q @ Matrix.Translation((10, e * 6.2, 4.6)), 700, (1.0, .66, .36), .4)
    else:
        for e in (1, -1):
            g.prism([(e * HALF_, -.5), (e * (HALF_ + w), -.5), (e * (HALF_ + w), 8.6), (e * (1.6 + w), HIGH + (.6 if w > 1 else 0)), (e * 1.6, HIGH), (e * HALF_, 8.6)], 0, L, k.basalt, q); u, v = sorted((e * HALF_, e * (HALF_ + 1.0))); k.wall_at(0, u, -.5, L, v, 8, q)
            # plates of old brass between the frames: they carry the light on
            for x in (3.2, 8.0, 12.8): u, v = sorted((e * (HALF_ - .06), e * HALF_)); s.r.random() < .8 and g.box(x, u, 1.6, x + 4.2, v, 5.8 + s.r.choice((0, 1.2, 2.0)), k.gold, q)
            u, v = sorted((e * (HALF_ - .55), e * HALF_)); g.box(3.0, u, 0, 9.0, v, .45, k.stone, q); k.wall_at(3.0, u, 0, 9.0, v, .45, q); (i + e) % 3 == 0 and k.spot('seat', 6.0, e * (HALF_ - .3), .45, PI if e > 0 else 0, q)
    g.box(0, -1.6 - w, HIGH, L, 1.6 + w, HIGH + w, k.basalt, q); k.wall_at(0, -HALF_ - 1, HIGH, L, HALF_ + 1, HIGH + 1, q)
    i % 4 == 1 and k.hum_at('slit', L / 2, 0, 9, .97 + .02 * (i % 3), q); i % 5 == 3 and k.hum_at('drip', L / 2, 2.5, 6, .8 + .05 * (i % 4), q)
    # a frame to every stretch, its inner edge burns: seen from the end they are one star
    for e in (1, -1): inner = lambda d: [(e * (HALF_ - d), 0), (e * (HALF_ - d), 8.5), (e * (1.6 - d * .6), HIGH - d)]; a, b = inner(0), inner(.42); g.prism(a + b[::-1], 0, .7, k.stone, q); c = inner(.46); g.prism(b[:2] + c[:2][::-1], .25, .45, k.link_sun, q); g.prism(b[1:] + c[1:][::-1], .25, .45, k.link_sun, q)
    g.box(0, -1.4, HIGH - .45, .7, 1.4, HIGH, k.stone, q)
    not hall and k.lamp_at('door', q @ Matrix.Translation((L / 2, 0, 8.0)), 620, (1.0, .60, .28), .3)
    if i == 0:
        for e in (1, -1): u, v = sorted((e * HALF_, e * 6.0)); g.box(-1.0, u, -.5, .0, v, HIGH + 2.2, k.stone, q); k.wall_at(-1.0, u, -.5, 0, v, HIGH, q)
        g.box(-1.0, -6.0, HIGH, 0, 6.0, HIGH + 2.2, k.stone, q); board(k, g, q @ Matrix.Translation((-1.15, 0, HIGH + .5)) @ Matrix.Rotation(PI / 2, 4, 'Z'), 'LAST LIGHT', 6.0, k.link_sun); k.floor_at('stone', -1.2, -HALF_, .2, HALF_, 0, q)
    i % 4 == 2 and k.spot('haunt', L * .7, 2.2 if i % 8 == 2 else -2.2, 0, -PI / 2, q); g.done()


ROWS, PIT = 12, 12.0


def pit(k, s):
    """Twelve rows to sit on, open to the sky, before the end of the slit. The lower seven see the sun."""
    f = flat(s); L = s.long; a, b = level(s, 0), level(s, L); h = (b - a) / ROWS; d = L / ROWS; run = d - 1.3; C = 2.0
    for j in range(ROWS):
        kit.GROUP = 'pit_%d' % (j // 4); g = Part('row'); z = a + h * j; x = d * j; e = x + d
        for u, v in ((-PIT, -C), (C, PIT)): g.box(x, u, z - h - .4, e, v, z, k.stone, f); k.floor_at('stone', x, u, e, v, z, f); k.wall_at(e, u, z - .3, e + .3, v, z + h - .02, f); g.box(e - 1.3, u + .6, z, e - .7, v - .6, z + .45, k.wood, f); k.wall_at(e - 1.3, u + .6, z, e - .7, v - .6, z + .45, f) # room behind it: whoever sits with his back in a wall is pushed through it
        g.box(x, -C, z - h - .4, e, C, z, k.paving, f); k.floor_at('stone', x, -C, x + 1.32, C, z, f); k.steps(g, f @ Vector((x + 1.3, 0, z)), f @ Vector((e, 0, z + h)), 2 * C, k.stone, k.link_sun if j % 3 == 0 else k.pale)
        for y in (-9.0, -6.0, 5.0, 8.5): s.r.random() < .55 and k.spot('seat', e - 1.0, y, z + .45, PI / 2, f)
        for e_ in (1, -1): bank(k, g, s, (e, PIT) if e_ > 0 else (x, -PIT), (x, PIT) if e_ > 0 else (e, -PIT), z); j % 3 == 1 and k.bulb(g, 0, 3.0, f @ place(x + d / 2, e_ * PIT, z, PI if e_ > 0 else 0), watts=420)
        g.done()
    # the wall round the end of the slit, and what closes the pit above
    kit.GROUP = 'pit_front'; g = Part('front')
    for e in (1, -1): u, v = sorted((e * HALF_, e * (PIT + .6))); t = max(land(s, -1.5, y) for y in (e * 5, e * 9, e * 12)) + 1.2; g.box(-1.2, u, a - .5, 0, v, max(t, a + HIGH + 1.6), k.wall[1], f); k.wall_at(-1.2, u, a - .5, 0, v, t, f)
    g.box(-1.2, -HALF_, a + HIGH, 0, HALF_, max(land(s, -1.5, 0) + 1.2, a + HIGH + 1.6), k.wall[1], f); board(k, g, f @ Matrix.Translation((.12, 0, a + HIGH + .4)) @ Matrix.Rotation(-PI / 2, 4, 'Z'), 'LAST LIGHT', 5.0, k.link_sun)
    for e in (1, -1): u, v = sorted((e * 2.7, e * PIT)); bank(k, g, s, (L, u), (L, v), b); g.box(L - .02, u, b - 1.2, L + .4, v, b, k.stone, f)
    g.done()


# ---------------------------------------------------------------- south: the red steps

STEP_W = 2.5


def red(k, s):
    i = s.i; g, cuts = lane(k, s, STEP_W); f = flat(s); a, b = level(s, 0), level(s, s.long); at = lambda x: next(za + (zb - za) * (x - (0 if u is None else u)) / max((s.long if v is None else v) - (0 if u is None else u), .01) for u, v, za, zb in cuts if (u is None or x >= u) and (v is None or x <= v)); g.done()
    kit.GROUP = 'gates_%d' % (i // 2); p = Part('gates'); n = 2 if s.long > 11 else 1
    for j in range(n):
        x = s.long * (j + .5) / n; z = at(x); y = STEP_W + .05
        for e in (1, -1): p.tube([(x, e * y, z - 1.5), (x, e * y * .985, z + 4.9)], .19, k.gate_red, f, 8); p.box(x - .24, e * y - .24, z - 1.5, x + .24, e * y + .24, z + .55, k.dark, f); k.wall_at(x - .2, e * y - .2, z - 1, x + .2, e * y + .2, z + 4, f)
        p.box(x - .20, -y - .75, z + 4.82, x + .20, y + .75, z + 5.18, k.gate_red, f); p.box(x - .26, -y - .95, z + 5.18, x + .26, y + .95, z + 5.35, k.dark, f); p.box(x - .11, -y, z + 4.22, x + .11, y, z + 4.48, k.gate_red, f)
        if (i + j) % 2 == 0: lamp(k, p, f @ Matrix.Translation((x, 0, z + 3.75)), .34); k.lamp_at('door', f @ Matrix.Translation((x, 0, z + 3.0)), 240, (1.0, .50, .24), .2)
    i % 3 == 1 and k.hum_at('gates', s.long / 2, 0, at(s.long / 2) + 4, .88 + .07 * (i % 4), f); p.done(); kit.GROUP = 'line_red_%d' % (i // 4); p = Part('line')
    for u, v, za, zb in cuts:
        for e in (1, -1) if s.kind != 'rest' else (-1,): x, w = (s.x0(e * STEP_W) if u is None else u), (s.x1(e * STEP_W) if v is None else v); w - x > .1 and p.bar((x, e * (STEP_W + .16), za + 1.12), (w, e * (STEP_W + .16), zb + 1.12), .09, k.link_red, f)
    p.done()
    if s.kind == 'rest': rest(k, s, i == min((j for j, q in enumerate(s.kinds) if q == 'rest'), key=lambda j: -s.levels[j]))
    elif i % 6 == 3: k.spot('haunt', max(s.x0(1.4), s.x0(-1.4)) + .4, 1.4, a, 0, f)


def rest(k, s, top):
    """Beside the way a floor with a kitchen on it. The one on the saddle is wider and looks out over the caldera and the sea."""
    kit.GROUP = 'rest_%d' % s.i; g = Part('rest'); f = flat(s); z = level(s, 0); y0, y1 = STEP_W, DEEP_[top]; a, b = max(s.x0(y0), s.x0(y1)), min(s.x1(y0), s.x1(y1)); m = (a + b) / 2
    g.box(a, y0, z - .5, b, y1, z, k.paving, f); k.floor_at('stone', a, y0 - .1, b, y1, z, f); bank(k, g, s, (b, y0), (b, y1), z); bank(k, g, s, (b, y1), (a, y1), z); bank(k, g, s, (a, y1), (a, y0), z)
    for u, v in ((s.x0(y0), a), (b, s.x1(y0))): v - u > .1 and bank(k, g, s, (v, y0), (u, y0), z)
    booth(k, f @ place(m + 1.7, y1 - 1.6, z, PI), s.r, 'TEA' if top else s.r.choice(('EGGS', 'SOUP'))); g.box(a + .5, y0 + 1.6, z, a + 1.0, y0 + 4.0, z + .45, k.wood, f); k.wall_at(a + .5, y0 + 1.6, z, a + 1.0, y0 + 4.0, z + .45, f); k.spot('seat', a + .75, y0 + 2.8, z + .45, -PI / 2, f)
    k.lampost(g, 0, 0, f @ place(b - .7, y0 + 1.0, z, PI / 2), 4.6, 1.5); k.spot('haunt', b - 1.6, y0 + 2.4, z, PI, f)
    top and k.hum_at('teahouse', m, y1 - 2.4, z + 2.4, 1.0, f)
    if top: # a gong between two posts, and the name of the place
        q = f @ place(b - 1.3, y1 - 5.4, z, 0); [g.box(-.12, e - .12, 0, .12, e + .12, 3.4, k.gate_red, q) for e in (-1.2, 1.2)]; g.box(-.16, -1.7, 3.3, .16, 1.7, 3.6, k.gate_red, q); g.tube([(-.05, 0, 2.0), (.05, 0, 2.0)], .8, k.gold, q, 18); k.wall_at(-.2, -1.3, 0, .2, 1.3, 3.4, q); board(k, g, f @ place(m, y1 - .4, z + 4.2, 0), 'THE RED STEPS', 5.0, k.link_red)
    g.done()


DEEP_ = {True: 12.0, False: 8.6}
MAKES = {'tube': tube, 'cut': cut, 'pit': pit, 'foot': slit}


def build(name, first, last, origin):
    def made(k):
        k.street_power = 1500; lights(k)
        for i in range(first, last): s = Link(name, i, origin); (slit if name == 'west' and s.kind == 'tube' else red if name == 'south' else MAKES.get(s.kind, alley))(k, s)
    return made


def cuts_of(s):
    """What of the hill has to go."""
    if s.kind == 'pit': return [[(-1.3, -PIT - .4), (s.long + .3, -PIT - .4), (s.long + .3, PIT + .4), (-1.3, PIT + .4)]]
    if s.kind == 'foot': return []
    if s.kind == 'tube': return holes(s, -HALF_ - SHELL, HALF_ + SHELL) if s.name == 'west' and s.i < 2 else []
    w = {'cut': 6.4}.get(s.kind, STEP_W if s.name == 'south' else 2.7) + .45; return holes(s, -w, w) + (holes(s, w, DEEP_[s.levels[s.i] == max(s.levels[j] for j, q in enumerate(s.kinds) if q == 'rest')] + .45) if s.kind == 'rest' else [])


def piece_of(name, first, last): q = WAY['links'][name]; origin = (q['nodes'][first][0], 100.0, q['nodes'][first][1]); return SimpleNamespace(build=build(name, first, last, origin), OPEN=[[tuple((s.at @ Vector((x, y, 0)))[:2]) for x, y in q] for s in (Link(name, i, origin) for i in range(first, last)) for q in cuts_of(s)], WIDE=2.0, KEEP=('basalt',))


PIECES = {name: piece_of(*of) for name, of in WAY['pieces'].items()}

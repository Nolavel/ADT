# Darwin's Gate for the game, a rough draft of all of it: what one walks through, how it is lit and who is there. The sketch it
# follows is sketch_gate.py, the scheme docs/island_streets_plan.md. Five pieces, each baked on its own:
#   darwins_street  96 m from the end of the Bimini Line up to the gate, in six terraces
#   darwins_garden  the gate, and 198 m open to the rift: the mirrors light it by day, floodlights by night
#   darwins_quarry  99 m of dark row and the old quarry with its springs
#   darwins_row     279 m with houses between the fins
#   darwins_sea     the last bays and the terrace over the ice
# X along the gallery, east, Y north, Z up from its floor. Where they lie: tools/way_planner/darwins_gate_table.gd.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from types import SimpleNamespace
import kit
from kit import *
from gate_kit import inner, ON_WALL, WALL_LONG, PITCH, FIN, TOP, FOOT, HEAD, DEEP, WALL0, WALL1, SEAT, BED, SILL, FAR, finch

PI, I = math.pi, Matrix(); LONG, DROP = 664.0, 18.0
GATE, AHEAD = (508.0, 118.0, -170.0), (.99830, .05823)
# In the frame of a leaning side: x along, z up it, y out of it into the gallery (the wall), or away from it (the fins).
WALL = lambda x: Matrix.Translation((x, WALL0[0], 0)) @ Matrix.Rotation(-math.atan2(WALL1[0] - WALL0[0], TOP), 4, 'X')
SIDE = lambda x: Matrix.Translation((x, inner(0), 0)) @ Matrix.Rotation(math.atan2(FOOT[0] - HEAD[0], HEAD[1] - FOOT[1]), 4, 'X')


def land(X, Y): return kit.ground(GATE[0] + X * AHEAD[0] + Y * AHEAD[1], GATE[2] + X * AHEAD[1] - Y * AHEAD[0]) - GATE[1] + DROP * X / LONG


class Stone:
    def __init__(s):
        s.wall = plaster('gate_wall', (.36, .285, .205), rust=.05); s.rib = plaster('gate_rib', (.43, .345, .25), rust=.05); s.dark = plaster('gate_dark', (.17, .14, .11), rust=.05); s.cliff = plaster('gate_cliff', (.27, .25, .215), rust=.05)
        s.floor = slabs('gate_floor', (.40, .31, .205), wet=.2, long=1.5, short=1.5); s.band = slabs('gate_band', (.028, .038, .038), wet=.3, long=.6, short=.6); s.teal = paint('gate_teal', (.05, .28, .27), rust=.25, rough=.35, metal=0.0)
        s.green = paint('gate_green', (.055, .105, .030), rust=0.0, rough=.9, metal=0.0); s.fern = paint('gate_fern', (.13, .24, .050), rust=0.0, rough=.8, metal=0.0); s.petal = paint('gate_petal', (.34, .10, .62), rust=0.0, rough=.7, metal=0.0); s.banner = paint('gate_banner', (.34, .035, .022), rust=0.0, rough=.95, metal=0.0); s.brass = paint('gate_brass', (.36, .22, .075), rust=.2, rough=.4, metal=.5)


_stones = []
def stones():
    """One set for all levels of detail."""
    if not _stones: _stones.append(Stone())
    return _stones[0]


def lamp(kind, at, look, energy, colour, size=1.0, spot=60):
    if kit.DRAWS: light(kind, at, look, energy, colour, size, spot, .5)


def shut(*ends):
    """Another piece goes on there: no sky comes in. Only for the light, the game never sees it."""
    if not kit.DRAWS: return
    p = Part('shut')
    for x in ends: p.box(x - .1, -14, -2, x + .1, 34, 40, stones().dark)
    p.done(); kit.HELD.pop()


def warm_spot(at): kit.LAMPS.append((kit.GROUP, 'glow', Matrix.Translation(at)))


def fern(p, at, r, m, n=9, long=1.0):
    for i in range(n):
        a = i * 2.4 + r.uniform(-.3, .3); d = Vector((math.cos(a), math.sin(a), 0)); w = Vector((-d.y, d.x, 0)) * .075 * long; at = Vector(at); L = long * r.uniform(.8, 1.2)
        p.add([at - w * .4, at + w * .4, at + d * L * .5 + w + Vector((0, 0, L * .55)), at + d * L * .5 - w + Vector((0, 0, L * .55)), at + d * L + Vector((0, 0, L * .30))], [(0, 1, 2, 3), (3, 2, 4)], m, fine=.2 * long)


def walker(p, x, y, size, m, at, turn=1):
    """Somebody who walks along the wall, flat in it."""
    q = [(-.30, 0), (-.16, 0), (-.02, .55), (.20, .08), (.36, .10), (.14, .82), (.20, 1.02), (.34, 1.10), (.18, 1.40), (.12, 1.50), (.14, 1.72), (-.08, 1.74), (-.10, 1.50), (-.22, 1.40), (-.26, 1.0), (-.14, .84)]
    p.add([at @ Vector((x + a * turn * size, y + b * size, z)) for z in (-.05, .16) for a, b in q], [tuple(range(15, -1, -1)), tuple(range(16, 32))] + [(i, (i + 1) % 16, 16 + (i + 1) % 16, 16 + i) for i in range(16)], m, fine=.3)


# ---------------------------------------------------------------- the gallery, bay by bay

def fin(p, s, x, green, r):
    e = lambda o, z: inner(z) + o; z0, z1 = 0.0, TOP + .3
    for a, b, i, m in ((0, 1.15, 0, s.rib), (1.1, 3.0, .3, s.dark), (2.95, DEEP, 0, s.rib)): p.prism([(e(a, z0), z0), (e(b, z0), z0), (e(b, z1), z1), (e(a, z1), z1)], x + i, x + FIN - i, m)
    for z in (6.4, 11.6, 16.6): p.prism([(e(-.09, z), z), (e(1.25, z), z), (e(1.25, z + .3), z + .3), (e(-.09, z + .3), z + .3)], x - .08, x + FIN + .08, s.brass)
    p.prism([(e(-.32, 0), 0), (e(.2, 0), 0), (e(.2, 2.9), 2.9), (e(-.10, 2.9), 2.9)], x - .16, x + FIN + .16, s.rib)
    if green:
        for f in (x + .24, x + FIN - .24):
            for i in range(26): z = r.uniform(2.2, 19); y = e(r.uniform(1.25, 2.9), z); a = r.uniform(.35, .8); p.add([(f, y - a * .6, z), (f, y, z - a), (f, y + a * .6, z), (f, y, z + a * .5)], [(0, 1, 2, 3)], s.green, fine=.4)


def ridge(p, k, s, x0, x1):
    p.prism([(-1.0, TOP - .5), (1.6, TOP - .5), (5.6, TOP + .3), (5.6, TOP + 1.0), (-2, TOP + 1.0)], x0, x1, s.rib); p.box(x0, -.55, TOP - 1.9, x1, .75, TOP - 1.82, k.iron); p.tube([(x0, .1, TOP - 2.1), (x1, .1, TOP - 2.1)], .15, k.pipe[1], None, 8, 4.5, k.iron)


def right(p, k, s, x, kind, i, r):
    """The wall that leans over whoever walks, and at its foot a bench or a shop."""
    M = WALL(x); q = ON_WALL.copy(); q[0][3] = x; low = 3.75 if kind == 'shop' else 0.0
    p.box(0, -2.2, low, PITCH, -.42, WALL_LONG + .4, s.wall, M)
    for a, b, d in ((0, .82, .60), (1.16, 1.98, .60), (.75, 1.2, .25)): p.box(a, -.5, 0 if kind != 'shop' else low, b, d, WALL_LONG - .3, s.rib, M)
    for v in (7.4, 13.6): p.box(-.1, .1, v, 2.08, .92, v + .34, s.brass, M)
    for v in (8.6, 12.4, 16.4): a = 2.0 + r.uniform(0, 2); p.box(a, -.5, v, min(PITCH, a + r.uniform(2.5, 5)), r.choice((-.25, -.1, .05)), v + r.uniform(1.4, 2.6), s.wall, M)
    k.wall_at(0, -2.2, low, PITCH, -.1, 9, M)
    if kind == 'shop':
        F_ = Matrix.Translation((x + 2.4, -6.55, 0)); names = ('SEEDS', 'TEA', 'SOUP', 'LAMPS', 'WIRE', 'BOOTS'); k.shop(p, 0, 3.4, 0, 2.6, F_, r, 'counter', names[i % 6], room=1.6); k.shop(p, 3.4, 2.8, 0, 2.6, F_, r, 'door'); p.box(-.5, -2.0, 0, 0, .3, 3.9, s.rib, F_); p.box(6.2, -2.0, 0, 6.7, .3, 3.9, s.rib, F_); p.box(-.5, -2.0, 3.2, 6.7, .1, 3.95, s.wall, F_); p.box(-2.5, -2.0, 0, -.5, .1, 3.9, s.rib, F_)
        for a, b, c, d, e, f in ((-2.5, -3.0, -.3, 6.7, -1.62, 4), (-2.5, -1.7, -.3, .1, .1, 4), (3.4, -1.7, -.3, 6.7, .0, 4), (0, -.06, 0, 3.4, .32, 1.05)): k.wall_at(a, b, c, d, e, f, F_)
        k.floor_at('stone', x, -8.4, x + PITCH, SEAT, 0, I); p.box(x, -8.4, -.4, x + PITCH, SEAT, 0, s.floor); return
    if kind == 'relief':
        p.box(2.0, -.5, 1.0, PITCH, -.05, 7.9, s.rib, M)
        for v, d in ((1.0, .24), (3.2, .20), (4.0, .16), (5.75, .20), (7.7, .32)): p.box(2.0, -.1, v, PITCH, d, v + .18, s.rib, M)
        for j in range(19): p.box(2.12 + j * .36, -.1, 3.42, 2.32 + j * .36, .16, 3.92, s.rib, M)
        for j in range(2): finch(p, 3.95 + j * 3.45, 4.32, 1.62, min(1.0, (i * 2 + j) % 10 / 9), s.rib, q)
        for j in range(7): walker(p, 2.6 + j * .93, 1.22, 1.06, s.rib, q)
        for j in range(8): p.box(2.1 + j * .87, -.1, 6.1, 2.8 + j * .87, .06, 6.8, s.rib, M); p.box(2.28 + j * .87, -.1, 6.28, 2.62 + j * .87, .13, 6.62, s.rib, M)
    elif kind == 'door':
        p.box(3.6, -.5, 0, 6.6, .18, 3.4, s.rib, M); D_ = Matrix.Translation((x + 5.1, -6.85, .5)); k.door(p, 0, 0, D_, k.pipe[2], 1.1)
    p.prism([(-7.9, 0), (SEAT - .22, 0), (SEAT - .22, .30), (SEAT, .34), (SEAT, .50), (-7.9, .50)], x, x + PITCH, s.rib); p.box(x + .3, SEAT - .21, .10, x + PITCH - .3, SEAT - .18, .17, k.lamp); k.wall_at(x, -7.6, 0, x + PITCH, SEAT, .5, I)
    if i % 2: k.spot('seat', x + 3.4 + (i % 3), SEAT - .28, .5, 0, I)
    if i % 3 == 0: k.spot('seat', x + 6.4, SEAT - .28, .5, .2, I)
    if i % 2 == 0: warm_spot((x + 4.5, -4.6, 1.6))


def left_garden(p, k, s, x, i, r):
    a, b = x + FIN + .1, x + PITCH - .1; y0, y1, h = BED
    p.prism([(5.7, 0), (SILL[0], 0), (SILL[0], SILL[1]), (5.7, .94)], x, x + PITCH, s.rib); p.prism([(y0, 0), (y1, 0), (y1, h), (y0 + .14, h)], a, b, s.wall); p.box(a + .2, y0 + .3, h - .03, b - .2, y1 - .1, h + .02, k.dark); p.prism([(y0 - .02, h - .16), (y0 + .3, h - .16), (y0 + .3, h + .05), (y0 + .02, h + .05)], a - .06, b + .06, s.rib)
    p.box(x, y0 - .60, -.02, x + PITCH, y0 - .28, .006, s.dark); p.box(x, y0 - .55, .0, x + PITCH, y0 - .33, .012, k.water)
    for j in range(46): # saffron, four petals to a cup
        c = Vector((r.uniform(a + .3, b - .3), r.uniform(y0 + .45, y1 - .2), h + r.uniform(.16, .34))); t = r.uniform(0, 1.6); w = r.uniform(.10, .15)
        for q in range(4): d = Vector((math.cos(t + q * PI / 2), math.sin(t + q * PI / 2), 0)); e = Vector((-d.y, d.x, 0)); p.add([c - e * w * .3, c + e * w * .3, c + d * w * .8 + e * w * .5 + Vector((0, 0, w * 1.6)), c + d * w * .8 - e * w * .5 + Vector((0, 0, w * 1.6))], [(0, 1, 2, 3)], s.petal, fine=.12)
    for j in range(9): fern(p, (r.uniform(a + .3, b - .3), r.uniform(y0 + .4, y1 - .2), h), r, s.fern, 5, .30)
    for j in range(2): fern(p, (r.uniform(a, b), SILL[0] - r.uniform(.1, .7), SILL[1] - .1), r, s.fern, 8, 1.0)
    k.wall_at(x, 5.7, 0, x + PITCH, SILL[0], SILL[1], I); k.wall_at(a, y0, 0, b, 5.75, h, I); k.wall_at(x, 5.2, 0, a, 5.8, 2.9, I); lamp('AREA', ((a + b) / 2, 5.0, 2.7), ((a + b) / 2, 4.9, 0), 90, (.60, .20, .95), 2.0)
    if i % 2 == 0: lamp('SPOT', (x + 1.5, 5.4, 1.2), (x + 1.5, 3.2, 14), 1500, (1.0, .62, .30), .2, 46); warm_spot((x + 1.5, 3.4, 1.8))


def left_blind(p, k, s, x, i, r):
    """No rift here: the rock stands between the fins, now and then a lamp in it."""
    p.box(x + FIN - .2, 6.4, 0, x + PITCH + .2, 12, TOP + .4, s.dark); p.box(x, 5.4, 0, x + PITCH, 6.6, .9, s.wall); k.wall_at(x, 5.4, 0, x + PITCH, 8, 4, I); k.floor_at('stone', x, 4.35, x + PITCH, 5.4, 0, I); p.box(x, 4.35, -.4, x + PITCH, 5.5, 0, s.floor)
    if i % 2 == 0: p.box(x + 5.6, 6.3, 2.4, x + 6.4, 6.42, 3.2, k.lit); lamp('POINT', (x + 6, 5.7, 2.8), (0, 0, 0), 160, (1.0, .66, .34), .3); warm_spot((x + 6, 5.0, 2.0))
    else: fern(p, (x + 5.8, 6.1, .9), r, s.fern, 9, .9)


def left_house(p, k, s, x, i, r):
    """Between two fins somebody has built: a shop, a door, three floors over it."""
    q = place(x + PITCH - .05, 5.35, 0, PI); W_ = PITCH - FIN + .1; m = k.wall[i % 4]; p.box(0, -5, 3.3, W_, -.3, 12.4, m, q); k.front(p, 2, W_ / 2, 3, 3.6, 2.9, q, r, m, lit=.7, pods=.45, cages=.35); p.box(0, -.3, 3.0, W_, .05, 3.62, s.dark, q); k.roof(p, W_, 4.5, 12.3, q, r, 1)
    names = ('BEDS', 'NOODLES', 'REPAIR', 'BROTH', 'PAWN', 'BATHS', 'COAL'); counter = i % 2 == 0
    k.shop(p, 0, W_, 0, 2.9, q, r, 'counter' if counter else ('door' if i % 4 == 1 else 'shut'), names[i % 7] if counter else None, room=1.6); k.floor_at('stone', x, 4.35, x + PITCH, 7.5, 0, I); p.box(x, 4.35, -.4, x + PITCH, 7.5, 0, s.floor)
    if counter: [k.wall_at(*w, q) for w in ((0, -4, -.3, W_, -1.62, 4), (0, -.06, 0, W_, .32, 1.05), (0, -4, 3.0, W_, .1, 12.4), (0, -1.7, 0, .1, .1, 3), (W_ - .1, -1.7, 0, W_, .1, 3))]; k.steam_at(W_ / 2, .3, 1.2, 1.8, 3.0, 1, q) if i % 4 == 0 else None
    else: k.wall_at(0, -4, -.3, W_, .02, 12.4, q)
    p.box(x, 11.2, -.2, x + PITCH, 11.6, TOP + 1, s.dark); p.box(x, 5.4, TOP + .5, x + PITCH, 11.4, TOP + 1, s.dark); p.box(x, 7.5, -.3, x + PITCH, 11.4, -.05, s.dark)
    k.wall_at(x - .1, 5.2, 0, x + FIN + .1, 10, 4, I); warm_spot((x + 6, 4.2, 1.9))
    lamp('POINT', (x + 6, 3.2, 3.5), (0, 0, 0), 230, (1.0, .66, .34), .3)
    if i % 2 == 0: lamp('POINT', (x + 1.6, -4.4, 4.6), (0, 0, 0), 260, (1.0, .70, .40), .3)
    if i % 5 == 2: k.sign(p, W_ * .2, 4.2, 4.4, q, ('EEL', 'ROOMS', 'WIRE')[i % 3], k.sign_red if i % 2 else k.sign_teal, 1.0, .8)


LEFT = {'garden': left_garden, 'blind': left_blind, 'house': left_house}


def gallery(k, s, x0, n, name, left, rights, seed=1):
    r = random.Random(seed)
    for i in range(n):
        x = x0 + i * PITCH; kit.GROUP = '%s_%d' % (name, i // 3); p = Part(kit.GROUP); p.box(x, WALL0[0] - .4, -.4, x + PITCH, BED[0] + (1.4 if left == 'garden' else 0), 0, s.floor)
        for a, b, m in ((2.35, 2.95, s.band), (-2.35, -1.75, s.band), (-4.95, -3.55, s.teal)): p.box(x, a, -.02, x + PITCH, b, .004, m, skip='dlrfb')
        fin(p, s, x, left == 'garden', r); ridge(p, k, s, x, x + PITCH); right(p, k, s, x, rights[i % len(rights)], i, r); LEFT[left](p, k, s, x, i, r); p.done()
    for i in range(0, n, 3): k.floor_at('stone', x0 + i * PITCH, SEAT, x0 + min(n, i + 3) * PITCH, BED[0], 0, I)
    for i in range(0, n, 4): k.spot('haunt', x0 + i * PITCH + 5, 3.3 if i % 8 else -4.2, 0, PI if i % 8 else 0, I)


def cloths(p, s, x0, x1, r, every=17):
    x = x0
    while x < x1:
        y, z = r.uniform(.5, 3), 18.5; v = []
        for j in range(9): t = j / 8; v += [(x + 4 * t, y - 2.6 * t + .5 * math.sin(5 * t), z - 5 * t - 9 * t * (1 - t)), (x + 4 * t + .7, y - 2.6 * t + 1.0, z - 5 * t - 9 * t * (1 - t) + .3)]
        p.add(v, [(j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2) for j in range(8)], s.banner, fine=.9); x += every


# ---------------------------------------------------------------- the pieces

def board(p, k, x, first, second):
    p.box(x, -4.6, 4.5, x + .22, -.9, 5.75, k.iron); q = Matrix.Translation((x - .01, -2.75, 4.5)) @ Matrix.Rotation(PI / 2, 4, 'Z'); k.word(first, q @ Matrix.Translation((0, 0, .74)), .36, k.warm, wide=3.2, deep=.01); k.word(second, q @ Matrix.Translation((0, 0, .20)), .40, k.warm, wide=3.2, deep=.01); p.bar((x + .1, -4.4, 5.7), (x + .1, -5.6, 7.1), .1, k.iron)


BAYS = 22; RIFT = (6.0, BAYS * PITCH - 3)


def garden(k):
    s = stones(); r = random.Random(3); gallery(k, s, 1.0, BAYS, 'garden', 'garden', ('relief', 'relief', 'shop', 'relief', 'relief', 'door', 'relief', 'shop'), 7)
    kit.GROUP = 'cloths'; c = Part('cloths'); cloths(c, s, 14, 190, r); board(c, k, 32, "DARWIN'S GATE", 'LIGHT 12:40 - 14:10'); board(c, k, 130, "TO THE ICE", 'STEAM - ROOMS - SEA'); c.done()
    # the front the quarry left, the mouth in it, its name, two finches
    kit.GROUP = 'front'; p = Part('front'); tri = lambda o, z: (WALL0[0] - o + (WALL1[0] - WALL0[0]) * z / TOP, z); top = 38.0
    p.box(0, -19.6, -4, 9.5, tri(.4, 0)[0], 0, s.wall); p.prism([(-19.6, 0), tri(.4, 0), (-.3, TOP + .4), (-19.6, TOP + .4)], 0, 9.5, s.wall); p.box(0, -19.6, TOP + .4, 9.5, -.3, top, s.wall); p.prism([(-.4, TOP + .4), (5.7, TOP + .4), (5.7, top), (-.4, top)], -.4, 9.5, s.wall)
    for i in range(16): y = r.uniform(-19, -6); z = r.uniform(0, 33); w = r.uniform(3, 6); y1 = min(y + w, tri(1.2, min(z + 3, TOP))[0] if z < TOP else -.6); p.box(-r.choice((.3, .6, .9)), y, z, .5, y1, z + r.uniform(2.4, 4.8), s.wall) if y1 - y > 1 else None
    p.prism([(FOOT[0] - .5, 0), (FOOT[0] + DEEP + .6, 0), (HEAD[0] + DEEP + 1.0, TOP + 1.6), (HEAD[0] - .9, TOP + 1.6)], -3.2, 1.0, s.rib); p.prism([tri(3.4, 0), tri(-.35, 0), (.25, TOP + 1.6), (-3.4, TOP + 1.6)], -3.2, 1.0, s.rib); p.box(-3.8, -4.6, TOP + 1.0, 1, 6.6, TOP + 4.4, s.rib); k.word("DARWIN'S GATE", Matrix.Translation((-3.86, 1.0, TOP + 1.75)) @ Matrix.Rotation(PI / 2, 4, 'Z'), 1.75, k.warm, wide=10.4, deep=.10)
    for y, z in ((-9.6, 26.2), (-7.4, 26.2), (-9.6, 30.4), (-5.2, 30.4), (-17.0, 24), (-17.0, 28.2), (2.4, 30.4)): p.box(-1.05, y - .5, z, -.9, y + .5, z + 1.5, k.lit)
    p.box(-1.3, -15.8, 13, -1.2, -12.4, 33, s.banner); [lamp('POINT', (-6.5, y, 2.6), (0, 0, 0), 500, (1.0, .66, .34), .3) for y in (-9, 8.6)]; lamp('AREA', (-1, 0, 9), (-20, 0, -2), 1500, (1.0, .66, .34), 6)
    k.wall_at(0, -19.6, -4, 9.5, -7.4, top, I); k.wall_at(-3.2, -10.6, 0, 1, -6.8, 8, I); k.wall_at(-3.2, 6.4, 0, 1, 12, 8, I)
    for y, b, sg in ((-13.4, .05, 1), (15.4, 1.0, -1)):
        p.box(-7.4, y - 1.9, -2, -2.6, y + 1.9, 3.0, s.rib); k.wall_at(-7.4, y - 1.9, -2, -2.6, y + 1.9, 9, I); q = Matrix.Translation((-5.0, y, 3.1)) @ Matrix.Rotation(sg * math.radians(118), 4, 'Z'); bird(p, s.rib, q, 3.4, b); lamp('SPOT', (-7.2, y - sg * 1.6, 3.4), (-4.8, y, 7), 420, (1.0, .62, .30), .2, 80)
    p.box(-9.0, -19.6, -.4, 1.2, 21, 0, s.floor); k.floor_at('stone', -9, -19.6, 1.0, 21, 0, I); k.floor_at('stone', -4, SEAT, 1, BED[0], 0, I); p.done()
    # the rift: its other side, what stands over the gallery, what grows on its floor. All of it is far from whoever walks
    kit.GROUP = 'far_rift'; p = Part('rift'); x = RIFT[0] - 8
    while x < RIFT[1]:
        w = min(11.0, RIFT[1] - x); a, b = max(4, land(x, 31), land(x + w, 31)) + 1.0, max(TOP + 2, land(x, 10), land(x + w, 10)) + .6; d = r.uniform(-1.6, .1); h = r.uniform(.3, .6) * a; p.box(x, FAR + d - 1.0, -1, x + w, FAR + 4, h, s.cliff); p.box(x, FAR - .1 + d * .2, h, x + w, FAR + 4, a, s.cliff)
        if x + w > 9: p.box(max(x, 9.0), 5.6, TOP + .6, x + w, SILL[0] + .1, b, s.cliff)
        for j in range(int(a / 7)): z = r.uniform(4, a - 2); y = FAR - 2.7; X = r.uniform(x + 1, x + w - 1); t = r.uniform(1.5, 3.5); p.add([(X - t * .4, y, z), (X, y, z - t * 1.6), (X + t * .4, y, z), (X, y, z + t * .4)], [(0, 1, 2, 3)], s.green, fine=1)
        x += w
    p.box(RIFT[1] - .1, SILL[0] - 2, -1, RIFT[1] + 4, FAR + 4, land(RIFT[1], 20) + 1, s.cliff); p.box(-2, SILL[0] - .2, -1.5, RIFT[1], FAR + 1, 1.3, s.green); p.box(-2.0, 12, -2, -1.2, FAR + 1, 2.6, s.wall); k.wall_at(-2.4, 12, -2, -1.0, FAR + 1, 6, I); p.done()
    for g in range(4):
        kit.GROUP = 'green_%d' % g; p = Part('green')
        for i in range(20): fern(p, (RIFT[0] + (g + r.random()) * 48, r.uniform(12, 27), 1.2), r, s.fern, 8, r.uniform(1.0, 1.7))
        for i in range(9):
            at = Vector((RIFT[0] + (g + r.random()) * 48, r.uniform(12.6, 20), 1.2)); h = r.uniform(2.6, 6); p.tube([at, at + Vector((.2, 0, h))], .13, s.dark, None, 6); fern(p, at + Vector((.2, 0, h - .1)), r, s.fern, 13, 2.6)
        p.done()
    kit.GROUP = 'mirrors'; p = Part('mirrors')
    for i in range(BAYS):
        x = 1.0 + FIN + 3.1 + i * PITCH; at = Vector((x - 2.6, FAR - 3.4, 24.0)); M = Matrix.Translation(at) @ (Vector((at.x - 11, 0, 13)) - at).to_track_quat('Z', 'X').to_matrix().to_4x4(); p.box(-2.6, -2.3, -.1, 2.6, 2.3, 0, k.iron, M); p.box(-2.5, -2.2, 0, 2.5, 2.2, .04, k.tube, M); p.bar(M @ Vector((0, 0, -.1)), (at.x, FAR + .5, 21.5), .3, k.iron); k.flood('SPOT', at + Vector((0, 0, -.6)), (x + 1.2, -.4, 0), 170000, (1, 1, 1), .5, 14.5, .15)
    shut(1.0 + BAYS * PITCH + .3); p.done(); k.flood('AREA', (95, 21, 40), (95, 20.9, 0), 60000, (1, 1, 1), 15); k.shine(I, (95, 21, 40), (-90, 0, 0), (0, 7, 0), (1, 1, 1), .05, cold=True)


def bird(p, m, at, size, b):
    s, n = size, 9; line = [(-1.28, .16, .11, .03), (-.74, .40, .16, .09), (-.46, .55, .30, .25), (-.12, .70, .42, .43), (.17, .93, .40, .41), (.31, 1.15, .32, .31), (.40, 1.34, .28, .27), (.55, 1.41, .20, .19), (.66, 1.40, .09 + .07 * b, .08 + .10 * b), (1.02 - .14 * b, 1.33, .012, .012)]; v = []
    for i, (x, z, ry, rz) in enumerate(line):
        q0, q1 = line[max(0, i - 1)], line[min(len(line) - 1, i + 1)]; tx, tz = (q1[0] - q0[0], q1[1] - q0[1]) if i < len(line) - 3 else (1.0, -.1); L = math.hypot(tx, tz); tx, tz = tx / L, tz / L; v += [at @ (Vector((x - tz * rz * math.sin(a), ry * math.cos(a), z + tx * rz * math.sin(a))) * s) for a in (2 * PI * (j + .5) / n for j in range(n))]
    p.add(v, [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(len(line) - 1) for i in range(n)] + [tuple(range(n)), tuple(range(len(v) - 1, len(v) - n - 1, -1))], m, fine=1.0)
    for g in (-1, 1): p.box(-.16 * s, g * .15 * s - .05 * s, 0, -.05 * s, g * .15 * s + .05 * s, .36 * s, m, at)


DARK = 11


def quarry(k):
    s = stones(); r = random.Random(5); shut(-.3, DARK * PITCH + 52.3); gallery(k, s, 0, DARK, 'dark', 'blind', ('relief', 'shop', 'relief', 'door', 'relief'), 9); X0 = DARK * PITCH; O = Matrix.Translation((X0, 0, 0)); L, Y0, Y1, Z1 = 52.0, -9.5, 29.0, 25.0
    kit.GROUP = 'hall_floor'; p = Part('hall floor'); p.box(0, Y0, -.5, L, 4.2, 0, s.floor, O); p.box(0, 4.2, -.5, 6, Y1, 0, s.floor, O); p.box(44, 4.2, -.5, L, Y1, 0, s.floor, O)
    for a, b, m in ((2.35, 2.95, s.band), (-2.35, -1.75, s.band), (-4.95, -3.55, s.teal)): p.box(0, a, -.02, L, b, .004, m, O, skip='dlrfb')
    p.box(6, 4.2, -1.7, 44, 24.5, -1.35, s.wall, O);
    for a, b, c, d in ((5.6, 3.8, 44.4, 4.6), (5.6, 3.8, 6.4, 24.4), (43.6, 3.8, 44.4, 12.4), (43.6, 15.6, 44.4, 24.4)): p.box(a, b, -1.5, c, d, .14, s.rib, O)
    k.steps(p, O @ Vector((40.4, 14, -1.35)), O @ Vector((43.96, 14, 0)), 3.0, s.rib, s.wall); kit.FLIGHTS[-1] = (*kit.FLIGHTS[-1][:3], 2.4)
    for a, b, c, z in ((8, 17, 18, 1.1), (18.5, 29, 19, 2.0), (31, 39, 18, 1.3)): p.box(a, c, -1.4, b, 25, z - .2, s.wall, O); p.box(a + .4, c + .4, z - .12, b - .4, 25, z - .08, k.water, O); p.box(a, c, z - .3, b, c + .4, z + .05, s.rib, O); m0 = (a + b) / 2; p.box(m0 - 1.5, c - .10, -.3, m0 + 1.5, c - .03, z, k.fall, O); k.wall_at(a, c, -1.5, b, 25, z, O)
    p.done(); kit.GROUP = 'hall_water'; p = Part('hall water'); p.box(6.4, 4.6, -.32, 43.6, 24, -.28, k.water, O); p.done(); kit.GROUP = 'hall_floor'; [k.floor_at('stone', *q, 0, O) for q in ((0, Y0, L, 4.2), (0, 4.2, 6, Y1), (44, 4.2, L, Y1))]; k.floor_at('stone', 6, 4.2, 41, 24, -1.35, O)
    kit.GROUP = 'hall'; w = Part('hall'); x = 0
    while x < L:
        d = min(L - x, r.choice((5.2, 7.6, 9.0))); z = 0.0
        while z < Z1: h = min(Z1 - z, r.choice((2.5, 3.7, 5.0))); w.box(x, Y1 - r.uniform(0, 1.2), z, x + d, Y1 + 3, z + h, s.wall, O); w.box(x, Y0 - 3, z, x + d, Y0 + r.uniform(-.5, .5), z + h, s.wall, O) if z > 3.9 else None; z += h
        x += d
    for X, g in ((0, 1), (L, -1)): # the triangle the gallery comes in and goes out by
        a, b = min(X, X - g * 4), max(X, X - g * 4); w.prism([(Y0 - 2, 0), (WALL0[0], 0), (WALL1[0], TOP - .5), (WALL1[0], Z1), (Y0 - 2, Z1)], a, b, s.wall, O); w.prism([(5.7, 0), (Y1 + 2, 0), (Y1 + 2, Z1), (WALL1[0], Z1), (WALL1[0], TOP - .5)], a, b, s.wall, O); k.wall_at(a, 5.4, 0, b, Y1 + 2, Z1, O); k.wall_at(a, Y0 - 2, 0, b, WALL0[0] + .6, Z1, O)
    for a, b, c, d in ((0, Y0 - 3, 22.8, Y1 + 3), (30.2, Y0 - 3, L, Y1 + 3), (22.8, Y0 - 3, 30.2, 12), (22.8, 19.4, 30.2, Y1 + 3)): w.box(a, b, Z1, c, d, Z1 + 1, s.dark, O)
    for a, b, c, d in ((22.4, 11.6, 30.6, 12), (22.4, 19.4, 30.6, 19.8), (22.4, 12, 22.8, 19.4), (30.2, 12, 30.6, 19.4)): w.box(a, b, Z1, c, d, Z1 + 26, s.dark, O)
    for X, y, a in ((11.0, 13.5, 2.2), (35.5, 10.0, 2.2)):
        w.add([O @ Vector((X + sx * a * m, y + sy * a * m, z)) for z, m in ((-1.4, 1.0), (11, .93), (Z1, 1.12)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(j * 4 + i, j * 4 + (i + 1) % 4, (j + 1) * 4 + (i + 1) % 4, (j + 1) * 4 + i) for j in range(2) for i in range(4)], s.wall); w.box(X - a * 1.2, y - a * 1.2, -1.4, X + a * 1.2, y + a * 1.2, .5, s.rib, O); k.wall_at(X - a * 1.1, y - a * 1.1, -1.4, X + a * 1.1, y + a * 1.1, 20, O)
        for sx in (-1, 1): w.box(X + sx * 1.4 - .22, y - a - .5, 3.0, X + sx * 1.4 + .22, y - a - .1, 3.5, k.lamp, O); lamp('POINT', O @ Vector((X + sx * 1.4, y - a - .8, 3.0)), (0, 0, 0), 260, (1.0, .62, .30), .2); warm_spot(O @ Vector((X + sx * 1.4, y - a - 1.4, 1.6)))
    w.box(4, Y1 - 4.3, 9.0, L - 4, Y1, 9.3, k.iron, O); w.rail([(4, Y1 - 4.2, 9.3), (L - 4, Y1 - 4.2, 9.3)], k.rust, O, 1.05, 1.5, .06)
    for i in range(12): X = 5.5 + i * 3.4; w.box(X + .15, Y1 - 1.5, 9.4, X + 2.25, Y1 - 1.3, 11.55, k.lit if r.random() < .65 else k.glass, O)
    for y, z, R in ((Y1 - 2.3, 7.6, .42), (Y0 + 1.1, 6.4, .36), (Y0 + 1.2, 5.6, .16)): w.tube([(0, y, z), (L, y, z)], R, k.pipe[1 if R > .3 else 2], O, 10, 3.4, k.iron)
    w.done(); k.wall_at(0, Y1 - .6, -.5, L, Y1 + 2, Z1, O); k.wall_at(0, Y0 - 3, -.5, L, Y0 - 1.75, Z1, O)
    # the kitchen over the vents, shops, lamps on strings, steam
    kit.GROUP = 'kitchen'; h = Part('kitchen'); q = O @ Matrix.Translation((10, Y0 + .1, 0)); names = ('EGGS', 'FISH', 'BREAD', 'TEA', None); w_ = 6.4
    for i, nm in enumerate(names): kd = 'counter' if nm else 'door'; k.shop(h, i * w_, w_ - .3, 0, 2.9, q, r, kd, nm, room=1.5); h.box(i * w_ - .3, -1.8, 0, i * w_, .4, 4, s.rib, q); k.wall_at(i * w_, -1.8, -.3, i * w_ + w_, -1.52, 4, q); k.wall_at(i * w_, -.06, 0, i * w_ + w_, .32, 1.05 if nm else 4, q); k.wall_at(i * w_ - .3, -1.8, 0, i * w_, .2, 4, q)
    h.box(-10, -2, 0, 0, 0, 4, s.wall, q); h.box(5 * w_, -2, 0, L - 10, 0, 4, s.wall, q); h.box(-.3, -1.8, 3.5, 5 * w_, .3, 4, s.wall, q); k.wall_at(-10, -2, 0, 0, 0, 4, q); k.wall_at(5 * w_, -2, 0, L - 10, 0, 4, q); k.floor_at('stone', 10, Y0 - 1.6, 42, Y0 + .2, 0, O); h.box(10, Y0 - 1.6, -.4, 42, Y0 + .1, 0, s.floor, O)
    for i in range(4): X = 10 + (i + 1) * w_ - 1.3; h.box(X, -6.9, 0, X + 2.3, -5.9, .9, s.wall, O); [h.tube([(X + .6 + j * 1.1, -6.4, .9), (X + .6 + j * 1.1, -6.4, .96)], .42, k.pale, O, 14) for j in range(2)]; k.wall_at(X, -6.9, 0, X + 2.3, -5.9, .9, O); k.steam_at(X + 1.15, -6.4, 1.0, 1.7, 3.2, 1, O)
    e = O @ Matrix.Translation((8.6, 0, 0)); h.box(0, -7.2, 3.5, .22, -3.5, 4.75, k.iron, e); t = e @ Matrix.Translation((-.01, -5.35, 3.5)) @ Matrix.Rotation(PI / 2, 4, 'Z'); k.word('STEAM KITCHEN', t @ Matrix.Translation((0, 0, .72)), .36, k.warm, wide=3.2, deep=.01); k.word('EGGS FISH BREAD', t @ Matrix.Translation((0, 0, .20)), .34, k.warm, wide=3.2, deep=.01); h.bar((.1, -7.1, 4.7), (.1, Y0, 5.8), .08, k.iron, e)
    for A, B in (((1, -8, 8), (11, 11.2, 9.5)), ((11, 11.2, 9.5), (35.5, 7.7, 9.6)), ((35.5, 7.7, 9.6), (50, -8, 8.4))):
        A, B = Vector(A), Vector(B); h.wire(A, B, k.dark, 1.3, .02, O); n = int((B - A).length / 1.8); [h.ball(O @ (A.lerp(B, i / n) - Vector((0, 0, 5.2 * (i / n) * (1 - i / n) + .16))), .11, k.lamp, 6, 4) for i in range(1, n)]
    for X, y in ((6.0, 2.4), (15, 2.9), (21, 2.9), (27, 2.9), (42.5, 2.4)): h.prism([(-.34, 0), (.34, 0), (.42, .5), (-.42, .5)], -.4, .4, s.wall, O @ place(X, y)); fern(h, O @ Vector((X, y, .45)), r, s.fern, 10, 1.1)
    h.done()
    for X, y, a in ((9, 6, 4), (20, 9, 5), (28, 14, 6), (39, 12, 5), (16, 16, 5)): k.steam_at(X, y, -.2, a, a, 0, O)
    for X in (13, 18, 24, 31, 37): k.spot('seat', X, 4.1, .14, 0, O); k.spot('haunt', X + 2.2, 1.6, 0, 0 if X % 2 else PI, O)
    for X, y in ((17, 9), (23, 10), (29, 11.5), (26, 16)): k.spot('post', X, y, -1.35, X, O)
    [lamp('POINT', O @ Vector((X, -4, 6.6)), (0, 0, 0), 700, (1.0, .68, .36), .5) for X in (8, 26, 44)]; [lamp('AREA', O @ Vector((X, 12, -.9)), O @ Vector((X, 12, 3)), 60, (.2, .95, .8), 4) for X in (14, 24, 32)]
    k.flood('SPOT', O @ Vector((26.5, 15.7, Z1 + 24)), O @ Vector((26.5, 14.0, 0)), 300000, (1, 1, 1), .6, 15, .12); k.hum_at('pump', 26, 6, 1, .7, O); k.hum_at('vent', 12, -8, 4, .9, O)


ROW = 31


def row(k):
    s = stones(); r = random.Random(8); shut(-.3, ROW * PITCH + .3); gallery(k, s, 0, ROW, 'row', 'house', ('door', 'relief', 'shop', 'plain', 'door', 'relief'), 12); kit.GROUP = 'over'; p = Part('over')
    for i in range(60): x = r.uniform(2, ROW * PITCH - 6); p.wire((x, 5.2, r.uniform(6, 11)), (x + r.uniform(-4, 4), -5.4, r.uniform(5, 8)), k.dark, .5, .02)
    for x in (63, 135, 207): # a frame across, so that nobody sees from end to end
        p.prism([(-7.2, 5.2), (5.4, 5.2), (5.2, 9.0), (-4.2, 9.0)], x, x + 1.6, s.rib); [p.box(x, y, 0, x + 1.6, y + .9, 5.3, s.rib) for y in (-5.6, 3.4)]; [k.wall_at(x, y, 0, x + 1.6, y + .9, 5.3, I) for y in (-5.6, 3.4)]; [p.box(x - .06, y, 6.0, x, y + 1.4, 7.6, k.lit) for y in (-3.4, -.8, 1.8)]
    p.done()


SEA = 4


def sea(k):
    s = stones(); r = random.Random(4); shut(-.3); gallery(k, s, 0, 2, 'sea_in', 'blind', ('relief', 'shop'), 15); gallery(k, s, 2 * PITCH, SEA - 2, 'sea', 'garden', ('relief', 'relief'), 16); E = SEA * PITCH; kit.GROUP = 'mouth'; p = Part('mouth')
    c = Matrix.Translation((E, 0, 0)); p.prism([(WALL0[0] - 2.6, 0), (WALL0[0] + .9, 0), (WALL1[0] + .5, TOP + .8), (WALL1[0] - 3.2, TOP + .8)], -.2, 2.6, s.rib, c); p.prism([(FOOT[0] - .5, 0), (FOOT[0] + DEEP + .6, 0), (HEAD[0] + DEEP + 1.0, TOP + .8), (HEAD[0] - .7, TOP + .8)], -.2, 2.6, s.rib, c); k.wall_at(-.2, -9.8, 0, 2.6, -6.0, 9, c); k.wall_at(-.2, 6.2, 0, 2.6, 12, 9, c); p.box(-16, -15, TOP + .9, -13, 17, 34, s.cliff, c); p.box(-15, WALL0[0] - 7, -3, 0, WALL0[0] - 2, TOP, s.cliff, c); p.box(-15, SILL[0], -3, 0, 17, 14, s.cliff, c)
    p.box(0, -15, -.8, 8, 17, 0, s.floor, c); p.box(8, -2.4, -.8, 14, -2.0, .2, s.rib, c); p.box(8, -15, -.8, 14, -2.4, 0, s.floor, c); p.box(8, -14.9, -3.2, 13.8, -2.1, -.7, s.wall, c); p.box(.2, -14.9, -3.2, 8, 16.9, -.7, s.wall, c); k.steps(p, c @ Vector((12.4, 7.3, -2.4)), c @ Vector((8, 7.3, 0)), 19.0, s.rib, s.wall); p.box(8, -2.2, -3.2, 24, 17, -2.4, s.floor, c); p.box(14, -15, -3.2, 24, -2.2, -2.4, s.floor, c); p.box(13.6, -15, -3.2, 14, -2.2, .12, s.rib, c)
    k.steps(p, c @ Vector((18.4, -8.6, -2.4)), c @ Vector((14, -8.6, 0)), 3.0, s.rib, s.wall); [p.bar((x, y, -3), (x - 6, y, -22), .7, s.dark, c) for x in (22, 12) for y in (-13, -4, 5, 15)]
    for q, z in (((0, -15, 8, 17), 0), ((8, -15, 14, -2.2), 0), ((8, -2.2, 24, 17), -2.4), ((14, -15, 24, -2.2), -2.4)): k.floor_at('stone', q[0], q[1], q[2], q[3], z, c)
    k.wall_at(8, -2.4, -3, 14, -2.0, -.05, c); k.fence(p, [(24 - .1, -15, -2.4), (24 - .1, 17, -2.4)], k.rust, c); k.fence(p, [(8, -2.2, 0), (14, -2.2, 0)], k.rust, c); k.fence(p, [(13.9, -2.2, 0), (13.9, -7.0, 0)], k.rust, c); k.fence(p, [(13.9, -10.2, 0), (13.9, -15, 0)], k.rust, c)
    k.fence(p, [(8.8, -14.9, 0), (14, -14.9, 0)], k.rust, c) # in the north the Shelf goes on, in the south the belt comes back
    for y in (-14.9, 16.9): k.fence(p, [(8 if y > 0 else 14, y, -2.4), (24, y, -2.4)], k.rust, c)
    k.fence(p, [(8, 16.9, 0), (12.4, 16.9, -2.4)], k.rust, c)
    for y in (-10.6, 12): p.box(19, y - 2, -2.4, 19.9, y + 2, -1.95, s.rib, c); k.wall_at(19, y - 2, -2.4, 19.9, y + 2, -1.95, c); k.spot('seat', 19.45, y, -1.95, -PI / 2, c)
    q = c @ Matrix.Translation((12.6, -13.6, 0)) @ Matrix.Rotation(PI * .5, 4, 'Z'); k.shop(p, 0, 3.6, 0, 2.4, q, r, 'counter', 'TEA', room=1.0); p.box(-.2, -1.3, 2.45, 3.8, 1.2, 2.6, k.tin[1], q); k.wall_at(0, -1.3, 0, 3.6, -1.0, 2.6, q); k.wall_at(0, -.06, 0, 3.6, .32, 1.05, q)
    for x, y, z, a in ((7.6, 13.4, 0, PI), (17, -14, -2.4, 0), (17, 15.9, -2.4, PI)): k.lampost(p, 0, 0, c @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, 'Z'), 4.8, 1.3)
    for x, y, z, a in ((23, 1, -2.4, -1.5), (23, 2.2, -2.4, -1.7), (23, -5, -2.4, -1.4), (23, 9, -2.4, -1.6), (6, 5, 0, 1), (7, 5.8, 0, -2)): k.spot('haunt', x, y, z, a, c)
    p.done()


# ---------------------------------------------------------------- the street up to it

RISE, STEP_, RUN = 8.0 / 6, 16.0, 2.8


def street(k):
    r = random.Random(6); names = ('SEEDS', 'BROTH', 'BEDS', 'TEA', 'WIRE', 'LAMPS', 'BOOTS', 'SOUP', 'PAWN', 'NOODLES'); s = stones(); under = lambda X, Y: kit.ground(412 + X, -169 - Y) - 110
    for i in range(6):
        kit.GROUP = 'terrace_%d' % i; g = Part('terrace'); x, z = i * STEP_, i * RISE; M = Matrix.Translation((0, 0, z + RISE)); k.steps(g, (x, 0, z), (x + RUN, 0, z + RISE), 9.7, k.stone, k.pale); g.box(x + RUN, -4.85, -.5, x + STEP_, 4.85, 0, k.paving, M); k.gutter(g, x + RUN, x + STEP_, 4.4, M, .5); k.gutter(g, x + RUN, x + STEP_, -4.4, M, .5)
        # on the left of the first terrace the old way goes down to the hollow, and nothing may stand there
        far_ = 4.9 if i == 0 else 21; g.box(x + RUN, -21, -8, x + STEP_, far_, -.5, k.stone, M); g.box(x, -21, -8, x + RUN, -4.85, -.5, k.stone, M); k.wall_at(x + RUN, -21, -8, x + STEP_, far_, -.45, M); k.wall_at(x, -21, -8, x + RUN, -4.85, -.45, M)
        if i: g.box(x, 4.85, -8, x + RUN, 9, -.5, k.stone, M); k.wall_at(x, 4.85, -8, x + RUN, 9, -.45, M)
        kit.FLIGHTS[-1] = (*kit.FLIGHTS[-1][:3], 9.0); k.floor_at('stone', x + RUN, -4.85, x + STEP_, 4.85, 0, M)
        for e in (-1, 1): # beside the steps, between two houses
            if (i, e) == (0, 1): continue
            y0, y1 = sorted((e * 4.85, e * 9)); g.box(x, y0, -RISE, x + RUN, y1, 3.0, k.wall[(i + (e > 0)) % 4], M); k.wall_at(x, y0, -RISE, x + RUN, y1, 12, M); [g.tube([(x + a, e * 4.7, -1), (x + a, e * 4.7, 9)], R, k.pipe[j % 3], M, 9, 1.8, k.iron) for j, (a, R) in enumerate(((.5, .16), (1.1, .1), (2.1, .2)))]
            h = under(x + 8, e * 20) - z - RISE + .8; g.box(x, min(e * 20.4, e * 21), -1, x + STEP_, max(e * 20.4, e * 21), max(.4, h), k.stone, M); k.wall_at(x + (3.6 if (i, e) == (1, 1) else 0), min(e * 20.4, e * 21), -1, x + STEP_, max(e * 20.4, e * 21), max(3, h), M)
        k.lampost(g, x + 8, (-4.9 if i % 2 else 4.9), M @ (I if i % 2 else Matrix.Translation((2 * (x + 8), 0, 0)) @ Matrix.Rotation(PI, 4, 'Z') @ Matrix.Translation((0, -9.8, 0))), 5.2, 1.5)
        k.spot('haunt', x + 6, 3.2 if i % 2 else -3.2, 0, PI if i % 2 else 0, M); g.done()
        for e in (-1, 1):
            if (i, e) == (0, 1): k.fence(g_ := Part('rail'), [(x + RUN, 4.7, 0), (x + STEP_, 4.7, 0)], k.rust, M); g_.done(); continue
            if i == 5: continue # the square before the gate
            n = i * 2 + (e > 0); kit.GROUP = 'house_%d' % n; at = M @ (place(x + RUN, -4.85, 0, 0) if e < 0 else place(x + STEP_, 4.85, 0, PI)); f = (3, 2, 4, 3, 3, 4, 2, 3, 3, 4)[n]
            k.house(at, 4, 3.3, f, 10, 70 + n, shops=(('counter', names[n]), ('shut', None), ('door', None)) if n % 2 else (('door', None), ('counter', names[n]), ('counter', names[(n + 5) % 10])), canopy={2: 'THE GARDEN', 5: 'BATHS', 8: 'ROOMS'}.get(n), lit=.55, pods=.3, cages=.3, name='house_%d' % n, sides=(1, 1))
    kit.GROUP = 'wires'; w = Part('wires')
    for i in range(16): x = r.uniform(2, 78); z = x / 12; w.wire((x, 5, z + r.uniform(7, 11)), (x + r.uniform(-5, 5), -5, z + r.uniform(7, 11)), k.dark, .6, .022)
    w.done(); k.floor_at('stone', 82.8, -20, 87, 20, 8, I)
    kit.GROUP = 'terrace_5'; g = Part('square'); g.box(82.8, -20, 7.5, 87.2, -4.85, 8, k.paving); g.box(82.8, 4.85, 7.5, 87.2, 20, 8, k.paving); g.done()


# The stone round the gallery is there even where no light falls: a hole in it would show what is under the island.
SOLID = ('gate_dark', 'gate_wall', 'gate_cliff', 'gate_rib')

A = lambda *b: list(b)
PIECES = {
    'darwins_street': SimpleNamespace(KEEP=SOLID, build=street, OPEN=[[(1, -20.6), (19, -20.6), (19, 4.9), (1, 4.9)], [(19, -20.6), (88, -20.6), (88, 20.6), (19, 20.6)]], AIRS=A(((0, -10, 0), (90, 10, 22)))),
    'darwins_garden': SimpleNamespace(KEEP=SOLID, build=garden, OPEN=[[(-9.5, -19.4), (9, -19.4), (9, 20.8), (-9.5, 20.8)], [(-2, SILL[0] - .2), (RIFT[1], SILL[0] - .2), (RIFT[1], FAR), (-2, FAR)]], SUNNY=True, AIRS=A(((0, -7, 0), (198, 30, 24))),
        SHAFTS=[((1.0 + FIN + .5 + i * PITCH, FAR - 3.4, 23.4), (1.0 + FIN + 4.6 + i * PITCH, -1.5, -.5), 2.0, 3.4) for i in range(0, BAYS, 2)]),
    'darwins_quarry': SimpleNamespace(KEEP=SOLID, build=quarry, SUNNY=True, AIRS=A(((99, -9, -1), (151, 28, 25))), SHAFTS=[((125.5, 15.7, 44), (125.5, 14.2, -1), 2.4, 5.2)]),
    'darwins_row': SimpleNamespace(KEEP=SOLID, build=row, AIRS=A(((0, -7, 0), (279, 6, 18)))),
    'darwins_sea': SimpleNamespace(KEEP=SOLID, build=sea, OPEN=[[(20, -14.8), (60, -14.8), (60, 16.8), (20, 16.8)]]),
}

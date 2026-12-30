# The other six places on the belt (docs/island_belt_plan.md), as rough as the first four:
#   the lived-in slope  6-17     a few houses on the wall, a terrace before them, washing and room between
#   the rampart         24-31    a dam against the snow, a second path along its crest, nets in the slope above
#   the heat works      84-90    boilers and pipes in a hall cut into the hill: from here the channel gets its warmth
#   the quiet rock      161-168  the street goes through the rock, open to the sea between pillars. The dead, small lights, no shops
#   the warm terraces   184-191  three greenhouses one above the other, water falls from one to the next
#   the slot            280-283  two rows of houses as near to the foot of a tower as they get, two metres of lane between them
# Frames and measures as in belt_places.py. All of them leave the side of the sea to the belt: its parapet, its line, its stops.
from belt_places import *

SLOPE, DAM, WORKS, ROCKS, GLASS_, SLOT = range(6, 18), range(24, 32), range(84, 91), range(161, 169), range(184, 192), range(280, 284)


def by_the_sea(k, s): ways = belt_stops.gaps(s); kit.GROUP = 'belt_%d' % (s.i // 2); cut = sea_side(k, s, None, ways); kit.GROUP = 'line_%d' % (s.i // 4); light_line(k, s, None, cut, ways)


def ends(k, p, s, run, ya, yb, z, rail='fence'):
    """What closes a floor where its place begins and ends."""
    if s.i == run[0]: bank(k, p, s, (s.x0(yb), yb), (s.x0(ya), ya), z, rail)
    if s.i == run[-1]: bank(k, p, s, (s.x1(ya), ya), (s.x1(yb), yb), z, rail)


def boulder(p, v, m, n=4):
    """A block by its eight corners, its faces in small ones: the corners are inside of the next block, and a face whose corners are all
    covered is taken for one nobody sees. In one piece, for the kit tells the outside of a thing by its volume."""
    verts, faces = [], []
    for a, b, c, d in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0), (4, 5, 6, 7)):
        k = len(verts); verts += [v[a].lerp(v[b], i / n).lerp(v[d].lerp(v[c], i / n), j / n) for j in range(n + 1) for i in range(n + 1)]; faces += [(q, q + 1, q + n + 2, q + n + 1) for j in range(n) for q in range(k + j * (n + 1), k + j * (n + 1) + n)]
    p.add(verts, faces, m)


def foot(s, p, z, m): strip(s, p, WALL, WALL + .8, z - 6, z, m)  # under the front of a place, where the hill has been cut away below the street


def stair_on_wall(k, s, p, x, run, top):
    """From the street up along the wall, over the channel. Gives where it arrives."""
    f = flat(s); z0 = level(s, x); y0, y1, e = 2.0, 3.5, x + run; k.steps(p, f @ Vector((x, 2.75, z0)), f @ Vector((e, 2.75, top)), 1.5, k.stone, k.pale); p.prism([(x, z0 - .2), (e, z0 - .2), (e, top - .3), (x + .3, z0)], y0, WALL, k.wall[1], f, axis='y')
    for j in range(1, 8): k.wall_at(x + run * j / 8, y0, z0, x + run * (j + 1) / 8, WALL, z0 + (top - z0) * j / 8 - .45, f)
    p.box(e, y0, z0 - .5, e + 1.8, WALL, top, k.stone, f); k.floor_at('stone', e - .1, y0, e + 1.8, WALL + .4, top, f); k.wall_at(e, y0, z0, e + 1.8, WALL, top - .5, f); k.fence(p, [(x, y0 + .06, z0), (e, y0 + .06, top), (e + 1.74, y0 + .06, top), (e + 1.74, WALL, top)], k.rust, f); return e, e + 1.8


# ---------------------------------------------------------------- the slope

WALK_, DEEP = 5.6, {0: 15.5, 1: 8.6, 2: 15.5}


def slope(k, s):
    i, r = s.i, random.Random(600 + s.i); kind = i % 3; back = 15.5; f = flat(s); z = round((s.at.translation.z + s.rise / 2 + WALK_) * 2) / 2; stairs = i % 3 == 1; street(k, s, None, pipe=not stairs, steam=not stairs); by_the_sea(k, s)
    if stairs: pipe_dives(k, s, s.x0(WALL), 1); pipe_dives(k, s, s.x1(WALL), -1)
    kit.GROUP = 'ground_%d' % i; g = Part('wall'); strip(s, g, WALL, WALL + .8, -5, z - .3, k.wall[(i // 2) % 4]); strip(s, g, WALL - .2, back, z - .35, z, k.floor); floor(k, s, WALL - .1, back, z); k.wall_at(0, WALL, -2, s.long, WALL + 1.5, z - .3, f); hole = stair_on_wall(k, s, g, 6.0, 10.0, z) if stairs else None
    bank(k, g, s, (s.x1(back), back), (s.x0(back), back), z); u, v = s.x0(WALL), s.x1(WALL); [k.fence(g, [(a, WALL - .1, z), (b, WALL - .1, z)], k.rust, f) for a, b in (((u, hole[0]), (hole[1], v)) if hole else ((u, v),))]
    for e, there in ((0, i > SLOPE[0]), (1, i < SLOPE[-1])): # the next one lies a little higher or lower
        if not there: a, b = ((s.x0(back), back), (s.x0(WALL), WALL)) if e == 0 else ((s.x1(WALL), WALL), (s.x1(back), back)); bank(k, g, s, a, b, z)
    for x in (4.0, 20.0): k.bulb(g, 0, 3.0, s.put(x, WALL, 0, PI), watts=260) if not (stairs and x < 18) else None
    g.done()
    if kind == 0: kit.GROUP = 'up_%d' % i; k.house(f @ place(20.4, 8.0, z, PI), 5, 3.3, r.choice((1, 2, 3)), 7.4, 640 + i, arcade=3.0, ground=3.7, shops=(('counter', r.choice(NAMES)), ('door', None), ('shut', None)), lit=.55, pods=.3, cages=.35, name='up', room=1.8)
    elif kind == 2: kit.GROUP = 'up_%d' % i; p = Part('hive'); n = 4; k.hive(p, f @ place(18.0, back - .3, z, PI), n, 2, 660 + i, deep=2.6, walk=.9); p.done()
    if kind == 2: kit.GROUP = 'stall_%d' % i; booth(k, s.put(9.0, -2.75), r, ('TEA', 'BROTH', 'PATCHES', 'BATTERIES')[i // 3 % 4])
    kind and k.hum_at('canvas', 11.0, 8.4, z + 2, 1.5 + .1 * kind, f); c = Part('yard'); r.random() < .8 and k.clutter(c, 21.5, 12.0, f @ Matrix.Translation((0, 0, z)), r, 5, .8)
    if kind: # washing, and somebody on a bench over the street
        for y in (7.6, 9.4): c.wire((1.5, y, z + 2.9), (22.0, y, z + 2.9), k.dark, .35, .015, f); [c.box(x, y - .02, z + 1.55, x + 1.0, y + .02, z + 2.65, r.choice(k.cloth), f) for x in (4.0, 6.2, 9.4, 12.6, 14.4, 17.8) if r.random() < .6]
        [c.bar((x, 6.9, z), (x, 6.9, z + 3.0), .1, k.iron, f) for x in (1.5, 22.0)]; c.box(8.5 if not stairs else 1.2, 5.9, z, 11.0 if not stairs else 3.7, 6.4, z + .45, k.wood, f); k.spot('seat', 9.6 if not stairs else 2.4, 6.15, z + .45, PI, f)
    k.spot('haunt', 13.0 if not stairs else 20.5, 6.4, z, PI, f); k.lampost(c, 0, 0, f @ place(22.6, 5.6, z, 0), 4.4, 1.2); c.done()


# ---------------------------------------------------------------- the rampart

CREST, TOP_, TROUGH, BEHIND_ = (7.4, 10.6), 8.6, 3.0, 19.0


def rampart(k, s):
    i, r = s.i, random.Random(240 + s.i); f = flat(s); base = s.at.translation.z + s.rise / 2; z = base + TOP_; stairs = i in (25, 30); ice = line_of(LINE['place'][i]); street(k, s, None, pipe=not stairs, steam=not stairs); by_the_sea(k, s)
    if stairs: pipe_dives(k, s, s.x0(WALL), 1); pipe_dives(k, s, s.x1(WALL), -1)
    kit.GROUP = 'dam_%d' % i; g = Part('dam'); y0, y1 = CREST
    # leaning walls to the street and to the snow, ribs on the one people see
    for ya, za, yb, zb, m in ((WALL, base - 1, y0, z, k.wall[0]), (y1 + 3.0, base + TROUGH - .5, y1, z, k.stone)):
        q = [(s.x0(ya), ya, za), (s.x1(ya), ya, za), (s.x1(yb), yb, zb), (s.x0(yb), yb, zb)]; g.add([f @ Vector(v) for v in q], [(0, 1, 2, 3)], m)
    foot(s, g, base - .9, k.stone)
    for x in (2.0, 6.0, 10.0, 14.0, 18.0, 22.0):
        if not (stairs and 3 < x < 22.5): g.prism([(WALL - .1, base - .5), (WALL + 1.2, base - .5), (y0 + .3, z - .5), (y0 - .5, z - .5)], x - .35, x + .35, k.heavy, f)
    strip(s, g, y0 - .2, y1 + .2, z - .5, z, k.paving); floor(k, s, y0 - .2, y1 + .1, z); [k.wall_at(0, WALL + j * .7, base - 1, s.long, y1 + 1, base + (j + 1) * TOP_ / 4 - .5, f) for j in range(4)]
    snow = plaster('snow', (.62, .67, .70), (.45, .52, .57), rust=0, grime=.1) if not hasattr(k, 'snow') else k.snow; k.snow = snow; r0 = [base + TROUGH + r.uniform(.6, 2.6) for _ in range(4)]
    for j in range(6): a, b = 4.0 * j, 4.0 * j + 4.1; h = base + TROUGH + r.uniform(.8, 2.4); g.add([f @ Vector(v) for v in ((a, y1 + .5, h), (b, y1 + .5, h + .2), (b, BEHIND_ + .2, h + 2.8), (a, BEHIND_ + .2, h + 2.4))], [(0, 1, 2, 3)], snow)
    k.wall_at(0, y1 + .3, base, s.long, BEHIND_, base + TROUGH + 1.6, f); bank(k, g, s, (s.x1(BEHIND_), BEHIND_), (s.x0(BEHIND_), BEHIND_), base + TROUGH + 2); ends(k, g, s, DAM, WALL + .9, BEHIND_, base + TROUGH, None)
    if i == DAM[0]: bank(k, g, s, (s.x0(y1), y1), (s.x0(y0), y0), z)
    if i == DAM[-1]: bank(k, g, s, (s.x1(y0), y0), (s.x1(y1), y1), z)
    hole = None
    if stairs: e, h = stair_on_wall(k, s, g, 4.0, 15.4, z); hole = (e + .1, h - .1); g.box(e, 3.4, z - .4, h, y0, z, k.stone, f); k.floor_at('stone', e, 3.4, h, y0, z, f); [k.fence(g, [(x, WALL, z), (x, y0 - .1, z)], k.rust, f) for x in (e + .05, h - .05)]
    for y, gap in ((y0 - .1, hole), (y1 + .05, None)): [k.fence(g, [(a, y, z), (b, y, z)], k.rust, f) for a, b in (((s.x0(y), gap[0]), (gap[1], s.x1(y))) if gap else ((s.x0(y), s.x1(y)),))]
    g.box(11.0, y1 - .7, z, 13.4, y1 - .2, z + .45, k.stone, f); k.spot('seat', 12.0, y1 - .45, z + .45, PI, f); k.spot('haunt', 6.0, y0 + .6, z, PI, f); k.lampost(g, 0, 0, f @ place(3.0, y1 - .3, z, PI), 4.6, 1.4)
    for x in (4.0, 12.0, 20.0): k.bulb(g, 0, 3.0, s.put(x, WALL - .1, 0, PI), watts=240) if not (stairs and x < 21) else None
    i in (24, 27, 30) and k.hum_at('nets', 12.0, y1 + 9.0, z + 5, .95 + .04 * (i - 27), f); g.done(); kit.GROUP = 'line_dam_%d' % (i // 2); p = Part('line'); strip(s, p, y0 - .32, y0 - .22, z - .32, z - .1, ice); p.done()
    # what keeps the snow up there: rows of nets, as the slope goes
    kit.GROUP = 'far_nets_%d' % (i // 2); p = Part('nets')
    for y in (27.0, 36.0, 46.0) if i not in (24, 25) else (): # a tube and the metro pass over those two
        t = [(x, land(s, x, y)) for x in (1.0, 7.0, 13.0, 19.0)]
        for (x, h), (x2, h2) in zip(t, t[1:]): p.bar((x, y, h - 1), (x, y - 1.0, h + 3.4), .2, k.rust, f); p.bar((x, y + 3.2, h + 1.0), (x, y - .8, h + 2.8), .1, k.iron, f); [p.bar((x, y - 1.0 * q, h + 3.4 * q), (x2, y - 1.0 * q, h2 + 3.4 * q), .09, k.iron, f) for q in (.3, .6, 1.0)]; [p.bar((x + (x2 - x) * q, y, h + (h2 - h) * q), (x + (x2 - x) * q, y - 1.0, h + (h2 - h) * q + 3.4), .05, k.iron, f) for q in (.2, .4, .6, .8)]
    p.done()


# ---------------------------------------------------------------- the heat works

FAR_WALL = 17.0


def heat(k, s):
    i, r = s.i, random.Random(840 + s.i); f = flat(s); base = s.at.translation.z + s.rise / 2; hot = line_of(LINE['place'][i]); street(k, s, None, pipe=False); by_the_sea(k, s); kit.GROUP = 'works_%d' % i; g = Part('works'); L = lambda x: level(s, x)
    if i == WORKS[0]: pipe_dives(k, s, s.x0(WALL), 1)
    if i == WORKS[-1]: pipe_dives(k, s, s.x1(WALL), -1)
    s.slab(g, WALL - .2, FAR_WALL, -.5, 0, k.floor); foot(s, g, base - .3, k.stone); floor(k, s, WALL - .1, FAR_WALL, 0, tilted=True); bank(k, g, s, (s.x1(FAR_WALL), FAR_WALL), (s.x0(FAR_WALL), FAR_WALL), (L(24), L(0))); ends(k, g, s, WORKS, WALL + .9, FAR_WALL, base)
    for x in (4.0, 12.0, 20.0): g.box(x - 1.3, IN_ + .1, -.06, x + 1.3, WALL - .2, .03, k.pale, s.at @ Matrix.Translation((0, 0, s.z(x))))
    # the mains, from one end to the other, on frames
    for y, z, R, m in ((14.4, 2.3, 1.45, k.pipe[1]), (14.6, 5.6, 1.1, k.pipe[0]), (11.2, 6.9, .7, k.pipe[1]), (9.0, 7.3, .35, k.pipe[2])): g.tube([(s.x0(y), y, L(s.x0(y)) + z), (s.x1(y), y, L(s.x1(y)) + z)], R, m, f, 14, 3.0, k.iron)
    k.wall_at(0, 12.9, base - .5, s.long, FAR_WALL, base + 4.2, f)
    for x in (1.2, 12.0): g.box(x - .2, 8.4, L(x), x + .2, 8.8, L(x) + 7.9, k.iron, f); g.box(x - .2, 8.4, L(x) + 6.0, x + .2, 16.6, L(x) + 6.3, k.iron, f); k.wall_at(x - .25, 8.3, L(x), x + .25, 8.9, L(x) + 6, f)
    # a boiler to a stretch, its door glows
    x = 6.6 + (i % 2) * 9.0; z = L(x); g.tube([(x, 10.0, z), (x, 10.0, z + 7.6)], 2.1, k.wall[3] if i % 2 else k.pipe[0], f, 18, 1.9, k.iron); g.tube([(x, 10.0, z + 7.6), (x, 10.0, z + 8.6)], 1.3, k.iron, f, 14); k.wall_at(x - 2.0, 8.0, z - .2, x + 2.0, 12.0, z + 8, f); g.box(x - .75, 7.72, z + .8, x + .75, 8.1, z + 2.3, k.iron, f); g.box(x - .55, 7.68, z + 1.0, x + .55, 7.74, z + 2.1, hot, f); k.lamp_at('door', f @ Matrix.Translation((x, 7.0, z + 1.7)), 700, (1.0, .42, .12), .3); g.tube([(x, 8.0, z + 3.4), (x, 6.4, z + 3.4), (x, 6.4, z + .1), (x, 4.0, z + .1)], .3, k.pipe[1], f, 9)
    k.spot('haunt', x + 1.0, 6.6, z, 0, f); k.steam_at(x + 2.6, 4.0, z, 1.6, 4.5, 1, f); k.wall_at(x - .35, 6.0, z, x + .35, 8.0, z + 3.7, f); k.hum_at('boiler', x, 9.0, z + 2, .9 + .07 * (i % 4), f); i % 2 and k.hum_at('steam', x + 2.6, 4.0, z + 1, .92 + .05 * (i % 5), f); i % 3 == 0 and k.hum_at('pump', 2.0, 13.0, z + 2, .7, f)
    # the roof on trusses, half of it gone; from the hill to over the street
    kit.GROUP = 'works_roof_%d' % i; p = Part('roof'); up = lambda x, y, d=0.0: f @ Vector((x, y, L(x) + 13.6 - (FAR_WALL - y) * .2 + d))
    for x in (1.2, 9.2, 17.2): p.bar(up(x, FAR_WALL), up(x, -4.2), .35, k.rust); p.bar(up(x, FAR_WALL, -2.0), up(x, 1.0, -1.2), .22, k.rust); [p.bar(up(x, y), up(x, y - 2.4, -1.6), .14, k.rust) for y in (16.0, 12.4, 8.8, 5.2)]; p.box(x - .2, 4.95, L(x), x + .2, 5.35, L(x) + 11.2, k.rust, f); k.wall_at(x - .2, 4.95, L(x), x + .2, 5.35, L(x) + 11, f)
    for j in range(6):
        for y in (16.6, 12.4, 8.2, 4.0, -.2):
            if r.random() < .55: a = 4.0 * j; p.add([up(a, y, .2), up(a + 4, y, .2), up(a + 4, y - 4.2, .2), up(a, y - 4.2, .2)], [(0, 1, 2, 3)], r.choice(k.tin))
    for x in (6.0, 18.0): p.box(x - .5, .2, L(x) + 7.2, x + .5, .6, L(x) + 7.4, k.lamp, f); k.lamp_at('street', f @ Matrix.Translation((x, .4, L(x) + 7.1)), 2600, (1.0, .68, .36), .3)
    p.done(); g.done()
    if i in (85, 87, 89): # one sees from afar where the warmth comes from
        kit.GROUP = 'line_stack_%d' % i; p = Part('stack'); x, y = 21.0, 21.5; h = land(s, x, y); p.tube([(x, y, h - 2), (x, y, h + 14), (x, y, base + 46)], 1.5, k.wall[3], f, 12, 7.0, k.iron); [p.tube([(x, y, base + q), (x, y, base + q + .5)], 1.65, hot, f, 12) for q in (32.0, 38.0, 45.0)]; k.wall_at(x - 1.5, y - 1.5, h - 2, x + 1.5, y + 1.5, base + 46, f); p.done(); k.steam_at(x, y, base + 46, 6.0, 18.0, 1, f)


# ---------------------------------------------------------------- the quiet rock

def quiet(k, s):
    i, r = s.i, random.Random(1610 + s.i); f = flat(s); L = lambda x: level(s, x); stone = k.__dict__.setdefault('tomb', None) or rock('tomb', (.050, .056, .058), frost=.12, moss=.10); k.tomb = stone; ember = k.__dict__.setdefault('ember', None) or glow('ember', (1.0, .50, .16), 7.0, uneven=0); k.ember = ember
    street(k, s, None, pipe=False); by_the_sea(k, s); kit.GROUP = 'rock_%d' % i; g = Part('rock')
    if i == ROCKS[0]: pipe_dives(k, s, s.x0(WALL), 1)
    if i == ROCKS[-1]: pipe_dives(k, s, s.x1(WALL), -1)
    # overhead the hill as it is, in broken blocks; the wall towards it goes up into that
    n = 6; high = [max(land(s, 4.0 * j + q, y) for q in (0, 2, 4) for y in (4.0, 8.0)) for j in range(n)]
    for j in range(n):
        a, b = s.x0(6.0) + (s.x1(6.0) - s.x0(6.0)) * j / n, s.x0(6.0) + (s.x1(6.0) - s.x0(6.0)) * (j + 1) / n; top = max(high[j] + .6, L(a) + 7.4 + r.uniform(0, 2.2)); lip = -4.3 + r.uniform(0, .9); c0 = L((a + b) / 2) + 4.5 + r.uniform(-.25, .35)
        u, w = (lambda y, t: s.x0(y) + (s.x1(y) - s.x0(y)) * t / n - .1), (lambda y, t: s.x0(y) + (s.x1(y) - s.x0(y)) * t / n + .1); e = j + 1
        v = [f @ Vector(q) for q in ((u(-4, j), lip, c0 + .5), (w(-4, e), lip + .2, c0 + .3), (w(6, e), 6.0, c0), (u(6, j), 6.0, c0), (u(-3, j), lip + 1.4, top - 1.2), (w(-3, e), lip + 1.7, top - 1.6), (w(9, e), 9.6, top), (u(9, j), 9.6, top))]
        boulder(g, v, stone); k.wall_at(a, lip + .4, c0 + .6, b, 9.6, top - .5, f)
        g.box(a - .1, WALL, L(a) - 4, b + .1, WALL + 1.6, c0 + .6, stone, f); k.wall_at(a, WALL, L(a) - 1, b, WALL + 1.6, c0 + .5, f)
    for x in (3.0, 11.0, 19.0): z = L(x); g.prism([(x - .9, -4.45), (x + .9, -4.45), (x + .6, -3.35), (x - .7, -3.35)], z - .4, z + 5.3, stone, f, axis='z'); k.wall_at(x - .9, -4.45, z, x + .9, -3.35, z + 5, f)
    # the dead: a square hole each, behind some of them a light
    for x in [.8 + .62 * q for q in range(36)]:
        for h in (.9, 1.5, 2.1, 2.7, 3.3): z = L(x) + h; on = r.random(); g.box(x, WALL - .03, z, x + .44, WALL + .01, z + .42, k.dark, f); on < .30 and g.box(x + .16, WALL - .07, z + .06, x + .27, WALL - .03, z + .06 + r.uniform(.07, .16), ember, f)
    for x in (4.0, 12.0, 20.0): k.lamp_at('door', f @ Matrix.Translation((x, WALL - .9, L(x) + 2.0)), 95, (1.0, .52, .20), .5)
    g.box(8.2, IN_ + .05, L(9), 11.6, IN_ + .6, L(9) + .45, k.stone, f); k.wall_at(8.2, IN_ + .05, L(9), 11.6, IN_ + .6, L(9) + .45, f); k.spot('seat', 9.0, IN_ + .33, L(9) + .45, PI, f); i % 2 and k.spot('haunt', 15.4, 2.3, L(15), 0, f); i % 2 and k.hum_at('drip', 9.0, 1.0, L(9) + 4, .9 + .05 * (i % 4), f); i == 164 and k.hum_at('rest', 20.0, 3.0, L(20) + 2, 1.0, f); g.done()


# ---------------------------------------------------------------- the warm terraces

def tier(n): return 5.6 + 8.6 * n, 4.4 + 8.0 * n


def terraces(k, s):
    i, r = s.i, random.Random(1840 + s.i); f = flat(s); base = round((s.at.translation.z + s.rise / 2) * 2) / 2; stairs = i in (186, 191); green = line_of(LINE['place'][i]); street(k, s, None, pipe=not stairs, steam=not stairs); by_the_sea(k, s)
    if stairs: pipe_dives(k, s, s.x0(WALL), 1); pipe_dives(k, s, s.x1(WALL), -1)
    if i in (185, 188): kit.GROUP = 'stall_%d' % i; booth(k, s.put(9.0, -2.75), r, 'GREENS' if i == 185 else 'SOUP')
    leaf = k.__dict__.setdefault('leaf', None) or paint('leaf', (.045, .150, .035), rust=0, rough=.8, metal=0); k.leaf = leaf; pane_ = k.__dict__.setdefault('hothouse', None) or lantern('hothouse', (.24, 1.0, .30), .46); k.hothouse = pane_; grow = k.__dict__.setdefault('grow', None) or glow('grow', (.80, 1.0, .72), 6.0, uneven=0); k.grow = grow
    for n in range(3):
        kit.GROUP = 'glass_%d_%d' % (i, n); g = Part('terrace'); y, h = tier(n); z = base + h; y1 = y + 8.6; n == 0 and i % 2 == 0 and k.hum_at('glasshouse', 12.0, 10.0, base + tier(0)[1] + 1, .94 + .04 * (i % 4), f); n == 0 and k.hum_at('fall', 23.3, 5.0, base + 2, .95 + .05 * (i % 3), f); n == 0 and foot(s, g, base - 1.4, k.stone); lower = base - 1 if n == 0 else base + tier(n - 1)[1]; front = WALL if n == 0 else y; strip(s, g, front, front + .8, lower - .5, z - .3, k.wall[(i // 3 + n) % 4]); strip(s, g, front - .15, y1, z - .4, z, k.floor); k.wall_at(0, front, lower - .5, s.long, front + 1.2, z - .3, f); floor(k, s, front - .1, y1, z) if n == 0 else k.wall_at(0, front, z - .6, s.long, y1, z, f)
        ends(k, g, s, GLASS_, front + .1, y1, z); hole = stair_on_wall(k, s, g, 5.0, 8.4, z) if stairs and n == 0 else None; u, v = s.x0(front), s.x1(front); [k.fence(g, [(a, front - .06, z), (b, front - .06, z)], k.rust, f) for a, b in (((u, hole[0]), (hole[1], v)) if hole else ((u, v),))]
        if n == 2: bank(k, g, s, (s.x1(y1), y1), (s.x0(y1), y1), z)
        # the house of glass: a low wall, hoops, a skin that shines, and what grows in it under lamps
        a, b, ya, yb = 1.6, 22.4, front + 3.3, y1 - .7; ridge = (ya + yb) / 2; sec = [(ya, z + .7), (ya, z + 2.5), (ridge, z + 3.9), (yb, z + 2.5), (yb, z + .7)]; a = max(a, s.x0(ya) + .3, s.x0(yb) + .3); b = min(b, s.x1(ya) - .3, s.x1(yb) - .3)
        g.box(a, ya, z, b, yb, z + .7, k.stone, f, skip='u'); k.wall_at(a, ya, z, b, yb, z + 3, f); q = int((b - a) / 2.6)
        for j in range(q + 1): x = a + (b - a) * j / q; [g.bar((x, *p0), (x, *p1), .09, k.iron, f) for p0, p1 in zip(sec, sec[1:])]
        for j in range(q):
            x0, x1 = a + (b - a) * j / q, a + (b - a) * (j + 1) / q
            for m, (p0, p1) in enumerate(zip(sec, sec[1:])):
                if r.random() < (.86 if m else .62): g.add([f @ Vector(c) for c in ((x0 + .06, *p0), (x1 - .06, *p0), (x1 - .06, *p1), (x0 + .06, *p1))], [(0, 1, 2, 3)], pane_ if r.random() < .72 else k.glass)
            [g.box(x0 + .2, yy, z + .5, x1 - .2, yy + .9, z + 1.0 + r.uniform(.1, .9), leaf, f) for yy in (ya + .5, ridge, yb - 1.5)]
        g.box(a + .5, ridge - .06, z + 3.3, b - .5, ridge + .06, z + 3.42, grow, f)
        # water from the terrace above, over the wall
        for x in (.6, 23.3) if i % 2 else (23.3,): g.box(x - .35, front - .16, lower if n else L_(s, x) - .2, x + .35, front - .08, z - .1, k.fall, f); g.box(x - .5, front - .3, z - .12, x + .5, front + 2, z + .03, k.water, f); n == 0 and k.steam_at(x, front - .5, L_(s, x), 1.6, 2.4, 0, f)
        k.lamp_at('door', f @ Matrix.Translation(((a + b) / 2, front + 1.2, z + 2.4)), 260, (.72, 1.0, .62), .6)
        if n == 0: k.spot('haunt', 10.0, front + 1.2, z, PI if i % 2 else 0, f); k.spot('haunt', 21.6, front + 1.0, z, PI, f); g.box(16.4, front + .3, z, 18.8, front + .8, z + .45, k.wood, f); k.spot('seat', 17.6, front + .55, z + .45, PI, f)
        g.done()
    kit.GROUP = 'line_glass_%d' % (i // 2); p = Part('line'); [strip(s, p, (WALL if n == 0 else tier(n)[0]) - .12, (WALL if n == 0 else tier(n)[0]) - .02, base + tier(n)[1] - .3, base + tier(n)[1] - .12, line_of(LINE['place'][i], True)) for n in range(3)]; p.done()


def L_(s, x): return level(s, x)


# ---------------------------------------------------------------- the slot

ROW1, LANE_, ROW2 = (4.9, 9.3), (9.3, 11.9), (11.9, 14.9)
# Two corners of the tower come down to the lane: there the houses are shallower, and the tower is the other wall. From where on a second row fits.
CORNER, FROM = {281: 7.6, 283: 7.6}, {281: 14.0, 283: 99.0}


def slot(k, s):
    i, r = s.i, random.Random(2800 + s.i); f = flat(s); L = lambda x: level(s, x); violet = line_of(LINE['place'][i]); street(k, s, None, pipe=False); by_the_sea(k, s); kit.GROUP = 'slot_%d' % i; g = Part('ground'); back = ROW2[1] + .3
    if i == SLOT[0]: pipe_dives(k, s, s.x0(WALL), 1)
    if i == SLOT[-1]: pipe_dives(k, s, s.x1(WALL), -1)
    s.slab(g, WALL - .2, back, -.5, 0, k.floor); foot(s, g, s.at.translation.z + s.rise / 2 - .3, k.stone); floor(k, s, WALL - .1, back, 0, tilted=True); g.box(0, IN_ + .1, -.05, 24, WALL - .1, .02, k.iron, s.at @ Matrix.Translation((0, 0, s.z(12)))); bank(k, g, s, (s.x1(back), back), (s.x0(back), back), (L(24), L(0)), None); ends(k, g, s, SLOT, WALL + .9, back, s.at.translation.z + s.rise / 2); rear = CORNER.get(i, ROW1[1]); lane = (rear + 1.1 if i in CORNER else (LANE_[0] + LANE_[1]) / 2)
    # the first row: open to the street below, its back to the lane. A gap one can get through at either end of it
    a = max(s.x0(ROW1[0]), s.x0(ROW2[1])) + 1.7; b = min(s.x1(ROW1[0]), s.x1(ROW2[1])) - .3; b = min(b, 17.6) if i == 280 else b; W = b - a; n = max(3, int(W / 3.0)); w = W / n; floors = r.choice((3, 4, 5)); m = (a + b) / 2; z = L(m); kit.GROUP = 'row_%d' % i
    k.house(f @ place(b, ROW1[0], z, PI), n, w, floors, rear - ROW1[0], 2820 + i, arcade=1.4 if i in CORNER else 3.1, ground=3.5, high=2.7, shops=(('door', None), ('shut', None), ('door', None)) if i in CORNER else tuple(('counter', q) if j % 2 == i % 2 else ('shut', None) for j, q in enumerate(r.sample(NAMES, 4))), canopy=('NO SLEEP', 'LATE', 'THE SLOT', 'NOODLES')[i % 4], lit=.75, pods=.4, cages=.3, name='row', back=i not in CORNER, room=.95)
    kit.GROUP = 'hive_%d' % i; p = Part('hive'); c = int((b - max(a, FROM.get(i, a))) / 2.9)
    if c > 0: k.hive(p, f @ place(b - .2, back - .2, z, PI), c, 5, 2840 + i, deep=2.3, high=2.5, walk=.6)
    # what hangs between them, and signs over the street
    for q in range(5): x = r.uniform(a + 1, b - 1); h = z + r.uniform(5, 12); p.wire((x, rear, h), (x + r.uniform(-2, 2), ROW2[0] + .6, h + r.uniform(-1, 1)), k.dark, .3, .02, f)
    for x in (a + 2.0, m, b - 2.0): lamp(k, p, f @ Matrix.Translation((x, lane, z + 2.9))); k.lamp_at('door', f @ Matrix.Translation((x, lane, z + 2.7)), 150, (1.0, .62, .30), .2)
    u = f @ place(b, ROW1[0], z, PI); k.sign(p, 1.6, 5.0, 5.4, u, 'ROOMS' if i % 2 else 'BEDS', k.sign_red, out_=1.4); k.sign(p, W - 2.2, 4.6, 6.4, u, 'KARAOKE' if i % 2 else 'NOODLES', violet, out_=1.2); p.done()
    for x, y, yaw in ((a - .8, 7.0, 0), (m + 2, lane, 0), (b - 3, 2.2, 0), (a + 3, 2.0, PI)): k.spot('haunt', x, y, L(x), yaw, f)
    k.hum_at('neon', m, 3.4, z + 5, .96 + .04 * (i % 3), f); k.hum_at('vent', m, lane, z + 5, .8 + .1 * (i % 3), f); c = Part('wires'); [string(k, c, (x, ROW1[0] - .3, L(x) + 5.6), (x + 3, OUT_, L(x) + 5.4), f, 5, .5) for x in (a + 2, m + 2)]; [c.box(x - .06, OUT_ - .3, L(x), x + .06, OUT_ - .18, L(x) + 5.5, k.iron, f) for x in (a + 5, m + 5)]; c.done(); g.done()


MORE = {**{i: slope for i in SLOPE}, **{i: rampart for i in DAM}, **{i: heat for i in WORKS}, **{i: quiet for i in ROCKS}, **{i: terraces for i in GLASS_}, **{i: slot for i in SLOT}}
FAR_BACK = {slope: 15.5, rampart: BEHIND_, heat: FAR_WALL, quiet: 6.6, terraces: tier(2)[0] + 8.6, slot: ROW2[1] + .3}


def ahead_of(s): return holes(s, WALL, FAR_BACK[MORE[s.i]] + .45) if s.i in MORE else []

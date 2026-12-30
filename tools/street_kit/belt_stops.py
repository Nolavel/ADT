# Where the carriages of the belt come down (belt_lane.py): an island between the two lanes, a bridge to it, and over either side of it
# the name of the next stop there. The clockwise ones are pale and stop on the side of the sea, those back are blue and stop on the side
# of the street. The roofs, benches, boards and gates are world/ways/dock.gd, back to back, and it says where they have to be.
# In the frame of an island: X the way the clockwise carriage goes, Y towards it, out to the sea, Z up; the origin is on the floor.
from belt import *

LANE = json.load(open(HERE + '/belt_lane.json')); AT = {d['stretch']: d for d in LANE['stops']}; ORDER = [d['title'] for d in LANE['stops']]
LONG, EDGE, HALF_APART = 9.8, 2.88, 4.5
# The bridge, and the doors of the carriages, by X.
BRIDGE, DOORS = (-9.6, -6.8), (3.7, -.95)


def frame(s, d): h = d['ahead']; return Matrix.Translation((d['middle'][0] - s.origin[0], -(d['middle'][1] - s.origin[2]), d['level'] - s.origin[1])) @ Matrix.Rotation(math.atan2(-h[1], h[0]), 4, 'Z')


def gaps(s):
    """Where the parapet of a stretch is open for the bridge to its stop, from and to."""
    if s.i not in AT: return []
    f = s.at.inverted() @ frame(s, AT[s.i]); y = -(AT[s.i]['inner'] + HALF_APART + OUT_); return [tuple(sorted((f @ Vector((x, y, 0))).x for x in BRIDGE))]


def stop(k, s):
    d = AT[s.i]; f = frame(s, d); m = line_of(LINE['place'][s.i]); in_house = d['inner'] > 10; p = Part('stop'); kit.GROUP = 'stop_%d' % s.i; street = -(d['inner'] + HALF_APART - (15.0 if in_house else -OUT_ + .42)); a, b = BRIDGE
    ways = [k.paint_ways] if hasattr(k, 'paint_ways') else [k.__dict__.setdefault('paint_ways', (glow('way_clockwise', (1.0, .78, .48), 2.2, uneven=0), glow('way_back', (.10, .42, 1.0), 2.6, uneven=0)))]; pale, blue = ways[0]
    p.box(-LONG, -EDGE, -.45, LONG, EDGE, .015, k.floor, f); k.floor_at('stone', -LONG, -EDGE, LONG, EDGE, .015, f); p.box(a, street - .1, -.4, b, -EDGE + .05, .012, k.iron, f); k.floor_at('stone', a, street - .7, b, -EDGE + .1, .015, f); p.box(a, street - .6, -.3, b, street + .02, .018, k.pale, f)
    for e, way in ((1, pale), (-1, blue)): p.box(-LONG, e * (EDGE - .3), .015, LONG, e * (EDGE - .16), .022, k.yellow, f); p.box(-LONG, min(e * EDGE, e * (EDGE + .015)), -.32, LONG, max(e * EDGE, e * (EDGE + .015)), -.1, way, f)
    under = lambda x, y: (lambda q: kit.ground(s.origin[0] + q.x, s.origin[2] - q.y) - d['level'])(f @ Vector((x, y, 0)))
    for x in (-8.4, -2.8, 2.8, 8.0): # beams from the street, under the nearer berth
        p.box(x - .3, street - .5, -1.9, x + .3, EDGE - .5, -1.3, k.rust, f); p.box(x - .25, -EDGE + .4, -1.3, x + .25, EDGE - .4, -.45, k.rust, f)
        for y in (-1.6, 1.6):
            if under(x, y) > -14: p.box(x - .35, y - .35, under(x, y) - 1.5, x + .35, y + .35, -1.8, k.heavy, f)
        if under(x, 0) <= -14: p.bar((x, EDGE - .8, -1.8), (x, street - .3, -7.5), .4, k.rust, f)
    for e in (1, -1): # railings along both edges, but for the doors and the bridge
        u = -LONG if e > 0 else b
        for door in sorted(e * q for q in DOORS) + [None]: v = LONG if door is None else door - .97; k.fence(p, [(u, e * (EDGE - .05), 0), (v, e * (EDGE - .05), 0)], k.rust, f, every=1.4); u = v + 1.94
    k.fence(p, [(LONG - .05, -EDGE + .05, 0), (LONG - .05, EDGE - .05, 0)], k.rust, f); k.fence(p, [(a + .04, street, 0), (a + .04, -EDGE, 0), (-LONG + .05, -EDGE + .1, 0), (-LONG + .05, EDGE - .05, 0)], k.rust, f); k.fence(p, [(b - .04, street, 0), (b - .04, -EDGE + .05, 0)], k.rust, f)
    # the name of the place over the bridge
    y = street - .02
    for x in (a - .18, b + .02): p.box(x, y - .1, -.3, x + .16, y + .1, 3.0, k.iron, f); k.wall_at(x, y - .1, 0, x + .16, y + .1, 3.0, f)
    p.box(a - .3, y - .14, 2.9, b + .3, y + .14, 3.5, k.dark, f); p.box(a - .3, y - .15, 3.5, b + .3, y + .15, 3.58, m, f); q = f @ Matrix.Translation(((a + b) / 2, y, 0)); [k.word(d['title'], q @ place(0, e * .15, 3.03, 0 if e > 0 else PI), .36, k.warm, wide=b - a + .2, deep=.015) for e in (1, -1)]
    # and over the island, on the side of either, where it goes
    n = ORDER.index(d['title']); x = -5.6; p.box(x - .08, -.08, 0, x + .08, .08, 3.95, k.iron, f); k.wall_at(x - .1, -.1, 0, x + .1, .1, 3.9, f)
    for e, way, title, to in ((1, pale, 'CLOCKWISE', ORDER[(n + 1) % len(ORDER)]), (-1, blue, 'BACK', ORDER[n - 1])):
        u, v = sorted((e * .12, e * (EDGE - .1))); p.box(x - .1, u, 2.75, x + .1, v, 3.85, k.dark, f); p.box(x - .13, u, 3.75, x + .13, v, 3.9, way, f)
        for g in (1, -1): q = f @ Matrix.Translation((x + g * .105, (u + v) / 2, 0)) @ Matrix.Rotation(-g * PI / 2, 4, 'Z'); k.word(title, q @ place(0, 0, 3.3), .30, way, wide=2.4, deep=.01); k.word('TO ' + to, q @ place(0, 0, 2.87), .27, k.warm, wide=2.5, deep=.01)
    for e in (1, -1): k.lampost(p, 0, 0, f @ place(8.9, e * 1.2, 0, 0 if e > 0 else PI), 4.6, 1.0)
    p.done()

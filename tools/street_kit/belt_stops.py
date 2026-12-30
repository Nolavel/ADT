# Where the carriage of the belt comes down (belt_lane.py): a platform outside of the parapet, two ways out to it, and the name of the place
# over the one people wait at. The roof, the bench, the board and the gates are world/ways/dock.gd, and it says where they have to be.
# In the frame of a dock: X the way the carriage goes, Y towards it, Z up; the origin is on the floor under the back wall.
from belt import *

LANE = json.load(open(HERE + '/belt_lane.json')); AT = {d['stretch']: d for d in LANE['docks']}
BEHIND, AHEAD, EDGE, NEAR = -7.4, 9.8, 2.86, -.62
# The ways out, and the doors of the carriage, by X.
WAYS, DOORS = ((6.6, 9.4), (-6.6, -4.2)), (3.7, -.95)


def frame(s, d): h = d['ahead']; return Matrix.Translation((d['origin'][0] - s.origin[0], -(d['origin'][1] - s.origin[2]), d['level'] - s.origin[1])) @ Matrix.Rotation(math.atan2(-h[1], h[0]), 4, 'Z')


def gaps(s):
    """Where the parapet of a stretch is open for its stop, from and to."""
    if s.i not in AT: return []
    f = s.at.inverted() @ frame(s, AT[s.i]); return sorted(tuple(sorted((f @ Vector((x, -1.0, 0))).x for x in way)) for way in WAYS)


def stop(k, s):
    d = AT[s.i]; f = frame(s, d); m = line_of(LINE['place'][s.i]); in_house = d['back'] > 9; p = Part('stop'); kit.GROUP = 'stop_%d' % s.i
    p.box(BEHIND, NEAR, -.45, AHEAD, EDGE, .015, k.floor, f); k.floor_at('stone', BEHIND, NEAR - .5, AHEAD, EDGE, .015, f); p.box(BEHIND, EDGE - .5, -.8, AHEAD, EDGE, -.45, k.rust, f); p.box(BEHIND, EDGE - .32, .015, AHEAD, EDGE - .18, .022, k.yellow, f)
    if not in_house: [p.box(a, -1.3, -.3, b, NEAR + .05, .02, k.pale, f) for a, b in WAYS]
    under = lambda x, y: (lambda q: kit.ground(s.origin[0] + q.x, s.origin[2] - q.y) - d['level'])(f @ Vector((x, y, 0)))
    for x in (-6.4, -1.6, 3.2, 8.4):
        p.prism([(NEAR - .2, -.45), (EDGE - .3, -.45), (EDGE - .3, -.7), (NEAR - .2, -5.2)], x, x + .35, k.rust, f)
        if under(x, 1.8) > -9 and not in_house: p.box(x - .2, 1.2, under(x, 1.6) - 1.5, x + .55, 1.95, -.6, k.heavy, f)
    a = BEHIND
    for door in sorted(DOORS) + [None]: b = AHEAD if door is None else door - .97; k.fence(p, [(a, EDGE - .05, 0), (b, EDGE - .05, 0)], k.rust, f, every=1.4); a = b + 1.94
    for x in (BEHIND + .05, AHEAD - .05): k.fence(p, [(x, NEAR if not in_house else NEAR - .4, 0), (x, EDGE - .05, 0)], k.rust, f)
    # its name over the way out where people wait
    a, b = WAYS[0]; y = NEAR - .02
    if in_house: a, b, y = 1.0, 9.0, NEAR - .1
    for x in (a - .18, b + .02): p.box(x, y - .1, -.3, x + .16, y + .1, 3.0, k.iron, f); k.wall_at(x, y - .1, 0, x + .16, y + .1, 3.0, f)
    p.box(a - .3, y - .14, 2.9, b + .3, y + .14, 3.5, k.dark, f); name = d['title']; q = f @ Matrix.Translation(((a + b) / 2, y, 0)); k.word(name, q @ place(0, -.15, 3.03, PI), .36, k.warm, wide=b - a + .2, deep=.015); k.word(name, q @ place(0, .15, 3.03), .36, k.warm, wide=b - a + .2, deep=.015)
    p.box(a - .3, y - .15, 3.5, b + .3, y + .15, 3.58, m, f); k.lampost(p, 0, 0, f @ place(BEHIND + .7, NEAR + .3, 0), 4.6, 1.2); p.done()
    kit.GROUP = 'line_stop_%d' % s.i; p = Part('edge'); p.box(BEHIND, EDGE - .02, -.32, AHEAD, EDGE + .015, -.1, m, f); p.done()

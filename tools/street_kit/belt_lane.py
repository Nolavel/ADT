# Where the carriages of the belt fly and where they come down (docs/island_belt_plan.md): two lanes round the island outside of the street,
# APART from each other. Both have their doors on the right. The clockwise one flies farther out with the hill on its right, the one
# back flies nearer to the street with the sea on its right, so an island lies between the two at every stop: one side of it for either.
# Reads belt_line.json, shelf_line.json, build/heights.f32 and build/towers.json.
#
#   python3 tools/street_kit/belt_lane.py      writes belt_lane.json, which belt_stops.py and tools/way_planner/belt_table.gd read
#
# With numbers behind it (python3 belt_lane.py 95 160) it says for every stretch between them whether there is room for a stop.
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
H = np.fromfile(HERE + 'build/heights.f32', '<f4').reshape(701, 701); TOWERS = json.load(open(HERE + 'build/towers.json')); belt, shelf = (json.load(open(HERE + f)) for f in ('belt_line.json', 'shelf_line.json'))
# As in hover_bus.gd, dock.gd and bus_flyer.gd.
HALF_WIDTH, HALF_LENGTH, FROM_BUS, STEP = 1.45, 5.3, 4.4, .06
GLIDE, OVER, BACK = 2.2, 42.0, 17.0
OVER_STREET, OVER_GROUND, NEAREST, FARTHEST, STEP_LONG = 7.5, 5.5, 14.5, 56.0, 12.0
APART = 9.0
# What is higher than the lanes: from which stretch to which, how far out it reaches, how high over the street. -1 and less are those of the Shelf.
OUT = [(51, 80, 17.6, 25), (114, 116, 20.6, 18), (113, 117, 13.0, 6.5), (216, 221, 28.0, 14.5), (-21, -1, 17.0, 20)]; ROOM = 3.4
# Where a tower stands so near to the street that there is room only over it, or for the nearer carriage only over the parapet.
OVER_IT = [(238, 247, -9.0), (182, 187, 10.0)]
# What else stands or hangs as high as the lanes: the arm of a tube. x, z, how wide.
TOWERS += [[640.9, -1078.3, 4.0, 4.0]]
# The stops: which stretch, where in it the middle of the island, and how far out from the middle of the street the nearer carriage stands.
STOPS = [("DARWIN'S GATE", 296, 10.0, 6.6), ('THE SLOT', 284, 10.0, 7.5), ('THE BATHS', 270, 10.0, 6.6), ('THE PASS', 212, 10.0, 7.5), ('WARM TERRACES', 190, 10.0, 6.6), ('QUIET ROCK', 157, 10.0, 6.6),
         ('SUNSET STEPS', 122, 10.0, 6.6), ('HEAT WORKS', 93, 10.0, 6.6), ('THE WALL', 61, 5.0, 21.0), ('THE RAMPART', 37, 10.0, 6.6), ('THE SHELF', 3, 10.0, 7.5)]


def ground(x, z):
    gx, gz = min(max((x + 1750) / 5, 0), 699.9), min(max((z + 1750) / 5, 0), 699.9); ix, iz = int(gx), int(gz); a, b = gx - ix, gz - iz
    return float((H[iz, ix] * (1 - a) + H[iz, ix + 1] * a) * (1 - b) + (H[iz + 1, ix] * (1 - a) + H[iz + 1, ix + 1] * a) * b)


# The middle of the street all the way round, from the end of the Shelf: x, z, how high, which stretch.
street = [(*n, y, i) for i, (n, y) in enumerate(zip(belt['nodes'], belt['levels']))] + [(*n, y, i - len(shelf['nodes']) + 1) for i, (n, y) in enumerate(zip(shelf['nodes'], shelf['levels']))][:-1]
P = np.array(street, float); long = np.r_[0, np.cumsum(np.hypot(*(np.roll(P, -1, 0) - P)[:, :2].T))]; count = round(long[-1] / STEP_LONG); at = np.linspace(0, long[-1], count, endpoint=False); Q = np.vstack([P, P[:1]]); Q[-1, 3] = 0
S = np.stack([np.interp(at, long, Q[:, i]) for i in range(3)], 1); piece = np.array([int(P[min(np.searchsorted(long, a, 'right') - 1, len(P) - 1), 3]) for a in at])
smooth = lambda v, n: v if n == 0 else smooth((np.roll(v, 1, 0) + 2 * v + np.roll(v, -1, 0)) / 4, n - 1)
S = smooth(S, 3); d = np.roll(S, -1, 0) - np.roll(S, 1, 0); d = d[:, :2] / np.hypot(d[:, 0], d[:, 1])[:, None]; out = np.stack([-d[:, 1], d[:, 0]], 1)  # away from the hill
least = np.array([max([NEAREST] + [far + ROOM + APART / 2 for a, b, far, high in OUT if high > 7 and any(a <= piece[(i + k) % count] < b for k in (-2, -1, 0, 1, 2))]) for i in range(count)]); wish = least.copy()
for a, b, o_ in OVER_IT: least[(piece >= a) & (piece < b)] = o_
# Over a stop the lanes are already where the two sides of its island are, and a carriage only goes down: one that had to swing in would cross the other lane.
over = np.full(count, -99.0); middles = {}
for n_, i, x, inner in STOPS: m = middles[n_] = int(np.hypot(P[P[:, 3] == i][0][0] + (belt['nodes'][i + 1][0] - belt['nodes'][i][0]) * x / 24 - S[:, 0], P[P[:, 3] == i][0][1] + (belt['nodes'][i + 1][1] - belt['nodes'][i][1]) * x / 24 - S[:, 1]).argmin()); w = [(m + q) % count for q in range(-6, 7)]; over[w] = inner + APART / 2; least[w] = np.minimum(least[w], over[w] - .5)


def need(i, o):
    """How high one has to be there."""
    x, z = S[i, :2] + out[i] * o; return max(S[i, 2] + OVER_STREET, max(ground(x + out[i][0] * a + d[i][0] * b, z + out[i][1] * a + d[i][1] * b) for a in (-7, -4.5, 0, 4.5, 7) for b in (-6, 0, 6)) + OVER_GROUND)


def walls(i, o):
    x, z = S[i, :2] + out[i] * o; away = min(max(abs(x - tx) - w / 2, abs(z - tz) - dd / 2) for tx, tz, w, dd, *_ in TOWERS); return (15 - away) ** 2 * 60 if away < 15 else 0


shifts = np.arange(min([NEAREST, 10.0] + [q[2] for q in OVER_IT]), FARTHEST + .1, 1.0); price = np.array([[1e6 if o < least[i] else (60.0 * (o - over[i]) ** 2 if over[i] > 0 else 0) + .02 * (o - wish[i]) ** 2 + 1.6 * (need(i, o) - S[i, 2] - OVER_STREET) ** 2 + walls(i, o) for o in shifts] for i in range(count)]); turn = 6.0 * (shifts[:, None] - shifts[None, :]) ** 2
best, came = price[0].copy(), []
for i in range(1, 2 * count): step = best[None, :] + turn; came.append(step.argmin(1)); best = step.min(1) + price[i % count]
k = int(best.argmin()); ks = [k]
for c in reversed(came): k = int(c[k]); ks.append(k)
o = smooth(shifts[np.array(ks[::-1])[count // 2:count // 2 + count]].take((np.arange(count) - count // 2) % count), 4)
L = np.c_[S[:, 0] + out[:, 0] * o, 0 * o, S[:, 1] + out[:, 1] * o]
# And straight, or its ends would swing over the platform: a few points to either side lie on one line, and those after them ease into it.
held = np.zeros(count, bool); windows = []
for m in middles.values(): w = [(m + q) % count for q in range(-2, 3)]; windows.append(w); held[w] = True
near = held.copy()
for _ in range(6): near |= np.roll(near, 1) | np.roll(near, -1)
for _ in range(60):
    for w in windows: q = L[w][:, [0, 2]]; c = q.mean(0); u = np.linalg.svd(q - c)[2][0]; L[w, 0], L[w, 2] = (c[:, None] + u[:, None] * ((q - c) @ u)[None, :])
    E_ = (np.roll(L, 1, 0) + 2 * L + np.roll(L, -1, 0)) / 4; ease_ = near & ~held; L[ease_, 0], L[ease_, 2] = E_[ease_, 0], E_[ease_, 2]
    # but never nearer to the hill than before
    off = (L[:, [0, 2]] - S[:, :2])[:, 0] * out[:, 0] + (L[:, [0, 2]] - S[:, :2])[:, 1] * out[:, 1]; short = np.where(ease_, np.maximum(least - off, 0), 0); L[:, 0] += out[:, 0] * short; L[:, 2] += out[:, 1] * short
z = np.array([max(S[i, 2] + OVER_STREET, max(ground(L[i, 0] + a, L[i, 2] + b) for a in (-8, -4, 0, 4, 8) for b in (-8, -4, 0, 4, 8)) + OVER_GROUND) for i in range(count)])
for _ in range(400): z = np.maximum(z, np.maximum(np.roll(z, 1), np.roll(z, -1)) - .08 * STEP_LONG)
for _ in range(6): z = np.maximum(smooth(z, 2), z)
# Level where one comes down: a carriage stands as its lane does.
for _ in range(60):
    for _n, i, *_r in STOPS: w = [q % count for q in range(int(np.where(piece == i)[0].mean()) - 3, int(np.where(piece == i)[0].mean()) + 5)]; z[w] = z[w].max()
    z = np.maximum(z, np.maximum(np.roll(z, 1), np.roll(z, -1)) - .08 * STEP_LONG)
L[:, 1] = z
clear = min((max(abs(x - tx) - w / 2, abs(q - tz) - dd / 2), round(x), round(q)) for x, _y, q in L for tx, tz, w, dd, *_ in TOWERS); print('nearest tower %.1f m away at %d, %d' % clear)


class Lane:
    def __init__(s, points): s.p = points; q = np.vstack([s.p, s.p[:1]]); s.c = np.r_[0, np.cumsum(np.linalg.norm(q[1:] - q[:-1], axis=1))]; s.q = q; s.long = s.c[-1]
    def point(s, a): a %= s.long; return np.array([np.interp(a, s.c, s.q[:, i]) for i in range(3)])
    def frame(s, a): h = s.point(a + 4) - s.point(a - 4); h = h[[0, 2]] / np.hypot(h[0], h[2]); return s.point(a), h, np.array([-h[1], h[0]])  # where, ahead, to the right: x to z is to the right on the map
    def near(s, x, z):
        a0 = s.c[:-1][np.hypot(s.p[:, 0] - x, s.p[:, 2] - z).argmin()]
        for _ in range(12): p, h, _r = s.frame(a0); a0 += (x - p[0]) * h[0] + (z - p[2]) * h[1]
        return a0 % s.long


e_ = np.roll(L, -1, 0) - np.roll(L, 1, 0); e_ = e_[:, [0, 2]] / np.hypot(e_[:, 0], e_[:, 2])[:, None]; sea = np.stack([-e_[:, 1], e_[:, 0]], 1); aside = lambda q: np.c_[L[:, 0] + sea[:, 0] * q, L[:, 1], L[:, 2] + sea[:, 1] * q]
middle, LANES = Lane(L[::-1]), {'clockwise': Lane(aside(APART / 2)[::-1]), 'back': Lane(aside(-APART / 2))}


def island(i, x, inner):
    """The middle of the platform between the two, which way the clockwise one goes there, and how high the floor is."""
    a, b = np.array(belt['nodes'][i]), np.array(belt['nodes'][i + 1]); f = (b - a) / np.hypot(*(b - a)); down = np.array([-f[1], f[0]]); q = a + f * x + down * (inner + APART / 2); h = middle.frame(middle.near(*q))[1]
    return {'middle': [float(v) for v in q], 'ahead': [float(v) for v in h], 'level': float(belt['levels'][i] + (belt['levels'][i + 1] - belt['levels'][i]) * x / np.hypot(*(b - a))), 'inner': inner}


def ease(a, b, v): t = min(max((v - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)


def trouble(d, name):
    """What comes nearest to a carriage on its way down to its side of an island and up again: metres of air under it, or what it would touch."""
    lane = LANES[name]; h0 = np.array(d['ahead']) * (1 if name == 'clockwise' else -1); right0 = np.array([-h0[1], h0[0]]); berth = np.array(d['middle']) - right0 * APART / 2; at = lane.near(*berth); p, h, right = lane.frame(at); shift, drop = float((berth - p[[0, 2]]) @ right), float(p[1] - d['level'] - STEP); g = drop * GLIDE; air = 99
    for v, sh, dr in [(-v, shift * ease(g + OVER, g, v), drop * ease(g, 0, v)) for v in np.arange(0, g + OVER, 2)] + [(v, shift * (1 - ease(0, max(BACK, abs(shift) * 2.6), v)), 0.0) for v in np.arange(0, 80, 2)]:
        p, h, right = lane.frame(at + v); m = p[[0, 2]] + right * sh; q = np.hypot(P[:, 0] - m[0], P[:, 1] - m[1]).argmin(); n = np.hypot(S[:, 0] - m[0], S[:, 1] - m[1]).argmin(); o_ = float((m - S[n, :2]) @ out[n]); up = p[1] - dr - S[n, 2]
        for a, b, far, high in OUT:
            if a <= piece[n] < b and o_ < far + 1.9 and up < high: return 'touches what stands at %d' % piece[n], shift, drop
        for e in (-HALF_LENGTH, 0, HALF_LENGTH):
            for w in (-1.6, 0, 1.6): x, z_ = m + h * e + right * w; air = min(air, p[1] - dr - ground(x, z_))
    return air, shift, drop


def room(d): o_, h = np.array(d['middle']), np.array(d['ahead']); r_ = np.array([-h[1], h[0]]); return max(ground(*(o_ + h * e + r_ * q)) - d['level'] for e in (-10, -5, 0, 5, 10) for q in (-6, -3, 0, 3, 6))


if len(sys.argv) > 2:
    for i in range(int(sys.argv[1]), int(sys.argv[2])):
        d = island(i, *((5.0, 19.2) if 51 <= i < 80 else (10.0, 6.0))); t = {n: trouble(d, n) for n in LANES}; steep = (belt['levels'][i + 1] - belt['levels'][i]) / 24 * 100; ok = all(not isinstance(q[0], str) and q[0] > .9 for q in t.values()) and room(d) < -.6 and abs(steep) < 2.3
        print(i, 'YES' if ok else '', 'ground %.1f, street %.1f %%' % (room(d), steep), {n: (q[0] if isinstance(q[0], str) else round(float(q[0]), 1), round(q[1], 1), round(q[2], 1)) for n, q in t.items()})
    sys.exit()
stops = [{'title': n, 'stretch': i, **{a: ([round(v, 4) for v in b] if isinstance(b, list) else round(b, 3)) for a, b in island(i, x, inner).items()}} for n, i, x, inner in STOPS]
for d in stops: print('%-14s %3d ground %5.1f ' % (d['title'], d['stretch'], room(d)), {n: tuple(q if isinstance(q, str) else round(float(q), 1) for q in trouble(d, n)) for n in LANES})
json.dump({'about': 'The lanes of the carriages round the island, each the way it flies: x, y, z. stops: the middle of every island, the way the clockwise one goes there, how high the floor is, how far out the nearer carriage stands. Made by belt_lane.py.',
    'lanes': {n: [[round(float(v), 2) for v in p] for p in l.p] for n, l in LANES.items()}, 'stops': stops}, open(HERE + 'belt_lane.json', 'w'))
for n, l in LANES.items(): q = l.p[:, [0, 2]]; a = np.roll(q, -1, 0) - q; h = np.arctan2(a[:, 1], a[:, 0]); bend = np.abs((np.roll(h, -1) - h + math.pi) % (2 * math.pi) - math.pi) / np.hypot(*a.T); print('%s: %.0f m, tightest bends %s m' % (n, l.long, np.round(1 / np.sort(bend)[::-1][:4])))
print('%.1f to %.1f m over the street, steepest %.1f %%' % ((z - S[:, 2]).min(), (z - S[:, 2]).max(), 100 * np.abs(np.diff(z)).max() / STEP_LONG))

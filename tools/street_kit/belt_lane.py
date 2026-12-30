# Where the carriage of the belt flies and where it comes down (docs/island_belt_plan.md): one lane round the island, outside of the
# street, with the hill on its right, where its doors are. Reads belt_line.json, shelf_line.json, build/heights.f32 and build/towers.json.
#
#   python3 tools/street_kit/belt_lane.py      writes belt_lane.json, which belt_stops.py and tools/way_planner/belt_table.gd read
#
# With numbers behind it (python3 belt_lane.py 95 160) it says for every stretch between them whether a carriage can land there.
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
H = np.fromfile(HERE + 'build/heights.f32', '<f4').reshape(701, 701); TOWERS = json.load(open(HERE + 'build/towers.json')); belt, shelf = (json.load(open(HERE + f)) for f in ('belt_line.json', 'shelf_line.json'))
# As in hover_bus.gd, dock.gd and bus_flyer.gd.
HALF_WIDTH, HALF_LENGTH, FROM_BUS, STEP = 1.45, 5.3, 4.4, .06
GLIDE, OVER, BACK = 2.2, 42.0, 17.0
OVER_STREET, OVER_GROUND, NEAREST, FARTHEST, STEP_LONG = 7.5, 5.5, 11.0, 48.0, 12.0
# How far out something reaches that is higher than the lane, and how far away from it one keeps, by stretch of the belt; -1 and less are those of the Shelf.
OUT = [(51, 80, 17.6), (113, 117, 20.6), (216, 221, 28.0), (-21, -1, 17.0)]; ROOM = 3.6
# Where a tower stands so near to the street that there is room only over it.
OVER_IT = [(239, 245, -3.0)]
# The stops: which stretch, where in it, and how far out the back wall of the dock stands from the middle of the street.
STOPS = [("DARWIN'S GATE", 296, 12.0, 5.0), ('THE SLOT', 284, 12.0, 5.0), ('THE BATHS', 270, 12.0, 5.0), ('THE PASS', 212, 12.0, 5.0), ('WARM TERRACES', 190, 12.0, 5.0), ('QUIET ROCK', 157, 12.0, 5.0),
         ('SUNSET STEPS', 117, 12.0, 5.0), ('HEAT WORKS', 94, 12.0, 5.0), ('THE WALL', 61, 17.0, 16.0), ('THE RAMPART', 37, 12.0, 5.0), ('THE SHELF', 3, 12.0, 5.0)]


def ground(x, z):
    gx, gz = min(max((x + 1750) / 5, 0), 699.9), min(max((z + 1750) / 5, 0), 699.9); ix, iz = int(gx), int(gz); a, b = gx - ix, gz - iz
    return float((H[iz, ix] * (1 - a) + H[iz, ix + 1] * a) * (1 - b) + (H[iz + 1, ix] * (1 - a) + H[iz + 1, ix + 1] * a) * b)


# The middle of the street all the way round, from the end of the Shelf: x, z, how high, which stretch.
street = [(*n, y, i) for i, (n, y) in enumerate(zip(belt['nodes'], belt['levels']))] + [(*n, y, i - len(shelf['nodes']) + 1) for i, (n, y) in enumerate(zip(shelf['nodes'], shelf['levels']))][:-1]
P = np.array(street, float); long = np.r_[0, np.cumsum(np.hypot(*(np.roll(P, -1, 0) - P)[:, :2].T))]; count = round(long[-1] / STEP_LONG); at = np.linspace(0, long[-1], count, endpoint=False); Q = np.vstack([P, P[:1]]); Q[-1, 3] = 0
S = np.stack([np.interp(at, long, Q[:, i]) for i in range(3)], 1); piece = np.array([int(P[min(np.searchsorted(long, a, 'right') - 1, len(P) - 1), 3]) for a in at])
smooth = lambda v, n: v if n == 0 else smooth((np.roll(v, 1, 0) + 2 * v + np.roll(v, -1, 0)) / 4, n - 1)
S = smooth(S, 3); d = np.roll(S, -1, 0) - np.roll(S, 1, 0); d = d[:, :2] / np.hypot(d[:, 0], d[:, 1])[:, None]; out = np.stack([-d[:, 1], d[:, 0]], 1)  # away from the hill
least = np.array([max([NEAREST] + [far + ROOM for a, b, far in OUT if any(a <= piece[(i + k) % count] < b for k in (-2, -1, 0, 1, 2))]) for i in range(count)]); wish = least.copy()
for a, b, o_ in OVER_IT: least[(piece >= a) & (piece < b)] = o_


def need(i, o):
    """How high one has to be there."""
    x, z = S[i, :2] + out[i] * o; return max(S[i, 2] + OVER_STREET, max(ground(x + out[i][0] * a + d[i][0] * b, z + out[i][1] * a + d[i][1] * b) for a in (-3, 0, 3) for b in (-6, 0, 6)) + OVER_GROUND)


def walls(i, o):
    x, z = S[i, :2] + out[i] * o; away = min(max(abs(x - tx) - w / 2, abs(z - tz) - dd / 2) for tx, tz, w, dd, *_ in TOWERS); return (9 - away) ** 2 * 60 if away < 9 else 0


shifts = np.arange(min([NEAREST] + [q[2] for q in OVER_IT]), FARTHEST + .1, 1.0); price = np.array([[1e6 if o < least[i] else .02 * (o - wish[i]) ** 2 + 1.6 * (need(i, o) - S[i, 2] - OVER_STREET) ** 2 + walls(i, o) for o in shifts] for i in range(count)]); turn = 6.0 * (shifts[:, None] - shifts[None, :]) ** 2
best, came = price[0].copy(), []
for i in range(1, 2 * count): step = best[None, :] + turn; came.append(step.argmin(1)); best = step.min(1) + price[i % count]
k = int(best.argmin()); ks = [k]
for c in reversed(came): k = int(c[k]); ks.append(k)
o = smooth(shifts[np.array(ks[::-1])[count // 2:count // 2 + count]].take((np.arange(count) - count // 2) % count), 4)
L = np.c_[S[:, 0] + out[:, 0] * o, 0 * o, S[:, 1] + out[:, 1] * o]
# And straight, or its ends would swing over the platform: a few points to either side lie on one line, and those after them ease into it.
held = np.zeros(count, bool); windows = []
for _n, i, *_r in STOPS: m = int(round(np.where(piece == i)[0].mean())); w = [(m + q) % count for q in range(-2, 4)]; windows.append(w); held[w] = True
near = held.copy()
for _ in range(6): near |= np.roll(near, 1) | np.roll(near, -1)
for _ in range(60):
    for w in windows: q = L[w][:, [0, 2]]; c = q.mean(0); u = np.linalg.svd(q - c)[2][0]; L[w, 0], L[w, 2] = (c[:, None] + u[:, None] * ((q - c) @ u)[None, :])
    E_ = (np.roll(L, 1, 0) + 2 * L + np.roll(L, -1, 0)) / 4; ease_ = near & ~held; L[ease_, 0], L[ease_, 2] = E_[ease_, 0], E_[ease_, 2]
    # but never nearer to the hill than before
    off = (L[:, [0, 2]] - S[:, :2])[:, 0] * out[:, 0] + (L[:, [0, 2]] - S[:, :2])[:, 1] * out[:, 1]; short = np.where(ease_, np.maximum(least - off, 0), 0); L[:, 0] += out[:, 0] * short; L[:, 2] += out[:, 1] * short
z = np.array([max(S[i, 2] + OVER_STREET, max(ground(L[i, 0] + a, L[i, 2] + b) for a in (-5, -2.5, 0, 2.5, 5) for b in (-5, -2.5, 0, 2.5, 5)) + OVER_GROUND) for i in range(count)])
for _ in range(400): z = np.maximum(z, np.maximum(np.roll(z, 1), np.roll(z, -1)) - .08 * STEP_LONG)
for _ in range(6): z = np.maximum(smooth(z, 2), z)
# Level where one comes down: a carriage stands as its lane does.
for _ in range(60):
    for _n, i, *_r in STOPS: w = [q % count for q in range(int(np.where(piece == i)[0].mean()) - 3, int(np.where(piece == i)[0].mean()) + 5)]; z[w] = z[w].max()
    z = np.maximum(z, np.maximum(np.roll(z, 1), np.roll(z, -1)) - .08 * STEP_LONG)
L[:, 1] = z
clear = min((max(abs(x - tx) - w / 2, abs(q - tz) - dd / 2), round(x), round(q)) for x, _y, q in L for tx, tz, w, dd, *_ in TOWERS); print('nearest tower %.1f m away at %d, %d' % clear)


class Lane:
    """Forwards is against the stretches: the hill is on the right."""
    def __init__(s, points): s.p = points[::-1]; q = np.vstack([s.p, s.p[:1]]); s.c = np.r_[0, np.cumsum(np.linalg.norm(q[1:] - q[:-1], axis=1))]; s.q = q; s.long = s.c[-1]
    def point(s, a): a %= s.long; return np.array([np.interp(a, s.c, s.q[:, i]) for i in range(3)])
    def frame(s, a): h = s.point(a + 4) - s.point(a - 4); h = h[[0, 2]] / np.hypot(h[0], h[2]); return s.point(a), h, np.array([-h[1], h[0]])  # where, ahead, to the right: x to z is to the right on the map
    def near(s, x, z):
        a = np.linspace(0, s.long, 4000, endpoint=False); q = np.array([s.point(v) for v in a[::4]]); a0 = a[::4][np.hypot(q[:, 0] - x, q[:, 2] - z).argmin()]
        for _ in range(12): p, h, _r = s.frame(a0); a0 += (x - p[0]) * h[0] + (z - p[2]) * h[1]
        return a0 % s.long


lane = Lane(L)


def dock(i, x, back):
    """A dock whose back wall stands that far out from the middle of the street: its frame, and what the lane has to know of it."""
    a, b = np.array(belt['nodes'][i]), np.array(belt['nodes'][i + 1]); f = (b - a) / np.hypot(*(b - a)); down = np.array([-f[1], f[0]]); y = belt['levels'][i] + (belt['levels'][i + 1] - belt['levels'][i]) * x / np.hypot(*(b - a)); q = a + f * x + down * back; along = lane.near(*q)
    for _ in range(4): p, h, right = lane.frame(along); berth = q - right * FROM_BUS; along = lane.near(*berth)
    p, h, right = lane.frame(along); shift = float((berth - p[[0, 2]]) @ right); return {'at': along, 'shift': shift, 'drop': float(p[1] - y - STEP), 'level': float(y), 'origin': [float(v) for v in q], 'ahead': [float(v) for v in h]}


def ease(a, b, v): t = min(max((v - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)


def way_down(k):
    """What comes nearest to a carriage on its way down to that dock and up again: metres of air under it, and beside it to what stands along the street."""
    least_under, where, g = 99, 0, k['drop'] * GLIDE; places = [(-v, k['shift'] * ease(g + OVER, g, v), k['drop'] * ease(g, 0, v)) for v in np.arange(0, g + OVER, 2)] + [(v, k['shift'] * (1 - ease(0, max(BACK, abs(k['shift']) * 2.6), v)), 0.0) for v in np.arange(0, 70, 2)]
    for v, shift, drop in places:
        p, h, right = lane.frame(k['at'] + v); m = p[[0, 2]] + right * shift
        for e in (-HALF_LENGTH, 0, HALF_LENGTH):
            for w in (-1.6, 0, 1.6): x, zz = m + h * e + right * w; u = p[1] - drop - ground(x, zz); least_under, where = min((least_under, where), (u, v))
    return least_under, where


if len(sys.argv) > 2:
    for i in range(int(sys.argv[1]), int(sys.argv[2])):
        for back in ((16.0,) if 51 <= i < 80 else (5.0,)):
            k = dock(i, 17.0 if back > 9 else 12.0, back); u, w = way_down(k); steep = (belt['levels'][i + 1] - belt['levels'][i]) / 24 * 100; o_ = np.array(k['origin']); h = np.array(k['ahead']); r = np.array([-h[1], h[0]]); under = max(ground(*(o_ + h * e - r * q)) - k['level'] for e in (-7, -3, 1, 5, 9) for q in (0, 2, 4))
            print('%3d %-4s under %5.1f at %4d m, ground at the platform %5.1f, street %4.1f %%, shift %5.1f, drop %4.1f' % (i, 'YES' if u > .9 and under < -.5 and abs(steep) < 2.6 else '', u, w, under, steep, k['shift'], k['drop']))
    sys.exit()
docks = []
for name, i, x, back in STOPS: k = dock(i, x, back); u, w = way_down(k); docks.append({'title': name, 'stretch': i, 'back': back, **{a: (round(b, 3) if isinstance(b, float) else [round(v, 4) for v in b]) for a, b in k.items()}}); print('%-14s %3d  %4.0f m along, %4.1f m to the side, %4.1f down, %4.1f m of air under it at %d m' % (name, i, k['at'], k['shift'], k['drop'], u, w))
json.dump({'about': 'The lane of the carriage round the island, the way it flies: x, y, z. docks: metres along it, how far to the right and how far down (Airway), the floor under the back wall of each and which way the carriage looks. Made by belt_lane.py.', 'points': [[round(float(v), 2) for v in p] for p in lane.p], 'docks': docks}, open(HERE + 'belt_lane.json', 'w'))
print('%.0f m, %.1f to %.1f m out from the street, %.1f to %.1f m over it, steepest %.1f %%' % (lane.long, o.min(), o.max(), (z - S[:, 2]).min(), (z - S[:, 2]).max(), 100 * np.abs(np.diff(z)).max() / STEP_LONG))
q = lane.p[:, [0, 2]]; a = np.roll(q, -1, 0) - q; h = np.arctan2(a[:, 1], a[:, 0]); bend = np.abs((np.roll(h, -1) - h + math.pi) % (2 * math.pi) - math.pi) / STEP_LONG; print('tightest bends, radius in metres:', np.round(1 / np.sort(bend)[::-1][:6]))

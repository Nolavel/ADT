# Where the belt runs (docs/island_belt_plan.md): the line of the Shelf in island_streets.json, from the end of the drawn street
# round the island to the terrace of Darwin's Gate, laid into the slope so that as little as possible has to be cut or filled.
#
#   python3 tools/street_kit/belt_fit.py      writes belt_line.json, which belt.py and tools/way_planner/belt_table.gd read
#
# It needs build/heights.f32 and build/towers.json (tools/street_kit/dump.gd).
import json, math, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
LONG = 24.0; STEEPEST = .045; SIDEWAYS = 9; STRETCHES = 16
FIRST, LAST = (974.7, -598.8, 100.55), (1175.3, -116.06, 99.87)
PLACES = [(1000, 'THE RAMPART', (.42, .68, 1.0)), (1700, 'THE WALL', (.26, .30, 1.0)), (2400, 'HEAT WORKS', (1.0, .24, .06)), (3100, 'SUNSET STEPS', (1.0, .16, .40)), (3900, 'QUIET ROCK', (.80, .84, .80)),
          (4700, 'WARM TERRACES', (.28, 1.0, .22)), (5500, 'THE PASS', (1.0, .70, .08)), (6300, 'THE BATHS', (.10, .95, .80)), (7100, 'THE SLOT', (.62, .28, 1.0))]
H = np.fromfile(HERE + 'build/heights.f32', '<f4').reshape(701, 701)


def ground(x, z):
    gx, gz = min(max((x + 1750) / 5, 0), 699.9), min(max((z + 1750) / 5, 0), 699.9); ix, iz = int(gx), int(gz); a, b = gx - ix, gz - iz
    return float((H[iz, ix] * (1 - a) + H[iz, ix + 1] * a) * (1 - b) + (H[iz + 1, ix] * (1 - a) + H[iz + 1, ix + 1] * a) * b)


def even(p, n):
    c = np.r_[0, np.cumsum(np.hypot(*(p[1:] - p[:-1])[:, :2].T))]; t = np.linspace(0, c[-1], n + 1); return np.stack([np.interp(t, c, p[:, i]) for i in range(p.shape[1])], 1), c[-1]


shelf = np.array(json.load(open(HERE + 'island_streets.json'))['shelf']); towers = json.load(open(HERE + 'build/towers.json')); n = len(shelf)
near = lambda q: int(np.hypot(shelf[:, 0] - q[0], shelf[:, 2] - q[1]).argmin()); start = near((1177, -148)); a, b = near(FIRST), near((LAST[0], LAST[1] + 40))
round_ = shelf[[(a - 6 - k) % n for k in range((a - 6 - b) % n)]][:, [0, 2, 1]]; before = float(sum(np.hypot(*(shelf[(start - k) % n] - shelf[(start - k - 1) % n])[[0, 2]]) for k in range((start - a) % n)))
line = np.vstack([[FIRST], round_, [LAST]]); _, total = even(line, 10); count = round(total / LONG); P, _ = even(line, count)
for _ in range(3): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
# how high: as the plan says, never steeper than STEEPEST
y = P[:, 2].copy()
for _ in range(400):
    y[1:-1] = (y[:-2] + 2 * y[1:-1] + y[2:]) / 4 * .5 + y[1:-1] * .5
    if np.abs(np.diff(y)).max() < STEEPEST * LONG: break
# how far aside: the cheapest way through what every node could be moved to
out = np.zeros((count + 1, 2)); out[1:-1] = P[2:, :2] - P[:-2, :2]; out[0], out[-1] = P[1, :2] - P[0, :2], P[-1, :2] - P[-2, :2]; out /= np.hypot(*out.T)[:, None]; up = np.stack([out[:, 1], -out[:, 0]], 1); shifts = np.arange(-SIDEWAYS, SIDEWAYS + 1)
def price(i, s):
    if i in (0, count): return 0 if s == 0 else 1e9
    x, z = P[i, :2] + up[i] * s; cut = ground(x, z) - y[i]; cost = (cut - .8) ** 2 + .05 * s * s
    for tx, tz, w, d, *_ in towers:
        away = max(abs(x - tx) - w / 2, abs(z - tz) - d / 2)
        if away < 12: cost += (12 - away) * 200
    return cost
cost = np.array([[price(i, s) for s in shifts] for i in range(count + 1)]); best = cost[0].copy(); came = []
for i in range(1, count + 1): step = best[None, :] + 2.2 * (shifts[:, None] - shifts[None, :]) ** 2; came.append(step.argmin(1)); best = step.min(1) + cost[i]
k = int(best.argmin()); ks = [k]
for c in reversed(came): k = int(c[k]); ks.append(k)
P[:, :2] += up * shifts[ks[::-1]][:, None]
for _ in range(2): P[1:-1, :2] = (P[:-2, :2] + 2 * P[1:-1, :2] + P[2:, :2]) / 4
# round whatever tower a corner has been cut to
CLEAR = 10.0
def pushed(a, b):
    """How a stretch from a to b has to move to keep clear of every tower."""
    worst = (CLEAR, None)
    for t in np.linspace(0, 1, 7):
        x, z = a + (b - a) * t
        for tx, tz, w, d, *_ in towers:
            dx, dz = x - tx, z - tz; ox, oz = max(abs(dx) - w / 2, 0), max(abs(dz) - d / 2, 0); away = math.hypot(ox, oz)
            if away < worst[0]: v = np.array([math.copysign(ox, dx), math.copysign(oz, dz)]) if away > .1 else np.array([dx, dz]); worst = (away, v / np.hypot(*v))
    return None if worst[1] is None else worst[1] * (CLEAR - worst[0])
moved = set()
for _ in range(200):
    todo = [(i, v) for i in range(1, count - 1) for v in [pushed(P[i, :2], P[i + 1, :2])] if v is not None]
    if not todo: break
    for i, v in todo:
        for j, part in ((i - 2, .35), (i - 1, .7), (i, 1), (i + 1, 1), (i + 2, .7), (i + 3, .35)):
            if 0 < j < count: P[j, :2] += v * .3 * part; moved.add(j)
print('moved aside for a tower:', sorted(moved))
along = before + np.r_[0, np.cumsum(np.hypot(*(P[1:] - P[:-1])[:, :2].T))]; place = [max([-1] + [j for j, q in enumerate(PLACES) if along[i] + LONG / 2 >= q[0]]) for i in range(count)]
pieces = {'belt_%02d' % (j + 1): [int(q[0]), int(q[-1]) + 1] for j, q in enumerate(np.array_split(np.arange(count), round(count / STRETCHES)))}
json.dump({'about': 'The belt from the end of the Shelf round the island to the terrace of Darwin\'s Gate, made by belt_fit.py. nodes: x, z of the middle of the street. levels: its height there, one slope from node to node. place: which of the places a stretch belongs to, -1 for the lived-in slope. pieces: which stretches each is made of.',
    'nodes': [[round(float(v), 2) for v in q[:2]] for q in P], 'levels': [round(float(v), 2) for v in y], 'place': place, 'places': [{'name': q[1], 'colour': q[2]} for q in PLACES], 'pieces': pieces}, open(HERE + 'belt_line.json', 'w'))
cuts = [ground(*q[:2]) - v for q, v in zip(P, y)]; turn = [math.degrees(abs((math.atan2(*(P[i + 1] - P[i])[:2]) - math.atan2(*(P[i] - P[i - 1])[:2]) + math.pi) % (2 * math.pi) - math.pi)) for i in range(1, count)]
print('%d stretches of %.1f m, %d pieces, cut or filled %.1f m on average, at most %.1f, steepest %.1f %%, sharpest bend %.0f degrees, %d of them over 15' % (count, total / count, len(pieces), np.mean(np.abs(cuts)), np.max(np.abs(cuts)), 100 * np.abs(np.diff(y)).max() / LONG, max(turn), sum(t > 15 for t in turn)))

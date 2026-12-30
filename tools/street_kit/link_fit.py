# Where the three ways from the belt into the caldera run (docs/island_belt_plan.md, The links), after Darwin's Gate in the east:
#   north  the warm river    from the rampart, a lava tube the hot water of the springs runs out through, then a cutting between two towers
#   west   the last light    dead straight and level, laid on the spot where the sun goes down in the game (environment_lighting_system.gd)
#   south  the red steps     from the market over the saddle, a stair in the open
# Reads belt_line.json, build/heights.f32 and build/towers.json, writes link_line.json, which links.py and tools/way_planner/link_table.gd read.
import heapq, json, math, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'; H = np.fromfile(HERE + 'build/heights.f32', '<f4').reshape(701, 701); TOWERS = json.load(open(HERE + 'build/towers.json')); BELT = json.load(open(HERE + 'belt_line.json')); N, V = BELT['nodes'], BELT['levels']
SUNDOWN = 19.0


def ground(x, z):
    gx, gz = (x + 1750) / 5, (z + 1750) / 5; ix, iz = int(gx), int(gz); a, b = gx - ix, gz - iz
    return float((H[iz, ix] * (1 - a) + H[iz, ix + 1] * a) * (1 - b) + (H[iz + 1, ix] * (1 - a) + H[iz + 1, ix + 1] * a) * b)


def on_belt(i, x, y):
    """A point of a stretch of the belt: x along it, y up the hill."""
    a, b = np.array(N[i]), np.array(N[i + 1]); f = (b - a) / np.hypot(*(b - a)); q = a + f * x + np.array([f[1], -f[0]]) * y; return q, V[i] + (V[i + 1] - V[i]) * x / 24


def off_towers(x, z): return min(max(abs(x - t[0]) - t[2] / 2, abs(z - t[1]) - t[3] / 2) for t in TOWERS)


def curve(points, step):
    """Through the points without corners, in pieces of about that length."""
    P = np.array(points, float); P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(P) - 2):
        for t in np.linspace(0, 1, 40, endpoint=False): a, b, c, d = P[i - 1:i + 3]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(P[-2]); Q = np.array(out); s = np.r_[0, np.cumsum(np.hypot(*(Q[1:] - Q[:-1]).T))]; n = round(s[-1] / step); return np.stack([np.interp(np.linspace(0, s[-1], n + 1), s, Q[:, i]) for i in (0, 1)], 1)


def north():
    a, z0 = on_belt(39, 12.0, 4.7); b, _ = on_belt(39, 12.0, 40.0)
    # it wanders as lava does; between the towers there are 27 metres
    q = curve([a, b, (300, -1130), (262, -1050), (262, -960), (212, -880), (196, -790), (140, -715), (122, -640), (76, -575), (77, -518), (78, -470), (60, -425), (52, -375), (51, -327)], 20.0); n = len(q); g = np.array([ground(*p) for p in q]); s = np.r_[0, np.cumsum(np.hypot(*(q[1:] - q[:-1]).T))]
    at = lambda z: int(np.abs(q[:, 1] - z).argmin()); m = at(-470); up = np.interp(s, [0, s[m]], [z0, 113.5]); tail = np.minimum(g + .1, 116)
    for i in range(m + 1, n): up[i] = up[i - 1] + np.clip(tail[i] - up[i - 1], -.055 * 20, .055 * 20)
    kinds = ['tube' if i == 0 or min(g[i], g[i + 1]) - max(up[i], up[i + 1]) > 11.5 else ('cut' if q[i][1] < -440 else 'lane') for i in range(n - 1)]; return dict(nodes=q, levels=up, kinds=kinds, ground=g)


def west():
    az = math.radians(90 + (SUNDOWN - 6) * 15); d = -np.array([math.sin(az), math.cos(az)]); a, z0 = on_belt(141, 12.0, 4.7); s = 0; q = [a]
    while True:
        p = q[-1] + d * 20
        if ground(*p) - z0 < 26 and len(q) > 25: break
        q.append(p)
    n = len(q); up = [z0] * n; kinds = ['tube'] * (n - 1)
    # the pit: two flights with a landing between them, wide enough to sit on
    g = ground(*(q[-1] + d * 52)); q += [q[-1] + d * 6, q[-1] + d * 46]; up += [z0, g + .2]; kinds += ['foot', 'pit']
    q.append(q[-1] + d * 4); up.append(up[-1]); kinds.append('lane') # straight on first: a floor cut askew would lie over the last flight
    e = q[-1]; q2 = curve([e, e + d * 5, (-446, -122), (-438, -108.5), (-424, -104.0), (-404, -105.0), (-385, -106.2), (-367.5, -106)], 11.0)[1:]
    for p in q2: q.append(p); e = .30 * math.dist(q[-2], p); up.append(up[-1] + float(np.clip(ground(*p) + .15 - up[-1], -e, e))); kinds.append('steps' if abs(up[-1] - up[-2]) > .2 * e else 'lane')
    return dict(nodes=np.array(q), levels=np.array(up), kinds=kinds, ground=np.array([ground(*p) for p in q]))


def south():
    out_, _ = on_belt(218, 16.9, 37.9); by, _ = on_belt(218, 23.0, 37.9); a, _ = on_belt(218, 25.0, 46.0); b = np.array([112.0, 375.0]); steep = .46; X = lambda c: (c[0] * 5.0, c[1] * 5.0); start = tuple(int(round(v / 5)) for v in a); goal = tuple(int(round(v / 5)) for v in b)
    hops = [(x, z) for x in range(-3, 4) for z in range(-3, 4) if math.gcd(x, z) == 1 and (x or z)]; free = {}
    def ok(c):
        if c not in free: x, z = X(c); free[c] = c == start or min(math.dist((x, z), q) for q in N[205:236]) > 34 and -80 < x < 330 and 350 < z < 1040 and off_towers(x, z) > 9
        return free[c]
    best, came, heap = {(start, None): 0}, {}, [(0, 0, start, None)]; end = None
    while heap:
        _, c, at, way = heapq.heappop(heap)
        if c > best.get((at, way), 1e9): continue
        if at == goal: end = (at, way); break
        for h in hops:
            to = (at[0] + h[0], at[1] + h[1])
            if not ok(to): continue
            p, r = X(at), X(to); L = math.dist(p, r); e = [ground(p[0] + (r[0] - p[0]) * t, p[1] + (r[1] - p[1]) * t) for t in (0, .5, 1)]; k = abs(e[2] - e[0]) / L; rough = abs(e[1] - (e[0] + e[2]) / 2)
            if k > steep: continue
            turn = 0 if way is None else abs(math.atan2(h[0] * way[1] - h[1] * way[0], h[0] * way[0] + h[1] * way[1])); n = c + L * (1 + 1.2 * k) + 5 * rough + 9 * turn ** 2
            if n < best.get((to, h), 1e9): best[(to, h)] = n; came[(to, h)] = (at, way); heapq.heappush(heap, (n + math.dist(r, X(goal)), n, to, h))
    line = [end]
    while line[-1] in came: line.append(came[line[-1]])
    raw = [X(c) for c, _ in line[::-1]]; raw[0] = tuple(a); keep = [raw[0]]
    # corners only, and none of them nearer than ten metres to the next
    def thin(p):
        if len(p) < 3: return [p[0], p[-1]]
        u, v = np.array(p[0]), np.array(p[-1]); w = v - u; far = [abs(w[0] * (q[1] - u[1]) - w[1] * (q[0] - u[0])) / max(np.hypot(*w), 1e-6) for q in p]; i = int(np.argmax(far)); return [p[0], p[-1]] if far[i] < 3.0 else thin(p[:i + 1])[:-1] + thin(p[i:])
    for p in thin(raw)[1:]:
        if math.dist(p, keep[-1]) > 10: keep.append(p)
    q = [np.array(keep[0])]
    for p in keep[1:]: u = q[-1]; L = math.dist(u, p); m = max(1, round(L / 15)); q += [u + (np.array(p) - u) * j / m for j in range(1, m + 1)]
    q = np.array(q)
    for _ in range(18): # whoever walks there does not turn on the spot, and does not graze a tower
        q[1:-1] = (q[:-2] + 2 * q[1:-1] + q[2:]) / 4
        for p in q[1:-1]:
            t = min(TOWERS, key=lambda t: max(abs(p[0] - t[0]) - t[2] / 2, abs(p[1] - t[1]) - t[3] / 2)); e = p - t[:2]; away = np.abs(e) - np.array(t[2:4]) / 2; k = int(np.argmax(away)); p[k] += math.copysign(max(7.0 - away[k], 0), e[k])
        for i in range(2, len(q) - 2): # nor does a flight between two of them, round a corner
            for f in (.25, .5, .75):
                m = q[i] + (q[i + 1] - q[i]) * f; t = min(TOWERS, key=lambda t: max(abs(m[0] - t[0]) - t[2] / 2, abs(m[1] - t[1]) - t[3] / 2)); e = m - t[:2]; near = 6.0 - off_towers(*m)
                if near > 0: push = np.sign(e) * near * .7; q[i] += push; q[i + 1] += push
    q = np.vstack([[out_, by], q]); up = np.array([ground(*p) + .25 for p in q]); head = ground(*on_belt(218, 17.1, 38.0)[0]) - .1; up[:2] = head; L = np.hypot(*(q[1:] - q[:-1]).T)
    for _ in range(3): up[2:-1] = (up[1:-2] + 2 * up[2:-1] + up[3:]) / 4
    top = int(np.argmax(up[2:-2])) + 2; rests = [r for r in (max(range(2, top - 4), key=lambda j: L[j] - abs(j - top // 2) * 1.5), top if up[top + 1] > up[top - 1] else top - 1, max(range(top + 5, len(L) - 6), key=lambda j: L[j] - abs(j - (top + len(L)) // 2) * 1.5))]
    for _ in range(600): # no flight steeper than that, and level where one can sit down
        for j in rests: up[j] = up[j + 1] = (up[j] + up[j + 1]) / 2
        for i in range(len(L)):
            over = abs(up[i + 1] - up[i]) - .50 * L[i]
            if over > 0: e = math.copysign(over / 2, up[i + 1] - up[i]); up[i] += e * (i > 1); up[i + 1] -= e * (1 if i > 1 else 2)
    return dict(nodes=q, levels=up, kinds=['rest' if i in rests else 'steps' if abs(up[i + 1] - up[i]) > .06 * L[i] else 'lane' for i in range(len(L))], ground=np.array([ground(*p) for p in q]))


if __name__ == '__main__':
    out = {'about': 'The ways from the belt into the caldera: nodes x, z in metres, how high the floor is there, what each stretch between two of them is. Made by link_fit.py.', 'links': {}}
    for name, f in (('north', north), ('west', west), ('south', south)):
        r = f(); L = np.hypot(*(r['nodes'][1:] - r['nodes'][:-1]).T); k = r['kinds']; print('%s: %.0f m in %d stretches, %s, %.0f to %.0f m, steepest %.0f %%, nearest tower %.1f' % (name, L.sum(), len(L), {q: k.count(q) for q in dict.fromkeys(k)}, min(r['levels']), max(r['levels']), 100 * max(abs(r['levels'][1:] - r['levels'][:-1]) / L), min(off_towers(*p) for p, kk in zip(r['nodes'], k + [k[-1]]) if kk != 'tube')))
        out['links'][name] = {'nodes': [[round(float(v), 2) for v in p] for p in r['nodes']], 'levels': [round(float(v), 2) for v in r['levels']], 'kinds': k}
    out['pieces'] = {'link_n1': ['north', 0, 10], 'link_n2': ['north', 10, 20], 'link_n3': ['north', 20, 30], 'link_n4': ['north', 30, 37], 'link_n5': ['north', 37, 50], 'link_w1': ['west', 0, 12], 'link_w2': ['west', 12, 24], 'link_w3': ['west', 24, 36], 'link_w4': ['west', 36, len(out['links']['west']['kinds'])]}
    n = len(out['links']['south']['kinds']); out['pieces'].update({'link_s%d' % (j + 1): ['south', n * j // 4, n * (j + 1) // 4] for j in range(4)})
    json.dump(out, open(HERE + 'link_line.json', 'w'))

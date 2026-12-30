# Darwin's Gate, before it is built: the garden the mirrors light (cam=garden, night=1), the gate at the end of the
# Bimini Line (cam=gate), the old quarry in the middle with its steam (cam=steam), the way out over the ice (cam=sea).
# X along the gallery, east, Y north, Z up from the floor of it.
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gate_kit import *
from kit import _tree, steam as steam_
arg = dict(a.split('=') for a in sys.argv[sys.argv.index('--') + 1:]) if '--' in sys.argv else {}
W, H, S = int(arg.get('w', 960)), int(arg.get('h', 540)), int(arg.get('s', 20)); CAM, NIGHT = arg.get('cam', 'garden'), int(arg.get('night', 0)); OUT = os.path.abspath(arg.get('out', BUILD + 'gate_%s%s.png' % (CAM, '_night' if NIGHT else ''))); PI = math.pi
FINE = W > 1200


def bay_of_fins(k, s, r, garden=True):
    """One fin, x from 0 to FIN: two ribs, between them a sunk field for what climbs."""
    p = Part('fin'); z0, z1 = .9, TOP + .4; edge = lambda o, z: inner(z) + o
    def rib(o0, o1, x0, x1, m): p.prism([(edge(o0, z0), z0), (edge(o1, z0), z0), (edge(o1, z1), z1), (edge(o0, z1), z1)], x0, x1, m)
    rib(0, 1.15, 0, FIN, s.fin); rib(1.1, 3.0, .34, FIN - .34, s.dark); rib(2.95, DEEP, 0, FIN, s.fin)
    for x in (.62, 1.72): # two grooves up the inner edge: a strip of brass in each
        p.prism([(edge(-.05, 2.6), 2.6), (edge(.05, 2.6), 2.6), (edge(.05, z1 - 1), z1 - 1), (edge(-.05, z1 - 1), z1 - 1)], x, x + .36, s.dark)
    for o in (3.32, 3.86):
        for a, b in ((-.02, .05), (FIN - .05, FIN + .02)): p.prism([(edge(o, 3.2), 3.2), (edge(o + .13, 3.2), 3.2), (edge(o + .13, z1), z1), (edge(o, z1), z1)], a, b, k.dark)
    for z in (6.4, 11.6, 16.6): p.prism([(edge(-.09, z), z), (edge(1.25, z), z), (edge(1.25, z + .30), z + .30), (edge(-.09, z + .30), z + .30)], -.08, FIN + .08, s.brass)
    p.prism([(edge(-.35, z0), z0), (edge(.2, z0), z0), (edge(.2, 2.9), 2.9), (edge(-.10, 2.9), 2.9)], -.18, FIN + .18, s.rib) # its shoe
    o = [p.done(bevel=.05)]
    if garden:
        lean = math.atan2(FOOT[0] - HEAD[0], HEAD[1] - FOOT[1])
        for face, x in ((-1, .33), (1, FIN - .33)):
            for z in range(8):
                if r.random() < .10: continue
                zc = 2.6 + z * 2.35; M = Matrix.Translation((x, edge(2.05, zc), zc)) @ Matrix.Rotation(lean * 1.0, 4, 'X') @ (Matrix.Rotation(-PI / 2, 4, 'Z') if face < 0 else Matrix.Rotation(PI / 2, 4, 'Z')) @ Matrix.Rotation(PI / 2, 4, 'X'); o.append(put(r.choice(IVY), M))
    return o


def bay_of_sill(k, s, r, x0, x1):
    """Between two fins: the slope the light falls on, a planter before it, water in a groove."""
    p = Part('sill'); p.prism([(5.7, 0), (SILL[0], 0), (SILL[0], SILL[1] - .22), (5.7, .72)], x0 - FIN, x1, s.plinth)
    n = 3; w = (x1 - x0 + FIN) / n
    for i in range(n): p.prism([(5.66, .70), (SILL[0] + .1, SILL[1] - .24), (SILL[0] + .1, SILL[1]), (5.66, .94)], x0 - FIN + i * w + .012, x0 - FIN + (i + 1) * w - .012, s.plinth)
    y0, y1, h = BED; a, b = x0 + .1, x1 - .1
    p.prism([(y0, 0), (y1, 0), (y1, h), (y0 + .14, h)], a, b, s.bed); p.prism([(y0 + .02, h - .16), (y0 + .30, h - .16), (y0 + .30, h + .05), (y0 + .06, h + .05)], a - .06, b + .06, s.rib); p.box(a + .2, y0 + .3, h - .03, b - .2, y1 - .1, h + .02, s.soil)
    p.tube([(a + .1, y0 + .42, h + .10), (b - .1, y0 + .42, h + .10)], .022, k.dark, None, 6)
    p.box(x0 - FIN, BED[0] - .62, .0, x1, BED[0] - .30, .012, s.dark); p.box(x0 - FIN, BED[0] - .58, .006, x1, BED[0] - .34, .016, k.water)
    o = [p.done(bevel=.02)]; N_ = int((b - a) * 5.2)
    for i in range(N_ * 3): x, y = r.uniform(a + .3, b - .3), r.uniform(y0 + .42, y1 - .2); o.append(put(r.choice(CROCUS), Matrix.Translation((x, y, h)) @ Matrix.Rotation(r.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(r.uniform(1.0, 1.65), 4)))
    return o


def bay_of_wall(k, s, r, x0, kind, turn=0):
    """The wall that leans over whoever walks: a pair of ribs, and between them what somebody carved, or a room."""
    p = Part('wall'); L = WALL_LONG; M = Matrix.Translation((x0, 0, 0)) @ ON_WALL
    p.box(0, -.5, -3.0, PITCH, L + 1, -.45, s.wall, M)
    for a, b, d in ((0, .82, .62), (1.16, 1.98, .62), (.75, 1.23, .28)): p.box(a, 0, -.5, b, L - .4, d, s.rib, M)
    for a in (.41, 1.57): p.tube([M @ Vector((a, .3, .60)), M @ Vector((a, L - .6, .60))], .30, s.rib, None, 14)
    for v in (1.05, 7.4, 13.6): p.box(-.1, v, .1, 2.08, v + .34, .98, s.brass if v > 2 else s.rib, M)
    a, b = 2.0, PITCH
    # what was cut from the wall and never carved: big steps of the saw
    v = 7.9
    while v < L - 1.5:
        h = r.choice((1.24, 1.86, 2.48)); x = a
        while x < b - .05: w = min(b - x, r.choice((1.9, 2.85, 3.8))); d = r.choice((-.42, -.25, -.25, -.1, .05)); p.box(x, v, -.6, x + w, min(L - .6, v + h), d, s.wall, M); x += w
        v += h
    o = []
    if kind == 'relief':
        p.box(a, 1.0, -.5, b, 7.95, -.02, s.carved, M)
        for v, h, d in ((1.0, .22, .26), (3.22, .16, .20), (4.02, .12, .16), (5.72, .16, .20), (7.72, .30, .34)): p.box(a, v, -.1, b, v + h, d, s.rib, M)
        x = a + .14
        while x < b - .2: # courses of dentils, and stepped squares over them
            p.box(x, 3.40, -.1, x + .20, 3.62, .17, s.carved, M); p.box(x, 3.70, -.1, x + .20, 3.94, .10, s.carved, M); x += .36
        for i in range(8):
            cx = a + .46 + i * .87
            for j, q in enumerate((.36, .24, .12)): p.box(cx - q, 6.42 - q, -.1, cx + q, 6.42 + q, .05 + .07 * j, s.carved, M)
            p.box(cx - .05, 6.95, -.1, cx + .05, 7.62, .12, s.carved, M); p.box(cx - .30, 7.10, -.1, cx + .30, 7.20, .10, s.carved, M)
        for i in range(2): finch(p, a + 1.95 + i * 3.45, 4.32, 1.62, min(1.0, (turn * 2 + i) / 9), s.carved, M)
        for i in range(7): o.append(relief('walk', turn * 7 + i * 3 + 1, a + .55 + i * .94, 1.24, s.carved, M, .98 + .04 * ((i * 7) % 3), .55))
    elif kind == 'room':
        p.box(a, 5.0, -.5, b, 7.95, -.05, s.wall, M); p.box(a, 4.62, -.5, b, 5.02, .5, s.rib, M)
    # the bench: one long stone, a hollow under its lip
    p.prism([(WALL0[0] - .8, 0), (SEAT - .22, 0), (SEAT - .22, .30), (SEAT, .34), (SEAT, .50), (WALL0[0] - .8, .50)], x0 + (0 if kind != 'room' else 0), x0 + PITCH, s.plinth)
    o.append(p.done(bevel=.03))
    if kind == 'room': # somebody has cut himself a shop into the rock
        q = Matrix.Translation((x0 + 2.4, WALL0[0] + .15, .5)); e = Part('room'); e.box(-.4, -4.2, 0, 0, .6, 4.4, s.wall, q); e.box(5.9, -4.2, 0, 6.6, .6, 4.4, s.wall, q); e.box(-.4, -4.2, 3.05, 6.6, .3, 4.5, s.wall, q); k.shop(e, 0, 3.3, 0, 2.6, q, r, 'counter', ('SEEDS', 'TEA', 'SOUP', 'LAMPS')[turn % 4], room=1.6); k.shop(e, 3.3, 2.6, 0, 2.6, q, r, 'door'); o.append(e.done())
        for i in range(3): e2 = Part('stool'); k.stool(e2, .7 + i * .95, .95, q); o.append(e2.done())
    return o


def shell(k, s, n, x0):
    """What the fins and the wall stand in: floor, ridge, the rock over it, the rift and its other side."""
    x1 = x0 + n * PITCH; p = Part('floor'); p.box(x0 - 30, WALL0[0] - 1, -.5, x1 + 30, 6, 0, s.floor)
    for a, b, m, z in ((2.35, 2.95, s.band, .004), (-2.35, -1.75, s.band, .004), (-4.95, -3.55, s.mosaic, .004), (-3.50, -3.38, s.brass, .005), (-5.12, -5.0, s.brass, .005)): p.box(x0 - 30, a, -.01, x1 + 30, b, z, m)
    p.done(); c = Part('ridge'); c.prism([(-1.0, TOP - .5), (1.6, TOP - .5), (5.6, TOP + .3), (5.6, TOP + 1.2), (-2, TOP + 1.2)], x0 - 30, x1 + 30, s.rib); c.box(x0 - 30, -.55, TOP - 1.9, x1 + 30, .75, TOP - 1.82, s.steel)
    for y in (-.55, .75): c.rail([(x0 - 9 + i * 9, y, TOP - 1.82) for i in range(n + 2)], s.steel, None, 1.0, 1.5)
    for y, z, R in ((-.2, TOP - 2.1, .13), (.12, TOP - 2.08, .09), (.42, TOP - 2.12, .16)): c.tube([(x0 - 30, y, z), (x1 + 30, y, z)], R, k.pipe[1 if R > .1 else 0], None, 8, 4.5, s.steel)
    c.done(); l = Part('lip'); l.box(x0 - 60, 11.4, float(arg.get('lip', 22)), x1 + 60, 11.6, 90, s.dark); l = l.done(); l.visible_camera = l.visible_diffuse = l.visible_glossy = l.visible_volume_scatter = l.visible_transmission = False; m = Part('rock over it'); m.box(x0 - 60, -60, TOP + 1.1, x1 + 60, 5.7, 120, s.cliff); m.box(x0 - 60, -60, -4, x1 + 60, WALL0[0] - 3.4, TOP + 2, s.dark); m.done()


def rift(k, s, r, x0, x1, high=70):
    """The other side of the rift: the steps of the quarry, water, green on every ledge."""
    p = Part('cliff'); x = x0
    p.box(x0 - 40, FAR + 3, -3, x1 + 40, FAR + 30, high, s.cliff)
    while x < x1:
        w = r.uniform(4, 11); z = 0; d = r.uniform(-2.2, 2.0)
        while z < high: h = r.uniform(4, 15); p.box(x, FAR + d, z - 2, x + w, FAR + 4, z + h, s.cliff); z += h; d = max(-2.6, min(2.8, d + r.uniform(-1.6, 1.9)))
        x += w
    p.box(x0 - 40, SILL[0] - .3, -3, x1 + 40, FAR + 4, 1.0, s.soil); w = p.done(); w.visible_shadow = False; objs = [w]
    v, f = [], []; nx, ny = int((x1 - x0) / 1.6), 12
    for j in range(ny + 1):
        for i in range(nx + 1): y = SILL[0] + (FAR - SILL[0] + 1) * j / ny; X = x0 + i * 1.6; v.append((X, y, 1.2 + 1.9 * (j / ny) ** 2 * 1.6 + mathnoise(X, y)))
    for j in range(ny):
        for i in range(nx): a = j * (nx + 1) + i; f.append((a, a + 1, a + nx + 2, a + nx + 1))
    put(mesh_of('ground of the rift', v, f, s.moss), Matrix()); g = lambda X, y: 1.2 + 1.9 * ((y - SILL[0]) / (FAR - SILL[0] + 1)) ** 2 * 1.6 + mathnoise(X, y)
    for i in range(int((x1 - x0) * 3.0)): X, y = r.uniform(x0, x1), SILL[0] + .5 + (FAR - SILL[0] - 1) * r.random() ** 1.5; put(r.choice(FERNS), Matrix.Translation((X, y, g(X, y) - .05)) @ Matrix.Rotation(r.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(r.uniform(.8, 1.7), 4))
    for i in range(int((x1 - x0) * .9)): X, y = r.uniform(x0, x1), SILL[0] + 1.4 + (FAR - SILL[0] - 4) * r.random() ** 1.7; put(r.choice(TREES), Matrix.Translation((X, y, g(X, y) - .2)) @ Matrix.Rotation(r.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(r.uniform(.8, 1.5), 4))
    for i in range(int((x1 - x0) * 1.6)): X = r.uniform(x0, x1); z = r.uniform(3, 42); q = put(r.choice(IVY), Matrix.Translation((X, FAR - 2.0 + r.uniform(-.5, 1.5), z)) @ Matrix.Rotation(PI / 2, 4, 'X') @ Matrix.Scale(r.uniform(1.2, 2.6), 4)); q.visible_shadow = False
    return objs


from mathutils import noise as mnoise
def mathnoise(x, y): return .55 * mnoise.noise(Vector((x * .21, y * .21, 4.0))) + .2 * mnoise.noise(Vector((x * .7, y * .7, 1.0)))


def mirrors(k, s, x0, n):
    """One to a bay, on the other side of the rift: it takes the light from the rim and lays it on the floor."""
    p = Part('mirrors'); sky = glow('mirror', (1.0, .84, .58) if not NIGHT else (.62, .80, 1.0), (9.0 if CAM == 'garden' else 2.4) if not NIGHT else 2.0, uneven=.1); o = []
    for i in range(n):
        at = Vector((x0 + i * PITCH, FAR - 3.4, 24.0)); M = Matrix.Translation(at) @ (Vector((at.x - 11, 0, 13)) - at).to_track_quat('Z', 'X').to_matrix().to_4x4(); p.box(-2.6, -2.3, -.06, 2.6, 2.3, 0, s.steel, M); [p.box(-2.5 + a * 1.7, -2.2 + b * 1.5, 0, -.88 + a * 1.7, -.76 + b * 1.5, .04, sky, M) for a in range(3) for b in range(3)]; p.bar(M @ Vector((0, 0, -.1)), (x0 + i * PITCH, FAR + 1, 21.5), .3, s.steel); p.bar(M @ Vector((0, 0, -.1)), (x0 + i * PITCH, FAR + 1, 25.5), .22, s.steel)
    w = p.done(); w.visible_shadow = False; return w


def garden():
    r = random.Random(11); sc = begin((.60, .62, .66) if not NIGHT else (.05, .08, .11), .0 if not NIGHT else .0); k = Kit(); s = Stone(k); s.moss = tuff('moss', (.10, .10, .06), moss=.9, flat=True)
    global IVY, FERNS, TREES, CROCUS
    IVY = [ivy_mat(r, s.ivy, 2.5, 3.4, 2600 if FINE else 1500) for _ in range(4)]; FERNS = [nest_fern(r, s.fern) for _ in range(4)]; TREES = [tree_fern(r, s.frond, s.dark, h, 17, L) for h, L in ((2.2, 2.3), (3.6, 2.6), (5.0, 2.9), (6.4, 3.0))]; CROCUS = [crocus(r, s.petal, s.fern, s.thread) for _ in range(5)]
    n = 20; x0 = -1.9 # the first fin that matters stands beside the camera
    shell(k, s, n, x0); q = random.Random(4)
    for i in range(3):
        o = bay_of_fins(k, s, q); again(o, [x0 + (i + 3 * j) * PITCH for j in range(-1, 7)]); [bpy.data.objects.remove(z) for z in o]
    for i in range(2):
        o = bay_of_sill(k, s, q, FIN, PITCH); again(o, [x0 + (i + 2 * j) * PITCH for j in range(-1, 10)]); [bpy.data.objects.remove(z) for z in o]
    kinds = ('relief', 'relief', 'room', 'relief', 'relief', 'relief', 'room')
    for i in range(7):
        o = bay_of_wall(k, s, q, 0, kinds[i], i if kinds[i] == 'relief' else i // 3); again(o, [x0 - 4.6 + (i + 7 * j) * PITCH for j in range(0, 3)]); [bpy.data.objects.remove(z) for z in o]
    rift(k, s, r, -14, 150); mirrors(k, s, 4.4, 16)
    e = Part('end'); e.box(x0 + n * PITCH, -9, 0, x0 + n * PITCH + 2, 12, 24, s.dark); e.done()
    for x, zs in ((x0 + PITCH, (5.2, 7.4, 9.8, 12.2)), (x0, (4, 6.5, 9)), (x0 + 2 * PITCH, (13.0, 15.0))):
        for z in zs: M = Matrix.Translation((x + r.uniform(.3, 1.3), inner(z) - .02, z)) @ Matrix.Rotation(PI / 2 + math.atan2(FOOT[0] - HEAD[0], HEAD[1] - FOOT[1]), 4, 'X'); put(r.choice(IVY), M @ Matrix.Diagonal((.8, .9, 1, 1)))
    for i in range(1, 7):
        for z in (6.75, 11.95):
            for j in range(2):
                if r.random() < .8: put(r.choice(FERNS), Matrix.Translation((x0 + i * PITCH + r.uniform(.1, FIN - .1), inner(z) - .02 + r.uniform(0, .2), z)) @ Matrix.Rotation(r.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(r.uniform(.9, 1.4), 4))
    for i in range(60): x = r.uniform(3, 60); put(r.choice(FERNS), Matrix.Translation((x, SILL[0] - r.uniform(.1, .8), SILL[1] - .1)) @ Matrix.Rotation(r.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(r.uniform(.8, 1.5), 4))
    # cloth under the ridge
    for x, y, z, l, w in ((14.5, 2.6, 17.2, 3.4, 1.5), (19.5, 3.6, 14.6, 3.6, 1.3), (26.0, 2.4, 17, 4.4, 1.4), (33.0, .8, 20, 5.0, 1.4), (47, 1.2, 20, 5, 1.5), (62, 1.2, 20, 5, 1.5)): cloth(r, s.banner, Vector((x, y, z)), Vector((x + 4.2, y - 2.6, z - 5.0)), w, l)
    # leaves on the floor and in the air
    v, f = [], []
    for i in range(520):
        a = r.random(); x, y, z = 1.5 + 60 * a * a, r.uniform(-5.4, 4.2), .012
        if i > 440: z = r.uniform(.5, 13)
        d = r.uniform(0, 6.28); c = Vector((x, y, z)); u = Vector((math.cos(d), math.sin(d), 0 if i <= 440 else r.uniform(-.8, .8))) * .055; w = Vector((-math.sin(d), math.cos(d), .1 if i <= 440 else r.uniform(-.8, .8))) * .028; b = len(v); v += [c - u, c + w, c + u, c - w]; f.append((b, b + 1, b + 2, b + 3))
    put(mesh_of('fallen leaves', v, f, s.gold), Matrix())
    b = Part('board'); X, z = 23.6, 4.5; b.box(X, -4.6, z, X + .22, -.9, z + 1.25, s.steel); b.bar((X + .1, -4.4, z + 1.2), (X + .1, -5.6, z + 2.6), .10, s.steel); b.bar((X + .1, -1.2, z + 1.2), (X + .1, -4.6, z + 4.6), .05, s.steel); b.box(X - .02, -4.5, z + .06, X, -1.0, z + 1.19, k.dark); b.done(); q = Matrix.Translation((X - .03, -2.75, z)) @ Matrix.Rotation(PI / 2, 4, 'Z'); amber = glow('amber', (1.0, .50, .12), 5.0, uneven=0); k.word("DARWIN'S GATE", q @ Matrix.Translation((0, 0, .74)), .36, amber, wide=3.2, deep=.01); k.word('LIGHT 12:40 - 14:10', q @ Matrix.Translation((0, 0, .20)), .40, amber, wide=3.2, deep=.01)
    fl = [bird(r, k.dark) for _ in range(5)]
    for x, y, z in ((13.5, 4.6, 7.6), (14.2, 4.0, 8.3), (15.0, 5.2, 8.0), (15.9, 3.7, 9.2), (17.5, 4.4, 8.8), (19, 2.6, 10.4), (22, 1.5, 11.2), (12.2, 5.6, 6.7), (26, 2.2, 12.0), (24.5, 0.6, 9.6), (11.6, 3.6, 5.4)): put(r.choice(fl), Matrix.Translation((x, y, z)) @ Matrix.Rotation(r.uniform(-.7, .9), 4, 'Z') @ Matrix.Rotation(r.uniform(-.4, .4), 4, 'X') @ Matrix.Scale(1.5, 4))
    folk(k, r)
    haze(-20, 190, WALL0[0] - 2, 11.8, -.4, TOP + 2, float(arg.get('haze', .006)), float(arg.get('ahead', .0)))
    if not NIGHT:
        L = light('SUN', (0, 0, 0), (float(arg.get('sx', .18)), -.70, -.68), float(arg.get('sun', 17)), (1.0, .76, .45), .012); sky = light('AREA', (70, 20, 46), (70, 19, 0), float(arg.get('sky', 15000)), (.42, .60, 1.0), 1); sky.data.shape = 'RECTANGLE'; sky.data.size = 190; sky.data.size_y = 17; sky.visible_camera = False
    else:
        for i in range(12):
            if i % 4 == 2: continue
            x = x0 + FIN + 3.1 + i * PITCH; light('SPOT', (x - 6, FAR - 4, 27), (x + 1.5, 0, 0), 90000, (.62, .80, 1.0), .8, 15, .25)
        for i in range(18):
            x = x0 + FIN + 3.1 + i * PITCH; g = light('AREA', (x, 5.0, 2.45), (x, 4.9, 0), 330, (.85, .20, .90), 1); g.data.shape = 'RECTANGLE'; g.data.size = 5.6; g.data.size_y = .22; u = light('SPOT', (x - 4.45, 5.9, 1.2), (x - 4.45, 3.2, 14), 2600, (1.0, .60, .28), .2, 46, .7)
            b = light('AREA', (x, SEAT - .10, .20), (x, SEAT + 3, -.4), 190, (1.0, .66, .34), 1); b.data.shape = 'RECTANGLE'; b.data.size = 8.4; b.data.size_y = .08
            if i % 7 in (2, 6): a = light('AREA', (x0 - 4.6 + i * PITCH + 5.0, WALL0[0] - .4, 2.9), (x0 - 4.6 + i * PITCH + 5.0, WALL0[0] + 2.2, 0), 620, (1.0, .62, .30), 1); a.data.shape = 'RECTANGLE'; a.data.size = 5.4; a.data.size_y = .5; a.visible_camera = False
    m = lambda n, d: float(arg.get(n, d))
    shoot(OUT, (0, m('y', -3.0), m('z', 1.42)), (10, m('y', -3.0), m('z', 1.42)), m('lens', 21.5), (W, H), S, (-m('dx', .20), m('dy', .115)), (.20, .25, .36) if not NIGHT else (.03, .05, .07), 20, 190, m('mist', .5), int(arg.get('paint', 0)), m('bloom', .5), m('ev', -.25 if not NIGHT else .35))


def folk(k, r):
    """People where the light falls, and one who looks after what grows."""
    for kind, i, x, y, yaw, dye in (('stand', 2, 12.6, 1.4, -2.2, 0), ('stand', 3, 12.9, .3, 1.9, 4), ('walk', 5, 20.5, 2.6, PI, 3), ('walk', 2, 17.2, -1.0, PI, 1), ('walk', 9, 24.0, -.6, 0, 5), ('walk', 6, 27.5, 1.5, PI, 2), ('walk', 10, 33, .2, 0, 6), ('walk', 0, 38, 1.8, PI, 0), ('walk', 12, 45, -.8, PI, 2), ('walk', 3, 52, .9, 0, 1), ('walk', 7, 60, 1.6, PI, 5), ('stand', 0, 22.6, 3.4, -1.7, 3), ('walk', 11, 71, 0, PI, 3), ('walk', 4, 83, 1, 0, 1)): person(kind, i, x, y, 0, yaw, dye)
    for i, x in ((1, 10.4), (2, 19.2), (0, 28.6), (4, 29.5)): person('sit', i, x, SEAT - .12, .06, PI / 2, i + 1)
    person('work', 2, 15.4, 3.80, 0, PI / 2, 1)


# ---------------------------------------------------------------- outside: the end of the Bimini Line

GATE, AHEAD = (508.0, 118.0, -170.0), (.99830, .05823)   # on the floor in the mouth, and which way it goes in (x, z)


def land(X, Y): return ground(GATE[0] + X * AHEAD[0] + Y * AHEAD[1], GATE[2] + X * AHEAD[1] - Y * AHEAD[0]) - GATE[1]


def rocky(X, Y, steep=1.0):
    a = mnoise.hetero_terrain(Vector((X * .055, Y * .055, 3.1)), .9, 2.1, 5, .75, noise_basis='VORONOI_F2F1'); return (a * 1.5 + mnoise.noise(Vector((X * .19, Y * .19, 7.7))) * .9 - 1.0) * (.5 + 1.5 * steep)


def sheet(name, x0, x1, y0, y1, step_, fn, m, drop=None):
    nx, ny = int((x1 - x0) / step_) + 1, int((y1 - y0) / step_) + 1; v = [(x0 + i * step_, y0 + j * step_, fn(x0 + i * step_, y0 + j * step_)) for j in range(ny) for i in range(nx)]
    f = [(j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i) for j in range(ny - 1) for i in range(nx - 1) if drop is None or not drop(x0 + (i + .5) * step_, y0 + (j + .5) * step_)]; return put(mesh_of(name, v, f, m), Matrix())


def tower(p, k, x, z, sx, sz, base, high, rn, near=True):
    """A tower of the game where it stands."""
    dx, dz = x - GATE[0], z - GATE[2]; X, Y = dx * AHEAD[0] + dz * AHEAD[1], dx * AHEAD[1] - dz * AHEAD[0]; M = Matrix.Translation((X, Y, base - GATE[1] - 30)) @ Matrix.Rotation(math.atan2(AHEAD[1], AHEAD[0]), 4, 'Z'); hh = min(high, 1200); a = sx / 2
    p.box(-a, -a, 0, a, a, hh, k.heavy, M); p.box(-a - .8, -a - .8, 0, a + .8, a + .8, 44, k.wall[2], M)
    for e in range(5): u = -a + (e + .5) * sx / 5; [p.box(*((u - 1.6, sg * a - .9, 0, u + 1.6, sg * a + .9, hh) if ax == 0 else (sg * a - .9, u - 1.6, 0, sg * a + .9, u + 1.6, hh)), k.wall[2], M) for sg in (-1, 1) for ax in (0, 1)]
    for _ in range(170 if near else 60): c = rn.randrange(4); u = rn.uniform(-a + 2, a - 4); zz = rn.uniform(34, min(hh, 420)); w2 = rn.uniform(1.6, 5); p.box(*(((u, -a - 1.0, zz, u + w2, -a - .85, zz + 1.7), (u, a + .85, zz, u + w2, a + 1.0, zz + 1.7), (-a - 1.0, u, zz, -a - .85, u + w2, zz + 1.7), (a + .85, u, zz, a + 1.0, u + w2, zz + 1.7))[c]), k.lit, M)


def stone_finch(m, at, size, beak):
    """A finch cut from one block, in flat planes: it sits and looks along +x."""
    s, n = size, 9; b = beak; line = [(-1.28, .16, .11, .03), (-.74, .40, .16, .09), (-.46, .55, .30, .25), (-.12, .70, .42, .43), (.17, .93, .40, .41), (.31, 1.15, .32, .31), (.40, 1.34, .28, .27), (.55, 1.41, .20, .19), (.66, 1.40, .09 + .07 * b, .08 + .10 * b), (1.02 - .14 * b, 1.33, .012, .012)]; v = []
    for i, (x, z, ry, rz) in enumerate(line):
        q0, q1 = line[max(0, i - 1)], line[min(len(line) - 1, i + 1)]; tx, tz = q1[0] - q0[0], q1[1] - q0[1]; L = math.hypot(tx, tz); tx, tz = tx / L, tz / L
        if i >= len(line) - 3: tx, tz = 1.0, -.1
        for j in range(n): a = 2 * PI * (j + .5) / n; v.append(Vector((x - tz * rz * math.sin(a), ry * math.cos(a), z + tx * rz * math.sin(a))) * s)
    f = [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(len(line) - 1) for i in range(n)] + [tuple(range(n)), tuple(range(len(v) - 1, len(v) - n - 1, -1))]; p = Part('finch'); p.add([at @ q for q in v], f, m)
    for sg in (-1, 1): p.prism([(-1.02 * s, .28 * s), (-.42 * s, .36 * s), (.10 * s, .66 * s), (.16 * s, .98 * s), (-.10 * s, 1.02 * s), (-.44 * s, .74 * s)], sg * .34 * s, sg * .45 * s, m, at, axis='y'); p.box(-.16 * s, sg * .15 * s - .05 * s, 0, -.05 * s, sg * .15 * s + .05 * s, .36 * s, m, at); p.box(-.24 * s, sg * .15 * s - .09 * s, 0, .14 * s, sg * .15 * s + .09 * s, .07 * s, m, at); p.box(.44 * s, sg * .20 * s, 1.40 * s, .52 * s, sg * .27 * s, 1.47 * s, m, at)
    return p.done(bevel=.02 * s)


def gate():
    global IVY, FERNS, TREES, CROCUS
    r = random.Random(7); sc = begin((.27, .345, .375), 1.0 if not NIGHT else .10); k = Kit(); k.street_power = 2600; s = Stone(k); s.moss = tuff('moss', (.10, .10, .06), moss=.9, flat=True); R = rock('rock', frost=.25, moss=.35)
    IVY = [ivy_mat(r, s.ivy, 2.5, 3.4, 1100) for _ in range(3)]; FERNS = [nest_fern(r, s.fern) for _ in range(3)]; TREES = [tree_fern(r, s.frond, s.dark, h, 17, L) for h, L in ((2.2, 2.3), (3.6, 2.6), (5.0, 2.9), (6.4, 3.0))]; CROCUS = [crocus(r, s.petal, s.fern, s.thread) for _ in range(3)]
    TOPZ = 38.0; N_, S_ = 27.0, -19.5; hole = lambda X, Y: (-4 < X < 205 and SILL[0] - 2 < Y < FAR + 2) or (-6 < X < 30 and S_ - 2 < Y < 34) or (X < 2 and -12 < Y < 14)
    street = lambda X: min(0.0, X * .08)
    def hill(X, Y):
        z = land(X, Y); z += rocky(X, Y) * min(1, max(0, (z - 6) / 25)); return street(X) - .7 if X < 3 and abs(Y) < 24 else z
    sheet('slope', -70, 230, -150, 190, 2.0 if FINE else 2.6, hill, R, hole); sheet('island', -400, 900, -900, 900, 12.0, lambda X, Y: land(X, Y) + rocky(X, Y) * 1.5, R, lambda X, Y: -66 < X < 226 and -146 < Y < 186)
    # the mountain cut open: the gallery in it, over it the mass it props up, beside it the rift
    p = Part('front'); tri = lambda o, z: (WALL0[0] - o + (WALL1[0] - WALL0[0]) * z / TOP, z)
    p.prism([(S_, -6), (tri(.4, 0)[0], -6), tri(.4, 0), (-.3, TOP + .4), (-.3, TOPZ), (S_, TOPZ)], 0, 26, s.wall); p.prism([(-.4, TOP + .2), (5.7, TOP + .2), (5.7, TOPZ + 3), (-.4, TOPZ + 3)], -.6, 210, s.wall); p.box(24, S_, 20, 210, 0, 120, s.cliff)
    z = 0.0
    while z < TOPZ: # what the saw left of the front, step over step
        h = r.choice((2.4, 3.6, 4.8)); y = S_
        while y < -2:
            w = r.choice((2.9, 4.3, 5.7)); y1 = min(y + w, tri(.9, min(z + h, TOP))[0] if z < TOP else -.4)
            if y1 - y > .8: p.box(-r.choice((.05, .3, .6, .9)), y, z, .5, y1, min(TOPZ, z + h), s.wall)
            y += w
        z += h
    # the frame of the mouth: two leaning blocks, a beam that ties them, the name on it
    p.prism([(FOOT[0] - .5, 0), (FOOT[0] + DEEP + .6, 0), (HEAD[0] + DEEP + 1.0, TOP + 1.6), (HEAD[0] - .9, TOP + 1.6)], -3.2, 1.2, s.rib); p.prism([tri(3.4, 0), tri(-.35, 0), (.25, TOP + 1.6), (-3.4, TOP + 1.6)], -3.2, 1.2, s.rib); p.box(-3.8, -4.6, TOP + 1.0, 1, 6.6, TOP + 4.4, s.rib)
    for z in (4.5, 9.5, 14.5):
        a = inner(z); p.prism([(a - .62, z), (a + DEEP + .7, z), (a + DEEP + .6, z + .45), (a - .75, z + .45)], -3.35, 1, s.brass); b = tri(0, z)[0]; p.prism([(b - 3.5, z), (b + .45, z), (b + .60, z + .45), (b - 3.4, z + .45)], -3.35, 1, s.brass)
    p.done(bevel=.05); big = glow('name', (1.0, .62, .26), 7.0, uneven=0); k.word("DARWIN'S GATE", Matrix.Translation((-3.86, 1.0, TOP + 1.75)) @ Matrix.Rotation(PI / 2, 4, 'Z'), 1.75, big, wide=10.4, deep=.10)
    for y, b, sg in ((-13.2, .05, 1), (13.6, 1.0, -1)): e = Part('pedestal'); e.box(-7.4, y - 1.9, -2, -2.6, y + 1.9, 3.0, s.rib); e.box(-7.7, y - 2.2, 2.7, -2.3, y + 2.2, 3.2, s.rib); e.done(bevel=.06); stone_finch(s.carved, Matrix.Translation((-5.0, y, 3.2)) @ Matrix.Rotation(sg * math.radians(118), 4, 'Z'), 3.5, b); [light('SPOT', (-7.4, y + a, 3.5), (-4.6, y, 7.0), 420, (1.0, .62, .30), .15, 80, .6) for a in (-1.7, 1.7)]
    v, f = [], []
    for i in range(15): t = i / 14; x = -1.25 - .35 * math.sin(t * 7) * t; v += [(x, -15.6, 33 - 19 * t), (x - .12, -14.0, 33 - 19 * t), (x, -12.4, 33 - 19 * t)]
    for i in range(14): f += [(i * 3, i * 3 + 1, i * 3 + 4, i * 3 + 3), (i * 3 + 1, i * 3 + 2, i * 3 + 5, i * 3 + 4)]
    put(mesh_of('banner', v, f, s.banner, True), Matrix()); e = Part('windows'); e.box(-1.6, -15.9, 32.9, -.5, -12.1, 33.3, k.iron)
    for y, z in ((-9.6, 26.2), (-7.4, 26.2), (-9.6, 30.4), (-5.2, 30.4), (-17.8, 24), (-17.8, 28.2), (-8.4, 34), (-11, 22), (2.4, 30.4), (4.2, 34)): e.box(-1.05, y - .5, z, -.86, y + .5, z + 1.5, k.lit); e.box(-1.2, y - .7, z - .22, -.7, y + .7, z, s.rib); e.box(-1.2, y - .7, z + 1.5, -.7, y + .7, z + 1.72, s.rib)
    for y in (-10.9, -18.9): e.tube([(-1.2, y, 0), (-1.2, y, 36)], .28, k.pipe[1], None, 10, 3.0, k.iron); e.tube([(-1.1, y + .7, 0), (-1.1, y + .7, 28)], .12, k.pipe[0], None, 8, 2.4, k.iron)
    e.done(); a = light('AREA', (3, 0, 9), (-22, 0, -3), 3600 if not NIGHT else 1200, (1.0, .66, .34), 8); a.visible_camera = False
    # the gallery and the rift behind it, as in the garden
    n = 12; x0 = 1.2; q = random.Random(4); f = Part('floor'); f.box(-4, WALL0[0] - 1, -.5, 130, 6, 0, s.floor); [f.box(-4, a, -.01, 130, b, .004, m) for a, b, m in ((2.35, 2.95, s.band), (-2.35, -1.75, s.band), (-4.95, -3.55, s.mosaic))]; f.done(); c = Part('ridge'); c.prism([(-1.0, TOP - .5), (1.6, TOP - .5), (5.6, TOP + .3), (5.6, TOP + 1.2), (-2, TOP + 1.2)], 1, 130, s.rib); c.done()
    for i in range(2): o = bay_of_fins(k, s, q); again(o, [x0 + (i + 2 * j) * PITCH for j in range(0, 8)]); [bpy.data.objects.remove(z) for z in o]
    o = bay_of_sill(k, s, q, FIN, PITCH); again(o, [x0 + j * PITCH for j in range(0, n)]); [bpy.data.objects.remove(z) for z in o]
    for i, kd in enumerate(('relief', 'relief', 'room')): o = bay_of_wall(k, s, q, 0, kd, i); again(o, [x0 + (i + 3 * j) * PITCH for j in range(0, 4)]); [bpy.data.objects.remove(z) for z in o]
    rift(k, s, r, 4, 170, 46); mirrors(k, s, 9, 14)
    w = Part('garden wall'); w.box(-1.4, 12, -4, .2, 31, 2.4, s.wall); w.box(-1.6, 12, 2.4, .4, 31, 2.75, s.rib); w.rail([(-.6, 12.2, 2.7), (-.6, 31, 2.7)], k.iron, None, 1.8, 1.2); w.done(bevel=.04)
    for i in range(12): light('SPOT', (4 + i * PITCH, FAR - 4, 24.5), (7.5 + i * PITCH, 0, 0), 170000 if not NIGHT else 50000, (1.0, .68, .36) if not NIGHT else (.62, .80, 1.0), .5, 19, .25)
    a = light('AREA', (60, 21, 44), (60, 20, 0), 60000 if not NIGHT else 2000, (.80, .86, 1.0), 30); a.data.shape = 'RECTANGLE'; a.data.size = 130; a.data.size_y = 14; a.visible_camera = False
    # on the rim: the mirrors that stand in the sun, and what they send down
    star, beam = glow('star', (1.0, .86, .62), 9.0, uneven=0), shaft('beam', (1.0, .84, .58), 1.6); e = Part('stars')
    eye = (-45, -6.2)
    for i in range(24):
        Y = -60 + i * 11.5; X = max(range(120, 460, 5), key=lambda a: (land(a, Y) + rocky(a, Y) - eye[1]) / (a - eye[0])); z = land(X, Y) + rocky(X, Y) + 12; M = Matrix.Translation((X, Y, z)) @ (Vector((-60 + (i % 3) * 14, 0, 60)) - Vector((X, Y, z))).to_track_quat('Z', 'X').to_matrix().to_4x4(); e.box(-2.3, -2.3, 0, 2.3, 2.3, .1, star if not NIGHT else k.iron, M); e.box(-2.8, -2.8, -.5, 2.8, 2.8, 0, k.iron, M); e.bar((X, Y, z - 14), (X, Y, z), .9, k.iron)
        if NIGHT or i >= 16 or i % 2: continue
        # the slope is in the way of the garden: a second mirror on the lip of the rift drops the light to the third, over the floor
        a = 8.9 + i * PITCH; top = Vector((a, 30.5, land(a, 34) + 9)); cone((X, Y, z), top, 1.0, .9, beam, 14); cone(top, (a, FAR - 3.4, 25), .9, .8, beam, 14); e.box(-1.5, -1.5, -.1, 1.5, 1.5, .1, k.iron, Matrix.Translation(top) @ Matrix.Rotation(.6, 4, 'X')); e.bar(top - Vector((0, 0, .2)), top + Vector((0, 4, -9)), .4, k.iron)
    e.done()
    # the street up to it: slabs, a gutter on either side that the garden feeds, houses to the feet of the towers
    g = Part('street'); m = Part('kerbs')
    for i in range(34): X = -68 + i * 2; g.prism([(X, street(X) - .5), (X + 2, street(X + 2) - .5), (X + 2, street(X + 2)), (X, street(X))], -5.2, 4.9, k.paving, axis='y'); m.prism([(X, street(X) - .5), (X + 2, street(X + 2) - .5), (X + 2, street(X + 2) + .14), (X, street(X) + .14)], 6.2, 12, k.floor, axis='y'); m.prism([(X, street(X) - .5), (X + 2, street(X + 2) - .5), (X + 2, street(X + 2) + .14), (X, street(X) + .14)], -12, -6.5, k.floor, axis='y')
    for y in (5.55, -5.85):
        for i in range(33): X = -66 + i * 2; q2 = Matrix.Translation((X, 0, street(X))) @ Matrix.Rotation(-math.atan(.08), 4, 'Y'); k.gutter(m, 0, 2.02, y, q2, .8, -.02, .14)
    g.done(); m.done(); SH = ('BROTH', 'SEEDS', 'BEDS', 'TEA', 'WIRE', 'LAMPS', 'BOOTS', 'SOUP')
    sh = lambda n, sd: tuple((random.Random(sd * 9 + i).choice(('counter', 'counter', 'shut', 'door')), SH[(sd + i) % len(SH)]) for i in range(n))
    for X, bays, w_, fl, sd in ((-62, 4, 3.3, 3, 21), (-48.4, 3, 3.2, 4, 22), (-38.6, 4, 3.1, 3, 23), (-26.0, 3, 3.2, 2, 24)): L = bays * w_; k.house(Matrix.Translation((X + L, 11.2, street(X + L / 2) + .1)) @ Matrix.Rotation(PI, 4, 'Z'), bays, w_, fl, 9.0, sd, arcade=3.0, ground=3.9, shops=sh(bays, sd) if sd != 23 else (('counter', 'SEEDS'), ('counter', 'BROTH'), ('door', 'BEDS'), ('counter', 'LAMPS')), canopy=None if sd != 23 else 'THE GARDEN', lit=.55, pods=.3, cages=.3, big=True)
    for X, bays, w_, fl, sd in ((-64, 4, 3.3, 3, 31), (-50.6, 3, 3.3, 4, 32), (-40.4, 4, 3.0, 3, 33), (-28.2, 3, 3.2, 2, 34)): L = bays * w_; k.house(Matrix.Translation((X, -11.6, street(X + L / 2) + .1)), bays, w_, fl, 9.0, sd, arcade=3.0, ground=3.9, shops=sh(bays, sd) if sd != 33 else (('counter', 'TEA'), ('door', 'ROOMS'), ('counter', 'WIRE'), ('counter', 'BOOTS')), canopy=None if sd != 32 else 'BATHS', lit=.55, pods=.3, cages=.3, big=True)
    t = Part('towers'); rn = random.Random(3)
    for x, zc, sx, sz, y0, high in json.load(open(BUILD + 'towers.json')):
        if math.hypot(x - 508, zc + 170) < 420 and x > 420: tower(t, k, x, zc, sx, sz, y0, high, rn)
    t.done(); e = Part('lamps'); [k.lampost(e, 0, 0, Matrix.Translation((X, y, street(X) + .1)) @ Matrix.Rotation(0 if y < 0 else PI, 4, 'Z'), 5.0, 1.5) for X, y in ((-33, 5.9), (-17, -6.3), (-14, 5.9))]; [k.clutter(e, 0, 0, Matrix.Translation((X, y, street(X) + .14)), r, 6, 1.0) for X, y in ((-40, -6.9), (-31, 7.0), (-22, -7.2))]; e.done()
    for i in range(15): X = r.uniform(-60, -22); w2 = Part('wire'); w2.wire((X, 9.5, street(X) + r.uniform(7, 12)), (X + r.uniform(-6, 6), -9.5, street(X) + r.uniform(7, 12)), k.dark, .6, .022); w2.done()
    for kind, i, X, y, yaw, dye in (('walk', 5, -39.5, .6, 0, 3), ('walk', 2, -36.5, -2.4, PI, 1), ('walk', 9, -33, 2.0, 0, 5), ('stand', 2, -30.5, -3.9, 1.0, 0), ('stand', 3, -29.7, -3.2, -2.0, 4), ('walk', 6, -27, .4, PI, 2), ('walk', 10, -23, 2.7, 0, 6), ('walk', 0, -20, -1.4, 0, 0), ('walk', 12, -15, 1.0, PI, 2), ('walk', 3, -11, -2.2, 0, 1), ('walk', 7, -7, 2.4, PI, 5), ('walk', 11, -2, -.4, 0, 3), ('walk', 4, 5, 1.8, PI, 1), ('walk', 1, 12, -1.2, 0, 4), ('walk', 8, 20, .8, PI, 2), ('stand', 0, -5.6, 5.0, 2.8, 3), ('stand', 5, -4.4, -5.2, 3.2, 6), ('walk', 13, 30, 0, 0, 5)): person(kind, i, X, y, street(X), yaw, dye)
    m = lambda n, d: float(arg.get(n, d)); X = m('x', -45); shoot(OUT, (X, m('y', -2.6), street(X) + m('z', 1.6)), (X + 10, m('y', -2.6), street(X) + m('z', 1.6)), m('lens', 19), (W, H), S, (-m('dx', -.02), m('dy', .215)), (.23, .30, .33) if not NIGHT else (.03, .05, .07), 30, 460, m('mist', .82), int(arg.get('paint', 0)), m('bloom', .6), m('ev', .9))


# ---------------------------------------------------------------- the way out: the last bays stand free over the ice

def dawn(low=(1.0, .46, .20), mid=(.34, .27, .34), high=(.055, .085, .16), power=1.0):
    """A sky that is lightest where it meets the ice."""
    w = bpy.context.scene.world.node_tree; up = N(w, 'ShaderNodeSeparateXYZ', i={0: N(w, 'ShaderNodeNewGeometry').outputs['Incoming']}).outputs[2]; up = mth(w, 'MULTIPLY', up, -1.0); c = mix(w, step(w, up, .0, .16), low, mid); c = mix(w, step(w, up, .10, .62), c, high); b = w.nodes['Background']; w.links.new(c, b.inputs[0]); b.inputs[1].default_value = power


OUT_ = (1174.0, 100.0, -131.2)


def sea():
    """The sun comes up over the ice and looks into the gallery."""
    global IVY, FERNS, CROCUS, GATE
    GATE = OUT_; r = random.Random(17); sc = begin((.42, .40, .44), .9 if not NIGHT else .12); dawn(power=float(arg.get('dawn', .42))); k = Kit(); k.street_power = 1500; s = Stone(k); R = rock('rock', frost=.5, moss=.15)
    IVY = [ivy_mat(r, s.ivy, 2.5, 3.4, 700)]; FERNS = [nest_fern(r, s.fern) for _ in range(3)]; CROCUS = [crocus(r, s.petal, s.fern, s.thread) for _ in range(3)]
    n = 6; x0 = -n * PITCH + FIN * 0; q = random.Random(4) # the mouth is at X = 0
    f = Part('floor'); f.box(x0 - 20, WALL0[0] - 1, -.8, .6, 6.2, 0, s.floor); [f.box(x0 - 20, a, -.01, .6, b, .004, m) for a, b, m in ((2.35, 2.95, s.band), (-2.35, -1.75, s.band), (-4.95, -3.55, s.mosaic), (-3.50, -3.38, s.brass))]
    f.box(.6, -15, -.9, 4, 17, -.02, s.floor); [f.box(4 + i * .5, -2.4, -3.4, 4.6 + i * .5, 13, -.02 - (i + 1) * .30, s.plinth) for i in range(8)]; f.box(4, 13, -3.4, 8, 17, .25, s.plinth); f.box(4, -15, -3.4, 13.4, -2.4, -.02, s.floor); f.box(13.4, -15, -3.4, 13.9, -2.4, .10, s.plinth); f.box(4, -2.4, -3.4, 13.9, -2.0, .10, s.plinth); f.box(8, -15, -3.4, 22, 17, -2.42, s.floor); f.box(21.6, -15.4, -4, 22.6, 17.4, -2.2, s.plinth); f.box(.6, 16.4, -4, 22, 17.4, .22, s.plinth); f.box(.6, -15.4, -4, 22, -14.4, .22, s.plinth); f.done(bevel=.02)
    for i in range(2): o = bay_of_fins(k, s, q, False); again(o, [x0 + (i + 2 * j) * PITCH for j in range(0, 3)] + ([0 - FIN * .0] if i == 0 else [])); [bpy.data.objects.remove(z) for z in o]
    o = bay_of_sill(k, s, q, FIN, PITCH); again(o, [x0 + j * PITCH for j in range(0, n)]); [bpy.data.objects.remove(z) for z in o]
    for i, kd in enumerate(('relief', 'relief', 'room')): o = bay_of_wall(k, s, q, 0, kd, i + 3); again(o, [x0 + (i + 3 * j) * PITCH for j in range(0, 2)]); [bpy.data.objects.remove(z) for z in o]
    c = Part('ridge'); c.prism([(-1.0, TOP - .5), (1.6, TOP - .5), (5.6, TOP + .3), (5.6, TOP + 1.2), (-2, TOP + 1.2)], x0 - 20, 3.6, s.rib); c.box(x0 - 20, -.55, TOP - 1.9, 1, .75, TOP - 1.82, s.steel); [c.rail([(x0 + i * 9, y, TOP - 1.82) for i in range(n + 1)], s.steel, None, 1.0, 1.5) for y in (-.55, .75)]; c.tube([(x0 - 20, .1, TOP - 2.1), (2, .1, TOP - 2.1)], .15, k.pipe[1], None, 8, 4.5, s.steel)
    c.prism([(WALL0[0] - 2.6, 0), (WALL0[0] + .9, 0), (WALL1[0] + .5, TOP + .8), (WALL1[0] - 3.2, TOP + .8)], -.2, 3.0, s.rib); c.prism([(FOOT[0] - .5, 0), (FOOT[0] + DEEP + .6, 0), (HEAD[0] + DEEP + 1.0, TOP + .8), (HEAD[0] - .7, TOP + .8)], -.2, 3.0, s.rib); c.done(bevel=.05)
    m = Part('rock over it'); m.box(x0 - 30, -60, TOP + 1.1, -16, 7, 90, s.cliff); m.box(x0 - 30, -60, -4, -2, WALL0[0] - 3.4, TOP + 2, s.dark); m.box(x0 - 30, 12, -4, -30, 40, 60, s.cliff); m.done()
    # the slope it stands on, the ice, the towers in it
    sheet('slope', -60, 170, -160, 200, 2.6, lambda X, Y: min(land(X, Y) + rocky(X, Y) * .6, -4.4 if -20 < X < 26 and -19 < Y < 21 else 999), R, lambda X, Y: X < -14 and -12 < Y < 22)
    m2, t = _tree('ice'); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; v = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .0055}, feature='DISTANCE_TO_EDGE').outputs[0]; v2 = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .021}, feature='DISTANCE_TO_EDGE').outputs[0]
    c = mix(t, step(t, noise(t, p, .004, 5.0), .35, .65), (.13, .19, .23), (.40, .46, .49)); c = mix(t, mth(t, 'SUBTRACT', 1.0, step(t, v, .02, .075)), c, (.012, .026, .034)); c = mix(t, mth(t, 'MULTIPLY', mth(t, 'SUBTRACT', 1.0, step(t, v2, .02, .08)), .6), c, (.03, .06, .075)); ice = out(t, N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': .8, 'Specular IOR Level': .12}).outputs[0], m2)
    sp = Part('sea'); z = 45 - GATE[1]; sp.add([(40, -7000, z), (9000, -7000, z), (9000, 7000, z), (40, 7000, z)], [(0, 1, 2, 3)], ice); sp.done(); t = Part('towers'); rn = random.Random(3)
    for x, zc, sx, sz, y0, high in json.load(open(BUILD + 'towers.json')):
        if x > 1080 and math.hypot(x - 1174, zc + 131) < 3300: tower(t, k, x, zc, sx, sz, y0, high, rn, math.hypot(x - 1174, zc + 131) < 700)
    t.done()
    far_ = Part('traffic'); lw, lr = glow('head', (1.0, .80, .55), 14.0, uneven=0), glow('tail', (1.0, .16, .06), 9.0, uneven=0)
    for i in range(90): a = r.random(); x = 330 + 620 * a; y = 150 - 210 * a + r.uniform(-9, 9) + 60 * math.sin(a * 5); z = -18 + r.choice((0, 9, 18)) + r.uniform(-1, 1); far_.box(x, y - .9, z, x + 1, y + .9, z + .7, lw if i % 2 else lr)
    far_.done()
    # the terrace: a rail, benches, a stall, steps that lead on to both sides
    e = Part('terrace')
    for a, b in (((22.1, -14.9, -2.2), (22.1, 16.9, -2.2)), ((.8, 16.9, .22), (8, 16.9, .22)), ((.8, -14.9, .22), (8, -14.9, .22)), ((8, 16.9, .22), (22.1, 16.9, .22)), ((8, -14.9, .22), (22.1, -14.9, .22))): e.rail([a, b], k.rust, None, 1.05, 1.1, .06)
    for y in (-8.5, 9.5): e.box(18.2, y - 2.4, -2.42, 19.1, y + 2.4, -1.92, s.plinth); e.prism([(17.2, -2.42), (20.0, -2.42), (19.8, -1.75), (17.4, -1.75)], y - 6.6 if y < 0 else y + 3.4, y - 3.4 if y < 0 else y + 6.6, s.bed, axis='y')
    e.done(bevel=.02); q2 = Matrix.Translation((10.2, -7.6, -.02)) @ Matrix.Rotation(PI * .5, 4, 'Z'); h = Part('stall'); k.shop(h, 0, 4.2, 0, 2.35, q2, r, 'counter', 'TEA'); h.box(-.1, -2.0, 2.45, 4.3, .8, 2.6, k.tin[1], q2); h.prism([(.5, 2.62), (1.9, 2.36), (1.9, 2.42), (.5, 2.7)], -.2, 4.4, k.tin[0], q2); [k.stool(h, .6 + j * .8, 1.2, q2) for j in range(5)]; h.rail([(3.7, -9.4, 0), (3.7, 5.0, 0)], k.rust, q2 @ Matrix.Rotation(-PI * .5, 4, 'Z') @ Matrix.Translation((0, 0, 0)), 1.05, 1.1, .06) if False else None; h.done()
    l = Part('lamps'); [k.lampost(l, 0, 0, Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, 'Z'), 4.8, 1.3) for x, y, z, a in ((15, -13.5, -2.4, 0), (15, 15.2, -2.4, PI))]; l.done()
    for i in range(70): x, y = r.uniform(17.8, 19.4), r.choice((r.uniform(-14.8, -12.2), r.uniform(13.2, 15.8))); put(r.choice(CROCUS), Matrix.Translation((x, y, -1.8)) @ Matrix.Scale(1.4, 4))
    for kind, i, X, y, z, yaw, dye in (('walk', 5, -9.0, 1.9, 0, 0, 3), ('walk', 2, -4.6, -1.7, 0, PI, 1), ('walk', 9, 2, .9, 0, PI, 5), ('stand', 2, 2.2, 4.4, 0, -.6, 0), ('stand', 3, 3.0, 3.6, 0, 2.4, 4), ('walk', 6, 9.4, -1.8, -2.42, 0, 2), ('stand', 1, 21.2, -.6, -2.42, 0, 0), ('stand', 4, 21.2, .4, -2.42, .3, 2), ('stand', 0, 21.2, -5.4, -2.42, -.3, 3), ('walk', 12, 16, -3, -2.42, PI, 2), ('walk', 3, 17, 3.5, -2.42, 1.2, 1), ('stand', 5, 21.2, 7.0, -2.42, .1, 6), ('walk', 0, 15.5, 7.6, -2.42, -1.3, 0), ('stand', 6, 8.0, -3.1, -.02, -.5, 5)): person(kind, i, X, y, z, yaw, dye)
    for i, j in ((1, 0), (3, 2)): p_ = q2 @ Vector((.6 + j * .8, 1.28, 0)); person('sit', i, p_.x, p_.y, p_.z + .16, 0, i)
    p_ = q2 @ Vector((2.0, -.8, .1)); person('work', 0, p_.x, p_.y, p_.z, PI, 6)
    for i, y, j in ((1, 5.8, 0), (2, 6.7, 0), (4, 2.4, 0), (1, 8.8, 1), (0, 9.6, 1), (3, -.6, 1)): person('sit', i, 4.55 + j * .5, y, -.02 - (j + 1) * .30 - .44, 0, i + 1)
    for i, X in ((2, -12.2), (0, -3.2), (4, -2.3)): person('sit', i, X, SEAT - .12, .06, PI / 2, i + 1)
    for i, y in ((3, -7.6), (0, 10.4)): person('sit', i, 19.0, y, -2.36, 0, i + 2)
    if not NIGHT:
        a, h = math.radians(float(arg.get('az', 14))), math.radians(float(arg.get('el', 8))); d = Vector((-math.cos(h) * math.cos(a), -math.cos(h) * math.sin(a), -math.sin(h))); light('SUN', (0, 0, 0), d, float(arg.get('sun', 3.0)), (1.0, .56, .26), .02)
        disc = glow('sun', (1.0, .66, .34), 26.0, uneven=0); p = Part('sun'); c = -d * 5600; w = Vector((-math.sin(a), math.cos(a), 0)); up = w.cross(d); p.add([c + (w * math.cos(2 * PI * i / 40) + up * math.sin(2 * PI * i / 40)) * 80 for i in range(40)], [tuple(range(40))], disc); o = p.done(); o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    haze(x0 - 18, 1.5, WALL0[0] - 2, 11.8, -.4, TOP + 2, float(arg.get('haze', 0)), .3); g = light('AREA', (-18, 0, 18.5), (-18, 0, 0), 1500, (.55, .62, .85), 1); g.data.shape = 'RECTANGLE'; g.data.size = 30; g.data.size_y = 1.0; g.visible_camera = g.visible_glossy = False
    a = light('AREA', (-4.6, WALL0[0] - .2, 2.9), (-4.6, WALL0[0] + 1.6, 0), 420, (1.0, .64, .32), 1); a.data.shape = 'RECTANGLE'; a.data.size = 5.4; a.data.size_y = .5; a.visible_camera = False
    for i in range(3): x = -PITCH * i - 4.4; light('SPOT', (x, 5.9, 1.2), (x, 3.2, 14), 900, (1.0, .62, .30), .2, 46, .7)
    for i in range(n):
        x = x0 + FIN + 3 + i * PITCH; b = light('AREA', (x, SEAT - .10, .20), (x, SEAT + 3, -.4), 60, (1.0, .66, .34), 1); b.data.shape = 'RECTANGLE'; b.data.size = 8.4; b.data.size_y = .08
    m = lambda n, d: float(arg.get(n, d)); X = m('x', -14); shoot(OUT, (X, m('y', -.6), m('z', 1.65)), (X + 10, m('y', -.6), m('z', 1.65)), m('lens', 19), (W, H), S, (-m('dx', .02), m('dy', .12)), (.25, .175, .165) if not NIGHT else (.04, .06, .09), 70, 1500, m('mist', .86), int(arg.get('paint', 0)), m('bloom', .6), m('ev', .5), clear=.85)


# ---------------------------------------------------------------- halfway: the old quarry, where the mountain is warm

def steam():
    """The deepest place: the hall the first stone came out of, hot water in it, one beam from the last mirror."""
    r = random.Random(23); sc = begin((.02, .03, .035), .15); k = Kit(); k.street_power = 900; s = Stone(k); g = lambda *a, **q: Part(*a, **q)
    X1, Y0, Y1, Z1 = 50, -9.5, 29, 25.0; wet, t = _tree('hot water'); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; b = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': (.015, .070, .068, 1), 'Roughness': .05, 'Normal': N(t, 'ShaderNodeBump', i={'Strength': .10, 'Distance': .06, 'Height': noise(t, p, 1.3, 3.0)}).outputs[0], 'Emission Color': (.10, .62, .54, 1), 'Emission Strength': .10}); out(t, b.outputs[0], wet)
    f = Part('floor'); f.box(-12, Y0, -2, X1 + 30, 4.2, 0, s.floor); f.box(-12, 4.2, -2, 6, Y1, 0, s.floor); f.box(44, 4.2, -2, X1, Y1, 0, s.floor); [f.box(-12, a, -.01, X1 + 30, b2, .004, m) for a, b2, m in ((2.35, 2.95, s.band), (-2.35, -1.75, s.band), (-4.95, -3.55, s.mosaic))]
    # basins, one above the other: the water runs from the last to the first
    f.box(6, 4.2, -2, 44, 24, -1.35, s.plinth); f.box(6, 4.2, -.30, 44, 24, -.28, wet); f.box(5.6, 3.8, -.6, 44.4, 4.6, .12, s.plinth); f.box(5.6, 3.8, -.6, 6.4, 24, .12, s.plinth); f.box(43.6, 3.8, -.6, 44.4, 24, .12, s.plinth)
    for i, (a, b2, c, d, z) in enumerate(((8, 17, 17.5, 24.5, 1.1), (18.5, 29, 18.5, 25.5, 2.0), (31, 42, 17.5, 25, 1.3), (12, 24, 23, 29, 3.4))): f.box(a, c, -1.4, b2, d, z - .25, s.wall); f.box(a + .5, c + .5, z - .10, b2 - .5, d, z - .06, wet); f.box(a, c, z - .3, b2, c + .5, z + .06, s.plinth); f.box(a, c, z - .3, a + .5, d, z + .06, s.plinth); f.box(b2 - .5, c, z - .3, b2, d, z + .06, s.plinth); x = (a + b2) / 2; f.add([(x - 1.6, c - .03, z + .08), (x + 1.6, c - .03, z + .08), (x + 1.7, c - .30, -.3), (x - 1.7, c - .30, -.3)], [(0, 1, 2, 3)], k.fall)
    f.done(bevel=.04); q = random.Random(9)
    # the hall as the saw left it: walls in steps, posts of stone nobody dared to take
    w = Part('walls')
    def cut(x, y, z, dx, dy, dz, deep, along):
        z0 = 0.0
        while z0 < Z1:
            h = q.choice((1.9, 2.5, 3.7, 5.0)); u = 0.0; L = dx if along == 'x' else dy
            while u < L: v = min(L - u, q.choice((3.8, 5.7, 7.6, 11))); d = q.uniform(-.9, 1.1); w.box(*((x + u, y + min(0, d * deep), z0 - .01, x + u + v, y + deep * 4, min(Z1, z0 + h)) if along == 'x' else (x + min(0, d * deep), y + u, z0 - .01, x + deep * 4, y + u + v, min(Z1, z0 + h))), s.wall); u += v
            z0 += h
    cut(-12, Y1, 0, X1 + 20, 0, 0, 1.4, 'x'); cut(X1, 6.5, 0, 0, Y1 - 6, 0, 1.4, 'y'); w.box(-12, Y0 - 5, -1, X1 + 4, Y0, Z1, s.wall)
    z0 = 0.0
    while z0 < Z1: h = q.choice((1.9, 2.5, 3.7)); u = -12.0;         exec("while u < X1:\n    v = q.choice((3.8, 5.7, 7.6)); w.box(u, Y0 - .2, z0, u + v, Y0 + q.uniform(-.1, .75), z0 + h, s.wall); u += v", {'u': u, 'X1': X1, 'q': q, 'w': w, 'Y0': Y0, 'z0': z0, 'h': h, 's': s}); z0 += h
    for x, y, a in ((9.0, 12.8, 2.3), (35.5, 8.8, 2.4), (24.5, 27, 2.6)):
        w.add([(x + sx * a * m, y + sy * a * m, z) for z, m in ((-1.4, 1.0), (11, .93), (Z1, 1.12)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(j * 4 + i, j * 4 + (i + 1) % 4, (j + 1) * 4 + (i + 1) % 4, (j + 1) * 4 + i) for j in range(2) for i in range(4)] + [(3, 2, 1, 0), (8, 9, 10, 11)], s.wall); w.box(x - a * 1.12, y - a * 1.12, .0, x + a * 1.12, y + a * 1.12, .55, s.plinth)
    w.done(bevel=.05)
    # the ceiling, a shaft through it; the triangle the gallery goes on through
    c = Part('ceiling'); hx, hy, hw = 26.5, 15.5, 3.4; [c.box(*b3, s.dark) for b3 in ((-12, Y0 - 5, Z1, hx - hw, Y1 + 6, Z1 + 6), (hx + hw, Y0 - 5, Z1, X1 + 8, Y1 + 6, Z1 + 6), (hx - hw, Y0 - 5, Z1, hx + hw, hy - hw, Z1 + 6), (hx - hw, hy + hw, Z1, hx + hw, Y1 + 6, Z1 + 6))]
    for i in range(16): x, y = q.uniform(-8, X1 - 4), q.uniform(Y0, Y1 - 6); c.box(x, y, Z1 - q.uniform(.4, 1.8), x + q.uniform(4, 11), y + q.uniform(3, 9), Z1 + .1, s.dark) if not (hx - 13 < x < hx + 4 and hy - 13 < y < hy + 4) else None
    c.prism([(-9.5, 0), (WALL0[0], 0), (WALL1[0], TOP - 1), (WALL1[0], Z1), (-9.5, Z1)], X1, X1 + 5, s.wall); c.prism([(6.6, 0), (7.0, 0), (7.0, Z1), (WALL1[0], Z1), (WALL1[0], TOP - 1)], X1, X1 + 5, s.wall); c.prism([(WALL0[0] - .9, 0), (WALL0[0] + .3, 0), (WALL1[0] + .2, TOP - .6), (WALL1[0] - 1.2, TOP - .4)], X1 - .6, X1 + .4, s.rib); c.prism([(6.2, 0), (7.5, 0), (WALL1[0] + 1.3, TOP - .4), (WALL1[0] - .2, TOP - .6)], X1 - .6, X1 + .4, s.rib)
    c.done(bevel=.05); [light('POINT', (X1 + 8 + i * 9, -4 if i % 2 else 3, 5), (0, 0, 0), 900, (1.0, .66, .34), .4) for i in range(3)]
    # a walk halfway up with rooms behind it, stairs to it, pipes that bring the heat
    u = Part('walk'); u.box(4, Y1 - 4.3, 9.0, X1, Y1 + .5, 9.3, k.floor); u.rail([(4, Y1 - 4.2, 9.3), (X1, Y1 - 4.2, 9.3)], k.rust, None, 1.05, 1.5, .06); [u.bar((x, Y1 - 4.1, 9.0), (x, Y1 - 1.2, 6.4), .22, k.rust) for x in range(6, X1, 5)]
    for i in range(13): x = 5.5 + i * 3.4; on_ = r.random() < .62; u.box(x, Y1 - 1.75, 9.3, x + 2.4, Y1 - 1.5, 11.7, k.dark); u.box(x + .15, Y1 - 1.80, 9.4, x + 2.25, Y1 - 1.74, 11.55, k.lit if on_ else k.glass); u.box(x - .1, Y1 - 1.95, 11.7, x + 2.5, Y1 - 1.4, 11.95, s.rib)
    for y, z, R in ((Y1 - 2.3, 7.6, .42), (Y1 - 2.0, 6.7, .2), (Y0 + 1.0, 6.4, .36), (Y0 + 1.1, 5.6, .16)): u.tube([(-10, y, z), (X1 - 1, y, z)], R, k.pipe[1 if R > .3 else 2], None, 12, 3.4, k.iron)
    for x in (9.5, 20, 33, 41): u.tube([(x, Y1 - 2.3, 7.6), (x, Y1 - 2.3, 4.4), (x, Y1 - 4.4, 4.0)], .22, k.pipe[1], None, 10, 1.6, k.iron)
    u.done()
    # the kitchen: boxes over the vents, bread and fish in them
    h = Part('kitchen'); STEAMY = []
    for i in range(5): # as on the island itself: round lids on a bench of concrete, a stone on each, pipes with red valves under it
        x = 10.5 + i * 3.1; h.box(x, Y0 + 1.5, .62, x + 2.95, Y0 + 3.2, .96, s.bed); h.box(x, Y0 + 1.5, 0, x + .28, Y0 + 3.2, .62, s.bed)
        for j in range(2):
            cx, cy = x + .95 + j * 1.3, Y0 + 2.35; h.tube([(cx, cy, .06), (cx, cy, .62)], .055, k.rust, None, 8); h.box(cx - .11, cy + .10, .32, cx + .11, cy + .16, .38, k.red)
            if (i * 2 + j) % 4 == 3: [h.box(cx - .5, cy - .5, .96 + n * .26, cx + .5, cy + .5, 1.19 + n * .26, k.wood) for n in range(3)]; STEAMY.append((cx, cy, 1.6, 1.4, 3.0)); continue
            h.tube([(cx, cy, .96), (cx, cy, 1.01)], .46, k.pale, None, 20); h.bar((cx - .12, cy, 1.12), (cx + .12, cy, 1.12), .03, k.iron); [h.bar((cx + e, cy, 1.0), (cx + e, cy, 1.12), .03, k.iron) for e in (-.12, .12)]; h.ball(Vector((cx + .22, cy - .16, 1.08)), .12, s.dark)
            if (i + j) % 2: STEAMY.append((cx, cy, 1.0, 1.2, 2.8))
        h.box(x + .3, Y0 + 1.0, 2.5, x + 1.9, Y0 + 1.2, 3.1, k.cloth[i % 4])
    q3 = Matrix.Translation((27.0, Y0 + .9, 0)); k.shop(h, 0, 4.4, 0, 2.6, q3, r, 'counter', 'FISH'); k.shop(h, 4.4, 4.4, 0, 2.6, q3, r, 'counter', 'TEA'); [k.stool(h, .7 + i * .95, 1.0, q3) for i in range(8)]; h.done(); amber = glow('amber', (1.0, .50, .12), 4.0, uneven=0); b3 = Part('board'); b3.box(10.6, -8.9, 3.5, 10.82, -5.2, 4.75, s.steel); b3.box(10.58, -8.8, 3.56, 10.6, -5.3, 4.69, k.dark); b3.bar((10.7, -8.8, 4.7), (10.7, Y0 + .4, 5.4), .09, s.steel); b3.bar((10.7, -5.4, 4.7), (10.7, Y0 + .4, 6.6), .05, s.steel); q4 = Matrix.Translation((10.57, -7.05, 3.5)) @ Matrix.Rotation(PI / 2, 4, 'Z'); k.word('STEAM KITCHEN', q4 @ Matrix.Translation((0, 0, .72)), .36, amber, wide=3.2, deep=.01); k.word('EGGS FISH BREAD', q4 @ Matrix.Translation((0, 0, .20)), .34, amber, wide=3.2, deep=.01)
    # tables by the water, ferns that like the damp, towels
    fern_ = [nest_fern(r, s.fern) for _ in range(3)]
    for i, x in enumerate((15.4, 19.0, 22.6, 27.0)):
        b3.tube([(x, 2.7, 0), (x, 2.7, .72)], .05, k.iron, None, 8); b3.tube([(x, 2.7, .72), (x, 2.7, .76)], .42, k.wood, None, 18); b3.tube([(x + .1, 2.65, .76), (x + .1, 2.65, .86)], .05, k.pale, None, 8)
        for j, (dx, dy, a_) in enumerate(((-.78, 0, 0), (.78, 0, PI))): b3.box(x + dx - .2, 2.5, 0, x + dx + .2, 2.9, .44, k.wood); person('sit', i * 2 + j, x + dx, 2.7 + dy, 0, a_, (i + j * 3) % 7) if (i + j) % 3 else None
    for x, y in ((6.2, 10.0), (11.9, 10.2), (6.1, 15.4), (32.8, 6.0), (38.2, 6.1), (5.0, 5.2), (42.8, 5.4)): b3.prism([(-.34, 0), (.34, 0), (.42, .5), (-.42, .5)], -.4, .4, s.bed, place(x, y, .55 if y > 5.5 else 0)); put(fern_[int(x) % 3], Matrix.Translation((x, y, 1.0 if y > 5.5 else .45)) @ Matrix.Scale(1.25, 4))
    for i in range(9): b3.box(3.0 + i * .62, 4.0, 1.3, 3.5 + i * .62, 4.03, 2.0 + (i % 3) * .1, k.cloth[i % 5]) if False else None
    b3.done()
    # lamps: low and warm by the water, a string of them across the hall
    for x, y, z in ((9.0, 10.1, 3.2), (35.5, 6.0, 3.2), (6.3, 12.8, 3.2), (11.7, 13.0, 3.2), (32.6, 9, 3.2)): e = Part('lamp'); e.box(x - .22, y - .22, z, x + .22, y + .22, z + .5, k.lamp); e.box(x - .30, y - .30, z + .5, x + .30, y + .30, z + .62, k.iron); e.done(); light('POINT', (x, y - .3 if y in (10.1, 6.0) else y, z - .1), (0, 0, 0), 520, (1.0, .62, .30), .2)
    e = Part('strings')
    for a, b2 in (((1, Y0 + 1, 8), (9, 10.4, 9.5)), ((9, 10.4, 9.5), (35.5, 6.4, 9.6)), ((35.5, 6.4, 9.6), (48, Y0 + 1, 8.4)), ((9, 15.2, 9), (24.5, 24.5, 10.5)), ((35.5, 11, 9), (24.5, 24.5, 10.5))):
        A, B = Vector(a), Vector(b2); e.wire(A, B, k.dark, 1.3, .02); n = int((B - A).length / 1.7); [e.ball(A.lerp(B, i / n) - Vector((0, 0, 1.3 * 4 * (i / n) * (1 - i / n) + .16)), .10, k.lamp) for i in range(1, n)]
        for i in range(1, 3): m0 = A.lerp(B, i / 3); light('POINT', (m0.x, m0.y, m0.z - 1.6), (0, 0, 0), 120, (1.0, .68, .36), .3)
    e.done(); [light('AREA', (x, 4.9, -.9), (x, 12, -.4), 90, (.20, .95, .80), 3) for x in (10, 20, 30, 40)]
    # what comes down the shaft
    light('SPOT', (hx + 4, hy + 3.0, Z1 + 22), (hx - 4.5, hy - 5.5, 0), float(arg.get('beam', 2200000)), (1.0, .84, .58), .6, 15.5, .12)
    haze(-11, X1 + 28, Y0 - .5, Y1 + .5, -1.3, Z1 + 5, float(arg.get('haze', .0075)), .2, (.94, .97, 1.0))
    cam = (float(arg.get('x', -2.5)), float(arg.get('y', -5.2)), float(arg.get('z', 1.65))); wm, cl = steam_('warm steam', (1.0, .80, .58), .34, .50), steam_('cold steam', (.60, .72, .74), .26, .55)
    for x, y, z, a, b2 in STEAMY: card((x, y, z), a, b2, cam, wm)
    for i in range(34): x, y = r.uniform(8, 42), r.uniform(6, 23); card((x, y, -.25), r.uniform(3, 6.5), r.uniform(2.2, 5.5), cam, cl if i % 3 else wm)
    for kind, i, x, y, z, yaw, dye in (('walk', 5, 5.5, -2.0, 0, 0, 3), ('walk', 2, 9.5, .6, 0, PI, 1), ('walk', 9, 14, -1.4, 0, 0, 5), ('stand', 2, 11.9, -5.2, 0, -1.4, 0), ('stand', 3, 15.0, -5.3, 0, -1.8, 4), ('stand', 0, 16.2, -5.2, 0, -1.3, 2), ('stand', 5, 18.9, -5.4, 0, -1.7, 1), ('walk', 8, 11.2, -3.0, 0, .2, 3), ('walk', 13, 17.5, .1, 0, PI, 6), ('walk', 6, 21, 1.2, 0, PI, 2), ('walk', 10, 26, -.8, 0, 0, 6), ('walk', 0, 34, .4, 0, PI, 0), ('walk', 12, 40, -1.6, 0, PI, 2), ('stand', 5, 13.6, 3.0, 0, 1.2, 6), ('walk', 3, 45, .9, 0, 0, 1), ('stand', 1, 21, 9.8, -1.30, 2.2, 0), ('stand', 4, 22.3, 10.6, -1.34, -.8, 2), ('stand', 0, 28.5, 12, -1.3, 3.0, 3), ('stand', 6, 17.6, 12.5, -1.3, -1.2, 5), ('stand', 2, 24.8, 14.6, -1.32, 2.6, 4), ('stand', 1, 15.0, 7.4, -1.36, .4, 6), ('stand', 2, 38, 13, -1.3, -2.2, 1), ('stand', 3, 30.5, 9.6, -1.3, 1.6, 6), ('stand', 4, 13.0, Y1 - 3.4, 9.3, -1.6, 2), ('stand', 1, 30.0, Y1 - 3.5, 9.3, -1.4, 5)): person(kind, i, x, y, z, yaw, dye)
    for i, x in ((1, 7.6), (2, 18.4), (0, 19.3), (4, 24.6), (3, 27.4), (1, 39.0)): person('sit', i, x, 4.35, -.34, PI / 2, i + 1)
    for i, j in ((0, 0), (2, 1), (3, 4), (1, 5)): p_ = q3 @ Vector((.7 + j * .95, 1.08, .16)); person('sit', i, p_.x, p_.y, p_.z, -PI / 2, i)
    person('work', 0, 29.0, Y0 + .15, .1, PI / 2, 6); person('work', 1, 13.9, Y0 + 1.1, 0, PI / 2, 4)
    m = lambda n, d: float(arg.get(n, d)); a = math.radians(m('turn', 26)); shoot(OUT, cam, (cam[0] + 10 * math.cos(a), cam[1] + 10 * math.sin(a), cam[2]), m('lens', 19.5), (W, H), S, (-m('dx', 0), m('dy', .13)), (.07, .085, .085), 25, 120, m('mist', .35), int(arg.get('paint', 0)), m('bloom', .6), m('ev', .4))


{'garden': garden, 'gate': gate, 'sea': sea, 'steam': steam}[CAM]()

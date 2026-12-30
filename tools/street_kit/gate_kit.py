# What Darwin's Gate is made of, for its sketches: cut tuff, fins that lean, a wall with the people who dug it, what grows.
# X along the gallery, east, Y north, towards the light, Z up from its floor, metres.
from kit import *
from kit import _tree

PITCH, FIN = 9.0, 3.1                     # from fin to fin, and how thick one is
TOP = 21.0                                # the ridge
FOOT, HEAD = (7.0, 1.5), (.3, TOP)        # the inner edge of a fin, (y, z)
DEEP = 4.4                                # from the inner edge of a fin to the outer one
WALL0, WALL1 = (-7.2, 0.0), (.1, TOP)     # the face of the wall
SEAT = -5.7                               # the front of the bench at its foot
BED = (4.35, 5.75, .85)                   # a planter: front, back, high
SILL = (11.2, 2.9)                        # where the gap between two fins begins
FAR = 30.0                                # the other wall of the rift


def inner(z): return FOOT[0] + (HEAD[0] - FOOT[0]) * (z - FOOT[1]) / (HEAD[1] - FOOT[1])


_w = Vector((0, WALL1[0] - WALL0[0], WALL1[1] - WALL0[1])); WALL_LONG = _w.length; _w.normalize()
# On the wall: x along it, y up it as it leans, z out of it.
ON_WALL = Matrix(((1, 0, 0, 0), (0, _w.y, _w.z, WALL0[0]), (0, _w.z, -_w.y, WALL0[1]), (0, 0, 0, 1)))

# ---------------------------------------------------------------- materials


def tuff(name, base=(.40, .315, .225), high=.62, long=1.9, moss=0.0, teeth=.55, stain=.6, rough=.86, flat=False):
    """Volcanic tuff as the saw left it: courses, the strokes of its teeth, pits, and what ran down since."""
    m, t = _tree(name); g = N(t, 'ShaderNodeNewGeometry'); p = g.outputs['Position']; xyz = N(t, 'ShaderNodeSeparateXYZ', i={0: p})
    if flat: q = p
    else:
        side = N(t, 'ShaderNodeVectorMath', operation='NORMALIZE', i={0: N(t, 'ShaderNodeVectorMath', operation='CROSS_PRODUCT', i={0: g.outputs['True Normal'], 1: (0, 0, 1)}).outputs[0]}).outputs[0]
        u = N(t, 'ShaderNodeVectorMath', operation='DOT_PRODUCT', i={0: p, 1: side}).outputs['Value']; q = N(t, 'ShaderNodeCombineXYZ', i={0: u, 1: xyz.outputs[2], 2: 0.0}).outputs[0]
    k = N(t, 'ShaderNodeTexBrick', i={'Vector': q, 'Scale': 1.0, 'Mortar Size': .010, 'Mortar Smooth': .3, 'Brick Width': long, 'Row Height': high, 'Color1': (.74, .74, .74, 1), 'Color2': (1.22, 1.18, 1.12, 1), 'Mortar': (.34, .32, .30, 1)}, offset=.5)
    c = mix(t, 1.0, base, k.outputs[0], 'MULTIPLY'); big = noise(t, p, .19, 4.0)
    c = mix(t, mth(t, 'MULTIPLY', step(t, big, .42, .66), .55), c, (base[0] * .50, base[1] * .47, base[2] * .46)); c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .6, 5.0), .54, .74), .45), c, (base[0] * 1.25, base[1] * 1.12, base[2] * .92))
    pit = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': 2.9, 'Randomness': 1.0}); hole = mth(t, 'SUBTRACT', 1.0, step(t, pit.outputs['Distance'], .06, .16)); some = step(t, N(t, 'ShaderNodeSeparateColor', i={0: pit.outputs['Color']}).outputs[0], .55, .6); hole = mth(t, 'MULTIPLY', hole, some)
    c = mix(t, mth(t, 'MULTIPLY', hole, .75), c, (.055, .050, .036))
    if stain: ran = noise(t, p, 1.0, 5.0, stretch=(1.5, 1.5, .09), rough=.62); c = mix(t, mth(t, 'MULTIPLY', step(t, ran, .52, .70), stain), c, (base[0] * .26, base[1] * .27, base[2] * .28))
    if moss: c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .55, 6.0, stretch=(1, 1, .5)), .50, .66), moss), c, (.050, .078, .026))
    row = mth(t, 'SINE', mth(t, 'ADD', mth(t, 'MULTIPLY', xyz.outputs[2], 2 * math.pi / .155), mth(t, 'MULTIPLY', noise(t, p, 1.7, 2.0), 2.4))); fine = noise(t, p, 1.0, 5.0, stretch=(2.2, 2.2, 15.0)); h = mth(t, 'ADD', mth(t, 'MULTIPLY', row, .5 * teeth), mth(t, 'ADD', mth(t, 'MULTIPLY', fine, 1.1 * teeth), mth(t, 'ADD', mth(t, 'MULTIPLY', hole, -1.4), mth(t, 'MULTIPLY', k.outputs[1], -1.2))))
    c = mix(t, mth(t, 'MULTIPLY', mth(t, 'SUBTRACT', 1.0, step(t, row, -1.0, -.1)), .28 * teeth), c, (base[0] * .35, base[1] * .33, base[2] * .31))
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': rough, 'Normal': N(t, 'ShaderNodeBump', i={'Strength': .55, 'Distance': .045, 'Height': h}).outputs[0]}); s.inputs['Specular IOR Level'].default_value = .3
    return out(t, s.outputs[0], m)


def flags(name, base, size=(1.5, 1.5), rough=.20, joint=.007, wet=.35):
    """A floor many feet have polished: slabs, worn paths, water that somebody carried in."""
    m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']
    k = N(t, 'ShaderNodeTexBrick', i={'Vector': p, 'Scale': 1.0, 'Mortar Size': joint, 'Mortar Smooth': .2, 'Brick Width': size[0], 'Row Height': size[1], 'Color1': (.78, .78, .78, 1), 'Color2': (1.16, 1.13, 1.09, 1), 'Mortar': (.22, .21, .20, 1)}, offset=0.0)
    c = mix(t, 1.0, base, k.outputs[0], 'MULTIPLY'); c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .45, 4.0), .44, .70), .5), c, tuple(v * .55 for v in base)); c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, 2.4, 6.0, rough=.68), .54, .68), .5), c, tuple(v * .62 for v in base))
    pool = step(t, noise(t, p, .38, 3.0), .66 - .12 * wet, .70 - .12 * wet); c = mix(t, mth(t, 'MULTIPLY', pool, .45), c, tuple(v * .35 for v in base))
    r = mth(t, 'ADD', mth(t, 'MULTIPLY', step(t, noise(t, p, .9, 5.0), .35, .75), .26), mth(t, 'SUBTRACT', rough, mth(t, 'MULTIPLY', pool, rough * .75)))
    h = mth(t, 'ADD', mth(t, 'MULTIPLY', k.outputs[1], -1.0), mth(t, 'MULTIPLY', noise(t, p, 2.0, 4.0), .25)); s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': r, 'Normal': N(t, 'ShaderNodeBump', i={'Strength': .22, 'Distance': .02, 'Height': h}).outputs[0]}); s.inputs['Specular IOR Level'].default_value = .5
    return out(t, s.outputs[0], m)


def mosaic(name, a=(.05, .30, .29), b=(.33, .30, .22), rough=.22):
    """Small teal tiles with a figure in them, half of them gone pale."""
    m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; s3 = N(t, 'ShaderNodeSeparateXYZ', i={0: p}); saw = lambda v, w: mth(t, 'ABSOLUTE', mth(t, 'SUBTRACT', mth(t, 'FRACT', mth(t, 'DIVIDE', v, w)), .5))
    d = mth(t, 'ADD', saw(s3.outputs[0], .9), saw(s3.outputs[1], .9)); f = mth(t, 'GREATER_THAN', mth(t, 'FRACT', mth(t, 'MULTIPLY', d, 3.0)), .5); c = mix(t, f, a, b); w = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': 11.0, 'Randomness': .25}, distance='CHEBYCHEV'); tone = N(t, 'ShaderNodeSeparateColor', i={0: w.outputs['Color']}).outputs[0]
    c = mix(t, 1.0, c, mix(t, tone, (.55, .55, .55), (1.35, 1.35, 1.35)), 'MULTIPLY'); c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .8, 5.0), .50, .64), .7), c, (.20, .17, .13)); s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': rough}); return out(t, s.outputs[0], m)


def leaf(name, dark, bright, through=.45, rough=.7, shine=.12):
    """What grows: every leaf a little different, and light comes through it."""
    m, t = _tree(name); g = N(t, 'ShaderNodeNewGeometry'); o = N(t, 'ShaderNodeObjectInfo'); f = mth(t, 'MULTIPLY', mth(t, 'ADD', g.outputs['Random Per Island'], o.outputs['Random']), .5); c = mix(t, f, dark, bright)
    a = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': rough}); a.inputs['Specular IOR Level'].default_value = shine; b = N(t, 'ShaderNodeBsdfTranslucent', i={0: mix(t, .5, c, bright)}); return out(t, N(t, 'ShaderNodeMixShader', i={0: through, 1: a.outputs[0], 2: b.outputs[0]}).outputs[0], m)


def haze(x0, x1, y0, y1, z0, z1, thick, ahead=.35, tint=(1, 1, 1)):
    """Air one sees the light in."""
    if thick <= 0: return None
    m, t = _tree('haze'); v = N(t, 'ShaderNodeVolumeScatter', i={'Color': (*tint, 1), 'Density': thick, 'Anisotropy': ahead}); o = N(t, 'ShaderNodeOutputMaterial'); t.links.new(v.outputs[0], o.inputs[1]); p = Part('haze'); p.box(x0, y0, z0, x1, y1, z1, m); return p.done()


class Stone:
    """The materials of the gate."""

    def __init__(s, k):
        s.wall = tuff('tuff_wall', (.40, .325, .245)); s.rib = tuff('tuff_rib', (.45, .355, .255), high=3.1, long=30.0, teeth=.35, stain=.7); s.fin = tuff('tuff_fin', (.37, .285, .205), high=2.6, long=30.0, teeth=.16, moss=.30, stain=.8); s.dark = tuff('tuff_dark', (.20, .165, .13), high=.62, moss=.35)
        s.carved = tuff('tuff_carved', (.43, .335, .235), high=20.0, long=40.0, teeth=.12, stain=.55); s.plinth = tuff('tuff_plinth', (.44, .36, .265), high=8, long=2.2, teeth=.10, stain=.2, flat=True); s.bed = tuff('tuff_bed', (.40, .32, .23), high=.85, long=3.0, teeth=.12, stain=.4)
        s.cliff = tuff('tuff_cliff', (.36, .325, .285), high=1.15, long=4.2, teeth=1.0, stain=1.0, moss=.45); s.soil = paint('soil', (.045, .032, .022), rust=.2, rough=.95, metal=0.0); s.floor = flags('gate_floor', (.40, .31, .205)); s.band = flags('gate_band', (.016, .024, .025), (.62, .56), .13); s.mosaic = mosaic('gate_mosaic')
        s.fern = leaf('fern', (.030, .070, .018), (.17, .27, .055)); s.frond = leaf('frond', (.045, .100, .022), (.24, .38, .075), .55); s.ivy = leaf('ivy', (.010, .024, .009), (.060, .100, .024), .25); s.petal = leaf('petal', (.24, .050, .50), (.50, .22, .86), .5); s.thread = glow('thread', (1.0, .22, .03), .9, uneven=0); s.gold = leaf('fallen', (.30, .26, .04), (.50, .42, .09)); s.banner = leaf('banner', (.24, .026, .017), (.32, .040, .022), .22, .9)
        s.brass = paint('brass', (.36, .22, .075), rust=.15, rough=.32, metal=.85); s.steel = k.iron

# ---------------------------------------------------------------- what grows


def mesh_of(name, v, f, m, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in v], [], f)
    for x in (m if isinstance(m, (list, tuple)) else [m]): me.materials.append(x)
    if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    me.update(); return me


def put(me, M, name='it'): o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.matrix_world = M; return o


def blade(v, f, at, yaw, long, wide, rise, fall, n=5, fold=.25):
    """One long leaf from its root: up, over, and down."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0)); s = Vector((-d.y, d.x, 0)); a = len(v)
    for i in range(n + 1): t = i / n; c = at + d * long * t * (1 - .12 * t) + Vector((0, 0, long * (rise * t - fall * t * t))); w = wide * math.sin(math.pi * min(1, .12 + t * .88)) ** .7 * .5; v += [c - s * w + Vector((0, 0, w * fold * 2)), c, c + s * w + Vector((0, 0, w * fold * 2))]
    for i in range(n): b = a + i * 3; f += [(b, b + 1, b + 4, b + 3), (b + 1, b + 2, b + 5, b + 4)]


def nest_fern(r, m, n=20, long=1.0):
    """The fern of the island, Asplenium antiquum: a nest of whole leaves up to a metre long."""
    v, f = [], []
    for i in range(n): blade(v, f, Vector((0, 0, .05)), i * 2.399 + r.uniform(-.2, .2), long * r.uniform(.65, 1.05), .125, r.uniform(.75, 1.5), r.uniform(.55, 1.15))
    return mesh_of('nest fern', v, f, m)


def tree_fern(r, m, trunk, high=3.0, n=15, long=2.3):
    v, f = [], []
    for i in range(n):
        yaw = i * 2.399; d = Vector((math.cos(yaw), math.sin(yaw), 0)); s = Vector((-d.y, d.x, 0)); L = long * r.uniform(.8, 1.05); rise, fall = r.uniform(.35, .8), r.uniform(.75, 1.05); k = 15
        for j in range(1, k + 1):
            t = j / k; c = Vector((0, 0, high)) + d * L * t * (1 - .1 * t) + Vector((0, 0, L * (rise * t - fall * t * t))); w = L * .24 * math.sin(math.pi * min(1, .1 + t * .9)) ** .8 + .03
            for sg in (-1, 1): a = len(v); e = c + s * sg * w + d * w * .35 + Vector((0, 0, -w * .28)); h = d * .052 * L / 2.3; v += [c - h, c + h, e + h * .4, e - h * .4]; f.append((a, a + 1, a + 2, a + 3))
    k = len(f); a = len(v); ring = 7
    for z, R in ((0, .16), (high * .5, .11), (high, .13)): v += [Vector((R * math.cos(2 * math.pi * i / ring), R * math.sin(2 * math.pi * i / ring), z)) for i in range(ring)]
    f += [(a + j * ring + i, a + j * ring + (i + 1) % ring, a + (j + 1) * ring + (i + 1) % ring, a + (j + 1) * ring + i) for j in range(2) for i in range(ring)]; me = mesh_of('tree fern', v, f, [m, trunk]); me.polygons.foreach_set('material_index', [0] * k + [1] * (len(f) - k)); return me


def ivy_mat(r, m, wide, high, n=900, size=.19, thick=.34, ragged=.45):
    """Leaves over a piece of wall (x along it, y up it, z out of it), thinner towards its edges."""
    v, f = [], []
    while len(f) < n:
        x, y = r.uniform(-.5, .5), r.uniform(-.5, .5)
        if max(abs(x), abs(y)) * 2 > 1 - ragged * r.random(): continue
        c = Vector((x * wide, y * high, r.uniform(.02, thick) * (1 - .6 * max(abs(x), abs(y))))); s = size * r.uniform(.6, 1.3); a = r.uniform(-.7, .7) - math.pi / 2; d = Vector((math.cos(a), math.sin(a), r.uniform(-.1, .6))); w = Vector((-math.sin(a), math.cos(a), r.uniform(-.5, .5))); k = len(v); v += [c, c + d * s * .5 + w * s * .42, c + d * s * 1.15, c + d * s * .5 - w * s * .42]; f.append((k, k + 1, k + 2, k + 3))
    return mesh_of('ivy', v, f, m)


def crocus(r, petal, green, thread, n=5):
    """A clump of saffron crocus, bred big: six petals to a cup, three red threads in it, grass round it."""
    v, f, k = [], [], []
    for i in range(n):
        at = Vector((r.uniform(-.17, .17), r.uniform(-.17, .17), 0)); h = r.uniform(.16, .30); lean = Vector((r.uniform(-.07, .07), r.uniform(-.07, .07), 0)); top = at + lean + Vector((0, 0, h)); s = r.uniform(.105, .15); open_ = r.uniform(.45, .95); a = len(v); v += [at + Vector((-.008, 0, 0)), at + Vector((.008, 0, 0)), top + Vector((.010, 0, 0)), top + Vector((-.010, 0, 0))]; f.append((a, a + 1, a + 2, a + 3)); k.append(1)
        for j in range(6):
            y = j * math.pi / 3 + i; d = Vector((math.cos(y), math.sin(y), 0)); w = Vector((-d.y, d.x, 0)); q = 1.0 if j % 2 else .88; a = len(v)
            for t, out_, up, wd in ((0, .01, 0, .012), (.4, .30 * open_, .42, .26), (.75, .55 * open_, .78, .27), (1, .82 * open_, 1.02, .02)): c = top + d * s * q * out_ + Vector((0, 0, s * q * up * 1.25)); v += [c - w * s * wd, c + w * s * wd]
            f += [(a + b * 2, a + b * 2 + 1, a + b * 2 + 3, a + b * 2 + 2) for b in range(3)]; k += [0] * 3
        for j in range(3): y = j * 2.1 + i; a = len(v); c = top + Vector((0, 0, s * .2)); e = top + Vector((math.cos(y) * s * .28, math.sin(y) * s * .28, s * 1.05)); w = Vector((.006, .004, 0)); v += [c - w, c + w, e + w, e - w]; f.append((a, a + 1, a + 2, a + 3)); k.append(2)
    a = len(f)
    for i in range(16): blade(v, f, Vector((r.uniform(-.2, .2), r.uniform(-.2, .2), 0)), r.uniform(0, 6.28), r.uniform(.18, .34), .017, r.uniform(1.3, 2.6), r.uniform(.8, 2.0), 3)
    k += [1] * (len(f) - a); me = mesh_of('crocus', v, f, [petal, green, thread]); me.polygons.foreach_set('material_index', k); return me


def cloth(r, m, a, b, wide, long, n=26, wild=1.0):
    """A banner that hangs from a to b and is far longer than it is from one to the other."""
    v, f = [], []; p0, p1, p2 = r.uniform(0, 6), r.uniform(0, 6), r.uniform(0, 6)
    for i in range(n + 1):
        t = i / n; c = a.lerp(b, t) + Vector((0, 0, -long * 4 * t * (1 - t))) + Vector((math.sin(t * 5 + p0) * .5 * wild * t, math.sin(t * 4 + p1) * .5 * wild * t, 0)); y = p2 + t * 3.2 * wild; s = Vector((math.cos(y) * .75, math.sin(y), .35 * math.sin(t * 6 + p1))) * wide * .5 * (1 - .25 * t); q = Vector((0, 0, wide * .10 * math.sin(t * 11 + p0))); v += [c - s, c + q, c + s]
    for i in range(n): f += [(i * 3, i * 3 + 1, i * 3 + 4, i * 3 + 3), (i * 3 + 1, i * 3 + 2, i * 3 + 5, i * 3 + 4)]
    return put(mesh_of('banner', v, f, m, True), Matrix())

# ---------------------------------------------------------------- what is carved


def finch(p, x, y, size, beak, m, at, deep=.11):
    """A finch on a wall that looks along +x. beak 0: a needle for insects, 1: a nutcracker."""
    s = size; body = [(-.60, .24), (-.34, .11), (-.04, .06), (.20, .12), (.33, .30), (.37, .50), (.34, .66), (.24, .77), (.10, .80), (-.02, .74), (-.11, .60), (-.22, .46), (-.44, .33)]; L, D = .36 - .10 * beak, .035 + .13 * beak
    head = (.36, .60); bill = [(head[0] - .05, head[1] + D), (head[0] + L * .55, head[1] + D * .55), (head[0] + L, head[1] - .03), (head[0] - .04, head[1] - D * .8)]; tail = [(-.50, .32), (-.56, .20), (-1.02, .13), (-1.05, .22)]; wing = [(-.62, .26), (-.18, .15), (.08, .24), (.14, .42), (.04, .56), (-.12, .50)]
    for poly, d in ((tail, deep * .7), (body, deep), (bill, deep * 1.05), (wing, deep * 1.55)): p.prism([(x + a * s, y + b * s) for a, b in poly], -.05, d * s, m, at, axis='z')
    p.prism([(x + (.22 + .035 * math.cos(i)) * s, y + (.64 + .035 * math.sin(i)) * s) for i in (0, 1.05, 2.1, 3.14, 4.2, 5.25)], 0, deep * 1.35 * s, m, at, axis='z')
    for a in (-.02, .10): p.box(x + a * s, y - .10 * s, -.05, x + (a + .03) * s, y + .10 * s, deep * .5 * s, m, at)


def relief(kind, i, x, y, m, at, size=1.0, deep=.42):
    """Somebody of the city in the stone: a body pressed flat, walking along +x."""
    l = people()[kind]; me = l[i % len(l)][0]; o = bpy.data.objects.new('relief', me); bpy.context.scene.collection.objects.link(o); turn = Matrix(((0, -1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
    o.matrix_world = at @ Matrix.Translation((x, y, .02)) @ Matrix.Diagonal((size, size, size * deep, 1)) @ turn
    if not me.materials: me.materials.append(None)
    o.material_slots[0].link = 'OBJECT'; o.material_slots[0].material = m; return o


def again(objects, shifts):
    """The same things once more, further along."""
    for o in objects:
        for d in shifts: c = o.copy(); bpy.context.scene.collection.objects.link(c); c.matrix_world = Matrix.Translation((d, 0, 0)) @ o.matrix_world


def bird(r, m, spread=1.0):
    """A small bird on the wing."""
    a = r.uniform(-.5, .9); v = [(.075, 0, 0), (.02, .022, .012), (.02, -.022, .012), (.02, 0, -.022), (-.09, .02, 0), (-.09, -.02, 0)]; f = [(0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 4), (2, 5, 3), (1, 4, 5, 2), (3, 5, 4)]
    for sg in (-1, 1): k = len(v); v += [(.035, sg * .02, .01), (-.035, sg * .02, .01), (-.02, sg * .09, .01 + .07 * a), (.045, sg * .085, .01 + .07 * a), (-.045, sg * .17 * spread, .01 + .10 * a)]; f += [(k, k + 1, k + 2, k + 3), (k + 3, k + 2, k + 4)]
    return mesh_of('bird', v, f, m)

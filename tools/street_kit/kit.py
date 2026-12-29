# A box of parts for a street: masses, houses in three layers, pipes, signs, and people for the sketches.
# X along the street, Y across, Z up, metres. What is made of them is drawn (shoot) or goes into the game (bake.py).
import bpy, math, random, os, struct, glob
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
BUILD = HERE + '/build/'
FONT = ROOT + '/assets/fonts/BlackRock/BlackRock-Regular.ttf'
LOOKS = ROOT + '/assets/people/looks/'

# How much of it is made: 0 all of it, 1 and 2 without what is thinner than THIN, for further away.
DETAIL = 0
THIN = (0.0, .07, .26)
SIDES = (1.0, .62, .42)
# Whether it becomes objects of the scene as well.
DRAWS = True
# What was made, for the game: which group, corners, faces, the material of each, and whether both sides of it are seen.
GROUP = 'street'
HELD = []
# Where its lamps are: the group, which kind, and the frame of each (it shines down its -Z).
LAMPS = []
# What the game has to know besides the picture. Boxes one bumps into: the frame of the middle, and the size. Floors: which
# kind, the frame of the middle, the size. Flights, and bridges that climb: which kind, foot, head, how wide. Railings: from, to.
# Spots, y the way one looks or comes out: counter, seat, door, haunt, and what it is called. Steam: where from, how wide, how high, how warm.
WALLS, FLOORS, FLIGHTS, RAILS, SPOTS, STEAMS = [], [], [], [], [], []
# What wet stone mirrors: lit rectangles. The middle, half of it along and half of it up (u x v is where it looks), how bright,
# whether from both sides, and whether it is cold light from above.
SHINES = []
# What hums: which sound, where, how high.
HUMS = []


def forget():
    """Before the street is made once more."""
    for l in (HELD, LAMPS, WALLS, FLOORS, FLIGHTS, RAILS, SPOTS, STEAMS, SHINES, HUMS): l.clear()


_land = []


def ground(x, z):
    """How high the island is at a point of the map of the game (dump.gd has asked it)."""
    if not _land: f = open(BUILD + 'heights.f32', 'rb').read(); _land.append(struct.unpack('<%df' % (len(f) // 4), f))
    gx, gz = (x + 1750) / 5, (z + 1750) / 5; ix, iz = int(gx), int(gz); fx, fz = gx - ix, gz - iz; h = lambda i, j: _land[0][j * 701 + i]
    return (h(ix, iz) * (1 - fx) + h(ix + 1, iz) * fx) * (1 - fz) + (h(ix, iz + 1) * (1 - fx) + h(ix + 1, iz + 1) * fx) * fz
# Of every material what the shader of the game asks (vfx/shaders/street_kit.gdshader), in the order they were made.
KINDS = ('plaster', 'tin', 'paint', 'slabs', 'glass', 'pane', 'lantern', 'glow', 'water', 'rock')
PAINTS = {}


def paint_of(name, kind, colour, rust=0.0, rough=.5, metal=0.0, power=0.0):
    PAINTS[name] = {'kind': KINDS.index(kind), 'colour': tuple(colour), 'rust': rust, 'rough': rough, 'metal': metal, 'power': power}

# ---------------------------------------------------------------- materials


def _tree(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
    return m, t


def N(t, kind, at=None, **props):
    n = t.nodes.new(kind)
    ins = props.pop('i', {})
    for k, v in props.items(): setattr(n, k, v)
    for k, v in ins.items():
        s = n.inputs[k]
        if isinstance(v, bpy.types.NodeSocket): t.links.new(v, s)
        else: s.default_value = v
    return n


def mth(t, op, a, b=None, c=None, clamp=False):
    n = t.nodes.new('ShaderNodeMath'); n.operation = op; n.use_clamp = clamp
    for k, v in enumerate((a, b, c)):
        if v is None: continue
        if isinstance(v, bpy.types.NodeSocket): t.links.new(v, n.inputs[k])
        else: n.inputs[k].default_value = v
    return n.outputs[0]


def step(t, a, lo, hi, smooth=True):
    n = t.nodes.new('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP' if smooth else 'LINEAR'; n.clamp = True
    t.links.new(a, n.inputs[0]); n.inputs[1].default_value = lo; n.inputs[2].default_value = hi
    return n.outputs[0]


def mix(t, f, a, b, blend='MIX'):
    n = t.nodes.new('ShaderNodeMix'); n.data_type = 'RGBA'; n.blend_type = blend; n.clamp_factor = True
    for k, v in ((0, f), (6, a), (7, b)):
        if isinstance(v, bpy.types.NodeSocket): t.links.new(v, n.inputs[k])
        else: n.inputs[k].default_value = v if k == 0 else (*v[:3], 1.0)
    return n.outputs[2]


def noise(t, pos, scale, detail=3.0, stretch=None, rough=0.55):
    if stretch is not None:
        m = N(t, 'ShaderNodeMapping', i={'Vector': pos}); m.inputs['Scale'].default_value = stretch; pos = m.outputs[0]
    return N(t, 'ShaderNodeTexNoise', i={'Vector': pos, 'Scale': scale, 'Detail': detail, 'Roughness': rough}).outputs['Fac']


def out(t, shader, m): o = N(t, 'ShaderNodeOutputMaterial'); t.links.new(shader, o.inputs[0]); return m


def plaster(name, base, second=None, rust=0.25, grime=1.0, rough=0.82, ground=0.0, wet=0.0):
    """Painted concrete: big patches of tone, long stains down the wall, dirt at the foot, rust that ran."""
    paint_of(name, 'plaster', base, rust, rough, wet); m, t = _tree(name); g = N(t, 'ShaderNodeNewGeometry'); p = g.outputs['Position']; z = N(t, 'ShaderNodeSeparateXYZ', i={0: p}).outputs[2]
    big = noise(t, p, .33, 3.0); patch = N(t, 'ShaderNodeTexVoronoi', i={'Vector': N(t, 'ShaderNodeMapping', i={'Vector': p, 'Scale': (.42, .42, .62)}).outputs[0], 'Scale': 1.0, 'Randomness': .9}, distance='CHEBYCHEV').outputs['Color']
    tone = N(t, 'ShaderNodeSeparateColor', i={0: patch}).outputs[0]
    c = mix(t, step(t, big, .35, .68), base, second or tuple(v * .62 for v in base))
    c = mix(t, mth(t, 'MULTIPLY', tone, .55), c, tuple(min(1, v * 1.55) for v in base))
    stain = noise(t, p, 1.0, 4.0, stretch=(2.1, 2.1, .13)); c = mix(t, mth(t, 'MULTIPLY', step(t, stain, .52, .72), .62 * grime), c, tuple(v * .22 for v in base))
    pale = noise(t, p, 1.0, 3.0, stretch=(1.3, 1.3, .1)); c = mix(t, mth(t, 'MULTIPLY', step(t, pale, .60, .74), .35), c, tuple(min(1, v * 1.9) for v in base))
    ran = noise(t, p, 1.0, 5.0, stretch=(1.7, 1.7, .22), rough=.65); c = mix(t, mth(t, 'MULTIPLY', step(t, ran, .60, .70), rust), c, (.20, .075, .03))
    foot = mth(t, 'SUBTRACT', 1.0, step(t, mth(t, 'ADD', mth(t, 'SUBTRACT', z, ground), mth(t, 'MULTIPLY', big, -1.6)), -.6, 1.5)); c = mix(t, mth(t, 'MULTIPLY', foot, .7 * grime), c, (.018, .022, .022))
    b = N(t, 'ShaderNodeBump', i={'Strength': .28, 'Distance': .04, 'Height': noise(t, p, 5.0, 6.0)})
    r = mix(t, step(t, stain, .5, .7), (rough,) * 3, (rough - .32 - wet,) * 3)
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': r, 'Normal': b.outputs[0]}); s.inputs['Specular IOR Level'].default_value = .35
    return out(t, s.outputs[0], m)


def tin(name, base, rust=.55, wave=.105, metal=.35):
    """Corrugated sheet: the wave runs along the wall whichever way it faces."""
    paint_of(name, 'tin', base, rust, .52, metal); m, t = _tree(name); g = N(t, 'ShaderNodeNewGeometry'); p = g.outputs['Position']
    side = N(t, 'ShaderNodeVectorMath', operation='CROSS_PRODUCT', i={0: g.outputs['True Normal'], 1: (0, 0, 1)}).outputs[0]
    u = N(t, 'ShaderNodeVectorMath', operation='DOT_PRODUCT', i={0: p, 1: side}).outputs['Value']
    w = mth(t, 'SINE', mth(t, 'MULTIPLY', u, 2 * math.pi / wave)); sheet = mth(t, 'FLOOR', mth(t, 'DIVIDE', u, .92)); tone = N(t, 'ShaderNodeTexWhiteNoise', noise_dimensions='1D', i={'W': sheet}).outputs[0]
    c = mix(t, tone, tuple(v * .55 for v in base), tuple(min(1, v * 1.35) for v in base))
    ran = noise(t, p, 1.0, 5.0, stretch=(1.6, 1.6, .5), rough=.7); c = mix(t, mth(t, 'MULTIPLY', step(t, ran, .47, .62), rust), c, (.17, .058, .022))
    c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .8, 4.0), .55, .75), .5), c, (.03, .026, .024)); c = mix(t, mth(t, 'MULTIPLY', step(t, w, -1.0, .1), -.5) if False else mth(t, 'MULTIPLY', mth(t, 'SUBTRACT', 1.0, step(t, w, -1.0, .2)), .55), c, (.02, .018, .018))
    b = N(t, 'ShaderNodeBump', i={'Strength': .85, 'Distance': .03, 'Height': w})
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': .52, 'Metallic': metal, 'Normal': b.outputs[0]})
    return out(t, s.outputs[0], m)


def paint(name, base, rust=.4, rough=.5, metal=.25):
    paint_of(name, 'paint', base, rust, rough, metal); m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; c = mix(t, step(t, noise(t, p, .9, 3.0), .35, .7), base, tuple(v * .55 for v in base))
    c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, 2.3, 6.0, rough=.7), .53, .63), rust), c, (.17, .06, .024))
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': rough, 'Metallic': metal, 'Normal': N(t, 'ShaderNodeBump', i={'Strength': .2, 'Distance': .02, 'Height': noise(t, p, 9.0, 4.0)}).outputs[0]})
    return out(t, s.outputs[0], m)


def slabs(name, base=(.105, .115, .115), wet=.5, long=1.25, short=.62, turn=0.0, joint=.022):
    """Stone slabs that have sunk unevenly; water stands in the hollows."""
    paint_of(name, 'slabs', base, wet, long, short); m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; q = N(t, 'ShaderNodeMapping', i={'Vector': p, 'Rotation': (0, 0, turn)}).outputs[0]
    k = N(t, 'ShaderNodeTexBrick', i={'Vector': q, 'Scale': 1.0, 'Mortar Size': joint, 'Mortar Smooth': .3, 'Brick Width': long, 'Row Height': short, 'Color1': (.62, .62, .62, 1), 'Color2': (1.25, 1.25, 1.25, 1), 'Mortar': (.12, .12, .12, 1)}, offset=.5)
    c = mix(t, 1.0, base, k.outputs[0], 'MULTIPLY'); c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .5, 4.0), .42, .7), .6), c, tuple(v * .45 for v in base))
    c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, 1.7, 5.0), .60, .72), .55), c, (.10, .062, .036))
    pool = step(t, mth(t, 'ADD', noise(t, p, .42, 3.0), mth(t, 'MULTIPLY', noise(t, p, 2.2, 3.0), .16)), .715 - .13 * wet, .75 - .13 * wet); damp = step(t, noise(t, p, .34, 2.0), .30, .60)
    c = mix(t, mth(t, 'MULTIPLY', damp, .45), c, (.02, .024, .025)); c = mix(t, mth(t, 'MULTIPLY', pool, .8), c, (.012, .015, .016))
    r = mth(t, 'ADD', mth(t, 'MULTIPLY', mth(t, 'SUBTRACT', 1.0, pool), mth(t, 'SUBTRACT', .52, mth(t, 'MULTIPLY', damp, .33))), .035)
    h = mth(t, 'ADD', mth(t, 'MULTIPLY', k.outputs[1], -1.0), mth(t, 'MULTIPLY', noise(t, p, 3.0, 4.0), .35)); b = N(t, 'ShaderNodeBump', i={'Strength': mth(t, 'MULTIPLY', mth(t, 'SUBTRACT', 1.0, pool), .42), 'Distance': .025, 'Height': h})
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': r, 'Normal': b.outputs[0]}); s.inputs['Specular IOR Level'].default_value = .55
    return out(t, s.outputs[0], m)


def rock(name, base=(.040, .046, .048), frost=.35, moss=.35):
    """Black volcanic rock in broken planes, wet where it is steep, moss and rime where it is not."""
    paint_of(name, 'rock', base, frost, moss); m, t = _tree(name); g = N(t, 'ShaderNodeNewGeometry'); p = g.outputs['Position']; up = N(t, 'ShaderNodeSeparateXYZ', i={0: g.outputs['Normal']}).outputs[2]
    cell = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .55, 'Randomness': 1.0}).outputs['Color']; tone = N(t, 'ShaderNodeSeparateColor', i={0: cell}).outputs[0]
    c = mix(t, tone, tuple(v * .55 for v in base), tuple(v * 2.1 for v in base)); c = mix(t, mth(t, 'MULTIPLY', step(t, noise(t, p, .3, 5.0), .5, .7), .6), c, (.085, .066, .05))
    n = noise(t, p, 1.1, 5.0); c = mix(t, mth(t, 'MULTIPLY', step(t, mth(t, 'ADD', up, mth(t, 'MULTIPLY', n, .9)), 1.02, 1.32), moss), c, (.050, .072, .034))
    c = mix(t, mth(t, 'MULTIPLY', step(t, mth(t, 'ADD', up, mth(t, 'MULTIPLY', noise(t, p, 2.6, 4.0), .7)), 1.14, 1.36), frost), c, (.42, .47, .50))
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': mth(t, 'SUBTRACT', .82, mth(t, 'MULTIPLY', step(t, noise(t, p, 1.0, 3.0, stretch=(.9, .9, .2)), .5, .7), .5)), 'Normal': N(t, 'ShaderNodeBump', i={'Strength': .7, 'Distance': .16, 'Height': noise(t, p, 1.9, 7.0, rough=.62)}).outputs[0]})
    return out(t, s.outputs[0], m)


def glow(name, colour, power, ribs=0.0, uneven=.35):
    paint_of(name, 'glow', colour, uneven, power=power); m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; f = mth(t, 'ADD', 1.0 - uneven, mth(t, 'MULTIPLY', noise(t, p, .8, 2.0), uneven * 2.0))
    e = N(t, 'ShaderNodeEmission', i={'Color': (*colour, 1), 'Strength': mth(t, 'MULTIPLY', f, power)}); return out(t, e.outputs[0], m)


def flow(name, foam=.5, base=(.030, .062, .064)):
    """Water that runs: it takes the sky and carries white streaks."""
    paint_of(name, 'water', base, foam); m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; n = noise(t, p, 1.0, 5.0, stretch=(1.5, 1.5, .35), rough=.65); c = mix(t, mth(t, 'MULTIPLY', step(t, n, .53, .64), foam), base, (.62, .72, .72))
    s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': c, 'Roughness': .07, 'Normal': N(t, 'ShaderNodeBump', i={'Strength': .5, 'Distance': .05, 'Height': noise(t, p, 3.0, 3.0)}).outputs[0]}); s.inputs['Specular IOR Level'].default_value = .9; return out(t, s.outputs[0], m)


def lantern(name, colour, power):
    """The skin of a lit box: tubes behind it show as brighter bands, dirt has settled at its foot."""
    paint_of(name, 'lantern', colour, power=power * 2.4); m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; z = N(t, 'ShaderNodeSeparateXYZ', i={0: p}).outputs[2]
    band = mth(t, 'ADD', .62, mth(t, 'MULTIPLY', mth(t, 'SINE', mth(t, 'MULTIPLY', z, 9.0)), .22)); dirt = step(t, noise(t, p, 1.0, 5.0, stretch=(1.1, 1.1, .5)), .30, .62); dead = N(t, 'ShaderNodeSeparateColor', i={0: N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .42}).outputs['Color']}).outputs[0]
    f = mth(t, 'MULTIPLY', mth(t, 'MULTIPLY', band, mth(t, 'ADD', .38, mth(t, 'MULTIPLY', dirt, .75))), mth(t, 'ADD', .45, mth(t, 'MULTIPLY', step(t, dead, .10, .30), .75)))
    c = mix(t, mth(t, 'MULTIPLY', dirt, .8), (colour[0] * .9, colour[1] * .62, colour[2] * .45), (colour[0], min(1, colour[1] * 1.35), colour[2] * 2.1)); e = N(t, 'ShaderNodeEmission', i={'Color': c, 'Strength': mth(t, 'MULTIPLY', f, power * 2.4)}); return out(t, e.outputs[0], m)


def steam(name, colour, power, thick=.5):
    """A breath of steam on a card that faces the camera."""
    m, t = _tree(name); uv = N(t, 'ShaderNodeTexCoord').outputs['UV']; q = N(t, 'ShaderNodeSeparateXYZ', i={0: uv}); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; n = noise(t, p, .85, 5.0, stretch=(1.0, 1.0, .6), rough=.6)
    x = mth(t, 'ABSOLUTE', mth(t, 'SUBTRACT', q.outputs[0], .5)); side = mth(t, 'SUBTRACT', 1.0, step(t, x, .08, .48)); top = mth(t, 'SUBTRACT', 1.0, step(t, q.outputs[1], .30, 1.0)); foot = step(t, q.outputs[1], 0.0, .12)
    f = mth(t, 'MULTIPLY', mth(t, 'MULTIPLY', side, mth(t, 'MULTIPLY', top, foot)), step(t, n, .36, .70)); e = N(t, 'ShaderNodeEmission', i={'Color': (*colour, 1), 'Strength': power}); tr = N(t, 'ShaderNodeBsdfTransparent'); return out(t, N(t, 'ShaderNodeMixShader', i={0: mth(t, 'MULTIPLY', f, thick), 1: tr.outputs[0], 2: e.outputs[0]}).outputs[0], m)


def card(at, wide, high, cam, m):
    a = Vector(at); d = Vector((cam[0] - a.x, cam[1] - a.y, 0)).normalized(); s = Vector((-d.y, d.x, 0)) * wide / 2; up = Vector((0, 0, high)); P = Part('steam'); P.add([a - s, a + s, a + s + up, a - s + up], [(0, 1, 2, 3)], m, [((0, 0), (1, 0), (1, 1), (0, 1))]); o = P.done(); o.visible_shadow = False; o.visible_diffuse = False; o.visible_glossy = False; return o


def pane(name, colour, power):
    """A lit window: every room has a light of its own, a blind, a shape behind the glass."""
    paint_of(name, 'pane', colour, power=power); m, t = _tree(name); p = N(t, 'ShaderNodeNewGeometry').outputs['Position']; room = N(t, 'ShaderNodeTexVoronoi', i={'Vector': p, 'Scale': .36}).outputs['Color']; s3 = N(t, 'ShaderNodeSeparateColor', i={0: room})
    c = mix(t, s3.outputs[1], colour, (colour[0], colour[1] * .72, colour[2] * .42)); c = mix(t, step(t, s3.outputs[2], .80, .86), c, (.55, .85, .80)); z = N(t, 'ShaderNodeSeparateXYZ', i={0: p}).outputs[2]
    shape = step(t, noise(t, p, 1.5, 2.0, stretch=(1.4, 1.4, .8)), .50, .56); f = mth(t, 'MULTIPLY', mth(t, 'ADD', .35, mth(t, 'MULTIPLY', s3.outputs[0], .95)), mth(t, 'SUBTRACT', 1.0, mth(t, 'MULTIPLY', shape, .62)))
    e = N(t, 'ShaderNodeEmission', i={'Color': c, 'Strength': mth(t, 'MULTIPLY', f, power)}); g = N(t, 'ShaderNodeBsdfGlossy', i={'Roughness': .08, 'Color': (.12, .13, .14, 1)}); a = N(t, 'ShaderNodeAddShader', i={0: e.outputs[0], 1: g.outputs[0]}); return out(t, a.outputs[0], m)


def glass(name):
    paint_of(name, 'glass', (.008, .012, .014), rough=.12); m, t = _tree(name); s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': (.008, .012, .014, 1), 'Roughness': .12}); return out(t, s.outputs[0], m)


def shaft(name, colour, power):
    """A cone of light in dusty air: brightest at its lamp, gone at its foot."""
    m, t = _tree(name); uv = N(t, 'ShaderNodeSeparateXYZ', i={0: N(t, 'ShaderNodeTexCoord').outputs['UV']}); lw = N(t, 'ShaderNodeLayerWeight', i={'Blend': .5}).outputs['Facing']
    f = mth(t, 'MULTIPLY', mth(t, 'POWER', uv.outputs[1], 1.4), mth(t, 'POWER', mth(t, 'SUBTRACT', 1.0, lw), 1.6)); e = N(t, 'ShaderNodeEmission', i={'Color': (*colour, 1), 'Strength': power}); tr = N(t, 'ShaderNodeBsdfTransparent')
    x = N(t, 'ShaderNodeMixShader', i={0: mth(t, 'MULTIPLY', f, .5), 1: tr.outputs[0], 2: e.outputs[0]}); return out(t, x.outputs[0], m)


# ---------------------------------------------------------------- masses

def _volume(v, faces):
    """Of a closed thing: more than nothing when its faces look outwards."""
    c = [sum(p[i] for p in v) / len(v) for i in range(3)]; t = 0.0
    for f in faces:
        a = [v[f[0]][i] - c[i] for i in range(3)]
        for j in range(1, len(f) - 1): b = [v[f[j]][i] - c[i] for i in range(3)]; d = [v[f[j + 1]][i] - c[i] for i in range(3)]; t += a[0] * (b[1] * d[2] - b[2] * d[1]) + a[1] * (b[2] * d[0] - b[0] * d[2]) + a[2] * (b[0] * d[1] - b[1] * d[0])
    return t / 6


class Part:
    """Gathers planes and makes one object of them."""

    def __init__(s, name): s.name, s.v, s.f, s.m, s.mats, s.uv, s.both = name, [], [], [], [], [], []

    def mat(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)

    def add(s, verts, faces, m, uv=None, fine=None):
        """One primitive. fine: how thick it is, metres; what is lit is seen from further away."""
        if fine is not None and fine * (3.0 if m.name in PAINTS and PAINTS[m.name]['power'] else 1.0) < THIN[DETAIL]: return
        k = len(s.v); verts = [tuple(v) for v in verts]; s.v += verts; i = s.mat(m); vol = _volume(verts, faces); both = abs(vol) < 1e-7
        for n, f in enumerate(faces): s.f.append([k + a for a in (f if vol >= 0 or both else reversed(f))]); s.m.append(i); s.uv.append(uv[n] if uv else None); s.both.append(both)

    def box(s, x0, y0, z0, x1, y1, z1, m, at=None, skip=''):
        v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        if at is not None: v = [at @ Vector(p) for p in v]
        f = {'d': (0, 3, 2, 1), 'u': (4, 5, 6, 7), 'f': (0, 1, 5, 4), 'r': (1, 2, 6, 5), 'b': (2, 3, 7, 6), 'l': (3, 0, 4, 7)}
        s.add(v, [q for k, q in f.items() if k not in skip], m, fine=sorted((abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)))[1])

    def prism(s, poly, a, b, m, at=None, axis='x', caps=True):
        """A profile (across, up) drawn along the street from a to b."""
        n = len(poly); mk = (lambda t, p: (t, p[0], p[1])) if axis == 'x' else (lambda t, p: (p[0], t, p[1])) if axis == 'y' else (lambda t, p: (p[0], p[1], t))
        v = [mk(a, p) for p in poly] + [mk(b, p) for p in poly]
        if at is not None: v = [at @ Vector(p) for p in v]
        f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        if caps: f += [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
        s.add(v, f, m, fine=sorted((abs(b - a), *(max(q[i] for q in poly) - min(q[i] for q in poly) for i in (0, 1))))[1])

    def tube(s, pts, r, m, at=None, n=10, flange=0.0, flange_mat=None):
        pts = [Vector(p) for p in pts]; n = max(4, round(n * SIDES[DETAIL])); flange = 0.0 if DETAIL else flange
        if at is not None: pts = [at @ p for p in pts]
        for a, b in zip(pts, pts[1:]):
            d = b - a; L = d.length
            if L < 1e-4: continue
            q = d.to_track_quat('Z', 'Y').to_matrix(); ring = [q @ Vector((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), 0)) for i in range(n)]
            s.add([a + w for w in ring] + [b + w for w in ring], [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))], m, fine=2 * r)
            if flange > 0.0:
                c = max(1, int(L / flange))
                for j in range(c + 1):
                    o = a + d * (j / c); R = r * 1.16; h = min(.05 + r * .12, .12); u = d.normalized() * h * .5; ring2 = [w * (R / r) for w in ring]
                    s.add([o - u + w for w in ring2] + [o + u + w for w in ring2], [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))], flange_mat or m)
        if r > .03: [s.ball(p, r * 1.04, m) for p in pts[1:-1]]

    def ball(s, c, r, m, n=8, k=5):
        n, k = max(4, round(n * SIDES[DETAIL])), max(3, round(k * SIDES[DETAIL]))
        v = [c + Vector((r * math.sin(math.pi * j / k) * math.cos(2 * math.pi * i / n), r * math.sin(math.pi * j / k) * math.sin(2 * math.pi * i / n), r * math.cos(math.pi * j / k))) for j in range(k + 1) for i in range(n)]
        s.add(v, [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(k) for i in range(n)], m, fine=2 * r)

    def bar(s, a, b, w, m, at=None):
        """A square bar from a to b."""
        a, b = Vector(a), Vector(b)
        if at is not None: a, b = at @ a, at @ b
        d = b - a; q = d.to_track_quat('Z', 'Y').to_matrix(); c = [q @ Vector((i * w / 2, j * w / 2, 0)) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        s.add([a + w for w in c] + [b + w for w in c], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0), (4, 5, 6, 7)], m, fine=w)

    def rail(s, pts, m, at=None, high=1.05, every=1.5, w=.05):
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b); L = (b - a).length; k = max(1, round(L / every)); up = Vector((0, 0, 1))
            for h in (high, high * .55): s.bar(a + up * h, b + up * h, w, m, at)
            for i in range(k + 1): p = a.lerp(b, i / k); s.bar(p, p + up * high, w, m, at)

    def wire(s, a, b, m, sag=.6, r=.018, at=None, n=9):
        a, b = Vector(a), Vector(b); s.tube([a.lerp(b, i / n) - Vector((0, 0, sag * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)], r, m, at, 4)

    def done(s, bevel=0.0, smooth=False):
        HELD.append((GROUP, s.v, s.f, [s.mats[i].name for i in s.m], s.both))
        if not DRAWS: return None
        me = bpy.data.meshes.new(s.name); me.from_pydata(s.v, [], s.f);
        for m in s.mats: me.materials.append(m)
        me.polygons.foreach_set('material_index', s.m)
        if any(u is not None for u in s.uv):
            lay = me.uv_layers.new(name='UVMap').data
            for poly, u in zip(me.polygons, s.uv):
                if u is not None:
                    for li, c in zip(poly.loop_indices, u): lay[li].uv = c
        me.validate(); me.update(); o = bpy.data.objects.new(s.name, me); bpy.context.scene.collection.objects.link(o)
        if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        if bevel > 0:
            b = o.modifiers.new('edge', 'BEVEL'); b.width = bevel; b.segments = 1; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(40); b.harden_normals = False
        return o


def place(x, y, z=0.0, yaw=0.0): return Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, 'Z')


# ---------------------------------------------------------------- what a street has

class Kit:
    def __init__(s):
        # The colours of the concepts of Lower Doggerland: cold grey-green concrete, rust, black, sodium light.
        s.wall = [plaster('wall_a', (.115, .135, .130), rust=.35), plaster('wall_b', (.150, .148, .128), rust=.3), plaster('wall_c', (.080, .105, .110), rust=.45), plaster('wall_d', (.135, .112, .092), rust=.3)]
        s.stone = plaster('stone', (.085, .095, .095), rust=.18, wet=.12); s.heavy = plaster('heavy', (.060, .072, .078), rust=.30)
        s.tin = [tin('tin_rust', (.150, .062, .036)), tin('tin_teal', (.060, .115, .110), rust=.4), tin('tin_ochre', (.190, .125, .045), rust=.45), tin('tin_grey', (.120, .125, .125), rust=.5)]
        s.iron = paint('iron', (.030, .032, .034), rust=.55); s.rust = paint('rusty', (.120, .048, .024), rust=.7); s.pipe = [paint('pipe_grey', (.105, .115, .115), rust=.45), paint('pipe_rust', (.140, .058, .028), rust=.6), paint('pipe_teal', (.050, .100, .098), rust=.4)]
        s.wood = paint('wood', (.105, .058, .030), rust=.1, rough=.7, metal=0.0); s.red = paint('red', (.300, .050, .032), rust=.3); s.yellow = paint('yellow', (.420, .250, .040), rust=.3); s.pale = paint('pale', (.33, .32, .28), rust=.2); s.dark = paint('dark', (.012, .013, .014), rust=.1)
        s.warm = glow('warm', (1.0, .55, .18), 3.6, uneven=.1); s.canopy = lantern('canopy', (1.0, .43, .10), 1.0); s.lamp = glow('lamp', (1.0, .72, .38), 40.0, uneven=0.0); s.tube = glow('tube', (.72, .95, 1.0), 16.0, uneven=0.0); s.sign_red = glow('sign_red', (1.0, .11, .05), 3.6, uneven=.3); s.sign_teal = glow('sign_teal', (.12, .80, .66), 2.6, uneven=.3); s.shopwall = pane('shopwall', (1.0, .66, .30), 3.4)
        s.lit = pane('lit', (1.0, .60, .24), 2.6); s.glass = glass('glass'); s.paving = slabs('paving'); s.floor = slabs('floor', base=(.095, .100, .096), wet=.2, long=.8, short=.8); s.water = flow('water', .35); s.fall = flow('fall', 1.0, (.30, .38, .38)); s.cloth = [paint('cloth%d' % i, c, rust=0.0, rough=.95, metal=0.0) for i, c in enumerate(((.26, .22, .17), (.20, .055, .040), (.055, .105, .115), (.30, .27, .24), (.10, .11, .10)))]
        s.faded = paint('faded', (.30, .27, .20), rust=.75, rough=.9, metal=0.0); s.fresh = random.Random(1); s.street_power = 900

    def lamp_at(s, what, at, energy, colour, size):
        """What gives light: a shop (a wide lamp under its ceiling), a door (a bulb over it), a street lamp (down)."""
        LAMPS.append((GROUP, what, at.copy()))
        if not DRAWS: return
        L = bpy.data.lights.new(what, {'shop': 'AREA', 'door': 'POINT', 'street': 'SPOT'}[what]); L.energy = energy; L.color = colour
        if what == 'shop': L.shape = 'RECTANGLE'; L.size, L.size_y = size
        else: L.shadow_soft_size = size
        if what == 'street': L.spot_size = math.radians(125); L.spot_blend = .6
        o = bpy.data.objects.new(what, L); bpy.context.scene.collection.objects.link(o); o.matrix_world = at

    def flood(s, kind, at, look, energy, colour, size, spot=60, blend=.5):
        """Cold light from high up: the floodlights of the tower, and what the sky leaves of itself between two walls."""
        if DRAWS: light(kind, at, look, energy, colour, size, spot, blend)['cold'] = True
        if kind == 'AREA': s.shine(Matrix.Translation(at) @ (Vector(look) - Vector(at)).to_track_quat('-Z', 'Y').to_matrix().to_4x4(), (0, 0, 0), (-size / 2, 0, 0), (0, size / 2, 0), colour, .28 * energy / (math.pi * size * size), cold=True)  # wires, washing and roofs are in the way of it

    def shine(s, at, middle, u, v, colour, power, both=False, cold=False):
        """Something flat and lit that wet stone is to show."""
        turn = at.to_3x3(); SHINES.append((at @ Vector(middle), turn @ Vector(u), turn @ Vector(v), [c * power for c in colour], both, cold))

    # -- what is solid
    def wall_at(s, x0, y0, z0, x1, y1, z1, at): WALLS.append((GROUP, at @ Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0))))

    def floor_at(s, kind, x0, y0, x1, y1, z, at): FLOORS.append((kind, at @ Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, z)), (abs(x1 - x0), abs(y1 - y0))))

    def spot(s, what, x, y, z, yaw, at, name=''): SPOTS.append((what, at @ place(x, y, z, yaw), name))

    def hum_at(s, what, x, y, z, pitch, at): HUMS.append((what, at @ Vector((x, y, z)), pitch))

    def steam_at(s, x, y, z, wide, high, warm, at): STEAMS.append((at @ Vector((x, y, z)), wide, high, warm))

    def fence(s, p, pts, m, at=None, high=1.05, every=1.5):
        """A railing that also holds one back."""
        p.rail(pts, m, at, high, every); q = [Vector(v) if at is None else at @ Vector(v) for v in pts]; RAILS.extend(zip(q, q[1:]))

    def steps(s, p, foot, head, wide, m, nose=None, solid=True, riser=.18, kind='steps'):
        """A flight from foot to head, its middle on that line. solid: masonry down to the foot, or treads between two cheeks."""
        a, b = Vector(foot), Vector(head); run = math.hypot(b.x - a.x, b.y - a.y); rise = b.z - a.z; n = max(1, round(rise / riser)); at = Matrix.Translation(a) @ Matrix.Rotation(math.atan2(b.y - a.y, b.x - a.x), 4, 'Z'); t, h, w = run / n, rise / n, wide / 2
        for i in range(n):
            z = (i + 1) * h; p.box(i * t, -w, -.3 if solid else z - .05, (i + 1) * t + (0 if solid else .02), w, z, m, at); p.box(i * t - .02, -w, z - .05, i * t + .04, w, z + .012, nose or m, at)
        if not solid: [p.prism([(0, -.25), (run, rise - .25), (run, rise + .05), (0, .05)], e * w - .04, e * w + .04, s.rust, at @ Matrix.Rotation(0, 4, 'Z'), axis='y') for e in (-1, 1)]
        FLIGHTS.append((kind, a, b, wide)); return at

    def door(s, p, x, z, at, m=None, w=1.0, lit=True):
        """A door in a wall at y = 0, with a sill and a lamp over it."""
        p.box(x - w / 2, -.02, z, x + w / 2, .05, z + 2.1, m or s.pipe[2], at); p.box(x - w / 2 - .12, -.02, z, x - w / 2, .10, z + 2.2, s.stone, at); p.box(x + w / 2, -.02, z, x + w / 2 + .12, .10, z + 2.2, s.stone, at); p.box(x - w / 2 - .2, -.02, z + 2.2, x + w / 2 + .2, .28, z + 2.28, s.tin[3], at)
        p.box(x - .18, .02, z + 1.45, x + .18, .06, z + 1.85, s.lit if lit else s.glass, at); p.box(x + w / 2 + .22, .0, z + 1.75, x + w / 2 + .34, .12, z + 1.98, s.lamp, at)

    def bulb(s, p, x, z, at, cold=False, watts=60):
        """In a cage on a short arm, out from a wall at y = 0: where nobody has paid for more light than that."""
        p.tube([(x, 0, z + .2), (x, .3, z + .2), (x, .3, z + .06)], .022, s.iron, at, 6); p.tube([(x, .3, z + .08), (x, .3, z + .02)], .12, s.dark, at, 9)
        p.tube([(x, .3, z + .02), (x, .3, z - .13)], .055, s.tube if cold else s.lamp, at, 9); s.lamp_at('door', at @ Matrix.Translation((x, .42, z - .18)), watts, (.62, .90, 1.0) if cold else (1, .68, .36), .12)

    # -- openings: real depth, never a picture on a wall
    def window(s, p, x, z, w, h, at, lit, r, kind=0):
        """Its frame stands proud, the glass lies .26 m behind the wall (at y = 0; the street is towards +y)."""
        g = s.lit if lit else s.glass; d = -.26; p.add([at @ Vector(v) for v in ((x, d, z), (x + w, d, z), (x + w, d, z + h), (x, d, z + h))], [(0, 1, 2, 3)][::1], g)
        p.box(x - .09, -.02, z - .14, x + w + .09, .13, z, s.stone, at); p.box(x - .09, -.02, z + h, x + w + .09, .09, z + h + .12, s.stone, at)
        k = 3 if w > 1.7 else 2
        for i in range(1, k): p.box(x + w * i / k - .035, d, z, x + w * i / k + .035, d + .08, z + h, s.iron, at)
        p.box(x, d, z + h * .62, x + w, d + .08, z + h * .62 + .06, s.iron, at)
        if kind == 1:
            for i in range(int(w / .16) + 1): p.box(x + i * .16, .02, z, x + i * .16 + .022, .05, z + h, s.iron, at)
        elif kind == 2: p.box(x, d + .1, z + h * .35, x + w, d + .16, z + h, s.tin[3], at)

    def holed(s, p, x0, x1, z0, z1, holes, m, at, thick=.3):
        """A wall at y -thick..0 round square holes that do not overlap in x: (x, z, w, h)."""
        x = x0
        for hx, hz, hw, hh in sorted(holes):
            if hx > x: p.box(x, -thick, z0, hx, 0, z1, m, at)
            if hz > z0: p.box(hx, -thick, z0, hx + hw, 0, hz, m, at)
            if hz + hh < z1: p.box(hx, -thick, hz + hh, hx + hw, 0, z1, m, at)
            x = hx + hw
        if x < x1: p.box(x, -thick, z0, x1, 0, z1, m, at)

    def cooler(s, p, x, z, at, w=.85):
        p.box(x, .04, z, x + w, .46, z + .58, s.pale, at); p.box(x + .06, .46, z + .06, x + w - .06, .475, z + .52, s.dark, at)
        for i in range(4): p.box(x + .06, .475, z + .11 + i * .11, x + w - .06, .488, z + .135 + i * .11, s.pale, at)
        p.bar((x + .1, 0, z - .3), (x + .1, .4, z), .04, s.iron, at); p.bar((x + w - .1, 0, z - .3), (x + w - .1, .4, z), .04, s.iron, at); p.tube([(x + w * .5, .1, z), (x + w * .5, .06, z - 1.3)], .022, s.dark, at, 5)

    def cage(s, p, x, z, w, h, at, lit, r):
        """A balcony somebody has closed with bars and lives in."""
        d = r.choice((.75, .95, 1.1)); p.box(x, 0, z - .12, x + w, d, z, s.stone, at); p.box(x - .06, 0, z + h, x + w + .06, d + .12, z + h + .05, r.choice(s.tin), at)
        for i in range(int(w / .19) + 1): p.box(x + i * .19, d - .035, z, x + i * .19 + .024, d - .011, z + h, s.iron, at)
        for zz in (0, h * .45, h - .05): p.box(x, d - .05, z + zz, x + w, d, z + zz + .045, s.iron, at)
        for e in (x, x + w - .04):
            for j in range(int(d / .22)): p.box(e, j * .22 + .1, z, e + .024, j * .22 + .124, z + h, s.iron, at)
        p.box(x + .08, .05, z, x + w - .08, d - .1, z + h * r.uniform(.3, .42), r.choice(s.cloth + [s.wood, s.tin[1]]), at)
        if lit: p.add([at @ Vector(v) for v in ((x + .1, .01, z + .1), (x + w - .1, .01, z + .1), (x + w - .1, .01, z + h - .1), (x + .1, .01, z + h - .1))], [(0, 1, 2, 3)], s.lit)
        for i in range(r.randint(0, 3)): c = x + .2 + i * .42; p.box(c, d + .02, z + h * .3, c + .34, d + .05, z + h * .85, r.choice(s.cloth), at)

    def pod(s, p, x, z, w, h, d, at, lit, r, legs=True):
        """A room of tin hung on the front of a house, on two slanting legs."""
        t = r.choice(s.tin); p.box(x, 0, z, x + w, d, z + h, t, at); p.box(x - .08, -.02, z - .16, x + w + .08, d + .06, z, s.rust, at); p.prism([(0, z + h), (d + .22, z + h - .10), (d + .22, z + h - .02), (0, z + h + .22)], x - .12, x + w + .12, r.choice(s.tin), at)
        for e in (x + .14, x + w - .14) if legs else (): p.bar((e, 0, z - 1.25), (e, d - .1, z - .14), .13, s.rust, at)
        q = at @ place(0, d + .30, 0); ww = min(1.15, w * .5); wx = x + r.uniform(.25, w - ww - .25); s.window(p, wx, z + .85, ww, 1.0, q, lit, r, r.choice((0, 1, 2)))

    def front(s, p, bays, wide, floors, z0, high, at, r, m, lively=.55, lit=.4, pods=.22, cages=.3, walk=None, land=None):
        """The upper floors: every opening has got something of its own over the years."""
        W = bays * wide
        for f in range(floors):
            z = z0 + f * high; holes = []
            for b in range(bays):
                x = b * wide; q = r.random(); on = r.random() < lit
                if walk is not None and z - .1 < walk < z + high - .1 and (land is None or b in land):
                    # Somebody walks past there, or a bridge lands: doors and flat windows, nothing that sticks out.
                    if b % 2 and land is None: holes.append((x + .55, walk + .9, 1.3, 1.0)); s.window(p, x + .55, walk + .9, 1.3, 1.0, at, on, r, 1)
                    else: s.door(p, x + wide * .5, walk, at, r.choice((s.pipe[2], s.pipe[1], s.wood)), lit=on)
                elif q < pods and f < floors and wide > 2.6: holes.append((x + .5, z + .7, wide - 1.0, 1.55)); s.pod(p, x + .28, z + r.uniform(.1, .35), wide - .56, high - r.uniform(.45, .7), r.choice((1.0, 1.35, 1.6)), at, on, r, walk is None or not z - high - .1 < walk < z - .1)
                elif q < pods + cages: w = wide - .9; holes.append((x + .45, z + .35, w, 2.0)); s.cage(p, x + .3, z + .16, wide - .6, 2.15, at, on, r)
                else:
                    w = r.choice((1.2, 1.5, 1.9)) if wide > 3 else 1.15; h = r.choice((1.35, 1.6)); xx = x + (wide - w) * r.uniform(.3, .7); holes.append((xx, z + .8, w, h)); s.window(p, xx, z + .8, w, h, at, on, r, r.choice((0, 0, 1, 2)))
                    if r.random() < lively: s.cooler(p, xx + r.uniform(0, w * .4), z + .06, at)
                    if r.random() < .3: p.prism([(0, z + h + 1.12), (.8, z + h + .82), (.8, z + h + .86), (0, z + h + 1.17)], xx - .2, xx + w + .2, r.choice(s.tin), at)
            s.holed(p, 0, W, z, z + high, holes, m, at); p.box(-.06, -.05, z - .16, W + .06, .14, z + .12, s.stone, at)

    def canopy_run(s, p, a, b, at, z=3.75, deep=1.7, name=None, r=None):
        """The swelling box of light over the pavement, after Mead: lit all over, ribs of iron, dark letters."""
        prof = [(-.1, z), (deep - .55, z), (deep, z + .28), (deep + .10, z + .72), (deep - .06, z + 1.12), (deep - .35, z + 1.30), (-.1, z + 1.30)]; p.prism(prof, a, b, s.canopy, at); big = [(y * 1.0 + (.05 if y > 0 else 0), zz + (.05 if zz > z + .5 else -.05)) for y, zz in prof]; k = max(1, round((b - a) / 1.45))
        for i in range(k + 1): x = a + (b - a) * i / k; p.prism(big, x - .055, x + .055, s.iron, at)
        p.prism([(-.1, z + 1.30), (deep - .3, z + 1.30), (deep - .2, z + 1.42), (-.1, z + 1.62)], a - .1, b + .1, s.heavy, at)
        for i in range(max(1, round((b - a) / 4))): LAMPS.append((GROUP, 'canopy', at @ Matrix.Translation((a + (i + .5) * (b - a) / max(1, round((b - a) / 4)), 1.3, z - .3))))
        if name: s.word(name, at @ place((a + b) / 2, deep + .125, z + .52, 0), .62, s.dark, tilt=0.0, wide=(b - a) * .86)
        half = (b - a) / 2; s.shine(at, (a + half, deep, z + .66), (-half, 0, 0), (0, 0, .58), (1.0, .42, .12), 1.0); s.shine(at, (a + half, deep / 2, z + .04), (half, 0, 0), (0, -deep / 2 - .1, 0), (1.0, .42, .12), 1.0)

    def word(s, text, at, size, m, tilt=0.0, wide=None, deep=.03, vertical=False):
        """Letters that stand on a wall and look at the street (+y)."""
        if DETAIL == 2 and size < .5: return None
        c = bpy.data.curves.new('word', 'FONT'); c.body = '\n'.join(text) if vertical else text; c.font = bpy.data.fonts.load(FONT, check_existing=True); c.size = size; c.extrude = 0.0 if DETAIL else deep; c.align_x = 'CENTER'; c.align_y = 'CENTER' if vertical else 'BOTTOM'; c.space_line = .82; c.resolution_u = (3, 2, 1)[DETAIL]
        o = bpy.data.objects.new('word', c); bpy.context.scene.collection.objects.link(o); c.materials.append(m); bpy.context.view_layer.update()
        k = 1.0 if wide is None or o.dimensions.x < wide else wide / o.dimensions.x
        o.matrix_world = at @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(math.pi / 2 + tilt, 4, 'X') @ Matrix.Diagonal((k, k, 1, 1)); bpy.context.view_layer.update()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); HELD.append((GROUP, [tuple(o.matrix_world @ v.co) for v in me.vertices], [list(q.vertices) for q in me.polygons], [m.name] * len(me.polygons), [False] * len(me.polygons))); bpy.data.meshes.remove(me)
        if not DRAWS: bpy.data.objects.remove(o); bpy.data.curves.remove(c); return None
        return o

    def column(s, p, x, y, z0, z1, at, r=.62, m=None):
        m = m or s.heavy; n = max(6, round(12 * SIDES[DETAIL]))
        def drum(R0, R1, a, b): p.add([at @ Vector((x + R * math.cos(2 * math.pi * i / n), y + R * math.sin(2 * math.pi * i / n), h)) for R, h in ((R0, a), (R1, b)) for i in range(n)], [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))], m)
        h = z1 - z0; drum(r * 1.32, r * 1.32, z0, z0 + .32); drum(r * 1.32, r, z0 + .32, z0 + .62); drum(r, r * .94, z0 + .62, z1 - .85); drum(r * .94, r * 1.42, z1 - .85, z1 - .42); drum(r * 1.42, r * 1.42, z1 - .42, z1)
        for a in (.38, .5): drum(r * 1.13, r * 1.13, z0 + h * a, z0 + h * a + .13)

    def shop(s, p, x, w, z, h, at, r, kind, name=None, gap=0.0, room=1.9):
        """The ground floor behind the arcade. kind: counter, shut, door. room: how far it is from the counter to the shelves."""
        if kind == 'counter': s.spot('counter', x + w / 2, -.24, z, 0, at, '%s|%.2f' % (name, gap))
        elif kind == 'door': s.spot('door', x + w / 2, .05, z, 0, at)
        if kind == 'counter':
            back = -room; shelf = .32 if room > 1.5 else .16; p.add([at @ Vector(v) for v in ((x + .1, back, z), (x + w - .1, back, z), (x + w - .1, back, z + h), (x + .1, back, z + h))], [(0, 1, 2, 3)], s.shopwall); p.box(x + .1, back, z + h - .02, x + w - .1, 0, z + h + .1, s.pale, at); p.box(x, back, z, x + .1, 0, z + h, s.wall[3], at); p.box(x + w - .1, back, z, x + w, 0, z + h, s.wall[3], at)
            for i in range(3): p.box(x + .3, back + .02, z + 1.15 + i * .5, x + w - .3, back + shelf, z + 1.19 + i * .5, s.wood, at); [p.box(x + .4 + j * .3, back + .04, z + 1.19 + i * .5, x + .4 + j * .3 + r.uniform(.1, .22), back + shelf * .75, z + 1.19 + i * .5 + r.uniform(.12, .36), r.choice([s.red, s.pale, s.pipe[2], s.wood, s.dark, s.yellow]), at) for j in range(int((w - .8) / .3))]
            p.box(x + .15, -.16, z, x + w - .15, .22, z + .98, r.choice([s.wood, s.tin[1], s.tin[0]]), at); p.box(x + .05, -.22, z + .98, x + w - .05, .42, z + 1.05, s.wood, at)
            for j in range(int(w / .55)): c = x + .4 + j * .55; q = r.random(); p.tube([(c, .02, z + 1.05), (c, .02, z + 1.05 + r.uniform(.12, .34))], r.uniform(.05, .13), r.choice([s.pale, s.red, s.dark, s.rust]), at, 8)
            p.box(x + .2, -.2, z + h - .5, x + w - .2, -.14, z + h - .02, r.choice([s.cloth[1], s.cloth[2]]), at); [p.box(x + .2 + i * (w - .4) / 5 + .02, -.19, z + h - 1.0, x + .2 + (i + 1) * (w - .4) / 5 - .02, -.15, z + h - .5, s.cloth[1], at) for i in range(5)]
            s.shine(at, (x + w / 2, back, z + 1.6), (.1 - w / 2, 0, 0), (0, 0, .5), (1.0, .66, .30), 1.1)
            s.lamp_at('shop', at @ Matrix.Translation((x + w / 2, -.7, z + h - .12)) @ Matrix.Rotation(math.radians(-24), 4, 'X'), 150, (1.0, .66, .34), (w * .7, .8))
        elif kind == 'hatch':
            back = -1.0; p.add([at @ Vector(v) for v in ((x, back, z), (x + w, back, z), (x + w, back, z + h), (x, back, z + h))], [(0, 1, 2, 3)], s.shopwall); p.box(x, back, z - .02, x + w, 0, z, s.pale, at); [p.box(x + .2 + j * .32, back + .04, z + .5, x + .2 + j * .32 + r.uniform(.12, .24), back + .2, z + .5 + r.uniform(.14, .42), r.choice([s.red, s.pale, s.pipe[2], s.dark]), at) for j in range(int((w - .4) / .32))]; p.box(x + .1, back, z + .46, x + w - .1, back + .24, z + .5, s.wood, at)
        elif kind == 'shut':
            p.box(x + .12, -.22, z, x + w - .12, -.12, z + h - .35, r.choice(s.tin), at); p.box(x, -.3, z + h - .4, x + w, .1, z + h, s.iron, at); [p.box(e, -.25, z, e + .12, .02, z + h, s.iron, at) for e in (x, x + w - .12)]
        else:
            p.box(x, -.3, z, x + w, -.02, z + h, s.wall[r.randrange(4)], at); p.box(x + w / 2 - .55, -.03, z, x + w / 2 + .55, .03, z + 2.15, s.pipe[2], at); p.box(x + w / 2 - .68, -.03, z + 2.15, x + w / 2 + .68, .12, z + 2.3, s.stone, at); p.box(x + w / 2 - .3, .0, z + 2.42, x + w / 2 + .3, .16, z + 2.56, s.lamp, at)
            s.lamp_at('door', at @ Matrix.Translation((x + w / 2, .5, z + 2.35)), 60, (1, .68, .36), .15)
        if name: p.box(x + .1, .0, z + h + .05, x + w - .1, .12, z + h + .55, s.dark, at); s.word(name, at @ place(x + w / 2, .125, z + h + .12), .36, s.warm, wide=w * .85)

    def guts(s, p, W, z0, z1, at, r, big=True):
        """What was screwed on when the pipes within gave out: three sizes, and none of them straight for long."""
        if big: z = z0 + .75; a = r.uniform(.05, .3) * W; p.tube([(-.2, .48, z), (a, .48, z), (a + .5, .48, z + .75), (W + .2, .48, z + .75)] if r.random() < .5 else [(-.2, .48, z), (W + .2, .48, z)], .35, r.choice(s.pipe), at, 12, 1.9, s.iron)
        for k in range(2):
            x = r.uniform(.1, .9) * W; y = .28 + .3 * k; zt = r.uniform(z0 + 3, z1); p.tube([(x, y, z0 + .2), (x, y, zt), (x + r.choice((-1, 1)) * r.uniform(1.2, 3.0), y, zt), (x + r.uniform(-.2, .2), y, z1 + .6)][:3], .175, r.choice(s.pipe), at, 9, 1.6, s.iron)
        for k in range(5): x = r.uniform(.02, .98) * W; p.tube([(x, .10, z0 + .1), (x, .10, r.uniform(z0 + 2, z1 + .4)), (x + r.uniform(-1.6, 1.6), .10, r.uniform(z0 + 3, z1 + .4))][:r.choice((2, 3))], r.choice((.035, .055, .075)), r.choice(s.pipe + [s.dark]), at, 6)
        for k in range(3): z = r.uniform(z0 + .3, z1); p.wire((r.uniform(0, W * .3), .12, z), (r.uniform(W * .6, W), .12, z + r.uniform(-1, 1)), s.dark, r.uniform(.2, .8), .02, at)

    def roof(s, p, W, D, z, at, r, cells=2):
        p.box(-.1, -D, z, W + .1, .12, z + .22, s.stone, at); p.box(-.1, -.12, z + .22, W + .1, .12, z + .95, s.wall[r.randrange(4)], at); x = r.uniform(.2, 1.0)
        while x < W - 2.2:
            w = r.uniform(2.3, 3.4); d = r.uniform(2.3, 3.2)
            for k in range(r.choice((1, 1, 2, 3)) if cells else 0):
                e = r.uniform(-.4, .4); y0 = -.5 - d + (r.uniform(0, .7) if k else 0); zz = z + .22 + k * 2.45; p.box(x + e, y0, zz, x + e + w, y0 + d, zz + 2.35, r.choice(s.tin), at); s.wall_at(x + e, y0, zz, x + e + w, y0 + d, zz + 2.4, at); p.prism([(y0 - .15, zz + 2.35), (y0 + d + .25, zz + 2.30), (y0 + d + .25, zz + 2.38), (y0 - .15, zz + 2.55)], x + e - .15, x + e + w + .15, r.choice(s.tin), at); s.window(p, x + e + .5, zz + .8, 1.1, .95, at @ place(0, y0 + d + .28), r.random() < .5, r, r.choice((0, 1)))
            x += w + r.uniform(.1, 1.4)
        for k in range(3): x = r.uniform(.5, W - .5); y = -r.uniform(1, D - .6); h = r.uniform(3, 7); p.tube([(x, y, z), (x, y, z + h)], .03, s.iron, at, 5); [p.bar((x - .4 + .1 * i, y, z + h - .3 - i * .22), (x + .4 - .1 * i, y, z + h - .3 - i * .22), .02, s.iron, at) for i in range(3)]
        x = r.uniform(1, W - 1); y = -r.uniform(1.6, D - 1.2); p.tube([(x, y, z + 1.4), (x, y, z + 3.4)], .85, r.choice((s.pipe[1], s.pipe[0])), at, 14, .9, s.iron); [p.bar((x + a, y + b, z), (x + a, y + b, z + 1.4), .1, s.rust, at) for a in (-.6, .6) for b in (-.6, .6)]

    def house(s, at, bays, wide, floors, deep, seed, arcade=3.0, ground=4.1, high=2.9, shops=(), canopy=None, lit=.42, cells=2, pods=.22, cages=.3, name='house', big=True, sides=(0, 0), walk=None, land=None, back=False, room=1.9):
        """at: the left foot of the upper front, y towards the street. The arcade goes back under it."""
        r = random.Random(seed); p = Part(name); m = s.wall[r.randrange(4)]; W = bays * wide; z1 = ground + floors * high
        s.wall_at(0, -deep, ground + .35, W, .1, z1 + .9, at); s.rooms(W, arcade, deep, ground, shops, at, room)
        # the arcade: a floor, a ceiling, columns, and rooms at its back
        p.box(0, -deep, -.3, W, .55, .12, s.floor, at); p.box(0, -deep, ground - .35, W, -.3, ground, s.heavy, at); p.box(0, -deep, .12, W, -arcade - room - .1, ground - .35, m, at)
        k = max(2, round(W / 5.8)); w = W / max(1, len(shops) or 1); doors_ = [(i + .5) * w for i, (kind, nm) in enumerate(shops) if kind == 'door']; feet = []
        for i in range(k):
            x = W * (i + .5) / k
            for c in doors_: x = c + (1.45 if x >= c and c + 1.45 < W - .7 else -1.45) if abs(x - c) < 1.4 else x
            feet.append(x); s.column(p, x, -.62, .12, ground - .35, at); s.wall_at(x - .68, -1.30, 0, x + .68, .06, ground - .75, at); p.box(-.05, -1.25, ground - .75, W + .05, .02, ground - .35, s.heavy, at)
        q = at @ place(0, -arcade); w = W / max(1, len(shops) or 1)
        def gap(c):
            near = min(feet, key=lambda x: abs(x - c)); d = c - near; return 0.0 if abs(d) > 1.25 else (1.35 if d >= 0 else -1.35) - d
        for i, (kind, nm) in enumerate(shops): s.shop(p, i * w, w, .12, 3.0, q, r, kind, nm, gap((i + .5) * w), room)
        p.box(0, -arcade - .3, 3.12, W, -arcade - .02, ground - .3, m, at); [p.box(i * w - .16, -arcade - room - .1, .12, i * w + .16, -arcade + .16, ground - .35, s.stone, at) for i in range(len(shops) + 1)]
        for i in range(int(W / 3.4)): x = 1.7 + i * 3.4; p.box(x - .5, -arcade * .55 - .06, ground - .42, x + .5, -arcade * .55 + .06, ground - .35, s.tube if (i + seed) % 3 == 0 else s.lamp, at)
        # the old house over it
        p.box(0, -deep, ground, W, -.3, z1, m, at); s.front(p, bays, wide, floors, ground, high, at, r, m, lit=lit, pods=pods, cages=cages, walk=walk, land=land)
        if canopy: s.canopy_run(p, .15, W - .15, at, ground - .32, name=canopy, r=r)
        # its ends: from which floor on there is something on them, or None
        for e in (0, 1):
            if sides[e] is not None:
                q = at @ (place(0, -deep, 0, math.pi / 2) if e == 0 else place(W, 0, 0, -math.pi / 2)); n = max(2, int(deep / 3.0)); w_ = deep / n
                for f in range(sides[e], floors):
                    for i in range(n):
                        c = r.random(); zz = ground + f * high
                        if c < .42: s.window(p, i * w_ + w_ * .3, zz + .85, 1.1, 1.3, q @ place(0, .29), r.random() < lit, r, r.choice((0, 1, 2)))
                        elif c < .60: s.cooler(p, i * w_ + .8, zz + .7, q)
                        elif c < .72: s.cage(p, i * w_ + .4, zz + .2, w_ - .8, 2.0, q, r.random() < lit, r)
                if sides[e] < floors: s.guts(p, deep, ground - 2.5 if sides[e] == 0 else ground + sides[e] * high, z1, q, r, False)
                p.box(0, -.02, ground - .16, deep, .10, ground + .12, s.stone, q)
        s.guts(p, W, ground + 1.0 if walk is None or land else walk + 2.9, z1, at, r, big and walk is None)
        if back: s.behind(p, W, z1, high, ground, at @ place(W, -deep, 0, math.pi), random.Random(seed + 500), lit)
        s.roof(p, W, deep, z1, at, r, cells); return p.done(.0)

    def rooms(s, W, arcade, deep, ground, shops, at, room):
        """What is solid of a ground floor: all of it, but for a niche behind every counter for whoever sells there."""
        inner = -arcade - room - .1; n = max(1, len(shops)); w = W / n; sells = [i < len(shops) and shops[i][0] == 'counter' for i in range(n)]
        s.wall_at(0, -deep, -.3, W, inner, ground, at); s.floor_at('arcade', 0, inner if any(sells) else -arcade, W, .55, .12, at)
        for i in range(n):
            a, b = i * w, (i + 1) * w
            if not sells[i]: s.wall_at(a, inner, -.3, b, -arcade, ground, at); continue
            for c in (a, b - .12): s.wall_at(c, inner, -.3, c + .12, -arcade, ground, at)
            s.wall_at(a, -arcade - .06, 0, b, -arcade + .32, 1.05, at); s.wall_at(a, inner, 3.12, b, -arcade, ground, at)

    def behind(s, p, W, z1, high, ground, at, r, lit):
        """The back of a house, seen from a lane: a door, small windows, what hums and drips."""
        x = r.uniform(1.2, W - 1.2); s.door(p, x, .02, at, s.pipe[1], .9, True); s.spot('door', x, .05, .02, 0, at); z = ground
        while z < z1 - 1:
            for i in range(int(W / 2.6)):
                c = r.random(); a = i * 2.6 + r.uniform(.4, .9)
                if c < .42: s.window(p, a, z + .9, .9, 1.0, at @ place(0, .28), r.random() < lit, r, r.choice((0, 1, 1)))
                elif c < .62: s.cooler(p, a, z + .5, at)
            z += high
        # down in the lane: hatches with somebody behind them, shutters, meters, fans, and two bulbs to a house
        for i in range(int(W / 2.7)):
            a = .3 + i * 2.7 + r.uniform(0, .4); c = r.random()
            if abs(a + .8 - x) < 1.75: continue
            if c < .36: s.window(p, a, 1.2, 1.35, 1.0, at @ place(0, .28), r.random() < .75, r, 2)
            elif c < .56: p.box(a, -.02, .02, a + 1.7, .05, 2.3, r.choice(s.tin), at); p.box(a - .08, -.02, 2.3, a + 1.78, .16, 2.56, s.iron, at); [p.box(e, -.02, .02, e + .1, .09, 2.3, s.iron, at) for e in (a - .08, a + 1.68)]
            elif c < .82:
                for j in range(3): q = a + j * .52; h = .5 + .25 * (j % 2); p.box(q, .0, 1.0, q + .44, .17, 1.0 + h, r.choice((s.dark, s.pipe[2], s.iron, s.pipe[0])), at); p.tube([(q + .22, .1, 1.0 + h), (q + .22, .1, 3.2)], .03, s.dark, at, 6)
            else: s.cooler(p, a, .6, at); p.tube([(a + .2, .12, 1.3), (a + .2, .12, 3.2)], .06, r.choice(s.pipe), at, 7)
        for i, e in enumerate((.27, .76)): a = W * e; s.bulb(p, a if abs(a - x) > .6 else x + .9, 2.75, at, cold=(i + int(W)) % 3 == 0)
        for k in range(4): x = r.uniform(.3, W - .3); p.tube([(x, .12, .1), (x, .12, r.uniform(3, z1))], r.choice((.05, .08, .13)), r.choice(s.pipe), at, 7)
        p.tube([(-.1, .34, ground - .7), (W + .1, .34, ground - .7)], .2, r.choice(s.pipe), at, 9, 2.2, s.iron)

    def sign(s, p, x, z, h, at, text, m, out_=1.2, w=.75, arms=(.15, .85)):
        """One big upright sign on two arms, the size of two floors."""
        p.box(x - .16, .35 + out_ - w / 2, z, x + .16, .35 + out_ + w / 2, z + h, s.dark, at); [p.box(x + e * .17 - .012, .35 + out_ - w / 2 + .05, z + .05, x + e * .17 + .012, .35 + out_ + w / 2 - .05, z + h - .05, m, at) for e in (-1, 1)]
        for zz, stay in ((z + h * arms[0], -.9), (z + h * arms[1], 1.2)): p.bar((x, 0, zz), (x, .35 + out_ - w / 2, zz), .09, s.iron, at); p.wire((x, 0, zz + stay), (x, .35 + out_, zz), s.dark, 0, .015, at)
        s.shine(at, (x, .35 + out_, z + h / 2), (0, w / 2, 0), (0, 0, h / 2), {s.sign_red: (1.0, .11, .05), s.sign_teal: (.12, .80, .66)}.get(m, (1.0, .55, .18)), 2.2, both=True)
        n = len(text); size = min(w * .95, h / n * .98)
        for e in (-1, 1):
            for i, c in enumerate(text): s.word(c, at @ Matrix.Translation((x + e * .185, .35 + out_, z + h - (i + .86) * h / n)) @ Matrix.Rotation(-e * math.pi / 2, 4, 'Z'), size, s.dark)

    def lampost(s, p, x, y, at, h=5.4, arm=1.4):
        p.tube([(x, y, 0), (x, y, h), (x, y + arm, h + .25)], .07, s.iron, at, 8); s.wall_at(x - .12, y - .12, 0, x + .12, y + .12, h, at); p.box(x - .16, y + arm - .5, h + .12, x + .16, y + arm + .2, h + .24, s.dark, at); p.box(x - .11, y + arm - .45, h + .09, x + .11, y + arm + .15, h + .125, s.lamp, at)
        # It looks a little inwards: the street is what it is there for, not the slope behind it.
        s.lamp_at('street', at @ Matrix.Translation((x, y + arm - .15, h + .05)) @ Matrix.Rotation(math.radians(13), 4, 'X'), s.street_power, (1.0, .66, .32), .2)

    def clutter(s, p, x, y, at, r, n=6, spread=1.3, deep=.4):
        for i in range(n):
            a, b = x + r.uniform(-spread, spread), y + r.uniform(-deep, deep); k = r.random(); q = at @ place(a, b, 0, r.uniform(-.4, .4))
            if k < .45: c = r.randint(1, 4); [p.box(-.24, -.17, j * .3, .24, .17, j * .3 + .27, r.choice([s.yellow, s.pipe[2], s.red, s.wood, s.pipe[0]]), q) for j in range(c)]; c > 1 and s.wall_at(-.24, -.17, 0, .24, .17, c * .3, q)
            elif k < .7: p.tube([(0, 0, 0), (0, 0, .86)], .29, r.choice(s.pipe), q, 12, .28, s.iron); s.wall_at(-.29, -.29, 0, .29, .29, .86, q)
            elif k < .85: s.wall_at(-.38, -.28, 0, .38, .28, .54, q); p.box(-.35, -.25, 0, .35, .25, .5, s.wood, q); p.box(-.38, -.28, .5, .38, .28, .54, s.pale, q)
            else: p.tube([(0, 0, 0), (0, 0, .95)], .13, r.choice([s.red, s.pale, s.pipe[2]]), q, 10); p.tube([(0, 0, .95), (0, 0, 1.08)], .05, s.iron, q, 8)

    def stool(s, p, x, y, at, z=0.0): p.tube([(x, y, z), (x, y, z + .58)], .035, s.iron, at, 6); p.tube([(x, y, z + .56), (x, y, z + .64)], .17, s.red, at, 10); p.tube([(x, y, z), (x, y, z + .03)], .16, s.iron, at, 10)

    def catwalk(s, p, x0, x1, at, z=5.85, deep=1.5, every=2.6, gaps=()):
        """A steel walk along a front (y = 0, the street towards +y), on brackets, a railing at its outer edge but for the gaps."""
        p.box(x0, .02, z - .07, x1, deep, z, s.iron, at); p.box(x0, deep - .06, z - .22, x1, deep, z + .02, s.rust, at); p.box(x0, .02, z - .2, x1, .1, z - .07, s.rust, at); n = max(1, round((x1 - x0) / every))
        for i in range(n + 1): x = x0 + .1 + (x1 - x0 - .2) * i / n; p.box(x - .04, .05, z - .19, x + .04, deep, z - .07, s.rust, at)
        for i in range(int((x1 - x0) / .62)): p.box(x0 + i * .62, .1, z, x0 + i * .62 + .05, deep - .06, z + .012, s.rust, at)
        a = x0
        for g0, g1 in list(gaps) + [(x1, x1)]:
            if g0 - a > .2: s.fence(p, [(a, deep - .04, z), (g0, deep - .04, z)], s.rust, at, every=1.3)
            a = g1
        s.floor_at('steel', x0, 0, x1, deep, z, at)

    def hive(s, p, at, cells, floors, seed, wide=2.9, high=2.5, deep=3.0, walk=1.0):
        """Rooms of tin stacked against a wall (its foot at y = 0, the open side towards +y), a walk before every floor and ladders between."""
        r = random.Random(seed); W = cells * wide
        for f in range(floors):
            z = f * high; n = cells - (r.randint(0, 2) if f == floors - 1 else 0); a = r.randint(0, cells - n)
            for c in range(a, a + n):
                x = c * wide; e = r.uniform(-.12, .12); p.box(x + .05, 0, z + .06, x + wide - .05, deep + e, z + high - .06, r.choice(s.tin), at); p.box(x, 0, z - .02, x + wide, deep + e + .05, z + .08, s.rust, at); q = at @ place(0, deep + e)
                s.door(p, x + wide * r.choice((.26, .74)), z + .1, q, r.choice(s.pipe), .82, r.random() < .5); s.window(p, x + wide * .5 - .02 if r.random() < .5 else x + .3, z + 1.05, .85, .8, q @ place(0, .28), r.random() < .5, r, r.choice((0, 1)))
                if r.random() < .5: s.cooler(p, x + r.uniform(.3, wide - 1.2), z + high - .75, q)
            if f: s.wall_at(0, deep, z - .1, W, deep + walk, z, at); p.box(0, deep, z - .07, W, deep + walk, z, s.iron, at); p.rail([(0, deep + walk - .05, z), (W, deep + walk - .05, z)], s.rust, at, every=1.5); [p.bar((i * wide + .05, deep + walk - .06, 0), (i * wide + .05, deep + walk - .06, z), .09, s.rust, at) for i in range(cells + 1)] if f == floors - 1 else None
            for i in range(3): s.bulb(p, (i + .3 + .4 * (f % 2)) * W / 3, z + high - .45, at @ place(0, deep + .12), cold=(i + f) % 4 == 2, watts=46)
            x = r.uniform(.2, .8) * W
            if f < floors - 1: [p.bar((x + e, deep + walk - .35, z), (x + e, deep + walk - .1, z + high + .9), .05, s.iron, at) for e in (-.22, .22)]; [p.bar((x - .22, deep + walk - .35 + .25 * i / 11, z + .28 * i), (x + .22, deep + walk - .35 + .25 * i / 11, z + .28 * i), .035, s.iron, at) for i in range(1, 12)]
        p.prism([(-.1, floors * high), (deep + .5, floors * high - .18), (deep + .5, floors * high - .10), (-.1, floors * high + .16)], -.2, W + .2, s.tin[0], at); s.wall_at(0, 0, 0, W, deep + .1, floors * high, at)

    def retain(s, p, a, b, top, thick=.55, foot=0.0, low=1.05, every=2.8, drips=True):
        """A wall that holds up a slope, from a to b, its face on that line and the slope to the left of it. top(x, y): how high the slope is there."""
        a, b = Vector((*a, 0)), Vector((*b, 0)); L = (b - a).length; at = Matrix.Translation(a) @ Matrix.Rotation(math.atan2(b.y - a.y, b.x - a.x), 4, 'Z'); n = max(1, round(L / every)); r = random.Random(int(a.x * 7 + b.x * 13))
        for i in range(n):
            x0, x1 = L * i / n, L * (i + 1) / n; q = at @ Vector(((x0 + x1) / 2, thick + .7, 0)); h = max(low, top(q.x, q.y) + .35); h = round(h / .4) * .4
            p.box(x0, 0, foot - .3, x1, thick, h, s.stone, at); p.box(x0, -.06, h - .06, x1, thick + .1, h + .1, s.wall[1], at); p.box(x0 - .22, -.08, foot - .3, x0 + .22, .02, h - .25, s.heavy, at); s.wall_at(x0, 0, foot - .3, x1, thick, h + .1, at)
            if drips and h > 1.6:
                for j in range(2): x = x0 + (x1 - x0) * (.32 + .4 * j); z = r.uniform(.5, min(1.5, h - .6)); p.tube([(x, -.08, foot + z), (x, .05, foot + z + .02)], .05, s.rust, at, 7); p.box(x - .07, -.012, foot, x + .07, -.002, foot + z - .04, s.fall, at) if r.random() < .5 else None
        return at

    def gutter(s, p, x0, x1, y, at, wide=.55, z=0.0, every=.12):
        """An open drain with a grate over it: kerbs, water, bars one can hear underfoot."""
        w = wide / 2; p.box(x0, y - w - .14, z - .5, x1, y - w, z + .015, s.stone, at); p.box(x0, y + w, z - .5, x1, y + w + .14, z + .015, s.stone, at); p.box(x0, y - w, z - .34, x1, y + w, z - .30, s.water, at); n = int((x1 - x0) / every)
        for i in range(n):
            if int(i / 21) % 5 != 3: x = x0 + i * every; p.box(x, y - w, z - .045, x + .04, y + w, z + .004, s.iron, at)
        for e in (-w * .5, w * .5): p.box(x0, y + e - .015, z - .05, x1, y + e + .015, z - .006, s.iron, at)


# ---------------------------------------------------------------- people

DYES = [((.105, .085, .060), (.040, .046, .055), (.30, .24, .16)), ((.060, .075, .078), (.050, .046, .040), (.32, .10, .05)), ((.150, .110, .050), (.045, .045, .050), (.10, .16, .17)), ((.050, .050, .055), (.028, .030, .034), (.22, .20, .17)), ((.120, .040, .030), (.050, .050, .050), (.24, .22, .18)), ((.090, .100, .085), (.070, .058, .044), (.35, .22, .08)), ((.170, .155, .125), (.060, .062, .066), (.12, .06, .04))]
_people = {}


def people():
    if not _people:
        for f in sorted(glob.glob(BUILD + 'people/*.bin')):
            k = os.path.basename(f)[:-4].split('_'); d = open(f, 'rb').read(); nv, ni = struct.unpack('<ii', d[:8]); v = struct.unpack('<%df' % (nv * 3), d[8:8 + nv * 12]); o = 8 + nv * 12; uv = struct.unpack('<%df' % (nv * 2), d[o:o + nv * 8]); o += nv * 8; ix = struct.unpack('<%di' % ni, d[o:o + ni * 4])
            me = bpy.data.meshes.new('person'); me.from_pydata([(v[i * 3], -v[i * 3 + 2], v[i * 3 + 1]) for i in range(nv)], [], [(ix[i], ix[i + 2], ix[i + 1]) for i in range(0, ni, 3)]); lay = me.uv_layers.new(name='UVMap').data
            for loop in me.loops: lay[loop.index].uv = (uv[loop.vertex_index * 2], 1 - uv[loop.vertex_index * 2 + 1])
            me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.update(); name = os.path.basename(f)[:-4]; look = next(l for l in sorted(LOOK_NAMES, key=len, reverse=True) if '_' + l + '_' in name); _people.setdefault(k[1], []).append((me, look))
    return _people


LOOK_NAMES = [os.path.basename(f)[:-5] for f in glob.glob(LOOKS + '*.webp')]
_cloth = {}


def cloth(look, dye):
    if (look, dye) not in _cloth:
        m, t = _tree('person'); a = N(t, 'ShaderNodeTexImage'); a.image = bpy.data.images.load(LOOKS + look + '.webp', check_existing=True); b = N(t, 'ShaderNodeTexImage'); b.image = bpy.data.images.load(LOOKS + look + '_worn.png', check_existing=True); b.image.colorspace_settings.name = 'Non-Color'
        c = N(t, 'ShaderNodeSeparateColor', i={0: b.outputs[0]}); u, l, ac = DYES[dye]; g = mth(t, 'MULTIPLY', N(t, 'ShaderNodeSeparateColor', i={0: a.outputs[0]}).outputs[1], 3.2); d = mix(t, c.outputs[1], u, l); d = mix(t, c.outputs[2], d, ac); d = mix(t, 1.0, d, N(t, 'ShaderNodeCombineColor', i={0: g, 1: g, 2: g}).outputs[0], 'MULTIPLY')
        f = mth(t, 'ADD', mth(t, 'ADD', c.outputs[0], c.outputs[1]), c.outputs[2], clamp=True); s = N(t, 'ShaderNodeBsdfPrincipled', i={'Base Color': mix(t, f, a.outputs[0], d), 'Roughness': .75}); _cloth[(look, dye)] = out(t, s.outputs[0], m)
    return _cloth[(look, dye)]


def person(kind, k, x, y, z, yaw, dye=None):
    """yaw 0 looks along +x."""
    l = people()[kind]; me, look = l[k % len(l)]; o = bpy.data.objects.new('person', me); bpy.context.scene.collection.objects.link(o); o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw + math.pi / 2, 4, 'Z')
    if not me.materials: me.materials.append(None)
    o.material_slots[0].link = 'OBJECT'; o.material_slots[0].material = cloth(look, (k * 3 + len(kind)) % len(DYES) if dye is None else dye); return o


# ---------------------------------------------------------------- picture

def begin(sky=(.10, .15, .17), power=.35):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; w = bpy.data.worlds.new('sky'); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (*sky, 1); b.inputs[1].default_value = power; return sc


def light(kind, at, look, energy, colour, size=1.0, spot=60, blend=.5):
    L = bpy.data.lights.new(kind.lower(), kind); L.energy = energy; L.color = colour
    if kind == 'AREA': L.size = size
    elif kind == 'SPOT': L.spot_size = math.radians(spot); L.spot_blend = blend; L.shadow_soft_size = size
    elif kind == 'SUN': L.angle = size
    else: L.shadow_soft_size = size
    o = bpy.data.objects.new(kind.lower(), L); bpy.context.scene.collection.objects.link(o); o.location = at; o.rotation_euler = (Vector(look) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); return o


def cone(at, look, r0, r1, m, n=28):
    a, b = Vector(at), Vector(look); d = b - a; q = d.to_track_quat('Z', 'Y').to_matrix(); P = Part('shaft'); ring = lambda c, r: [c + q @ Vector((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), 0)) for i in range(n)]
    P.add(ring(a, r0) + ring(b, r1), [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], m, [((0, 1), (0, 1), (0, 0), (0, 0))] * n); o = P.done(smooth=True); o.visible_shadow = False; o.visible_diffuse = False; o.visible_glossy = False; return o


def shoot(path, cam, look, lens=24, size=(1920, 1080), samples=96, shift=(0, .0), fog=(.16, .24, .26), near=14, far=120, thick=.85, paint_size=0, bloom=.6, exposure=0.0, tilt=0.0, clear=0.0):
    """clear: how much of the sky stands free of the mist."""
    sc = bpy.context.scene; c = bpy.data.cameras.new('cam'); c.lens = lens; c.shift_x, c.shift_y = shift; c.clip_end = 6000; o = bpy.data.objects.new('cam', c); sc.collection.objects.link(o); o.location = cam; o.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat('-Z', 'Y').to_euler(); sc.camera = o
    sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.device = 'CPU'; cy.samples = samples; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .03; cy.use_denoising = True; cy.denoiser = 'OPENIMAGEDENOISE'; cy.max_bounces = 5; cy.diffuse_bounces = 2; cy.glossy_bounces = 3; cy.transparent_max_bounces = 12; cy.caustics_reflective = False; cy.caustics_refractive = False; cy.sample_clamp_indirect = 4.0; cy.use_light_tree = True
    sc.render.resolution_x, sc.render.resolution_y = size; sc.render.resolution_percentage = 100; sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = exposure; sc.render.threads_mode = 'AUTO'
    v = sc.view_layers[0]; v.use_pass_mist = True; sc.world.mist_settings.start = near; sc.world.mist_settings.depth = far - near; sc.world.mist_settings.falloff = 'LINEAR'
    sc.use_nodes = True; t = sc.node_tree; t.nodes.clear(); r = t.nodes.new('CompositorNodeRLayers'); mx = t.nodes.new('CompositorNodeMixRGB'); mu = t.nodes.new('CompositorNodeMath'); mu.operation = 'MULTIPLY'; mu.inputs[1].default_value = thick; pw = t.nodes.new('CompositorNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = .72
    t.links.new(r.outputs['Mist'], pw.inputs[0]); t.links.new(pw.outputs[0], mu.inputs[0]); fog_ = mu.outputs[0]
    if clear > 0: v.use_pass_z = True; far_ = t.nodes.new('CompositorNodeMath'); far_.operation = 'GREATER_THAN'; far_.inputs[1].default_value = 1e6; t.links.new(r.outputs['Depth'], far_.inputs[0]); a = t.nodes.new('CompositorNodeMath'); a.operation = 'MULTIPLY_ADD'; a.inputs[1].default_value = -clear; a.inputs[2].default_value = 1.0; t.links.new(far_.outputs[0], a.inputs[0]); b = t.nodes.new('CompositorNodeMath'); b.operation = 'MULTIPLY'; t.links.new(fog_, b.inputs[0]); t.links.new(a.outputs[0], b.inputs[1]); fog_ = b.outputs[0]
    t.links.new(fog_, mx.inputs[0]); t.links.new(r.outputs['Image'], mx.inputs[1]); mx.inputs[2].default_value = (*fog, 1); last = mx.outputs[0]
    if bloom > 0:
        g = t.nodes.new('CompositorNodeGlare'); g.glare_type = 'FOG_GLOW'; g.quality = 'MEDIUM'; g.threshold = 1.2; g.size = 8; g.mix = -1 + bloom; t.links.new(last, g.inputs[0]); last = g.outputs[0]
    if paint_size > 0:
        k = t.nodes.new('CompositorNodeKuwahara'); k.variation = 'ANISOTROPIC'; k.inputs['Size'].default_value = paint_size; k.uniformity = 4; k.sharpness = .75; k.eccentricity = 1.2; t.links.new(last, k.inputs[0]); last = k.outputs[0]
    co = t.nodes.new('CompositorNodeComposite'); t.links.new(last, co.inputs[0]); sc.render.filepath = path; sc.render.image_settings.file_format = 'PNG'; bpy.ops.render.render(write_still=True)

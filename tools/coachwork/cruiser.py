"""Blender 4.3: blender -b -t 4 -P tools/coachwork/cruiser.py (from repo root).

What the BRPD flies, in the language of the car (build.py). People see it from below, so that is where it says
who it is: letters on its belly, red to the left and blue to the right along its engines. Dark enamel, panels of
bone and the red of a patrolman's coat (data/npc_archetypes/patrolman.tres). The origin is the middle of the hull
one collides with, world/transit/brpd_cruiser.gd. Parts: Body; the Eye, the searchlight round its own middle, that
looks down; and Far, a closed outline that throws the shadow too."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

EYE = (0,-.74,-1.72)
# The name on its belly: from where on, and how high its letters are.
NAME = (-.42,1.78,.84)

# Along it: how high its shoulders are, how low its belly, how wide it is.
HULL = [(-2.94,-.06,-.44,.96),(-2.74,.04,-.58,1.15),(-2.10,.13,-.70,1.26),(-1.20,.20,-.72,1.30),
        (1.30,.27,-.72,1.30),(2.20,.31,-.62,1.22),(2.72,.29,-.44,1.10),(2.92,.22,-.32,1.0)]

def rib(z, top, low, w):
    return (z,[(0,top+.03),(.62*w,top+.02),(.88*w,top-.03),(w,top-.15),(w*.985,lerp(top,low,.62)),
               (w*.86,low+.10),(w*.72,low),(0,low)])

def at(z):
    for a,b in zip(HULL,HULL[1:]):
        if z<=b[0]:
            t = max(0,(z-a[0])/(b[0]-a[0]))
            return [lerp(p,q,t) for p,q in zip(a[1:],b[1:])]
    return list(HULL[-1][1:])

def skin(z, u, s, off=.012):
    """A point of its side, at one of the edges of rib() or that far on to the next, and a little off it."""
    line = rib(z,*at(z))[1]
    i = int(u)
    (x,h),(y,k) = line[i],line[i+1]
    return (s*(lerp(x,y,u-i)+off),lerp(h,k,u-i),z)

def stripe(s, a, b, low, high, mat):
    """Paint on its side between two of these, from a to b. It keeps to the planes of the hull."""
    zs = [a]+[q[0] for q in HULL if a<q[0]<b]+[b]
    patch([[skin(z,u,s) for z in zs] for u in [high,low]],mat,(s,.3,0))

def canopy(k=1.0, lift=0):
    """The cabin: glass all round, from the foot of the windscreen to the rear deck."""
    rows = []
    for z,base,wide,top,up in [(-1.86,.13,1.04,.15,1.0),(-1.32,.18,1.12,.46,.90),(-.74,.21,1.17,.78,.80),
                               (.30,.24,1.18,.85,.82),(.96,.26,1.14,.76,.80),(1.72,.28,1.04,.40,.92)]:
        rows.append((z,[(0,top+lift),(up*.7,top-.005+lift),(up*k,top-.05+lift),(wide*k,base),(0,base)]))
    return rows

# -- Letters -------------------------------------------------------------

S = 1.35
def loop(outer, inner):
    return [[a,b,q,p] for a,b,q,p in zip(outer,outer[1:]+outer[:1],inner[1:]+inner[:1],inner)]
BOWL = loop([(0,3.0),(3.7,3.0),(5,4.1),(5,5.9),(3.7,7),(0,7)],
            [(S,3.0+S*.8),(3.2,3.0+S*.8),(5-S,4.6),(5-S,5.4),(3.2,7-S*.8),(S,7-S*.8)])
LETTERS = dict(
    P=BOWL+[[(0,0),(S,0),(S,3.0),(0,3.0)]],
    R=BOWL+[[(0,0),(S,0),(S,3.0),(0,3.0)],[(1.9,3.0),(3.5,3.0),(5,0),(3.4,0)]],
    B=loop([(0,0),(3.9,0),(5,1.0),(5,2.7),(4.1,3.7),(0,3.7)],
           [(S,S*.8),(3.4,S*.8),(5-S,1.5),(5-S,2.2),(3.3,3.7-S*.7),(S,3.7-S*.7)])
      +loop([(0,3.7),(4.1,3.7),(4.7,4.4),(4.7,6.0),(3.7,7),(0,7)],
            [(S,3.7+S*.4),(3.2,3.7+S*.4),(4.7-S,4.7),(4.7-S,5.5),(3.1,7-S*.8),(S,7-S*.8)]),
    D=loop([(0,0),(3.5,0),(5,1.4),(5,5.6),(3.5,7),(0,7)],
           [(S,S*.8),(3.0,S*.8),(5-S,1.9),(5-S,5.1),(3.0,7-S*.8),(S,7-S*.8)]))

def word(text, start, along, up, size, mat, facing):
    """From the lower left corner of its first letter; `size` is how high one is."""
    k,o,u,v = size/7,Vector(start),Vector(along),Vector(up)
    for i,letter in enumerate(text):
        for quad in LETTERS[letter]:
            plate([tuple(o+u*(x+i*6.1)*k+v*y*k) for x,y in quad],mat,facing)

# -- The body ------------------------------------------------------------

def engine(s):
    """A long one on either side, off the hull on two arms: an angular cowl over a round barrel."""
    x,h = s*1.70,-.06
    for z in [.35,1.75]:
        box((s*1.31,h,z),(.24,.20,.46),'Carbon')
    pod([(-.24,x,h,.30,.28),(.10,x,h,.375,.35),(2.15,x,h,.375,.35),(2.86,x,h,.28,.25)],'Alloy')
    pod([(.46,x,h,.386,.362),(.80,x,h,.386,.362)],'Carbon')
    mouth(-.244,x,h,-.262,.242,'Rubber')
    mouth(2.864,x,h,.245,.215,'Rubber')
    for i in [-1,0,1]:
        box((x,h+.10*i,2.875),(.36-.05*abs(i),.034,.014),'Cool')
    for i in [-1,1]:
        box((x,h+.075*i,-.25),(.44,.022,.03),'Alloy')
    # A short fin on its end, with a lamp in it.
    crisp(sweep([[(x+d,q,z) for q,z in [(h+.30,2.02),(h+.66,2.58),(h+.66,2.86),(h+.22,2.84)]] for d in [-.03,.03]],
                'Enamel',0,True))
    box((x,h+.60,2.87),(.05,.09,.03),'Stop')
    # The cowl, with the red of the force across it.
    for a,b,mat in [(.92,1.34,'Bone'),(1.34,1.58,'Ox'),(1.58,2.02,'Bone')]:
        cowl = [(x-.30,h+.23),(x-.22,h+.385),(x+.22,h+.385),(x+.30,h+.23)]
        crisp(sweep([[(i,j,z) for i,j in cowl] for z in [a,b]],mat,0,True))
    # Lamps on its flank that one sees from the side, from below and from above.
    lamp = 'Red' if s<0 else 'Blue'
    box((x+s*.385,h-.02,1.52),(.05,.21,1.36),'Rubber')
    for z in [1.04,1.52,2.0]:
        box((x+s*.412,h-.02,z),(.05,.14,.36),lamp)
    # Below it what it stands on in the air, and between that the same lamps for whoever is under it.
    def under(z, w, d, mat, k=0):
        plate([(x+i*w,h-.365-k,z+j*d) for i,j in [(-1,-1),(-1,1),(1,1),(1,-1)]],mat,(0,-1,0))
    for z in [.20,2.06]:
        for j in [-1,0,1]:
            under(z+.13*j,.23,.035,'Lift')
    under(1.29,.25,.45,'Rubber')
    for z in [1.06,1.52]:
        under(z,.20,.19,lamp,.008)

def body():
    loft([rib(*q) for q in HULL],'Enamel',26)
    loft(canopy(),'Unlit',24)
    # Roof and pillars.
    loft([(z,[(0,t),(u*.72,t-.005),(u,t-.055),(u,t-.075),(0,t-.075)]) for z,t,u in
          [(-.68,.815,.81),(.28,.872,.835),(.90,.795,.81)]],'Enamel',24)
    for s in [-1,1]:
        rail([(s*1.02,.145,-1.84),(s*.91,.45,-1.33),(s*.815,.75,-.76),(s*.835,.815,.30),(s*.815,.725,.95),
              (s*.92,.38,1.72)],.045,'Carbon')
        rail([(s*1.185,.225,.12),(s*.845,.80,.02)],.055,'Carbon')
        rail([(s*1.04,.14,-1.86),(s*1.14,.19,-1.30),(s*1.185,.22,-.72),(s*1.195,.25,.30),(s*1.15,.27,.98)],
             .022,'Rubber',4)
        # The panel of bone over door and wing, the name on it, a line of red under the glass.
        stripe(s,-1.96,.20,3.93,3.05,'Bone')
        x = skin(-1.2,3.5,1,.028)[0]
        word('BRPD',(s*x,-.335,-1.62 if s<0 else -.58),(0,0,1 if s<0 else -1),(0,1,0),.31,'Carbon',(s,0,0))
        stripe(s,-2.60,2.30,2.92,2.62,'Ox')
        for z in [-1.72,.24]:
            box(tuple(skin(z,3.5,s,0)),(.03,.44,.02),'Rubber')
        box(tuple(skin(.08,3.2,s,.01)),(.03,.03,.14),'Alloy')
        engine(s)
        # Lamps ahead: a bar round the corner, a short one under it.
        rail([(s*.30,-.205,-3.0),(s*.70,-.20,-2.99),(s*.97,-.19,-2.93),(s*1.13,-.175,-2.78),(s*1.215,-.16,-2.56)],
             .034,'Beam')
        rail([(s*.44,-.295,-2.985),(s*.76,-.29,-2.965)],.014,'Beam',4)
        rail([(s*.30,.02,2.965),(s*.72,.02,2.95),(s*.93,.03,2.85),(s*1.03,.04,2.68)],.026,'Stop')
        box(tuple(skin(-2.25,3.35,s,.004)),(.03,.035,.16),'Copper')
    pod([(-2.985,0,-.215,.97,.105),(-2.90,0,-.21,1.11,.13),(-2.58,0,-.20,1.235,.12)],'Rubber')
    pod([(2.70,0,.02,1.04,.10),(2.90,0,.02,.97,.115),(2.955,0,.02,.86,.095)],'Rubber')
    # What it breathes through, a mark on the bonnet.
    crisp(pod([(-2.955,0,-.425,.62,.06),(-2.70,0,-.45,.70,.08)],'Rubber'))
    for j in [-1,0,1]:
        box((0,-.425+.034*j,-2.965),(1.1,.012,.02),'Alloy')
    for s in [-1,1]:
        mark = [(.10,.085,-2.60),(.17,.085,-2.60),(.17,.166,-1.96),(.10,.166,-1.96)]
        plate([(s*x,h,z) for x,h,z in mark],'Bone',(0,1,-.1))
    box((0,.345,2.02),(1.05,.05,.62),'Carbon')
    for j in range(5):
        box((0,.376,1.80+.11*j),(.92,.014,.05),'Alloy')
    # The bar on its roof: what it says in the street it says up here too, a horn between the lamps.
    pod([(-.26,0,.905,.80,.045),(-.17,0,.915,.92,.06),(.17,0,.915,.92,.06),(.26,0,.905,.80,.045)],'Rubber')
    for s in [-1,1]:
        lens = [(.20,.95),(.20,1.08),(.80,1.055),(.86,.95)]
        crisp(sweep([[(s*x,h,z+.10*(x-.2)) for x,h in lens] for z in [-.17,.09]],'Red' if s<0 else 'Blue',0,True))
    pod([(-.24,0,1.005,.15,.055),(.12,0,1.005,.10,.04)],'Alloy')
    mouth(-.243,0,1.005,-.13,.042,'Rubber')
    rail([(-.42,.62,1.16),(-.44,1.16,1.30)],.011,'Rubber',4)
    # Its belly, and who it is for whoever looks up.
    pod([(-1.28,0,-.72,.76,.05),(-1.10,0,-.735,.86,.06),(1.86,0,-.735,.86,.06),(2.08,0,-.69,.74,.05)],'Carbon')
    word('BRPD',(NAME[0],-.80,NAME[1]),(0,0,-1),(1,0,0),NAME[2],'Bone',(0,-1,0))
    for s in [-1,1]:
        plate([(s*x,-.80,z) for x,z in [(.56,-1.0),(.62,-1.0),(.62,1.76),(.56,1.76)]],'Ox',(0,-1,0))
    x,h,z = EYE
    pod([(z-.34,0,h+.09,.24,.07),(z-.22,0,h+.06,.34,.10),(z+.20,0,h+.06,.34,.10),(z+.34,0,h+.09,.24,.07)],'Carbon')

def eye():
    """A drum that hangs from the chin; the light comes out of its lower end."""
    n = 10
    ring = lambda r,h: [(r*math.cos(i*math.tau/n),h,r*math.sin(i*math.tau/n)) for i in range(n)]
    crisp(sweep([ring(.17,.12),ring(.25,.06),ring(.27,-.20),ring(.245,-.24)],'Alloy',0,True),40)
    crisp(sweep([ring(.278,-.10),ring(.282,-.17)],'Carbon',0,True),40)
    plate(ring(.215,-.246),'Beam',(0,-1,0))

def far():
    loft([rib(*HULL[i]) for i in [0,1,3,4,6,7]],'Enamel',26)
    loft([canopy()[i] for i in [0,2,3,4,5]],'Unlit',24)
    slab((-.66,.82,.79,.05),(.86,.82,.79,.05),'Enamel')
    slab((-2.99,-.21,1.0,.12),(-2.66,-.21,1.2,.12),'Rubber')
    slab((2.70,.02,1.04,.11),(2.95,.02,.90,.11),'Rubber')
    box((0,-.735,.30),(1.86,.12,2.9),'Carbon')
    word('BRPD',(NAME[0],-.81,NAME[1]),(0,0,-1),(1,0,0),NAME[2],'Bone',(0,-1,0))
    box((0,-.80,-1.72),(.5,.30,.5),'Alloy')
    plate([(.2*i,-.955,-1.72+.2*k) for i,k in [(-1,-1),(-1,1),(1,1),(1,-1)]],'LiftFar',(0,-1,0))
    box((0,.91,0),(1.8,.10,.36),'Rubber')
    for s in [-1,1]:
        stripe(s,-1.96,.20,3.93,3.05,'Bone')
        stripe(s,-2.60,2.30,2.92,2.62,'Ox')
        x = s*1.70
        ring = [(-1,-.6),(-1,.6),(-.6,.93),(.6,.93),(1,.6),(1,-.6),(.6,-.93),(-.6,-.93)]
        crisp(sweep([[(x+i*w,-.06+j*w,z) for i,j in ring] for z,w in [(-.24,.29),(.10,.37),(2.15,.37),(2.86,.27)]],
                    'Alloy',0,True))
        cowl = [(-.30,.23),(-.22,.385),(.22,.385),(.30,.23)]
        crisp(sweep([[(x+i,-.06+j,z) for i,j in cowl] for z in [.92,2.02]],'Bone',0,True))
        box((s*1.31,-.06,1.05),(.24,.18,1.8),'Carbon')
        plate([(x,.24,2.02),(x,.60,2.58),(x,.60,2.86),(x,.16,2.84)],'Enamel',(s,0,0))
        for z in [.20,2.06]:
            plate([(x+i*.23,-.43,z+k*.17) for i,k in [(-1,-1),(-1,1),(1,1),(1,-1)]],'LiftFar',(0,-1,0))
        plate([(x+i*.20,-.43,1.29+k*.42) for i,k in [(-1,-1),(-1,1),(1,1),(1,-1)]],'Red' if s<0 else 'Blue',(0,-1,0))
        box((s*2.11,-.08,1.52),(.07,.14,1.32),'Red' if s<0 else 'Blue')
        box((s*.52,1.01,0),(.62,.13,.26),'Red' if s<0 else 'Blue')
        box((s*.62,-.205,-3.0),(.72,.06,.03),'Beam')
        box((s*.62,.02,2.96),(.66,.05,.03),'Stop')

for name,build in [('Body',body),('Eye',eye),('Far',far)]:
    section(name)
    build()
    scene.collection.children[name].hide_render = name=='Far'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Cruiser.blend')),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

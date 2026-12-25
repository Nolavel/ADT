"""Blender 4.3: blender -b -t 4 -P tools/coachwork/freight.py (from repo root).

The van and the truck of the lanes, in the language of the car (build.py): a dark keel that lifts, enamel
over it with a shoulder at the waist, light in thin bars that turn the corner, pods with a cold glow. Nobody
gets into them, so there is no cabin: opaque glass, closed doors. Of each a mesh with its lines and an
outline for farther off, of one surface each, for they fly by the MultiMesh (HoverFleet)."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

def lerp(a, b, t):
    return a+(b-a)*t

def crisp(ob, angle=34):
    """Planes meet in an edge, only a crown is round."""
    ob.data.set_sharp_from_angle(angle=math.radians(angle))
    return ob

def loft(rows, mat, angle=34):
    """Along z, from sections given by their right half, from the middle above to the middle below."""
    rings = [[(x,y,z) for x,y in q]+[(-x,y,z) for x,y in q[-2:0:-1]] for z,q in rows]
    return crisp(sweep(rings, mat, 0, True), angle)

def plate(corners, mat, facing):
    """A single face that looks one way."""
    ob = make(corners, [list(range(len(corners)))], mat)
    if ob.data.polygons[0].normal.dot(xyz(facing)) < 0:
        ob.data.flip_normals()
    return ob

def mouth(z, x, h, w, b, mat):
    """The open end of a pod: a flat face of its section, before or behind it by the sign of its width."""
    ring = [(-.96,-.66),(-1,.25),(-.88,.78),(-.58,.99),(.58,.99),(.88,.78),(1,.25),(.96,-.66),(.68,-1),(-.68,-1)]
    plate([(x+abs(w)*i,h+b*j,z) for i,j in ring],mat,(0,0,math.copysign(1,w)))

def pads(places, x, size, apart, outline):
    """What holds it up, seen from the decks below: three slats, or from far off one light half as bright."""
    w,d = size
    for z in places:
        for s in [-1,1]:
            for j in [0] if outline else [-1,0,1]:
                half = d/2+(apart if outline else 0)
                plate([(s*x+i*w/2,-.131,z+apart*j+k*half) for i,k in [(-1,-1),(-1,1),(1,1),(1,-1)]],
                      'LiftFar' if outline else 'Lift',(0,-1,0))

def low(w, top, bottom, plain=False):
    """The lower body: a crowned deck, a shoulder, a side that leans in to the sill."""
    if plain:
        return [(0,top-.012),(.9*w,top-.012),(w,top-.12),(.91*w,bottom),(0,bottom)]
    return [(0,top-.02),(.62*w,top-.024),(.87*w,top),(.955*w,top-.026),(.992*w,top-.08),(w,top-.155),
            (.985*w,lerp(bottom,top,.52)),(.948*w,bottom+.12),(.925*w,bottom+.02),(.895*w,bottom),(0,bottom)]

def high(wb, hb, wt, ht, crown=.03, plain=False):
    """What stands on it, narrower above."""
    if plain:
        return [(0,ht+.6*crown),(.9*wt,ht-.01),(wt,ht-.13),(wb,hb),(0,hb)]
    return [(0,ht+crown),(.55*wt,ht+.75*crown),(.87*wt,ht-.008),(.965*wt,ht-.055),(wt,ht-.15),
            ((wt+wb)/2+.012,(ht-.15+hb)/2),(wb,hb+.05),(wb,hb),(0,hb)]

def side(p, h):
    """How far out the side of such a one is at a height, just clear of it."""
    wb,hb,wt,ht = p
    t = max(0,min(1,(h-hb-.05)/(ht-.2-hb)))
    return lerp(wb,wt,t)+.012*4*t*(1-t)+.004

def slab(a, b, mat):
    """A plain body between two sections, each its z, middle height, half width and half height."""
    crisp(sweep([[(i*w,h+j*b,z) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for z,h,w,b in [a,b]], mat, 0, True))

def pillar(glass, r):
    """Along the edge of the windscreen, where its glass turns to the side."""
    for s in [-1,1]:
        rail([(s*wt*.982,ht-.075,z) for z,wb,hb,wt,ht in glass],r,'Carbon')

def line(p, s, path, r, mat, n=4):
    rail([(s*side(p,h),h,z) for z,h in path], r, mat, n)


# -- The van: one wedge from its nose to the edge of the roof, a tall hold behind it ---------------

HOLD = (1.105,.93,.985,2.245)

def van(outline):
    if outline:
        slab((-2.8,.17,.95,.17),(2.8,.19,1.0,.19),'Carbon')
    else:
        pod([(-2.93,0,.2,.84,.115),(-2.7,0,.19,1.0,.175),(-1.7,0,.145,1.03,.18),(1.6,0,.14,1.03,.18),
             (2.4,0,.175,1.05,.215),(2.9,0,.235,.95,.145)],'Carbon')
        pod([(-2.75,0,.05,.80,.067),(-1.9,0,-.01,.92,.094),(1.9,0,-.01,.92,.094),(2.8,0,.08,.83,.091)],'Rubber')
    pads([-1.95,1.78],.62,(.42,.07),.17,outline)
    lower = [(-2.955,.86,.60,.36),(-2.9,.935,.67,.31),(-2.72,1.03,.77,.24),(-2.42,1.095,.885,.175),
             (-1.9,1.125,.95,.15),(0,1.13,.97,.15),(2.3,1.125,.97,.17),(2.8,1.075,.97,.24),(2.93,1.02,.95,.30)]
    loft([(z,low(w,t,b,outline)) for z,w,t,b in (lower if not outline else [lower[0],lower[3],lower[8]])],'Enamel')
    # Glass from the nose to the roof and round to the doors.
    glass = [(-2.44,.95,.80,.88,.915),(-2.02,1.04,.82,.905,1.36),(-1.58,1.065,.84,.905,1.83),
             (-1.3,1.075,.84,.92,2.02),(-.5,1.08,.84,.94,2.06)]
    loft([(z,high(a,b,c,d,.045,outline)) for z,a,b,c,d in (glass if not outline else glass[::2])],'Tint',50)
    brow = [(-1.7,0,1.93,.82,.03),(-1.58,0,1.985,.885,.052),(-1.2,0,2.055,.94,.075),(-.5,0,2.11,.965,.09)]
    if outline:
        slab((-1.66,1.95,.86,.04),(-.5,2.11,.96,.08),'Enamel')
    else:
        pod(brow,'Enamel')
        pillar(glass[:4],.034)
    hold = [(-.68,1.09,.93,.955,2.10),(-.38,1.10,.93,.975,2.205),(.2,*HOLD),(2.05,*HOLD),
            (2.62,1.09,.93,.975,2.2),(2.86,1.055,.95,.94,2.1),(2.925,1.03,.97,.91,2.03)]
    loft([(z,high(a,b,c,d,.03,outline)) for z,a,b,c,d in
          (hold if not outline else [hold[0],hold[2],hold[3],hold[6]])],'Enamel')
    # The nose: a dark band with the lamps in it. The tail the same.
    if outline:
        box((0,.45,-2.9),(1.72,.22,.16),'Rubber')
        box((0,.62,2.9),(1.98,.28,.14),'Rubber')
    else:
        pod([(-2.985,0,.445,.84,.1),(-2.9,0,.445,.955,.125),(-2.7,0,.47,1.035,.1)],'Rubber')
        pod([(2.84,0,.63,1.03,.15),(2.97,0,.62,.965,.15)],'Rubber')
    for s in [-1,1]:
        if outline:
            box((s*.60,.47,-2.99),(.60,.05,.018),'Beam')
            box((s*.93,.27,2.42),(.44,.38,1.14),'Alloy')
            continue
        rail([(s*.33,.47,-2.99),(s*.79,.47,-2.99),(s*.925,.497,-2.93),(s*.995,.525,-2.79)],.024,'Beam')
        rail([(s*.62,.40,-2.985),(s*.82,.40,-2.985)],.012,'Beam',4)
        rail([(s*.60,.60,2.975),(s*.88,.60,2.975),(s*.97,.635,2.93)],.017,'Stop')
        for a in [(1.75,.24,.19,.15),(-2.15,.2,.12,.1)]:
            z,h,w,b = a
            long = 1.24 if z>0 else 1.02
            pod([(z,s*.92,h,w,b),(z+.42*long,s*.95,h+.02,w*1.18,b*1.38),(z+.9*long,s*.915,h+.03,w*1.2,b*1.33),
                 (z+long,s*.89,h+.04,w*1.04,b*1.08)],'Alloy')
            mouth(z+long+.004,s*.89,h+.04,w*.9,b*.88,'Rubber')
            box((s*.89,h+.04,z+long+.016),(w*1.4,.032,.012),'Cool')
        # Pillars, the seam at the waist, the sliding door and its rail, a vent behind it.
        rail([(s*1.07,.94,-1.86),(s*.965,1.62,-1.72)],.022,'Carbon')
        # Along the sill the tube of the car.
        rail([(s*.985,.2,-1.05),(s*1.03,.16,-.7),(s*1.035,.15,1.3),(s*1.03,.18,1.78)],.055,'Alloy')
        rail([(s*1.1,.94,-.665),(s*.975,2.02,-.665)],.04,'Carbon')
        rail([(s*1.045,.9,-2.38),(s*1.108,.95,-1.9),(s*1.12,.955,0),(s*1.118,.955,2.3),
              (s*1.07,.965,2.82)],.03,'Carbon')
        line(HOLD,s,[(-.42,1.0),(-.42,2.0)],.009,'Carbon')
        line(HOLD,s,[(1.02,1.0),(1.02,2.0)],.009,'Carbon')
        line(HOLD,s,[(-.42,1.98),(2.35,1.98)],.02,'Alloy',6)
        line(HOLD,s,[(-.24,1.36),(.84,1.36)],.012,'Carbon')
        line(HOLD,s,[(1.2,1.36),(2.3,1.36)],.012,'Carbon')
        rail([(s*1.128,.62,.76),(s*1.128,.62,.94)],.014,'Rubber')
        rail([(s*1.12,.72,-1.02),(s*1.12,.72,-.86)],.014,'Rubber')
        rail([(s*1.128,.86,-.62),(s*1.112,.26,-.62)],.007,'Carbon',4)
        for j in range(4):
            line(HOLD,s,[(1.55,1.56+.085*j),(2.22,1.56+.085*j)],.02,'Rubber')
        rail([(s*1.02,.62,-2.76),(s*1.075,.66,-2.5)],.014,'Copper')
        box((s*1.125,.60,2.2),(.02,.035,.2),'Copper')
        # Mirrors on stalks.
        rail([(s*1.05,1.02,-2.12),(s*1.2,1.1,-2.2)],.016,'Carbon',4)
        pod([(-2.29,s*1.235,1.12,.05,.085),(-2.16,s*1.235,1.12,.06,.1)],'Carbon')
        box((s*.45,1.72,2.905),(.5,.36,.05),'Tint',0,.13)
        rail([(s*.07,1.02,2.945),(s*.07,1.36,2.925)],.014,'Alloy')
    box((0,.665,2.985),(1.62,.05 if outline else .03,.016),'Stop')
    if outline:
        return
    rail([(0,.98,2.945),(0,1.5,2.93),(0,2.03,2.895)],.01,'Carbon',4)
    box((0,2.1,2.875),(.5,.03,.03),'Stop')
    pod([(-2.965,0,.225,.56,.09),(-2.9,0,.215,.65,.095)],'Rubber')
    for j in range(3):
        box((0,.185+.04*j,-2.975),(1.06,.013,.02),'Alloy')
    # Lamps of a commercial vehicle over the glass, and on the roof what cools the hold, to one side.
    for x in [-.4,0,.4]:
        box((x,2.0-.03*abs(x),-1.655),(.13,.03,.05),'Copper',0,-.45)
    crisp(pod([(.75,-.22,2.29,.42,.05),(.95,-.22,2.33,.5,.09),(2.0,-.22,2.33,.5,.09),
               (2.2,-.22,2.3,.43,.06)],'Carbon'))
    for j in range(4):
        box((-.22,2.425,1.06+.27*j),(.78,.016,.12),'Alloy')


# -- The truck: a cab over its nose, two modules on a frame that carries four engines --------------

CAB = (1.265,1.1,1.13,2.62)

def crate(a, b, mat, outline):
    """A module: a box with cut corners, held in dark frames at both its ends."""
    w,lo,hi,c = 1.235,.76,3.02,.075
    q = lambda w,lo,hi,c: [(0,hi),(w-c,hi),(w,hi-c),(w,lo+c),(w-c,lo),(0,lo)]
    loft([(a,q(w,lo,hi,c)),(b,q(w,lo,hi,c))],mat,20)
    if outline:
        box((0,(lo+hi)/2,b),(2*w+.03,hi-lo+.03,.16),'Carbon')
        return
    for z in [a+.05,b-.05]:
        loft([(z-.055,q(w+.022,lo-.02,hi+.022,c)),(z+.055,q(w+.022,lo-.02,hi+.022,c))],'Carbon',20)

def truck(outline):
    keel = [(-4.5,0,.27,.92,.15),(-4.15,0,.24,1.13,.23),(-3.0,0,.21,1.18,.27),(3.5,0,.21,1.18,.27),
            (4.3,0,.27,1.12,.22),(4.56,0,.31,1.0,.15)]
    if outline:
        slab((-4.3,.22,1.05,.23),(4.45,.27,1.08,.25),'Carbon')
    else:
        pod(keel,'Carbon')
        pod([(-4.2,0,.05,.9,.08),(-3.2,0,-.01,1.02,.1),(3.4,0,-.01,1.02,.1),(4.3,0,.08,.92,.1)],'Rubber')
        box((0,.6,1.12),(1.7,.3,6.5),'Rubber')
    pads([-3.35,.2,3.3],.68,(.5,.08),.19,outline)
    lower = [(-4.6,.98,.80,.44),(-4.54,1.07,.90,.37),(-4.33,1.19,1.05,.31),(-3.95,1.26,1.17,.27),
             (-3.3,1.275,1.21,.26),(-2.5,1.275,1.21,.26),(-2.4,1.25,1.19,.29)]
    loft([(z,low(w,t,b,outline)) for z,w,t,b in (lower if not outline else [lower[0],lower[3],lower[6]])],'Enamel')
    glass = [(-4.28,1.07,1.0,1.02,1.12),(-3.98,1.18,1.0,1.05,1.62),(-3.66,1.215,1.02,1.06,2.12),
             (-3.42,1.225,1.02,1.075,2.36),(-2.9,1.23,1.02,1.09,2.4)]
    loft([(z,high(a,b,c,d,.05,outline)) for z,a,b,c,d in (glass if not outline else glass[::2])],'Tint',50)
    loft([(z,high(a,b,c,d,.03,outline)) for z,a,b,c,d in
          [(-3.08,1.25,1.1,1.11,2.44),(-2.78,*CAB),(-2.4,1.25,1.1,1.12,2.62)][::2 if outline else 1]],'Enamel')
    # The roof goes on rising, up to the height of the modules.
    brow = [(-3.8,0,2.27,.94,.035),(-3.66,0,2.35,1.02,.07),(-3.3,0,2.47,1.075,.13),(-2.85,0,2.63,1.1,.22),
            (-2.42,0,2.74,1.1,.27)]
    if outline:
        slab((-3.76,2.29,.98,.05),(-2.42,2.72,1.09,.27),'Enamel')
    else:
        pod(brow,'Enamel')
        pillar(glass[:4],.04)
    crate(-2.0,1.1,'Alloy',outline)
    crate(1.26,4.42,'Enamel',outline)
    if outline:
        box((0,.58,-4.55),(1.98,.26,.16),'Rubber')
        box((0,.5,4.54),(2.16,.3,.16),'Rubber')
    else:
        pod([(-4.625,0,.575,.96,.115),(-4.54,0,.575,1.085,.145),(-4.32,0,.60,1.195,.12)],'Rubber')
        pod([(4.3,0,.5,1.12,.16),(4.62,0,.5,1.06,.15)],'Rubber')
    box((0,.545,4.635),(1.9,.05 if outline else .034,.018),'Stop')
    for s in [-1,1]:
        # Four engines carry the load, the cells between them feed them.
        for z,long,x,h,w,b in [(-2.3,1.6,1.2,.48,.23,.26),(2.3,2.3,1.2,.48,.27,.3)]:
            if outline:
                box((s*(x+.02),h,z+long/2),(w*2.1,b*2.15,long),'Alloy')
                continue
            pod([(z,s*x,h-.02,w*.86,b*.8),(z+.26*long,s*(x+.03),h,w*1.12,b*1.16),
                 (z+.8*long,s*(x+.03),h,w*1.15,b*1.18),(z+long,s*x,h,w*.92,b*.9)],'Alloy')
            pod([(z+.4*long,s*(x+.035),h,w*1.17,b*1.2),(z+.5*long,s*(x+.035),h,w*1.17,b*1.2)],'Carbon')
            mouth(z-.004,s*x,h-.02,-w*.74,b*.66,'Rubber')
            mouth(z+long+.004,s*x,h,w*.79,b*.74,'Rubber')
            box((s*x,h,z+long+.02),(w*1.28,.05,.014),'Cool')
        if not outline:
            cell = [(-1,-1),(.8,-1),(1,-.75),(1,.8),(.85,1),(-1,1)]
            for j in range(4):
                z = -.36+.7*j
                crisp(sweep([[(s*(1.02+i*.23),.47+k*.23,z+m) for i,k in cell] for m in [-.3,.3]],'Carbon',0,True),20)
                box((s*1.254,.60,z),(.012,.035,.3),'Alloy')
                box((s*1.254,.40,z-.2),(.012,.045,.045),'Copper' if j==1 else 'Cool')
        if outline:
            box((s*.70,.60,-4.63),(.66,.05,.018),'Beam')
            continue
        rail([(s*.38,.60,-4.632),(s*.90,.60,-4.632),(s*1.055,.63,-4.57),(s*1.14,.665,-4.42)],.028,'Beam')
        rail([(s*.38,.52,-4.632),(s*.9,.52,-4.632)],.013,'Beam',4)
        rail([(s*.7,.455,4.63),(s*1.0,.455,4.63),(s*1.08,.49,4.58)],.02,'Stop')
        rail([(s*1.17,.80,-4.36),(s*1.235,.86,-4.08)],.016,'Copper')
        rail([(s*1.255,1.12,-3.1),(s*1.12,2.36,-3.1)],.046,'Carbon')
        rail([(s*1.19,1.11,-4.16),(s*1.262,1.18,-3.85),(s*1.27,1.185,-2.45)],.034,'Carbon')
        rail([(s*1.284,1.02,-3.1),(s*1.262,.42,-3.1)],.008,'Carbon',4)
        rail([(s*1.284,1.02,-3.98),(s*1.262,.42,-3.98)],.008,'Carbon',4)
        rail([(s*1.286,.84,-3.34),(s*1.286,.84,-3.18)],.016,'Rubber')
        for h in [.36,.56]:
            box((s*1.262,h,-3.5),(.07,.05,.62),'Rubber')
        # Mirrors, columns that cool the engines, hoses into the first module.
        rail([(s*1.2,1.5,-3.95),(s*1.38,1.62,-4.05)],.02,'Carbon',4)
        pod([(-4.16,s*1.42,1.66,.055,.2),(-4.0,s*1.42,1.66,.07,.23)],'Carbon')
        rail([(s*1.02,.7,-2.2),(s*1.02,2.86,-2.2),(s*1.02,3.12,-2.13)],.085,'Alloy',8)
        rail([(s*1.02,1.3,-2.2),(s*1.02,2.3,-2.2)],.11,'Carbon',8)
        rail([(s*.42,1.0,-2.42),(s*.42,.86,-2.2),(s*.46,1.0,-1.97)],.045,'Rubber')
        # Ribs of the modules. By night one sees how long the thing is by the lamps along them.
        for a,n in [(-2.0,4),(1.26,4)]:
            for j in range(n):
                box((s*1.243,1.89,a+.62+.62*j),(.04,1.98,.075),'Carbon')
        for z in [-1.95,1.05,1.31,4.37]:
            box((s*1.262,2.86,z),(.016,.1,.06),'Copper')
        for z in [-1.45,-.35,1.85,2.95,3.95]:
            box((s*1.24,.93,z),(.03,.035,.2),'Copper')
        for x in [.36,.78]:
            rail([(s*x,.92,4.45),(s*x,2.86,4.45)],.022,'Alloy')
            box((s*x,1.5,4.465),(.2,.05,.03),'Alloy')
    if outline:
        return
    rail([(0,.84,4.435),(0,2.95,4.435)],.012,'Carbon',4)
    for x in [-1.0,0,1.0]:
        box((x,2.955,4.445),(.24,.03,.03),'Stop')
    pod([(-4.6,0,.32,.62,.075),(-4.53,0,.31,.72,.08)],'Rubber')
    for j in range(3):
        box((0,.285+.034*j,-4.608),(1.18,.012,.02),'Alloy')
    for x in [-.72,-.36,0,.36,.72]:
        box((x,2.35-.05*x*x,-3.755),(.13,.034,.05),'Copper',0,-.5)
    # A cooler on the second module, off the middle.
    crisp(pod([(1.9,.3,3.06,.5,.05),(2.1,.3,3.1,.58,.09),(3.3,.3,3.1,.58,.09),(3.5,.3,3.07,.5,.06)],'Carbon'))
    for j in range(5):
        box((.3,3.195,2.2+.25*j),(.9,.016,.12),'Alloy')


for name,build,outline in [('Van',van,False),('VanFar',van,True),('Truck',truck,False),('TruckFar',truck,True)]:
    section(name)
    build(outline)
    scene.collection.children[name].hide_render = outline
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Freight.blend')),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

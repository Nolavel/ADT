"""Blender 4.3: blender -b -t 4 -P tools/coachwork/bus.py (from repo root).

The bus people walk into, ride and drive, in the language of the car (build.py). What a person or a collider
has to find in its place stands in world/ways/hover_bus.gd: the floor at 0, doors, seats, poles, the wheel, the
boards. This is what one sees there, from outside and from within. Parts: Body, the leaves of both doors that
slide ahead (Fore) and back (Aft), the Wheel round its own middle, and Far, a closed outline.

With `-- belt` behind it: the carriage of the belt round the island, the same but for a roof of glass over the front, for
there is a hill on one side of it and the sea on the other (Belt.blend, belt.glb)."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

BELT = 'belt' in sys.argv[1:]
# From the nose to there one looks up through the roof.
OPEN_TO = 1.35
# As in hover_bus.gd.
DOORS, WIDE, SEAT = (-3.7,.95), 1.3, .46
LEFT = [-2.35+.8*i for i in range(9)]
RIGHT = [-2.35,-1.55,-.75,2.45,3.25,4.05]

# The side of it, how far out by how high up: the panels, the glass, the roof. The same all along the doors, for
# their leaves slide there, and nowhere farther out than the edge of a dock.
SKIN = [(1.40,-.25),(1.432,-.12),(1.45,.10),(1.455,.50),(1.448,.64),(1.428,.76),(1.395,.835)]
PANE = [(1.392,.86),(1.386,1.25),(1.369,1.7),(1.338,2.08)]
ARCH = [(0,2.78),(.80,2.745),(1.08,2.68),(1.22,2.575),(1.30,2.42),(1.33,2.24),(1.345,2.075)]

def out(h):
    line = SKIN+PANE
    for (xa,ha),(xb,hb) in zip(line,line[1:]):
        if h<=hb:
            return lerp(xa,xb,max(0,(h-ha)/(hb-ha)))
    return line[-1][0]

def wall(s, a, b):
    """A stretch of the side between two doors: enamel outside, lined within, a ribbon of glass over it."""
    ring = [(s*x,h) for x,h in SKIN+[(1.345,.835),(1.345,-.02),(1.30,-.05),(1.30,-.25)]]
    crisp(sweep([[(x,h,z) for x,h in ring] for z in [a,b]],'Enamel',0,True),40)
    m,long = (a+b)/2,b-a
    box((s*1.33,.40,m),(.03,.80,long),'Teal')
    box((s*1.32,.08,m),(.03,.16,long),'Rubber')
    box((s*1.355,.85,m),(.105,.036,long),'Carbon')
    box((s*1.305,2.085,m),(.075,.04,long),'Carbon')
    rail([(s*(out(.30)+.004),.30,z) for z in [a,b]],.026,'Carbon')

def glaze(s, a, b, posts):
    sheet([[(s*x,h,z) for z in [a,b]] for x,h in PANE],'Glass',.012)
    for z in posts:
        rail([(s*(x-.03),h,z) for x,h in PANE],.034,'Carbon')

def seat(x, wide, z):
    """One shell from the lip of the seat to the top of its back."""
    side = [(-.245,.40),(-.24,.445),(-.2,.462),(.1,.452),(.185,.475),(.235,.60),(.292,1.03),(.306,1.062),
            (.336,1.05),(.332,1.01),(.278,.56),(.235,.415),(.18,.385),(-.2,.38)]
    crisp(sweep([[(i,h,z+d) for d,h in side] for i in [x-wide/2,x+wide/2]],'Rust',0,True),50)
    box((x,.19,z+.06),(wide*.55,.38,.09),'Rubber')
    rail([(x-wide/2+.03,1.085,z+.322),(x+wide/2-.03,1.085,z+.322)],.017,'Mark')

def pole(x, z, a=0, b=2.29):
    rail([(x,a,z),(x,b,z)],.022,'Mark',8)

def plan(u, z, deep):
    """Glass and bumpers are bowed: how far along at that share of the half width."""
    return z+deep*abs(u)**2.3

def ends(z, w, top, foot):
    """Where the roof comes down to the nose and to the tail."""
    return (z,[(0,top),(.615*w,top-.035),(.83*w,top-.10),(.94*w,top-.205),(w,max(top-.34,foot+.01)),
               (w*.99,foot),(0,foot)])

def bow(z, wide, tall):
    """The panels, drawn in towards an end."""
    side = [(x*wide,.3+(h-.3)*tall) for x,h in SKIN]
    return (z,[(0,side[-1][1])]+side[::-1]+[(0,side[0][1])])

def glass_roof():
    """A spine with the lamps in it, a rail over the windows, and glass between the two on hoops."""
    loft([(z,[(0,2.79),(.36,2.775),(.40,2.75),(.40,2.32),(0,2.30)]) for z in [-4.92,OPEN_TO]],'Enamel',24)
    bow_ = [(.39,2.765),(.80,2.745),(1.08,2.68),(1.22,2.575),(1.30,2.42),(1.33,2.25)]
    for s in [-1,1]:
        crisp(sweep([[(s*x,h,z) for x,h in [(1.345,2.075),(1.33,2.26),(1.27,2.26),(1.285,2.075)]] for z in [-4.92,OPEN_TO]],
              'Enamel',0,True),40)
        sheet([[(s*x,h,z) for z in [-4.92,OPEN_TO]] for x,h in bow_],'Glass',.012)
        for i in range(6):
            rail([(s*(x-.02),h-.02,-4.86+i*1.24) for x,h in bow_],.03,'Carbon')

def body():
    # Under it: the keel, the belly, light where it presses on the air, the tube of the car along the sill.
    pod([(-5.36,0,-.22,1.0,.09),(-5.06,0,-.27,1.27,.10),(-4.4,0,-.29,1.34,.10),(4.4,0,-.29,1.34,.10),
         (4.98,0,-.27,1.28,.10),(5.26,0,-.22,1.08,.09)],'Carbon')
    pod([(-5.0,0,-.34,1.05,.04),(-4.3,0,-.36,1.2,.045),(4.3,0,-.36,1.2,.045),(4.9,0,-.34,1.05,.04)],'Rubber')
    pads([-3.7,-.05,3.5],.80,(.62,.09),.2,False,-.407)
    for s in [-1,1]:
        rail([(s*1.36,-.17,-5.0),(s*1.40,-.2,-4.7),(s*1.405,-.2,3.6),(s*1.38,-.17,3.95)],.05,'Alloy')
    box((0,-.035,.03),(2.68,.07,10.2),'Deck')
    box((.24,.002,.1),(1.1,.008,9.7),'Aisle')
    # The sides, open at the doors.
    wall(-1,-5.06,5.04)
    glaze(-1,-4.95,4.46,[-3.3,-1.95,-.35,1.25,2.85,4.44])
    at = -5.06
    for d in DOORS+(None,):
        end = d-WIDE/2 if d is not None else 5.04
        wall(1,at,end)
        glaze(1,max(at,-4.95),min(end,4.46),{-3.05:[-1.4],1.6:[2.85,4.44]}.get(round(at,2),[]))
        at = end+WIDE
    for d in DOORS:
        for z in [d-WIDE/2,d+WIDE/2]:
            rail([(1.40,-.06,z),(1.408,.5,z),(1.372,.86,z),(1.352,1.7,z),(1.32,2.09,z)],.036,'Carbon')
        box((1.29,.004,d),(.27,.02,WIDE),'Mark')
        step = [(1.40,-.25),(1.432,-.12),(1.438,-.05),(1.25,-.05),(1.25,-.25)]
        crisp(sweep([[(x,h,z) for x,h in step] for z in [d-WIDE/2,d+WIDE/2]],'Enamel',0,True),40)
        # Over a door its board, and light for whoever steps in.
        box((1.385,2.355,d),(.13,.25,WIDE+.02),'Rubber')
        box((1.262,2.10,d),(.03,.05,WIDE-.2),'Warm')
        pole(.95,d+WIDE/2+.1)
    # The roof.
    loft([(z,ARCH+[(1.285,2.075),(1.262,2.30),(0,2.30)]) for z in [OPEN_TO if BELT else -4.92,4.95]],'Enamel',24)
    if BELT:
        glass_roof()
    loft([ends(-4.92,1.30,2.78,2.46),ends(-5.12,1.21,2.755,2.47),ends(-5.28,1.04,2.69,2.50),
          ends(-5.37,.86,2.61,2.53)],'Enamel',30)
    loft([ends(4.95,1.33,2.78,2.06),ends(5.14,1.30,2.755,2.06),ends(5.26,1.21,2.69,2.06),
          ends(5.32,1.08,2.60,2.07)],'Enamel',30)
    for x in [-.76,-.38,0,.38,.76]:
        box((x,2.575-.05*x*x,-5.372+.17*x*x),(.13,.03,.04),'Copper')
    # The nose: panels, the band of light, what it breathes through, glass, the board of the line over it.
    loft([bow(-5.06,1,1),bow(-5.22,.975,.99),bow(-5.36,.90,.95),bow(-5.46,.78,.88),bow(-5.50,.68,.8)],'Enamel',40)
    pod([(-5.545,0,.47,.94,.11),(-5.47,0,.47,1.14,.135),(-5.33,0,.475,1.33,.125),(-5.16,0,.48,1.45,.09)],'Rubber')
    pod([(-5.51,0,.03,.75,.10),(-5.42,0,.02,.87,.105)],'Rubber')
    for j in range(3):
        box((0,-.015+.045*j,-5.515),(1.36,.014,.02),'Alloy')
    us = [-1,-.86,-.62,-.32,0,.32,.62,.86,1]
    sheet([[(u*lerp(1.345,1.25,t),lerp(.85,2.2,t),plan(u,lerp(-5.41,-5.08,t),lerp(.27,.18,t))) for u in us]
           for t in [0,.35,.7,1]],'Glass',.014)
    pod([(-5.165,0,2.345,.95,.15),(-5.10,0,2.345,1.12,.165),(-4.9,0,2.345,1.25,.165)],'Rubber')
    for s in [-1,1]:
        low = [(1.325,-5.17),(1.385,-5.03),(1.396,-4.93),(1.345,-4.93),(1.295,-5.09)]
        top = [(1.235,-4.93),(1.325,-4.88),(1.342,-4.80),(1.285,-4.80),(1.205,-4.88)]
        crisp(sweep([[(s*x,h,z) for x,z in ring] for h,ring in [(.82,low),(2.2,top)]],'Carbon',0,True),40)
        rail([(s*.42,.505,-5.555),(s*.90,.505,-5.555),(s*1.10,.525,-5.50),(s*1.285,.555,-5.37),
              (s*1.385,.575,-5.23)],.03,'Beam')
        rail([(s*.60,.42,-5.552),(s*.92,.42,-5.552)],.014,'Beam',4)
        rail([(s*1.40,.68,-5.18),(s*1.452,.70,-4.98)],.015,'Copper')
        rail([(s*1.13,2.56,-5.12),(s*1.33,2.53,-5.4),(s*1.40,2.36,-5.46)],.018,'Carbon')
        pod([(-5.52,s*1.41,2.14,.05,.17),(-5.41,s*1.41,2.14,.065,.2)],'Carbon')
        # The tail: enamel round the corners up to the roof, the pods of the car below.
        corner = [(0,4.46),(0,5.0),(.03,5.13),(.10,5.22),(.22,5.285),(.36,5.315)]
        edge = [(1.41,.80),(1.388,1.2),(1.369,1.7),(1.338,2.09),(1.295,2.09),(1.325,1.7),(1.34,1.2),(1.35,.80)]
        crisp(sweep([[(s*(x-d),h,z) for x,h in edge] for d,z in corner],'Enamel',0,True),40)
        rail([(s*.98,.86,5.31),(s*.96,2.08,5.285)],.04,'Carbon')
        pod([(3.8,s*1.10,-.12,.19,.13),(4.25,s*1.135,-.10,.245,.2),(5.12,s*1.12,-.09,.245,.2),
             (5.34,s*1.09,-.08,.21,.17)],'Alloy')
        mouth(5.344,s*1.09,-.08,.185,.145,'Rubber')
        box((s*1.09,-.08,5.356),(.28,.036,.014),'Cool')
        rail([(s*.72,.47,5.378),(s*1.08,.47,5.372),(s*1.235,.50,5.31)],.019,'Stop')
        # What carries it: two long engines on its shoulders.
        pod([(1.7,s*.90,2.74,.22,.10),(2.2,s*.92,2.80,.27,.14),(4.3,s*.92,2.80,.27,.14),
             (4.75,s*.90,2.74,.22,.10)],'Enamel')
        pod([(1.5,s*.93,3.02,.29,.22),(2.05,s*.95,3.05,.375,.3),(4.05,s*.95,3.05,.385,.31),
             (4.85,s*.93,3.03,.30,.24)],'Alloy')
        pod([(2.7,s*.95,3.05,.39,.314),(3.1,s*.95,3.05,.392,.316)],'Carbon')
        mouth(1.496,s*.93,3.02,-.25,.185,'Rubber')
        mouth(4.854,s*.93,3.03,.26,.2,'Rubber')
        box((s*.93,3.03,4.866),(.40,.05,.014),'Cool')
        for z in [-4.0,-2.1,-.2,1.9,3.2] if s<0 else [-2.6,-1.4,-.1,2.1,3.2]:
            box((s*1.448,.03,z),(.024,.035,.2),'Copper')
    loft([bow(5.04,1,1),bow(5.17,.98,.99),bow(5.26,.93,.96),bow(5.32,.85,.92),bow(5.34,.80,.88)],'Enamel',40)
    pod([(5.18,0,.555,1.41,.12),(5.32,0,.545,1.25,.15),(5.37,0,.545,1.13,.135)],'Rubber')
    box((0,.565,5.378),(2.06,.034,.018),'Stop')
    sheet([[(u*w,h,plan(u,z,-.03)) for u in [-1,-.5,0,.5,1]]
           for w,h,z in [(1.0,.86,5.325),(.98,2.08,5.30)]],'Glass',.014)
    for x in [-.9,0,.9]:
        box((x,2.60-.03*abs(x),5.318-.05*abs(x)),(.2,.03,.03),'Stop')
    # On the roof what cools it, off the middle in front.
    crisp(pod([(1.9,0,2.80,.40,.07),(2.15,0,2.85,.46,.11),(4.1,0,2.85,.46,.11),(4.35,0,2.81,.40,.08)],'Carbon'))
    for j in range(6):
        box((0,2.965,2.35+.3*j),(.74,.016,.13),'Alloy')
    if not BELT: crisp(pod([(-3.0,.25,2.78,.42,.04),(-2.85,.25,2.80,.5,.07),(-1.75,.25,2.80,.5,.07),
               (-1.6,.25,2.78,.42,.05)],'Carbon'))
    room()

def room():
    """What one sees from within."""
    if BELT:
        box((0,2.291,(OPEN_TO+4.97)/2),(2.52,.014,4.97-OPEN_TO),'Chalk')
        box((0,2.291,(OPEN_TO-4.93)/2),(.78,.014,OPEN_TO+4.93),'Chalk')
    else:
        box((0,2.291,.02),(2.52,.014,9.9),'Chalk')
    for x in [-.24,.24] if BELT else [-.75,.95]:
        box((x,2.279,.4),(.15,.03,8.4),'Warm')
        for i in [-1,1]:
            box((x+.095*i,2.282,.4),(.035,.03,8.46),'Alloy')
    box((0,.40,-5.045),(2.64,.86,.02),'Deck')
    box((0,.40,5.125),(2.64,.86,.02),'Teal')
    box((0,.845,5.19),(2.5,.035,.15),'Carbon')
    # Seats look ahead, two and one.
    for z in LEFT:
        for x in [-1.108,-.626]:
            seat(x,.462,z)
    for z in RIGHT:
        seat(1.1,.47,z)
    for z in [-1.95,.45,2.85]:
        pole(-.34,z)
    for x in [-.2,.62]:
        rail([(x,1.98,-2.4),(x,1.98,4.2)],.019,'Mark')
        for z in [-2.35,-.2,1.95,4.15]:
            rail([(x,1.98,z),(x,2.29,z)],.013,'Mark',4)
    # Where the driver sits: a desk under the glass, its screen, a wall behind the back.
    crisp(sweep([[(x,h,z) for z,h in [(-5.03,0),(-4.76,0),(-4.72,.52),(-4.66,.74),(-4.80,.83),(-5.12,.90)]]
                 for x in [-1.325,-.02]],'Carbon',0,True),25)
    box((-.67,.866,-4.98),(1.22,.02,.26),'Rubber',0,-.21)
    box((-.78,.98,-4.972),(.5,.23,.035),'Rubber',.012,-.15)
    for i in range(5):
        box((-1.27+.105*i,.852,-4.83),(.07,.018,.045),'Cool' if i%2 else 'Copper',0,-.3)
    for i in range(4):
        box((-.42+.09*i,.852,-4.83),(.05,.02,.05),'Alloy',0,-.3)
    rail([(-.78,.80,-4.86),(-.78,.955,-4.645)],.034,'Rubber',8)
    x,z = -.78,-4.1
    pod([(z-.25,x,SEAT-.055,.23,.05),(z-.18,x,SEAT-.045,.265,.062),(z+.2,x,SEAT-.05,.265,.065),
         (z+.27,x,SEAT-.04,.24,.05)],'Hide')
    crisp(sweep([[(x+i*w,h,z+.235+.15*(h-.45)+k*d) for i,k in [(-1,-.6),(-.8,-1),(.8,-1),(1,-.6),(1,1),(-1,1)]]
                 for h,w,d in [(.46,.22,.05),(.62,.26,.055),(1.0,.25,.05),(1.2,.19,.045)]],'Rust',0,True),40)
    box((x,1.30,z+.355),(.27,.17,.09),'Hide',.02,-.12)
    for i in [-.07,.07]:
        rail([(x+i,1.14,z+.335),(x+i,1.26,z+.352)],.011,'Alloy',4)
    box((x,.2,z+.02),(.2,.36,.2),'Rubber')
    box((-.81,.55,-3.3),(1.03,1.1,.05),'Teal')
    box((-.81,1.12,-3.3),(1.05,.04,.07),'Carbon')
    box((-.81,2.13,-3.3),(1.05,.04,.06),'Carbon')
    sheet([[(-1.33,h,-3.3),(-.29,h,-3.3)] for h in [1.13,2.12]],'Glass',.012)
    pole(-.27,-3.3)
    # The eye at the front door, the box for tokens at the rear one, the board of the next stop.
    pod([(-3.03,.95,1.31,.085,.12),(-2.88,.95,1.31,.075,.11)],'Rubber')
    box((.95,1.33,-3.036),(.09,.09,.014),'Cool')
    box((.95,1.05,1.70),(.2,.32,.16),'Mark',.018)
    box((.95,1.10,1.617),(.13,.13,.014),'Rubber')
    box((.95,1.10,1.609),(.02,.08,.012),'Alloy')
    box((.95,1.185,1.617),(.12,.02,.014),'Copper')
    box((0,2.12,-4.745),(1.7,.24,.03),'Rubber',.01)
    for i in [-1,1]:
        rail([(i*.7,2.22,-4.75),(i*.7,2.30,-4.75)],.012,'Alloy',4)

def leaves(way):
    """Those of both doors that slide that way. They hang outside the skin and follow it."""
    for d in DOORS:
        a,b = sorted([d+way*.006,d+way*(WIDE/2+.012)])
        low = [(out(h)+.045,h) for h in [-.03,.10,.30,.50,.64,.76,.83]]
        back = [(out(h)+.014,h) for h in [.83,.64,.30,-.03]]
        crisp(sweep([[(x,h,z) for x,h in low+back] for z in [a,b]],'Enamel',0,True),40)
        rail([(out(.30)+.047,.30,z) for z in [a+.01,b-.01]],.02,'Carbon')
        hs = [.86,1.25,1.7,2.06]
        sheet([[(out(h)+.03,h,z) for z in [a+.05,b-.05]] for h in hs],'Glass',.01)
        for z in [a+.026,b-.026]:
            rail([(out(h)+.028,h,z) for h in [.80]+hs],.026,'Rubber' if abs(z-d)<.1 else 'Carbon')
        for h in [.85,2.05]:
            rail([(out(h)+.028,h,z) for z in [a+.02,b-.02]],.026,'Carbon')

def wheel():
    n = 20
    rail([(.18*math.cos(i*math.tau/n),.18*math.sin(i*math.tau/n),0) for i in range(n+1)],.016,'Aisle',6)
    for a in [math.pi,0,-math.pi/2]:
        rail([(.04*math.cos(a),.04*math.sin(a),-.006),(.172*math.cos(a),.172*math.sin(a),0)],.012,'Alloy',5)
    pod([(-.03,0,0,.05,.05),(.012,0,0,.045,.045)],'Rubber')

def far():
    """Closed: its windows are dark by day and lit by night."""
    slab((-5.1,-.27,1.2,.10),(5.0,-.27,1.2,.10),'Carbon')
    pads([-3.7,-.05,3.5],.80,(.62,.09),.2,True,-.375)
    side = lambda w,t: [(0,.3+.55*t),(1.40*w,.3+.55*t),(1.455*w,.3+.25*t),(1.455*w,.3-.2*t),(1.40*w,.3-.55*t),
                        (0,.3-.55*t)]
    loft([(-5.5,side(.72,.82)),(-5.24,side(.96,.98)),(-5.0,side(1,1)),(5.02,side(1,1)),
          (5.33,side(.84,.92))],'Enamel',30)
    pane = lambda w: [(0,2.1),(1.335*w,2.1),(1.39*w,.8),(0,.8)]
    loft([(-5.3,pane(.72)),(-5.0,pane(.985)),(4.46,pane(1))],'Lit',30)
    arch = lambda w,t,f: [(0,t),(.62*w,t-.04),(.92*w,t-.2),(w,f),(0,f)]
    loft([(-5.36,arch(.9,2.62,2.5)),(-4.96,arch(1.3,2.77,2.46)),(-4.94,arch(1.33,2.78,2.08)),
          (4.95,arch(1.33,2.78,2.08)),(5.31,arch(1.1,2.6,2.08))],'Enamel',30)
    slab((-5.15,2.33,1.02,.19),(-4.8,2.33,1.3,.19),'Rubber')
    slab((4.42,1.45,1.385,.66),(5.29,1.45,1.17,.66),'Enamel')
    box((0,1.47,5.3),(1.9,1.2,.05),'Lit')
    box((0,.47,-5.45),(2.0,.24,.16),'Rubber')
    box((0,.55,5.31),(2.5,.28,.1),'Rubber')
    box((0,.565,5.372),(2.06,.05,.018),'Stop')
    for s in [-1,1]:
        box((s*.73,.505,-5.54),(.64,.05,.018),'Beam')
        box((s*.95,3.04,3.2),(.72,.56,3.2),'Alloy')
        box((s*1.12,-.10,4.6),(.44,.36,1.46),'Alloy')

for name,build in [('Body',body),('Fore',lambda: leaves(-1)),('Aft',lambda: leaves(1)),('Wheel',wheel),('Far',far)]:
    section(name)
    build()
    scene.collection.children[name].hide_render = name=='Far'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork'/('Belt.blend' if BELT else 'Bus.blend'))),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

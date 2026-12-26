"""Blender 4.3: blender -b -t 4 -P tools/coachwork/metro.py (from repo root).

The cars of the metro in the language of the car (build.py) and the bus (bus.py). What a person or a collider
has to find in its place stands in world/transit/metro/metro_car.gd: the floor at 0, doors, benches, poles, the
wall of the cab, the levers, the boards. This is what one sees there, from outside and from within. Parts: Cab,
the car at either end of a train, and Middle; the leaves of the doors on the right that slide ahead (Fore) and
back (Aft), which half a turn makes those on the left; the Lever round its hinge; CabFar and MiddleFar, closed
outlines; CabShade and MiddleShade, which only throw a shadow. Steel is steel. Enamel, Line, Sign and Face take
their colour in the game: that of the line, and white ahead or red behind. The glass of the cab (Dusk, Unlit)
stays dark at night, that of the rest does not."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

# As in metro_car.gd.
DOORS, WIDE, SEAT, PITCH = (-6,0,6), 1.7, .46, .56
CAB_WALL, END, CEILING = -7.45, 9.2, 2.66
DRIVER, LEVER, HINGE = -8.75, (.37,.77,-9.11), .30
# How much of either end of a car is steel all round.
EDGE = .26

# The side of it, how far out by how high up: the panels, the band in the colour of the line, the glass, the
# roof. The same all along, for the leaves of the doors slide there. A platform begins 2.44 from the middle.
SKIN = [(1.84,-.63),(2.08,-.655),(2.19,-.53),(2.262,-.26),(2.29,.02),(2.30,.34),(2.296,.60)]
BAND = [(2.296,.60),(2.281,.80),(2.27,.87)]
PANE = [(2.262,.91),(2.248,1.3),(2.226,1.7),(2.196,2.12)]
ARCH = [(2.16,2.23),(2.12,2.46),(2.02,2.72),(1.82,2.94),(1.50,3.10),(1.05,3.19),(0,3.22)]

def along(line, at):
    for (a,p),(b,q) in zip(line,line[1:]):
        if at<=b:
            return lerp(p,q,max(0,(at-a)/(b-a)))
    return line[-1][1]

def out(h):
    return along([(h,x) for x,h in SKIN[1:]+BAND+PANE],h)

def spans(front):
    """Along a side: what lies between the doors."""
    edges = [front]+[d+i*WIDE/2 for d in DOORS for i in [-1,1]]+[END]
    return list(zip(edges[::2],edges[1::2]))

def benches(cab):
    found = []
    for a,b in spans(CAB_WALL if cab else -END):
        count = int((b-a-.4)/PITCH)
        if count > 1:
            found.append(((a+b)/2-count*PITCH/2,count))
    return found

# -- What both kinds have in common --------------------------------------

def wall(s, a, b, inside=True):
    """A stretch of the side between two doors: steel, the band of the line and its light, lined within."""
    side = (s,0,0)
    strip([(s*x,h) for x,h in SKIN],a,b,'Steel',side)
    strip([(s*x,h) for x,h in BAND],a,b,'Enamel',side)
    strip([(s*(out(h)+.005),h) for h in [.565,.59]],a,b,'Line',side)
    strip([(s*x,h) for x,h in [(2.27,.87),(2.278,.885),(2.262,.915),(2.10,.915)]],a,b,'Carbon',(s,.6,0))
    if inside:
        strip([(s*x,h) for x,h in [(2.115,.915),(2.115,.17)]],a,b,'Teal',(-s,0,0))
        strip([(s*x,h) for x,h in [(2.115,.17),(2.085,.15),(2.085,0)]],a,b,'Rubber',(-s,0,0))

def glaze(s, a, b, posts):
    patch([[(s*x,h,z) for z in [a,b]] for x,h in PANE],'Glass',(s,0,0))
    for z in posts:
        rail([(s*(x-.032),h,z) for x,h in PANE],.038,'Carbon',5,False)

def tracks(s, a, b):
    """What the leaves hang on and run in, the whole side long, and the ledge of the ceiling behind."""
    strip([(s*x,h) for x,h in [(2.12,2.105),(2.262,2.105),(2.268,2.18),(2.15,2.245)]],a,b,'Carbon',(s,0,0))
    strip([(s*x,h) for x,h in [(2.288,-.085),(2.338,-.08),(2.338,-.04),(2.285,-.035)]],a,b,'Carbon',(s,0,0))

def portal(s, d):
    for i in [-1,1]:
        edge = [(2.31,-.03),(2.316,.34),(2.296,.80),(2.278,.93),(2.244,1.7),(2.214,2.12),(2.07,2.12),(2.07,0)]
        z = sorted([d+i*WIDE/2,d+i*(WIDE/2+.075)])
        crisp(sweep([[(s*x,h,q) for x,h in edge] for q in z],'Carbon',0,True),40)
    strip([(s*x,h) for x,h in SKIN[:4]+[(2.288,-.05)]],d-WIDE/2,d+WIDE/2,'Steel',(s,0,0))
    box((s*2.135,.003,d),(.33,.022,WIDE),'Mark')
    box((s*2.12,2.18,d),(.06,.15,WIDE+.15),'Rubber')
    plate([(s*2.086,h,d+i*.66) for h,i in [(2.155,-1),(2.155,1),(2.205,1),(2.205,-1)]],'Sign',(-s,0,0))
    plate([(s*2.274,h,d+i*.72) for h,i in [(2.125,-1),(2.125,1),(2.165,1),(2.165,-1)]],'Sign',(s,0,0))

def bench(s, at, count):
    """A shell for everybody, from the lip of the seat to the top of its back."""
    side = [(1.61,.40),(1.615,.448),(1.65,.461),(1.90,.448),(2.01,.48),(2.075,.80),(2.09,.985),(2.114,.985),
            (2.114,.60),(2.05,.41)]
    for i in range(count):
        a = at+i*PITCH+.012
        crisp(sweep([[(s*x,h,z) for x,h in side] for z in [a,a+PITCH-.024]],'Rust',0,True),40)
    long = count*PITCH
    box((s*1.95,.205,at+long/2),(.33,.41,long-.12),'Rubber')
    for z in [at-.06,at+long+.06]:
        pole(s*1.62,z)
        patch([[(s*x,h,z) for x in [1.63,2.11]] for h in [.42,1.46]],'Glass',(0,0,1))
        rail([(s*1.62,1.46,z),(s*2.0,1.46,z),(s*2.11,1.40,z)],.014,'Mark',5,False)
        rail([(s*1.62,.42,z),(s*2.11,.42,z)],.014,'Alloy',4,False)

def pole(x, z, a=0, b=CEILING):
    rail([(x,a,z),(x,b,z)],.022,'Mark',7,False)

def branch(z):
    """In the middle of every entrance one that parts in three, for more hands."""
    for a,b in [(0,.72),(1.92,CEILING)]:
        pole(0,z,a,b)
    for i in range(3):
        c,d = math.cos(i*math.tau/3+.5),math.sin(i*math.tau/3+.5)
        rail([(c*r,h,z+d*r) for r,h in [(0,.66),(.07,.80),(.10,1.0),(.10,1.64),(.07,1.84),(0,1.98)]],
             .016,'Mark',5,False)

def ceiling(a, b):
    m,long = (a+b)/2,b-a
    strip([(x,h) for x,h in [(-2.12,2.13),(-1.97,2.47),(-1.66,2.645)]],a,b,'Cove',(1,-1,0),20)
    strip([(x,h) for x,h in [(2.12,2.13),(1.97,2.47),(1.66,2.645)]],a,b,'Cove',(-1,-1,0),20)
    strip([(-1.66,2.645),(1.66,2.645)],a,b,'Chalk',(0,-1,0))
    for s in [-1,1]:
        box((s*.95,2.632,m),(.20,.03,long-1.4),'Warm')
        for i in [-1,1]:
            box((s*.95+i*.125,2.63,m),(.05,.05,long-1.3),'Alloy')
        for at,count in benches(a>-END):
            rail([(s*1.34,2.02,at+.1),(s*1.34,2.02,at+count*PITCH-.1)],.018,'Mark')
            for z in [at+.16,at+count*PITCH-.16]:
                rail([(s*1.34,2.02,z),(s*1.42,2.645,z)],.013,'Mark',4,False)
    box((0,2.625,m),(.86,.05,long-1.1),'Deck')
    for i in range(int((long-1.6)/.9)):
        box((0,2.598,a+1.0+.9*i),(.62,.012,.34),'Rubber')

def section_at(z, k, lift=0):
    """All of the outside at an end, drawn in by k."""
    half = SKIN[1:]+BAND[1:]+PANE+ARCH
    ring = [(x*k,.9+(h-.9)*lerp(k,1,.45)) for x,h in half]
    return [(x,h,z) for x,h in ring]+[(-x,h,z) for x,h in ring[-2::-1]]

def tail(way):
    """The end next to another car: steel, a door one looks through, the bellows between the two."""
    z = way*END
    rows = [section_at(way*(END-EDGE),1),section_at(way*(END-.10),.988),section_at(z,.955)]
    patch(rows,'Steel',(0,1,0),40)
    # The face of the end round the way through.
    rim = rows[-1]
    middle = len(rim)//2
    for s in [-1,1]:
        half = rim[:middle+1] if s>0 else rim[middle:][::-1]
        make([(.0,2.32,z),(s*.72,2.32,z),(s*.72,half[0][1],z)]+half,[list(range(len(half)+3))],'Carbon')

def ribs(way):
    line = [(-.80,-.12),(-.80,2.26),(-.70,2.36),(.70,2.36),(.80,2.26),(.80,-.12)]
    rows = []
    for i in range(7):
        k = 1.0 if i%2 else .93
        rows.append([(x*k,1.12+(h-1.12)*k,way*lerp(END-.02,9.75,i/6)) for x,h in line])
    patch(rows,'Rubber',(0,1,0),20)
    patch([[(x*.90,1.12+(h-1.12)*.90,z) for x,h,z in [(x,h,way*q) for x,h in line]] for q in [END-.1,9.75]],
          'Carbon',(0,-1,0),20)
    plate([(i*.72,.0,way*q) for i,q in [(-1,END-.1),(1,END-.1),(1,9.75),(-1,9.75)]],'Deck',(0,1,0))

def back(way):
    """The same end from within: a locked door with a window in it, the board over it."""
    z,face = way*(END-.12),(0,0,-way)
    for s in [-1,1]:
        patch([[(s*x,h,z) for x in [.56,2.12]] for h in [0,2.13]],'Deck',face)
        plate([(s*.56,2.13,z),(s*2.12,2.13,z),(s*1.97,2.47,z),(s*1.66,2.645,z),(s*.56,2.645,z)],'Deck',face)
        patch([[(s*x,h,z-way*.02) for x in [.70,2.05]] for h in [.12,1.02]],'Teal',face)
        rail([(s*.56,0,z-way*.012),(s*.56,2.12,z-way*.012)],.035,'Carbon')
        box((s*.49,1.05,z),(.12,2.1,.05),'Deck')
    box((0,2.38,z),(1.12,.52,.05),'Deck')
    box((0,.48,z),(.9,.96,.05),'Deck')
    box((0,.98,z-way*.01),(.88,.035,.06),'Carbon')
    box((0,2.09,z-way*.01),(.88,.035,.06),'Carbon')
    patch([[(x,h,z) for x in [-.44,.44]] for h in [.98,2.09]],'Glass',face)
    box((.34,.80,z-way*.045),(.13,.03,.04),'Alloy')
    box((0,2.42,way*9.02),(1.9,.25,.05),'Rubber',.012)

def body(cab):
    front = CAB_WALL if cab else -END
    # Under it: the frame, the belly, light where it presses on the air.
    ahead = -9.7 if cab else -8.95
    pod([(ahead,0,-.62,1.55,.08),(ahead+.35,0,-.65,1.86,.10),(8.6,0,-.65,1.86,.10),(8.95,0,-.62,1.55,.08)],'Carbon')
    pod([(ahead+.5,0,-.75,1.45,.04),(ahead+.9,0,-.765,1.62,.045),(8.1,0,-.765,1.62,.045),(8.5,0,-.75,1.45,.04)],
        'Rubber')
    pads([-6.9+2.3*i for i in range(7)],1.05,(.86,.13),.29,False,-.812)
    strip([(-2.12,0),(2.12,0)],front,END-.1,'Deck',(0,1,0))
    strip([(-.75,.006),(.75,.006)],front+.3,END-.4,'Aisle',(0,1,0))
    for s in [-1,1]:
        for a,b in spans(front):
            first,last = a==front,b==END
            low = a+(EDGE if first and not cab else 0)
            high = b-(EDGE if last else 0)
            wall(s,low,high)
            count = max(1,round((high-low)/1.3))
            glaze(s,low,high,[lerp(low,high,i/count) for i in range(1,count)]
                  +([low] if first else [])+([high] if last else []))
        tracks(s,-9.36 if cab else EDGE-END,END-EDGE)
        for d in DOORS:
            portal(s,d)
        for at,count in benches(cab):
            bench(s,at,count)
        roof = [(s*x,h) for x,h in ARCH]
        strip(roof,-8.6 if cab else EDGE-END,END-EDGE,'Steel',(s,1,0),24)
        # What the hoops hold it by: a long shoe on either shoulder.
        a = -7.9 if cab else -8.5
        pod([(a,s*1.60,3.0,.13,.09),(a+.45,s*1.62,3.05,.20,.16),(8.05,s*1.62,3.05,.20,.16),(8.5,s*1.60,3.0,.13,.09)],
            'Alloy')
        for z in [-6,-3,0,3,6]:
            pod([(z-.16,s*1.62,3.05,.212,.172),(z+.16,s*1.62,3.05,.212,.172)],'Carbon')
        for z in [-7.15 if cab else -8.0,-3,3,8.0]:
            box((s*2.292,-.13,z),(.024,.04,.26),'Copper')
    # On the roof what cools it.
    for z in [-4.6,3.8]:
        crisp(pod([(z-1.75,0,3.16,.80,.09),(z-1.45,0,3.23,.94,.16),(z+1.45,0,3.23,.94,.16),
                   (z+1.75,0,3.16,.80,.09)],'Carbon'))
        for j in range(7):
            box((0,3.392,z-1.05+.35*j),(1.42,.02,.15),'Alloy')
    ceiling(front,END-.12)
    for d in DOORS:
        branch(d)
    tail(1); ribs(1); back(1)
    if cab:
        nose(); driver()
    else:
        tail(-1); ribs(-1); back(-1)

# -- The nose ------------------------------------------------------------

TIP = [(-.655,-10.72),(-.53,-10.95),(-.26,-11.17),(.02,-11.29),(.20,-11.33),(.58,-11.33),(.87,-11.25),
       (.93,-11.20),(1.3,-10.98),(1.7,-10.72),(2.12,-10.43),(2.42,-10.20)]
def bend(u):
    """A front is bowed, and at its corners it runs along the side."""
    return 1-(1-min(1,abs(u))**2.4)**(1/2.4)

def face(u, h, off=0):
    """A point of the front that share of the half width aside and so high up."""
    width = out(h) if h<2.12 else lerp(2.196,2.13,(h-2.12)/.3)
    return (u*(width+off),h,along(TIP,h)+lerp(1.0,.92,h/2.42)*bend(u)-off)

ROUND = [-1,-.97,-.91,-.80,-.62,-.35,0,.35,.62,.80,.91,.97,1]
def corner(h):
    return face(1,h)[2]

def pane(u, t, off=0):
    """Of its glass, that share of the way up. The upper edge comes down to that of the sides."""
    return face(u,lerp(.93,2.42-.20*abs(u)**4,t),off)

def brow(us, ts):
    """From the edge of the glass up to the roof, whose line ARCH meets it corner by corner."""
    ring = [(-x,h) for x,h in ARCH]+ARCH[-2::-1]
    if len(us) != len(ring):
        ring = [ring[ROUND.index(u)] for u in us]
    rows = []
    for t in ts:
        rise,run = math.sin(t*math.pi/2),1-math.cos(t*math.pi/2)
        rows.append([(lerp(p[0],x,rise),lerp(p[1],h,rise),lerp(p[2],-8.6,run))
                     for p,(x,h) in zip([pane(u,1) for u in us],ring)])
    return rows

def nose():
    ahead = (0,0,-1)
    patch([[face(u,h) for u in ROUND] for h in [-.655,-.53,-.26,.02,.17]],'Steel',ahead)
    patch([[face(u,h,-.012) for u in ROUND] for h in [.17,.60]],'Rubber',ahead)
    patch([[face(u,h) for u in ROUND] for h in [.60,.87,.915]],'Enamel',ahead)
    ups = [0,.25,.5,.75,1]
    patch([[pane(u*.955,t) for u in ROUND] for t in ups],'Dusk',ahead)
    lip = [face(u,.915) for u in ROUND]
    patch([lip,[face(u,.93,.006) for u in ROUND],[face(u,.93,-.15) for u in ROUND]],'Carbon',(0,1,-.5))
    # From its corners to the wall of the cab.
    for s in [-1,1]:
        side = (s,0,0)
        for line,mat in [(SKIN[1:],'Steel'),(BAND,'Enamel')]:
            patch([[face(s,h) for _,h in line],[(s*x,h,CAB_WALL) for x,h in line]],mat,side)
        patch([[(s*x,h,z) for x,h in SKIN[:2]] for z in [corner(-.655),CAB_WALL]],'Steel',(0,-1,0))
        patch([[face(s,h,.005) for h in [.565,.59]],[(s*(out(h)+.005),h,CAB_WALL) for h in [.565,.59]]],'Line',side)
        # The band of light goes a little way round.
        patch([[(s*(out(h)+.004),h,corner(h)-.01) for h in [.19,.38,.56]],
               [(s*(out(h)+.004),h,z) for h,z in [(.27,-9.72),(.38,-9.60),(.50,-9.72)]]],'Rubber',side)
        post = []
        for t in ups:
            x,h,z = pane(s,t)
            post.append([pane(s*u,t) for u in [.945,.975]]+[(x,h,z),(x,h,z+.17)])
        patch(post,'Carbon',(s,0,-1))
        patch([[(x-s*.06,h,z+.05) for x,h,z in row] for row in post],'Carbon',(-s,0,1))
        patch([[(s*x,h,z) for z in [corner(h)+.15,CAB_WALL-.10]] for x,h in PANE],'Dusk',side)
        strip([(s*x,h) for x,h in [(2.12,2.10),(2.09,2.43)]],-9.40,CAB_WALL,'Carbon',(-s,0,0))
        rail([(s*(x-.032),h,CAB_WALL-.12) for x,h in PANE],.045,'Carbon')
        strip([(s*x,h) for x,h in [(2.27,.87),(2.278,.885),(2.262,.915),(2.05,.922)]],-10.32,CAB_WALL,
              'Carbon',(s,.6,0))
        patch([[(s*2.06,h,z) for z in [-10.6,CAB_WALL]] for h in [0,.915]],'Deck',(-s,0,0))
        # Lamps: a long bar round the corner, a short one under it.
        rail([face(s*u,.42,.012) for u in [.24,.48,.70,.86,.95,.985]]+[(s*(out(.42)+.012),.42,corner(.42)+.22)],
             .034,'Face')
        rail([face(s*u,.315,.006) for u in [.40,.56,.72]],.015,'Face',4)
        box((s*2.292,-.13,-9.2),(.024,.04,.26),'Copper')
    # What it breathes through.
    patch([[face(u,h,.012) for u in [-.36,-.18,0,.18,.36]] for h in [-.42,-.26,-.06]],'Rubber',ahead)
    for h in [-.35,-.24,-.13]:
        patch([[face(u,q,.03) for u in [-.34,-.17,0,.17,.34]] for q in [h-.014,h+.014]],'Alloy',ahead)
    # Its roof comes down to the glass, the board of the line on its brow and four lamps over that.
    patch(brow(ROUND,[0,.18,.38,.60,.80,1]),'Steel',(0,1,-.3),24)
    patch([[pane(u,1) for u in ROUND],[pane(u,1,-.07) for u in ROUND]],'Rubber',(0,-1,0))
    pod([(-10.27,0,2.60,.92,.125),(-10.16,0,2.605,1.08,.155),(-9.75,0,2.62,1.18,.17)],'Rubber')
    for row in brow([-.80,-.62,.62,.80],[.62]):
        for x,h,z in row:
            box((x,h+.006,z),(.16,.035,.07),'Copper')
    # Its floor.
    patch([[face(u,-.655) for u in ROUND],[(u*2.08,-.655,-9.4) for u in ROUND]],'Carbon',(0,-1,0))
    rail([(.10,.955,-11.17),(.34,1.16,-11.06),(.62,1.42,-10.86)],.011,'Rubber',4)

def driver():
    """A room for one, with the whole city in the windscreen."""
    strip([(-2.08,0),(2.08,0)],-10.3,CAB_WALL,'Deck',(0,1,0))
    patch([[(x,0,z) for x,h,z in [face(u,0,-.11) for u in ROUND]],[(u*2.08,0,-10.3) for u in ROUND]],'Deck',(0,1,0))
    lid = [pane(u,1,-.03) for u in ROUND]
    patch([lid,[(x,2.43,-9.0) for x,h,z in lid]],'Deck',(0,-1,0))
    patch([[(x,2.43,z) for x in [-2.12,2.12]] for z in [-9.0,CAB_WALL]],'Deck',(0,-1,0))
    patch([[face(u,h,-.12) for u in ROUND] for h in [0,.928]],'Deck',(0,0,1))
    for s in [-1,1]:
        patch([[(s*x,.926,z) for x in [2.04,2.15]] for z in [-10.62,-10.28]],'Carbon',(0,1,0))
    box((0,2.43,-8.3),(1.1,.03,.09),'Warm')
    # The wall behind: one looks through it and out in front.
    for z,way in [(CAB_WALL-.05,-1),(CAB_WALL+.05,1)]:
        for s in [-1,1]:
            patch([[(s*x,h,z) for x in [.62,2.10]] for h in [0,1.06]],'Teal',(0,0,way))
    for s in [-1,1]:
        box((s*.62,1.09,CAB_WALL),(.07,2.18,.13),'Carbon')
        box((s*1.36,1.08,CAB_WALL),(1.48,.05,.13),'Carbon')
        box((s*1.36,2.14,CAB_WALL),(1.48,.05,.13),'Carbon')
        patch([[(s*x,h,CAB_WALL) for x in [.64,2.12]] for h in [1.08,2.14]],'Dusk',(0,0,1))
    over = [(-2.12,2.15),(-1.97,2.47),(-1.66,2.645),(1.66,2.645),(1.97,2.47),(2.12,2.15)]
    for i in [-1,1]:
        plate([(x,h,CAB_WALL+.05*i) for x,h in over],'Teal',(0,0,i))
    box((0,2.42,CAB_WALL+.08),(1.9,.25,.05),'Rubber',.012)
    # The desk under the glass.
    side = [(-10.62,0),(-9.74,0),(-9.70,.55),(-9.50,.735),(-9.53,.762),(-10.25,.902),(-10.62,.93)]
    crisp(sweep([[(x,h,z) for z,h in side] for x in [-1.72,1.72]],'Deck',0,True),25)
    top = [-1,-.95,-.8,-.5,0,.5,.8,.95,1]
    patch([[(u*2.1,.932,-10.45) for u in top],[(x,.932,z) for x,h,z in [face(u,.93,-.08) for u in top]]],
          'Rubber',(0,1,0))
    box((0,1.01,-10.21),(1.5,.30,.06),'Rubber',.014)
    for s in [-1,1]:
        box((s*1.12,.99,-10.17),(.52,.24,.05),'Rubber',.012)
        for i in range(5):
            box((s*(.94+.09*i),.95+.03*((i*7)%3),-10.142),(.05,.012,.006),'Cool' if i%3 else 'Copper')
    lean = -math.atan(.194)
    for i in range(9):
        x = (i-4)*.30
        box((x,.868,-10.05),(.17 if i%3 else .10,.016,.07),'Cool' if i%3==0 else 'Copper',0,lean)
        box((x,.848,-9.93),(.16,.018,.06),'Alloy',0,lean)
    # The seat, a stand on either side of it for the levers.
    z = DRIVER
    pod([(z-.25,0,SEAT-.055,.23,.05),(z-.18,0,SEAT-.045,.265,.062),(z+.2,0,SEAT-.05,.265,.065),
         (z+.27,0,SEAT-.04,.24,.05)],'Hide')
    crisp(sweep([[(i*w,h,z+.235+.15*(h-.45)+k*d) for i,k in [(-1,-.6),(-.8,-1),(.8,-1),(1,-.6),(1,1),(-1,1)]]
                 for h,w,d in [(.46,.22,.05),(.62,.26,.055),(1.0,.25,.05),(1.2,.19,.045)]],'Rust',0,True),40)
    box((0,1.30,z+.355),(.27,.17,.09),'Hide',.02,-.12)
    for i in [-.07,.07]:
        rail([(i,1.14,z+.335),(i,1.26,z+.352)],.011,'Alloy',4)
    box((0,.2,z+.02),(.2,.36,.2),'Rubber')
    for s in [-1,1]:
        x,h,at = LEVER
        stand = [(-.21,0),(.21,0),(.21,.55),(.12,.63),(-.12,.65),(-.21,.60)]
        crisp(sweep([[(s*x+i*.07,q,at+k) for k,q in stand] for i in [-1,1]],'Deck',0,True),40)
        box((s*x,.645,at),(.03,.012,.26),'Rubber')
        for i in [-1,1]:
            box((s*x+.05*i,.648,at+.0),(.012,.008,.24),'Copper' if s<0 else 'Cool')

# -- What moves ----------------------------------------------------------

def leaves(way):
    """Those on the right that slide that way. They hang outside the skin and follow it."""
    for d in DOORS:
        a,b = sorted([d+way*.006,d+way*(WIDE/2+.012)])
        for low,high in [([-.025,.02,.34,.60,.80,.87,.93],[]),([1.90,2.10],[])]:
            line = [(out(h)+.045,h) for h in low]
            back = [(out(h)+.012,h) for h in [low[-1],low[len(low)//2],low[0]]]
            crisp(sweep([[(x,h,z) for x,h in line+back] for z in [a,b]],'Enamel',0,True),40)
        for z in [a,b-.11]:
            hs = [.92,1.3,1.7,1.91]
            edge = [(out(h)+.045,h) for h in hs]+[(out(h)+.012,h) for h in reversed(hs)]
            crisp(sweep([[(x,h,q) for x,h in edge] for q in [z,z+.11]],'Enamel',0,True),40)
        patch([[(out(h)+.028,h,z) for z in [a+.10,b-.10]] for h in [.92,1.3,1.7,1.91]],'Glass',(1,0,0))
        ring = [(.945,a+.125),(.945,b-.125),(1.885,b-.125),(1.885,a+.125),(.945,a+.125)]
        for (h,z),(k,q) in zip(ring,ring[1:]):
            rail([(out(h)+.036,h,z),(out(k)+.036,k,q)],.018,'Carbon',4)
        z = d+way*.012
        rail([(out(h)+.030,h,z) for h in [-.02,.6,.93,1.7,2.09]],.016,'Rubber',4)

def lever():
    top = LEVER[1]-HINGE
    rail([(0,0,0),(0,top-.03,0)],.016,'Alloy',6)
    pod([(-.024,0,top,.062,.022),(.024,0,top,.062,.022)],'Mark')

# -- From afar -----------------------------------------------------------

def far(cab):
    """Closed: its windows are dark by day and lit by night."""
    front = CAB_WALL if cab else -END
    slab((-9.5 if cab else -8.9,-.68,1.8,.12),(8.9,-.68,1.8,.12),'Carbon')
    pads([-6.9+2.3*i for i in range(7)],1.05,(.86,.13),.29,True,-.812)
    for s in [-1,1]:
        side = (s,0,0)
        line = lambda *hs: [(s*out(h),h) for h in hs]
        for a,b in spans(front):
            strip([(s*1.8,-.63)]+line(-.655,-.26,.34,.60),a,b,'Steel',side)
            strip(line(.60,.89),a,b,'Enamel',side)
            strip([(s*(out(h)+.01),h) for h in [.565,.59]],a,b,'Line',side)
            strip(line(.89,2.12),a,b,'Lit',side)
        for d in DOORS:
            a,b = d-WIDE/2,d+WIDE/2
            strip([(s*1.8,-.63)]+line(-.655,-.26,-.03),a,b,'Steel',side)
            strip(line(-.03,.34,.94),a,b,'Enamel',side)
            strip(line(1.90,2.12),a,b,'Enamel',side)
            strip(line(.94,1.90),a+.22,b-.22,'Lit',side)
            for q in [a,b-.22]:
                strip(line(.94,1.90),q,q+.22,'Enamel',side)
        strip([(s*2.196,2.11),(s*2.262,2.13),(s*2.15,2.245)],-9.36 if cab else -END,END,'Carbon',side)
        strip([(s*x,h) for x,h in [(2.15,2.245),(2.05,2.68),(1.55,3.09),(0,3.22)]],-8.6 if cab else -END,END,
              'Steel',(s,1,0))
        box((s*1.62,3.08,.3 if cab else 0),(.38,.26,16.4 if cab else 16.8),'Alloy')
    for z in [-4.6,3.8]:
        box((0,3.26,z),(1.8,.26,3.3),'Carbon')
    ends = [1] if cab else [-1,1]
    for way in ends:
        ring = [(1.8,-.63),(2.19,-.53),(2.30,.34),(2.262,.91),(2.196,2.12),(1.82,2.94),(0,3.22)]
        plate([(x,h,way*END) for x,h in ring+[(-x,h) for x,h in ring[-2::-1]]],'Carbon',(0,0,way))
        box((0,1.1,way*(END+.27)),(1.6,2.4,.54),'Rubber')
    if not cab:
        return
    us,ahead = [-1,-.91,-.62,0,.62,.91,1],(0,0,-1)
    for hs,mat in [([-.655,-.26,.17],'Steel'),([.17,.60],'Rubber'),([.60,.91],'Enamel')]:
        patch([[face(u,h) for u in us] for h in hs],mat,ahead)
    patch([[pane(u,t) for u in us] for t in [0,1]],'Unlit',ahead)
    patch([[face(u,-.655) for u in us],[(u*2.0,-.655,-9.4) for u in us]],'Carbon',(0,-1,0))
    for s in [-1,1]:
        for hs,mat in [([-.655,-.26,.34,.60],'Steel'),([.60,.91],'Enamel'),([.91,2.12],'Unlit')]:
            patch([[face(s,h) for h in hs],[(s*out(h),h,CAB_WALL) for h in hs]],mat,(s,0,0))
        patch([[face(s,h,.01) for h in [.565,.59]],[(s*(out(h)+.01),h,CAB_WALL) for h in [.565,.59]]],'Line',(s,0,0))
        patch([[(s*x,h,z) for x,h in SKIN[:2]] for z in [corner(-.655),CAB_WALL]],'Carbon',(0,-1,0))
        patch([[face(s*u,h,.02) for u in [.24,.60,.86,.97]] for h in [.395,.445]],'Face',ahead)
    patch(brow(us,[0,.4,1]),'Steel',(0,1,-.3))
    box((0,2.60,-10.05),(2.0,.29,.42),'Rubber')

# -- What throws its shadow -----------------------------------------------

def shade(cab):
    """Walls, floor and roof, within their own thickness and open where the glass is, so that the sun comes in."""
    front = CAB_WALL if cab else -END
    for s in [-1,1]:
        def sheet_of(hs, a, b):
            strip([(s*(out(h)-.10),h) for h in hs],a,b,'Carbon',(s,0,0))
        sheet_of([-.5,.34,.90],front,END-.1)
        strip([(s*x,h) for x,h in [(2.10,2.11),(1.98,2.62),(1.48,3.0),(0,3.11)]],-9.3 if cab else -END+.1,END-.1,
              'Carbon',(s,1,0))
        for a,b in spans(front):
            count = max(1,round((b-a)/1.3))
            for i in range(count+1):
                z = lerp(a,b,i/count)
                sheet_of([.90,2.11],z-.05,z+.05)
        for d in DOORS:
            sheet_of([.90,2.11],d-.12,d+.12)
            for i in [-1,1]:
                z = d+i*(WIDE/2-.05)
                sheet_of([.90,2.11],z-.06,z+.06)
            sheet_of([1.89,2.11],d-WIDE/2,d+WIDE/2)
    strip([(-2.15,-.12),(2.15,-.12)],-9.8 if cab else -END+.1,END-.1,'Carbon',(0,1,0))
    for way in [1] if cab else [-1,1]:
        ring = [(2.10,-.5),(2.20,.34),(2.16,.90),(2.09,2.11),(1.72,2.86),(0,3.11)]
        plate([(x,h,way*(END-.1)) for x,h in ring+[(-x,h) for x,h in ring[-2::-1]]],'Carbon',(0,0,way))
    if not cab:
        return
    us,ahead = [-1,-.91,-.62,0,.62,.91,1],(0,0,-1)
    patch([[face(u,h,-.10) for u in us] for h in [-.5,.2,.90]],'Carbon',ahead)
    patch([[(x*.97,h-.10,z+.06) for x,h,z in row] for row in brow(us,[0,.4,1])],'Carbon',(0,1,-.3))
    for s in [-1,1]:
        hs = [-.5,.34,.90]
        patch([[face(s,h,-.10) for h in hs],[(s*(out(h)-.10),h,CAB_WALL) for h in hs]],'Carbon',(s,0,0))
        post = []
        for t in [0,1]:
            x,h,z = pane(s,t)
            post.append([(q-s*.08,h,k) for q,k in [(pane(s*.95,t)[0],pane(s*.95,t)[2]),(x,z),(x,z+.17)]])
        patch(post,'Carbon',(s,0,-1))

for name,build in [('Cab',lambda: body(True)),('Middle',lambda: body(False)),
                   ('Fore',lambda: leaves(-1)),('Aft',lambda: leaves(1)),('Lever',lever),
                   ('CabFar',lambda: far(True)),('MiddleFar',lambda: far(False)),
                   ('CabShade',lambda: shade(True)),('MiddleShade',lambda: shade(False))]:
    section(name)
    build()
    scene.collection.children[name].hide_render = name!='Cab'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Metro.blend')),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

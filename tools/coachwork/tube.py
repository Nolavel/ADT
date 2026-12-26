"""Blender 4.3: blender -b -t 4 -P tools/coachwork/tube.py (from repo root).

What holds the tubes that suck people in, and where one gets in and out, in the language of the metro (metro.py). The
glass itself is not here: it goes where the tube goes (world/transit/tubes/tube_builder.gd), and what a person or a
collider has to find in its place stands there as well.

Everything round a tube has its origin in the middle of it, and the tube goes along Y. Parts: the Ring of one tube;
the Pair, two of them at one distance, the tube away from Maruyama at +X; the Hoop round both where a mast holds
them; the Mast, a metre of it, to be drawn out as long as it has to be, and the Saddle on top of it. Beside a tower
the Arm takes the place of the mast, a metre of it along Z with its top at the origin, with the Bracket at the wall;
over the clouds the Engine takes that of both, and hangs under the hoop like the saddle. The WayIn stands
on the floor under its bell, with the board towards +Z; the WayOut as well, and one flies out of it towards +Z; the
Strip on the floor before it says where one lands. Sign takes the colour of the line in the game."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit
from kit import *

# As in tube_planner.gd: the glass, how far either tube is from the middle, and the mouth over the floor.
GLASS, APART, MOUTH = .95, 1.45, 2.45
# How wide a bell is at its lip.
LIP = 1.44

def moved(build, m):
    """Built where everything is built, and then put somewhere else, in model space."""
    before = set(kit.group.objects)
    build()
    for ob in set(kit.group.objects)-before:
        ob.data.transform(m)

def aside(x, y=0, z=0):
    return Matrix.Translation(xyz((x,y,z)))

# -- Round the glass ---------------------------------------------------------

def ring():
    # Dark outside and a line of light on either side of the glass: who flies by sees them beat.
    hoop([(GLASS+.012,-.085),(1.045,-.10),(1.085,-.055),(1.085,.055),(1.045,.10),(GLASS+.012,.085)],'Carbon',step=20)
    hoop([(1.08,-.022),(1.10,-.022),(1.10,.022),(1.08,.022)],'Warm',step=20)
    hoop([(GLASS-.012,-.03),(GLASS+.014,-.036),(GLASS+.014,.036),(GLASS-.012,.03)],'Warm',step=20)

def pair():
    for s in [-1,1]:
        moved(ring,aside(s*APART))
    # Between the two: a joint with the cable that feeds the lights.
    box((0,0,0),(.80,.17,.20),'Steel',.02)
    box((0,0,.115),(.34,.10,.04),'Alloy')
    box((0,0,-.115),(.34,.10,.04),'Alloy')
    for s in [-1,1]:
        box((s*.30,0,.106),(.05,.12,.02),'Copper')

def big_hoop():
    out = APART+1.085
    hoop([(out+.01,-.13),(out+.12,-.19),(out+.26,-.11),(out+.26,.11),(out+.12,.19),(out+.01,.13)],'Steel',step=15)
    hoop([(out+.255,-.028),(out+.275,-.028),(out+.275,.028),(out+.255,.028)],'Copper',step=15)
    for a in [45,135,225,315]:
        x,_,z = at(out+.25,0,a)
        box((x,0,z),(.20,.44,.20),'Alloy')
    # What keeps the pair in the middle of it.
    for s in [-1,1]:
        rail([(0,0,s*.10),(0,0,s*(out+.05))],.055,'Alloy',6)
        box((0,0,s*.62),(.10,.14,.10),'Carbon')

def mast():
    # A metre: it is drawn out along Y, so nothing here goes round it and nothing leans, or the light on it is wrong.
    crisp(sweep([[(.40*math.sin(a),h,.40*math.cos(a)) for a in [math.tau*(i+.5)/8 for i in range(8)]] for h in [0,1]],
                'Steel',0,True))

def saddle():
    crisp(sweep([[(x*w,h,z*d) for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]] for h,w,d in
                 [(-1.35,.36,.36),(-.75,.44,.40),(-.10,.95,.34),(.12,1.10,.30),(.20,1.10,.24)]],'Steel',0,True))
    box((0,-.52,0),(.96,.10,.90),'Carbon')
    for s in [-1,1]:
        box((s*.78,-.16,.36),(.30,.05,.04),'Copper')
        box((s*.78,-.16,-.36),(.30,.05,.04),'Copper')
    box((.47,-.95,0),(.10,.14,.14),'Carbon')
    box((.53,-.95,0),(.04,.08,.08),'Stop')

def arm():
    # As with the mast: it is drawn out along Z, so every face looks along an axis.
    box((0,-.30,.5),(.46,.60,1),'Steel')
    box((0,-.30,.5),(.50,.16,1),'Carbon')
    for s in [-1,1]:
        box((s*.252,-.30,.5),(.012,.05,1),'Copper')

def bracket():
    box((0,-1.05,.05),(1.30,2.90,.10),'Carbon',.02)
    box((0,-1.05,.13),(.96,2.50,.10),'Steel',.02)
    box((0,-.30,.40),(.62,.74,.50),'Steel',.03)
    rail([(0,-2.12,.16),(0,-1.30,1.02),(0,-.62,1.72)],.13,'Steel',8)
    box((0,-2.08,.24),(.42,.42,.20),'Alloy',.02)
    box((0,-.63,1.74),(.54,.16,.62),'Alloy',.02)
    for x in [-.54,.54]:
        for y in [.20,-2.30]:
            box((x,y,.115),(.12,.12,.05),'Alloy')
    box((0,-1.42,.19),(.30,.06,.03),'Warm')

def engine():
    crisp(sweep([[(x*w,h,z*d) for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]] for h,w,d in
                 [(-.42,.40,.40),(-.10,.95,.34),(.12,1.10,.30),(.20,1.10,.24)]],'Steel',0,True))
    crisp(sweep([[(r*math.sin(a),h,r*math.cos(a)) for a in [math.tau*(i+.5)/8 for i in range(8)]] for h,r in
                 [(-.34,.44),(-.52,.70),(-.70,.80),(-1.52,.80),(-1.74,.68)]],'Carbon',0,True))
    # A band of light round it, and the air it stands on below.
    hoop([(.765,-.60),(.80,-.62),(.80,-.67),(.765,-.67)],'Warm',step=45)
    hoop([(.70,-1.74),(.70,-1.86),(.62,-1.90),(.40,-1.90),(.40,-1.76)],'Steel',step=15)
    flat(.40,0,-1.80,'Cool',-1)
    for i in range(4):
        x,_,z = at(.80,0,45+90*i)
        rail([(x*1.0,-.78,z*1.0),(x*1.16,-1.10,z*1.16),(x*1.02,-1.50,z*1.02)],.05,'Alloy',6)

# -- The ways in and out --------------------------------------------------------

def bell():
    """From the lip at 0 up to the glass at 1.15."""
    line = [(1.40,.06),(LIP,0),(LIP+.05,.05),(1.31,.30),(1.13,.62),(1.045,.95),(1.03,1.15),(GLASS+.01,1.15),
            (.985,.95),(1.07,.62),(1.25,.31)]
    hoop(line,'Enamel',angle=50)
    hoop([(1.03,1.12),(1.12,1.14),(1.12,1.36),(1.05,1.40),(GLASS+.01,1.40),(GLASS+.01,1.12)],'Carbon')
    hoop([(1.115,1.23),(1.13,1.23),(1.13,1.27),(1.115,1.27)],'Sign')
    # Light round the lip, and a second one farther in.
    hoop([(1.385,.075),(1.425,.03),(1.41,.015),(1.37,.06)],'Warm')
    hoop([(1.055,.60),(1.075,.62),(1.065,.66),(1.045,.64)],'Warm')

def board(width, height, at_height, z, ear):
    box((0,at_height,z),(width,height,.08),'Carbon',.015)
    box((0,at_height-height/2-.035,z),(width,.05,.10),'Sign')
    for s in [-1,1]:
        rail([(s*ear[0],at_height,z-.04),(s*ear[0],at_height,ear[1])],.04,'Alloy',6)

def map_frame():
    # As in tube_bell.gd and tube_map.gd: the drawing lies on it, a hair before the origin.
    w,h = 1.6,1.2
    box((0,0,-.045),(w+.10,h+.10,.07),'Carbon',.015)
    box((0,-h/2-.085,-.045),(w+.10,.05,.10),'Sign')
    box((0,h/2+.075,.01),(w+.10,.05,.18),'Steel',.01)
    for s in [-1,1]:
        box((s*(w/2+.035),0,-.004),(.03,h,.02),'Alloy')
        rail([(s*.45,.30,-.07),(s*.45,-.30,-.07)],.03,'Alloy',6)

def way_in():
    # Where one stands: a dark plate let into the floor, a circle of light round the feet.
    flat(1.62,0,.012,'Rubber')
    flat(1.62,1.52,.016,'Alloy')
    flat(1.22,1.10,.018,'Warm')
    for a in range(0,360,45):
        x,_,z = at(.72,0,a)
        dx,_,dz = at(1,0,a)
        plate([(x+dx*i*.16+dz*j*.10,.018,z+dz*i*.16-dx*j*.10) for i,j in [(1,0),(0,1),(0,-1)]],'Cool',(0,1,0))
    moved(bell,aside(0,2.42))
    # The machine that draws the air stands behind and carries the bell and the bend over it.
    crisp(sweep([[(x*w,h,z) for x,z in [(-.8,b-.44),(.8,b-.44),(1,b-.32),(1,b-.06),(.86,b),(-.86,b),(-1,b-.06),(-1,b-.32)]]
                 for h,w,b in [(0,.52,-1.72),(.34,.52,-1.72),(.42,.43,-1.78),(3.55,.40,-1.78),(3.85,.30,-1.86)]],'Steel',0,True),30)
    for i in range(6):
        box((0,.72+.17*i,-1.772),(.56,.08,.03),'Alloy')
    box((0,2.56,-1.785),(.58,.05,.03),'Sign')
    for s in [-1,1]:
        rail([(s*.34,3.35,-1.95),(s*.62,3.42,-1.72),(s*.86,3.55,-1.10),(s*.84,3.68,-.68)],.07,'Alloy',7)
        rail([(s*.86,3.545,-1.16),(s*.86,3.56,-1.02)],.095,'Carbon',7)
    # The map of the tubes hangs beside it on two arms.
    moved(map_frame,aside(1.78,1.86,-1.58) @ Matrix.Rotation(-.3,4,'Z'))
    for y in [2.12,1.62]:
        rail([(.40,y,-2.0),(.95,y,-1.98),(1.40,y,-1.80)],.045,'Alloy',7)
    # What reads the eye, on the machine.
    box((0,1.98,-1.755),(.34,.44,.08),'Rubber',.01)
    plate([(.055*math.cos(i*math.pi/4),2.07+.055*math.sin(i*math.pi/4),-1.712) for i in range(8)],'Cool',(0,0,1))
    board(3.5,.92,4.42,1.20,(1.0,.45))

def way_out():
    moved(bell,aside(0,MOUTH) @ Matrix.Rotation(-math.pi/2,4,'X'))
    # It stands on two legs, close behind the lip.
    for s in [-1,1]:
        rail([(s*.88,1.72,-.66),(s*1.20,1.05,-.62),(s*1.52,.10,-.55)],.085,'Steel',8)
        rail([(s*.97,1.53,-.655),(s*1.02,1.42,-.65)],.115,'Carbon',8)
        box((s*1.55,.05,-.55),(.44,.10,.50),'Alloy',.015)
        box((s*1.55,.105,-.55),(.26,.02,.30),'Rubber')
    rail([(-1.24,.96,-.615),(1.24,.96,-.615)],.05,'Alloy',6)
    board(3.0,.62,4.40,-.42,(.85,-.75))
    for s in [-1,1]:
        rail([(s*.85,4.20,-.72),(s*.62,3.42,-.75)],.05,'Alloy',6)

def strip():
    for i,z in enumerate([1.6,3.0,4.4,5.8]):
        for s in [-1,1]:
            plate([(0,.012,z+.46),(s*.74,.012,z),(s*.74,.012,z-.24),(0,.012,z+.22)],'Mark',(0,1,0))
    for s in [-1,1]:
        plate([(s*1.02,.012,.9),(s*1.10,.012,.9),(s*1.10,.012,6.6),(s*1.02,.012,6.6)],'Mark',(0,1,0))

for name,build in [('Ring',ring),('Pair',pair),('Hoop',big_hoop),('Mast',mast),('Saddle',saddle),
                   ('Arm',arm),('Bracket',bracket),('Engine',engine),
                   ('WayIn',way_in),('WayOut',way_out),('Strip',strip)]:
    section(name)
    build()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Tube.blend')),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

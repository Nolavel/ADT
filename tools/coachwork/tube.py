"""Blender 4.3: blender -b -t 4 -P tools/coachwork/tube.py (from repo root).

What goes through the tubes and where one gets into it, in the language of the metro (metro.py). A pod is a round
room of glass that always stands upright, and round it a cage of two rings that turns to wherever the tube goes:
up a shaft as well as along the ice. So people stand on their feet all the way (world/transit/tube_pod.gd). A gate
is the glass drum on the platform of a stop (world/transit/tube_station.gd): the pod comes into it, both pairs of
doors open. What a person or a collider has to find in its place stands in those two files.

The pod has its origin in the middle of its floor, the gate in the middle of the platform. The way in is at +Z. The
cage and the collar have theirs in the middle of the tube, which goes along Y. Parts: Pod, and its leaves PodLeft
and PodRight; the Cage; Gate, GateLeft, GateRight; the Floor of it, or where the tube goes on below the Well with
four Slides that close it round a pod; the Cap over a gate no tube goes up from; the Collar of a tube; and PodFar,
CageFar, GateFar, closed outlines. Enamel and Sign take the colour of the line in the game."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

# As in tube_pod.gd: the glass, what one stands in, the ceiling, and how far over the floor the tube's middle is.
GLASS, ROOM, CEILING, MIDDLE = 1.41, 1.34, 2.07, 1.07
# Half the way in, degrees round the pod and round the gate.
WAY_IN, GATE_IN = 30, 22.5
# Of the cage: how far its rings are from the middle, and how wide the tube lets them be.
RING_AT, RING = 1.22, 1.87
# Of the gate: its glass, its leaves, the crown.
DRUM, LEAF, CROWN = 2.05, 1.985, (2.50,3.34)
# Of the well: the pod with its cage goes through it. How deep, and what the slides leave for the pod.
WELL, DEPTH, SLIDE_IN = 1.97, 1.5, 1.475

# -- Round things: how far from the axis, how high, and how far round from the way in, degrees ----------

def at(r, h, a):
    a = math.radians(a)
    return (r*math.sin(a),h,r*math.cos(a))

def turns(a, b, step=15):
    n = max(1,round((b-a)/step+.2))
    return [a+(b-a)*i/n for i in range(n+1)]

def hoop(line, mat, a=0, b=360, step=15, angle=34):
    """A closed line of radius and height led round the axis, all the way or a piece of it."""
    whole = b-a >= 360
    rings = [[at(r,h,t) for r,h in line] for t in turns(a,b,step)]
    if not whole:
        return crisp(sweep(rings,mat,0,True),angle)
    rings.pop()
    n,k = len(line),len(rings)
    return crisp(make(sum(rings,[]),[[i*n+j,i*n+(j+1)%n,(i+1)%k*n+(j+1)%n,(i+1)%k*n+j] for i in range(k) for j in range(n)],
                      mat,0,True),angle)

def turned(line, mat, step=15, angle=34):
    """A body from its outline, bottom to top, closed below and above."""
    return crisp(sweep([[at(r,h,t) for t in turns(0,360,step)[:-1]] for r,h in line],mat,0,True),angle)

def shell(line, mat, a, b, inwards=False, step=15):
    """A surface seen from outside, or from within."""
    m = at(-1 if inwards else 1,0,(a+b)/2)
    return patch([[at(r,h,t) for t in turns(a,b,step)] for r,h in line],mat,m)

def flat(r, inner, h, mat, up=1, step=15):
    """A disc, or a ring of one."""
    if inner == 0:
        return plate([at(r,h,t) for t in turns(0,360,step)[:-1]],mat,(0,up,0))
    ts = turns(0,360,step)
    ob = make([at(q,h,t) for t in ts[:-1] for q in [inner,r]],
              [[2*i,2*i+1,2*((i+1)%(len(ts)-1))+1,2*((i+1)%(len(ts)-1))] for i in range(len(ts)-1)],mat)
    if ob.data.polygons[0].normal.dot(xyz((0,up,0))) < 0:
        ob.data.flip_normals()
    return ob

# -- The pod --------------------------------------------------------------

def pod():
    hoop([(GLASS+.01,.10),(GLASS+.01,-.02),(1.24,-.09),(.62,-.10),(.62,-.03),(ROOM+.02,-.03),(ROOM+.02,.10)],'Enamel')
    hoop([(ROOM+.02,0),(ROOM+.02,-.03),(.62,-.03),(.62,0)],'Rubber')
    flat(1.20,.72,.004,'Aisle')
    flat(1.345,1.315,.006,'Warm')
    # One stands on glass and sees what is under it.
    flat(.62,0,-.012,'Glass')
    for a in range(0,180,60):
        rail([at(.62,-.055,a),at(.62,-.055,a+180)],.018,'Alloy',5)
    for a in range(30,360,60):
        hoop([(ROOM+.03,.10),(GLASS+.03,.10),(GLASS+.03,2.09),(ROOM+.03,2.09)],'Carbon',a-1.9,a+1.9)
    for a in range(30,330,60):
        shell([(GLASS,.10),(GLASS,2.09)],'Glass',a+1.9,a+58.1)
    # The rail the cage hangs on and turns by, outside, and one to hold on to inside.
    hoop([(GLASS,MIDDLE-.05),(GLASS+.055,MIDDLE-.035),(GLASS+.055,MIDDLE+.035),(GLASS,MIDDLE+.05)],'Alloy',32,328)
    rail([at(1.27,1.0,t) for t in turns(64,296,12)],.017,'Mark',6)
    for a in [90,150,210,270]:
        rail([at(1.27,1.0,a),at(ROOM+.03,1.0,a)],.012,'Mark',4,False)
    # The roof, and the lamp under it.
    turned([(ROOM,CEILING+.012),(GLASS+.02,CEILING+.012),(GLASS+.03,CEILING+.05),(1.28,CEILING+.115),(.50,CEILING+.16)],'Enamel')
    flat(ROOM,0,CEILING,'Chalk',-1)
    flat(1.02,.80,CEILING-.012,'Warm',-1)
    hoop([(1.02,CEILING),(1.05,CEILING),(1.05,CEILING-.03),(1.02,CEILING-.03)],'Carbon')
    hoop([(.77,CEILING),(.80,CEILING),(.80,CEILING-.03),(.77,CEILING-.03)],'Carbon')
    # Opposite the way in: a desk that reads eyes, over it a board that says where it goes.
    crisp(sweep([[(x*w,h,z) for x,z in [(-1,-1.29),(1,-1.29),(1,b),(-1,b)]] for h,w,b in
                 [(0,.17,-1.10),(.80,.17,-1.10),(.88,.25,-1.00)]],'Carbon',0,True))
    crisp(sweep([[(x*.25,h,z) for x in [-1,1]]+[(x*.25,h-.03,z+.0) for x in [1,-1]] for h,z in [(.90,-1.0),(1.06,-1.27)]],'Alloy',0,True))
    plate([(x*.215,h,z) for x,h,z in [(-1,.915,-1.012),(1,.915,-1.012),(1,1.052,-1.243),(-1,1.052,-1.243)]],'Dusk',(0,1,.6))
    box((0,1.115,-1.285),(.20,.10,.05),'Rubber')
    plate([(.036*math.cos(i*math.pi/4),1.115+.036*math.sin(i*math.pi/4),-1.256) for i in range(8)],'Cool',(0,0,1))
    box((0,1.86,-1.265),(1.06,.27,.05),'Carbon')
    box((0,1.715,-1.255),(1.06,.018,.055),'Sign')

def pod_leaf(s):
    r,(a,b) = ROOM+.015,sorted([s*.5,s*29])
    hoop([(r-.012,.02),(r+.012,.02),(r+.012,.11),(r-.012,.11)],'Alloy',a,b)
    hoop([(r-.012,1.98),(r+.012,1.98),(r+.012,2.06),(r-.012,2.06)],'Carbon',a,b)
    shell([(r,.11),(r,1.98)],'Glass',a,b)
    for c in [s*1.3,s*28]:
        hoop([(r-.016,.02),(r+.016,.02),(r+.016,2.06),(r-.016,2.06)],'Mark' if abs(c)<10 else 'Carbon',c-.9,c+.9)

def cage():
    for s in [-1,1]:
        y = s*RING_AT
        hoop([(1.76,y-.05),(1.83,y-.06),(RING-.02,y-.03),(RING-.02,y+.03),(1.83,y+.06),(1.76,y+.05)],'Steel')
        hoop([(RING-.03,y-.018),(RING,y-.012),(RING,y+.012),(RING-.03,y+.018)],'Rubber')
        flat(1.825,1.785,y+s*.062,'Sign',s)
        # The yoke on either side, and what it hangs on.
        crisp(sweep([[(s*x,h,i*w) for x,i in [(1.755,-1),(1.835,-1),(1.835,1),(1.755,1)]]
                     for h,w in [(-RING_AT,.075),(-.42,.11),(-.16,.20),(.16,.20),(.42,.11),(RING_AT,.075)]],'Steel',0,True))
        rail([(s*1.465,0,0),(s*1.76,0,0)],.13,'Alloy',12)
        rail([(s*1.835,0,0),(s*1.862,0,0)],.10,'Carbon',12)
        box((s*1.866,0,0),(.012,.05,.05),'Copper')

# -- The gate -------------------------------------------------------------

def floor():
    flat(1.95,0,.003,'Rubber')
    flat(1.95,1.62,.006,'Alloy')
    flat(1.60,1.53,.008,'Sign')

def well():
    # A sleeve with lights down through the platform and the deck, and a sill at the way in.
    ts = turns(-24,24,6)
    n = len(ts)
    make([at(WELL,.004,t) for t in ts]+[(at(WELL,0,t)[0],.004,2.14) for t in ts],
         [[i,i+n,i+n+1,i+1] for i in range(n-1)],'Alloy')
    hoop([(WELL,.003),(WELL+.05,-.03),(WELL+.05,-DEPTH),(WELL,-DEPTH)],'Steel')
    for h in [-.45,-.95]:
        hoop([(WELL-.012,h-.02),(WELL+.01,h-.02),(WELL+.01,h+.02),(WELL-.012,h+.02)],'Sign')
    hoop([(WELL-.02,-DEPTH-.06),(WELL+.12,-DEPTH-.06),(WELL+.12,-DEPTH+.08),(WELL-.02,-DEPTH+.08)],'Carbon')

def slide():
    # A quarter of what closes the well round a pod. It goes out from the middle, under the platform.
    hoop([(SLIDE_IN,-.045),(WELL+.03,-.045),(WELL+.03,-.012),(SLIDE_IN,-.012)],'Alloy',-44.6,44.6)
    hoop([(1.53,-.0125),(1.60,-.0125),(1.60,-.009),(1.53,-.009)],'Sign',-41,41)
    for s in [-1,1]:
        hoop([(1.66,-.0125),(1.93,-.0125),(1.93,-.009),(1.66,-.009)],'Mark',s*42.6-.8,s*42.6+.8)

def gate():
    hoop([(1.95,0),(2.17,0),(2.17,.15),(2.09,.24),(1.95,.24)],'Alloy',GATE_IN,360-GATE_IN)
    for a in [67.5,112.5,157.5,202.5,247.5,292.5]:
        hoop([(DRUM-.05,.24),(DRUM+.05,.24),(DRUM+.05,CROWN[0]),(DRUM-.05,CROWN[0])],'Carbon',a-1.3,a+1.3)
    for a in [22.5,67.5,112.5,202.5,247.5,292.5]:
        shell([(DRUM,.24),(DRUM,CROWN[0])],'Glass',a+1.3,a+43.7)
    low,high = CROWN
    hoop([(1.95,low),(2.14,low),(2.31,low+.13),(2.31,high-.15),(2.17,high),(1.95,high)],'Enamel')
    hoop([(2.30,low+.45),(2.318,low+.46),(2.318,low+.54),(2.30,low+.55)],'Bone')
    flat(2.10,1.98,low-.006,'Warm',-1)
    hoop([(1.95,high),(2.13,high),(2.13,high+.12),(2.05,high+.16),(1.95,high+.16)],'Carbon')
    # The way in: two jambs, a hood with a lamp, the board over it, and the eye.
    for s in [-1,1]:
        crisp(sweep([[(s*x,h,z) for x,z in [(.775,1.80),(.775,2.33),(.98,2.33),(1.06,2.24),(1.06,1.72)]] for h in [0,2.36]],'Steel',0,True))
        box((s*.785,1.18,2.335),(.035,2.36,.03),'Mark')
        rail([(s*1.35,2.62,2.40),(s*1.35,2.62,1.75)],.035,'Alloy',6)
    box((0,2.445,2.05),(2.12,.17,.56),'Steel')
    box((0,2.555,2.33),(2.44,.05,.92),'Carbon')
    plate([(x*.62,2.527,z) for x,z in [(-1,2.42),(1,2.42),(1,2.68),(-1,2.68)]],'Warm',(0,-1,0))
    box((0,3.0,2.46),(3.5,.74,.07),'Carbon')
    box((0,3.40,2.46),(3.5,.06,.10),'Sign')
    box((.92,1.50,2.345),(.15,.25,.05),'Rubber')
    plate([(.92+.045*math.cos(i*math.pi/4),1.54+.045*math.sin(i*math.pi/4),2.372) for i in range(8)],'Cool',(0,0,1))
    # The machine that blows and draws, behind.
    crisp(sweep([[(x*w,h,z) for x,z in [(-.8,-1.96),(.8,-1.96),(1,-2.12),(1,b+.10),(.86,b),(-.86,b),(-1,b+.10),(-1,-2.12)]]
                 for h,w,b in [(0,.72,-2.74),(.55,.72,-2.74),(.62,.62,-2.64),(2.75,.62,-2.64),(3.05,.46,-2.42)]],'Steel',0,True),30)
    for i in range(7):
        box((0,.92+.2*i,-2.648),(.86,.10,.03),'Alloy')
    box((0,2.46,-2.65),(.86,.05,.03),'Sign')
    for s in [-1,1]:
        rail([(s*.62,.30,-2.40),(s*.86,.30,-2.40),(s*.94,.42,-2.36),(s*.94,2.70,-2.12),(s*.90,2.86,-2.02)],.075,'Alloy',7)
        rail([(s*.94,1.0,-2.31),(s*.94,1.12,-2.29)],.10,'Carbon',7)

def gate_leaf(s):
    a,b = sorted([s*.4,s*GATE_IN])
    hoop([(LEAF-.018,.015),(LEAF+.018,.015),(LEAF+.018,.52),(LEAF-.018,.52)],'Steel',a,b,11)
    hoop([(LEAF-.018,2.24),(LEAF+.018,2.24),(LEAF+.018,2.36),(LEAF-.018,2.36)],'Carbon',a,b,11)
    shell([(LEAF,.52),(LEAF,2.24)],'Glass',a,b,step=11)
    for c in [s*1.0,s*(GATE_IN-.6)]:
        hoop([(LEAF-.022,.015),(LEAF+.022,.015),(LEAF+.022,2.36),(LEAF-.022,2.36)],'Mark' if abs(c)<5 else 'Carbon',c-.6,c+.6)

def cap():
    h = CROWN[1]
    turned([(2.13,h),(2.20,h+.10),(1.92,h+.36),(1.05,h+.58),(.44,h+.62)],'Enamel')
    turned([(.44,h+.62),(.44,h+.76),(.52,h+.80),(.52,h+.90),(.30,h+.95)],'Carbon')
    rail([(0,h+.95,0),(0,h+1.30,0)],.02,'Rubber',5)
    box((0,h+1.33,0),(.07,.07,.07),'Stop')

def collar():
    # Its corners are over those of the tube (TUBE_SIDES), or they come through the glass.
    hoop([(2.03,-.17),(2.17,-.22),(2.30,-.10),(2.30,.10),(2.17,.22),(2.03,.17)],'Carbon',15,375,30)
    for a in [45,135,225,315]:
        x,_,z = at(2.31,0,a)
        box((x,0,z),(.17,.46,.17),'Alloy')
    for a in [0,90,180,270]:
        x,_,z = at(2.305,0,a)
        box((x,0,z),(.06 if a%180 else .20,.05,.20 if a%180 else .06),'Copper')

# -- From afar --------------------------------------------------------------

def pod_far():
    turned([(1.10,-.10),(1.42,0),(1.42,.14)],'Enamel',30)
    turned([(1.40,.14),(1.40,2.04)],'Lit',30)
    turned([(1.42,2.04),(1.44,2.12),(.6,2.23)],'Enamel',30)

def cage_far():
    for s in [-1,1]:
        hoop([(1.74,s*RING_AT-.06),(RING,s*RING_AT-.06),(RING,s*RING_AT+.06),(1.74,s*RING_AT+.06)],'Steel',step=30)
        flat(1.85,1.76,s*(RING_AT+.064),'Sign',s,30)
        box((s*1.79,0,0),(.09,2*RING_AT,.26),'Steel')

def gate_far():
    turned([(2.15,0),(2.15,.24)],'Alloy',30)
    turned([(2.05,.24),(2.05,CROWN[0])],'Lit',30)
    turned([(2.14,CROWN[0]),(2.31,CROWN[0]+.13),(2.31,CROWN[1]-.15),(2.17,CROWN[1])],'Enamel',30)
    for s in [-1,1]:
        box((s*.92,1.18,2.06),(.29,2.36,.56),'Steel')
    box((0,2.47,2.22),(2.44,.22,.98),'Carbon')
    box((0,3.0,2.46),(3.5,.74,.07),'Carbon')
    box((0,3.40,2.46),(3.5,.06,.10),'Sign')
    box((0,1.5,-2.3),(1.3,3.0,.76),'Steel')

for name,build in [('Pod',pod),('PodLeft',lambda: pod_leaf(-1)),('PodRight',lambda: pod_leaf(1)),('Cage',cage),
                   ('Gate',gate),('GateLeft',lambda: gate_leaf(-1)),('GateRight',lambda: gate_leaf(1)),
                   ('Floor',floor),('Well',well),('Slide',slide),('Cap',cap),('Collar',collar),('PodFar',pod_far),('CageFar',cage_far),('GateFar',gate_far)]:
    section(name)
    build()
    scene.collection.children[name].hide_render = name.endswith('Far')
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Tube.blend')),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

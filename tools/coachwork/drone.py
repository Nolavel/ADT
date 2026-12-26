"""Blender 4.3: blender -b -t 4 -P tools/coachwork/drone.py (from repo root).

The police drone, a small brother of the cruiser (cruiser.py): the same coat, two engines, red on its left and blue
on its right. Its face is one big eye under a brow, for its gaze is all it says before it says anything
(docs/NPC_REACTIONS.md, 4a). The origin is the middle of the ball one hits, half a metre round
(world/police_drone/PoliceDrone.tscn). It looks along -Z. Parts: Body; the Eye round its own middle; the engines Left
and Right round their hinges; and Far, a closed outline. world/police_drone/drone_hull.gd moves them."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

# As in drone_hull.gd: the middle of the eye, how far down its socket looks, and where the engine on the right has
# its hinge.
EYE, DOWN, HINGE, BALL = (0,-.06,-.37), math.radians(18), (.50,.03,.02), .165

# Along it: how high, how low, how wide it is.
HULL = [(-.375,.185,-.215,.255),(-.30,.225,-.24,.285),(-.12,.285,-.265,.315),(.14,.285,-.265,.315),
        (.32,.235,-.215,.275),(.46,.13,-.10,.19)]

def rib(z, top, low, w):
    return (z,[(0,top+.008),(.56*w,top),(.90*w,top-.065),(w,top-.15),(w*.97,lerp(top,low,.66)),
               (w*.80,low+.045),(w*.60,low),(0,low)])

def at(z):
    for a,b in zip(HULL,HULL[1:]):
        if z<=b[0]:
            t = max(0,(z-a[0])/(b[0]-a[0]))
            return [lerp(p,q,t) for p,q in zip(a[1:],b[1:])]
    return list(HULL[-1][1:])

def skin(z, u, s, off=.006):
    line = rib(z,*at(z))[1]
    i = int(u)
    (x,h),(y,k) = line[i],line[i+1]
    return (s*(lerp(x,y,u-i)+off),lerp(h,k,u-i),z)

def stripe(s, a, b, low, high, mat, off=.006):
    zs = [a]+[q[0] for q in HULL if a<q[0]<b]+[b]
    patch([[skin(z,u,s,off) for z in zs] for u in [high,low]],mat,(s,.3,0))

def ring(r, z, n=16, at=(0,0)):
    return [(at[0]+r*math.cos(i*math.tau/n),at[1]+r*math.sin(i*math.tau/n),z) for i in range(n)]

def socket(r, d, n=16):
    """Round the axis of the socket, that far ahead of the middle of the eye."""
    c,q = math.cos(DOWN),math.sin(DOWN)
    return [(x,EYE[1]+h*c-d*q,EYE[2]-h*q-d*c) for x,h,_ in ring(r,0,n)]

def tube(rows, mat, angle=30, inside=False):
    ob = crisp(sweep(rows,mat,0,True,caps=False),angle)
    middle = sum((Vector(p) for p in rows[0]),Vector())/len(rows[0])
    looks_in = sum(f.normal.dot(xyz(middle)-f.center) for f in ob.data.polygons) > 0
    if looks_in != inside:
        ob.data.flip_normals()

def body():
    loft([rib(*q) for q in HULL],'Enamel',30)
    # The face: a dark mask, the socket of the eye in it, a brow over that.
    neck = [(.262*math.cos(i*math.tau/16),-.02+.212*math.sin(i*math.tau/16),-.33) for i in range(16)]
    tube([neck,socket(.206,.095)],'Rubber',60)
    tube([socket(.206,.085),socket(.206,.115),socket(.196,.135),socket(.177,.135)],'Alloy')
    tube([socket(.177,.135),socket(.171,.0)],'Rubber',inside=True)
    # The brow grows out of its forehead and comes down over the eye, lowest in the middle.
    lids = [(.250,[(.140,-.25),(.185,-.38),(.150,-.385),(.07,-.31)]),
            (.222,[(.185,-.25),(.190,-.475),(.148,-.478),(.11,-.33)]),
            (.118,[(.235,-.25),(.140,-.585),(.092,-.582),(.13,-.35)]),
            (0,[(.245,-.25),(.108,-.603),(.058,-.598),(.13,-.35)])]
    lids += [(-x,q) for x,q in lids[-2::-1]]
    crisp(sweep([[(x,h,z) for h,z in q] for x,q in lids],'Enamel',0,True),24)
    plate([(-.118,.100,-.586),(0,.067,-.602),(.118,.100,-.586),(.118,.116,-.588),(0,.083,-.605),(-.118,.116,-.588)],
          'Ox',(0,0,-1))
    for s in [-1,1]:
        # What it is, in the paint of the force.
        stripe(s,-.20,.27,3.90,3.10,'Bone')
        stripe(s,-.25,.40,2.88,2.45,'Ox')
        # Its horn on either side of the chin, an arm for the engine.
        box((s*.205,-.225,-.27),(.10,.05,.09),'Rubber')
        for j in [-1,0,1]:
            box((s*.205,-.252,-.27+.024*j),(.086,.008,.010),'Alloy')
        box((s*.355,.03,.02),(.13,.075,.12),'Carbon')
        rail([(s*.41,.03,-.075),(s*.41,.03,.115)],.052,'Alloy',8)
        # Feet, for it lands once in its life.
        rail([(s*.17,-.25,-.16),(s*.19,-.325,-.19),(s*.19,-.33,.21),(s*.17,-.25,.18)],.014,'Rubber',5)
    # Its back: what cools it, a lamp, a short mast.
    crisp(pod([(-.16,0,.285,.10,.02),(-.10,0,.30,.13,.035),(.16,0,.30,.13,.035),(.22,0,.285,.10,.02)],'Carbon'))
    for j in range(5):
        box((0,.337,-.08+.055*j),(.20,.008,.024),'Alloy')
    pod([(.40,0,.035,.17,.055),(.475,0,.035,.155,.05)],'Rubber')
    for j in [-1,0,1]:
        box((.095*j,.035,.478),(.066,.022,.012),'Stop')
    rail([(.09,.25,.30),(.10,.47,.37)],.007,'Rubber',4)
    box((.101,.478,.372),(.02,.02,.02),'Copper')
    # Its belly. Whoever it looks at can read it.
    pod([(-.20,0,-.262,.155,.018),(-.15,0,-.268,.18,.022),(.21,0,-.268,.18,.022),(.27,0,-.255,.15,.018)],'Carbon')
    word('BRPD',(.155,-.292,.075),(-1,0,0),(0,0,-1),.092,'Bone',(0,-1,0))

def eye():
    """A ball in its socket. What it has seen comes in by the lens, and its searchlight goes out by it."""
    n = 16
    turn = lambda a: (BALL*math.sin(a),-BALL*math.cos(a))
    crisp(sweep([ring(*turn(a),n) for a in [.62,.85,1.15,1.5,1.85,2.25,2.7]],'Carbon',0,True),50)
    rim = [ring(r,z,n) for r,z in [(.100,-.128),(.104,-.158),(.088,-.166),(.080,-.140),(.050,-.136)]]
    crisp(sweep(rim[:4],'Alloy',0,True,caps=False),30)
    crisp(sweep(rim[3:],'Rubber',0,True,caps=False),30)
    plate(ring(.052,-.139,n),'Beam',(0,0,-1))
    for a in [.8,2.34,3.94,5.48]:
        box((.124*math.cos(a),.124*math.sin(a),-.115),(.022,.022,.016),'Alloy')

def engine(s):
    """Round its hinge: a barrel under a cowl, a lamp on its outside and one below."""
    lamp = 'Red' if s<0 else 'Blue'
    pod([(-.285,0,0,.082,.078),(-.20,0,0,.108,.104),(.17,0,0,.108,.104),(.30,0,0,.076,.070)],'Alloy')
    pod([(-.085,0,0,.112,.108),(-.02,0,0,.112,.108)],'Carbon')
    mouth(-.287,0,0,-.070,.066,'Rubber')
    mouth(.302,0,0,.064,.058,'Rubber')
    for j in [-1,0,1]:
        box((0,.028*j,.306),(.09,.010,.006),'Cool')
    box((0,0,-.291),(.12,.008,.01),'Alloy')
    cowl = [(-.085,.068),(-.062,.114),(.062,.114),(.085,.068)]
    for a,b,mat in [(.0,.065,'Bone'),(.065,.10,'Ox'),(.10,.185,'Bone')]:
        crisp(sweep([[(i,j,z) for i,j in cowl] for z in [a,b]],mat,0,True))
    box((s*.110,-.006,.085),(.014,.064,.20),'Rubber')
    for z in [.040,.130]:
        box((s*.118,-.006,z),(.014,.044,.076),lamp)
    plate([(i*.055,-.111,z) for i,z in [(-1,.02),(-1,.15),(1,.15),(1,.02)]],lamp,(0,-1,0))
    for z in [-.17,-.135,-.10]:
        plate([(i*.066,-.109,z+k*.010) for i,k in [(-1,-1),(-1,1),(1,1),(1,-1)]],'Lift',(0,-1,0))

def far():
    loft([rib(*HULL[i]) for i in [0,1,2,4,5]],'Enamel',30)
    tube([[(.255*i,-.02+.20*j,-.33) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],
          [(.17*i,h,z) for i,h,z in [(-1,-.25,-.44),(1,-.25,-.44),(1,.075,-.545),(-1,.075,-.545)]]],'Rubber')
    plate([(-.17,-.25,-.44),(.17,-.25,-.44),(.17,.075,-.545),(-.17,.075,-.545)],'Rubber',(0,-.3,-1))
    plate([(.06*i,h,z) for i,h,z in [(-1,-.145,-.482),(1,-.145,-.482),(1,-.03,-.519),(-1,-.03,-.519)]],
          'BeamFar',(0,-.3,-1))
    slab((-.60,.095,.13,.02),(-.28,.20,.235,.03),'Enamel')
    box((0,-.275,.03),(.34,.03,.44),'Carbon')
    box((0,.30,.03),(.24,.05,.36),'Carbon')
    for s in [-1,1]:
        stripe(s,-.20,.27,3.90,3.10,'Bone')
        x,h,z = HINGE
        box((s*.36,h,z),(.14,.07,.12),'Carbon')
        barrel = [(-1,-.55),(-1,.55),(-.55,1),(.55,1),(1,.55),(1,-.55),(.55,-1),(-.55,-1)]
        crisp(sweep([[(s*x+i*w,h+j*w,z+k) for i,j in barrel]
                     for k,w in [(-.285,.080),(-.20,.106),(.17,.106),(.30,.074)]],'Alloy',0,True))
        box((s*x,h+.10,z+.09),(.15,.03,.18),'Bone')
        box((s*(x+.115),h,z+.085),(.02,.06,.18),'Red' if s<0 else 'Blue')

for name,build in [('Body',body),('Eye',eye),('Left',lambda: engine(-1)),('Right',lambda: engine(1)),('Far',far)]:
    section(name)
    build()
    scene.collection.children[name].hide_render = name=='Far'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(
    filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Drone.blend')),compress=True)
exec((root/'tools/coachwork/export.py').read_text())

"""What the hovers are put together from: the paints, and shapes in model space, which is Godot X,
height, aft. build.py makes the car with it, freight.py the van and the truck, bus.py the bus,
metro.py the cars of the metro, cruiser.py what the police fly, drone.py what flies by itself, shaft.py the lifts
between the strata and tube.py what holds the tubes."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
from pathlib import Path

root = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
# Model space is Godot X, height, aft. Convert to Blender Z-up exactly once.
def xyz(p):
    return Vector((p[0], -p[2], p[1]))

palette = dict(Enamel='6b8594', Carbon='111c25', Rubber='080f16', Alloy='586771',
               Inox='98a6aa', Saddle='723d30', Hide='482e28', Glass='182c39',
               Cool='73d3d7', Stop='ff3425', Beam='fff2d3', Copper='ffa347', Tint='122432',
               Lift='8ce5df', LiftFar='8ce5df', BeamFar='fff2d3',
               Rust='a44531', Teal='386064', Mark='edac45', Chalk='a89f8c', Deck='384856', Aisle='4c5d6c',
               Warm='ffe2b8', Lit='ffd9a8', Steel='8b979e', Line='e2622f', Sign='e2622f', Face='fff2d3',
               Cove='6b6558', Dusk='182c39', Unlit='182c39',
               Bone='d8cdb8', Ox='7d1a1a', Red='ff2a22', Blue='2f86ff')
materials = {}
for key, code in palette.items():
    m = bpy.data.materials.new(key)
    rgba = [((int(code[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)] + [1]
    m.diffuse_color = rgba
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = rgba
    p.inputs['Roughness'].default_value = .31 if key in ('Enamel','Glass','Dusk') else .56
    if key in ('Glass','Dusk'):
        p.inputs['Alpha'].default_value = .32
    materials[key] = m

parts = {}
def make(verts, faces, mat, bevel=0, smooth=False, sub=0):
    mesh = bpy.data.meshes.new(mat)
    mesh.from_pydata([xyz(v) for v in verts], [], faces)
    mesh.materials.append(materials[mat])
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(mat,mesh)
    group.objects.link(ob)
    parts.setdefault(group.name,[]).append(ob)
    if smooth:
        for f in mesh.polygons:
            f.use_smooth = True
    if sub:
        md = ob.modifiers.new('Crown', 'SUBSURF')
        md.levels = md.render_levels = sub
    if bevel:
        md = ob.modifiers.new('Fold','BEVEL')
        md.width, md.segments, md.harden_normals = bevel, 2, True
        ob.modifiers.new('Panel normals','WEIGHTED_NORMAL')
    return ob

def section(name):
    global group
    group = bpy.data.collections.new(name)
    scene.collection.children.link(group)

def sweep(rings, mat, bevel=0, smooth=False, sub=0, caps=True):
    n = len(rings[0])
    end = (len(rings)-1)*n
    faces = [list(reversed(range(n))), list(range(end,end+n))] if caps else []
    for k in range(0,end,n):
        for i in range(n):
            a,b = k+i,k+(i+1)%n
            faces.append([a,b,b+n,a+n])
    return make(sum(rings,[]), faces, mat, bevel, smooth, sub)

def box(at, size, mat, bevel=0, tilt=0):
    x,h,z = at
    w,b,d = [v/2 for v in size]
    c,s = math.cos(tilt),math.sin(tilt)
    return sweep([[(x+i,h+j*c-k*s,z+j*s+k*c) for i,j in [(-w,-b),(w,-b),(w,b),(-w,b)]]
           for k in [-d,d]],mat,bevel)

def rail(path, r, mat, n=6, caps=True):
    rings=[]
    for i,pt in enumerate(path):
        t=(Vector(path[min(i+1,len(path)-1)])-Vector(path[max(0,i-1)])).normalized()
        a=t.cross(Vector((1,0,0)) if abs(t.x)<.85 else Vector((0,1,0))).normalized()
        b=t.cross(a)
        rings.append([Vector(pt)+r*(a*math.cos(j*math.tau/n)+b*math.sin(j*math.tau/n)) for j in range(n)])
    return sweep(rings,mat,smooth=True,caps=caps)

def sheet(rows, mat, thick=.009):
    n=len(rows[0])
    ob=make(sum(rows,[]),[[j,j+1,j+n+1,j+n] for k in range(len(rows)-1)
            for j in range(k*n,k*n+n-1)],mat,smooth=True)
    md=ob.modifiers.new('Thickness','SOLIDIFY')
    md.thickness=thick
    md.offset=0

def pod(stations, mat, bevel=0, sub=0):
    rings=[]
    for z,x,h,w,b in stations:
        profile=[(-.96,-.66),(-1,.25),(-.88,.78),(-.58,.99),(0,1),(.58,.99),
                 (.88,.78),(1,.25),(.96,-.66),(.68,-1),(-.68,-1)]
        rings.append([(x+w*i,h+b*j,z) for i,j in profile])
    return sweep(rings,mat,bevel,True,sub)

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

def patch(rows, mat, facing, angle=30):
    """An open surface over rows of points, seen from one side only."""
    n = len(rows[0])
    ob = make(sum(rows,[]),[[i,i+1,i+n+1,i+n] for k in range(len(rows)-1) for i in range(k*n,k*n+n-1)],mat,0,True)
    if sum((f.normal*f.area for f in ob.data.polygons),Vector()).dot(xyz(facing)) < 0:
        ob.data.flip_normals()
    return crisp(ob,angle)

def strip(line, a, b, mat, facing, angle=30):
    """The same over a line of x and height, from a to b along z."""
    return patch([[(x,h,z) for x,h in line] for z in [a,b]],mat,facing,angle)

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

def slab(a, b, mat):
    """A plain body between two sections, each its z, middle height, half width and half height."""
    crisp(sweep([[(i*w,h+j*b,z) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for z,h,w,b in [a,b]], mat, 0, True))

def pads(places, x, size, apart, outline, h=-.131):
    """What holds it up, seen from the decks below: three slats, or from far off one light half as bright."""
    w,d = size
    for z in places:
        for s in [-1,1]:
            for j in [0] if outline else [-1,0,1]:
                half = d/2+(apart if outline else 0)
                plate([(s*x+i*w/2,h,z+apart*j+k*half) for i,k in [(-1,-1),(-1,1),(1,1),(1,-1)]],
                      'LiftFar' if outline else 'Lift',(0,-1,0))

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

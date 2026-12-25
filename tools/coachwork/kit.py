"""What the hovers are put together from: the paints, and shapes in model space, which is Godot X,
height, aft. build.py makes the car with it, freight.py the van and the truck."""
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
               Lift='8ce5df', LiftFar='8ce5df')
materials = {}
for key, code in palette.items():
    m = bpy.data.materials.new(key)
    rgba = [((int(code[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)] + [1]
    m.diffuse_color = rgba
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = rgba
    p.inputs['Roughness'].default_value = .31 if key in ('Enamel','Glass') else .56
    if key == 'Glass':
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

def sweep(rings, mat, bevel=0, smooth=False, sub=0):
    n = len(rings[0])
    end = (len(rings)-1)*n
    faces = [list(reversed(range(n))), list(range(end,end+n))]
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

def rail(path, r, mat, n=6):
    rings=[]
    for i,pt in enumerate(path):
        t=(Vector(path[min(i+1,len(path)-1)])-Vector(path[max(0,i-1)])).normalized()
        a=t.cross(Vector((1,0,0)) if abs(t.x)<.85 else Vector((0,1,0))).normalized()
        b=t.cross(a)
        rings.append([Vector(pt)+r*(a*math.cos(j*math.tau/n)+b*math.sin(j*math.tau/n)) for j in range(n)])
    return sweep(rings,mat,smooth=True)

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


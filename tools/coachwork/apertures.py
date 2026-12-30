"""Cut the PO-20 coupe on the original subdivision surface, in metres."""
import os
from math import copysign
from pathlib import Path
import bpy as b
import bmesh
from mathutils import Vector as V
from mathutils.kdtree import KDTree

sc = b.context.scene
out = Path(os.environ['OUT']).resolve()
out.mkdir(exist_ok=True, parents=True)
body = b.data.objects['pipilazio ordinata  |  PO-16']
for group in sc.collection.children:
    if group.name.startswith('Optical study'):
        group.hide_render = group.hide_viewport = False
for o in list(sc.objects):
    if o.name.startswith("Side daylight") or o.type in {'CAMERA', 'LIGHT'} or o.name.startswith('Roof joint'):
        b.data.objects.remove(o, do_unlink=True)
for mod in body.modifiers:
    mod.show_viewport = True
b.context.view_layer.update()
graph = b.context.evaluated_depsgraph_get()


def bake(o):
    return b.data.meshes.new_from_object(o.evaluated_get(graph), depsgraph=graph)


def mesh_object(name, mesh, collection):
    o = b.data.objects.new(name, mesh)
    collection.objects.link(o)
    return o


def punch(pane):
    # Project along the same verticals as form.py. Keep a narrow bonding land.
    v = [a.co.copy() for a in pane.data.vertices]
    assert len(v) == 81*41
    rim = v[:80] + v[80::81] + v[-2:-82:-1] + v[-162::-81]
    mid = sum(v, V()) / len(v)
    rim = [p.lerp(mid, .019) for p in rim]
    if sum(a.x*c.y - c.x*a.y for a, c in zip(rim, rim[1:]+rim[:1])) < 0:
        rim.reverse()
    n = len(rim)
    faces = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
    faces += [(i, (i+1)%n, n+(i+1)%n, i+n) for i in range(n)]
    d = b.data.meshes.new('Aperture')
    d.from_pydata([(p.x, p.y, z) for z in (.892, 1.6) for p in rim], [], faces)
    d.materials.append(trim)
    d.update()
    cutter = mesh_object('Aperture', d, sc.collection)
    mod = blank.modifiers.new(pane.name, 'BOOLEAN')
    mod.solver = 'EXACT'
    mod.object = cutter
    mod.operation = 'DIFFERENCE'
    mod.material_mode = 'TRANSFER'
    return cutter


trim = b.data.materials.new('Temporary face ID')
blank = mesh_object('Press', bake(body), sc.collection)
panes = [o for o in sc.objects if o.type == 'MESH' and
         o.data.materials and o.data.materials[0].name == 'Glazing study']
assert len(panes) == 2
cutters = [punch(o) for o in panes]
b.context.view_layer.update()
stock = bake(blank)
bm = bmesh.new()
bm.from_mesh(stock)
walls = [f for f in bm.faces if stock.materials[f.material_index] == trim]
assert len(walls) > 100
bmesh.ops.delete(bm, geom=walls, context='FACES')
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.000004)
for o in cutters + [blank]:
    b.data.objects.remove(o, do_unlink=True)

# Develop a band from the crown down to the sill. The coordinate rolls
# from the roof's transverse direction to pure height below the belt.
def developed(point):
    x, y, z = point
    t = max(0, min(1, (z-.55)/.40))
    u = .90 + (abs(x)-.90)*t*t*(3-2*t) + 1.10*(1.32-z)
    return V((y, u/1.36, 0))


class Contour:
    """Periodic cubic B-spline in the developed band. Positive inside."""
    def __init__(self, controls):
        controls = [V((y,u/1.36,0)) for y,u in controls]
        count = len(controls)
        self.tree = KDTree(count*48)
        self.normals = []
        for j in range(count):
            a,c,d,e = [controls[(j+k)%count] for k in range(4)]
            for i in range(48):
                t = i/48
                p = (a*(1-t)**3 + c*(4-6*t*t+3*t**3)
                     + d*(1+3*t+3*t*t-3*t**3) + e*t**3)/6
                v = (a*(-(1-t)**2) + c*(3*t*t-4*t)
                     + d*(1+2*t-3*t*t) + e*t*t)
                self.tree.insert(p,len(self.normals))
                self.normals.append(V((-v.y,v.x,0)).normalized())
        self.tree.balance()

    def distance(self, point):
        q = developed(point)
        p, i, _ = self.tree.find(q)
        return (q-p).dot(self.normals[i])


# Station pairs in the developed strip (longitudinal Y, transverse arc).
# The rear edge wraps the glass tip then leaves the high point of the wing free.
door = Contour([(-.477,.510),(-.215,.498),(.012,.503),(.127,.534),
                (.207,.625),(.31,.736),(.443,.832),(.55,.902),
                (.667,.999),(.799,1.127),(.835,1.254),(.827,1.51),
                (.799,1.762),(.766,1.881),(.657,1.935),(.292,1.945),
                (-.278,1.942),(-.567,1.916),(-.673,1.834),(-.727,1.644),
                (-.749,1.55),(-.764,1.48),(-.778,1.415),(-.796,1.35),
                (-.823,1.302),(-.861,1.249),(-.897,1.199),(-.925,1.15),
                (-.952,1.094),(-.977,1.03),(-1.004,.961),(-1.013,.893),
                (-.977,.833),(-.91,.772),(-.764,.634),(-.625,.543)])


# Fairing battens every 140 mm, in millimetres. Each has an offset,
# rake and crown coefficient referenced to the rising belt. A cubic
# blend between battens keeps the glass smooth across the entire door.
battens = (
    ( 656.0, -552.3,  180.6),
    ( 697.0, -333.9,   10.8),
    ( 717.9, -182.0,  -63.1),
    ( 717.6, -119.0,  -48.6),
    ( 715.7, -102.0,  -30.6),
    ( 710.5,  -88.7,  -27.6),
    ( 706.2,  -84.3,  -26.3),
    ( 702.9,  -83.2,  -26.2),
    ( 701.7,  -84.5,  -25.6),
    ( 703.6,  -86.4,  -26.7),
    ( 711.6,  -97.9,  -24.9),
    ( 735.8,  -94.3,  -44.6),
    ( 759.9, -125.6,  -41.2),
    ( 729.7, -177.7,   22.9),
    ( 712.9, -210.4,   59.1),
)


def fairing(y,z):
    u = (y+.98)/.14
    j = min(max(int(u),0),len(battens)-4)
    t = u-j
    h = (z-1.021+.046*y)/.2
    weights = ((1-t)**3,4-6*t*t+3*t**3,1+3*t+3*t*t-3*t**3,t**3)
    return sum(w*(a+h*(b+h*c)) for w,(a,b,c) in zip(weights,battens[j:j+4]))/6000


# Control the daylight opening in side elevation, independently of the metal.
window = [(-.497,1.252),(-.285,1.274),(-.076,1.267),(.086,1.253),
          (.255,1.205),(.444,1.135),(.58,1.077),(.672,1.032),
          (.699,1.009),(.665,1.001),(.548,1.003),(.285,1.012),
          (-.097,1.032),(-.444,1.049),(-.773,1.069),(-.915,1.083),
          (-.961,1.093),(-.961,1.107),(-.929,1.135),(-.778,1.191),
          (-.648,1.225)]
# Opening in the sheet, including the rebate.
glass = Contour([(y,fairing(y,z)+.006+1.1*(1.32-z)) for y,z in window])


def smooth(t):
    t = min(1,max(0,t))
    return t*t*(3-2*t)


def pane_x(y,z):
    # Allow for extra adhesive at the two tighter radii. Keep the lower
    # edge at its original station through the straight part of the belt.
    upper = smooth((y+.10)/.21)*smooth((z-1.04)/.155)
    tip = smooth((y-.515)/.166)
    return fairing(y,z) - .00325*upper - .00265*tip


def laminate(point):
    # Solve the monotone section for the pane at a given transverse station.
    u = developed(point).y*1.36
    y,z = point.y,point.z
    for _ in range(3):
        x = pane_x(y,z)
        z += (x+1.1*(1.32-z)-u)/(1.1+(x-pane_x(y,z+.0001))*10000)
    return V((copysign(pane_x(y,z),point.x), y, z))


# Refine only the two narrow cutting bands. No gap is made by pushing
# vertices off the parent skin, including at either end of the roof joint.
def near(v):
    return abs(v.x) > .34 and abs(v.y) < 1.09 and v.z > .242


band = set()
for vert in bm.verts:
    if near(vert.co) and min(abs(c.distance(vert.co)) for c in (door,glass)) < .042:
        for face in vert.link_faces:
            band.update(face.edges)
bmesh.ops.subdivide_edges(bm, edges=list(band), cuts=2, use_grid_fill=True)
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if any(near(v.co) for v in f.verts)])
bm.verts.index_update()
bm.normal_update()

# Split each crossed edge once per contour. Canonical edge IDs keep
# neighbouring triangles welded, even at the rounded corners.
parts = {name: ([], [], [], {}) for name in ('Fixed','L','R','Glass L','Glass R')}
cuts = {}
points = {v.index:v.co.copy() for v in bm.verts}
values = {i:(door.distance(p),glass.distance(p)) if near(p) else (-2,-2)
          for i,p in points.items()}


def clip(face, k, limit, inside):
    result = []
    field = (door,glass)[k]
    for a, c in zip(face,face[1:]+face[:1]):
        keep = (values[a][k] >= limit) == inside
        if keep:
            result.append(a)
        if keep == ((values[c][k] >= limit) == inside):
            continue
        pair = (min(a,c),max(a,c),k,limit)
        if pair not in cuts:
            lo,hi = (a,c) if values[a][k] < limit else (c,a)
            p,q = points[lo],points[hi]
            for _ in range(17):
                m = (p+q)*.5
                if field.distance(m) < limit:
                    p = m
                else:
                    q = m
            idx = len(points)
            points[idx] = (p+q)*.5
            cuts[pair] = idx
        result.append(cuts[pair])
    return result


def emit(part, face, index):
    vs,fs,mats,ids = parts[part]
    if len(face)<3:
        return
    for j in face:
        if j not in ids:
            ids[j] = len(vs)
            vs.append(laminate(points[j]) if part.startswith('Glass') else points[j])
    fs.append(tuple(ids[j] for j in face))
    mats.append(index)


for f in bm.faces:
    face = [v.index for v in f.verts]
    lo = min(values[j][0] for j in face)
    hi = max(values[j][0] for j in face)
    if hi <= -.00165:
        emit('Fixed',face,f.material_index)
        continue
    assert f.material_index == 0
    key = 'L' if f.verts[0].co.x < 0 else 'R'
    if lo < .00165:
        emit('Fixed',clip(face,0,-.00165,False),0)
        emit(key,clip(face,0,.00165,True),0)
    else:
        emit(key,clip(face,1,0,False),0)
        emit('Glass '+key,clip(face,1,0,True),0)
bm.free()

groups = {}
for key in ('Fixed','L','R'):
    groups[key] = b.data.collections.new('20 | '+key)
    sc.collection.children.link(groups[key])


def rim_loops(mesh):
    # Entire boundary cycles, without hard-coded seam or window indices.
    edges = {}
    for poly in mesh.polygons:
        for a,c in poly.edge_keys:
            if (a,c) in edges:
                del edges[a,c]
            else:
                edges[a,c] = True
    links = {}
    for a,c in edges:
        links.setdefault(a,[]).append(c)
        links.setdefault(c,[]).append(a)
    assert all(len(x)==2 for x in links.values()), 'Branching door trim'
    while links:
        i = next(iter(links))
        loop = []
        while i in links:
            loop.append(i)
            a,c = links.pop(i)
            i = a if a in links else c
        yield loop


def sheet(name, key, vs, fs, material, smooth=False):
    data = b.data.meshes.new(name)
    data.from_pydata(vs,[],fs)
    data.materials.append(b.data.materials[material])
    data.polygons.foreach_set('use_smooth',[smooth]*len(fs))
    data.update()
    return mesh_object(name,data,groups[key])


def ribbon(name,key,rails,material):
    count = len(rails[0])
    faces = []
    for k in range(len(rails)-1):
        for i in range(count):
            j = k*count+i
            n = k*count+(i+1)%count
            faces.append((j,n,n+count,j+count))
    return sheet(name,key,[p for row in rails for p in row],faces,material)


def bead(name,key,rail,radius,material):
    curve = b.data.curves.new(name,'CURVE')
    curve.dimensions = '3D'
    curve.bevel_depth,curve.bevel_resolution = radius,2
    line = curve.splines.new('POLY')
    line.points.add(len(rail)-1)
    for handle,p in zip(line.points,rail):
        handle.co = (*p,1)
    line.use_cyclic_u = True
    curve.materials.append(b.data.materials[material])
    return mesh_object(name,curve,groups[key])


def inward(p):
    # Form the hem under the painted roof, then turn towards the cabin at
    # the belt. Fade the longitudinal draft where the hinge bed mounts.
    top = smooth((p.z-1.0)/.31)
    shoulder = smooth((p.z-.83)/.21)
    skirt = smooth((.963-p.z)/.20)
    return V((-copysign(.038+.024*skirt-.023*shoulder-.012*top,p.x),
              -p.y*(.008+.031*skirt)*(1-top),
              -.013*shoulder+.009*skirt))


def inner(key,mesh,rims):
    pts = [v.co.copy() for v in mesh.vertices]
    rear = [p+inward(p) for p in pts]
    sheet('Inner pressing '+key,key,rear,
          [tuple(reversed(poly.vertices[:])) for poly in mesh.polygons],'Pocket',True)
    ring,opening = rims
    edge = [pts[i] for i in ring]
    hem = [rear[i] for i in ring]
    ribbon('Door return '+key,key,[edge,hem],'Pocket')
    rail = [pts[i] for i in opening]
    seat = [laminate(p) for p in rail]
    recess = [(q-p).length for q,p in zip(rail,seat)]
    print(key,'pane reveal mm',round(min(recess)*1000,2),round(max(recess)*1000,2))
    ribbon('Window surround '+key,key,[rail,seat,[rear[i] for i in opening]],'Pocket')
    bead('Window seal '+key,key,seat,.0042,'Panel guide')
    bead('Reveal lip '+key,key,[p.lerp(q,.35) for p,q in zip(rail,seat)],.00165,'Pocket')
    # The fixed jamb and the moving seal share a datum at full closure.
    # In a transverse section the carrier stays inside the hinge and the
    # face of the weatherstrip moves away from the ledge as the door opens.
    side = -1 if key=='L' else 1
    normals = []
    for i,p in enumerate(edge):
        v = V((side*(1.316-p.z),0,abs(p.x)-.475)).normalized()
        v = v.lerp(V((side*.35,0,.937)),smooth((p.z-1.21)/.077))
        normals.append(v.normalized())
    def offset(a,b):
        return [p+v*a+t*b for p,v,t in zip(hem,normals,across)]
    # Use a centred chord on the press tool rather than the spacing of
    # triangles, which can vary by three orders of magnitude at the rim.
    across = []
    for i,p in enumerate(edge):
        j,k = i,i
        while (edge[j]-p).length<.012:
            j = (j+1)%len(edge)
        while (edge[k]-p).length<.012:
            k = (k-1)%len(edge)
        t = (edge[j]-edge[k]).cross(normals[i]).normalized()
        if door.distance(p+t*.002) < door.distance(p-t*.002):
            t.negate()
        across.append(t)
    ribbon('Door gasket '+key,key,[offset(.001,0),offset(-.0035,.0004),
           offset(-.006,.003),offset(-.006,.0065),offset(-.003,.009),
           offset(0,.009)],'Panel guide')
    # Return on the body side. Seat the hollow section under the edge
    # of the fixed skin, with a narrow shadow channel above the contact.
    lip = [p.lerp(q,.28)-t*.0026 for p,q,t in zip(edge,hem,across)]
    ribbon('Body rebate '+key,'Fixed',[lip,offset(-.004,-.0046),
           offset(-.006,-.002),offset(-.006,.013)],'Pocket')
    ribbon('Aperture rail '+key,'Fixed',[offset(-.006,.013),offset(-.013,.016),
           offset(-.033,.015),offset(-.041,.004),offset(-.041,-.026),
           offset(-.03,-.034),offset(-.023,-.025),offset(-.007,-.003)],'Pocket')
    bead('Aperture welt '+key,'Fixed',offset(-.013,.015),.0034,'Panel guide')
    bead('Hem bead '+key,key,[p.lerp(q,.19) for p,q in zip(edge,hem)],.0018,'Panel guide')


for name,(vs,fs,mats,_) in parts.items():
    key = name.split()[-1]
    pane = name.startswith('Glass')
    label = name if pane else 'Pressing '+name
    d = b.data.meshes.new(label)
    d.from_pydata(vs,[],fs)
    for mat in ([b.data.materials['Glazing study']] if pane else stock.materials):
        if mat != trim:
            d.materials.append(mat)
    d.polygons.foreach_set('material_index',mats)
    d.polygons.foreach_set('use_smooth',[True]*len(fs))
    d.update()
    repair = bmesh.new()
    repair.from_mesh(d)
    bmesh.ops.remove_doubles(repair,verts=repair.verts[:],dist=.000008)
    bmesh.ops.dissolve_degenerate(repair,edges=repair.edges[:],dist=.000003)
    repair.to_mesh(d)
    repair.free()
    d.update()
    o = mesh_object(label,d,groups[key])
    normals = o.modifiers.new('Continuous highlights','DATA_TRANSFER')
    normals.object = body
    normals.use_loop_data = True
    normals.data_types_loops = {'CUSTOM_NORMAL'}
    normals.loop_mapping = 'POLYINTERP_NEAREST'
    b.context.view_layer.update()
    o.data = bake(o)
    o.modifiers.clear()
    if pane:
        # Keep specular highlights continuous across irregular cut triangles.
        def normal(v):
            x,y,z = v.co
            slope = (pane_x(y+.0001,z)-pane_x(y-.0001,z))/.0002
            return V((copysign(1,x),-slope,(pane_x(y,z-.0001)-pane_x(y,z+.0001))/.0002)).normalized()
        o.data.normals_split_custom_set_from_vertices([normal(v) for v in o.data.vertices])
        continue
    if key!='Fixed':
        rims = sorted(rim_loops(o.data),key=lambda r:min(o.data.vertices[j].co.z for j in r))
        print(name,'boundary sizes',list(map(len,rims)),flush=True)
        assert len(rims)==2
        inner(key,o.data,rims)

body.hide_set(True)
body.hide_render = True
sc['PO20 apertures'] = True
b.context.view_layer.update()
b.ops.wm.save_as_mainfile(filepath=str(out/'Press.blend'), compress=True)

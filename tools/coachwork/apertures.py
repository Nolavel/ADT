"""Cut the PO-18 coupe on the original subdivision surface, in metres."""
import os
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


# An uninterrupted roof rail and a long rounded lower return ahead of the
# haunch. Neither contour crosses the front or rear glazing.
door = Contour([(-.46,.516),(-.218,.499),(.012,.506),(.127,.534),
                (.207,.621),(.31,.732),(.443,.827),(.55,.897),
                (.653,.98),(.748,1.079),(.838,1.22),(.842,1.465),
                (.82,1.738),(.778,1.884),(.681,1.933),(.306,1.947),
                (-.30,1.942),(-.607,1.924),(-.718,1.853),(-.781,1.656),
                (-.853,1.398),(-.898,1.16),(-.898,.982),(-.83,.786),
                (-.721,.617),(-.61,.542)])
glass = Contour([(-.45,.75),(-.21,.719),(.022,.756),(.197,.799),
                 (.34,.835),(.457,.893),(.56,.958),(.638,1.024),
                 (.671,1.068),(.635,1.087),(.476,1.112),(.25,1.138),
                 (-.08,1.16),(-.36,1.159),(-.692,1.142),(-.818,1.102),
                 (-.833,1.059),(-.799,.996),(-.71,.898),(-.59,.796)])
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
            vs.append(points[j])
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
    groups[key] = b.data.collections.new('18 | '+key)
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


def fold(key, mesh, ring, pane):
    # Turn the outer sheet into a dark, recessed reveal. Carry a separate
    # compression seal around the glass and a deeper return at the rocker.
    name = ('Window surround ' if pane else 'Door return ')+key
    vs, fs = [], []
    stride = len(ring)
    n = [mesh.vertices[i].normal.copy() for i in ring]
    for t in (0,.08,.29,1):
        for j,i in enumerate(ring):
            v = mesh.vertices[i].co
            depth = .015 if pane else .012+.042*max(0,min(1,(1.025-v.z)/.45))
            # Keep both shut faces tapered away from the adjacent fixed skin.
            taper = .0 if pane else v.y*min(1,max(0,(1.16-v.z)/.23))
            vs.append(v - n[j]*depth*t - V((0,taper*depth*.59*t,0)))
    for k in range(3):
        for j in range(stride):
            a = k*stride+j
            c = k*stride+(j+1)%stride
            fs.append((a,c,c+stride,a+stride))
    d = b.data.meshes.new(name)
    d.from_pydata(vs,[],fs)
    d.materials.append(b.data.materials['Pocket'])
    d.update()
    mesh_object(name,d,groups[key])
    if not pane:
        seal = b.data.curves.new('Continuous door gasket','CURVE')
        seal.dimensions = '3D'
        seal.bevel_depth, seal.bevel_resolution = .0023, 2
        line = seal.splines.new('POLY')
        line.points.add(stride-1)
        for j,a in enumerate(line.points):
            # Bond to the door side of the hem, clear of the shut line.
            p = vs[j]
            inset = V((p.x*.011 if p.z>1.24 else 0,-p.y*.005,
                       max(0,.49-p.z)*.025))
            a.co = (*(p-n[j]*.0047+inset),1)
        line.use_cyclic_u = True
        seal.materials.append(b.data.materials['Panel guide'])
        mesh_object('Door gasket '+key,seal,groups[key])
    if pane:
        c = b.data.curves.new('EPDM window seal','CURVE')
        c.dimensions = '3D'
        c.bevel_depth = .0044
        c.bevel_resolution = 2
        line = c.splines.new('POLY')
        line.points.add(stride-1)
        for a,v in zip(line.points,vs):
            a.co = (*v,1)
        line.use_cyclic_u = True
        c.materials.append(b.data.materials['Panel guide'])
        mesh_object('Window seal '+key,c,groups[key])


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
    if key!='Fixed' and not pane:
        rims = sorted(rim_loops(o.data),key=lambda r:min(o.data.vertices[j].co.z for j in r))
        print(name,'boundary sizes',list(map(len,rims)),flush=True)
        assert len(rims)==2
        fold(key,o.data,rims[0],False)
        fold(key,o.data,rims[1],True)

body.hide_set(True)
body.hide_render = True
sc['PO18 apertures'] = True
b.context.view_layer.update()
b.ops.wm.save_as_mainfile(filepath=str(out/'Press.blend'), compress=True)

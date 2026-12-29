"""Cut the PO-16 daylight guides and partition the roof, glass and flanks."""
import os
from pathlib import Path
import bpy as b
import bmesh
from mathutils import Vector as V

sc = b.context.scene
out = Path(os.environ['OUT']).resolve()
out.mkdir(exist_ok=True, parents=True)
body = b.data.objects['pipilazio ordinata  |  PO-16']
for group in sc.collection.children:
    if group.name.startswith('Optical study'):
        group.hide_render = group.hide_viewport = False
for o in list(sc.objects):
    if o.type in {'CAMERA', 'LIGHT'} or o.name.startswith('Roof joint'):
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
assert len(panes) == 4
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

# Roof cut follows the tapered A pillar, clearing both the screen and the
# quarter light. Trim both ends inside the tangent points of the module wells.
split = -.237
planes = [((0, y, 0), (0, 1, 0)) for y in (-.914, split, .903)]
for side in (-1, 1):
    planes += [((side*x, y, 0), (side, -slope, 0))
               for x, y, slope in [(.482, 0, 0), (.512, .181, .557),
                                   (.625, .383, .252), (.47, -.808, -1.07)]]
planes.append(((0, 0, .32), (0, 0, 1)))


def bisect(mesh, cuts):
    for co, normal in cuts:
        bmesh.ops.bisect_plane(mesh, geom=mesh.verts[:]+mesh.edges[:]+mesh.faces[:],
                               plane_co=co, plane_no=normal, dist=.000001)
    bmesh.ops.triangulate(mesh, faces=[f for f in mesh.faces if len(f.verts) > 4])
    bmesh.ops.dissolve_degenerate(mesh, edges=mesh.edges[:], dist=.000002)
    mesh.normal_update()
    mesh.verts.index_update()


def part(v, window):
    x, y, z = abs(v.x), v.y, v.z
    if not (-.914 < y < .903) or z < .32:
        return 'Fixed'
    if not window and (x < .482 or x < .47-1.07*(y+.808) or
                       x < min(.512+.557*(y-.181), .625+.252*(y-.383))):
        return 'Fixed'
    return ('F' if y > split else 'R') + ('L' if v.x < 0 else 'R')


groups = {}
for key in ['Fixed', 'FL', 'FR', 'RL', 'RR']:
    groups[key] = b.data.collections.new('17 | '+key)
    sc.collection.children.link(groups[key])


def divide(mesh, original, label, window=False):
    bisect(mesh, planes[:3] if window else planes)
    bins = {}
    for f in mesh.faces:
        key = part(f.calc_center_median(), window)
        bins.setdefault(key, []).append(f)
    for key, fs in bins.items():
        ids = {}
        vs, faces = [], []
        for f in fs:
            face = []
            for p in f.verts:
                if p.index not in ids:
                    ids[p.index] = len(vs)
                    v = p.co.copy()
                    if key != 'Fixed':
                        # Small shut gaps. Keep door glass registered to its frame.
                        v.y += (.0016 if key[0]=='F' else -.0016) - (v.y-split)*(.0041 if key[0]=="F" else .00675)
                        if not window:
                            rail = max(.482, .47-1.07*(v.y+.808),
                                       min(.512+.557*(v.y-.181), .625+.252*(v.y-.383)))
                            gap = max(0, 1-(abs(v.x)-rail)/.029)
                            v.x += (.005 if v.x>0 else -.005)*gap
                    vs.append(v)
                face.append(ids[p.index])
            faces.append(tuple(face))
        name = label+' '+key
        d = b.data.meshes.new(name)
        d.from_pydata(vs, [], faces)
        for mat in original.materials:
            if mat != trim:
                d.materials.append(mat)
        for poly, src in zip(d.polygons, fs):
            poly.use_smooth = src.smooth
            poly.material_index = src.material_index
        d.update()
        o = mesh_object(name, d, groups[key])
        if window:
            continue
        # Bake original, uninterrupted body normals before hinging the panels.
        normal = o.modifiers.new('Surface continuity', 'DATA_TRANSFER')
        normal.object = body
        normal.use_loop_data = True
        normal.data_types_loops = {'CUSTOM_NORMAL'}
        normal.loop_mapping = 'POLYINTERP_NEAREST'
        b.context.view_layer.update()
        o.data = bake(o)
        o.modifiers.clear()
        if key != 'Fixed':
            lip = o.modifiers.new('Hem', 'SOLIDIFY')
            lip.thickness = .005
            lip.material_offset_rim = 1
        print(name, len(vs), len(faces))
    mesh.free()


divide(bm, stock, 'Pressing')
for o in list(sc.objects):
    if o.name.startswith('Side daylight'):
        data = bake(o)
        mesh = bmesh.new()
        mesh.from_mesh(data)
        divide(mesh, data, 'Bead' if o.type == 'CURVE' else 'Glass', True)
        b.data.objects.remove(o, do_unlink=True)
body.hide_set(True)
body.hide_render = True
sc['PO17 apertures'] = True
b.context.view_layer.update()
b.ops.wm.save_as_mainfile(filepath=str(out/'Press.blend'), compress=True)

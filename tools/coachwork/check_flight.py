"""Reopen the saved study. Check the door skins, ram travel and reaction axes."""
from math import cos, pi, radians
import bpy as b
from mathutils import Vector
from mathutils.bvhtree import BVHTree

scene = b.context.scene
scene.frame_set(1)
graph = b.context.evaluated_depsgraph_get()
obs = b.data.objects
assert scene['PO17 apertures'] and scene.frame_end == 240
assert not b.data.libraries and all(img.packed_file or not img.filepath for img in b.data.images)
assert all(obs[k].type == 'CAMERA' for k in ('Pilot','Cabin','Boarding','Vector','Departure','Tail'))
fixed = BVHTree.FromObject(obs['Pressing Fixed'], graph)
corners = ['FL','FR','RL','RR']
leaves, travel = {}, {}
for key in corners:
    panel = obs['Pressing '+key]
    hinge = obs['Leaf '+key]
    pane = obs['Glass '+key]
    assert panel.parent == pane.parent == hinge
    m = panel.evaluated_get(graph).data
    vertices = [p.co.copy() for p in m.vertices]
    polygons = [tuple(f.vertices) for f in m.polygons]
    leaves[key] = (vertices,polygons,min(vertices, key=lambda p:p.z))
    travel[key] = []
    # A sphere about the two intersecting axes bounds the entire duct,
    # regardless of the roll/pitch order and even between samples.
    root = obs['Duct '+key]
    fork = obs['Trunnion '+key]
    assert root.parent == fork and root.location.length < 1e-6
    assert obs['Impeller '+key].parent == root
    r = 0
    for child in root.children_recursive:
        if child.type not in {'MESH','CURVE'}:
            continue
        evaluated = child.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        matrix = root.matrix_world.inverted() @ child.matrix_world
        r = max(r,max((matrix @ p.co).length for p in mesh.vertices))
        evaluated.to_mesh_clear()
    # Module wells in form.py are inscribed 80-gons, not analytic circles.
    p = fork.location
    dy = p.y-(1.414 if key[0]=='F' else -1.38)
    dz = p.z-.341
    radial = .446*cos(pi/80) - (dy**2+dz**2)**.5 - r
    axial = abs(p.x) - .662 - r
    assert min(radial,axial) > .001 and p.z-r > -.196
    print(key,'duct lower bounds (mm)',round(radial*1000,2),round(axial*1000,2))

sweep = set()
let_down = []
for frame in range(1,241):
    scene.frame_set(frame)
    for key in corners:
        side = -1 if key[1]=='L' else 1
        hinge = obs['Leaf '+key]
        angle = -side*hinge.rotation_euler.y
        assert -.00001 <= angle <= radians(78)+.00001
        if frame >= 86 or frame == 1:
            assert abs(angle) < .00001
        vertices, polygons, sill = leaves[key]
        mat = obs['Pressing '+key].matrix_world
        travel[key].append((mat @ sill).z)
        if frame == 44:
            assert travel[key][-1] > 1.38
        token = (key,round(angle,6))
        if token not in sweep:
            sweep.add(token)
            skin = BVHTree.FromPolygons([mat @ v for v in vertices],polygons)
            assert not fixed.overlap(skin), (key,frame,'door catches fixed shell')
            for pin in obs['Lining '+key].children:
                if not pin.name.startswith('Door pin '):
                    continue
                rod = next(a for a in pin.children if a.type=='EMPTY')
                base = rod.constraints[0].target
                delta = base.matrix_world.translation-pin.matrix_world.translation
                assert .146 < delta.length < .291
                assert delta.normalized().dot(rod.matrix_world.col[2].xyz) > .9999
                let_down.append(.291-delta.length)
    if frame in (1,44,86,120,158,198,240):
        axes = [obs['Duct '+k].matrix_world.col[2].xyz for k in corners]
        assert all(v.z > .71 for v in axes)
        total = sum(axes, Vector())
        if frame==158:
            assert total.x > 0
            assert sum(v.x for v in axes[:2]) > 0 > sum(v.x for v in axes[2:])
            assert obs['Yoke | roll'].rotation_euler.y > 0
        else:
            assert abs(total.x) < .0001
        if frame in (1,44,86,240):
            assert abs(total.y) < .0001
        elif frame==198:
            assert total.y < 0
        else:
            assert total.y > 0

for key, points in travel.items():
    assert all(a <= c+.00001 for a,c in zip(points[:43],points[1:44]))
    assert all(a >= c-.00001 for a,c in zip(points[43:],points[44:]))
    print(key, 'sill height at boarding',round(points[43],3))
print('PASS',len(sweep),'distinct door positions, 240 frames, minimum piston overlap (mm)',
      round(min(let_down)*1000,2))

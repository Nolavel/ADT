"""PO-18 Blender regression checks. Reopen the saved file before running."""
from math import cos, pi, radians
import bpy as b
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
from mathutils.bvhtree import BVHTree

scene = b.context.scene
scene.frame_set(1)
graph = b.context.evaluated_depsgraph_get()
obs = b.data.objects
assert scene['PO18 apertures'] and scene.frame_end == 240
assert not b.data.libraries and all(img.packed_file or not img.filepath for img in b.data.images)
assert all(obs[k].type == 'CAMERA' for k in ('Pilot','Cabin','Boarding','Vector','Cradle','Departure','Tail'))
assert {o.name for o in scene.objects if o.name.startswith('Leaf ')} == {'Leaf L','Leaf R'}


def geometry(objects, space=None):
    """Evaluated surfaces including bevels, tubes and their end caps."""
    points, faces, names = [], [], []
    for o in objects:
        if o.type not in {'MESH','CURVE','FONT'}:
            continue
        evaluated = o.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        mat = evaluated.matrix_world
        if space:
            mat = space.matrix_world.inverted() @ mat
        start = len(points)
        points.extend(mat @ p.co for p in mesh.vertices)
        faces.extend(tuple(start+i for i in p.vertices) for p in mesh.polygons)
        names.extend([o.name]*len(mesh.polygons))
        evaluated.to_mesh_clear()
    return points, faces, names


def collision_check(target, geo, matrix=None):
    points, faces, names = geo
    if matrix is not None:
        points = [matrix @ p for p in points]
    hits = target.overlap(BVHTree.FromPolygons(points,faces))
    assert not hits, (scene.frame_current,{names[j] for _,j in hits})


fixed = BVHTree.FromObject(obs['Pressing Fixed'],graph)
corners = ['FL','FR','RL','RR']
doors, rams, travel, guides = {}, {}, {}, {}
inside = geometry(o for c in ('Pressure cell','Flight instruments')
                  for o in b.data.collections['18 | '+c].objects)
collision_check(fixed,inside)
interior = BVHTree.FromPolygons(*inside[:2])
for key in ('L','R'):
    leaf = obs['Leaf '+key]
    panel = obs['Pressing '+key]
    assert all(obs[n+' '+key].parent == leaf for n in (
        'Pressing','Glass','Door return','Window surround','Window seal','Door gasket'))
    for n in ('Window seal','Door gasket'):
        splines = obs[n+' '+key].data.splines
        assert len(splines)==1 and splines[0].use_cyclic_u
    assert panel.data.has_custom_normals
    pins = [o for o in obs['Lining '+key].children if o.name.startswith('Door pin ')]
    assert len(pins)==2
    rams[key] = []
    links = set()
    for pin in pins:
        rod = next(c for c in pin.children if c.type=='EMPTY')
        base = rod.constraints[0].target
        bore = next(c for c in base.children if c.type=='EMPTY')
        assert bore.constraints[0].target == pin
        sleeve = next(c for c in bore.children if c.type=='EMPTY')
        rams[key].append((base,pin,bore,rod,sleeve))
        links.update(bore.children_recursive + rod.children_recursive)
    # Static components on the roof and the actual moving trim are separate.
    rigid = set(leaf.children_recursive)-links
    doors[key] = (geometry(rigid,leaf),links,
                  min((p.co.copy() for p in panel.data.vertices),key=lambda p:p.z))
    travel[key] = []
    collision_check(interior,doors[key][0],leaf.matrix_world)
    rails = geometry(o for o in leaf.users_collection[0].objects
                     if o.name.startswith(('Spar lug','Lug foot','Roof guide','Guide foot',
                                           'Roof bed','Roof spar')))
    collision_check(fixed,rails)
    guides[key] = BVHTree.FromPolygons(*rails[:2])

pilot, yoke = obs['Pilot'],obs['Yoke | pitch']
eye = pilot.matrix_world.translation
yoke_tree = BVHTree.FromPolygons(*geometry(yoke.children_recursive,yoke)[:2])
column = geometry(o for o in obs['Pedestal'].children_recursive
                  if o.name.split('.')[0] not in {'Control shaft','Marker','Bearing'})
targets = [o for o in scene.objects if o.name.split('.')[0] in ('Scale','Readout')]
assert len(targets) == 36+4*8
aim = [o.matrix_world @ Vector(p) for o in targets for p in [*o.bound_box,(0,0,0)]]
# Include the two tape scales on the main tube as well as the outboard cluster.
glass = next(o for o in obs['01 | Horizon'].children if o.name.startswith('Graticule'))
aim.extend(glass.matrix_world @ Vector((s*x,-.001,z*.001))
           for s in (-1,1) for x in (.11,.12,.139,.153) for z in range(-50,51,2))
switches = BVHTree.FromPolygons(*geometry(obs['06 | Service'].children_recursive)[:2])
legend = obs['MAIN    BUS     ON']
for q in [*aim,*(legend.matrix_world @ Vector(p) for p in legend.bound_box)]:
    ray = q-eye
    assert switches.ray_cast(eye,ray.normalized(),ray.length)[0] is None, q
for p in aim:
    x,y,z = world_to_camera_view(scene,pilot,p)
    assert 0<x<1 and 0<y<1 and z>0, (x,y,z)

for key in corners:
    # Bound the duct and the separate two-arm cradle about the common pivot.
    # Their wells are inscribed 80-gons. Sphere bounds cover intermediate angles.
    root, fork = obs['Duct '+key],obs['Trunnion '+key]
    assert root.parent == fork and root.location.length < 1e-6
    assert obs['Impeller '+key].parent == root
    assert len([o for o in fork.children if o.name.startswith('Load arm ')])==2
    assert len([o for o in fork.children if o.name.startswith('Bearing block ')])==2
    p = fork.location
    dy = p.y-(1.414 if key[0]=='F' else -1.38)
    dz = p.z-.341
    for label,objects in [('duct',root.children_recursive),('cradle',fork.children)]:
        vertices = geometry(objects,fork)[0]
        r = max(point.length for point in vertices)
        radial = .446*cos(pi/80)-(dy**2+dz**2)**.5-r
        axial = abs(p.x)-(.662+r if label=='duct' else
                          .662+max(abs(point.x) for point in vertices))
        assert min(radial,axial)>.001 and p.z-r>-.196, (key,label,r,radial,axial)
        print(key,label,'lower bounds (mm)',round(radial*1000,2),round(axial*1000,2),flush=True)

sweep, lengths = set(), []
for frame in range(1,241):
    scene.frame_set(frame)
    # Transform sight rays instead of rebuilding a BVH for the same rigid yoke.
    local = yoke.matrix_world.inverted()
    start = local @ eye
    if frame in (1,120,158,198):
        collision_check(yoke_tree,column,local)
        for key in corners:
            duct = obs['Duct '+key]
            # Only journals and thrust washers engage the bearing blocks.
            cage = BVHTree.FromPolygons(*geometry(duct.parent.children)[:2])
            collision_check(cage,geometry(o for o in duct.children
                                         if not o.name.startswith(('Journal','Thrust washer'))))
    for target in aim:
        ray = local @ target-start
        assert yoke_tree.ray_cast(start,ray.normalized(),ray.length)[0] is None, (frame,target)
    for key,side in [('L',-1),('R',1)]:
        leaf = obs['Leaf '+key]
        angle = -side*leaf.rotation_euler.y
        assert -.00001 <= angle <= radians(102)+.00001
        if frame >= 83 or frame <= 6:
            assert abs(angle) < .00001
        rigid, links, sill = doors[key]
        panel = obs['Pressing '+key]
        travel[key].append((panel.matrix_world @ sill).z)
        if frame == 44:
            assert abs(angle-radians(102))<.00001 and travel[key][-1]>1.82
        token = (key,round(angle,7))
        if token not in sweep:
            sweep.add(token)
            collision_check(fixed,rigid,leaf.matrix_world)
            collision_check(guides[key],rigid,leaf.matrix_world)
            moving = geometry(links)
            collision_check(fixed,moving)
            collision_check(guides[key],moving)
            collision_check(BVHTree.FromPolygons(*geometry([panel])[:2]),moving)
            for base,pin,bore,rod,sleeve in rams[key]:
                a,c = base.matrix_world.translation,pin.matrix_world.translation
                delta = c-a
                lengths.append(delta.length)
                assert .156 < delta.length < 2*.156+.13
                assert (sleeve.matrix_world.translation-(a+c)*.5).length<.00001
                assert delta.normalized().dot(bore.matrix_world.col[2].xyz)>.9999
                assert delta.normalized().dot(rod.matrix_world.col[2].xyz)<-.9999
    if frame in (1,44,86,120,158,198,240):
        axes = [obs['Duct '+k].matrix_world.col[2].xyz for k in corners]
        assert all(v.z > .71 for v in axes)
        total = sum(axes,Vector())
        if frame==158:
            assert sum(v.x for v in axes[:2]) > 0 > sum(v.x for v in axes[2:])
            assert total.x>0 and obs['Yoke | roll'].rotation_euler.y>0
        else:
            assert abs(total.x)<.0001
        if frame in (1,44,86,240):
            assert abs(total.y)<.0001
        elif frame==198:
            assert total.y<0
        else:
            assert total.y>0

for key, points in travel.items():
    assert all(a<=c+.00001 for a,c in zip(points[:43],points[1:44]))
    assert all(a>=c-.00001 for a,c in zip(points[43:],points[44:]))
    print(key,'sill height at boarding',round(points[43],3))
print('PASS',len(sweep),'distinct door poses, 240 frames,',240*len(aim),'clear sight rays,',
      'ram centres (mm)',round(min(lengths)*1000,2),round(max(lengths)*1000,2))

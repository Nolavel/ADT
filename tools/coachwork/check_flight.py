"""PO-20 Blender regression checks. Reopen the saved file before running."""
from math import cos, pi, radians
from pathlib import Path
import bpy as b
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
from mathutils.bvhtree import BVHTree

scene = b.context.scene
scene.frame_set(1)
graph = b.context.evaluated_depsgraph_get()
obs = b.data.objects
assert scene['PO20 apertures'] and scene.frame_end == 240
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


def check_joint(key):
    # Test the closed contact separately. A clear motion sweep alone
    # cannot distinguish a seated gasket from one floating in space.
    bead = obs['Door gasket '+key]
    land = obs['Body rebate '+key]
    target = BVHTree.FromObject(land,graph)
    n = len(bead.data.vertices)//6
    assert n>500 and len(land.data.vertices)==4*n
    contact = [target.find_nearest(bead.matrix_world @ v.co)[3]
               for v in bead.data.vertices[2*n:4*n]]
    assert max(contact)<.00004, (key,max(contact))
    assert land.parent is None and obs['Strike plate '+key].parent is None
    assert obs['Flush pull '+key].parent==obs['Release spindle '+key]
    assert obs['Latch cassette '+key].parent==obs['Lining '+key]
    pane = obs['Glass '+key]
    verts = [pane.matrix_world @ v.co for v in pane.data.vertices]
    span = max(p.y for p in verts)-min(p.y for p in verts)
    assert 1.62<span<1.68
    assert 1.26<max(p.z for p in verts)<1.28
    print(key,'seal samples',len(contact),'max stand-off mm',round(max(contact)*1000,5),
          'glazing span mm',round(span*1000,2),flush=True)
    screen = BVHTree.FromObject(obs['Windscreen'],graph)
    for y in (.30,.38,.46,.54,.62):
        points = []
        for edge in pane.data.edges:
            a,c = [verts[k] for k in edge.vertices]
            if (a.y>y)!=(c.y>y):
                points.append(a.lerp(c,(y-a.y)/(c.y-a.y)))
        gap = screen.find_nearest(max(points,key=lambda p:p.z))[3]
        assert .031 < gap < .043, (key,y,gap)
    for y in (.25,0,-.25,-.50):
        xs = []
        for edge in pane.data.edges:
            a,c = edge.vertices
            u,v = verts[a],verts[c]
            if (u.y>y)!=(v.y>y):
                xs.append(u.lerp(v,(y-u.y)/(v.y-u.y)))
        lo = min(xs,key=lambda p:p.z)
        height = lo.z+.025
        strip = BVHTree.FromObject(pane,graph)
        side = -1 if key=='L' else 1
        top = strip.ray_cast((side,y,height),(-side,0,0),.7)[0]
        rake = side*(lo.x-top.x)*1000
        print(key,'Y mm',y*1000,'first 25 mm inward',round(rake,2),flush=True)
        assert 7 < rake < 18
    if key=='L':
        # A ray at eye level must cross actual side glass along the beam.
        eye = obs['Pilot'].matrix_world.translation
        assert strip.ray_cast(eye,(-1,0,0),.55)[0] is not None


def clearance(targets,geo,mat):
    vertices,faces,names = geo
    tree = BVHTree.FromPolygons([mat @ p for p in vertices],faces)
    if scene.frame_current==42:
        side = -1 if mat.translation.x<0 else 1
        for x in (.72,1.10):
            pt,_,face,_ = tree.ray_cast((side*x,0,0),(0,0,1))
            assert pt and pt.z>1.57, (x,pt)
            print('open leaf at X',side*x,names[face],round(pt.z,3),'m above origin',flush=True)
    for target in targets:
        hits = target.overlap(tree)
        assert not hits, (scene.frame_current,{names[j] for _,j in hits})


fixed = BVHTree.FromObject(obs['Pressing Fixed'],graph)
corners = ['FL','FR','RL','RR']
doors, travel, guides, seat, unsealed = {}, {}, {}, {}, {}
inside = geometry(o for c in ('Pressure cell','Flight instruments')
                  for o in b.data.collections['20 | '+c].objects)
collision_check(fixed,inside)
interior = BVHTree.FromPolygons(*inside[:2])
for key in ('L','R'):
    leaf = obs['Leaf '+key]
    panel = obs['Pressing '+key]
    assert all(obs[n+' '+key].parent == leaf for n in (
        'Pressing','Glass','Door return','Window surround','Window seal','Door gasket'))
    for n in ('Window seal','Reveal lip'):
        splines = obs[n+' '+key].data.splines
        assert len(splines)==1 and splines[0].use_cyclic_u
    assert panel.data.has_custom_normals
    check_joint(key)
    assert len([o for o in leaf.users_collection[0].objects if o.name.startswith('Capstan ')])==2
    parts = [obs[x+' '+key] for x in ('Pawl','Release spindle')]
    links = {o for obj in parts for o in obj.children_recursive}
    # Static components on the roof and the actual moving trim are separate.
    rigid = set(leaf.children_recursive)-links
    doors[key] = (geometry(rigid,leaf),links,
                  min((p.co.copy() for p in panel.data.vertices),key=lambda p:p.z))
    # Furniture in the same moving assembly must not break through its
    # outer paint or the side glass. Allow contact at the fitted trim.
    outside = BVHTree.FromPolygons(*geometry([panel,obs['Glass '+key]])[:2])
    fixtures = [o for o in obs['Lining '+key].children_recursive
                if not o.name.startswith(('Release pocket','Flush pull','Grip edge'))]
    collision_check(outside,geometry(fixtures))
    travel[key] = []
    seat[key] = BVHTree.FromObject(obs['Body rebate '+key],graph)
    unsealed[key] = geometry(rigid-{obs['Door gasket '+key]},leaf)
    collision_check(interior,doors[key][0],leaf.matrix_world)
    rails = geometry(o for o in leaf.users_collection[0].objects
                     if o.name.startswith(('Roof motor','Drive ','Roof guide','Guide foot',
                                           'Roof bed','Roof spar','Roof bow','Header',
                                           'Strike','Slide liner','Roof bolt')))
    collision_check(fixed,rails)
    set_head = obs['Iris housing '+key].children_recursive
    optics = [o for o in set_head if o.type!='EMPTY']
    stator = [o for o in leaf.users_collection[0].objects
              if o.name.startswith(('Traction wheel','Roller index'))]
    set_rails = set(rails[2])
    statics = [obs[n+' '+key] for n in ('Aperture rail','Aperture welt')]
    collision_check(fixed,geometry(statics))
    collision_check(fixed,geometry([obs['Body rebate '+key]]))
    guides[key] = BVHTree.FromPolygons(*geometry(
        statics+optics+stator+[obs['Windscreen'],obs['Backlight']]+
        [o for o in leaf.users_collection[0].objects if o.name in set_rails])[:2])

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
collision_check(switches,geometry(obs['03 | Flight distribution'].children_recursive))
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

sweep = set()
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
        if frame >= 101 or frame <= 14:
            assert abs(angle) < .00001
        rigid, links, sill = doors[key]
        panel = obs['Pressing '+key]
        travel[key].append((panel.matrix_world @ sill).z)
        if frame == 44:
            assert abs(angle-radians(102))<.00001 and travel[key][-1]>1.82
        pawl = side*obs['Pawl '+key].rotation_euler.y
        handle = side*obs['Release spindle '+key].rotation_euler.z
        if angle>0:
            assert abs(pawl-radians(88))<1.e-5
        if frame==1 or frame>=107:
            assert abs(pawl)+abs(handle)<1.e-5
        for o in leaf.users_collection[0].objects:
            if o.name.startswith('Capstan '):
                assert abs(o.rotation_euler.y+side*angle*6.7)<.00002
        token = (key,round(angle,7),round(pawl,6),round(handle,6))
        if token not in sweep:
            sweep.add(token)
            targets = [fixed,guides[key],interior]
            if angle>0:
                targets.append(seat[key])
            else:
                collision_check(seat[key],unsealed[key],leaf.matrix_world)
            clearance(targets,rigid,leaf.matrix_world)
            moving = geometry(links)
            collision_check(fixed,moving)
            collision_check(guides[key],moving)
            collision_check(seat[key],moving)
            collision_check(interior,moving)
    if frame in (1,44,108,120,158,198,240):
        axes = [obs['Duct '+k].matrix_world.col[2].xyz for k in corners]
        assert all(v.z > .71 for v in axes)
        total = sum(axes,Vector())
        if frame==158:
            assert sum(v.x for v in axes[:2]) > 0 > sum(v.x for v in axes[2:])
            assert total.x>0 and obs['Yoke | roll'].rotation_euler.y>0
        else:
            assert abs(total.x)<.0001
        if frame in (1,44,108,240):
            assert abs(total.y)<.0001
        elif frame==198:
            assert total.y<0
        else:
            assert total.y>0

for key, points in travel.items():
    assert all(a<=c+.00001 for a,c in zip(points[:43],points[1:44]))
    assert all(a>=c-.00001 for a,c in zip(points[71:],points[72:]))
    print(key,'outer sill point at boarding',round(points[43],3))
exec(compile(Path(__file__).with_name('check_access.py').read_text(), 'check_access.py', 'exec'))
print('PASS',len(sweep),'distinct door poses, 240 frames,',240*len(aim),'clear sight rays')

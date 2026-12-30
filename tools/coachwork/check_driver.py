"""Run on a reopened PO22.blend. Sample the actual skinned mesh at 24 Hz."""
import sys
from collections import defaultdict
from math import degrees
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from iris_trial import EyeTrial
from landing import load_stops


scene = bpy.context.scene
objects = bpy.data.objects
assert scene.get('PO22') and scene.frame_end == 425 and scene.render.fps == 24
scene.frame_set(1)
deps = bpy.context.evaluated_depsgraph_get()
driver = objects['Driver | man_hood']
rig = objects['PersonRig | ADT']
pitch = objects['Yoke | pitch']
leaf = objects['Leaf L']
pad = objects['Boarding step L']
optic = objects['Iris optic L']
carriage = objects['Rail carriage']
rail = objects['Sill grip']
kit = objects['Chest rig']
gate = EyeTrial(-1,optic.matrix_world)
bones = rig.pose.bones
sides = (-1,'Left'), (1,'Right')
grips = {1 if o.location.x>0 else -1:o for o in pitch.children if o.name.startswith('Grip')}
assert len(bones) == 56 and len(grips) == 2
assert not bpy.data.libraries and all(i.packed_file or not i.filepath for i in bpy.data.images)
assert scene['Access L']=='GRANTED' and scene['Access R']=='IDLE'
assert len([o for o in scene.objects if o.name.startswith('Squab')]) == 2
assert 'Boot tray' in objects and 'Reference holdall' in objects
dominant = [driver.vertex_groups[max(v.groups,key=lambda g:g.weight).group].name
            for v in driver.data.vertices]
boots = {s:np.array([k in (s+'Foot',s+'Toes') for k in dominant]) for _,s in sides}


def transform(points,matrix):
    m = np.asarray(matrix)
    return points @ m[:3,:3].T + m[:3,3]


def geometry(ob):
    item = ob.evaluated_get(deps)
    mesh = item.to_mesh()
    v = np.empty((len(mesh.vertices),3),np.float32)
    mesh.vertices.foreach_get('co',v.ravel())
    mesh.calc_loop_triangles()
    tri = np.empty((len(mesh.loop_triangles),3),np.int32)
    mesh.loop_triangles.foreach_get('vertices',tri.ravel())
    item.to_mesh_clear()
    return transform(v,item.matrix_world),tri


class Part:
    """One index per rigid moving frame. Preserve the name behind every triangle."""
    def __init__(self, parent, parts):
        self.parent = parent
        self.names = []
        vertices, triangles = [], []
        for name,v,faces in parts:
            triangles.extend((faces+len(vertices)).tolist())
            vertices.extend(v.tolist())
            self.names.extend([name]*len(faces))
        self.lo,self.hi = np.min(vertices,axis=0),np.max(vertices,axis=0)
        if parent in (leaf,kit,carriage) or (parent and parent.name.startswith('Step ')):
            self.vertices = np.asarray(vertices)
            self.triangles = triangles
        self.tree = BVHTree.FromPolygons(vertices,triangles,all_triangles=True)

    def local(self, world):
        if self.parent is None:
            return world
        return transform(world,self.parent.matrix_world.inverted())

    def overlap(self, world, faces):
        v = self.local(world)
        if (v.min(axis=0)>self.hi).any() or (v.max(axis=0)<self.lo).any():
            return []
        body = BVHTree.FromPolygons(v.tolist(),faces,all_triangles=True)
        return self.tree.overlap(body)


def indices():
    parts = defaultdict(list)
    for o in scene.objects:
        if o.type not in {'MESH','CURVE','FONT'} or o == driver or o.hide_render:
            continue
        if any(c.hide_render or 'Dock' in c.name for c in o.users_collection):
            continue
        v,faces = geometry(o)
        if not len(faces):
            continue
        p = o
        while p and not p.animation_data:
            p = p.parent
        # Include the outboard thrusters in static dock checks.
        if p is not None:
            v = transform(v,p.matrix_world.inverted())
        parts[p].append((o.name.split('.')[0],v,faces))
    return {p:Part(p,items) for p,items in parts.items()}


def joint(name):
    return rig.matrix_world @ bones[name].head


def screen_points():
    for x in (-.152,0,.152):
        for z in (-.061,0,.061):
            yield 'Horizon', objects['01 | Horizon'].matrix_world @ Vector((x,-.02642,z))
    for x,z in [(0,0),(.046,0),(-.046,0),(0,.046),(0,-.046)]:
        yield 'Radar', objects['03 | Flight distribution'].matrix_world @ Vector((x,-.048,z+.056))
    for i,label in enumerate(('LINK','TRIM','MAIN','LIFT')):
        for x in (-.02,.017,.067):
            yield label, objects['03 | Flight distribution'].matrix_world @ Vector((x,-.02,-.029-i*.028))


def shadow(tree,start,end):
    ray = end-start
    return tree.ray_cast(start,ray.normalized(),ray.length)[0] is not None


def check_bay(key):
    # Duct and fork rotate about the same centre. The outermost vertex
    # bounds the whole assembly under any combination of the two angles.
    pivot = objects['Trunnion '+key]
    centre = pivot.matrix_world.translation
    assert (objects['Duct '+key].matrix_world.translation-centre).length < .00001
    radius = max(np.linalg.norm(geometry(o)[0]-np.asarray(centre),axis=1).max()
                 for o in pivot.children_recursive if o.type in {'MESH','CURVE'})
    liner = objects['Arch shield '+key]
    fixed = Part(None,[(o.name,*geometry(o)) for o in liner.children_recursive
                       if o.type in {'MESH','CURVE'}])
    _,_,index,distance = fixed.tree.find_nearest(centre)
    gap = distance-radius
    print(key,'bay to rotating envelope (mm)',round(float(gap)*1000,2),fixed.names[index],flush=True)
    assert gap>.015 and not shell.overlap(fixed.tree), key


shell = BVHTree.FromObject(objects['Pressing Fixed'],deps)
assert objects['Pressing Fixed'].matrix_world.is_identity
for station in ('FL','FR','RL','RR'):
    check_bay(station)
parts = indices()
print('Indexed triangles',sum(len(a.names) for a in parts.values()),flush=True)
hits, contacts, obscured = defaultdict(set),defaultdict(set),defaultdict(set)
pulses, reach, headroom, stand, dock, rise = [],[],[],[],[],[]
radius = .38763407  # CollisionPlayer
arc = abs(leaf.location.x)+np.linalg.norm(parts[leaf].vertices[:,[0,2]],axis=1).max()
seen = set()
sole = defaultdict(list)
flex = defaultdict(list)
heel = defaultdict(list)
screens = list(screen_points())
_,triangles = geometry(driver)
faces = triangles.tolist()
footing = [p for p in parts if p and p.name.startswith(('Step leveller L','Step link L'))]
assert len(footing) == 5
fixture_path = Path(bpy.data.filepath).parent / 'landings.json'
stops = load_stops(fixture_path,parts) if fixture_path.exists() else []
exterior = [parts[p] for p in parts if p is not None]
plant = []
braced = []
grasp = defaultdict(list)
pack_hits = defaultdict(set)
# Unyielding daypack envelope relative to the dressed upper chest.
pack = np.array([(x,y,z) for z in (-.26,.14) for y in (-.26,-.12)
                 for x in (-.16,.16)])
pack_faces = [[0,1,3],[0,3,2],[4,6,7],[4,7,5],[0,4,5],[0,5,1],
              [2,3,7],[2,7,6],[0,2,6],[0,6,4],[1,5,7],[1,7,3]]
fingers = {s:np.array([k.startswith(s) and k.endswith(('Intermediate','Proximal','Distal'))
                       for k in dominant]) for _,s in sides}
legs = np.array([k.endswith(('LowerLeg','UpperLeg')) for k in dominant])
chest = np.array([k in ('UpperChest','Chest') for k in dominant])

for f in range(1,scene.frame_end+1):
    scene.frame_set(f)
    world,_ = geometry(driver)
    skin = BVHTree.FromPolygons(world.tolist(),faces,all_triangles=True)
    soles = world[boots['Left'] | boots['Right']]
    if f<=61 or f>=368:
        plant.append(soles[:,2].min()+.30)
    for site in stops:
        site.sample(f,skin,soles,exterior)
    if 61<=f<=98 or 331<=f<=368:
        braced.append((joint('LeftHand')-rail.matrix_world @ Vector((-.089,-.116,.065))).length)
        assert abs(carriage.location.x+.866)<.0001
        palm = parts[carriage].local(world[fingers['Left']])
        grasp['Rail'].append(min(parts[carriage].tree.find_nearest(x)[3] for x in palm))
    if 60<=f<=126 or 300<=f<=369:
        # Do not let either knee cut through the ribcage while crouching.
        for i,j in skin.overlap(skin):
            if legs[faces[i][0]] and chest[faces[j][0]]:
                hits[dominant[faces[i][0]],dominant[faces[j][0]]].add(f)
    kit_v = transform(parts[kit].vertices, kit.matrix_world)
    pack_v = transform(pack, kit.matrix_world)
    eye = (joint('LeftEye')+joint('RightEye'))*.5
    if f <= 10:
        head = bones['Head']
        forward = head.matrix.to_quaternion() @ head.bone.matrix_local.to_quaternion().inverted()
        if f == 1:
            print('Starting eye',eye,flush=True)
        start = gate.origin+(eye-gate.origin).normalized()*.0035
        inv = leaf.matrix_world.inverted()
        clear = not (shadow(shell,start,eye) or shadow(parts[leaf].tree,inv @ start,inv @ eye))
        if gate.sample(1/24,eye,forward @ Vector((0,1,0)),parked=True,unobstructed=clear,allowed=True):
            pulses.append(f)
    if f in (1,425):
        stand.append(abs(joint('Hips').x)-arc-radius)
    assert abs(objects['Leaf R'].rotation_euler.y)<.00001
    if abs(leaf.rotation_euler.y)>.00001:
        assert abs(degrees(objects['Pawl L'].rotation_euler.y)+88)<.001
    if f in (1,185,240,425):
        assert abs(leaf.rotation_euler.y)+abs(objects['Pawl L'].rotation_euler.y)<.00001
    if 42<=f<=150 or 276<=f<=384:
        assert abs(degrees(leaf.rotation_euler.y)-102)<.001
    for p,a in parts.items():
        if p != kit:
            for i,_ in a.overlap(kit_v,parts[kit].triangles):
                hits[a.names[i],'pouch'].add(f)
            for i,_ in a.overlap(pack_v,pack_faces):
                pack_hits[a.names[i]].add(f)
        if p == leaf:
            bar_v = transform(parts[carriage].vertices,carriage.matrix_world)
            for i,_ in a.overlap(bar_v,parts[carriage].triangles):
                hits[a.names[i],'rail'].add(f)
        for i,j in a.overlap(world,faces):
            name = a.names[i]
            bone = dominant[faces[j][0]]
            # Separate eligible soft contacts from hard interference.
            soft = (name in {'Squab','Flute','Bolster','Side roll','Welt','Restraint'}
                    and bone in {'Hips','LeftUpperLeg','RightUpperLeg','Spine','Chest','UpperChest','Head'})
            rest = name in {'Pedal grip','Foot plate','Heel rest','Tread rib','Tread deck'}
            fit = (p == kit and name in ('Utility pouch','Chest webbing')
                   and bone in ('Chest','UpperChest','Spine'))
            allowed = soft or fit or (rest and bone.endswith(('Foot','Toes')))
            (contacts if allowed else hits)[name,bone].add(f)
    token = round(footing[0].rotation_euler.y,6)
    assert pad.matrix_world.col[2].z>.99999
    for p in footing:
        # The step geometry lives inside this box. It gives a conservative dock bound.
        a = parts[p]
        m = np.asarray(p.matrix_world)
        dock.append(m[2,3]+.30+np.minimum(a.lo*m[2,:3],a.hi*m[2,:3]).sum())
        if token not in seen:
            step = BVHTree.FromPolygons(transform(a.vertices,m).tolist(),a.triangles,all_triangles=True)
            assert not shell.overlap(step), (f,p.name)
    seen.add(token)
    if 61<=f<=92 or 341<=f<=368:
        z = pad.matrix_world.translation.z+.019
        rise.append(z+.30)
        heel['step'].append(world[boots['Left'],2].min()-z)
    for sign,side in sides:
        vs = world[boots[side]]
        # Height above the 336 mm threshold crown while the boot is in its lateral band.
        over = vs[(vs[:,0]>=-.770)&(vs[:,0]<=-.636)]
        if len(over):
            sole[side].append((over[:,2].min()-.336,f))
        if 142<=f<=284:
            target = grips[sign].matrix_world @ Vector((sign*.089,-.116,.065))
            palm = parts[pitch].local(world[fingers[side]])
            grasp[side].append(min(parts[pitch].tree.find_nearest(x)[3] for x in palm))
            reach.append((joint(side+'Hand')-target).length)
            elbow = joint(side+'LowerArm')
            flex[side].append(180-degrees((joint(side+'UpperArm')-elbow).angle(joint(side+'Hand')-elbow)))
            heel[side].append(vs[:,2].min()-.175)
    if 142<=f<=284:
        # Probe above the crown against static roof structure and the moving return.
        crown = world[world[:,2]>world[:,2].max()-.035]
        for part in (parts[None],parts[leaf]):
            for x in part.local(crown):
                _,_,i,d = part.tree.find_nearest(x,.15)
                if i is not None:
                    headroom.append((d,f,part.names[i]))
        inv = pitch.matrix_world.inverted()
        for name,pt in screens:
            if (shadow(parts[pitch].tree,inv @ eye,inv @ pt)
                    or shadow(skin,eye+(pt-eye).normalized()*.145,pt)):
                obscured[name].add(f)
    if f%50==0:
        print('Frame',f,'unexpected',list(hits)[:10],flush=True)


# Catch a fingertip cutting through a curved grip between successive keys.
# The held poses are rigid to the target. Sample each contact transition at 96 Hz.
between = 0
for begin,end in [(51,68),(94,113),(124,145),(281,302),(313,336),(362,375)]:
    for f in range(begin,end):
        for sub in (.25,.50,.75):
            scene.frame_set(f,subframe=sub)
            world,_ = geometry(driver)
            between += 1
            for pivot in (carriage,pitch):
                a = parts[pivot]
                for i,j in a.overlap(world,faces):
                    hits[a.names[i],dominant[faces[j][0]]].add(f+sub)
print('Additional rail and yoke transition poses',between,flush=True)


def bounds(values):
    return round(1000*float(min(values)),3),round(1000*float(max(values)),3)


for k,v in sole.items():
    print('Boot over sill (mm, frame)',k,round(min(v)[0]*1000,2),min(v)[1])
for k,v in flex.items():
    print('Elbow flexion (degrees)',k,round(min(v),2),round(max(v),2))
for k,v in heel.items():
    print('Sole to support (mm)',k,bounds(v))
for title,record in [('contact',contacts),('unexpected',hits),('obscured',obscured)]:
    for key,frames in record.items():
        print(title,key,'first / last / count',min(frames),max(frames),len(frames))
print('Crown sample to structure (m, frame, part)',min(headroom))
print('Waiting capsule beyond sweep (mm)',bounds(stand))
print('Read pulses',pulses,'maximum wrist error (mm)',bounds(reach)[1])
print('Rise (mm)',bounds(rise),'minimum step to deck bound (mm)',bounds(dock)[0])
print('Deck plant (mm)',bounds(plant),'rail wrist drift (mm)',bounds(braced))
for name,gaps in grasp.items():
    print(name,'nearest digit vertex to hardware (mm)',bounds(gaps))
print('Rigid pack contacts',[(name,min(s),max(s)) for name,s in pack_hits.items()])
for site in stops:
    site.report()
if not stops:
    print('Dock fixtures absent. No pier tests run.')
assert any(199 in s for s in pack_hits.values())
assert pulses == [8]
assert max(braced)<.0001 and max(map(abs,plant))<.002
assert all(max(g)<.004 for g in grasp.values())
assert not hits and not obscured
assert min(stand)>.05 and min(headroom)[0]>.010
assert any(name=='Squab' and 199 in frames for (name,_),frames in contacts.items())
assert all(max(map(abs,v))<.002 for v in heel.values())
assert max(reach)<.0001 and min(dock)>.012
assert max(rise)<.301 and min(rise)>.299
assert all(min(v)[0]>.010 for v in sole.values())
print('PO-22 fit passed on 425 integer frames')

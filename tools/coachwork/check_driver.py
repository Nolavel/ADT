"""Run on a reopened PO21.blend. Sample the actual skinned mesh at 24 Hz."""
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


scene = bpy.context.scene
objects = bpy.data.objects
assert scene.get('PO21') and scene.frame_end == 425 and scene.render.fps == 24
scene.frame_set(1)
deps = bpy.context.evaluated_depsgraph_get()
driver = objects['Driver | man_hood']
rig = objects['PersonRig | ADT']
pitch = objects['Yoke | pitch']
leaf = objects['Leaf L']
pad = objects['Boarding step L']
optic = objects['Iris optic L']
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
        if parent == leaf or (parent and parent.name.startswith('Step ')):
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
        if p is None:
            # Cull stationary trim outside the driver's side of the cabin.
            if v[:,0].min()>.20 or v[:,1].min()>1.25 or v[:,1].max()<-1.30:
                continue
        else:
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
    assert gap>.003 and not shell.overlap(fixed.tree), key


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
for f in range(1,scene.frame_end+1):
    scene.frame_set(f)
    world,_ = geometry(driver)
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
        for i,j in a.overlap(world,faces):
            name = a.names[i]
            bone = dominant[faces[j][0]]
            # Separate eligible soft contacts from hard interference.
            palm = 'Hand' in bone or bone.endswith(('Proximal','Intermediate','Distal','Metacarpal'))
            soft = (name in {'Squab','Flute','Bolster','Side roll','Welt','Restraint'}
                    and bone in {'Hips','LeftUpperLeg','RightUpperLeg','Spine','Chest','UpperChest','Head'})
            rest = name in {'Pedal grip','Foot plate','Heel rest','Tread rib','Tread deck'}
            allowed = (soft or (p == pitch and palm and 132<=f<=294)
                       or (rest and bone.endswith(('Foot','Toes'))))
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
        skin = BVHTree.FromPolygons(world.tolist(),faces,all_triangles=True)
        for name,pt in screens:
            if (shadow(parts[pitch].tree,inv @ eye,inv @ pt)
                    or shadow(skin,eye+(pt-eye).normalized()*.145,pt)):
                obscured[name].add(f)
    if f%50==0:
        print('Frame',f,'unexpected',list(hits)[:10],flush=True)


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
assert pulses == [8]
assert not hits and not obscured
assert min(stand)>.05 and min(headroom)[0]>.010
assert any(name=='Squab' and 199 in frames for (name,_),frames in contacts.items())
assert all(max(map(abs,v))<.002 for v in heel.values())
assert max(reach)<.0001 and min(dock)>.012
assert max(rise)<.301 and min(rise)>.299
assert all(min(v)[0]>.010 for v in sole.values())
print('PO-21 fit passed on 425 integer frames')

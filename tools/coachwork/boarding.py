"""PO-21 parked entry, dry steering and exit on the pier. No runtime callbacks."""
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
from driver_skin import build_driver
camera('Walkup',1,(-4.8,4.98,1.78),(-.456,0,.818),43)
camera('Storage',1,(-.24,.825,1.146),(.019,-.682,.392),36)
camera('Footing',44,(-2.97,1.531,.501),(-.861,-.012,.214),47)
camera('Bench',44,(-3.65,.38,1.09),(-.442,.012,.605),46)
camera('Hands',44,(-.096,-.178,1.063),(-.367,.32,.778),23)
camera('Inboard',199,(.396,.369,1.098),(-.385,-.094,.814),23)
lamp('Face key',(-.177,.396,1.111),(-.343,-.215,1.063),(.99,.785,.598),2.65,.41,.226)
lamp('Roof strip',(-.562,-.389,1.132),(-.382,-.178,.881),(.495,.74,.98),1.31,.16,.32)
lamp('Courtesy',(.03,-.613,1.065),(.04,-.71,.307),(1,.75,.453),4,.56,.26)
lamp('Ramp',(-2.664,.67,1.477),(-.875,.21,.521),(.883,.948,1),77,2.2,1.6)
sc['PO21'] = True


from driver_pose import Driver, track
sc.frame_end = 425
sc.timeline_markers.clear()
for f,title in [(1,'Read'),(42,'Door clear'),(61,'Tread'),(83,'Over sill'),(123,'Seated'),
                (150,'Grip'),(185,'Sealed'),(199,'Bank'),(218,'Counter'),
                (240,'Unlock inside'),(276,'Clear to leave'),(365,'Step down'),(425,'Latched')]:
    sc.timeline_markers.new(title, frame=f)


def parked_take():
    # Extend the full-open dwell, then release the latch again from inside.
    for obj in sc.objects:
        if not obj.animation_data or not obj.animation_data.action:
            continue
        if obj.name.startswith(('Trunnion ','Duct ','Impeller ')):
            # Keep all lift units at the on-pad attitude in this take.
            obj.animation_data_clear()
            continue
        if not obj.name.startswith(('Leaf ','Pawl ','Step link ','Step leveller ')):
            continue
        for curve in obj.animation_data.action.fcurves:
            keys = [(p.co.x if p.co.x<=42 else p.co.x+78, p.co.y)
                    for p in curve.keyframe_points if p.co.x<=107]
            curve.keyframe_points.clear()
            for f,y in keys+[(426-f,y) for f,y in reversed(keys)]:
                point = curve.keyframe_points.insert(f,y,options={'FAST'})
                point.handle_left_type = point.handle_right_type = 'AUTO_CLAMPED'
            curve.update()
    for curve in list(yoke.animation_data.action.fcurves):
        if curve.data_path == 'rotation_euler':
            yoke.animation_data.action.fcurves.remove(curve)
    pitch_axis.animation_data_clear()
    motion(yoke,1,[(1,0),(181,0),(199,14),(218,-10),(233,0),(425,0)])
    motion(pitch_axis,0,[(1,0),(181,0),(199,-5),(218,4),(233,0),(425,0)])


sc.frame_set(1)
parked_take()
rig, driver_mesh, relatives = build_driver(group('Driver'))
actor = Driver(rig,relatives)
sticks = {int(1 if o.location.x>0 else -1):o for o in pitch_axis.children if o.name.startswith('Grip')}
assert set(sticks) == {-1,1}
for f in range(1,sc.frame_end+1):
    t = min(f,150,426-f)
    if f > 314:
        # Spend longer finding the tread on exit, then step off smartly.
        t = track(f, [(300,126),(314,112),(333,96),(341,89),
                      (356,70),(368,61),(384,39),(409,14),(425,1)])[0]
    # Only the grip joints are animated here. Evaluating the two tiny
    # F-curves avoids updating the whole dock at every pose.
    origin = yoke.location.copy()
    origin.y = yoke.animation_data.action.fcurves.find('location',index=1).evaluate(f)
    transform = Matrix.Translation(origin)
    for ctrl,axis in ((yoke,'Y'),(pitch_axis,'X')):
        angle = ctrl.animation_data.action.fcurves.find('rotation_euler',index=int(axis=='Y')).evaluate(f)
        transform = transform @ Matrix.Rotation(angle,4,axis)
    anchors = {k:transform @ g.matrix_local for k,g in sticks.items()}
    offset = actor.pose(t,f,anchors)
    actor.bake(f,offset)
actor.finish()
print('IK limits (m)',actor.errors,flush=True)

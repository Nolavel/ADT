"""PO-22 parked entry, dry steering and exit on the pier. No runtime callbacks."""
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
from driver_skin import build_driver
camera('Walkup',1,(-4.8,4.98,1.78),(-.456,0,.818),43)
camera('Storage',1,(-.24,.825,1.146),(.019,-.682,.392),36)
camera('Footing',44,(-2.97,1.531,.501),(-.861,-.012,.214),47)
camera('Transfer',77,(-3.55,1.956,1.13),(-.961,-.023,.695),39)
camera('Support',69,(-1.685,.958,1.206),(-.91,.425,.812),44)
camera('Grip detail',211,(-.038,.002,1.031),(-.365,.227,.754),25.5)
camera('Bench',44,(-3.65,.38,1.09),(-.442,.012,.605),46)
camera('Hands',44,(-.096,-.178,1.063),(-.367,.32,.778),23)
camera('Inboard',199,(.396,.369,1.098),(-.385,-.094,.814),23)
lamp('Face key',(-.177,.396,1.111),(-.343,-.215,1.063),(.99,.785,.598),2.65,.41,.226)
lamp('Roof strip',(-.562,-.389,1.132),(-.382,-.178,.881),(.495,.74,.98),1.31,.16,.32)
lamp('Courtesy',(.03,-.613,1.065),(.04,-.71,.307),(1,.75,.453),4,.56,.26)
lamp('Ramp',(-2.664,.67,1.477),(-.875,.21,.521),(.883,.948,1),77,2.2,1.6)
lamp('Sill',(-1.34,.645,1.21),(-.86,.58,.738),(1,.684,.432),3.7,.308,.308)
lamp('Display fill',(-.122,.39,.939),(-.39,.203,.728),(.618,.795,1),1.52,.267,.267)
sc['PO22'] = True


from driver_pose import Driver, RAIL, track
sc.frame_end = 425
sc.timeline_markers.clear()
for f,title in [(1,'Read'),(42,'Door clear'),(61,'Tread and rail'),(83,'Over sill'),
                (98,'Unload rail'),(123,'Seated'),
                (150,'Grip'),(185,'Sealed'),(199,'Bank'),(218,'Counter'),
                (240,'Unlock inside'),(276,'Clear to leave'),(331,'Brace for exit'),(365,'Step down'),(425,'Latched')]:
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


def boarding_rail():
    # The outboard end clears the door trim only after the pawl has released.
    # A pair of nested rectangular tubes reacts the bending load into the dash.
    box('Slide bed',(-.620,.575,.803),(.184,.061,.069),enamel,.009)
    box('Slide web',(-.569,.584,.753),(.075,.074,.128),steel,.011)
    box('Slide boot',(-.703,.575,.803),(.024,.067,.071),black,.007)
    for dz in (-.025,.025):
        drum('Retainer',(-.695,.541,.803+dz),.004,.008,steel,None,Y,.001,6)
    sleeve = pivot('Rail carriage',RAIL.translation)
    box('Grab slide',(.080,.027,.003),(.174,.038,.041),steel,.005,sleeve)
    box('Grab key',(.078,.027,.024),(.149,.009,.003),copper,.001,sleeve)
    box('Grab elbow',(0,.019,.003),(.043,.057,.046),enamel,.010,sleeve)
    drum('Grab pin',(-.021,.023,.003),.011,.006,steel,sleeve,X,.002)
    drum('Grab socket',(-.024,.023,.003),.005,.003,black,sleeve,X,.0006,6)
    grab = pivot('Sill grip',zero,sleeve,RAIL.to_quaternion().to_euler())
    contoured_grip(grab,-1,True)
    for f,x in [(1,-.723),(39,-.723),(54,RAIL.translation.x),(112,RAIL.translation.x),
                (129,-.723),(296,-.723),(313,RAIL.translation.x),(372,RAIL.translation.x),
                (385,-.723),(425,-.723)]:
        sleeve.location.x = x
        sleeve.keyframe_insert(data_path='location',index=0,frame=f)


def field_kit():
    # Test accessory on the coat. Forward is +Y. No inventory dependency.
    kit = pivot('Chest rig',zero)
    kit.rotation_mode = 'QUATERNION'
    cloth = surface('Waxed tobacco canvas',(.204,.083,.036),.64,0,0,321)
    box('Chest webbing',(0,.145,.001),(.205,.027,.103),black,.011,kit)
    box('Utility pouch',(0,.179,.001),(.190,.060,.094),cloth,.014,kit)
    box('Storm flap',(0,.204,.026),(.194,.018,.053),cloth,.007,kit)
    for s in (-1,1):
        x = s*.062
        box('Web keeper',(x,.212,.005),(.027,.008,.090),rubber,.003,kit)
        box('Press buckle',(x,.217,-.008),(.033,.007,.026),steel,.003,kit)
        box('Web tongue',(x,.221,-.011),(.020,.003,.018),black,.001,kit)
        drum('Stud',(x,.216,.034),.005,.004,copper,kit,Y,.001)
    for i in range(3):
        box('Retrieval mark',(-.014+i*.014,.214,.023),(.008,.002,.014),paper,.0006,kit)
    return kit


sc.frame_set(1)
parked_take()
current = group('Entry aids')
boarding_rail()
kit = field_kit()
rig, driver_mesh, relatives = build_driver(group('Driver'))
actor = Driver(rig,relatives)
sticks = {int(1 if o.location.x>0 else -1):o for o in pitch_axis.children if o.name.startswith('Grip')}
assert set(sticks) == {-1,1}
for f in range(1,sc.frame_end+1):
    t = min(f,150,426-f)
    if 56 < f < 100:
        # Ease through peak knee flexion. Keep both plant events on the beat.
        t = track(f, [(51,51),(56,56),(61,61),(66,66),(76,73),(84,81),
                      (92,92),(100,100),(107,107)])[0]
    if f > 314:
        # Spend longer finding the tread on exit, then step off smartly.
        t = track(f, [(300,126),(314,112),(333,96),(341,89),
                      (350,76),(360,68),(368,61),(384,39),(409,14),(425,1)])[0]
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
    kit.location = actor.mount.translation
    q = actor.mount.to_quaternion()
    if q.dot(kit.rotation_quaternion)<0:
        q.negate()
    kit.rotation_quaternion = q
    kit.keyframe_insert(data_path='location',frame=f)
    kit.keyframe_insert(data_path='rotation_quaternion',frame=f)
actor.finish()
print('IK limits (m)',actor.errors,flush=True)
assert max(actor.errors.values())<.0001

"""Access regressions run after the flight checks on the reopened PO-20."""
from math import sin

exec(compile(Path(__file__).with_name('iris_trial.py').read_text(), 'iris_trial.py', 'exec'))

# HoverCar.RIDE_HEIGHT, CollisionPlayer and BodyMetrics. Feet are at deck Z.
DECK = -.420
RADIUS = .38763407
HEIGHT = 1.80


def check_eye(key,side):
    optic = obs['Iris optic '+key]
    station = obs['Eye station '+key]
    sight = station.matrix_world.col[2].xyz
    pupil = station.matrix_world.translation
    assert abs(pupil.z-(DECK+HEIGHT*.94)) < .00001
    delta = pupil-optic.matrix_world.translation
    # Start on the optical face. Check the metal and seals, not just the axis.
    origin = optic.matrix_world.translation + delta.normalized()*.0035
    assembly = obs['Leaf '+key].users_collection[0]
    parts = list(assembly.objects)+[obs['Pressing Fixed']]
    obstruct = BVHTree.FromPolygons(*geometry(parts)[:2])
    assert obstruct.ray_cast(origin,delta.normalized(),delta.length)[0] is None
    assert scene['Access '+key]=='GRANTED'
    def pulses(samples=24, at=pupil, look=sight, clear=True, parked=True, allowed=True):
        gate = EyeTrial(side,optic.matrix_world)
        return [f for f in range(1,samples+1) if gate.sample(
            1/24,at,look,parked=parked,unobstructed=clear,allowed=allowed)]
    assert pulses()==[8] and not pulses(7)
    assert not pulses(look=-sight) and not pulses(clear=False)
    assert not pulses(allowed=False) and not pulses(parked=False)
    assert not pulses(at=Vector((side*1.55,pupil.y,pupil.z)))
    assert not pulses(at=pupil+Vector((side*1,0,0)))
    assert not pulses(at=pupil+Vector((0,.46,0)))
    gate = EyeTrial(side,optic.matrix_world)
    hits = [f for f in range(1,24) if gate.sample(1/24,pupil,sight,
            parked=True,unobstructed=f!=6,allowed=True)]
    assert hits==[14]
    print(key,'scan at',round(delta.length,3),'m, eye height',round(pupil.z-DECK,3))


def check_entry(key,side):
    # Door and tread move while the player waits. The car is parked.
    # A radial bound contains every intermediate angle of the rigid door.
    scene.frame_set(1)
    leaf = obs['Leaf '+key]
    swept = geometry(leaf.children_recursive,leaf)[0]
    reach = abs(leaf.location.x)+max((p.x*p.x+p.z*p.z)**.5 for p in swept)
    assert reach+RADIUS<1.91
    pieces = leaf.users_collection[0].objects
    step = obs['Boarding step '+key]
    links = [o for o in pieces if o.name.startswith('Step link ')]
    assert len(links)==4
    movers = [o for arm in links for o in arm.children_recursive]
    assert len(set(movers))==len(movers)
    assert abs(step.matrix_world.translation.x)<.58
    worst = 1
    for frame in [1,13,*range(23,43),*range(72,92),101,107]:
        scene.frame_set(frame)
        if frame in (1,13,101,107):
            # A line down the keeper's exit slot must hit the closed finger.
            finger = BVHTree.FromPolygons(*geometry([obs['Pawl finger '+key]])[:2])
            hit = finger.ray_cast((side*.870,-.664,.73),(-side*.829,0,-.559),.030)[0]
            assert (hit is not None)==(frame==1 or frame==107)
        mat = step.matrix_world
        assert mat.col[2].z>.99999
        for arm in links:
            bearing = next(o for o in arm.children if o.name.startswith('Step journal'))
            rel = mat.inverted() @ bearing.matrix_world.translation
            assert abs(rel.z)<1e-5 and abs(abs(rel.x)-.048)<1e-5
        geo = geometry(movers)
        collision_check(fixed,geo)
        worst = min(worst,min(v.z-DECK for v in geo[0]))
        # Keep clear of the two engine wells and the player's waiting lane.
        assert all(abs(v.y)<.9 and abs(v.x)<1.91-RADIUS and v.z<.17 for v in geo[0])
        if frame==42:
            tread = BVHTree.FromPolygons(*geo[:2])
            top = tread.ray_cast((side*1.155,-.060,.4),(0,0,-1))[0]
            assert top and .40<top.z-DECK<.44
    assert worst>.16
    print(key,'max door X',round(reach,4),'m, minimum step to dock',round(worst,4),'m',
          'first rise',round(top.z-DECK,4),'m',flush=True)


# Clearance buck, not an animation or a skeleton solve. Independently move
# the head, torso and boots through a crouched entry to each front seat.
# Each station gives the unsigned positions of the head, shoulders and hips,
# then the turn in degrees. The head radius puts its crown at standing height.
path = [
 (1.92,-.43,1.272,  1.92,-.43,1.056, 1.92,-.43,.570, 90),
 (1.63,-.17,1.240,  1.65,-.17,1.04, 1.69,-.17,.57, 90),
 (1.37,-.06,1.240,  1.44,-.06,1.047, 1.58,-.06,.62, 82),
 (1.17,-.03,1.286,  1.25,-.04,1.08, 1.36,-.04,.68, 65),
 (.95,.003,1.253, 1.04,-.016,1.062, 1.135,-.03,.637, 39),
 (.78,.009,1.181, .81,.01,.983, .91,.002,.585, 12),
 (.64,.005,1.10, .666,.018,.924, .748,.022,.567, 4),
 (.515,-.023,1.064, .545,.004,.894, .573,.016,.563, 0),
 (.407,-.074,1.089, .425,-.029,.906, .441,.009,.547, 0),
 (.36,-.148,1.135, .366,-.064,.92, .365,-.011,.511, 0)]


def check_buck():
    scene.frame_set(44)
    body = [o for o in scene.objects if o.users_collection[0].name.startswith('20 | ')
            and not any(t in o.users_collection[0].name for t in ('Dock','Vector'))]
    vs,fs,names = geometry(body)
    tree = BVHTree.FromPolygons(vs,fs)
    for side in (-1,1):
        minima = {}

        def probe(tag,pt,r):
            _,_,index,d = tree.find_nearest(pt)
            assert d>r, (tag,pt,names[index],d-r)
            minima[tag] = min(minima.get(tag,10),d-r)

        for a,c in zip(path,path[1:]):
            for i in range(11):
                x,y,z,u,v,w,px,py,pz,yaw = [k+(l-k)*i/10 for k,l in zip(a,c)]
                shoulder = Vector((u*side,v,w))
                hip = Vector((px*side,py,pz))
                probe('head',Vector((x*side,y,z)),.108)
                for j in range(-3,4):
                    axis = Vector((cos(radians(yaw))*side,sin(radians(yaw)),0))*j/3
                    probe('shoulder',shoulder+axis*.178,.076)
                    probe('pelvis',hip+axis*.09,.077)
                    probe('chest',hip.lerp(shoulder,.64)+axis*.094,.092)
                    probe('belt',hip.lerp(shoulder,.29)+axis*.055,.093)
        for goal in (.27,.46):
            boot = [(1.92,-.43,-.365),(1.6,-.14,-.365),(1.49,-.08,.132),
                    (1.17,-.06,.053),(1.16,.204,.497),(1.031,.336,.496),
                    (.795,.353,.495),(.612,.369,.470),(goal,.420,.422),(goal,.445,.34),
                    (goal,.706,.342)]
            for a,c in zip(boot,boot[1:]):
                for i in range(21):
                    x,y,z = Vector(a).lerp(Vector(c),i/20)
                    for u in (-.079,0,.079):
                        probe('boot',Vector((x*side,y+u,z)),.050)
            # Seated mock-up only. Both 420 mm segments have the same
            # length, and the knees splay outward by 15 degrees.
            hip = Vector((side*goal,-.011,.511))
            ankle = Vector((side*goal,.753,.366))
            span = ankle-hip
            across = Vector((side*(1 if goal>.365 else -1),0,0))
            up = Vector((0,-span.z,span.y)).normalized()
            bend = up*cos(radians(15))+across*sin(radians(15))
            knee = hip.lerp(ankle,.5)+bend*(.42**2-.25*span.length_squared)**.5
            for a,c in ((hip,knee),(knee,ankle)):
                for j in range(25):
                    probe('leg',a.lerp(c,j/24),.063)
        print(side,'sampled gaps in mm',{k:round(v*1000,1) for k,v in minima.items()},flush=True)


for k,s in [('L',-1),('R',1)]:
    scene.frame_set(1)
    check_eye(k,s)
    check_entry(k,s)
check_buck()
scene.frame_set(1)

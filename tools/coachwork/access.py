"""PO-20 door optics, run in flight.py's build context. No account operations."""
from math import copysign
from mathutils import Matrix

exec(compile(Path(__file__).with_name('iris_trial.py').read_text(), 'iris_trial.py', 'exec'))



def iris_head(key,side):
    # The reader's back follows the stationary shoulder, behind the shut line.
    # Its optical axis points at a standing player outside the swept volume.
    shell = b.data.objects['Pressing Fixed'].data
    surface_tree = BVHTree.FromPolygons([v.co for v in shell.vertices],
                                       [tuple(p.vertices) for p in shell.polygons])
    p,n,_,_ = surface_tree.ray_cast((1.35*side,-.956,.919),(-side,0,0),.6)
    assert p and n.x*side > .55
    head = pivot('Iris housing '+key,p)
    across = V((0,0,1)).cross(n).normalized()
    up = n.cross(across)
    head.rotation_euler = Matrix((across,up,n)).transposed().to_euler()
    # A rolled trim edge and bonded foot, tapered into the quarter panel.
    def shell_ring(name,scale,profile,mat):
        vs,fs = [],[]
        count = 64
        for j,(t,h) in enumerate(profile):
            for i in range(count):
                a = i*tau/count
                x = .076*scale*t*copysign(abs(cos(a))**.57,cos(a))
                y = .026*scale*t*copysign(abs(sin(a))**.82,sin(a))
                anchor = p+across*x+up*y
                hit = surface_tree.ray_cast(anchor+n*.05,-n,.1)[0]
                assert hit is not None
                vs.append((x,y,h+(hit-anchor).dot(n)))
                if j:
                    k,l = count*j+i,count*j+(i+1)%count
                    fs.append((k-count,l-count,l,k))
        fs.append(tuple(range(len(vs)-count,len(vs))))
        d = b.data.meshes.new(name)
        d.from_pydata(vs,[],fs)
        skin(d,name,mat,zero,head,zero,0,True)

    shell_ring('Reader gasket',1,[(1,-.0015),(1,.001),(.97,.0025)],seal)
    shell_ring('Reader bezel',.968,[(1,.001),(1,.002),(.965,.005),(.935,.006)],steel)
    shell_ring('Reader enamel',.884,[(1,.004),(1,.0062),(.98,.007)],black)
    window = surface('Iris lens',(.009,.064,.061),.104,.5)
    glass_dot = surface('Iris glint',(.13,.51,.53),.1,.35,.52)
    at = V((side*1.92,-.43,1.8*.94+deck_z))
    local = V((0,0,.014))
    optic = pivot('Iris optic '+key,local,head)
    optic.rotation_euler = (head.rotation_euler.to_matrix().transposed() @ (at-p)-local).to_track_quat('Z','Y').to_euler()
    drum('Optic well',(0,0,.007),.021,.010,ink,head,zero,.002)
    turn('Recessed iris',[(.018,-.009),(.019,-.005),(.018,.002),(.016,.004),
                          (.014,.004),(.013,.001),(.013,-.009)],dark_chrome,optic,n=48)
    drum('Optical glass',zero,.013,.004,window,optic,zero,.0015)
    drum('Receiver',(0,0,.002),.008,.001,ink,optic)
    pipe('Focus ring',[arc(.010,.002)],.00055,glass_dot,optic)
    drum('Reflection',(-.003,.002,.0026),.0024,.0008,glass_dot,optic)
    for sign in (-1,1):
        drum('Bezel screw',(sign*.059,0,.007),.0028,.003,steel,head,zero,.0004,6)
        box('Index',(sign*.047,0,.007),(.001,.021,.001),copper,.0003,head)
    target = pivot('Eye station '+key,at)
    target.rotation_euler = (p-at).to_track_quat('Z','Y').to_euler()
    b.context.view_layer.update()
    # The default proof stages two arrivals to test both leaves in one take.
    # An explicit one-sided trial or refusal can be baked as a separate take.
    request = 'L' if driver_take else os.getenv('SCAN','LR')
    assert request in ('LR','L','R','DENY')
    present = key in request or request=='DENY'
    gate = EyeTrial(side,optic.matrix_world)
    delta = at-gate.origin
    clear = surface_tree.ray_cast(gate.origin,delta.normalized(),delta.length)[0] is None
    release = False
    for frame in range(1,9):
        release = gate.sample(1/sc.render.fps,at,target.matrix_world.col[2].xyz,
                              parked=True,unobstructed=clear and present,
                              allowed=request!='DENY')
        if release:
            break
    assert not present or (frame==8 and gate.answered)
    sc['Access '+key] = 'GRANTED' if release else 'DENIED' if present else 'IDLE'
    # Idle cyan, acquisition in amber, green on acceptance. A fixed frame
    # describes the trial result. No biometric data is stored.
    lamp_mat = surface('Reader status '+key,(.22,.78,.75),.3,.06,1.0)
    node = lamp_mat.node_tree.nodes['Principled BSDF']
    for frame,col,power in [(1,(.14,.62,.65),.6),(3,(1,.39,.046),2.5),
                             (7,(1,.39,.046),2.5),(8,(.18,.96,.39),2.6),
                             (17,(.18,.96,.39),2.6),(27,(.12,.52,.48),.4),
                             (107,(.12,.52,.48),.4),(110,(.14,.62,.65),.6)]:
        if not present:
            col,power = (.14,.62,.65),.6
        elif frame in (8,17) and not release:
            col = (1,.05,.016)
        for slot,val in [('Emission Color',(*col,1)),('Emission Strength',power)]:
            socket = node.inputs[slot]
            socket.default_value = val
            socket.keyframe_insert('default_value',frame=frame)
    for angle in [17,197]:
        pipe('Read arc',[arc(.0154,.004,rad(angle),rad(146),30)],.00074,lamp_mat,optic)
    label('IR',(side*.034,0,.0083),.013,paper,head,rot=zero)
    for i in (-1,0,1):
        box('Read slit',(-side*.034,.006*i,.008),(.012-.003*abs(i),.0023,.002),
            lamp_mat,.0008,head)
    return release


def boarding_step(key,side,release):
    # Two pairs of equal links keep the tread level throughout the stroke.
    # The knuckles are staggered along Y so the bars nest under the floor.
    # Clear the recessed PO-21 pan at stow and the dock at mid-travel.
    span, height, angle = (.302,.076,18.45) if driver_take else (.316,.114,25)
    stroke = [(1,180),(23,180),(42,angle),(72,angle),(91,180),(240,180)]
    if not release:
        stroke = [(1,180),(240,180)]
    for j in (-1,1):
        y = j*.302-.06
        # Transfer load to the belly instead of suspending a pad in space.
        box('Step crosshead',(side*.805,y,.162),(.263,.071,.053),black,.012)
        box('Step bearer',(side*.724,y,.210),(.085,.06,.076),steel,.009)
        for k in (-1,1):
            offset = .048*k
            pos = V((side*(.877+offset),y+k*.021,height))
            extension = .114-height
            box('Step cheek',pos+V((0,-k*.019,.024+extension/2)),
                (.047,.014,.08+extension),steel,.005)
            drum('Step pivot',pos,.018,.046,steel,None,Y,.002)
            pivot_name = 'Step link '+key
            arm = pivot(pivot_name,pos)
            motion(arm,1,[(f,side*a) for f,a in stroke])
            if driver_take:
                box('Tread spar',(side*span*.5,0,0),(span,.026,.046),steel,.007,arm)
                for face in (-1,1):
                    box('Spar flange',(side*span*.5,0,face*.02),
                        (span-.04,.034,.009),black,.003,arm)
                    box('Web relief',(side*span*.50,face*.013,0),
                        (span*.70,.003,.019),ink,.001,arm)
                    for mount in (.02,span-.02):
                        drum('Pivot cap',(side*mount,face*.015,0),.012,.005,
                             copper,arm,Y,.001,6)
            else:
                box('Flat link',(side*span*.5,0,0),(span,.018,.028),black,.005,arm)
            drum('Step journal',(side*span,0,0),.018,.044,steel,arm,Y,.002)
            if j==-1 and k==-1:
                axis = pivot('Step leveller '+key,(side*span,0,0),arm)
                motion(axis,1,[(f,-side*a) for f,a in stroke])
                pad = pivot('Boarding step '+key,(-side*offset,-pos.y-.06,0),axis)
            box('Tread bracket',(side*offset,.302*j,0),(.032,.013,.039),steel,.004,pad)
        # Pick up the inner bearing at the deck edge. The strap joins
        # the second ear between the two offset arm planes.
        box('Step strap',(0,.302*j,0),(.096,.014,.029),black,.003,pad)
        drum('Tread bush',(-side*j*.048,.263*j,0),.016,.023,steel,pad,Y,.002)
    box('Tread deck',(0,0,-.003),(.245,.532,.034),black,.012,pad)
    box('Step nosing',(side*.108,0,.008),(.025,.506,.018),steel,.005,pad)
    for i in range(7):
        box('Tread rib',((i-3)*.029-.008*side,0,.016),(.016,.476,.006),grip,.002,pad)
    for j in (-1,1):
        box('Step reflector',(side*.120,.173*j,.005),(.004,.081,.009),amber,.001,pad)

# rough volumes of the Glare: the five towers that get there, clouds right under one's feet, a house with a window in it between two of them.
# Towers stand where they stand in the game: X as there, Y is its -Z, 0 is the level of the decks (2697.5).
#   blender -b -P tools/street_kit/sketch_glare.py -- v=over|all|square|fly|night out=x.png s=32   (docs/glare_plan.md)
import os,sys,random,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import kit; from kit import *
arg=dict(a.split('=') for a in sys.argv[sys.argv.index('--')+1:]); PI=math.pi; v=arg['v']; NIGHT=v=='night'; begin((.02,.03,.06),.4); r=random.Random(3)
def plain(name,c,rough=.6,metal=0.0,emit=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=emit
    return m
WHITE=plain('white',(.80,.80,.79),.55); STONE=plain('stone',(.70,.69,.66),.7); GLASS=plain('glass',(.035,.06,.09),.12,.3); LIT=plain('lit',(1,.93,.80),.5,0,2.2 if NIGHT else .0); WATER=plain('water',(.02,.035,.045),.03); LEAF=plain('leaf',(.10,.17,.05),.8); BARK=plain('bark',(.10,.07,.05),.9); STEEL=plain('steel',(.55,.56,.57),.35,.8); SOIL=plain('soil',(.12,.09,.06),.9)
LM=(-2,-38); T1=(149,-110); T2=(25,-200); T3=(-170,-82); T4=(-136,79); T5=(2,142)
def shell(p,x0,y0,x1,y1,z0,z1,at=None,bay=5.0,floor=8.0,lit=.10):
    """dark inside, a white basket of piers and beams round it."""
    p.box(x0,y0,z0,x1,y1,z1,GLASS,at)
    n=max(1,round((x1-x0)/bay)); k=max(1,round((y1-y0)/bay)); f=max(1,round((z1-z0)/floor)); d=.9
    for i in range(n+1): x=x0+(x1-x0)*i/n; [p.box(x-.75,y-d*(s<0),z0,x+.75,y+d*(s>0),z1,WHITE,at) for y,s in ((y0,-1),(y1,1))]
    for i in range(k+1): y=y0+(y1-y0)*i/k; [p.box(x-d*(s<0),y-.75,z0,x+d*(s>0),y+.75,z1,WHITE,at) for x,s in ((x0,-1),(x1,1))]
    for j in range(f+1): z=z0+(z1-z0)*j/f; h=1.6 if 0<j<f else 1.0; p.box(x0-d-.08,y0-d-.08,z-h/2,x1+d+.08,y1+d+.08,z+h/2,WHITE,at)
    for j in range(f):
        for i in range(n):
            if r.random()<lit*(1.0 if NIGHT else .25): x=x0+(x1-x0)*i/n; z=z0+(z1-z0)*j/f; p.box(x+.8,y0-.05,z+1,x+(x1-x0)/n-.8,y1+.05,z+(z1-z0)/f-1,LIT,at)
def tower(c,w,top,along,first=70,every=112,wide=24,high=30,foot=-60):
    p=Part('tower'); h=w/2; at=place(*c); z=foot; ups=[]
    u=first
    while along and u+high<top-30: ups.append(u); u+=every
    for u in ups+[None]:
        shell(p,-h,-h,h,h,z,u if u is not None else top,at)
        if u is None: break
        for s in (-1,1):
            a,b=sorted((s*wide/2,s*h)); shell(p,*((-h,a,h,b) if along=='x' else (a,-h,b,h)),u,u+high,at,lit=.25)
        z=u+high
    p.done()
tower(LM,56,1132,None); tower(T1,40.6,419,'x'); tower(T2,40.6,417,'y',62); tower(T4,40.6,259,'x',58); tower(T5,40.6,168,'x',76)
p=Part('reef'); shell(p,-20,-20,20,20,-60,-24,place(*T3)); p.box(-5.7,-5.7,-24,5.7,5.7,94,WHITE,place(*T3)); p.box(-5.7,-5.7,-60,5.7,5.7,49,WHITE,place(-11,-457)); p.done()
# the crown: the way that stands there now, at 122 m, white and with a low wall
p=Part('crown'); n=96
for i in range(n):
    a,b=2*PI*i/n,2*PI*(i+1)/n; q=lambda R,t,z:(LM[0]+R*math.cos(t),LM[1]+R*math.sin(t),z)
    for R0,R1,z0,z1 in ((118,126,-1.2,0),(117.4,118,-1.2,1.0),(126,126.6,-1.2,1.0)): p.add([q(R0,a,z0),q(R1,a,z0),q(R1,b,z0),q(R0,b,z0),q(R0,a,z1),q(R1,a,z1),q(R1,b,z1),q(R0,b,z1)],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(2,3,7,6),(1,2,6,5),(3,0,4,7)],WHITE)
p.done()
# the house with a window: from corner to corner of the two southern towers. X along it, Y outwards.
mid=((T1[0]+T2[0])/2,(T1[1]+T2[1])/2); yaw=math.atan2(T1[1]-T2[1],T1[0]-T2[0]); H=place(*mid,0,yaw)   # +Y looks back at Maruyama
p=Part('house'); L=54; D=11
shell(p,-L,-D,L,D,24,44,H,6,5,.3); shell(p,-L,-D,-21,D,44,68,H,6,6,.3); shell(p,21,-D,L,D,44,68,H,6,6,.3); shell(p,-L,-D,L,D,68,86,H,6,6,.3); p.box(-L+1,-D+1,23.6,L-1,D-1,24.1,WHITE,H)
p.box(-20.5,-D+.5,44,20.5,D-.5,44.75,plain('moss',(.13,.19,.055),.95),H); p.box(-20.5,-2.4,44.3,20.5,.2,44.86,STONE,H); p.box(-12,-D+.5,44.3,-9.6,D-.5,44.86,STONE,H); p.done()
# the white square under it
p=Part('square'); p.box(-44,-26,-1.6,44,24,0,STONE,H)
for i in range(-10,11): p.box(i*4.2-.03,-26,-.01,i*4.2+.03,24,.012,WHITE,H)
p.box(-44,-26.5,-1.6,44,-26,.55,WHITE,H); p.box(4,-20,-.02,36,-2,.03,WATER,H)
for x0,y0,x1,y1 in ((3.4,-20.6,36.6,-20),(3.4,-2,36.6,-1.4),(3.4,-20,4,-2),(36,-20,36.6,-2)): p.box(x0,y0,0,x1,y1,.34,WHITE,H)
p.box(-24,-15,0,-14,-5,.5,WHITE,H); p.box(-23.4,-14.4,.4,-14.6,-5.6,.55,SOIL,H); p.box(-34,-22,0,-28,-21.2,.45,WHITE,H); p.box(-10,2,0,-2,2.8,.45,WHITE,H)
for s in (-1,1): # legs of the house: a lift and a stair in each
    x0,x1=sorted((s*47,s*58)); shell(p,x0,-9,x1,9,-60,24,H,5,8,.15)
p.done()
def tree(at,h,seed):
    q=random.Random(seed); p=Part('tree'); c=at.translation if hasattr(at,'translation') else at
    p.tube([(0,0,0),(.2,.1,h*.35),(-.1,.2,h*.55)],.17,BARK,at,8)
    for i in range(7): a=i*.9; p.tube([(0,.1,h*(.34+.03*i)),(math.cos(a)*h*.2,math.sin(a)*h*.2,h*.62),(math.cos(a)*h*.34,math.sin(a)*h*.34,h*.78)],.06,BARK,at,6)
    for i in range(520):
        a,b=q.uniform(0,2*PI),q.random(); R=h*.42*math.sqrt(q.random()); z=h*(.55+.42*b*(1-(R/(h*.5))**2)); s=.34*q.uniform(.6,1.3); M=at@place(math.cos(a)*R,math.sin(a)*R,z,q.uniform(0,6))@Matrix.Rotation(q.uniform(-1,1),4,'X'); p.add([M@Vector(c) for c in ((-s,-s,0),(s,-s,0),(s,s,.1),(-s,s,.1))],[(0,1,2,3)],LEAF)
    p.done()
tree(H@place(-19,-10,.5),8.5,1)
for i in range(6): tree(H@place(-16.5+i*6.6,(-6.4,5.2)[i%2],44.7),r.uniform(4,6.5),10+i)
# steps of terraces out of the cloud up the outer sides of both towers
def cascade(c,dx,dy,seed,n=6):
    q=random.Random(seed); p=Part('cascade'); g=Part('green')
    for i in range(n):
        out_=20.3+(n-i)*6.5; z=-44+i*15
        for j in range(-2,3):
            if q.random()<.12: continue
            o=out_+q.choice((-3,0,0,3)); a,b=j*8.2-4.0,j*8.2+4.0; zz=z+q.choice((-3.5,0,0,3.5))
            bx=(20,a,o,b) if dx else (a,20,b,o); at=place(*c)@Matrix.Rotation(0 if (dx>0 or dy>0) else PI,4,'Z'); shell(p,*bx[:2],*bx[2:],zz-14,zz,at,4,7,.3)
            e=(o-6,a+.6,o-.4,b-.6) if dx else (a+.6,o-6,b-.6,o-.4); p.box(e[0],e[1],zz+.5,e[2],e[3],zz+.7,STONE,at)
            if q.random()<.5: x,y=(e[0]+e[2])/2,(e[1]+e[3])/2; [g.ball(at@Vector((x+q.uniform(-2,2),y+q.uniform(-2,2),zz+1.2)),q.uniform(.6,1.2),LEAF) for _ in range(4)]
    p.done(); g.done()
cascade(T1,1,0,1); cascade(T2,0,-1,2); cascade(T2,-1,0,5,4); cascade(T4,-1,0,3,4); cascade(T5,1,0,4,4)
# clouds: one closed thing, thin at the edges
def clouds(size,cut,top,at=(0,0),hole=0):
    """a white floor of heaps, and a thin veil over it that takes the hard edge off where it meets a wall."""
    def heap(lift,veil):
        bpy.ops.mesh.primitive_grid_add(x_subdivisions=cut,y_subdivisions=cut,size=size,location=(at[0],at[1],top+lift)); o=bpy.context.object
        if hole:
            import bmesh; q=bmesh.new(); q.from_mesh(o.data); bmesh.ops.delete(q,geom=[f for f in q.faces if max(abs(f.calc_center_median().x),abs(f.calc_center_median().y))<hole],context='FACES'); q.to_mesh(o.data); q.free()
        for k,(kind,sc_,d,mid_) in enumerate((('CLOUDS',330,64,.5),('VORONOI',120,-34,.35),('VORONOI',46,-19,.35),('VORONOI',17,-8,.35))):
            if kind=='VORONOI' and sc_<size/cut*1.6: continue
            t=bpy.data.textures.new('c%d'%k,kind); t.noise_scale=sc_*(1 if kind=='CLOUDS' else 1)
            if kind=='CLOUDS': t.noise_depth=3
            else: t.distance_metric='DISTANCE_SQUARED'
            m=o.modifiers.new('d%d'%k,'DISPLACE'); m.texture=t; m.strength=d; m.mid_level=mid_; m.texture_coords='GLOBAL'; m.direction='Z'
        for f in o.data.polygons: f.use_smooth=True
        m=bpy.data.materials.new('cloud'); m.use_nodes=True; t=m.node_tree
        if veil:
            so=o.modifiers.new('s','SOLIDIFY'); so.thickness=lift+14; so.offset=-1; t.nodes.clear(); o_=t.nodes.new('ShaderNodeOutputMaterial'); vv=t.nodes.new('ShaderNodeVolumePrincipled'); vv.inputs['Density'].default_value=.05; vv.inputs['Anisotropy'].default_value=.4; vv.inputs['Color'].default_value=(.97,.97,.98,1); t.links.new(vv.outputs[0],o_.inputs['Volume'])
        else: b=t.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.90,.91,.93,1); b.inputs['Roughness'].default_value=1
        if NIGHT and not veil: # what burns down there, seen from above it is pretty
            g=t.nodes.new('ShaderNodeNewGeometry'); n_=t.nodes.new('ShaderNodeTexNoise'); n_.inputs['Scale'].default_value=.0085; n_.inputs['Detail'].default_value=3; t.links.new(g.outputs['Position'],n_.inputs['Vector']); r_=t.nodes.new('ShaderNodeMapRange'); r_.inputs[1].default_value=.52; r_.inputs[2].default_value=.72; t.links.new(n_.outputs['Fac'],r_.inputs[0])
            z=t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(g.outputs['Position'],z.inputs[0]); l_=t.nodes.new('ShaderNodeMapRange'); l_.inputs[1].default_value=-16; l_.inputs[2].default_value=-62; t.links.new(z.outputs[2],l_.inputs[0]); x_=t.nodes.new('ShaderNodeMath'); x_.operation='MULTIPLY'; t.links.new(r_.outputs[0],x_.inputs[0]); t.links.new(l_.outputs[0],x_.inputs[1]); y_=t.nodes.new('ShaderNodeMath'); y_.operation='MULTIPLY'; y_.inputs[1].default_value=1.0; t.links.new(x_.outputs[0],y_.inputs[0]); b.inputs['Emission Color'].default_value=(1,.30,.055,1); t.links.new(y_.outputs[0],b.inputs['Emission Strength'])
        o.data.materials.append(m)
    heap(0,False)
    if arg.get('veil','0')=='1': heap(5.0,True)
clouds(1300,460,-37,(40,-180)); clouds(16200,540,-39,(40,-180),630)
def men():
    for i,(x,y,a) in enumerate(((-27,-12,1.9),(-25.6,-11.2,1.7),(20,8,0),(-33,-24.6,3.1),(0,-24,3.2),(-12,12,1.2),(-30,2,.4))): 
        w=H@Vector((x,y,0)); person('walk',i*3+1,w.x,w.y,0,yaw+a)
def car(M):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/vehicles/blackrock.glb')); new=[o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.name.split('.')[0] in ('Cruise','Horizon'): bpy.data.objects.remove(o); continue
        if o.parent is None: o.matrix_world=M@o.matrix_world
        if o.type=='MESH': o.data.materials.clear(); o.data.materials.append(plain('coat',(.78,.80,.82),.25,.2))
sc=bpy.context.scene; w=sc.world; t=w.node_tree; b=t.nodes['Background']
def sky(elev,turn,power):
    s=t.nodes.new('ShaderNodeTexSky'); s.sky_type='NISHITA'; s.sun_elevation=math.radians(elev); s.sun_rotation=math.radians(turn); s.sun_disc=False; s.altitude=2700; s.dust_density=1.6; t.links.new(s.outputs[0],b.inputs[0]); b.inputs[1].default_value=power
def sun(elev,turn,e,c): # turn: from +Y clockwise, as the sky has it
    a=math.radians(turn); k=math.radians(elev); d=Vector((math.sin(a)*math.cos(k),math.cos(a)*math.cos(k),math.sin(k))); light('SUN',tuple(d*500),(0,0,0),e,c,.012)
if NIGHT:
    b.inputs[0].default_value=(.012,.020,.045,1); b.inputs[1].default_value=1.0; light('SUN',(-300,-100,300),(0,0,0),.35,(.55,.68,1),.02)
else: sky(10,205,.17); sun(10,205,7.0,(1,.66,.40))
V=dict(over=((380,-540,62),(38,-70,62),24),square=(tuple(H@Vector((-41,-21.5,1.75))),tuple(H@Vector((8,-17.5,6.0))),17),fly=(None,None,20),night=((350,-500,84),(46,-100,34),25),all=((-560,-470,150),(10,-10,95),23))
cam,look,lens=V[v]
if v=='square': men()
if v=='fly':
    # through the window of the house from the outside, towards Maruyama
    C=H@place(2.0,-22,57.6,PI+.16)@Matrix.Rotation(math.radians(24),4,'Y'); car(C); q=Part('trail'); [q.tube([tuple(C@Vector((sx,-1.9-k*0,.35))) if k==0 else tuple(H@Vector((2.0-sx*.9-.25*k-.03*k*k,-24-k*2.6,57.5+.12*k)))  for k in range(6)],.035,plain('tail%d'%(sx>0),(1,.45,.12),.5,0,9),None,6) for sx in (-1,1)]; q.done(); cam=tuple(H@Vector((-1.5,-34.5,60.6))); look=tuple(H@Vector((3.5,0,57.2)))
fog=dict(over=(.62,.60,.62),square=(.62,.60,.62),fly=(.62,.60,.62),all=(.62,.60,.62),night=(.05,.05,.08))[v]
sc.cycles.volume_bounces=4; sc.cycles.max_bounces=8
shoot(arg['out'],cam,look,lens,tuple(map(int,arg.get('size','960x540').split('x'))),int(arg.get('s',24)),fog=fog,near=500,far=9000,thick=.75,paint_size=int(arg.get('paint',0)),exposure=float(arg.get('e',0)),bloom=.35,clear=.9)

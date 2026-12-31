# the whole city as one figure, from the ice to the top, with the clouds taken away or left in.
# Real places and heights (data/world_data.tres). White grows out of the steel under it.
#   blender -b -P tools/street_kit/sketch_glare.py -- v=whole|near|under|arch clouds=0|1 ground=tools/street_kit/build/heights.f32 out=x.png s=32   (docs/glare_plan.md)
import os,sys,random,math,re; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); import kit; from kit import *
import numpy as np
arg=dict(a.split('=') for a in sys.argv[sys.argv.index('--')+1:]); PI=math.pi; v=arg['v']; CL=arg.get('clouds','0')=='1'; begin((.02,.03,.06),.4); r=random.Random(11); ROOT=os.path.join(HERE,'../..')
DECK=2697.5; FL=4.6; CENTRE=(-2.4,-37.6)
def plain(name,c,rough=.6,metal=0.0,emit=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=emit
    return m
WHITE=plain('white',(.80,.795,.78),.45); GLASS=plain('glass',(.05,.08,.105),.12,.25); ROCKY=plain('rocky',(.10,.11,.115),.95); ICE=plain('ice',(.42,.47,.50),.6)
def wall():
    """the walls there are now: raw below, painted by the works in the middle, with storeys in them."""
    m=bpy.data.materials.new('wall'); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']; g=t.nodes.new('ShaderNodeNewGeometry'); s=t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(g.outputs['Position'],s.inputs[0])
    c=t.nodes.new('ShaderNodeValToRGB'); d=t.nodes.new('ShaderNodeMath'); d.operation='DIVIDE'; d.inputs[1].default_value=4000; t.links.new(s.outputs[2],d.inputs[0]); t.links.new(d.outputs[0],c.inputs[0]); e=c.color_ramp.elements; e[0].position=0; e[0].color=(.060,.050,.042,1); e[1].position=.235; e[1].color=(.030,.026,.022,1)
    for p,k in ((.265,(.085,.10,.11,1)),(.60,(.19,.215,.23,1)),(.66,(.55,.56,.56,1))): q=e.new(p); q.color=k
    o=t.nodes.new('ShaderNodeObjectInfo'); h=t.nodes.new('ShaderNodeValToRGB'); h.color_ramp.interpolation='CONSTANT'; w=h.color_ramp.elements; w[0].color=(.75,.85,.88,1); w[1].position=.45; w[1].color=(.62,.80,.82,1); q=w.new(.7); q.color=(1.15,.72,.50,1); q=w.new(.85); q.color=(1.15,.95,.62,1); t.links.new(o.outputs['Random'],h.inputs[0])
    x=t.nodes.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; x.inputs[0].default_value=.8; t.links.new(c.outputs[0],x.inputs[1]); t.links.new(h.outputs[0],x.inputs[2])
    f=t.nodes.new('ShaderNodeMath'); f.operation='FRACT'; k=t.nodes.new('ShaderNodeMath'); k.operation='DIVIDE'; k.inputs[1].default_value=18.4; t.links.new(s.outputs[2],k.inputs[0]); t.links.new(k.outputs[0],f.inputs[0]); u=t.nodes.new('ShaderNodeMath'); u.operation='LESS_THAN'; u.inputs[1].default_value=.42; t.links.new(f.outputs[0],u.inputs[0]); y=t.nodes.new('ShaderNodeMixRGB'); y.blend_type='MULTIPLY'; t.links.new(u.outputs[0],y.inputs[0]); t.links.new(x.outputs[0],y.inputs[1]); y.inputs[2].default_value=(.45,.5,.55,1); t.links.new(y.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.8; return m
WALL=wall()
class Heap:
    def __init__(s,name): s.n,s.v,s.f,s.m,s.k,s.mats=name,[],[],[],0,[]
    def mi(s,m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def loop(s,low,high,m,caps=True):
        n=len(low); a=s.k; s.v+=[low,high]; s.k+=2*n; mi=s.mi(m); s.f+=[(a+i,a+(i+1)%n,a+n+(i+1)%n,a+n+i) for i in range(n)]; s.m+=[mi]*n
        if caps: s.f+=[tuple(range(a+n,a+2*n)),tuple(range(a+n-1,a-1,-1))]; s.m+=[mi]*2
    def loft(s,rows,mats,closed=True):
        """rows of points; mats says for every strip between neighbours what it is made of."""
        n=len(rows[0]); a=s.k
        for w in rows: s.v.append(np.asarray(w)); s.k+=n
        for j in range(len(rows)-1):
            for i in range(n if closed else n-1): k=(i+1)%n; s.f.append((a+j*n+i,a+j*n+k,a+(j+1)*n+k,a+(j+1)*n+i)); s.m.append(s.mi(mats[i%len(mats)]))
    def done(s):
        if not s.v: return
        me=bpy.data.meshes.new(s.n); me.from_pydata([tuple(p) for p in np.concatenate(s.v)],[],s.f); [me.materials.append(m) for m in s.mats]; me.polygons.foreach_set('material_index',s.m); o=bpy.data.objects.new(s.n,me); bpy.context.scene.collection.objects.link(o); return o
def box(h,c,wx,wy,z0,z1,m): p=np.array([(c[0]+x*wx/2,c[1]+y*wy/2) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))]); h.loop(np.column_stack([p,np.full(4,z0)]),np.column_stack([p,np.full(4,z1)]),m)
# --- what is there
T=[]
for b in open(os.path.join(ROOT,'data/world_data.tres')).read().split('[sub_resource')[1:]:
    i=re.search(r'\nid = "([^"]+)"',b); p=re.search(r'\nposition = Vector3\(([^)]+)\)',b); H=re.search(r'\nheight = ([\d.]+)',b); c=re.search(r'twr_(\d+)x(\d+)',b)
    if i and p and H and c: x,y,z=map(float,p[1].split(',')); T.append(dict(id=i[1],c=(x,-z),foot=y,h=float(H[1]),w=(float(c[1]),float(c[2]))))
CORE=[]
for q in T:
    q['d']=math.hypot(q['c'][0]-CENTRE[0],q['c'][1]-CENTRE[1]); spire=min(120,q['h']*.05) if q['h']>=2500 else 0; body=q['h']-spire; q['head']=q['foot']+body; q['core']=q['d']<720 and q['head']>1880; q['head']=min(q['head'],DECK-60) if q['core'] else q['head']; h=Heap(q['id']); z=q['foot']; wx,wy=q['w']
    a,b_=z+body*.55,z+body*.63; a,b_=min(a,q['head']-60),min(b_,q['head']-20); box(h,q['c'],wx,wy,z-60,a,WALL); box(h,q['c'],wx*.88,wy*.88,a,b_,WALL); box(h,q['c'],wx*.78,wy*.78,b_,q['head'],WALL); q['top_w']=wx*.78
    if not q['core'] and spire: box(h,q['c'],wx*.2,wy*.2,q['head'],q['head']+spire,WALL)
    h.done(); CORE+= [q] if q['core'] else []
# --- the white: one roof line over all of them, falling away from Maruyama
def line(d): return DECK-10+1170*math.exp(-(d/255)**1.05)
TH=np.linspace(0,2*PI,48,endpoint=False)
def ring(c,a,n,z,yaw=0.0):
    x=a*np.sign(np.cos(TH))*np.abs(np.cos(TH))**(2/n); y=a*np.sign(np.sin(TH))*np.abs(np.sin(TH))**(2/n); return np.column_stack([c[0]+x,c[1]+y,np.full(48,z)])
for q in CORE:
    top=max(line(q['d'])*1.0+r.uniform(-45,45),q['head']+60) if q['id']!='landmark' else 3950; q['top']=top; q['root']=min(q['head'],2560)-r.uniform(220,620); w=q['top_w']/2; z0=q['head']
    q['r']=lambda z,w=w,z0=z0,top=top:(w+.9)*(1-.56*max(0,min(1,(z-z0)/(top-z0)))**1.4); q['n']=lambda z,z0=z0,top=top:max(2.4,9-8.5*max(0,(z-z0)/(top-z0)))
    h=Heap('white'); N=int((top-z0)/FL)
    for j in range(N): z=z0+j*FL; a=q['r'](z); n=q['n'](z); h.loop(ring(q['c'],a+1.3,n,z-.9),ring(q['c'],a+1.3,n,z),WHITE); h.loop(ring(q['c'],a,n,z),ring(q['c'],a,n,z+FL-.9),GLASS,False)
    # ribs: thin where they start on the steel, strong where they leave it, thin again at the point
    zs=np.linspace(q['root'],top+(34 if top>2900 else 18),46)
    for k in range(8):
        a=PI/4*k+PI/8 if k%2 else PI/4*k+PI/8; rows=[]
        for z in zs:
            R=ring(q['c'],q['r'](max(z,z0)) if z>q['head'] or z>z0 else w,q['n'](max(z,z0)),z); i=int(round(a/(2*PI)*48))%48; p=R[i]; o=np.array([p[0]-q['c'][0],p[1]-q['c'][1]]); o/=np.linalg.norm(o)+1e-6; s_=np.array([-o[1],o[0]]); t=(z-q['root'])/(zs[-1]-q['root']); k_=.35+2.3*math.sin(PI*min(1,t*1.25+.04))**.8 if t<.77 else .35+1.3*(1-t)*2; wd=max(.3,k_*.62); p2=p[:2] if z<top else np.array(q['c'])+o*(q['r'](top)+3.0*(z-top)/(zs[-1]-top))
            rows.append([(p2[0]+s_[0]*wd-o[0],p2[1]+s_[1]*wd-o[1],z),(p2[0]+o[0]*(k_+.6),p2[1]+o[1]*(k_+.6),z),(p2[0]-s_[0]*wd-o[0],p2[1]-s_[1]*wd-o[1],z)])
        h.loft(rows,[WHITE])
    h.done()
# --- houses that lean from one tower to the next: no old head could carry a new tower alone, so they carry each other
E=[]; pairs=sorted((math.dist(a['c'],b['c']),i,j) for i,a in enumerate(CORE) for j,b in enumerate(CORE) if i<j)
def cross(a,b,c,d):
    f=lambda p,q,s:(q[0]-p[0])*(s[1]-p[1])-(q[1]-p[1])*(s[0]-p[0]); return f(a,b,c)*f(a,b,d)<-1 and f(c,d,a)*f(c,d,b)<-1
for L,i,j in pairs:
    if L>205: break
    a,b=CORE[i]['c'],CORE[j]['c']
    if any(cross(a,b,CORE[m]['c'],CORE[n]['c']) for m,n,_ in E if len({i,j,m,n})==4): continue
    if sum(1 for m,n,_ in E if i in(m,n))>=4 or sum(1 for m,n,_ in E if j in(m,n))>=4: continue
    E.append((i,j,L))
def arm(A,B,z,rise,size,seed):
    a,b=np.array(A['c']),np.array(B['c']); d=b-a; L=np.linalg.norm(d); d/=L; s_=np.array([-d[1],d[0]]); h=Heap('arm'); rows=[]; ra,rb=A['r'](z)*.8,B['r'](z)*.8; n=40
    for k in range(n+1):
        t=k/n; e=abs(2*t-1); p=a+d*(ra+(L-ra-rb)*t); zc=z+rise*(1-e**2.0); W=size*(.62+.75*e**3.2); H=size*(.52+1.05*e**3.4); q=[]
        for x,y in ((0,1),(.62,.93),(.95,.55),(1,.18),(.97,-.1),(.8,-.45),(.45,-.8),(0,-1-.35*e**3),(-.45,-.8),(-.8,-.45),(-.97,-.1),(-1,.18),(-.95,.55),(-.62,.93)): q.append((p[0]+s_[0]*x*W,p[1]+s_[1]*x*W,zc+y*H))
        rows.append(q)
    h.loft(rows,[WHITE,WHITE,GLASS,WHITE,GLASS,WHITE,WHITE,WHITE,WHITE,GLASS,WHITE,GLASS,WHITE,WHITE]); h.done()
for i,j,L in E:
    A,B=CORE[i],CORE[j]; low=min(A['top'],B['top']); q=random.Random(i*50+j); z=DECK+q.uniform(26,60); arm(A,B,z,L*q.uniform(.10,.2),q.uniform(11,15)*min(1.3,max(.45,(L-34)/95)),1)
    if low>DECK+250: arm(A,B,DECK+q.uniform(130,190),L*.12,8.5,2)
    if low>DECK+430: arm(A,B,DECK+q.uniform(290,330),L*.10,6.5,3)
def leg(A,B):
    # from the shoulder of a white tower down to the head of a steel one: that is what carries the edge
    a,b=np.array(A['c']),np.array(B['c']); d=b-a; L=np.linalg.norm(d); d/=L; s_=np.array([-d[1],d[0]]); z0=min(DECK+20,A['top']-30); z1=B['head']; rows=[]
    for k in range(37):
        t=k/36; p=a+d*(A['r'](z0)*.7+(L-A['r'](z0)*.7)*t); z=z1+(z0-z1)*(1-t)**2.1-6*t; W=3.0+6.0*(1-t)**2+3.5*max(0,t-.9)*10; H=3.6+8.5*(1-t)**2+3*max(0,t-.9)*10
        rows.append([(p[0]+s_[0]*x*W+d[0]*y*H*.7,p[1]+s_[1]*x*W+d[1]*y*H*.7,z+y*H*.7) for x,y in ((0,1),(.8,.35),(.8,-.35),(0,-1),(-.8,-.35),(-.8,.35))])
    h=Heap('leg'); h.loft(rows,[WHITE]); h.done()
LEGS=0
for A in CORE:
    out=sorted((math.dist(A['c'],B['c']),k) for k,B in enumerate(T) if not B['core'] and 1150<B['head']<2300 and B['d']>A['d']+30 and math.dist(A['c'],B['c'])<340)
    for L,k in out[:2]: leg(A,T[k]); LEGS+=1
print('LEGS',LEGS); print('CORE',len(CORE),'ARMS',len(E))
# --- the works of the Manifold breathe out up here: their stacks end in the cloud
for q in CORE[::3]:
    a=r.uniform(0,2*PI); c=(q['c'][0]+math.cos(a)*(q['top_w']/2+9),q['c'][1]+math.sin(a)*(q['top_w']/2+9)); h=Heap('stack'); prof=[(1500,3.2),(2400,3.4),(2600,4.2),(2650,6.5),(2672,10.5)]; h.loft([ring(c,R,2,z) for z,R in prof],[WHITE]); h.done()
# --- ground
import array
hp=os.path.join(ROOT,arg.get('ground','') or 'x')
if os.path.exists(hp):
    A=np.fromfile(hp,dtype=np.float32).reshape(701,701)[::3,::3]; A=np.where(A<48,-60,A); n=A.shape[0]; X=-1750+np.arange(n)*15.0; me=bpy.data.meshes.new('isle'); V_=[(X[i],-X[j],float(A[j,i])) for j in range(n) for i in range(n)]; me.from_pydata(V_,[],[(j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i) for j in range(n-1) for i in range(n-1)]); me.materials.append(ROCKY); bpy.context.scene.collection.objects.link(bpy.data.objects.new('isle',me))
bpy.ops.mesh.primitive_plane_add(size=60000,location=(0,0,45)); bpy.context.object.data.materials.append(ICE)
def sheet(z,col,cut=420,size=16000,amp=1.0,name='c',front=None):
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=cut,y_subdivisions=cut,size=size,location=(0,0,z)); o=bpy.context.object
    if front is not None:
        import bmesh; q=bmesh.new(); q.from_mesh(o.data); bmesh.ops.delete(q,geom=[f for f in q.faces if (lambda c:c.y*.86-c.x*.51<front+90*math.sin(c.x*.004+c.y*.003))(f.calc_center_median())],context='FACES'); q.to_mesh(o.data); q.free()
    for i,(kind,sc_,d,mid_) in enumerate((('CLOUDS',420,70*amp,.5),('VORONOI',170,-40*amp,.35),('VORONOI',70,-22*amp,.35))):
        t=bpy.data.textures.new(name+str(i),kind); t.noise_scale=sc_
        if kind=='CLOUDS': t.noise_depth=3
        else: t.distance_metric='DISTANCE_SQUARED'
        m=o.modifiers.new('d%d'%i,'DISPLACE'); m.texture=t; m.strength=d; m.mid_level=mid_; m.texture_coords='GLOBAL'; m.direction='Z'
    for f in o.data.polygons: f.use_smooth=True
    o.data.materials.append(plain(name,col,1.0))
CUT=-60 if v=='whole' else None
if CL: sheet(2655,(.90,.91,.93),620,9000,.9,'white_',CUT); sheet(1000,(.16,.12,.085),520,16000,1.2,'smog_',CUT)
def car(M):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT,'assets/vehicles/blackrock.glb')); coat=plain('coat',(.62,.40,.07),.25,.2)
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.name.split('.')[0] in ('Cruise','Horizon'): bpy.data.objects.remove(o); continue
        if o.parent is None: o.matrix_world=M@o.matrix_world
        if o.type=='MESH': o.data.materials.clear(); o.data.materials.append(coat)
    q=Part('trail'); [q.tube([tuple(M@Vector((s_,-1.9-k*2.4,.35-k*k*.02))) for k in range(8)],.05,plain('tail',(1,.45,.12),.5,0,9),None,6) for s_ in (-1,1)]; q.done()
if v=='arch': car(place(226,-524,2743.5,math.atan2(400,-190)-PI/2+.2)@Matrix.Rotation(math.radians(24),4,'Y'))
sc=bpy.context.scene; w=sc.world; t=w.node_tree; b=t.nodes['Background']; TURN,ELEV=dict(whole=(215,24),near=(215,15),under=(215,20),arch=(215,18))[v]
s=t.nodes.new('ShaderNodeTexSky'); s.sky_type='NISHITA'; s.sun_elevation=math.radians(ELEV); s.sun_rotation=math.radians(TURN); s.sun_disc=False; s.altitude=2000; s.dust_density=1.6; t.links.new(s.outputs[0],b.inputs[0]); b.inputs[1].default_value=.17
a,k=math.radians(TURN),math.radians(ELEV); d=Vector((math.sin(a)*math.cos(k),math.cos(a)*math.cos(k),math.sin(k))); light('SUN',tuple(d*500),(0,0,0),6.0,(1,.75,.52),.012)
V=dict(whole=((3300,-5600,3150),(20,-60,1960),36),near=((900,-1250,2860),(30,-120,2880),27),under=((560,-820,2240),(90,-170,2540),19),arch=((250,-560,2742),(60,-160,2800),18))
cam,look,lens=V[v]; sc.cycles.denoising_input_passes='RGB'; bpy.app.handlers.render_pre.append(lambda *a:setattr(sc.camera.data,'clip_end',60000.0))
shoot(arg['out'],cam,look,lens,tuple(map(int,arg.get('size','640x360').split('x'))),int(arg.get('s',12)),fog=(.60,.60,.60) if v!='under' else (.17,.18,.19),near=(500 if v=='under' else 900) if v!='whole' else 5200,far=9000 if v!='whole' else 16000,thick=.8,paint_size=0,exposure=float(arg.get('e',0)),bloom=.3,clear=.9)

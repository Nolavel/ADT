# the city as a forest: every tower goes through all three strata on its own and touches no other. In the Glare a few groups of them are
# bound by a deck that is a horseshoe from above. The clouds are whitish smog, one sees the city through them: sketch_smog.py lays it over afterwards.
# Real places (data/world_data.tres).
#   blender -b -P tools/street_kit/sketch_glare.py -- v=top|side|deck|fly|whole out=x.png s=32
import os,sys,random,math,re; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); import kit; from kit import *
import numpy as np, inspect
exec(compile(inspect.getsource(kit.shoot).replace('cy.transparent_max_bounces = 12','cy.transparent_max_bounces = 64').replace('c.clip_end = 6000','c.clip_end = 60000'),'shoot','exec'),kit.__dict__); shoot=kit.shoot
arg=dict(a.split('=') for a in sys.argv[sys.argv.index('--')+1:]); PI=math.pi; v=arg['v']; CL=arg.get('clouds','0')=='1'; begin((.02,.03,.06),.4); r=random.Random(11); ROOT=os.path.join(HERE,'../..')
DECK=2697.5; FL=4.6; CENTRE=(-2.4,-37.6)
def plain(name,c,rough=.6,metal=0.0,emit=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=emit
    return m
WHITE=plain('white',(.80,.795,.78),.45); GLASS=plain('glass',(.05,.08,.105),.12,.25); ROCKY=plain('rocky',(.10,.11,.115),.95); ICE=plain('ice',(.42,.47,.50),.6)
def wall(bands=True):
    """the walls there are now: raw below, painted by the works in the middle, with storeys in them."""
    m=bpy.data.materials.new('wall'); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']; g=t.nodes.new('ShaderNodeNewGeometry'); s=t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(g.outputs['Position'],s.inputs[0])
    c=t.nodes.new('ShaderNodeValToRGB'); d=t.nodes.new('ShaderNodeMath'); d.operation='DIVIDE'; d.inputs[1].default_value=4000; t.links.new(s.outputs[2],d.inputs[0]); t.links.new(d.outputs[0],c.inputs[0]); e=c.color_ramp.elements; e[0].position=0; e[0].color=(.060,.050,.042,1); e[1].position=.235; e[1].color=(.030,.026,.022,1)
    for p,k in ((.265,(.085,.10,.11,1)),(.605,(.19,.215,.23,1)),(.645,(.74,.74,.73,1))): q=e.new(p); q.color=k
    o=t.nodes.new('ShaderNodeObjectInfo'); h=t.nodes.new('ShaderNodeValToRGB'); h.color_ramp.interpolation='CONSTANT'; w=h.color_ramp.elements; w[0].color=(.75,.85,.88,1); w[1].position=.45; w[1].color=(.62,.80,.82,1); q=w.new(.7); q.color=(1.15,.72,.50,1); q=w.new(.85); q.color=(1.15,.95,.62,1); t.links.new(o.outputs['Random'],h.inputs[0])
    x=t.nodes.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; ff=t.nodes.new('ShaderNodeMapRange'); ff.inputs[1].default_value=2350; ff.inputs[2].default_value=2560; ff.inputs[3].default_value=.8; ff.inputs[4].default_value=.0; t.links.new(s.outputs[2],ff.inputs[0]); t.links.new(ff.outputs[0],x.inputs[0]); t.links.new(c.outputs[0],x.inputs[1]); t.links.new(h.outputs[0],x.inputs[2])
    f=t.nodes.new('ShaderNodeMath'); f.operation='FRACT'; k=t.nodes.new('ShaderNodeMath'); k.operation='DIVIDE'; k.inputs[1].default_value=18.4; t.links.new(s.outputs[2],k.inputs[0]); t.links.new(k.outputs[0],f.inputs[0]); u=t.nodes.new('ShaderNodeMath'); u.operation='LESS_THAN'; u.inputs[1].default_value=.42; t.links.new(f.outputs[0],u.inputs[0]); y=t.nodes.new('ShaderNodeMixRGB'); y.blend_type='MULTIPLY'; t.links.new(u.outputs[0],y.inputs[0]); t.links.new(x.outputs[0],y.inputs[1]); y.inputs[2].default_value=(.45,.5,.55,1); t.links.new((y if bands else x).outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.8; return m
WALL=wall(); PIER=wall(False)
# neon of the Manifold: signs and lit floors, seen through the haze
def neon():
    t=WALL.node_tree; b=t.nodes['Principled BSDF']; g=t.nodes.new('ShaderNodeNewGeometry'); d=t.nodes.new('ShaderNodeVectorMath'); d.operation='DIVIDE'; d.inputs[1].default_value=(13,13,18.4); t.links.new(g.outputs['Position'],d.inputs[0]); q=t.nodes.new('ShaderNodeVectorMath'); q.operation='FLOOR'; t.links.new(d.outputs[0],q.inputs[0]); n=t.nodes.new('ShaderNodeTexWhiteNoise'); n.noise_dimensions='3D'; t.links.new(q.outputs[0],n.inputs[0]); m=t.nodes.new('ShaderNodeMapRange'); m.inputs[1].default_value=.90; m.inputs[2].default_value=1.0; t.links.new(n.outputs['Value'],m.inputs[0])
    s=t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(g.outputs['Position'],s.inputs[0]); c=t.nodes.new('ShaderNodeValToRGB'); e=c.color_ramp.elements; e[0].position=.0; e[0].color=(1,.35,.06,1); e[1].position=.24; e[1].color=(1,.35,.06,1); f=t.nodes.new('ShaderNodeMath'); f.operation='DIVIDE'; f.inputs[1].default_value=4000; t.links.new(s.outputs[2],f.inputs[0]); t.links.new(f.outputs[0],c.inputs[0])
    for p,k in ((.27,(.75,.12,.9,1)),(.58,(.75,.12,.9,1)),(.63,(1,.95,.85,1))): w=e.new(p); w.color=k
    a=t.nodes.new('ShaderNodeMath'); a.operation='MULTIPLY'; a.inputs[1].default_value=float(arg.get('neon','.9')); t.links.new(m.outputs[0],a.inputs[0]); t.links.new(c.outputs[0],b.inputs['Emission Color']); t.links.new(a.outputs[0],b.inputs['Emission Strength'])
neon()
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
# --- the horseshoes: groups of towers that stand on an arc as it is. centre, radius, from, span, height over the decks
SHOES=[dict(c=(-2,-38),R=171,a=-.55-4.55,s=4.55,z=0,ids='cty_001 cty_002 cty_003 cty_004 cty_005'.split(),w=30),
 dict(c=(371,-388),R=96,a=4.59,s=4.15,z=44,ids='cty_035 cty_149 cty_034 cty_016'.split(),w=25),
 dict(c=(637,-197),R=117,a=1.62,s=3.32,z=-6,ids='cty_166 cty_032 cty_033 cty_260'.split(),w=25),
 dict(c=(-400,-350),R=145,a=1.66,s=3.32,z=96,ids='cty_022 cty_133 cty_160 cty_036'.split(),w=28),
 dict(c=(-4,478),R=146,a=5.45,s=3.01,z=30,ids='cty_029 cty_041 cty_110 cty_176'.split(),w=27)]
# --- the towers
T=[]
for b in open(os.path.join(ROOT,'data/world_data.tres')).read().split('[sub_resource')[1:]:
    i=re.search(r'\nid = "([^"]+)"',b); p=re.search(r'\nposition = Vector3\(([^)]+)\)',b); H=re.search(r'\nheight = ([\d.]+)',b); c=re.search(r'twr_(\d+)x(\d+)',b)
    if i and p and H and c: x,y,z=map(float,p[1].split(',')); T.append(dict(id=i[1],c=(x,-z),foot=y,top=y+float(H[1]),w=float(c[1])))
TH=np.linspace(0,2*PI,40,endpoint=False)
def ring(c,a,n,z): x=a*np.sign(np.cos(TH))*np.abs(np.cos(TH))**(2/n); y=a*np.sign(np.sin(TH))*np.abs(np.sin(TH))**(2/n); return np.column_stack([c[0]+x,c[1]+y,np.full(40,z)])
RAISED=0
for q in T:
    q['d']=math.hypot(q['c'][0]+2.4,q['c'][1]+37.6); q['shoe']=next((s for s in SHOES if q['id'] in s['ids']),None); rr=random.Random(q['id'])
    def on_arc(s): t=(math.atan2(q['c'][1]-s['c'][1],q['c'][0]-s['c'][0])-s['a']+.3)%(2*PI); return abs(math.dist(q['c'],s['c'])-s['R'])<62 and t<s['s']+.6
    if not q['shoe'] and any(on_arc(s) for s in SHOES): print('IN THE WAY',q['id'],round(q['top']-DECK)); q['top']=min(q['top'],DECK-90) if any(on_arc(s) and abs(math.dist(q['c'],s['c'])-s['R'])<46 for s in SHOES) else q['top']
    elif q['id']!='landmark' and (q['shoe'] or (q['d']<760 and q['top']>1700) or (q['d']>=760 and rr.random()<.34)):
        want=DECK+ (120 if q['shoe'] else 40)+rr.choice((30,90,170,260,360,470))*rr.uniform(.8,1.1)*max(.55,1.15-q['d']/1100)
        if want>q['top']: q['top']=want; RAISED+=1
    q['n']=rr.choice((14,14,14,2,3.2,5)); H=q['top']-q['foot']; f=[0,rr.uniform(.24,.32),rr.uniform(.46,.54),rr.uniform(.66,.72),rr.uniform(.84,.88),rr.uniform(.945,.965),1]; k=[1.06,1.02,.98,.92,.82,.60]; z=[q['foot']+H*t for t in f]
    if q['shoe']: # it steps back where the deck goes round it
        zd=DECK+q['shoe']['z']; j=min(range(1,6),key=lambda j:abs(z[j]-zd)); z[j]=zd-4; z=sorted(z)
    q['z']=z; w=q['w']/2; near=q['top']>2300; h=Heap(q['id'])
    for j in range(6):
        a=w*k[j]; lo,hi=z[j],z[j+1]
        if hi-lo<4: continue
        if hi>2520 and near: # white: floors and glass, one by one
            mid=max(lo,2520); 
            if mid>lo: h.loop(ring(q['c'],a,q['n'],lo),ring(q['c'],a,q['n'],mid),WALL)
            N=max(1,int((hi-mid)/9.2))
            for i in range(N): u=mid+(hi-mid)*i/N; v_=mid+(hi-mid)*(i+1)/N; h.loop(ring(q['c'],a-.6,q['n'],u),ring(q['c'],a-.6,q['n'],v_-1.6),GLASS,False); h.loop(ring(q['c'],a+.5,q['n'],v_-1.6),ring(q['c'],a+.5,q['n'],v_),WHITE)
        else: h.loop(ring(q['c'],a,q['n'],lo),ring(q['c'],a,q['n'],hi),WALL)
        for i in range(0,40,2 if near and hi>2300 else 4): # piers all the way up, that is what makes it stand
            p0=ring(q['c'],a,q['n'],0)[i][:2]; o=p0-np.array(q['c']); o=o/np.linalg.norm(o); t_=np.array([-o[1],o[0]]); ww=1.0 if i%8 else 2.1; P=np.array([p0-t_*ww-o*.8,p0+t_*ww-o*.8,p0+t_*ww+o*1.7,p0-t_*ww+o*1.7]); h.loop(np.column_stack([P,np.full(4,lo)]),np.column_stack([P,np.full(4,hi+5)]),PIER)
        h.loop(ring(q['c'],a+4.2,q['n'],hi-2.4),ring(q['c'],a+4.2,q['n'],hi),PIER) # a terrace round it at every step
        h.loop(ring(q['c'],a+4.2,q['n'],hi),ring(q['c'],a+4.2,q['n'],hi+1.1),PIER,False)
    if near:
        for j in (3,4,5):
            a=w*k[j-1]*.80; hi=z[j]
            for x,y in ((1,1),(1,-1),(-1,1),(-1,-1)):
                if q['n']<4: x,y=x*.75,y*.75
                c_=(q['c'][0]+x*a,q['c'][1]+y*a); t_=rr.uniform(16,34)*(1.5 if j==3 else 1); h.loop(ring(c_,4.3,6,hi-26),ring(c_,4.3,6,hi+t_),PIER); h.loop(ring(c_,3.0,6,hi+t_),ring(c_,.5,6,hi+t_*1.7),PIER)
    top=z[-1]; h.loop(ring(q['c'],w*.36,q['n'],top),ring(q['c'],w*.33,q['n'],top+15),PIER); top+=15; h.loop(ring(q['c'],w*.20,4,top),ring(q['c'],w*.14,4,top+H*.022),PIER); h.loop(ring(q['c'],1.1,4,top),ring(q['c'],.35,4,top+H*.045),PIER); h.done()
BY={q['id']:q for q in T}
print('RAISED',RAISED,'IN THE GLARE',sum(1 for q in T if q['top']>DECK))
# --- the decks
def shoe(s):
    cx,cy=s['c']; z=DECK+s['z']; over=26/s['R']; a0,a1=s['a']-over,s['a']+s['s']+over; n=150; rows=[]; low=[]; an=[(math.atan2(BY[i]['c'][1]-cy,BY[i]['c'][0]-cx),math.dist(BY[i]['c'],s['c'])) for i in s['ids']]
    for k in range(n+1):
        t=k/n; a=a0+(a1-a0)*t; W=s['w']/2; R=s['R']
        for b,rb in an: g=math.exp(-(((a-b+PI)%(2*PI)-PI)*s['R']/27)**2); W+=20*g; R+=(rb-s['R'])*g
        e=min(t,1-t)*(a1-a0)*s['R']/46; tip=min(1,max(.02,e))**.5; W*=tip; H=3.5+9.5*tip; q=[]
        for x,y in ((-1,1.0),(-.985,1.0),(-.985,0),(-.17,0),(.17,0),(.985,0),(.985,1.0),(1,1.0),(1,-1.6),(.93,-3.0),(.93,-6.2),(.86,-7.2),(.45,-H),(-.45,-H),(-.86,-7.2),(-.93,-6.2),(-.93,-3.0),(-1,-1.6)):
            if y<-2: y=y*tip if y>-7.5 else -7.2*tip-(H-7.2)*(1 if abs(x)<.5 else 0)
            q.append((cx+(R+x*W)*math.cos(a),cy+(R+x*W)*math.sin(a),z+y))
        rows.append(q)
    L=Part('lamps'); m=int((a1-a0)*s['R']/22)
    for k in range(2,m-1): # lamps along both edges, seats between them
        i=int(k/m*n); r_=rows[i]
        for e_,o_ in ((3,5),(6,4)):
            a_=np.array(r_[e_]); b_=np.array(r_[o_]); d_=(b_-a_)/np.linalg.norm(b_-a_); p_=a_+d_*1.2; L.tube([tuple(p_),tuple(p_+np.array([0,0,5.2])),tuple(p_+d_*1.7+np.array([0,0,5.6]))],.11,STEEL,None,6); q_=p_+d_*1.7+np.array([0,0,5.45]); L.box(q_[0]-.35,q_[1]-.35,q_[2]-.08,q_[0]+.35,q_[1]+.35,q_[2]+.08,LAMP)
            if k%2: w_=p_+d_*1.6; L.box(-1.6,-.35,0,1.6,.35,.48,WHITE,place(w_[0],w_[1],w_[2],math.atan2(d_[1],d_[0])+PI/2))
    L.done()
    for b,rb in an: # where it passes a tower: a glazed porch round its door
        for sg in (-1,1):
            a=b+sg*(33/s['R']); P=place(cx+s['R']*math.cos(a),cy+s['R']*math.sin(a),z,a); G=Part('porch'); G.box(-5,-3.2,0,5,3.2,.25,WHITE,P); G.box(-4.6,-2.8,.25,4.6,2.8,3.7,GLASS,P); G.box(-6,-4.2,3.7,6,4.2,4.15,WHITE,P); [G.box(x-.12,y-.12,0,x+.12,y+.12,3.7,WHITE,P) for x in (-5.5,0,5.5) for y in (-3.8,3.8)]; G.done()
    J=Heap('joints')
    for k in range(4,n-3,2):
        r_=rows[k]; r2=rows[k+1]
        for e_,o_ in ((3,4),(5,6)): a_,b_=np.array(r_[e_]),np.array(r_[o_]); f_=(np.array(r2[e_])-a_); f_/=np.linalg.norm(f_)+1e-9; up=np.array([0,0,.02]); J.v.append(np.array([a_+up,b_+up,b_+f_*.14+up,a_+f_*.14+up])); J.f.append((J.k,J.k+1,J.k+2,J.k+3)); J.m.append(J.mi(STEEL)); J.k+=4
    J.done(); h=Heap('shoe'); h.loft(rows,[WHITE,WHITE,STONE,GLASS,STONE,WHITE,WHITE,WHITE,WHITE,GLASS,WHITE,WHITE,WHITE,WHITE,WHITE,GLASS,WHITE,WHITE]); h.done()
STONE=plain('stone',(.60,.595,.58),.7); STEEL=plain('steel',(.10,.11,.12),.4,.6); LAMP=plain('lamp',(1,.86,.62),.5,0,3.0)
for s in SHOES: shoe(s)
# --- ground
hp=os.path.join(ROOT,arg.get('ground','') or 'x')
if os.path.exists(hp):
    A=np.fromfile(hp,dtype=np.float32).reshape(701,701)[::3,::3]; A=np.where(A<48,-60,A); n=A.shape[0]; X=-1750+np.arange(n)*15.0; me=bpy.data.meshes.new('isle'); V_=[(X[i],-X[j],float(A[j,i])) for j in range(n) for i in range(n)]; me.from_pydata(V_,[],[(j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i) for j in range(n-1) for i in range(n-1)]); me.materials.append(ROCKY); bpy.context.scene.collection.objects.link(bpy.data.objects.new('isle',me))
bpy.ops.mesh.primitive_plane_add(size=60000,location=(0,0,45)); bpy.context.object.data.materials.append(ICE)
def car(M):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT,'assets/vehicles/blackrock.glb')); coat=plain('coat',(.62,.40,.07),.25,.2)
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.name.split('.')[0] in ('Cruise','Horizon'): bpy.data.objects.remove(o); continue
        if o.parent is None: o.matrix_world=M@o.matrix_world
        if o.type=='MESH': o.data.materials.clear(); o.data.materials.append(coat)
    q=Part('trail'); [q.tube([tuple(M@Vector((s_,-1.9-k*2.4,.35-k*k*.02))) for k in range(8)],.05,plain('tail',(1,.45,.12),.5,0,9),None,6) for s_ in (-1,1)]; q.done()
if v=='fly': car(place(262,-430,2769,math.atan2(38,90)-PI/2+.15)@Matrix.Rotation(math.radians(-24),4,'Y'))
if v=='deck':
    s=SHOES[0]
    for i,(da,R,y) in enumerate(((.05,166,1.2),(.062,167.4,1.3),(.12,176,-1.7),(.20,163,1.4),(.34,174,-1.6),(.36,175.3,-1.6),(.27,181,3.1),(.5,168,1.5),(.09,184,3.0))): a=3.70+da; person('walk',i*3+1,s['c'][0]+R*math.cos(a),s['c'][1]+R*math.sin(a),DECK+s['z'],a+(PI if y>0 else 0))
sc=bpy.context.scene; w=sc.world; t=w.node_tree; b=t.nodes['Background']; TURN,ELEV=dict(whole=(215,24),top=(215,30),side=(222,17),deck=(228,24),fly=(215,22))[v]
s=t.nodes.new('ShaderNodeTexSky'); s.sky_type='NISHITA'; s.sun_elevation=math.radians(ELEV); s.sun_rotation=math.radians(TURN); s.sun_disc=False; s.altitude=2000; s.dust_density=1.6; t.links.new(s.outputs[0],b.inputs[0]); b.inputs[1].default_value=.17
a,k=math.radians(TURN),math.radians(ELEV); d=Vector((math.sin(a)*math.cos(k),math.cos(a)*math.cos(k),math.sin(k))); light('SUN',tuple(d*500),(0,0,0),6.0,(1,.75,.52),.012)
V=dict(whole=((3300,-5600,2900),(20,-60,1900),36),top=((420,-900,4060),(60,-120,2600),26),side=((5200,-7600,2750),(-100,0,1720),40),deck=((-2+184*math.cos(3.62),-38+184*math.sin(3.62),DECK+1.75),(-2+166*math.cos(4.45),-38+166*math.sin(4.45),DECK+15),18),fly=((214,-452,2792),(392,-384,2728),17))
cam,look,lens=V[v]; sc.cycles.denoising_input_passes='RGB'; bpy.app.handlers.render_pre.append(lambda *a:setattr(sc.cycles,'transparent_max_bounces',40)); bpy.app.handlers.render_pre.append(lambda *a:setattr(sc.camera.data,'clip_end',60000.0))
VL=sc.view_layers[0]; VL.use_pass_position=True; VL.use_pass_z=True; sc.cycles.denoising_input_passes='RGB_ALBEDO_NORMAL'
def keep(*a): # the place of every point beside the picture, for smog that is worked out afterwards
    t=sc.node_tree; r_=[n for n in t.nodes if n.type=='R_LAYERS'][0]; f=t.nodes.new('CompositorNodeOutputFile'); f.base_path=os.path.dirname(arg['out']); f.format.file_format='OPEN_EXR'; f.format.color_depth='32'; f.file_slots[0].path=os.path.basename(arg['out'])[:-4]+'_pos'; t.links.new(r_.outputs['Position'],f.inputs[0]); m=sc.camera.matrix_world; np.savez(arg['out'][:-4]+'_cam.npz',m=np.array(m),lens=sc.camera.data.lens)
bpy.app.handlers.render_pre.append(keep)
shoot(arg['out'],cam,look,lens,tuple(map(int,arg.get('size','640x360').split('x'))),int(arg.get('s',12)),fog=(.6,.6,.6),near=1e5,far=2e5,thick=0.0,paint_size=0,exposure=float(arg.get('e',0)),bloom=.25,clear=0)
im=bpy.data.images.load(arg['out'][:-4]+'_pos0001.exr'); a=np.empty(im.size[0]*im.size[1]*4,dtype=np.float32); im.pixels.foreach_get(a); np.save(arg['out'][:-4]+'_pos.npy',a.reshape(im.size[1],im.size[0],4)[::-1,:,:3])

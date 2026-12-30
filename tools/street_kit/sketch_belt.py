# The belt round the whole island as rough volumes, on the real heights (docs/island_belt_plan.md). at= metres along it from Darwin's Gate,
# from= and to= in the frame there: ahead, up the hill, up.
#   blender -b -P tools/street_kit/sketch_belt.py -- out=wall.png at=2230 from=60/-95/26 to=-150/0/4 people=2
import bpy,sys,os,math,json,random; import numpy as np
from mathutils import Matrix,Vector
PARTS=[(0, 1000, '#f2b04a', 'lived-in slope'), (1000, 1700, '#9fc4e8', 'avalanche rampart'), (1700, 2400, '#7f8cff', 'wall house'), (2400, 3100, '#ff7a45', 'heat works'), (3100, 3900, '#e8609a', 'sunset theatre'), (3900, 4700, '#8a938f', 'quiet rock'), (4700, 5500, '#7bc96f', 'warm terraces'), (5500, 6300, '#ffd84d', 'the pass'), (6300, 7100, '#5fd0c4', 'baths'), (7100, 7734, '#c98bff', 'the slot')]
arg=dict(a.split('=') for a in sys.argv[sys.argv.index('--')+1:]); R=os.path.dirname(os.path.abspath(__file__))+'/'; H=np.fromfile(R+'build/heights.f32','<f4').reshape(701,701)
def g(x,z):
    gx=min(max((x+1750)/5,0),699.9); gz=min(max((z+1750)/5,0),699.9); ix=int(gx); iz=int(gz); a=gx-ix; b=gz-iz
    return float((H[iz,ix]*(1-a)+H[iz,ix+1]*a)*(1-b)+(H[iz+1,ix]*(1-a)+H[iz+1,ix+1]*a)*b)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def mat(n,c,e=0,r=.8):
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r
    if e: b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=e
    return m
lin=lambda h:tuple((int(h[i:i+2],16)/255)**2.2 for i in (1,3,5))
def mesh(n,v,f,m):
    me=bpy.data.meshes.new(n); me.from_pydata(v,[],f); me.materials.append(m); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
rock=mat('rock',(.055,.062,.066)); t=rock.node_tree; geo=t.nodes.new('ShaderNodeNewGeometry'); sep=t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(geo.outputs['Normal'],sep.inputs[0]); ns=t.nodes.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=.012; ns.inputs['Detail'].default_value=8; tc=t.nodes.new('ShaderNodeNewGeometry'); t.links.new(tc.outputs['Position'],ns.inputs['Vector']); ad=t.nodes.new('ShaderNodeMath'); ad.operation='ADD'; t.links.new(sep.outputs[2],ad.inputs[0]); t.links.new(ns.outputs[0],ad.inputs[1]); rp=t.nodes.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].position=.70; rp.color_ramp.elements[1].position=.76; rp.color_ramp.elements[0].color=(.05,.057,.06,1); rp.color_ramp.elements[1].color=(.42,.47,.5,1); mu=t.nodes.new('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=.5; t.links.new(ad.outputs[0],mu.inputs[0]); t.links.new(mu.outputs[0],rp.inputs[0]); t.links.new(rp.outputs[0],t.nodes['Principled BSDF'].inputs['Base Color'])
q=2; h=H[::q,::q]; N=h.shape[0]; v=[(-1750+i*5*q,1750-j*5*q,float(h[j,i])) for j in range(N) for i in range(N)]; f=[(j*N+i,(j+1)*N+i,(j+1)*N+i+1,j*N+i+1) for j in range(N-1) for i in range(N-1)]; mesh('island',v,f,rock)
mesh('ice',[(-9000,-9000,45),(9000,-9000,45),(9000,9000,45),(-9000,9000,45)],[(0,1,2,3)],mat('ice',(.16,.22,.25),0,.35))
tw=mat('tower',(.030,.038,.045)); wn=mat('win',(1,.62,.28),2.2); B=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
class P_:
    def __init__(s): s.v=[]; s.f=[]
    def box(s,M,a,b,c,d,e,f_):
        k=len(s.v); s.v+=[tuple(M@Vector(p)) for p in ((a,b,c),(d,b,c),(d,e,c),(a,e,c),(a,b,f_),(d,b,f_),(d,e,f_),(a,e,f_))]; s.f+=[tuple(k+i for i in q) for q in B]
T=json.load(open(R+'build/towers.json')); A,Wn=P_(),P_(); r=random.Random(2); near=float(arg.get('tall',420))
OUT=float(arg.get('ring',99999)); WIDE=float(arg.get('wide',0))
for x,z,a,b,y,hh in T:
    if math.hypot(x,z)>OUT: continue
    M=Matrix.Translation((x,-z,y-30)); hi=min(hh,near); A.box(M,-a/2,-a/2,0,a/2,a/2,hi)
    for _ in range(26): u=r.uniform(-a/2+2,a/2-6); w=r.uniform(40,hi-6); s_=r.randrange(4); Wn.box(M,*((u,-a/2-.4,w,u+r.uniform(2,7),-a/2,w+2.2) if s_==0 else (u,a/2,w,u+r.uniform(2,7),a/2+.4,w+2.2) if s_==1 else (-a/2-.4,u,w,-a/2,u+r.uniform(2,7),w+2.2) if s_==2 else (a/2,u,w,a/2+.4,u+r.uniform(2,7),w+2.2)))
mesh('towers',A.v,A.f,tw); mesh('wins',Wn.v,Wn.f,wn)
J=json.load(open(R+'island_streets.json')); S=np.array(J['shelf']); n=len(S); i0=int(np.hypot(S[:,0]-1177,S[:,2]+148).argmin()); P=S[[(i0-k)%n for k in range(n)]]
for _ in range(6): P=(np.roll(P,1,0)+2*P+np.roll(P,-1,0))/4
C=np.r_[0,np.cumsum(np.hypot(*(P[1:]-P[:-1])[:,[0,2]].T))]
def fr(m):
    j=int(np.searchsorted(C,m%C[-1])); p=P[j]; e=P[(j+2)%n]; d=Vector((e[0]-p[0],-(e[2]-p[2]),0)).normalized(); l=Vector((-d.y,d.x,0)); M=Matrix.Identity(4); M.col[0][:3]=d; M.col[1][:3]=l; M.col[2][:3]=(0,0,1); M.col[3][:3]=(p[0],-p[2],100); return M
conc=mat('conc',(.20,.215,.215)); dark=mat('dark',(.09,.10,.105)); warm=mat('warm',(1,.66,.30),7); red=mat('rust',(.22,.07,.03)); glass=mat('glass',(.16,.42,.20),.5); gg=mat('gg',(.75,1,.7),1.0); pool=mat('pool',(.10,.50,.47),.55,.08); snow=mat('snow',(.62,.67,.70)); tin=[mat('t%d'%i,c) for i,c in enumerate(((.13,.15,.15),(.20,.11,.05),(.09,.15,.15),(.24,.19,.09)))]
L={}; skin=mat('skin',(.45,.30,.22)); coat=[mat('coat%d'%i,c) for i,c in enumerate(((.05,.07,.10),(.28,.08,.05),(.30,.26,.18),(.06,.14,.13)))]
def on(m): return L.setdefault(m.name,(P_(),m))[0]
def win(M,x0,x1,y,z0,z1,p=.5,s=3.0):
    for z in np.arange(z0+1,z1-1,3.0):
        for x in np.arange(x0+.6,x1-1.2,s):
            if r.random()<p: on(warm).box(M,x,y-.15,z,x+1.5,y+.15,z+1.3)
for i,(a,b,c,nm,*_) in enumerate(PARTS):
    ln=mat('line%d'%i,lin(c),9); st=8.0; PEOPLE=float(arg.get('people',0))
    for m in np.arange(a,b,st):
        M=fr(m+st/2); u=st/2+1.3; on(conc).box(M,-u,-4,-1,u,4,0); on(dark).box(M,-u,-5,-22,u,4.6,-1); on(ln).box(M,-u,-4.6-WIDE,.6,u,-4.1+WIDE,1.3+WIDE); on(warm).box(M,-u,4.1,-.2,u,4.9,.05) if i!=5 else None
        if PEOPLE and a<=m<b:
            for _ in range(int(PEOPLE)): x_,y_=r.uniform(-4,4),r.uniform(-3.4,3.4); on(coat[r.randrange(4)]).box(M,x_-.24,y_-.18,0,x_+.24,y_+.18,1.5); on(skin).box(M,x_-.12,y_-.12,1.5,x_+.12,y_+.12,1.76)
        if i==0:
            on(conc).box(M,-u,5,0,u,18,6); k=r.choice((2,3,3,4)); on(r.choice(tin)).box(M,-u+.3,9.5,6,u-.3,17,6+k*3); win(M,-u,u,9.4,6,6+k*3,.45)
        if i==1:
            for y0,y1,z in ((7,29,5),(10,26,10),(14,22,16)): on(dark if z<16 else conc).box(M,-u,y0,0,u,y1,z)
            on(snow).box(M,-u,26,4,u,42,12); on(ln).box(M,-u,17.6,16,u,18.1,16.4)
        if i==2: on(conc).box(M,-u,-15,-8,u,-5,17); on(dark).box(M,-u,-14.5,-50,u,-5,-8); win(M,-u,u,-15.1,0,17,.55); win(M,-u,u,-4.9,0,17,.4); on(gg).box(M,-u,-5,15,u,9,15.3) if int(m/st)%3==0 else None
        if i==3:
            for y,z,q_ in ((8,2,2.4),(13.5,2.4,2.8),(9,8,1.8),(14,8.6,2.2)): on(red).box(M,-u,y-q_,z-q_+1,u,y+q_,z+q_+1)
            if int(m/st)%6==0: on(dark).box(M,-3,16,0,3,22,34); on(warm).box(M,-3.1,15.9,31,3.1,22.1,32)
            if int(m/st)%2==0: on(dark).box(M,-.6,-6,-1,.6,-5,13); on(dark).box(M,-.6,-6,12,.6,17,13.4)
        if i==4:
            if 3300<m<3700:
                for k in range(12): on(conc).box(M,-u,5+k*2.8,-1,u,8.0+k*2.8,1.2+k*1.7); [on(coat[r.randrange(4)]).box(M,x_,5.9+k*2.8,1.2+k*1.7,x_+.45,6.4+k*2.8,2.3+k*1.7) for x_ in np.arange(-3.6,3.6,.9) if PEOPLE and r.random()<.45]; on(ln).box(M,-u,5.0+k*2.8,1.2+k*1.7,u,5.25+k*2.8,1.35+k*1.7) if k%3==0 else None
                on(conc).box(M,-u,-20,-3,u,-4,0); on(dark).box(M,-u,-20,-30,u,-4,-3)
        if i==5: on(dark).box(M,-u,-2.5,5.5,u,16,14); [on(warm).box(M,x,-2.7,4.8,x+.3,-2.5,5.1) for x in (-3,-1,1,3)]
        if i==6:
            for k in range(4): on(dark).box(M,-u,6+k*10,-2,u,16+k*10,1+k*8); on(glass).box(M,-u+.5,7+k*10,1+k*8,u-.5,14+k*10,5+k*8); on(gg).box(M,-u+.5,13.9+k*10,4.6+k*8,u-.5,14.1+k*10,5.2+k*8)
        if i==7:
            if 5560<m<5900: on(conc).box(M,-u,-26,-3,u,24,0); on(dark).box(M,-u,-25,-50,u,4,-3); on(dark).box(M,-u,-5,14,u,24,15.2) if int(m/st)%4 else None; [on(ln).box(M,-u+1,y,2.6,u-1,y+3,3.0) for y in (8,13,18)]; [on(warm).box(M,-u+1,y,0.4,u-1,y+.3,2.4) for y in (8,13,18)]
            else: on(conc).box(M,-u,5,0,u,14,4); on(r.choice(tin)).box(M,-u+.3,6,4,u-.3,13,10); win(M,-u,u,5.9,4,10,.5)
        if i==8 and 6650<m<6950:
            for k in range(4): on(conc).box(M,-u,-15-k*11,-6-k*4,u,-5-k*11,-1.4-k*4); on(dark).box(M,-u,-15-k*11,-60,u,-6-k*11,-6-k*4); [on(skin).box(M,x_,-12-k*11+w_,-1.2-k*4,x_+.4,-11.6-k*11+w_,-.6-k*4) for x_,w_ in ((r.uniform(-3,3),r.uniform(-2,4)) for _ in range(2)) if PEOPLE]; on(pool).box(M,-u,-14.4-k*11,-1.5-k*4,u,-6-k*11,-1.1-k*4)
        if i==9:
            for y in (7,14.4,21.8): k=r.choice((3,4,5,6)); on(r.choice(tin)).box(M,-u+.2,y,0,u-.2,y+5.2,k*3); win(M,-u,u,y-.1,0,k*3,.6)
for k,(p,m) in L.items(): mesh(k,p.v,p.f,m)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.20,.28,.33,1); w.node_tree.nodes['Background'].inputs[1].default_value=.55
sun=bpy.data.lights.new('s','SUN'); sun.energy=1.1; sun.color=(.78,.86,1); sun.angle=.3; so=bpy.data.objects.new('s',sun); sc.collection.objects.link(so); so.rotation_euler=(math.radians(52),0,math.radians(float(arg.get('sun',-60))))
f3=lambda s_:Vector(tuple(float(x) for x in s_.split('/')))
cam=bpy.data.cameras.new('c'); cam.lens=float(arg.get('lens',28)); cam.clip_end=20000; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co)
if 'at' in arg: M=fr(float(arg['at'])); pos=M@f3(arg['from']); look=M@f3(arg['to'])
else: pos,look=f3(arg['from']),f3(arg['to'])
co.location=pos; co.rotation_euler=(look-pos).to_track_quat('-Z','Y').to_euler(); sc.camera=co
sc.render.engine='CYCLES'; sc.cycles.samples=int(arg.get('s',24)); sc.cycles.use_denoising=True; sc.cycles.max_bounces=3; sc.render.resolution_x,sc.render.resolution_y=int(arg.get('w',1280)),int(arg.get('h',720)); sc.view_settings.view_transform='AgX'; sc.view_settings.exposure=float(arg.get('ev',.6))
# haze
sc.view_layers[0].use_pass_mist=True; w.mist_settings.start=float(arg.get('near',900)); w.mist_settings.depth=float(arg.get('far',6500)); w.mist_settings.falloff='LINEAR'; sc.use_nodes=True; nt=sc.node_tree; nt.nodes.clear(); rl=nt.nodes.new('CompositorNodeRLayers'); mx=nt.nodes.new('CompositorNodeMixRGB'); mx.inputs[2].default_value=(.17,.235,.265,1); mm=nt.nodes.new('CompositorNodeMath'); mm.operation='MULTIPLY'; mm.inputs[1].default_value=.9; nt.links.new(rl.outputs['Mist'],mm.inputs[0]); nt.links.new(mm.outputs[0],mx.inputs[0]); nt.links.new(rl.outputs['Image'],mx.inputs[1]); gl=nt.nodes.new('CompositorNodeGlare'); gl.glare_type='FOG_GLOW'; gl.size=6; gl.threshold=1.2; nt.links.new(mx.outputs[0],gl.inputs[0]); cp=nt.nodes.new('CompositorNodeComposite'); nt.links.new(gl.outputs[0],cp.inputs[0])
sc.render.filepath=arg['out']; bpy.ops.render.render(write_still=True)

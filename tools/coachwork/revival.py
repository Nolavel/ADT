"""Blender 4.3.2, run with -b -P. Body in metres. Forward is +Y after export."""
import bpy as b, os, math
from math import sin, cos, pi, sqrt
from mathutils import Vector as V, Matrix
from pathlib import Path
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
out=Path(os.getenv('OUT','/mnt/data'))
out.mkdir(parents=True,exist_ok=True)
def mat(name,c,metal=.0,rough=.3,light=0):
    m=b.data.materials.new(name);m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF')
    m.diffuse_color=(*c,1)
    for k,v in [('Base Color',(*c,1)),('Metallic',metal),('Roughness',rough),('Coat Weight',.45 if metal else .13),('Coat Roughness',.105),('Emission Color',(*c,1)),('Emission Strength',light)]:
        n.inputs[k].default_value=v
    return m
paint=mat('Atlantic | midnight enamel',(.028,.052,.089),.66,.262)
glass=mat('Smoked laminated glass',(.006,.015,.026),.36,.165)
black=mat('Shadow',(.004,.006,.009),.12,.42)
steel=mat('Gunmetal',(.061,.077,.098),.82,.28)
edge=mat('Brushed rim',(.28,.34,.4),.88,.245)
led=mat('Porcelain DRL',(.64,.85,1),0,.16,4)
red=mat('Tail', (1,.045,.028),0,.19,3)
blue=mat('Ion',(.19,.59,1),0,.2,3)
gold=mat('Badge',(.63,.32,.06),.65,.27)
def mesh(name,v,f,m,smooth=True):
    d=b.data.meshes.new(name);d.from_pydata(v,[],f);d.update()
    o=b.data.objects.new(name,d);sc.collection.objects.link(o)
    d.materials.append(m)
    for p in d.polygons:p.use_smooth=smooth
    return o
def grid(name,fn,n,k,m,rev=False):
    v=[fn(i/n,j/k) for i in range(n+1) for j in range(k+1)]
    f=[]
    for i in range(n):
        for j in range(k):
            a=i*(k+1)+j;q=[a,a+k+1,a+k+2,a+1];f.append(q[::-1] if rev else q)
    return mesh(name,v,f,m)
def seq(n):return [i/n for i in range(n+1)]
def line(name,pts,r,m,loop=False):
    d=b.data.curves.new(name,'CURVE');d.dimensions='3D';d.bevel_depth=r;d.bevel_resolution=2;d.use_fill_caps=True
    t=d.splines.new('POLY');t.points.add(len(pts)-1);t.use_cyclic_u=loop
    for a,p in zip(t.points,pts):a.co=(*p,1)
    o=b.data.objects.new(name,d);sc.collection.objects.link(o);d.materials.append(m);return o
def ball(name,p,scale,m,rot=0):
    b.ops.mesh.primitive_uv_sphere_add(segments=40,ring_count=20,location=p)
    o=b.context.object;o.name=name;o.scale=scale;o.rotation_euler.x=rot;o.data.materials.append(m)
    for f in o.data.polygons:f.use_smooth=True
def interp(a,t):
    t=max(0,min(len(a)-1.000001,t));i=int(t);f=t-i
    x,y,z,h=a[max(i-1,0)],a[i],a[i+1],a[min(i+2,len(a)-1)]
    return y+.5*f*(z-x+f*(2*x-5*y+4*z-h+f*(3*(y-z)+h-x)))
# Stations: length, half beam, centre, 42%, 60%, 76%, 90%, belt, sill.
stations=[
(-2.23,.84,.43,.431,.445,.531,.61,.46,.24),
(-2.18,.91,.57,.567,.582,.704,.743,.51,.25),
(-2.03,.966,.685,.68,.677,.815,.846,.559,.27),
(-1.76,.995,.776,.767,.758,.901,.921,.63,.32),
(-1.43,1.01,.839,.83,.815,.921,.941,.667,.34),
(-1.14,.98,.887,.88,.859,.875,.875,.62,.295),
(-.944,.948,.933,.919,.892,.86,.792,.59,.233),
(-.68,.921,1.104,1.077,1.015,.88,.764,.561,.225),
(-.39,.91,1.264,1.233,1.142,.91,.749,.552,.219),
(-.075,.908,1.336,1.302,1.197,.924,.746,.56,.22),
(.34,.92,1.345,1.314,1.21,.942,.772,.592,.225),
(.695,.965,1.29,1.259,1.174,.944,.825,.625,.245),
(1.0,1.037,1.18,1.144,1.046,.971,.928,.687,.318),
(1.316,1.084,1.049,1.022,.982,.991,.956,.716,.36),
(1.585,1.082,.935,.933,.934,.956,.918,.667,.331),
(1.886,1.041,.837,.844,.85,.851,.809,.573,.257),
(2.09,.984,.745,.751,.746,.727,.68,.501,.23),
(2.205,.904,.624,.619,.6,.571,.518,.418,.24),
(2.24,.831,.437,.437,.436,.425,.402,.356,.246)]
columns=list(zip(*stations))
def section(t):
    y,w,c,a,h,j,k,l,s=[interp(col,t) for col in columns]
    return [V((x*w,y,z)) for x,z in [(0,c),(.215,.75*c+.25*a),(.42,a),(.60,h),(.76,j),(.90,k),(.976,k*.61+l*.39),(1,l),(.993,.46*l+.54*s),(.93,s),(.73,s*.52+.098),(0,.187)]]
from functools import lru_cache
section=lru_cache(None)(section)
def surf(u,t):
    p=interp(section(t),abs(u))
    if u<0:p.x*=-1
    p.y+=p.x*p.x*(.32*max(0,1-t/6)**2-.56*max(0,(t-12)/6)**2)
    return p
def skin(u,t,d=.003):
    n=(surf(u+.001,t)-surf(u-.001,t)).cross(surf(u,t+.001)-surf(u,t-.001)).normalized()
    return surf(u,t)+n*d
# Closed quad shell. Match each upper sample to the same transverse position below.
def shell():
    verts=[];faces=[];trim=[]
    def add(q,lower=False):
        if lower:trim.append(len(faces))
        faces.append(q)
    n=126;w=84
    for j in range(n+1):
        t=j*18/n
        top=[surf(i/6-7,t) for i in range(w+1)]
        base=[]
        for i in range(1,w):
            x=abs(top[i].x)
            lo=7;hi=11
            for _ in range(15):
                mid=(lo+hi)/2
                if surf(mid,t).x>x:lo=mid
                else:hi=mid
            base.append(surf(mid if i>w/2 else -mid,t))
        verts.extend(top+base[::-1])
    for j in range(n):
        for i in range(2*w):
            a=j*2*w+i;b=j*2*w+(i+1)%(2*w)
            add([a,b,b+2*w,a+2*w],i>w and (j<9 or j>116))
    for j in (0,n):
        a=j*2*w
        for i in range(w):
            q=[a+i,a+i+1,a+(2*w-i-1)%(2*w),a+(2*w-i)%(2*w)]
            q=list(dict.fromkeys(q))
            add(q if j else q[::-1],True)
    o=mesh('Continuous coachwork',verts,faces,paint)
    o.data.materials.append(black)
    for i in trim:o.data.polygons[i].material_index=1
shell()
def panel(name,fn,m):
    grid(name,lambda i,j:skin(*fn(2*i-1,j),.005),48,26,m)
    border=[fn(2*i-1,0) for i in seq(60)]+[fn(1,j) for j in seq(40)]+[fn(1-2*i,1) for i in seq(60)]+[fn(-1,1-j) for j in seq(40)]
    line('Gasket',[skin(*p,.005) for p in border],.004,black,True)
panel('Windscreen',lambda u,v:(u*(3.87-.83*v-.17*abs(2*v-1)**6),5.73+.7*u*u+v*(2.65-.6*u*u)),glass)
panel('Backlight',lambda u,v:(u*(2.63+.14*v-.4*(1-v)**5),10.86+.47*u*u+v*(1.74-.47*u*u)),glass)
for side in (-1,1):
    def window(i,j):
        v=(i+1)*.5
        return (side*(4.12-.6*sin(pi*v)+(j-.5)*1.06*sin(pi*v)**.52),6.52+v*5.22)
    grid('Quarter glass',lambda i,j:skin(*window(2*i-1,j),.006),56,12,glass,side>0)
    line('Window trim',[skin(*window(i,0),.006) for i in [2*v-1 for v in seq(64)]]+[skin(*window(1-2*v,1),.006) for v in seq(64)],.004,black,True)
    for u,t0,t1 in [(2.63,.85,6.23),(2.12,8.5,11.16)]:
        line('Coach joint',[skin(side*u,t0+(t1-t0)*v) for v in seq(80)],.0021,black)
    line('Shut line',[skin(side*(4.32+3.98*sin(pi*v)**.32),6.32+5.25*(.5-.5*cos(pi*v))) for v in seq(120)],.0025,black)
    line('Mirror stalk',[(side*.822,-.725,.832),(side*.93,-.754,.905),(side*1.04,-.78,.91)],.016,steel)
    ball('Blade mirror',(side*1.05,-.78,.918),(.118,.062,.021),paint)
    line('Flush pull',[skin(side*5.1,10.8+v*.48) for v in seq(16)],.009,steel)
line('Bonnet slot',[skin(5.18*v-2.59,2.34+.17*(2*v-1)**2) for v in seq(70)],.006,black)
for i in range(-23,24):
    u=2.65*i/23
    line('Engine grille',[skin(u,13.18+v*(2.34-1.74*(1-sqrt(max(0,1-(i/23.1)**2)))),.004) for v in seq(28)],.007,black)
# Project the wordmark onto the curved tail using the built-in Blender font.
def lettering():
    b.ops.object.text_add()
    ob=b.context.object
    ob.name='pipilazio ordinata'
    font=ob.data
    font.body=ob.name
    font.align_x='CENTER'
    font.align_y='CENTER'
    font.space_character=1.18
    font.extrude=.016
    font.resolution_u=5
    b.ops.object.convert(target='MESH')
    ob.data.materials.append(edge)
    for v in ob.data.vertices:
        x,y,z=v.co
        v.co=skin(-x*.257,16.32-y*.255,.004+z*.05)
lettering()
for r,m,d in [(.011,black,.009),(.0034,red,.019)]:
    line('Horizon',[skin((2*v-1)*6.3,16.91-.52*(2*v-1)**4,d) for v in seq(144)],r,m)
def lathe(name,p,axis,profile,m,n=56):
    q=V(axis).normalized().to_track_quat('Z','Y')
    return grid(name,lambda i,j:V(p)+q@V((cos(i*2*pi)*profile[round(j*(len(profile)-1))][0],sin(i*2*pi)*profile[round(j*(len(profile)-1))][0],profile[round(j*(len(profile)-1))][1])),n,len(profile)-1,m)
for side in (-1,1):
    x=side*.752
    ball('Intake',(x,-2.029,.522),(.206,.095,.289),black,-.25)
    for z,y,r in [(.668,-2.087,.134),(.395,-2.134,.042)]:
        axis=(0,-1,.21)
        lathe('Optic bezel',(x,y,z),axis,[(r*1.15,-.054),(r*1.13,.021),(r*1.04,.048),(r,.048),(r*.924,.032)],steel)
        ball('Lamp',(x,y-.029,z+.007),(r,r*.26,r),glass if r>.1 else blue,-.21)
        if r>.1:
            line('Daylight',[(x+u*r,y-.07+.022*u*u,z+.015+.014*u*u) for u in [1.82*v-.91 for v in seq(36)]],.0055,led)
    ball('Auxiliary nacelle',(x,-2.077,.394),(.084,.065,.078),steel,-.19)
    line('Intake shelf',[(side*(.417+.46*v),-2.179+.106*v,.349+.029*v) for v in seq(24)],.021,steel)
    for a in range(13):
        line('Inlet vanes',[(x+(a-6)*.018,-2.115,.452),(x+(a-6)*.018,-2.107,.521)],.003,steel)
    for y in (-1.414,1.38):
        p=V((side*.892,y,.343));axis=V((side*.807,0,-.591))
        lathe('Suspension',p,axis,[(.005,-.37),(.179,-.365),(.19,-.11),(.14,.07)],steel)
        lathe('Lift duct',p,axis,[(.001,-.112),(.318,-.112),(.368,-.08),(.381,-.045),(.381,.097),(.365,.139),(.32,.16),(.297,.15),(.297,.082),(.001,.082)],black)
        for offset in [-.035,.079]:
            lathe('Shroud',p,axis,[(.381,offset-.015),(.384,offset),(.381,offset+.015)],steel)
        lathe('Machined lip',p,axis,[(.362,.141),(.346,.156),(.319,.161),(.308,.156)],edge)
        lathe('Flux ring',p,axis,[(.303,.145),(.293,.14),(.286,.114)],blue)
        lathe('Hub',p,axis,[(.117,.083),(.089,.157),(.049,.173),(.001,.173)],steel)
        q=axis.to_track_quat('Z','Y')
        for a in range(16):
            def vane(i,j):
                rad=.083+i*.21;ang=a*pi/8+i*.51+j*.21
                return p+q@V((rad*cos(ang),rad*sin(ang),.096+.032*j))
            grid('Impeller',vane,5,1,steel)
line('Splitter',[(u*.91,-2.26+.285*u*u,.213+.023*u*u) for u in [v*2-1 for v in seq(96)]],.021,steel)
for s in [-1,1]:
    line('Strake',[(s*.29,-2.23,.217),(s*.30,-2.21,.392)],.011,steel)
for x in [-.012,.012]:
    line('Paired enamel inlay',[skin(x+.048*v,1.02+.31*v,.005) for v in seq(8)],.0045,gold)
for i in range(-10,11):
    x=i*.044
    line('Cooling matrix',[(x,-2.236+.34*x*x,.254),(x,-2.234+.34*x*x,.42)],.003,steel)

# Apply a common half turn for the ADT forward axis.
b.context.view_layer.update()
for ob in list(sc.objects):
    ob.matrix_world=Matrix.Rotation(pi,4,'Z')@ob.matrix_world
sc.render.engine='CYCLES';sc.cycles.samples=int(os.getenv('SAMPLES','4'));sc.cycles.use_denoising=False;sc.cycles.max_bounces=4
sc.render.resolution_x=1440;sc.render.resolution_y=1000;sc.render.resolution_percentage=int(os.getenv('PCT','50'))
sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
sc.world=b.data.worlds.new('Slate');sc.world.use_nodes=True
nodes=sc.world.node_tree.nodes;bg=nodes['Background'];bg.inputs[0].default_value=(.14,.21,.32,1);bg.inputs[1].default_value=.52
def area(p,w,h,energy,c):
    b.ops.object.light_add(type='AREA',location=p);o=b.context.object;o.rotation_euler=(V((0,0,.62))-o.location).to_track_quat('-Z','Y').to_euler()
    o.data.shape='RECTANGLE';o.data.size=w;o.data.size_y=h;o.data.energy=energy;o.data.color=c
area((-4,1,5),8,4,265,(.83,.92,1))
area((2,-4,4),6,2,430,(.65,.8,1))
area((4,3,2),5,1,65,(1,.85,.73))
area((0,0,6),8,6,82,(.78,.88,1))
b.ops.mesh.primitive_plane_add(size=2000,location=(0,0,-.18));floor=b.context.object;floor.name='Stage';floor.data.materials.append(mat('Slate',(.024,.042,.069),.08,.77))
b.ops.object.camera_add();cam=b.context.object;sc.camera=cam
for name,p,lens in [('Front',(6.2,8.8,1.74),72),('Back',(3.85,-8.1,3.85),66),('Face',(0,8.6,3.06),76),('Plan',(0,-3.9,10),49),('Detail',(0,-4.1,2.42),85),('Side',(9,.4,2.2),59)]:
    cam.location=p;cam.data.lens=lens;cam.rotation_euler=(V((0,-2.04,.735) if name=="Detail" else (0,0,.59))-cam.location).to_track_quat('-Z','Y').to_euler()
    if name=='Front' and os.getenv('SAVE'):
        b.ops.wm.save_as_mainfile(filepath=str(out/'Ordinata.blend'),compress=True)
        b.ops.object.select_all(action='DESELECT')
        for o in sc.objects:
            if o.type in ('MESH','CURVE') and o!=floor:o.select_set(True)
        # Keep the saved source editable. Batch the static interchange copy only.
        sc.view_layers[0].objects.active=b.data.objects['Continuous coachwork']
        b.ops.object.convert(target='MESH')
        b.ops.object.join()
        b.ops.export_scene.gltf(filepath=str(out/'Ordinata.glb'),use_selection=True,export_apply=True,export_yup=True)
    if name in os.getenv('VIEWS','Front Back Face Plan Side'):
        sc.render.filepath=str(out/(os.getenv('TAG','R')+'_'+name+'.png'));b.ops.render.render(write_still=True)

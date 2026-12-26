"""Blender 4.3, metres. Isolated design comparison. No game dependencies."""
import bpy, math, os
from mathutils import Vector
from pathlib import Path
out=Path(os.environ.get('ADT_STUDY','/mnt/data'))
out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=18
sc.cycles.max_bounces=2
sc.cycles.use_denoising=False
bpy.context.preferences.filepaths.save_version=0
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.world=bpy.data.worlds.new('Overcast')
sc.world.use_nodes=True
bg=sc.world.node_tree.nodes.get('Background')
bg.inputs[0].default_value=(.65,.72,.84,1)
bg.inputs[1].default_value=.91
bpy.ops.object.light_add(type='SUN',location=(-450,-600,900))
sun=bpy.context.object
sun.rotation_euler=Vector((.77,.47,-.82)).to_track_quat('-Z','Y').to_euler()
sun.data.energy=4.4
sun.data.angle=.14
bpy.ops.object.camera_add()
cam=bpy.context.object
sc.camera=cam
cam.data.clip_end=25000
cam.data.clip_start=.21
mat=bpy.data.materials.new('Plaster')
mat.diffuse_color=(.49,.49,.49,1)
mat.use_nodes=True
node=mat.node_tree.nodes['Principled BSDF']
node.inputs['Base Color'].default_value=(.49,.49,.49,1)
node.inputs['Roughness'].default_value=.78
def start(name,x):
    global col,X
    X=x
    col=bpy.data.collections.new(name)
    sc.collection.children.link(col)
def emit(name,vs,fs):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([(x+X,y,z) for x,y,z in vs],[],fs)
    mesh.materials.append(mat)
    ob=bpy.data.objects.new(name,mesh)
    col.objects.link(ob)
def stack(name,rows):
    v=[]; f=[]
    for x,y,z,w,d,c in rows:
        a,b=w/2,d/2
        c=min(c,a*.9,b*.9)
        shape=[(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]
        k=len(v)
        v.extend((x+i,y+j,z) for i,j in shape)
        if k:
            for i in range(8):
                j=(i+1)%8
                f.append([k-8+i,k-8+j,k+j,k+i])
    emit(name,v,[list(reversed(range(8))),list(range(len(v)-8,len(v)))]+f)
def B(x,y,z,w,d,h,c=.32,name='Slab'):
    stack(name,[(x,y,z,w,d,c),(x,y,z+h,w,d,c)])
def brace(a,b,w,d,name='Brace'):
    a,b=Vector(a),Vector(b)
    u=(b-a).normalized()
    r=u.cross(Vector((0,1,0)) if abs(u.y)<.95 else Vector((1,0,0))).normalized()
    t=u.cross(r)
    v=[p+r*w*i/2+t*d*j/2 for p in (a,b) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    emit(name,v,[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,4+(i+1)%4,i+4) for i in range(4)])
def pole(x,y,z,h,r=1):
    B(x,y,z,2*r,2*r,h,r*.52,'Service mast')
def deck(x,z,w,d):
    B(x,0,z-6,w-9,d-7,5,5,'Underslung services')
    B(x,0,z-1,w,d,2,6,'Transfer slab')
    for s in [-1,1]:
        B(x,s*(d/2-.8),z+1,w-12,1.25,1.32,.2,'Parapet')
def bands(x,y,z,w,d,h,step=5):
    for k in range(1,int(h/step)):
        B(x,y,z+step*k,w+2,d+2,.85,2,'Floor line')
def base(style):
    for i in [-1,1]:
        for j in [-1,1]:
            B(i*48,j*32,0,20,19,32,3,'Ice footing')
            B(i*48,j*32,1,29,26,5,3,'Collar')
    deck(0,34,183,112)
    if style=='relay':
        for s in [-1,1]:
            for k in range(3):
                B(s*(48-9*k),-11+13*k,35+k*8,47,48,7,3,'Station module')
                deck(s*(48-9*k),42+k*8,54,70)
            B(s*14,-19,43,4,21,22,1,'Lift')
        B(0,-32,47,65,13,4,2,'Interchange')
    elif style=='gate':
        for s in [-1,1]:
            brace((s*72,-43,34),(s*45,-28,88),13,14)
            B(s*49,-39,35,42,23,8,2,'Guard hall')
        B(0,18,35,84,25,13,2,'Concourse')
        B(0,7,48,116,37,4,1,'Portal roof')
        for x in range(-3,4):
            B(x*10,4,35,2,6,13,.2,'Entrance rib')
    else:
        for s in [-1,1]:
            for j in [-1,1]:
                brace((s*48,j*32,7),(s*72,j*45,43),12,14)
            B(s*49,-41,35,57,24,11,3,'Banking hall')
        for k in range(3):
            B(0,-52,43+k*2,38-4*k,18+6*k,1.5,.4,'Marquee')
        for x in range(-3,4):
            B(x*4,-52,35,1.1,3,9,.24,'Vestibule')
start('01   /   Relay   •   Japan',-308)
base('relay')
# Fixed paired service spines, dwellings replaced in banks from the deck below.
for x,y,h in [(-24,7,589),(23,12,540)]:
    B(x,y,0,29,49,h,6,'Permanent spine')
    for j in [-1,1]:
        B(x+j*10,y-24,45,4,5,h-38,1,'Express shaft')
    for z in range(64,h,32):
        B(x,y,z,31,51,2,5,'Coupling')
    pole(x-4,y,h,19,1.3)
for i,(z,left,right) in enumerate([(65,1,1),(122,1,0),(174,0,1),(225,1,1),(299,1,0),(350,1,1),(419,0,1),(470,1,1),(535,1,0)]):
    x=22*(right-left)
    width=161 if left and right else 114
    deck(x,z,width,92)
    for sign,active in [(-1,left),(1,right)]:
        if not active:continue
        for j in range(3):
            xx=sign*(48+(j+i)%3*5)
            y=-25+j*25
            B(xx,y,z+2,39,21,37,2,'Housing bank')
            for k in range(4):
                B(xx+sign*3,y,z+4+9*k,43,23,6.4,1.3,'Plug-in unit')
                for l in range(3):
                    B(xx+sign*(23.7),y-7+l*7,z+5+k*9,2.2,5.4,4.4,.5,'Balcony')
            if j==0:
                for k in range(4):
                    for t in range(5):
                        B(xx-14+t*7,-37,z+4+k*9,5.65,4.7,5.3,.45,'Bay')
        brace((sign*31,0,z-18),(sign*68,0,z-4),4,8)
    if i in (0,3,5,7):
        B(0,-24,z+11,72,15,7,1,'Cross passage')
        for k in range(-5,6): B(k*6,-32,z+10,1.3,2,10,.2,'Frame')
for z in (267,393):
    deck(0,z,87,67)
    for k in [-1,1]: brace((k*19,-18,z+26),(k*41,-18,z+2),2,3)
start('02   /   Gate   •   USSR',0)
base('gate')
# A clear gate between inclined pylons. Transfer loads return to the four feet.
for s in [-1,1]:
    stack('Battered pylon',[(s*x,0,z,w,d,c) for x,z,w,d,c in [
        (57,0,48,74,6),(57,66,45,70,5),(43,151,29,61,4),(43,390,29,61,4),(34,452,36,67,4),(34,531,36,66,4)]])
    for j in [-1,1]:
        brace((s*57+8*j,-34,50),(s*43+8*j,-29,154),4,7)
        B(s*43+8*j,-31,152,4,6,237,.6,'Pier rib')
    for z in (99,202,345,438):
        brace((s*42,0,z-45),(s*74,0,z+3),12,43)
    for z in range(157,384,13):
        B(s*43,-31,z,14,4,2,.15,'Slit')
for z,w,h,offset in [(103,177,33,0),(206,208,51,-9),(349,169,32,7),(442,203,68,0)]:
    stack('Transfer truss',[(offset,0,z-17,w-72,58,3),(offset,0,z,w,88,5),(offset,0,z+6,w,88,4)])
    B(offset,0,z+6,w-10,75,h-7,3,'Deep recess')
    B(offset,0,z+h,w+3,91,6,4,'Cap')
    for i in range(int(w/8)-1):
        x=offset-w/2+8+i*8
        for s in (-1,1):B(x,s*40,z+6,2.4,10,h-6,.3,'Sun blade')
    for s in [-1,1]:
        B(offset+s*(w/2-6),0,z+3,12,89,h,3,'End wall')
    if h>45: B(offset,0,z+h*.57,w-5,84,3,3,'Belt')
stack('Observation wedge',[(-14,0,513,65,59,3),(-27,0,547,116,68,3),(-27,0,552,116,68,3)])
B(-26,0,552,101,52,11,3)
B(-27,0,563,118,69,4,4)
for x in [-49,-43,-37]:pole(x,0,567,32-(x+49),1.55)
start('03   /   Meridian   •   USA',308)
base('meridian')
# Setbacks, lift banks and a stepped lantern.
for z,top,w,d in [(45,104,167,113),(104,154,138,96),(154,205,112,84),(205,401,88,70),(401,459,70,58),(459,500,54,48),(500,533,38,37)]:
    B(0,0,z,w,d,top-z,7,'Tenant floors')
    for s in [-1,1]:
        for j in range(-int((w-12)/12),int((w-12)/12)+1):
            x=j*6
            B(x,s*d/2,z,2.2,5,top-z+3,.35,'Limestone mullion')
        for j in range(-int((d-13)/12),int((d-13)/12)+1):
            B(s*w/2,j*6,z,5,2.1,top-z+2,.4,'Limestone mullion')
        for t in [-1,1]:
            B(s*(w/2-6),t*(d/2-6),z,11,11,top-z+8,2,'Corner pier')
    for dz in [-5,0]:B(0,0,top+dz,w+5,d+5,2,7,'Cornice')
    bands(0,0,z,w,d,top-z,6)
for s in [-1,1]:
    for j in [-1,1]:
        for k in range(3):
            B(s*(27-6*k),j*(34+1.5*k),154,4,10,250+20*k,.7,'Giant order')
    B(0,s*53,46,35,21,122,4,'Entrance')
    for i in range(-3,4):B(i*4,s*64,47,1.7,5,114,.25,'Entrance blade')
for z,w,h in [(533,31,18),(551,23,12),(563,14,10),(573,7,14),(587,3,20)]:
    B(0,0,z,w,w,h,3,'Beacon')
    for s in [-1,1]:B(s*w/2,0,z,2,6,h+3,.3,'Beacon fin')
start('04   /   Common deck',0)
B(0,0,-5,18000,18000,5,1,'Ice datum')
for x in [-154,154]:
    B(x,0,31,145,21,4,1,'Link')
    for s in [-1,1]: B(x,s*10,35,145,1,1.4,.2,'Rail')
    for i in [-1,1]:B(x+i*36,0,0,8,11,32,1)
# At eye level a 1.8 m figure, spaced columns and a handrail give scale.
for x,y in [(-17,-32),(8,-34),(9,-35),(21,-21),(-8,-27)]:
    B(x,y,35,.48,.36,1.52,.1,'Scale')
    pole(x,y,36.52,.29,.15)
def shot(name,eye,target,lens,w,h):
    cam.location=eye
    cam.rotation_euler=(Vector(target)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
    sc.render.resolution_x=w;sc.render.resolution_y=h
    sc.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
shot('Districts',(435,-1950,348),(0,0,297),65,1536,1100)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'ADT_Towers.blend'),compress=True)
shot('Flight',(-241,-318,270),(15,0,294),19,1496,988)
shot('Street',(-14,-52,36.7),(5,10,72),16,1024,1250)
shot('Relay',(-484,-260,295),(-308,0,296),16,840,1350)
shot('Gate',(174,-323,282),(0,0,292),19,840,1350)
shot('Meridian',(499,-321,287),(308,0,301),19,840,1350)
# Remove value and detail from the identification test.
for ob in col.objects:
    ob.hide_render=True
sun.data.energy=0
sc.view_settings.view_transform='Standard'
bg.inputs[0].default_value=(1,1,1,1)
sc.cycles.samples=3
black=mat.node_tree.nodes.new('ShaderNodeEmission')
black.inputs[0].default_value=(0,0,0,1)
mat.node_tree.links.new(black.outputs[0],mat.node_tree.nodes.get('Material Output').inputs[0])
cam.data.type='ORTHO'
cam.data.ortho_scale=943
shot('Outline',(0,-2000,300),(0,0,300),60,1450,1024)

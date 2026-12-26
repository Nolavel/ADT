"""PO-03. Blender 4.3. Run with blender -b -P tools/coachwork/form.py.
A metre-scale, mirrored Catmull-Clark cage. Nose +Y. No runtime dependencies."""
import bpy as b
from math import pi,sin,cos,radians
from mathutils import Vector as V
from pathlib import Path
import os
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
out=Path(os.getenv('OUT',str(Path.home()/'PO03')))
out.mkdir(exist_ok=True,parents=True)
# Distance aft, half-beam, roof, roof rail, glass shoulder, channel,
# fender root, haunch apex, outer roll, belt, and longitudinal plan sweep.
stations=[
(-2.265,.838,.368,.380,.394,.415,.486,.59,.53,.35,.225),
(-2.257,.885,.458,.462,.46,.474,.589,.73,.62,.401,.235),
(-2.21,.923,.542,.55,.545,.542,.69,.827,.71,.455,.229),
(-2.08,.976,.659,.661,.652,.647,.771,.892,.79,.53,.18),
(-1.87,1.006,.741,.746,.737,.731,.834,.942,.858,.609,.087),
(-1.58,1.02,.797,.799,.79,.782,.882,.972,.90,.66,.01),
(-1.29,1.006,.834,.835,.829,.813,.873,.951,.901,.67,0),
(-1.09,.971,.855,.855,.849,.817,.846,.901,.856,.626,0),
(-.94,.944,.882,.879,.868,.829,.83,.853,.809,.597,0),
(-.81,.923,.964,.953,.91,.831,.816,.817,.77,.563,0),
(-.57,.906,1.151,1.135,1.052,.871,.797,.786,.746,.541,0),
(-.332,.895,1.282,1.267,1.17,.925,.8,.783,.738,.537,0),
(-.085,.891,1.336,1.319,1.232,.955,.802,.786,.738,.547,0),
(.285,.91,1.347,1.328,1.25,.966,.823,.805,.759,.563,0),
(.548,.94,1.317,1.30,1.23,.961,.849,.838,.792,.599,0),
(.79,.982,1.255,1.232,1.165,.943,.858,.906,.866,.648,0),
(1.018,1.037,1.165,1.144,1.066,.906,.853,.981,.925,.697,0),
(1.264,1.087,1.066,1.043,.978,.887,.864,1.019,.959,.704,0),
(1.483,1.096,.977,.97,.932,.885,.89,1.004,.929,.668,-.017),
(1.682,1.082,.9,.897,.886,.871,.883,.947,.874,.606,-.06),
(1.916,1.05,.824,.819,.814,.815,.84,.857,.79,.551,-.158),
(2.103,.993,.736,.736,.738,.734,.741,.737,.671,.488,-.24),
(2.226,.913,.622,.622,.613,.595,.575,.546,.508,.397,-.322),
(2.258,.851,.47,.471,.46,.444,.429,.409,.367,.332,-.327)]
verts=[];faces=[]
for i,(y,w,c,r,g,v,h,a,k,z,s) in enumerate(stations):
    # Narrow glasshouse through the waist, rising shoulder behind B pillar.
    u=min(1,max(0,(i-8)/3),max(0,(19-i)/3))
    rail=[(0,c),(.22*w,c),(.4*w,r),(.516*w,g),(.615*w,v),
          (.695*w,h),(.794*w,a),(.906*w,a*.81+k*.19),(.977*w,k),
          (w*1.006,z),(w*.997,.335),(.94*w,.221),(.74*w,.175),(.28*w,.17),(0,.17)]
    # Shift the outer glass rail outboard in the cabin.
    rail=[(x+w*u*dx,zz) for (x,zz),dx in zip(rail,[0,.05,.083,.081,.087,.075,.042,.011,0,0,0,0,0,0,0])]
    for x,zz in rail:
        zz-=.07*max(0,zz-.91)*max(0,1-(x/w)**4)
        verts.append((x,-y-s*(x/w)**(3.5 if y>0 else 2.6),zz))
    if i:
        for j in range(14):
            p=(i-1)*15+j
            faces.append((p,p+15,p+16,p+1))
# End closures from crown to undertray.
for row in [0,len(stations)-1]:
    start=row*15
    # Bridge crown and sill with two intermediate horizontal rings.
    upper=list(range(start,start+10))
    lower=[start+14,start+13,start+12,start+11,start+10,start+9]
    for step in [1,2,3]:
        ring=[]
        for j in range(9):
            a=V(verts[start+j])
            t=(j/9)**1.43*5
            k=int(t)
            low=V(verts[lower[k]]).lerp(V(verts[lower[k+1]]),t-k)
            point=a.lerp(low,step/4)
            point.y+=(.016 if row==0 else -.05)*(1-j/9)*sin(step*pi/4)
            ring.append(len(verts))
            verts.append(tuple(point))
        ring.append(start+9)
        def bridge(ids):
            face=tuple(dict.fromkeys(ids))
            faces.append(face if row==0 else face[::-1])
        for j in range(9):
            bridge([upper[j],upper[j+1],ring[j+1],ring[j]])
        upper=ring
    for j in range(9):
        bridge([upper[j],upper[j+1],lower[round((j+1)/9*5)],lower[round(j/9*5)]])
d=b.data.meshes.new('Shoulder rails');d.from_pydata(verts,[],faces);d.update()
body=b.data.objects.new('pipilazio ordinata  |  PO-03',d);sc.collection.objects.link(body)
for f in d.polygons:f.use_smooth=True
mirror=body.modifiers.new('Symmetry','MIRROR');mirror.use_clip=True
sub=body.modifiers.new('Curvature','SUBSURF');sub.levels=3;sub.render_levels=3
def material(name,color):
    m=b.data.materials.new(name);m.use_nodes=True
    m.diffuse_color=(*color,1)
    node=m.node_tree.nodes.get('Principled BSDF')
    node.inputs['Base Color'].default_value=(*color,1);node.inputs['Roughness'].default_value=.34
    return m
clay=material('Porcelain',(.68,.716,.745));inner=material('Pocket',(.12,.145,.17))
body.data.materials.append(clay);body.data.materials.append(inner)
cutters=b.data.collections.new('Editable openings');sc.collection.children.link(cutters)
def pocket(name,p,rot,r,length):
    b.ops.mesh.primitive_cylinder_add(vertices=80,radius=r,depth=length,location=p,rotation=rot)
    o=b.context.object;o.name=name;o.hide_render=True;o.display_type='WIRE'
    sc.collection.objects.unlink(o);cutters.objects.link(o)
    o.hide_set(True);o.data.materials.append(inner)
    mod=body.modifiers.new(name,'BOOLEAN');mod.show_viewport=False;mod.solver='FAST';mod.operation='DIFFERENCE';mod.object=o;mod.material_mode='TRANSFER'
for side in [-1,1]:
    for y in [1.414,-1.38]:
        pocket('Module well',(side*1.074,y,.341),(0,pi/2,0),.446,.824)
    pocket('Lamp well',(side*.751,2.199,.688),(radians(103),0,0),.139,.528)
# One continuous lower mouth, with raised corners under each lamp.
outline=[(0,.348),(.36,.353),(.41,.365),(.47,.44),(.54,.472),
         (.76,.473),(.836,.472),(.86,.453),(.846,.344),
         (.805,.282),(.71,.246),(.46,.217),(0,.21)]
outline+= [(-x,z) for x,z in outline[-2:0:-1]]
for _ in range(3):
    outline=[(x*(1-t)+xx*t,z*(1-t)+zz*t)
             for (x,z),(xx,zz) in zip(outline,outline[1:]+outline[:1]) for t in [.25,.75]]
n=len(outline)
points=[(x,y,z) for y in [1.917,2.5] for x,z in outline]
polys=[tuple(reversed(range(n))),tuple(range(n,2*n))]
polys.extend((j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n))
duct=b.data.meshes.new('Lower inlet')
duct.from_pydata(points,[],polys)
duct.update()
o=b.data.objects.new('Lower inlet',duct)
cutters.objects.link(o)
o.hide_render=True
o.display_type='WIRE'
o.hide_set(True)
o.data.materials.append(inner)
mod=body.modifiers.new('Inlet','BOOLEAN')
mod.solver='FAST'
mod.operation='DIFFERENCE'
mod.object=o
mod.material_mode='TRANSFER'
for modifier in body.modifiers:modifier.show_viewport=True
bev=body.modifiers.new('Rolled reveals','BEVEL');bev.width=.012;bev.segments=4;bev.limit_method='ANGLE';bev.angle_limit=.43
sc.world=b.data.worlds.new('Softbox');sc.world.use_nodes=True
bg=sc.world.node_tree.nodes.get('Background');bg.inputs[0].default_value=(.24,.29,.37,1);bg.inputs[1].default_value=.56
def area(p,w,h,e):
    b.ops.object.light_add(type='AREA',location=p);o=b.context.object
    o.data.shape='RECTANGLE';o.data.size=w;o.data.size_y=h;o.data.energy=e
    o.rotation_euler=(V((0,0,.55))-o.location).to_track_quat('-Z','Y').to_euler()
area((-4,1,5),6,2,370);area((2,-4,4),5,1.3,380);area((4,3,3),4,1,150)
b.ops.object.camera_add();cam=b.context.object;sc.camera=cam
sc.render.engine='CYCLES';sc.cycles.samples=int(os.getenv('SAMPLES','16'));sc.cycles.use_denoising=False;sc.cycles.max_bounces=2;sc.cycles.use_adaptive_sampling=False
sc.render.resolution_x=1200;sc.render.resolution_y=850;sc.render.resolution_percentage=int(os.getenv('PCT','85'))
sc.render.film_transparent=True
views={'Three':((5.4,8.5,1.43),66),'Front':((0,9.4,3.6),78),'Rear':((-3.75,-8.6,3.18),63),'Top':((0,-6,9.6),52),'Profile':((9,0,1.1),58)}
def setcam(p,lens):
    cam.location=p;cam.data.lens=lens;cam.rotation_euler=(V((0,0,.679))-cam.location).to_track_quat('-Z','Y').to_euler()
setcam(*views['Three'])
b.ops.object.select_all(action='DESELECT');body.select_set(True);b.context.view_layer.objects.active=body
b.ops.wm.save_as_mainfile(filepath=str(out/'PO03.blend'),compress=True)
for name,params in views.items():
    if name in os.getenv('VIEWS',' '.join(views)):
        setcam(*params)
        sc.render.filepath=str(out/(name+'.png'));b.ops.render.render(write_still=True)
if 'Zebra' in os.getenv('VIEWS','Zebra'):
    setcam(*views['Rear'])
    nodes=clay.node_tree.nodes
    link=clay.node_tree.links.new
    coord=nodes.new('ShaderNodeTexCoord')
    sep=nodes.new('ShaderNodeSeparateXYZ')
    link(coord.outputs['Reflection'],sep.inputs[0])
    value=sep.outputs['Z']
    for op,x in [('MULTIPLY',21),('SINE',0),('GREATER_THAN',0)]:
        node=nodes.new('ShaderNodeMath')
        node.operation=op
        node.inputs[1].default_value=x
        link(value,node.inputs[0])
        value=node.outputs[0]
    emit=nodes.new('ShaderNodeEmission')
    link(value,emit.inputs[0])
    link(emit.outputs[0],nodes.get('Material Output').inputs[0])
    sc.cycles.samples=6
    sc.render.filepath=str(out/'Zebra.png')
    b.ops.render.render(write_still=True)

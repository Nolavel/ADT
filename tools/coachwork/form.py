"""PO-04. Blender 4.3. Run with blender -b -P tools/coachwork/form.py.
A metre-scale, mirrored Catmull-Clark cage. Nose +Y. No runtime dependencies."""
import bpy as b
from math import pi,sin,cos,radians
from mathutils import Vector as V
from pathlib import Path
import os
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
out=Path(os.getenv('OUT',str(Path.home()/'PO04')))
out.mkdir(exist_ok=True,parents=True)
# Distance aft, half-beam, roof, roof rail, glass shoulder, channel,
# fender root, haunch apex, outer roll, belt, and longitudinal plan sweep.
stations=[
(-2.265, 0.838, 0.393, 0.404, 0.414, 0.43, 0.493, 0.59, 0.53, 0.35, 0.225),
(-2.257, 0.885, 0.512, 0.512, 0.502, 0.509, 0.601, 0.73, 0.62, 0.401, 0.235),
(-2.21, 0.923, 0.627, 0.63, 0.617, 0.6, 0.714, 0.827, 0.71, 0.455, 0.229),
(-2.08, 0.976, 0.759, 0.757, 0.739, 0.72, 0.803, 0.892, 0.79, 0.53, 0.18),
(-1.87, 1.006, 0.851, 0.85, 0.831, 0.813, 0.869, 0.942, 0.858, 0.609, 0.087),
(-1.58, 1.02, 0.905, 0.901, 0.881, 0.862, 0.911, 0.972, 0.9, 0.66, 0.01),
(-1.29, 1.006, 0.929, 0.923, 0.906, 0.887, 0.909, 0.958, 0.909, 0.68, 0),
(-1.09, 0.971, 0.937, 0.933, 0.922, 0.891, 0.897, 0.933, 0.886, 0.653, 0),
(-0.94, 0.944, 0.955, 0.948, 0.931, 0.898, 0.893, 0.917, 0.872, 0.648, 0),
(-0.81, 0.923, 1.011, 0.997, 0.949, 0.9, 0.895, 0.899, 0.849, 0.628, 0),
(-0.57, 0.906, 1.155, 1.141, 1.067, 0.921, 0.889, 0.889, 0.844, 0.621, 0),
(-0.332, 0.895, 1.275, 1.261, 1.175, 0.954, 0.893, 0.885, 0.839, 0.618, 0),
(-0.085, 0.891, 1.326, 1.31, 1.232, 0.976, 0.891, 0.885, 0.832, 0.621, 0),
(0.285, 0.91, 1.338, 1.321, 1.25, 0.986, 0.907, 0.896, 0.843, 0.634, 0),
(0.548, 0.94, 1.313, 1.297, 1.234, 0.985, 0.919, 0.911, 0.86, 0.659, 0),
(0.79, 0.982, 1.258, 1.236, 1.173, 0.97, 0.924, 0.943, 0.901, 0.678, 0),
(1.018, 1.037, 1.175, 1.156, 1.086, 0.944, 0.917, 0.993, 0.935, 0.706, 0),
(1.264, 1.087, 1.084, 1.061, 1.002, 0.934, 0.925, 1.019, 0.959, 0.704, 0),
(1.483, 1.096, 1.009, 1.0, 0.963, 0.928, 0.933, 1.004, 0.929, 0.668, -0.017),
(1.682, 1.082, 0.94, 0.934, 0.919, 0.901, 0.904, 0.947, 0.874, 0.606, -0.06),
(1.916, 1.05, 0.866, 0.857, 0.845, 0.837, 0.85, 0.857, 0.79, 0.551, -0.158),
(2.103, 0.993, 0.771, 0.769, 0.763, 0.751, 0.75, 0.737, 0.671, 0.488, -0.24),
(2.226, 0.913, 0.645, 0.643, 0.63, 0.607, 0.581, 0.546, 0.508, 0.397, -0.322),
(2.258, 0.851, 0.48, 0.48, 0.467, 0.448, 0.429, 0.409, 0.367, 0.332, -0.327)]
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
body=b.data.objects.new('pipilazio ordinata  |  PO-04',d);sc.collection.objects.link(body)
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
b.ops.wm.save_as_mainfile(filepath=str(out/'PO04.blend'),compress=True)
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
